<div align="center">

# 时匣 · Tidarium

**把课程、待办与教务系统，收进一张日程表。**

[![Release](https://img.shields.io/github/v/release/Stellinora/tidarium?label=release)](https://github.com/Stellinora/tidarium/releases)
[![License](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Android-3DDC84.svg)](#下载)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.7-02569B.svg)](docs/architecture.md)

</div>

Tidarium 取自日耳曼语 `*tīdiz`（时间）与拉丁语 `-ārium`（容器、场所），字面意为「时匣」。

## 它能做什么

- **一张课表，多个来源** — 内置 1,941 所学校，其中 1,672 所（86%）可直接导入；适配规则全部随包，不联网下载
- **日程按分类整理** — 自己建分类，待办按分类分区，逾期自动置顶
- **截图就能记** — 系统分享、相册、相机进来，OCR 与识图同时跑，逐条确认后才写入
- **课前提醒与 ICS** — 21 天滚动排程，支持 ICS 导入导出

## 下载

| 机型 | 文件 | 体积 |
| --- | --- | --- |
| 绝大多数手机 | `Tidarium-vX.Y.Z-arm64-v8a.apk` | 约 40 MB |
| 较早的 32 位设备 | `Tidarium-vX.Y.Z-armeabi-v7a.apk` | 约 34 MB |

到 [Releases](https://github.com/Stellinora/tidarium/releases) 下载对应机型的一个包即可，安装时允许「安装未知来源应用」。

## 开发

需要 Flutter stable、JDK 17+、Android SDK（platform 37、build-tools 36+）。

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

环境搭建、代码生成与排错见 [开发环境](docs/development.md)，目录结构见[技术框架 §5](docs/architecture.md)。

## 文档

| 文档 | 内容 |
| --- | --- |
| [技术框架](docs/architecture.md) | 分层、领域模型、数据库、导入流水线、已知债务 |
| [开发环境](docs/development.md) | 依赖、构建、测试、Drift 代码生成、常见问题 |
| [教务导入](docs/import.md) | 学校覆盖范围、适配器来源与同步、图片导入 |
| [发布流程](docs/release.md) | 版本号、tag、CI、签名校验与包体积 |
| [插件与 AI 讨论稿](basic.md) | 早期设计讨论，与实现的差异见技术框架 §17 |

## 现状

当前 `v0.4.3`，开发分支 `demo`。课表、日程、待办、分类、教务导入、图片导入、提醒、ICS 均已完成；
学习通与 MOOC 插件仍是占位实现。已知债务与后续计划见[技术框架](docs/architecture.md)第 18 节。

## 许可

[GPL-3.0](LICENSE)。分发修改版或 APK 时需同时提供对应源码，并保留版权声明。
第三方数据与脚本来源见[教务导入 · 数据来源与授权](docs/import.md#数据来源与授权)。
