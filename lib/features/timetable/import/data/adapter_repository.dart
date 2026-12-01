import 'package:flutter/services.dart';
import 'package:yaml/yaml.dart';

import '../models/school_models.dart';

/// 教务适配仓：**全部随包内置**在 `assets/warehouse/`，运行时不联网。
///
/// 数据来自 [拾光课程表适配仓库](https://github.com/ShiGuangSchedule/shiguang_warehouse)
/// （MIT），由 `tool/sync_warehouse.py` 同步；升级时重跑脚本即可，不需要改代码。
///
/// [forceRefresh] 参数保留是为了兼容既有调用点——本地资产没有"强制刷新"语义，
/// 重新读取也只会拿到同一份内容。
class AdapterRepository {
  AdapterRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const String assetRoot = 'assets/warehouse';

  Future<List<SchoolEntry>> loadSchools({bool forceRefresh = false}) async {
    final content = await _read('index/root_index.yaml');
    final document = loadYaml(content);
    final schoolsNode = document is Map ? document['schools'] : null;
    if (schoolsNode is! YamlList) {
      throw const FormatException('学校索引格式不正确');
    }

    final schools = <SchoolEntry>[];
    for (final item in schoolsNode) {
      if (item is! Map) continue;
      final id = _string(item['id']);
      final name = _string(item['name']);
      if (id.isEmpty || name.isEmpty) continue;
      schools.add(
        SchoolEntry(
          id: id,
          name: name,
          initial: _string(item['initial']),
          resourceFolder: _string(item['resource_folder']).isEmpty
              ? id
              : _string(item['resource_folder']),
        ),
      );
    }

    schools.sort((a, b) {
      final byInitial = a.initial.toUpperCase().compareTo(
        b.initial.toUpperCase(),
      );
      if (byInitial != 0) return byInitial;
      return a.name.compareTo(b.name);
    });
    return List.unmodifiable(schools);
  }

  Future<List<SchoolAdapter>> loadAdapters(
    SchoolEntry school, {
    bool forceRefresh = false,
  }) async {
    final content = await _read(
      'resources/${school.resourceFolder}/adapters.yaml',
    );
    final document = loadYaml(content);
    final adaptersNode = document is Map ? document['adapters'] : null;
    if (adaptersNode is! YamlList) {
      throw const FormatException('适配器索引格式不正确');
    }

    final adapters = <SchoolAdapter>[];
    for (final item in adaptersNode) {
      if (item is! Map) continue;
      final id = _string(item['adapter_id']);
      final name = _string(item['adapter_name']);
      if (id.isEmpty || name.isEmpty) continue;
      adapters.add(
        SchoolAdapter(
          adapterId: id,
          adapterName: name,
          category: _string(item['category']),
          assetJsPath: _string(item['asset_js_path']),
          importUrl: _string(item['import_url']),
          maintainer: _string(item['maintainer']),
          description: _string(item['description']),
        ),
      );
    }

    return List.unmodifiable(adapters);
  }

  Future<String> loadAdapterScript(
    SchoolEntry school,
    SchoolAdapter adapter, {
    bool forceRefresh = false,
  }) async {
    final assetPath = adapter.assetJsPath.isNotEmpty
        ? adapter.assetJsPath
        : '${adapter.adapterId}.js';

    return _read('resources/${school.resourceFolder}/$assetPath');
  }

  Future<String> _read(String relativePath) async {
    try {
      return await _bundle.loadString('$assetRoot/$relativePath');
    } catch (error) {
      throw AdapterRepositoryException(
        '内置适配器资源缺失：$relativePath（$error）',
      );
    }
  }

  String _string(Object? value) => value?.toString().trim() ?? '';
}

class AdapterRepositoryException implements Exception {
  const AdapterRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}
