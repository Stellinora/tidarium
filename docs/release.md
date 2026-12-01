# 发布流程

本文说明版本号规则、发布动作、CI 行为，以及包体积与签名的注意事项。

## 版本号

`pubspec.yaml` 的 `version` 形如 `0.4.3+123`：

- `0.4.3` —— 版本名，与 tag 一致；
- `123` —— `versionCode`，每次发版必须递增，否则无法覆盖安装。

CI 实际使用的 `versionCode` 取「pubspec 的 build 号」与「Actions run 号」中较大者，
所以即使忘记递增也会自动变大，但仍建议手动递增以保持可读。

## 发一次版

```bash
# 1. 在 demo 上递增版本号
#    pubspec.yaml: version: 0.4.4+124
git commit -am "chore: release v0.4.4"

# 2. 合入 main（保留分支历史）
git checkout main
git merge --no-ff demo -m "Merge branch 'demo': v0.4.4"

# 3. 打附注 tag 并推送
git tag -a v0.4.4 -m "Tidarium v0.4.4"
git push origin main demo v0.4.4
```

推送 tag 会触发 `.github/workflows/release.yml`。

## CI 做的九件事

1. 检出代码（`fetch-depth: 0`）
2. 安装 JDK 17、Flutter 3.47.7
3. `flutter pub get`
4. `flutter analyze`
5. `flutter test`
6. 跑四个教务适配器的 Node 测试
7. 解析版本号（tag 与 pubspec 不一致时以 tag 为准）
8. 配置签名：从仓库 secrets 还原 keystore 与 `key.properties`
9. 构建、校验签名、发布、清理签名材料

任何一步失败，Release 不会带上 APK。

## 产物

按 ABI 拆分（`--split-per-abi`），用户只需要下载对应机型的一个包：

| 文件 | 适用 | 体积 |
| --- | --- | --- |
| `Tidarium-vX.Y.Z-arm64-v8a.apk` | 绝大多数手机 | 约 40 MB |
| `Tidarium-vX.Y.Z-armeabi-v7a.apk` | 较早的 32 位设备 | 约 34 MB |

不拆分时整包约 **77 MB**，主要因为它同时含两个 ABI 的 Flutter 引擎与 ML Kit 中文 OCR 原生库
（`libmlkit_google_ocr_pipeline.so` 每个 ABI 一份），且 AAR 里的 x86_64 副本也会被打进包——
那份只有模拟器用得上，正式包用不到。

> 若再次需要体积分析，可解压 APK 统计 `lib/` 与 `assets/` 即可；历史上 42 MB → 77 MB 的暴涨就是
> ML Kit 中文 OCR 引入导致的。

## 签名

需要以下仓库 secrets：

| 名称 | 说明 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore 密码 |
| `ANDROID_KEY_ALIAS` | key 别名 |
| `ANDROID_KEY_PASSWORD` | key 密码 |

以及仓库变量：

| 名称 | 说明 |
| --- | --- |
| `ANDROID_CERT_SHA256` | 证书 SHA-256 指纹，用于校验产物；两个 APK 都会逐个校验 |

缺少任一 secrets 会在「Configure release signing」直接失败；指纹不匹配会在「Verify APK signature」失败。
本地构建没有 keystore 时会回退到 debug 签名，可以正常出包调试。

## 一个必须知道的坑：SQLite 不再随构建下载

`package:sqlite3` 3.x 的构建钩子默认会**在打包时从 GitHub Releases 下载**预编译的 `libsqlite3.<abi>.android.so`。
CI 上曾因 CDN 返回 `618 jwt:expired` 导致 Release 构建失败。

现在的做法：

- `android/app/src/main/jniLibs/{arm64-v8a,armeabi-v7a}/libsqlite3.so` 随仓库携带；
- `pubspec.yaml` 里通过 `hooks.user_defines.sqlite3.source.android = system` 指定 Android 使用这份库；
- 其他平台不设 `default`，本机测试仍按默认方式取库。

因此**不要删除 `jniLibs/` 下的文件**，也不要去掉那段 `hooks` 配置，否则构建会重新依赖外网下载。

## 回滚

- 只是构建失败：在 Actions 页面 `Re-run jobs`，产物会挂到同一个 tag 上。
- 版本内容有问题：删除对应 Release 与 tag，修好后重新打递增的版本号（不要重用旧版本号）。
