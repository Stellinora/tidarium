# Tidarium · 时匣

一体化日程助手：把课程、待办、教务系统课表聚合为一张统一日程表。

Tidarium 由日耳曼语 `*tīdiz`（时间）与拉丁语 `-ārium`（容器/场所）构成，字面意为「时匣」。

[![License: GPL-3.0](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)

仓库：<https://github.com/Stellinora/tidarium>

## 状态

当前版本 `0.4.3+123`，开发分支 `demo`。

- [x] Android 工程可构建、可安装运行
- [x] 工程骨架：领域模型、存储接口、状态管理、基础 UI
- [x] 本地持久化（Drift + SQLite）与缓存优先 UI
- [x] 多课表：课程、作息、学期设置按课表隔离，支持主课表与删除迁移
- [x] 待办：带 DDL 的一次性任务、完成状态、逾期提示
- [x] 归属与标签：按课表隔离，支持同名课程合并
- [x] 教务导入：内置 JS 适配器 + 远程规则兜底，覆盖 1,941 所学校中的约 86%
- [x] 截屏 / 分享导入：OCR（视觉模型或本地 MLKit）→ 结构化 → 确认落库
- [x] ICS 导入导出、上课提醒
- [x] AI 服务：BYOK、OpenAI 兼容、能力检测与额度熔断
- [ ] 学习通 / MOOC 插件（`core/plugin` 路线仍为占位实现）
- [ ] 远程规则完整性校验（哈希 / 签名 / 白名单）

已知问题与债务清单见 [技术框架](docs/architecture.md) 第 18 节。

## 功能

| 模块 | 能力 |
| --- | --- |
| 课表 | 多课表、周次切换、作息时间编辑、字体与背景自定义、周末与地点显示策略 |
| 日程 | 今日课程、明日课程、待办（逾期置顶）；可自建分类，待办按分类分区显示 |
| 教务导入 | 搜索学校或走通用教务入口，WebView 内登录后由 JS 适配器抓取 |
| 图片导入 | 系统分享、相册、相机、粘贴；多图并行识别，OCR 与识图同时进行；识别结果逐条确认后才写入 |
| 导出 | ICS 导出按周展开并可带课前提醒；导入 ICS 覆盖课程、保留作息 |
| 提醒 | 上课前本地通知，21 天滚动排程，精确闹钟不可用时降级 |
| AI | 服务商预设、Key 存安全区、连通性 / OCR / 视觉能力检测 |

## 技术栈

| 层 | 选择 |
| --- | --- |
| UI | Flutter 3.47.7 / Dart 3.13.5 / Material 3 |
| 状态 | Riverpod 3.4.3（手写 `Notifier`，无代码生成） |
| 网络 | Dio 5.11.1 |
| 解析 | html 0.15.7 |
| 存储 | Drift 2.35 + SQLite（schema v2） |
| 凭证 | flutter_secure_storage 11.2.0 |
| 导入 | webview_flutter 4.14.1 + 打包内的 JS 适配器 |
| OCR | google_mlkit_text_recognition 1.0.3（本地）/ 多模态模型（BYOK） |
| 提醒 | flutter_local_notifications 22.3.3 + timezone 0.11.2 |
| Android | Gradle 9.3.1 / AGP 9.1.0 / Kotlin 2.4.0 / compileSdk 37 / minSdk 24 |

## 目录

```
lib/
  main.dart, app.dart          应用入口与根组件
  ui/theme.dart                Material 3 主题
  core/
    model/standard_event.dart  插件事件模型
    plugin/                    插件契约与注册中心
    auth/, sync/               认证与同步接口（暂未接线）
    ai/                        AI 客户端、配置、能力检测、本地 OCR
    db/                        Drift 数据库与各 store 实现
  plugins/
    chaoxing/, mooc/           数据源插件（占位）
  features/
    shell/                     三 Tab 外壳
    timetable/                 课表、作息、提醒、ICS
    timetable/import/          教务导入与 JS 适配器
    timetable/io/              ICS 导入导出
    home/                      今日 / 明日 / 待办
    todos/                     待办模型、存储与组件
    import/                    图片导入流水线与确认页
    intake/                    系统分享接入
    owners/, tags/             归属与标签
    profiles/                  课表生命周期与启动引导
    settings/                  设置、AI 服务、鸣谢
tool/
  school_library.py            学校库导出与批量检测
  *_adapter_test.mjs           教务适配器 JS 测试（node --test）
docs/
  architecture.md              技术框架（以当前代码为准）
  development.md               开发环境
basic.md                       插件与 AI 网关讨论稿
```

## 开发

依赖 Flutter stable、JDK 17+、Android SDK（platform 37、build-tools 36.0.0 或更高）。详细步骤见 [docs/development.md](docs/development.md)。

```bash
flutter pub get
flutter analyze
flutter test
node --test tool/qiangzhi_adapter_test.mjs tool/chengfang_adapter_test.mjs \
  tool/mtt_adapter_test.mjs tool/eams_adapter_test.mjs
flutter build apk --debug
flutter run
```

## 发布产物

Release 按 ABI 拆分（`--split-per-abi`），只需下载对应机型的一个包：

| 文件 | 适用 | 体积（实测） |
| --- | --- | --- |
| `Tidarium-vX.Y.Z-arm64-v8a.apk` | 绝大多数手机 | ~40 MB |
| `Tidarium-vX.Y.Z-armeabi-v7a.apk` | 较早的 32 位设备 | ~34 MB |

整包（不拆分）约 77 MB：ML Kit 的中文 OCR 引擎对每个 ABI 各带一份原生库，且其中 x86_64 那份只有模拟器用得上。

## 文档

- [技术框架](docs/architecture.md)
- [开发环境](docs/development.md)
- [插件与 AI 网关讨论稿](basic.md)

## 学校库与教务导入

- UI 只保留「搜索学校」和「通用教务系统」两个入口，不按数据来源划分。
- 学校库共 1,941 所，其中 1,672 所（86.1%）可映射到通用教务家族。
- 这 1,672 所所需规则**全部随包内置**：正方、青果、URP、超星直接内置上游通用脚本，强智、乘方、金智、树维 MTT / EAMS 与杭电为内置解析器。
- 另有 286 所使用上游按校适配，同样内置在 `assets/warehouse/`；全部规则由 `tool/sync_warehouse.py` 从上游同步，**运行时不联网拉取**。
- 剩余长尾（`shuwei_new`、`south_soft`、各校研究生系统等）提示暂不支持，可复制网址或走通用入口。
- `tool/school_library.py` 可导出学校清单、批量检测 URL、生成分类统计。

## 第三方数据

- `assets/wakeup_schools.json` 的学校名称、URL 与类型元数据来自
  [OpenWakeUp](https://github.com/LonelyMarch/OpenWakeUp) 的 `schools.json`。
  OpenWakeUp 以 AGPL-3.0-only 发布；Tidarium 仅使用事实性学校元数据，
  不包含其解析器代码。
- 通用教务适配脚本来自
  [拾光课程表适配仓库](https://github.com/ShiGuangSchedule/shiguang_warehouse)（MIT），
  整仓（索引 + 286 所按校 + 4 个通用家族，共 591 个文件）**原样内置**在
  `assets/warehouse/`，未做改写；升级时执行 `python tool/sync_warehouse.py` 重新同步。

## License

Tidarium is licensed under the [GNU General Public License v3.0](LICENSE).

分发修改版或 APK 时需同时提供对应源码，并保留本许可证与版权声明。
