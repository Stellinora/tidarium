# Tidarium 技术框架

> 版本：0.5（2026-11-27）
> 代码状态：v0.4.0+120，分支 `demo`
> 讨论来源：[`basic.md`](../basic.md)

本文以**当前代码**为准。历史设计（P1 骨架、QuickJS 沙箱、JSONata 规则）见第 17 节「与早期设计的差异」。

## 1. 项目标识

| 项 | 值 |
| --- | --- |
| 产品名 | Tidarium / 时匣 |
| 定位 | 一体化日程助手（课程、待办、教务导入） |
| 仓库 | `Stellinora/tidarium` |
| License | GPL-3.0 |
| Dart 包名 | `tidarium` |
| Android applicationId | `io.github.stellinora.tidarium` |
| Debug applicationId | `io.github.stellinora.tidarium.debug` |
| 显示名 | 时匣 |
| 平台 | Android（Flutter，单平台起步） |
| 版本 | `0.4.0+120`（`pubspec.yaml`） |

命名：日耳曼语 `*tīdiz`（时间，英语 tide 同源）+ 拉丁语 `-ārium`（容器/场所），字面「盛放时间的匣子」。

## 2. 产品边界

做：

- 多课表管理：课程、作息时间、学期设置按课表隔离
- 本地待办：带 DDL 的一次性任务、完成状态、归属与标签
- 教务导入：从学校教务系统抓取课表（WebView + JS 适配器）
- 截屏/分享导入：图片 → OCR → 结构化 → 确认后落库
- ICS 导入导出、上课提醒
- 宿主层 AI：BYOK，OpenAI 兼容协议

不做：

- 不代提交作业/考试，不做自动答题
- 不动态下发原生代码（`.so` / `.dex`）
- 不在规则沙箱内持有云端 API Key
- 不绕过平台风控或验证码

## 3. 技术栈与版本

| 项 | 版本 | 来源 |
| --- | --- | --- |
| Flutter | 3.47.7 stable | `.fvmrc`、`.metadata` |
| Dart | 3.13.5 | `pubspec.yaml` (`sdk: ^3.13.5`) |
| Gradle | 9.3.1 | `android/gradle/wrapper` |
| AGP | 9.1.0 | `android/settings.gradle.kts` |
| Kotlin | 2.4.0 | 同上 |
| compileSdk | **37** | `maxOf(flutter.compileSdkVersion, 37)`，`receive_sharing_intent` 要求 ≥37 |
| minSdk | Flutter 默认（24 / Android 7.0） | 未覆盖 |
| JDK | 17+ | 编译目标 17 |
| Riverpod | 3.4.3 | 手写 `Notifier`，未使用代码生成 |
| Drift + SQLite | 2.35 + `sqlite3_flutter_libs` 0.6 | schema v2 |
| Dio | 5.11.1 | HTTP |
| html | 0.15.7 | DOM 解析 |
| webview_flutter | 4.14.1 | 教务导入 |
| google_mlkit_text_recognition | 1.0.3 | 本地 OCR |
| flutter_secure_storage | 11.2.0 | API Key |
| flutter_local_notifications | 22.3.3 + timezone 0.11.2 | 上课提醒 |
| image / image_picker | 4.5.4 / 1.2.4 | 图片预处理与选取 |
| receive_sharing_intent / share_plus | 1.9.0 / 13.3.1 | 系统分享进出 |

## 4. 分层

```
features/                 Presentation + 应用逻辑：页面、Provider、用例
        |
core/ai, core/db          Application/Data：AI 客户端、Drift 存储
        |
core/model                Domain：StandardEvent 等交换模型
        |
WebView, Dio, MLKit, SQLite   Platform
```

- 依赖方向由外向内；`core/model` 不依赖 Flutter。
- 业务模型（Course / TodoItem / Owner / Tag）放在各自 feature 的 `model/` 下，而非 `core/model`——这是当前实际结构，与早期「一切进 core」的设计不同。
- 存储一律走接口 + 双实现（`Drift*Store` / `InMemory*Store`），便于 widget 测试。

## 5. 目录与实现状态

```
lib/
  main.dart                         [x] 入口：存储装配、引导、分享接入、通知初始化
  app.dart                          [x] MaterialApp、明暗主题、中文本地化
  ui/theme.dart                     [x] Material 3 主题
  core/
    model/standard_event.dart       [x] 跨插件事件契约（当前无生产方）
    ai/llm_client.dart              [x] OpenAI 兼容客户端（文本 + 视觉）
    ai/ai_settings.dart             [x] 配置读写，Key 走 secure storage
    ai/provider_preset.dart         [x] OpenAI / DeepSeek / 智谱 / 自定义
    ai/probes.dart                  [x] 连通性、OCR、视觉能力检测
    ai/local_ocr.dart               [x] MLKit 本地 OCR
    ai/image_prep.dart              [x] 上传前预处理：转 JPEG、限制长边
    ai/ai_gateway.dart              [!] 接口与配额，网关实现未接线（见第 16 节）
    plugin/                         [!] 契约 + 注册中心，插件均为占位
    sync/, auth/                    [!] 骨架，无调用方
    db/app_database.dart            [x] Drift 8 张表，schema v2
    db/drift_event_store.dart       [x] 事件持久化
  plugins/chaoxing, mooc            [!] 占位：authenticate→expired，fetchEvents→[]
  features/
    shell/app_shell.dart            [x] 三 Tab：课表 / 日程 / 设置
    timetable/                      [x] 课表、多课表、作息、提醒、ICS、教务导入
    home/                           [x] 今日课程、明日课程、待办
    todos/                          [x] 待办模型、存储、组件
    import/                         [x] 截屏导入流水线、确认页
    intake/                         [x] 系统分享接入、调试页
    owners/                         [x] 归属、同名合并
    tags/                           [x] 标签
    profiles/                       [x] 课表生命周期、启动引导
    settings/                       [x] 设置、AI 服务、鸣谢
tool/
  school_library.py                 [x] 学校库导出与批量检测
  sync_warehouse.py                 [x] 同步上游适配仓并生成 pubspec 资产清单
  *_adapter_test.mjs                [x] 4 个教务适配器 JS 测试（node --test）
assets/
  wakeup_schools.json               [x] 1,941 所学校元数据
  warehouse/                        [x] 拾光适配仓整包（591 文件 / 4.4 MB）
  diagnostics/                      [x] OCR 与视觉能力检测样例图
docs/
  architecture.md                   技术框架（本文）
  development.md                    开发环境
  import.md                         教务导入与学校库
  release.md                        发布流程与包体积
```

## 6. 领域模型

### 6.1 StandardEvent（插件交换格式）

```dart
class StandardEvent {
  final String id;          // 去重键，建议 "<source>:<platform-id>"
  final EventType type;     // assignment / course / online_session
  final String title;
  final DateTime? dueTime;
  final String source;
}
```

- JSON 里线上课写作 `online_session`，Dart 枚举名 `onlineSession`。
- `EventType.parse` 对未知值回落 `assignment`。
- 入库按 `id` upsert；时间统一存 UTC，展示层转本地时区。
- **现状**：`standard_events` 表与 `eventsProvider` 已通电，首页日程也会读取，但没有任何插件写入（见第 16 节）。

### 6.2 课表

```dart
class TimetableData {
  final String id;
  final TimetableConfig config;   // 名称、学期开始、总周数、显示项、字号、背景、提醒
  final List<TimeSlot> timeSlots; // 节次 → 起止分钟 + 可选别名
  final List<Course> courses;     // day(1-7) + startSection..endSection + weeks + 颜色
}

class TimetableLibrary {
  final String activeId;          // 当前查看
  final String primaryId;         // 主课表：新任务默认归属、删除迁移落点
  final List<TimetableData> timetables;
}
```

- 学期未设置或越界时，`TodayAgendaStatus` 为 `noSemester` / `beforeSemester` / `afterSemester`，界面给出对应提示而不是空表。
- 课表库序列化到 `timetable_payloads`，JSON `version: 3`；v1 单课表文件在 `TimetableLibrary.fromJson` 内自动升级。

### 6.3 待办

```dart
class TodoItem {
  final String id;
  final String title;
  final String note;
  final DateTime dueAt;     // 必填
  final String source;
  final bool completed;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String profileId;   // 所属课表
  final String ownerId;     // 所属归属
}
```

### 6.4 归属与标签

- `OwnerKind`：`course` / `onlineCourse` / `studentUnion` / `club` / `personal` / `other` / `custom`。
- **日程分类就是归属**：一个待办只属于一个归属，日程页按归属分区，所以「用户自建分类」不需要新表，存成 `kind = custom` 的归属即可（名称 + 颜色）。
- 网课归属必须带 `OnlinePlatform`（学习通、MOOC、智慧树、学堂在线、其他），其他类型必须为空——由 `validateOwnerPlatform` 强制。
- 每个课表有且只有一个默认归属（`isDefault`，SQLite 部分唯一索引保证）。
- `OwnerRef` 目前只用于 `course`，把课程与其归属绑定。
- `Tag` 归一化规则：去首尾空白、折叠内部空白、全角转半角、转小写；同一课表内 `nameNorm` 唯一，跨课表可重名。
- 归属与标签都按 `profileId` 隔离，删除课表时按策略迁移或一并删除。

## 7. 多课表

- `TimetableLibraryController`（`Notifier`）统一改写库，`_pendingSave` 串行化写盘，避免并发覆盖。
- 删除策略（`ProfileDeleteStrategy`）：
  - `migrateToPrimary`：待办迁到主课表默认归属，标签按名字在目标课表复用或新建；
  - `deleteAll`：待办、归属、标签一并删除。
- 剩余最后一张课表时拒绝删除。
- 启动时 `StorageBootstrap` 幂等补齐：为每张课表建默认归属，回填 v1 待办的 `profileId` / `ownerId`。
- `OwnerSync` 从课程生成归属（`origin: timetable`），用户改名后置 `nameCustom`，后续同步不再覆盖。

## 8. 待办视图

- 首页：今日课程 / 明日课程 / 待办事项（逾期置顶，其次按 DDL，已完成沉底）。
- 排序规则见 `todo_filters.dart`：未完成优先 → 逾期优先 → `dueAt` 升序 → `createdAt` 升序。
- **按分类分区**：`groupTodosByOwner` 把待办按 `ownerId` 分组，分组顺序沿用归属排序（默认组在前，其余按名称）；归属缺失或已归档的待办落到末尾的「未分类」；没有待办的分组不显示。
- 只有一个分区时保持平铺（标题仍是「待办事项」），避免多出一个无意义的标题。
- 分类在「日程分类」页新建（名称 + 颜色），也可以在待办编辑器里就地新建；删除分类时其待办迁回默认分组。
- 默认分组（`isDefault`）不可改名、不可删除。

## 9. 教务导入

### 9.1 两条通路

| 通路 | 入口 | 适配器来源 | 学校数 |
| --- | --- | --- | --- |
| 内置脚本 | 搜索学校 → 命中家族 | 4 个通用家族用上游原样脚本；强智 / 乘方 / 金智 / 树维 / 杭电用 `adapters/*.dart` | 1,672 |
| 按校脚本 | 搜索学校 → 命中拾光按校条目 | `assets/warehouse/resources/<学校>/`，与通用家族同一套资产 | 286 |
| 通用教务 | 通用教务系统 → 选一个通用家族 | 内置的通用家族资产 | 取决于所选家族 |

**整个适配仓随包内置**：`assets/warehouse/`（索引 + 286 所按校 + 4 个通用家族，共 591 个文件、4.4 MB），由 `tool/sync_warehouse.py` 从上游同步，App 运行时不联网拉规则。升级时重跑脚本，不改代码。

上游 `shiguang_warehouse` 目前只保留 4 个「通用家族」脚本（正方、青果、URP、超星）与 286 个按校适配，**强智 / 乘方 / 树维 / 杭电的家族通用脚本已被官方移除**——这就是这 5 个家族需要自研解析器的原因。

学校库 `assets/wakeup_schools.json` 共 **1,941** 所，其中 **1,672 所（86.1%）** 能映射到下列家族：

| 家族 | type 集合 | 学校数 | 内置脚本 |
| --- | --- | --- | --- |
| 正方 | `zf` | 791 | ✗ 远程 |
| 强智 | `qz*`、`jlict_qz_old` | 366 | ✓ |
| 青果 | `kingo_new` | 159 | ✗ 远程 |
| 金智 | `jz` | 89 | ✓（复用 MTT） |
| 树维 EAMS | `xatu_shuwei` 等 6 种 | 76 | ✓ |
| 超星 | `login_chaoxing` | 72 | ✗ 远程 |
| 乘方 | `cf`、`cf_new` | 50 | ✓ |
| URP | `urp`、`urp_new` | 50 | ✗ 远程 |
| 树维 MTT | `shuwei_m` | 19 | ✓ |

杭州电子科技大学（`hdu.edu.cn`）走专门的内置适配器，按域名/校名特判。

未覆盖的长尾（约 269 所，如 `shuwei_new`、`south_soft`、各校研究生系统）在 UI 上提示「暂不支持」，可复制网址或改用通用入口。

### 9.2 运行时

1. `UnifiedSchoolSelectionPage`（搜索学校）得到 `WakeUpSchool` 并解析出 `WakeUpFamily`；或从「通用教务系统」进入 `SchoolSelectionPage.generic` 直接选家族。
2. `resolveWakeUpImportTarget` 决定用内置脚本还是拉远程 `adapters.yaml` + `.js`。
3. `WebImportPage` 用 `webview_flutter` 打开登录页，注入 `shiguangBridgeInitJs` 建立 JS ↔ Dart 通道。
4. 适配器 JS 在 WebView 内 fetch 教务页面、解析 HTML，通过 `saveImportedCourses` / `saveCourseConfig` / `savePresetTimeSlots` / `saveComboSchedule` 回传。
5. `ImportPayload` 校验并落库：课程必换；学期（开始日期、总周数、首日、默认时长）与节次表仅在适配器回传时覆盖，未提供的字段保留原值；节次表要求编号连续、无重叠。课程 id 由「序号 + 名称 + 星期 + 节次 + 周次」做 FNV 哈希，重复导入可稳定覆盖。

### 9.3 适配器测试

`tool/*.mjs` 从 `adapters/*.dart` 里切出 `r'''…'''` 字符串，用 `node --test` 跑纯 JS 逻辑（不依赖 WebView）。CI 已接入。

## 10. 截屏 / 分享导入

```
系统分享 / 相册 / 相机 / 粘贴
        ↓  ShareIntakeService（最多 3 张，前 8KB FNV-1a 去重）
    ImageIntake
        ↓  ImagePrep.shrink（统一转 JPEG；长边 >1600 时缩放，质量 85）
   OCR（二选一）
   ├─ 视觉模型 completeVision（配额内，失败换编码重试）
   └─ 本地 MLKit LocalOcrEngine
        ↓  进程内 OCR 文本缓存（图片 + 模型签名）
   结构化
   ├─ 已配置文本模型 → ImportParser（LLM 抽取，最多 10 条）
   └─ 未配置 → rule_parser 规则解析（正则 + 关键词）
        ↓  ImportDraft（标题、时间、类型、归属、材料、置信度、警告）
   ImportConfirmPage（逐条勾选、可改时间、低置信度提示）
        ↓  DraftCommitter
   todos + todo_tags（去重、冲突计数、归属回退）
```

关键约定：

- **多张图全并行**（上限 3 张）：每张图独立走完自己的流水线；本地 OCR 每次使用独立临时文件，避免并发互踩。
- **OCR 与识图并行**（确认页默认开启）：一边 OCR（端上 MLKit 优先，本地免费；不可用时才走云端），一边让视觉模型直接返回 `{"items": [...]}`。识图成功就直接用；没给 JSON 或报错则用已经跑完的 OCR 文本做抽取或规则解析。等待时间从「OCR + 抽取」两次往返相加压到两者取较大值，且端上并行不产生额外的云端调用。
- **图片预处理在后台 isolate**：解码、缩放、转 JPEG 都不占用主 isolate，多张图能真正用满多核。
- **草稿不直接落库**，必须用户在确认页勾选。
- 去重键 = 归一化标题 + 分钟级时间；与已有待办同分钟只计 `conflicts`，不阻断。
- 没有时间的草稿默认跳过（`skippedNoTime`），用户显式选择「按今天 23:59 写入」才补齐。
- 归属解析顺序：模型给的 id → 同类唯一归属 → 默认归属；模型编造的 id 会被清空并标「归属待选」。
- 置信度 < 0.6 标记为低置信度。

## 11. AI 层

- 协议：OpenAI 兼容 `POST {baseUrl}/chat/completions`；`normalizeBaseUrl` 去尾斜杠、缺版本段补 `/v1`。
- 预设：OpenAI、DeepSeek、智谱 GLM（`/models` 支持不完整，模型名手填）、自定义（vLLM / Ollama / OneAPI）。
- 模型分三类，可分别填写：`textModel`（抽取）、`fastModel`（优先用于抽取）、`visionModel`（读图）。
- 配置落 `ai_settings.json`（非敏感）；Key 只进 `flutter_secure_storage`，界面回显 `••••尾号`。
- 配额 `AiQuota`：单次运行 20 次、每分钟 5 次；导入页按批量放宽到每分钟 `max(20, 图片数 × 4)`，避免并行时被自身配额拦下。
- 能力检测 `AiProbes`：连通性（`ping`，`max_tokens: 1`）、OCR（走本地 MLKit 或多模态模型）、视觉（样例图）。
- 视觉请求的兼容处理：先用 `data:` URL，被 400 拒绝或返回空内容时换裸 base64 重试一次；`finish_reason` 会写进错误信息便于排查。
- **注意**：`OcrMode`（`visionModel` / `external` / `auto`）与 `externalOcrUrl` 已进配置与界面，但导入流水线尚未消费——实际判断只有「配置了视觉模型就走视觉，否则走本地 MLKit」。独立 OCR 服务与自动回退待实现。

## 12. 上课提醒

- 通道 `course_reminders`（高重要性），图标 `ic_stat_course`。
- 排程窗口：从当前时刻起 **21 天**，最多 **500** 条；`reminderMinutesBefore` 默认 10 分钟。
- 每次排程先 `cancelAll()` 再重排，通知 id 由 `courseId + 起止时间` 哈希得到。
- 有精确闹钟权限用 `exactAllowWhileIdle`，否则降级 `inexactAllowWhileIdle`；设置页提供精确闹钟、电池优化、自启动三项引导。
- 时区：通过 MethodChannel 取系统时区，取不到回落 `Asia/Shanghai`。
- 触发时机：App 启动、`timetableLibraryProvider` 变更、`AppLifecycleState.resumed`。

## 13. ICS

- 导出：按周展开为单个 `VEVENT`（不依赖 RRULE），要求已设置学期开始日期；可选课前提醒 `VALARM`；支持保存文件或系统分享。
- 导入：解析 `VEVENT`，按「课程名 + 教师」归组并合并周次，预览后覆盖当前课表的课程，作息时间保持不变。

## 14. 数据

```sql
standard_events(id PK, type, title, due_time, source, raw_json, fetched_at)
todos(id PK, title, note, due_at, source, completed, completed_at,
      created_at, updated_at, profile_id, owner_id)
owners(id PK, profile_id, kind, name, platform, origin, name_custom,
       color_index, is_default, archived, created_at, updated_at)
owner_refs(owner_id, profile_id, ref_type, ref_id)          PK(ref_type, ref_id)
tags(id PK, profile_id, name, name_norm, color_index, archived, created_at, updated_at)
                                                            UNIQUE(profile_id, name_norm)
todo_tags(todo_id, tag_id)                                  PK(todo_id, tag_id)
timetable_payloads(id PK, payload_json, updated_at)
plugin_state(plugin_id PK, auth_state, last_sync_at, cursor)
```

- schema `version: 2`；`from < 2` 迁移建 owners/owner_refs/tags/todo_tags，并给 todos 加 `profile_id`、`owner_id`。
- 索引：`todos(profile_id, due_at)`、`owners(profile_id, kind)`、`owner_refs(profile_id)`、`todo_tags(tag_id)`，以及 `owners(profile_id) WHERE is_default = 1` 的唯一索引。
- 数据库文件：应用支持目录下 `tidarium.sqlite`。
- 代码生成：改表后执行 `dart run build_runner build`，`app_database.g.dart` 需一并提交。
- 缓存优先：UI 只读 store；网络同步（教务导入）是显式用户动作，不是后台轮询。

## 15. 安全与合规

- 不使用动态原生代码或热更新 APK。
- API Key 只在宿主层，不进日志、不回填完整值。
- 远程规则（教务适配器）当前**没有**哈希或签名校验（见第 18 节），加载自 `raw.githubusercontent.com` / `gitee.com`，本地缓存于 `adapter_repo/`。
- 清单中 `android:usesCleartextTraffic="true"`：部分学校教务系统仅提供 HTTP，实际需要明文流量；代价是远程适配器与 AI Base URL 也允许 HTTP，使用自定义端点时需用户自辨。
- 权限：`INTERNET`、`POST_NOTIFICATIONS`、`VIBRATE`、`RECEIVE_BOOT_COMPLETED`、`SCHEDULE_EXACT_ALARM`、`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`。
- 只读聚合，不代提交；设置页展示鸣谢与数据来源。

## 16. 插件系统现状

契约（`core/plugin/plugin.dart`）保留：`PluginManifest`、`PluginPermission`（network / aiCloud / aiLocal / submitActions）、`AuthState`（unknown / valid / expired / kicked）、`DataSourcePlugin.authenticate()` + `fetchEvents()`。

- `PluginRegistry` 静态注册 `ChaoxingPlugin`、`MoocPlugin`，但两者 `authenticate()` 直接返回 `expired`、`fetchEvents()` 返回空列表，且只在设置页只读展示。
- `SyncScheduler`（并发 3、异常隔离）与 `AuthManager` 没有调用方。
- `AiGateway` / `AiRequest` / `AiRoute` 是早期接口，实际链路走 `LlmClient` + `AiQuota`。

**结论**：当前真正在用的「插件化」是教务导入的 JS 适配器（第 9 节），不是 `core/plugin` 这套 Dart 契约。两条线未来应合并——把教务适配器视为 `DataSourcePlugin` 的一种实现，或明确删除未接线的 Dart 骨架。

## 17. 与早期设计的差异

| 早期设计 | 现状 | 原因 |
| --- | --- | --- |
| 内嵌 WebView 截获 Cookie 存 Keychain | 未实现；登录态留在 WebView 内，不落盘 | 教务系统多为表单登录，复用会话即可 |
| JSONata 声明式规则（P4 L1） | 未实现 | 直接跳到 JS |
| QuickJS 沙箱（P4 L2） | 改用 WebView 内 JS | 无需额外解释器依赖，天然隔离在渲染进程 |
| 并发池后台静默同步 | 未实现；教务导入是显式动作 | 没有需要轮询的数据源 |
| 本地 1.5B 模型（llama.cpp FFI） | 未实现；本地侧只有 MLKit OCR | 体积与集成成本 |
| 规则热更新带哈希/签名校验 | 规则仓库可更新，但**无校验** | 待补（见第 18 节） |

## 18. 已知债务

1. **远程规则无完整性校验**：从 GitHub/Gitee 拉 JS 直接执行，且 bridge 暴露写入类 API；至少需要版本固定 + 哈希白名单 + 首次确认。
2. **明文流量全开**：`usesCleartextTraffic` 为全局开关，建议收窄为 network security config + 域名白名单。
3. **未接线的骨架**：`AiGateway`、`core/plugin`、`SyncScheduler`、`AuthManager`、`standard_events` 无生产方。要么接线，要么删除。
4. **启动路径同步阻塞**：`main()` 在 `runApp` 前串行完成开库、迁移、`StorageBootstrap`、`OwnerSync`、通知初始化，多课表时首帧延迟明显。
5. **格式漂移**：按 Dart 3.13 的 `dart format` 口径，约三分之一文件会被改写；CI 未设格式门禁。
6. **标签映射待核**：`kingo_new` 归为青果、`jz` 归为金智，与政务系统命名习惯（kingosoft=金智、青果=qingguo）可能交叉，影响显示文案。
7. **OCR 模式配置未消费**：`OcrMode` 与 `externalOcrUrl` 能在设置页选择，但导入流水线仍只按「有无视觉模型」二分。

## 19. 里程碑

| 阶段 | 内容 | 状态 |
| --- | --- | --- |
| P0 | Android 构建与运行 | 完成 |
| P1 | 工程骨架 | 完成 |
| P2 | Drift 持久化 + 缓存优先 UI + 待办 | 完成 |
| — | 多课表、主课表、删除迁移 | 完成（超出原计划） |
| — | 教务导入（1941 校库 / 9 家族 / 1,672 校覆盖） | 完成 |
| — | 截屏分享导入（OCR + LLM/规则抽取） | 完成 |
| — | 归属与标签、同名合并 | 完成 |
| — | ICS 导入导出、上课提醒 | 完成 |
| P3 | 学习通 / MOOC 插件（`core/plugin` 路线） | 未开始，与教务导入路线待合并 |
| P4 | 规则沙箱（QuickJS 或收敛 WebView 方案） | 部分以 WebView 实现 |
| P5 | AI 网关（结构化链路） | 已由 `LlmClient` 实现；`AiGateway` 接口待清理 |
| P6 | 规则仓库热更新 | 有下载无校验 |

## 20. 决策记录

| 编号 | 决策 | 理由 |
| --- | --- | --- |
| D1 | Flutter 单栈 | 模型与插件生态一致 |
| D2 | 命名 Tidarium，包名 `io.github.stellinora.tidarium` | 唯一且避开保留字 |
| D3 | 先定义 store 接口再接 Drift | 骨架期避免代码生成，便于测试 |
| D4 | Riverpod + 手写 Notifier | 不用代码生成，减少构建步骤 |
| D5 | 规则层最终选 JS，不引入 Lua | 生态与可读性 |
| D6 | AI 先云 BYOK | 本地模型成本高 |
| D7 | 不上架 Play | 避免审核与签名约束 |
| D8 | 教务适配器复用拾光（MIT）的 JS 规则，内置 5 个家族 + 远程兜底 | 覆盖优先，避免从零维护 1941 所 |
| D9 | 归属与标签按课表隔离 | 多学期/多身份切换时互不污染 |
| D10 | 待办、归属、标签全部走「接口 + Drift/内存双实现」 | widget 测试无需真实数据库 |
| D11 | 导入必须经确认页，草稿不直接落库 | 识别结果不可信，避免脏数据 |
| D12 | 无时间的草稿默认丢弃 | 误记到今天比漏记更糟 |

## 21. 验收

```bash
flutter pub get
flutter analyze
flutter test
node --test tool/qiangzhi_adapter_test.mjs tool/chengfang_adapter_test.mjs \
  tool/mtt_adapter_test.mjs tool/eams_adapter_test.mjs
flutter build apk --debug
```

环境搭建见 [`development.md`](development.md)。
