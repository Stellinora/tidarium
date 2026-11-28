import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tidarium/features/owners/agenda_categories_page.dart';
import 'package:tidarium/features/owners/data/owner_store.dart';
import 'package:tidarium/features/owners/owner_providers.dart';
import 'package:tidarium/features/todos/data/todo_store.dart';
import 'package:tidarium/features/todos/todo_providers.dart';
import 'package:tidarium/ui/theme.dart';

Widget _app(Widget child) {
  return MaterialApp(theme: buildTidariumTheme(Brightness.light), home: child);
}

void main() {
  testWidgets('能新建分类并显示在列表里', (tester) async {
    final owners = InMemoryOwnerStore(
      initial: [buildDefaultOwner('main', now: DateTime(2026, 11, 28))],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ownerStoreProvider.overrideWithValue(owners),
          todoStoreProvider.overrideWithValue(InMemoryTodoStore()),
        ],
        child: _app(const AgendaCategoriesPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('自有任务'), findsOneWidget);
    // 默认分组不能被改名或删除，所以没有更多菜单。
    expect(find.byType(PopupMenuButton<String>), findsNothing);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '学习');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();

    expect(find.text('学习'), findsOneWidget);
    expect(find.textContaining('自建分类'), findsOneWidget);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
  });

  testWidgets('重名时提示且不新增', (tester) async {
    final owners = InMemoryOwnerStore(
      initial: [buildDefaultOwner('main', now: DateTime(2026, 11, 28))],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ownerStoreProvider.overrideWithValue(owners),
          todoStoreProvider.overrideWithValue(InMemoryTodoStore()),
        ],
        child: _app(const AgendaCategoriesPage()),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> create(String name) async {
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), name);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pumpAndSettle();
    }

    await create('学习');
    await create('学习');

    expect(find.text('已经有同名分类了'), findsOneWidget);
    // 列表里只有一个「学习」条目。
    expect(find.text('学习'), findsOneWidget);
  });
}
