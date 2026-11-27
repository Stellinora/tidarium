import 'dart:async';

import 'package:flutter/material.dart';

import '../import/import_confirm_page.dart';
import 'image_intake.dart';
import 'share_intake_service.dart';

/// 确认页构造方式。生产用 [ImportConfirmPage]，测试可注入轻量替身。
typedef IntakePageBuilder = Widget Function(List<ImageIntake> images);

/// 把系统分享进来的图片可靠地送到确认页。
///
/// 直接 `navigatorKey.currentState!.push` 有三种情况会丢批次：
/// 1. 冷启动或 Activity 重建时 Navigator 还没就绪；
/// 2. App 在后台时到达——这时不该开始读图；
/// 3. 已经有一个确认页在前台。
///
/// 这里统一改成「先入队，等时机合适再打开」，所以任何一批都不会被静默丢掉。
class IntakeRouter with WidgetsBindingObserver {
  IntakeRouter({
    required this.navigatorKey,
    required this.source,
    IntakePageBuilder? pageBuilder,
  }) : _pageBuilder = pageBuilder ?? _buildConfirmPage;

  final GlobalKey<NavigatorState> navigatorKey;
  final IntakeSource source;

  final IntakePageBuilder _pageBuilder;

  static Widget _buildConfirmPage(List<ImageIntake> images) {
    return ImportConfirmPage(images: images);
  }

  static const Duration _retryDelay = Duration(milliseconds: 250);
  static const int _maxRetries = 40;

  final List<ImageIntake> _pending = <ImageIntake>[];
  StreamSubscription<IntakeBatch>? _subscription;
  Timer? _retryTimer;
  bool _started = false;
  bool _opening = false;
  bool _suspended = false;
  bool _disposed = false;
  int _retries = 0;

  /// 已入队、还没打开确认页的图片数量。
  int get pendingCount => _pending.length;

  void start() {
    if (_started || _disposed) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _suspended = _isBackground(WidgetsBinding.instance.lifecycleState);
    _subscription = source.stream.listen(
      _enqueue,
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('intake: stream error: $error');
      },
    );
    source.start();
  }

  /// 冷启动时拉起 App 的那张图也走同一条队列。
  Future<void> readInitial() async {
    try {
      final batch = await source.readInitial();
      if (batch != null) _enqueue(batch);
    } catch (error) {
      debugPrint('intake: initial media failed: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _suspended = false;
        _retries = 0;
        _flushSoon();
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _suspended = true;
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  void _enqueue(IntakeBatch batch) {
    if (_disposed || batch.isEmpty) return;
    _pending.addAll(batch.items);
    if (batch.dropped > 0) {
      debugPrint('intake: ${batch.dropped} image(s) dropped by limit');
    }
    debugPrint('intake: queued ${batch.items.length}, pending ${_pending.length}');
    _flushSoon();
  }

  void _flushSoon() {
    if (_disposed || _opening || _suspended || _pending.isEmpty) return;
    if (_retryTimer?.isActive ?? false) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_open());
    });
  }

  Future<void> _open() async {
    if (_disposed || _opening || _suspended || _pending.isEmpty) return;

    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _scheduleRetry();
      return;
    }

    _opening = true;
    _retries = 0;
    final images = List<ImageIntake>.unmodifiable(_pending);
    _pending.clear();
    debugPrint('intake: opening confirm page for ${images.length} image(s)');
    try {
      await navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => _pageBuilder(images),
        ),
      );
    } catch (error) {
      // 打开失败就把图片放回队首，等下次重试，别静默吞掉。
      debugPrint('intake: open failed: $error');
      _pending.insertAll(0, images);
      _scheduleRetry();
    } finally {
      _opening = false;
      if (_pending.isNotEmpty) _flushSoon();
    }
  }

  void _scheduleRetry() {
    if (_disposed || _pending.isEmpty) return;
    if (_retries >= _maxRetries) {
      // 不再空转，但图片留着：下次收到分享或回到前台还会再试。
      debugPrint('intake: keep ${_pending.length} image(s) queued for later');
      return;
    }
    _retries += 1;
    _retryTimer?.cancel();
    _retryTimer = Timer(_retryDelay, () {
      _retryTimer = null;
      if (_disposed || _pending.isEmpty) return;
      _flushSoon();
    });
  }

  static bool _isBackground(AppLifecycleState? state) {
    return state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _subscription?.cancel();
    _subscription = null;
    WidgetsBinding.instance.removeObserver(this);
  }
}
