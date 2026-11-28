import 'dart:convert';
import 'dart:typed_data';

import '../../core/ai/ai_gateway.dart';
import '../../core/ai/ai_settings.dart';
import '../../core/ai/image_prep.dart';
import '../../core/ai/local_ocr.dart';
import '../../core/ai/llm_client.dart';
import '../intake/image_intake.dart';
import '../owners/model/owner.dart';
import 'import_parser.dart';
import 'model/import_draft.dart';
import 'prompt.dart';
import 'rule_parser.dart';

/// 图片 → 草稿。
///
/// 两种走法：
/// - 默认两段式：先 OCR，再由文本模型抽取。
/// - [parallelOcr] 打开时双路并行：一边 OCR（端上 MLKit 优先），
///   一边让视觉模型直接读图给 JSON。识图成功就直接用，失败则用已经跑完的
///   OCR 文本抽取，等待时间从「两次往返相加」压到「两者取较大值」。
class ImportPipeline {
  ImportPipeline({
    required this.client,
    required this.parser,
    AiQuota? quota,
    this.parallelOcr = false,
  }) : quota = quota ?? AiQuota();

  final LlmClient client;
  final ImportParser parser;
  final AiQuota quota;

  /// OCR 与识图并行。默认关闭，由调用方按场景开启。
  final bool parallelOcr;

  /// 同一张图重复导入时复用识别结果（仅本次进程内）。
  static final Map<int, String> _textCache = {};
  static final Map<int, String> _draftJsonCache = {};

  static void clearCache() {
    _textCache.clear();
    _draftJsonCache.clear();
  }

  Future<ParseResult> parseImage({
    required ImageIntake intake,
    required AiSettings settings,
    required String? apiKey,
    String profileName = '当前课表',
    DateTime? now,
    List<Owner> owners = const [],
  }) async {
    final hasVision = settings.hasVisionModel;
    if (!hasVision && !LocalOcrEngine.isSupported) {
      return const ParseResult.failure('未配置视觉模型，且本地 OCR 不可用');
    }

    final started = DateTime.now();
    final image = await _prepare(intake);
    final cacheKey = _cacheKey(image, hasVision, settings);

    final context = _RunContext(
      image: image,
      cacheKey: cacheKey,
      hasVision: hasVision,
      settings: settings,
      apiKey: apiKey,
      profileName: profileName,
      now: now,
      owners: owners,
      started: started,
    );

    if (hasVision && parallelOcr) return _runParallel(context);
    return _runTwoStage(context);
  }

  /// 双路并行：OCR 与识图同时开始，识图成功即采用，否则用 OCR 文本兜底。
  Future<ParseResult> _runParallel(_RunContext context) async {
    // 两路都要先发出去，await 顺序不影响并发。
    final ocrFuture = _ocrText(context, preferLocal: true, allowCloud: true);
    final visual = await _visualDrafts(context);

    final drafts = visual.drafts;
    if (drafts != null) {
      // 识图已经给出结果，OCR 那一路白跑也无所谓：端上是本地识别，不额外花钱。
      _draftJsonCache[context.cacheKey] = visual.raw!;
      return ParseResult(
        drafts: drafts,
        elapsed: DateTime.now().difference(context.started),
      );
    }

    final ocr = await ocrFuture;
    if (ocr.isOk) return _runFromText(context, ocr.text!);

    return ParseResult.failure(
      visual.error ?? ocr.error ?? '图片识别失败',
    );
  }

  /// 两段式：OCR，再由文本模型抽取（未配置文本模型时走规则解析）。
  Future<ParseResult> _runTwoStage(_RunContext context) async {
    final ocr = await _ocrText(
      context,
      preferLocal: false,
      allowCloud: context.hasVision,
    );
    if (!ocr.isOk) return ParseResult.failure(ocr.error ?? '图片识别失败');
    return _runFromText(context, ocr.text!);
  }

  Future<ParseResult> _runFromText(_RunContext context, String text) async {
    final now = context.now ?? DateTime.now();

    if (!context.settings.isReadyForText) {
      final drafts = parseRules(
        text: text,
        now: now,
        owners: context.owners,
      );
      if (drafts.isEmpty) {
        return const ParseResult.failure('没有识别出待办，请换个说法或手动添加');
      }
      return ParseResult(
        drafts: drafts,
        elapsed: DateTime.now().difference(context.started),
      );
    }

    final result = await parser.parseText(
      text: text,
      settings: context.settings,
      apiKey: context.apiKey,
      profileName: context.profileName,
      now: context.now,
      owners: context.owners,
    );
    if (!result.isSuccess) return result;
    return ParseResult(
      drafts: result.drafts,
      elapsed: DateTime.now().difference(context.started),
    );
  }

  /// 识图一路：让视觉模型直接返回结构化 JSON。
  /// 返回 [VisualAttempt] 而不是直接抛错，便于和 OCR 结果合并判断。
  Future<VisualAttempt> _visualDrafts(_RunContext context) async {
    final cached = _draftJsonCache[context.cacheKey];
    if (cached != null) {
      final json = tryDecodeJsonObject(cached);
      if (json != null) {
        return VisualAttempt.drafts(
          parser.toDrafts(json, owners: context.owners),
          cached,
        );
      }
      _draftJsonCache.remove(context.cacheKey);
    }

    if (!quota.tryAcquire()) {
      return const VisualAttempt.failed('本次导入调用次数过多，请稍后再试');
    }

    final String raw;
    try {
      raw = await client.completeVision(
        settings: context.settings,
        apiKey: context.apiKey,
        image: context.image.bytes,
        mimeType: context.image.mimeType,
        prompt: buildVisionExtractPrompt(
          today: context.now ?? DateTime.now(),
          profileName: context.profileName,
          owners: context.owners,
        ),
      );
    } on LlmException catch (error) {
      return VisualAttempt.failed(error.message);
    } catch (_) {
      return const VisualAttempt.failed('图片识别失败');
    }

    final json = tryDecodeJsonObject(raw);
    if (json == null) return const VisualAttempt.notJson();
    return VisualAttempt.drafts(
      parser.toDrafts(json, owners: context.owners),
      raw,
    );
  }

  /// OCR 一路。[preferLocal] 为 true 时优先端上识别（免费、无网络）；
  /// 本地识别不出再按 [allowCloud] 决定是否走云端 OCR。
  Future<TextAttempt> _ocrText(
    _RunContext context, {
    required bool preferLocal,
    required bool allowCloud,
  }) async {
    final cached = _textCache[context.cacheKey];
    if (cached != null && cached.trim().isNotEmpty) {
      return TextAttempt.ok(cached);
    }

    final canLocal = LocalOcrEngine.isSupported;
    final canCloud = allowCloud && context.settings.hasVisionModel;

    if (preferLocal && canLocal) {
      final local = await _localText(context);
      if (local != null) return TextAttempt.ok(local);
    }

    if (canCloud) {
      if (!quota.tryAcquire()) {
        return const TextAttempt.failed('本次导入调用次数过多，请稍后再试');
      }
      try {
        final text = await client.completeVision(
          settings: context.settings,
          apiKey: context.apiKey,
          image: context.image.bytes,
          mimeType: context.image.mimeType,
          prompt: buildOcrPrompt(),
        );
        if (text.trim().isEmpty) {
          return const TextAttempt.failed('没有从图片里识别出文字');
        }
        _textCache[context.cacheKey] = text;
        return TextAttempt.ok(text);
      } on LlmException catch (error) {
        return TextAttempt.failed(error.message);
      } catch (_) {
        return const TextAttempt.failed('图片识别失败');
      }
    }

    if (!preferLocal && canLocal) {
      final local = await _localText(context);
      if (local != null) return TextAttempt.ok(local);
      return const TextAttempt.failed('本地 OCR 没有识别出文字，请配置视觉模型');
    }

    return const TextAttempt.failed('没有从图片里识别出文字');
  }

  Future<String?> _localText(_RunContext context) async {
    try {
      final text = await const LocalOcrEngine().recognize(context.image.bytes);
      if (text == null || text.trim().isEmpty) return null;
      _textCache[context.cacheKey] = text;
      return text;
    } catch (_) {
      return null;
    }
  }

  Future<_PreparedImage> _prepare(ImageIntake intake) async {
    final shrunk = await ImagePrep.shrinkAsync(intake.bytes);
    if (shrunk == null) {
      return _PreparedImage(intake.bytes, intake.mimeType);
    }
    return _PreparedImage(shrunk, 'image/jpeg');
  }

  int _cacheKey(_PreparedImage image, bool hasVision, AiSettings settings) {
    final signature = hasVision
        ? '${settings.normalizedBaseUrl}|${settings.visionModel}'
        : 'local-ocr';
    return _hash(image.bytes) ^ _hash(utf8.encode(signature));
  }

  static int _hash(List<int> bytes) {
    var hash = 0x811c9dc5;
    final limit = bytes.length < 8192 ? bytes.length : 8192;
    for (var i = 0; i < limit; i++) {
      hash ^= bytes[i];
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    hash ^= bytes.length;
    return hash & 0xffffffff;
  }
}

class _RunContext {
  const _RunContext({
    required this.image,
    required this.cacheKey,
    required this.hasVision,
    required this.settings,
    required this.apiKey,
    required this.profileName,
    required this.now,
    required this.owners,
    required this.started,
  });

  final _PreparedImage image;
  final int cacheKey;
  final bool hasVision;
  final AiSettings settings;
  final String? apiKey;
  final String profileName;
  final DateTime? now;
  final List<Owner> owners;
  final DateTime started;
}

class _PreparedImage {
  const _PreparedImage(this.bytes, this.mimeType);

  final Uint8List bytes;
  final String mimeType;
}

/// 识图一路的结果：成功、模型没给 JSON、或直接失败。
class VisualAttempt {
  const VisualAttempt.drafts(this.drafts, this.raw)
    : error = null;

  const VisualAttempt.notJson()
    : drafts = null,
      raw = null,
      error = null;

  const VisualAttempt.failed(this.error)
    : drafts = null,
      raw = null;

  final List<ImportDraft>? drafts;
  final String? raw;
  final String? error;

  bool get isSuccess => drafts != null;
}

/// OCR 一路的结果。
class TextAttempt {
  const TextAttempt.ok(this.text) : error = null;

  const TextAttempt.failed(this.error) : text = null;

  final String? text;
  final String? error;

  bool get isOk => text != null && text!.trim().isNotEmpty;
}
