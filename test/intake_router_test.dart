import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tidarium/features/intake/image_intake.dart';
import 'package:tidarium/features/intake/intake_router.dart';
import 'package:tidarium/features/intake/share_intake_service.dart';

class _FakeSource implements IntakeSource {
  final StreamController<IntakeBatch> _controller =
      StreamController<IntakeBatch>.broadcast();
  var startCount = 0;

  @override
  Stream<IntakeBatch> get stream => _controller.stream;

  @override
  void start() => startCount += 1;

  @override
  Future<IntakeBatch?> readInitial() async => null;

  void emit(List<ImageIntake> images) {
    _controller.add(
      IntakeBatch(items: images, receivedAt: DateTime(2026, 11, 11)),
    );
  }

  Future<void> close() => _controller.close();
}

ImageIntake _image(int seed) {
  return ImageIntake(
    origin: ImageOrigin.systemShare,
    bytes: Uint8List.fromList([seed, 2, 3]),
    mimeType: 'image/png',
    receivedAt: DateTime(2026, 11, 11),
  );
}

/// 轻量替身：真实确认页会做文件 IO，widget 测试的 fake-async 里不会完成。
Widget _stubPage(List<ImageIntake> images) {
  return Scaffold(
    appBar: AppBar(title: const Text('导入确认')),
    body: Text('${images.length} 张'),
  );
}

Widget _app(GlobalKey<NavigatorState> navigatorKey) {
  return MaterialApp(
    navigatorKey: navigatorKey,
    home: const Scaffold(body: Text('首页')),
  );
}

IntakeRouter _router(
  GlobalKey<NavigatorState> navigatorKey,
  IntakeSource source,
) {
  return IntakeRouter(
    navigatorKey: navigatorKey,
    source: source,
    pageBuilder: _stubPage,
  )..start();
}

void main() {
  testWidgets('收到分享后打开确认页', (tester) async {
    final source = _FakeSource();
    final navigatorKey = GlobalKey<NavigatorState>();
    final router = _router(navigatorKey, source);
    addTearDown(() async {
      router.dispose();
      await source.close();
    });

    await tester.pumpWidget(_app(navigatorKey));

    source.emit([_image(1)]);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(source.startCount, 1);
    expect(router.pendingCount, 0);
    expect(find.text('导入确认'), findsOneWidget);
    expect(find.text('1 张'), findsOneWidget);
  });

  testWidgets('后台时不打开，回到前台再打开', (tester) async {
    final source = _FakeSource();
    final navigatorKey = GlobalKey<NavigatorState>();
    final router = _router(navigatorKey, source);
    addTearDown(() async {
      router.dispose();
      await source.close();
    });

    await tester.pumpWidget(_app(navigatorKey));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    source.emit([_image(1)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(router.pendingCount, 1);
    expect(find.text('导入确认'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pumpAndSettle();

    expect(router.pendingCount, 0);
    expect(find.text('导入确认'), findsOneWidget);
  });

  testWidgets('页面已在前台时新的一批排队，关闭后接着打开', (tester) async {
    final source = _FakeSource();
    final navigatorKey = GlobalKey<NavigatorState>();
    final router = _router(navigatorKey, source);
    addTearDown(() async {
      router.dispose();
      await source.close();
    });

    await tester.pumpWidget(_app(navigatorKey));

    source.emit([_image(1)]);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('导入确认'), findsOneWidget);

    // 第一批的页面还开着，第二批不能被丢弃。
    source.emit([_image(2)]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(router.pendingCount, 1);

    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    expect(router.pendingCount, 0);
    expect(find.text('导入确认'), findsOneWidget);
  });

  testWidgets('Navigator 未就绪时先排队，就绪后补开', (tester) async {
    final source = _FakeSource();
    final navigatorKey = GlobalKey<NavigatorState>();
    final router = _router(navigatorKey, source);
    addTearDown(() async {
      router.dispose();
      await source.close();
    });

    // 还没挂 MaterialApp，此时 navigatorKey.currentState 为 null。
    source.emit([_image(1)]);
    await tester.pump();
    expect(router.pendingCount, 1);

    await tester.pumpWidget(_app(navigatorKey));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(router.pendingCount, 0);
    expect(find.text('导入确认'), findsOneWidget);
  });
}
