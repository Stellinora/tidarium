import 'package:flutter/material.dart';

import '../timetable/course_palette.dart';

/// 分类编辑结果。是否真的写入由调用方决定（新建或改名）。
class CategoryDraft {
  const CategoryDraft({required this.name, this.colorIndex = 0});

  final String name;
  final int colorIndex;
}

/// 新建/编辑日程分类的对话框：名称 + 颜色。
Future<CategoryDraft?> showCategoryEditorDialog(
  BuildContext context, {
  String title = '新建分类',
  String initialName = '',
  int? initialColorIndex,
}) {
  return showDialog<CategoryDraft>(
    context: context,
    builder: (dialogContext) => _CategoryEditorDialog(
      title: title,
      initialName: initialName,
      initialColorIndex: initialColorIndex ?? 0,
    ),
  );
}

class _CategoryEditorDialog extends StatefulWidget {
  const _CategoryEditorDialog({
    required this.title,
    required this.initialName,
    required this.initialColorIndex,
  });

  final String title;
  final String initialName;
  final int initialColorIndex;

  @override
  State<_CategoryEditorDialog> createState() => _CategoryEditorDialogState();
}

class _CategoryEditorDialogState extends State<_CategoryEditorDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  late int _colorIndex = normalizeColorIndex(widget.initialColorIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final canSave = _controller.text.trim().isNotEmpty;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: 16,
              decoration: const InputDecoration(
                labelText: '分类名称',
                hintText: '例如：学习、社团、生活',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_controller.text.trim().isNotEmpty) _submit();
              },
            ),
            const SizedBox(height: 4),
            Text('颜色', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var index = 0; index < courseColors.length; index += 1)
                  _ColorSwatch(
                    color: courseColor(index, brightness),
                    selected: index == _colorIndex,
                    onTap: () => setState(() => _colorIndex = index),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: canSave ? _submit : null,
          child: const Text('保存'),
        ),
      ],
    );
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(
      CategoryDraft(name: name, colorIndex: _colorIndex),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(color: theme.colorScheme.onSurface, width: 2.5)
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check,
                size: 16,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
              )
            : null,
      ),
    );
  }
}
