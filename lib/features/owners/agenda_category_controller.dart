import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../todos/data/todo_store.dart';
import '../todos/todo_providers.dart';
import 'data/owner_store.dart';
import 'model/owner.dart';
import 'owner_providers.dart';

/// 分类相关的可读错误，界面直接展示 message。
class AgendaCategoryError implements Exception {
  AgendaCategoryError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 日程分类的写操作。
///
/// 分类复用「归属」这套数据：一个待办只属于一个归属，日程按归属分区，
/// 因此新建分类、改颜色、删除都只需要动 owners（删除时把待办迁回默认分组）。
class AgendaCategoryController {
  AgendaCategoryController({required this.owners, required this.todos});

  final OwnerStore owners;
  final TodoStore todos;

  Future<Owner> create({
    required String profileId,
    required String name,
    int? colorIndex,
  }) async {
    final trimmed = normalizeCategoryName(name);
    if (trimmed.isEmpty) throw AgendaCategoryError('分类名称不能为空');

    final existing = await owners.all(profileId);
    final normalized = normalizeCategoryKey(trimmed);
    if (existing.any(
      (owner) => normalizeCategoryKey(owner.name) == normalized,
    )) {
      throw AgendaCategoryError('已经有同名分类了');
    }

    final owner = buildCategoryOwner(
      profileId: profileId,
      name: trimmed,
      colorIndex: colorIndex,
    );
    await owners.upsert(owner);
    return owner;
  }

  /// 一次写入改名与颜色，避免用同一个旧对象连续 upsert 把前一次改动覆盖掉。
  Future<void> update(
    Owner owner, {
    String? name,
    int? colorIndex,
  }) async {
    var next = owner;
    if (name != null) {
      if (owner.isDefault) throw AgendaCategoryError('默认分组不能改名');
      final trimmed = normalizeCategoryName(name);
      if (trimmed.isEmpty) throw AgendaCategoryError('分类名称不能为空');
      next = next.copyWith(
        name: trimmed,
        // 改过名之后课表同步不再覆盖。
        nameCustom: true,
        updatedAt: DateTime.now(),
      );
    }
    if (colorIndex != null) {
      next = next.copyWith(colorIndex: colorIndex, updatedAt: DateTime.now());
    }
    await owners.upsert(next);
  }

  /// 删除分类：先把它下面的待办迁回默认分组，避免出现孤儿待办。
  Future<int> remove({required Owner owner, required String profileId}) async {
    if (owner.isDefault) throw AgendaCategoryError('默认分组不能删除');

    var fallback = await owners.findDefault(profileId);
    if (fallback == null) {
      fallback = buildDefaultOwner(profileId);
      await owners.upsert(fallback);
    }
    final moved = await todos.reassignOwner(
      fromOwnerIds: [owner.id],
      toOwnerId: fallback.id,
      profileId: profileId,
    );
    await owners.delete(owner.id);
    return moved;
  }
}

/// 去掉首尾空白并把连续空白折叠成一个空格。
String normalizeCategoryName(String raw) {
  return raw.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// 判重用：忽略大小写与空白。
String normalizeCategoryKey(String raw) {
  return normalizeCategoryName(raw).toLowerCase().replaceAll(' ', '');
}

final agendaCategoryControllerProvider = Provider<AgendaCategoryController>((
  ref,
) {
  return AgendaCategoryController(
    owners: ref.watch(ownerStoreProvider),
    todos: ref.watch(todoStoreProvider),
  );
});
