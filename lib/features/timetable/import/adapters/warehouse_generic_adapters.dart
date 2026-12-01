import 'package:flutter/services.dart';

import '../models/wakeup_school.dart';

/// 随包内置的「通用家族」教务脚本。
///
/// 源码来自 [拾光课程表适配仓库](https://github.com/ShiGuangSchedule/shiguang_warehouse)
/// （MIT），文件原样引入、不做改写；`adapters.yaml` 里的 adapter_id / 说明也一并照抄，
/// 这样升级时只需替换 `assets/warehouse/` 下的文件，不用再维护手写 JS。
class WarehouseGenericAdapter {
  const WarehouseGenericAdapter({
    required this.assetPath,
    required this.adapterId,
    required this.adapterName,
    required this.maintainer,
    required this.description,
  });

  final String assetPath;
  final String adapterId;
  final String adapterName;
  final String maintainer;
  final String description;

  Future<String> loadScript() => rootBundle.loadString(assetPath);
}

/// 家族 → 内置脚本。未列出的家族（强智、乘方、金智、树维、杭电）
/// 上游已不再提供通用脚本，继续使用 `adapters/*.dart` 里的实现。
const Map<WakeUpFamily, WarehouseGenericAdapter> warehouseGenericAdapters = {
  WakeUpFamily.zhengfang: WarehouseGenericAdapter(
    assetPath: 'assets/warehouse/resources/zhengfang_jiaowu/zhengfang_01.js',
    adapterId: 'zhengfang_01',
    adapterName: '正方教务html通用获取',
    maintainer: '星河欲转',
    description: '输入教务网址，登录，切换到个人课表页面点击执行导入',
  ),
  WakeUpFamily.qingguo: WarehouseGenericAdapter(
    assetPath: 'assets/warehouse/resources/qingguo_jiaowu/qingguo_01.js',
    adapterId: 'qingguo_01',
    adapterName: '青果教务html通用获取',
    maintainer: '星河欲转',
    description: '输入教务网址，登录，切换到个人课表页面点击执行导入',
  ),
  WakeUpFamily.urp: WarehouseGenericAdapter(
    assetPath: 'assets/warehouse/resources/urp_jiaowu/urp_01.js',
    adapterId: 'urp_01',
    adapterName: 'URP教务通用获取',
    maintainer: '星河欲转',
    description: '输入教务网址，登录，切换到个人课表页面点击执行导入',
  ),
  WakeUpFamily.chaoxing: WarehouseGenericAdapter(
    assetPath: 'assets/warehouse/resources/chaoxing_jiaowu/chaoxing.js',
    adapterId: 'chaoxing',
    adapterName: '超星教务系统',
    maintainer: 'b1n23',
    description: '超星教务系统理论通用，输入教务网址，登录后点击执行导入',
  ),
};
