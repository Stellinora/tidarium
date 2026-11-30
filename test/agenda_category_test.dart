import 'package:flutter_test/flutter_test.dart';
import 'package:tidarium/features/owners/agenda_category_controller.dart';
import 'package:tidarium/features/owners/data/owner_store.dart';
import 'package:tidarium/features/owners/model/owner.dart';
import 'package:tidarium/features/todos/data/todo_store.dart';
import 'package:tidarium/features/todos/model/todo_item.dart';

final _now = DateTime(2026, 11, 28, 10);

TodoItem _todo(String id, String ownerId) {
  return TodoItem(
    id: id,
    title: '任务 $id',
    dueAt: DateTime(2026, 11, 30, 23, 59),
    createdAt: _now,
    updatedAt: _now,
    profileId: 'main',
    ownerId: ownerId,
  );
}

void main() {
  late InMemoryOwnerStore owners;
  late InMemoryTodoStore todos;
  late AgendaCategoryController controller;

  setUp(() async {
    owners = InMemoryOwnerStore(
      initial: [buildDefaultOwner('main', now: _now)],
    );
    todos = InMemoryTodoStore();
    await todos.upsert(_todo('t1', defaultOwnerId('main')));
    controller = AgendaCategoryController(owners: owners, todos: todos);
  });

  test('新建分类会落库并带上颜色', () async {
    final owner = await controller.create(
      profileId: 'main',
      name: '  学习  ',
      colorIndex: 3,
    );

    expect(owner.name, '学习');
    expect(owner.kind, OwnerKind.custom);
    expect(owner.colorIndex, 3);
    expect(await owners.findById(owner.id), isNotNull);
  });

  test('同名分类被拒绝（忽略大小写与空白）', () async {
    await controller.create(profileId: 'main', name: 'Study Plan');

    expect(
      () => controller.create(profileId: 'main', name: ' studyplan '),
      throwsA(isA<AgendaCategoryError>()),
    );
  });

  test('空名称被拒绝', () async {
    expect(
      () => controller.create(profileId: 'main', name: '   '),
      throwsA(isA<AgendaCategoryError>()),
    );
  });

  test('改名会标记 nameCustom，避免被课表同步覆盖', () async {
    final owner = await controller.create(profileId: 'main', name: '学习');
    await controller.update(owner, name: '课程学习', colorIndex: 4);

    final saved = await owners.findById(owner.id);
    expect(saved!.name, '课程学习');
    expect(saved.nameCustom, isTrue);
    expect(saved.colorIndex, 4);
  });

  test('默认分组不允许改名', () async {
    final fallback = await owners.findDefault('main');

    expect(
      () => controller.update(fallback!, name: '改个名'),
      throwsA(isA<AgendaCategoryError>()),
    );
  });

  test('删除分类时待办迁回默认分组', () async {
    final owner = await controller.create(profileId: 'main', name: '学习');
    await todos.upsert(_todo('t2', owner.id));
    await todos.upsert(_todo('t3', owner.id));

    final moved = await controller.remove(owner: owner, profileId: 'main');

    expect(moved, 2);
    expect(await owners.findById(owner.id), isNull);
    final remaining = await todos.all(profileId: 'main');
    expect(remaining, hasLength(3));
    expect(
      remaining.every((todo) => todo.ownerId == defaultOwnerId('main')),
      isTrue,
    );
  });

  test('默认分组不允许删除', () async {
    final fallback = await owners.findDefault('main');

    expect(
      () => controller.remove(owner: fallback!, profileId: 'main'),
      throwsA(isA<AgendaCategoryError>()),
    );
  });
}
