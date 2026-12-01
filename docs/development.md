# 开发环境

项目按标准 Flutter Android 工程组织，不依赖特定机器、目录布局或私有工具链。

## 依赖

- Flutter stable（项目固定 3.47.7；`.fvmrc` 可选）
- JDK 17 或更高（Gradle / AGP 要求）
- Android SDK：`platform-tools`、`platforms/android-37`、`build-tools/36.0.0` 或更高
- 可选：Android Emulator + API 36 system image
- 可选：NDK 28.2.13676358（引入原生插件时需要）
- 可选：Node.js 18+（运行 `tool/*.mjs` 适配器测试）

> compileSdk 为 37：`android/app/build.gradle.kts` 用 `maxOf(flutter.compileSdkVersion, 37)`，因为 `receive_sharing_intent` 要求不低于 37。minSdk 沿用 Flutter 默认值（24）。

## 环境变量

```text
ANDROID_HOME=<Android SDK 路径>
JAVA_HOME=<JDK 路径>
PATH=%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\emulator;%PATH%
```

Linux/macOS 使用对应的 `export` 写法。

## 安装 SDK 组件

新版 cmdline-tools 使用 `/` 分隔，旧版使用 `;`：

```bash
# 新版
sdkmanager --install "platform-tools" "platforms/android-37" "build-tools/36.0.0"

# 旧版
sdkmanager "platform-tools" "platforms;android-37" "build-tools;36.0.0"
```

NDK 仅在引入原生插件时需要：

```bash
sdkmanager --install "ndk/28.2.13676358"   # 新版
sdkmanager "ndk;28.2.13676358"             # 旧版
```

旧版 sdkmanager 需要接受许可：

```bash
sdkmanager --licenses
```

## 构建与测试

```bash
flutter pub get
flutter analyze
flutter test
node --test tool/qiangzhi_adapter_test.mjs tool/chengfang_adapter_test.mjs \
  tool/mtt_adapter_test.mjs tool/eams_adapter_test.mjs
flutter build apk --debug
```

产物：`build/app/outputs/flutter-apk/app-debug.apk`。

教务适配器是内嵌在 `.dart` 里的 JS 字符串，`tool/*.mjs` 会把它切出来用 Node 跑纯逻辑测试，不需要 WebView 或设备。改动 `lib/features/timetable/import/adapters/` 下的脚本后应一并跑这组测试。

## 数据库代码生成

修改 `lib/core/db/app_database.dart` 后重新生成 Drift 代码：

```bash
dart run build_runner build
```

生成的 `lib/core/db/app_database.g.dart` 需要一并提交。测试使用内存 SQLite，不需要设备。

## 代码格式

Dart 3.13 的 `dart format` 使用新的排版风格（tall style）。仓库尚未全量对齐，直接格式化会改动约三分之一的文件，因此：

- 改动某个文件后只对该文件执行 `dart format <path>`，不要整体格式化；
- 若要整体对齐，单独提交一个只含格式变化的 PR，便于 review。

## 教务适配器与规则来源

- **全部随包内置**，运行时不联网拉规则：
  - `assets/warehouse/` —— 拾光适配仓整包（索引 + 286 所按校 + 4 个通用家族，共 591 个文件、4.4 MB），**上游原样引入**；
  - `lib/features/timetable/import/adapters/*.dart` —— 强智、乘方、金智、树维 MTT / EAMS、杭电，上游已无通用脚本，需要自行维护。
- **同步上游**：

  ```bash
  python tool/sync_warehouse.py            # 从 GitHub 拉 main 分支
  python tool/sync_warehouse.py --src DIR  # 用已解压的仓库目录
  ```

  脚本会重写 `assets/warehouse/`，并重新生成 `pubspec.yaml` 里
  `# >>> warehouse assets` 与 `# <<< warehouse assets` 之间的资产清单（286 行），
  不要手工编辑那一段。
- 新增学校目录后 Flutter 需要重新 `flutter pub get` 才会打包新资产。

## 模拟器

```bash
sdkmanager --install "emulator" "system-images/android-36/default/x86_64"

avdmanager create avd \
  -n tidarium_36 \
  -k "system-images;android-36;default;x86_64" \
  -d pixel_10

emulator -avd tidarium_36
```

安装并启动 debug 包：

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start \
  -n io.github.stellinora.tidarium.debug/io.github.stellinora.tidarium.MainActivity
```

## 常见问题

| 现象 | 处理 |
| --- | --- |
| NDK 版本未安装 | 安装 Flutter 3.47.7 默认的 NDK 28.2.13676358 |
| Gradle 下载慢或超时 | 官方分发会重定向到 GitHub；可配置镜像或预置 wrapper 缓存 |
| 多个 adb 冲突 | PATH 中只保留一套 `platform-tools` |
| licenses 未接受 | 旧版 sdkmanager 执行 `--licenses` |
| 模拟器无法启动 | 确认主机虚拟化与 Hypervisor 加速可用 |
| 设备未识别 | `adb kill-server` 后重新 `adb devices` |
| 提示需要 android-37 | compileSdk 为 37，安装 `platforms;android-37`；若插件版本变化可下调 `maxOf` 里的下限 |
| 教务导入提示下载失败 | 远程规则仓库不可达；内置适配器仍可用，或挂代理后重试（缓存位于 `adapter_repo/`） |
| 通知不响 | 检查通知权限、精确闹钟权限与厂商电池优化/自启动设置，设置页提供三项跳转 |
