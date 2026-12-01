import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'adapter_selection_page.dart';
import 'import_providers.dart';
import 'models/school_models.dart';

enum SchoolLibraryMode { all, shiguang, generic }

class SchoolSelectionPage extends ConsumerStatefulWidget {
  const SchoolSelectionPage({super.key, this.mode = SchoolLibraryMode.all});

  final SchoolLibraryMode mode;

  @override
  ConsumerState<SchoolSelectionPage> createState() =>
      _SchoolSelectionPageState();
}

class _SchoolSelectionPageState extends ConsumerState<SchoolSelectionPage> {
  List<SchoolEntry> _schools = const [];
  var _loading = true;
  String? _error;
  var _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final schools = await ref
          .read(adapterRepositoryProvider)
          .loadSchools(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _schools = schools;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<SchoolEntry> get _sourceSchools {
    return switch (widget.mode) {
      SchoolLibraryMode.all => _schools,
      SchoolLibraryMode.shiguang =>
        _schools
            .where((school) => !_isGenericSchool(school))
            .toList(growable: false),
      SchoolLibraryMode.generic =>
        _schools.where(_isGenericSchool).toList(growable: false),
    };
  }

  List<SchoolEntry> get _filteredSchools {
    final query = _query.trim().toLowerCase();
    final source = _sourceSchools;
    if (query.isEmpty) return source;
    return source
        .where((school) {
          return school.name.toLowerCase().contains(query) ||
              school.initial.toLowerCase().contains(query) ||
              school.id.toLowerCase().contains(query);
        })
        .toList(growable: false);
  }

  String get _title {
    return switch (widget.mode) {
      SchoolLibraryMode.all => '选择学校',
      SchoolLibraryMode.shiguang => '拾光学校库',
      SchoolLibraryMode.generic => '通用教务系统',
    };
  }

  String get _note {
    return switch (widget.mode) {
      SchoolLibraryMode.all => '适配器随包内置（来自拾光课程表仓库，MIT），无需联网加载。',
      SchoolLibraryMode.shiguang => '适配器随包内置（来自拾光课程表仓库，MIT），无需联网加载。',
      SchoolLibraryMode.generic => '选择教务系统类型，登录学校网页后再执行导入。',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_title),
        actions: [
          IconButton(
            tooltip: '刷新适配器仓库',
            onPressed: _loading ? null : () => _load(forceRefresh: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: '搜索学校名称、拼音首字母或 ID',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 14,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildContent(theme)),
        ],
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _load(forceRefresh: true),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    final schools = _filteredSchools;
    if (schools.isEmpty) {
      return Center(
        child: Text(
          _query.isEmpty ? '仓库里还没有学校' : '没有找到匹配的学校',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    if (widget.mode == SchoolLibraryMode.generic) {
      final generic = [...schools]
        ..sort(
          (a, b) => _genericSchoolIds
              .indexOf(a.id)
              .compareTo(_genericSchoolIds.indexOf(b.id)),
        );
      return _buildEntries(theme, generic);
    }

    if (_query.trim().isNotEmpty) {
      return _buildEntries(theme, schools);
    }

    final generic = widget.mode == SchoolLibraryMode.all
        ? schools.where(_isGenericSchool).toList()
        : <SchoolEntry>[];
    generic.sort(
      (a, b) => _genericSchoolIds
          .indexOf(a.id)
          .compareTo(_genericSchoolIds.indexOf(b.id)),
    );
    final tools = schools
        .where((school) => school.id == _toolsSchoolId)
        .toList(growable: false);
    final others = schools
        .where(
          (school) => !_isGenericSchool(school) && school.id != _toolsSchoolId,
        )
        .toList(growable: false);

    final entries = <Object>[
      if (generic.isNotEmpty) '通用教务系统',
      ...generic,
      if (tools.isNotEmpty) '通用工具',
      ...tools,
      if (others.isNotEmpty) '全部学校',
      ...others,
    ];

    return _buildEntries(theme, entries);
  }

  Widget _buildEntries(ThemeData theme, List<Object> entries) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        if (entry is String) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
            child: Text(
              entry,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }

        final school = entry as SchoolEntry;
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: CircleAvatar(
            child: Text(
              school.initial.isEmpty
                  ? school.name.substring(0, 1)
                  : school.initial.substring(0, 1),
            ),
          ),
          title: Text(school.name),
          subtitle: Text(school.id),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AdapterSelectionPage(school: school),
            ),
          ),
        );
      },
    );
  }

  static const _genericSchoolIds = [
    'zhengfang_jiaowu',
    'chaoxing_jiaowu',
    'qingguo_jiaowu',
    'urp_jiaowu',
  ];

  static const _toolsSchoolId = 'GLOBAL_TOOLS';

  bool _isGenericSchool(SchoolEntry school) {
    return _genericSchoolIds.contains(school.id);
  }
}
