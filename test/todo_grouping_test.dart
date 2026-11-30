import 'package:flutter_test/flutter_test.dart';
import 'package:tidarium/features/owners/data/owner_store.dart';
import 'package:tidarium/features/owners/model/owner.dart';
import 'package:tidarium/features/todos/model/todo_item.dart';
import 'package:tidarium/features/todos/todo_grouping.dart';

final _now = DateTime(2026, 11, 28, 9);

TodoItem _todo(String id, String ownerId, {bool completed = false}) {
  return TodoItem(
    id: id,
    title: '任务 $id',
    dueAt: DateTime(2026, 11, 30, 23, 59),
    completed: completed,
    createdAt: _now,
    updatedAt: _now,
    profileId: 'main',
    ownerId: ownerId,
  );
}

Owner _owner(
  String id,
  String name, {
  int? colorIndex,
  bool isDefault = false,
  OwnerKind kind = OwnerKind.custom,
}) {
  return Owner(
    id: id,
    profileId: 'main',
    kind: kind,
    name: name,
    colorIndex: colorIndex,
    isDefault: isDefault,
    createdAt: _now,
    updatedAt: _now,
  );
}

void main() {
  test('按归属分组，顺序沿用归属顺序', () {
    final owners = [
      _owner('o1', '学习', colorIndex: 2),
      _owner('o2', '社团', colorIndex: 5),
    ];
    final groups = groupTodosByOwner(
      owners: owners,
      todos: [_todo('t1', 'o2'), _todo('t2', 'o1'), _todo('t3', 'o1')],
    );

    expect(groups.map((group) => group.title), ['学习', '社团']);
    expect(groups.first.todos, hasLength(2));
    expect(groups.first.colorIndex, 2);
    expect(groups.last.todos.single.id, 't1');
  });

  test('归属缺失的待办归到「未分类」并排在最后', () {
    final owners = [_owner('o1', '学习')];
    final groups = groupTodosByOwner(
      owners: owners,
      todos: [_todo('t1', ''), _todo('t2', 'missing'), _todo('t3', 'o1')],
    );

    expect(groups.map((group) => group.title), ['学习', '未分类']);
    expect(groups.last.ownerId, isNull);
    expect(groups.last.todos.map((todo) => todo.id), ['t1', 't2']);
  });

  test('没有待办的分组不出现', () {
    final owners = [_owner('o1', '学习'), _owner('o2', '社团')];
    final groups = groupTodosByOwner(
      owners: owners,
      todos: [_todo('t1', 'o1')],
    );

    expect(groups, hasLength(1));
    expect(shouldGroupTodos(groups), isFalse);
  });

  test('多个分组时才需要分区显示', () {
    final owners = [_owner('o1', '学习'), _owner('o2', '社团')];
    final groups = groupTodosByOwner(
      owners: owners,
      todos: [_todo('t1', 'o1'), _todo('t2', 'o2')],
    );

    expect(shouldGroupTodos(groups), isTrue);
  });

  test('没有待办时返回空列表', () {
    expect(
      groupTodosByOwner(owners: [_owner('o1', '学习')], todos: const []),
      isEmpty,
    );
  });

  test('默认分组也会参与分区，但标记为默认', () {
    final owners = [
      _owner('d', '自有任务', isDefault: true, kind: OwnerKind.personal),
      _owner('o1', '学习'),
    ];
    final groups = groupTodosByOwner(
      owners: owners,
      todos: [_todo('t1', 'd'), _todo('t2', 'o1')],
    );

    expect(groups.first.isDefault, isTrue);
    expect(groups.first.title, '自有任务');
  });

  test('默认分组的显示文案不重复类别名', () {
    final owner = buildDefaultOwner('main', now: _now);
    expect(ownerLabel(owner), '自有任务');

    final category = _owner('o1', '学习');
    expect(ownerLabel(category), '学习 · 自建');
  });
}
