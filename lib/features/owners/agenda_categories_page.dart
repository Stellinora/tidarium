import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../timetable/course_palette.dart';
import '../timetable/timetable_providers.dart';
import '../todos/model/todo_item.dart';
import '../todos/todo_providers.dart';
import 'agenda_category_controller.dart';
import 'category_editor_dialog.dart';
import 'model/owner.dart';
import 'owner_providers.dart';

/// 日程分类管理：新建、改名、换色、删除。
///
/// 分类就是「归属」——一个待办只属于一个归属，日程页据此分区。
class AgendaCategoriesPage extends ConsumerWidget {
  const AgendaCategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profileId = ref.watch(timetableLibraryProvider).activeId;
    final ownersAsync = ref.watch(ownersProvider(profileId));
    final todos = ref.watch(todosProvider).value ?? const <TodoItem>[];

    return Scaffold(
      appBar: AppBar(title: const Text('日程分类')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref, profileId),
        icon: const Icon(Icons.add),
        label: const Text('新建分类'),
      ),
      body: ownersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('读取分类失败：$error')),
        data: (owners) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  '日程会按分类分区显示。没有分类的待办会落在默认分组里。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final owner in owners)
                _CategoryTile(
                  owner: owner,
                  count: todos.where((todo) => todo.ownerId == owner.id).length,
                  onEdit: owner.isDefault
                      ? null
                      : () => _edit(context, ref, owner),
                  onDelete: owner.isDefault
                      ? null
                      : () => _delete(context, ref, profileId, owner),
                ),
              if (owners.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: Text(
                    '还没有分类，点右下角新建一个。',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create(
    BuildContext context,
    WidgetRef ref,
    String profileId,
  ) async {
    final draft = await showCategoryEditorDialog(context);
    if (draft == null || !context.mounted) return;

    try {
      await ref
          .read(agendaCategoryControllerProvider)
          .create(
            profileId: profileId,
            name: draft.name,
            colorIndex: draft.colorIndex,
          );
      if (!context.mounted) return;
      _toast(context, '已新建「${draft.name}」');
    } on AgendaCategoryError catch (error) {
      if (!context.mounted) return;
      _toast(context, error.message);
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Owner owner,
  ) async {
    final draft = await showCategoryEditorDialog(
      context,
      title: '编辑分类',
      initialName: owner.name,
      initialColorIndex: owner.colorIndex,
    );
    if (draft == null || !context.mounted) return;

    try {
      await ref
          .read(agendaCategoryControllerProvider)
          .update(
            owner,
            name: draft.name == owner.name ? null : draft.name,
            colorIndex: draft.colorIndex,
          );
    } on AgendaCategoryError catch (error) {
      if (!context.mounted) return;
      _toast(context, error.message);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    String profileId,
    Owner owner,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除分类'),
        content: Text('「${owner.name}」下的待办会迁回默认分组，确定删除吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final moved = await ref
          .read(agendaCategoryControllerProvider)
          .remove(owner: owner, profileId: profileId);
      if (!context.mounted) return;
      _toast(context, moved > 0 ? '已删除，$moved 条待办迁回默认分组' : '已删除分类');
    } on AgendaCategoryError catch (error) {
      if (!context.mounted) return;
      _toast(context, error.message);
    }
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.owner,
    required this.count,
    required this.onEdit,
    required this.onDelete,
  });

  final Owner owner;
  final int count;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = courseColor(owner.colorIndex ?? 0, theme.brightness);
    final subtitle = [
      _sourceLabel(owner),
      if (count > 0) '$count 项待办',
    ].join(' · ');

    return ListTile(
      leading: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      title: Text(owner.name),
      subtitle: Text(subtitle),
      onTap: onEdit,
      trailing: onDelete == null
          ? null
          : PopupMenuButton<String>(
              tooltip: '更多',
              onSelected: (value) {
                if (value == 'edit') onEdit?.call();
                if (value == 'delete') onDelete?.call();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('编辑')),
                PopupMenuItem(value: 'delete', child: Text('删除')),
              ],
            ),
    );
  }

  String _sourceLabel(Owner owner) {
    if (owner.isDefault) return '默认分组';
    return switch (owner.origin) {
      OwnerOrigin.timetable => '来自课表',
      OwnerOrigin.import => '来自导入',
      OwnerOrigin.seed => '系统生成',
      OwnerOrigin.manual => owner.kind == OwnerKind.custom ? '自建分类' : '手动创建',
    };
  }
}
