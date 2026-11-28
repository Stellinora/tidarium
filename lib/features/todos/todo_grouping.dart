import '../owners/model/owner.dart';
import 'model/todo_item.dart';

/// 日程页上的一个分类分区。
class TodoGroup {
  const TodoGroup({
    required this.ownerId,
    required this.title,
    required this.todos,
    this.colorIndex,
    this.isDefault = false,
  });

  /// 归属 id；null 表示归属缺失，落到「未分类」。
  final String? ownerId;
  final String title;
  final List<TodoItem> todos;
  final int? colorIndex;
  final bool isDefault;

  int get activeCount => todos.where((todo) => !todo.completed).length;
}

/// 按归属把待办分组。
///
/// 分组顺序沿用 store 的归属排序（默认组在前，其余按名称）；
/// 找不到归属的待办统一归到末尾的「未分类」。没有待办的分组不返回。
List<TodoGroup> groupTodosByOwner({
  required List<TodoItem> todos,
  required List<Owner> owners,
}) {
  if (todos.isEmpty) return const [];

  final byOwner = <String, List<TodoItem>>{};
  final known = <String>{for (final owner in owners) owner.id};
  for (final todo in todos) {
    final key = known.contains(todo.ownerId) ? todo.ownerId : '';
    byOwner.putIfAbsent(key, () => <TodoItem>[]).add(todo);
  }

  final groups = <TodoGroup>[];
  for (final owner in owners) {
    final items = byOwner[owner.id];
    if (items == null || items.isEmpty) continue;
    groups.add(
      TodoGroup(
        ownerId: owner.id,
        title: owner.name,
        todos: List.unmodifiable(items),
        colorIndex: owner.colorIndex,
        isDefault: owner.isDefault,
      ),
    );
  }

  final orphans = byOwner[''];
  if (orphans != null && orphans.isNotEmpty) {
    groups.add(
      TodoGroup(
        ownerId: null,
        title: '未分类',
        todos: List.unmodifiable(orphans),
      ),
    );
  }

  return List.unmodifiable(groups);
}

/// 只有一个分区时没必要显示分区标题，直接平铺更像原来的样子。
bool shouldGroupTodos(List<TodoGroup> groups) => groups.length > 1;
