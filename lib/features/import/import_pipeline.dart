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
import 'prompt.dart';
import 'rule_parser.dart';

/// 图片 → 草稿。
///
/// 默认两段式：先 OCR，再由文本模型抽取。
/// [singlePass] 打开后优先让视觉模型一次完成「读图 + 结构化」，省掉一次往返；
/// 若模型没按 JSON 返回，本次运行内自动退回两段式。
class ImportPipeline {
  ImportPipeline({
    required this.client,
    required this.parser,
    AiQuota? quota,
    this.singlePass = false,
  }) : quota = quota ?? AiQuota();

  final LlmClient client;
  final ImportParser parser;
  final AiQuota quota;

  /// 单段式视觉抽取。默认关闭，由调用方按场景开启。
  final bool singlePass;

  /// 同一张图重复导入时复用识别结果（仅本次进程内）。
  static final Map<int, String> _textCache = {};
  static final Map<int, String> _draftJsonCache = {};

  /// 单段式失败过一次就不再尝试，避免每张图都白花一次调用。
  bool _singlePassDisabled = false;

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

    if (hasVision && singlePass && !_singlePassDisabled) {
      final fast = await _runSinglePass(
        image: image,
        cacheKey: cacheKey,
        settings: settings,
        apiKey: apiKey,
        profileName: profileName,
        now: now,
        owners: owners,
        started: started,
      );
      if (fast != null) return fast;
    }

    return _runTwoStage(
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
  }

  /// 单段式：一次视觉调用直接拿草稿。
  /// 返回 null 表示「没拿到 JSON，可以继续走两段式」；其余情况都直接返回结果。
  Future<ParseResult?> _runSinglePass({
    required _PreparedImage image,
    required int cacheKey,
    required AiSettings settings,
    required String? apiKey,
    required String profileName,
    required DateTime? now,
    required List<Owner> owners,
    required DateTime started,
  }) async {
    final cached = _draftJsonCache[cacheKey];
    if (cached != null) {
      final json = tryDecodeJsonObject(cached);
      if (json != null) {
        return ParseResult(
          drafts: parser.toDrafts(json, owners: owners),
          elapsed: DateTime.now().difference(started),
        );
      }
      _draftJsonCache.remove(cacheKey);
    }

    if (!quota.tryAcquire()) {
      return const ParseResult.failure('本次导入调用次数过多，请稍后再试');
    }

    final String raw;
    try {
      raw = await client.completeVision(
        settings: settings,
        apiKey: apiKey,
        image: image.bytes,
        mimeType: image.mimeType,
        prompt: buildVisionExtractPrompt(
          today: now ?? DateTime.now(),
          profileName: profileName,
          owners: owners,
        ),
      );
    } on LlmException catch (error) {
      return ParseResult.failure(error.message);
    } catch (_) {
      return const ParseResult.failure('图片识别失败');
    }

    final json = tryDecodeJsonObject(raw);
    if (json == null) {
      _singlePassDisabled = true;
      return null;
    }

    _draftJsonCache[cacheKey] = raw;
    return ParseResult(
      drafts: parser.toDrafts(json, owners: owners),
      elapsed: DateTime.now().difference(started),
    );
  }

  Future<ParseResult> _runTwoStage({
    required _PreparedImage image,
    required int cacheKey,
    required bool hasVision,
    required AiSettings settings,
    required String? apiKey,
    required String profileName,
    required DateTime? now,
    required List<Owner> owners,
    required DateTime started,
  }) async {
    String text;
    final cached = _textCache[cacheKey];
    if (cached != null && cached.trim().isNotEmpty) {
      text = cached;
    } else {
      if (hasVision) {
        if (!quota.tryAcquire()) {
          return const ParseResult.failure('本次导入调用次数过多，请稍后再试');
        }
        try {
          text = await client.completeVision(
            settings: settings,
            apiKey: apiKey,
            image: image.bytes,
            mimeType: image.mimeType,
            prompt: buildOcrPrompt(),
          );
        } on LlmException catch (error) {
          return ParseResult.failure(error.message);
        } catch (_) {
          return const ParseResult.failure('图片识别失败');
        }
      } else {
        final local = await const LocalOcrEngine().recognize(image.bytes);
        if (local == null) {
          return const ParseResult.failure('本地 OCR 没有识别出文字，请配置视觉模型');
        }
        text = local;
      }
      if (text.trim().isEmpty) {
        return const ParseResult.failure('没有从图片里识别出文字');
      }
      _textCache[cacheKey] = text;
    }

    if (!settings.isReadyForText) {
      final drafts = parseRules(
        text: text,
        now: now ?? DateTime.now(),
        owners: owners,
      );
      if (drafts.isEmpty) {
        return const ParseResult.failure('没有识别出待办，请换个说法或手动添加');
      }
      return ParseResult(
        drafts: drafts,
        elapsed: DateTime.now().difference(started),
      );
    }

    final result = await parser.parseText(
      text: text,
      settings: settings,
      apiKey: apiKey,
      profileName: profileName,
      now: now,
      owners: owners,
    );

    if (!result.isSuccess) return result;
    return ParseResult(
      drafts: result.drafts,
      elapsed: DateTime.now().difference(started),
    );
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

class _PreparedImage {
  const _PreparedImage(this.bytes, this.mimeType);

  final Uint8List bytes;
  final String mimeType;
}
