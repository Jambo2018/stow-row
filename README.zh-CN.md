# StowRow — Mac 菜单栏图标管理工具

[English](README.md) · [产品页](https://jambo2018.github.io/stow-row/) · [下载预览版](https://github.com/Jambo2018/stow-row/releases)

StowRow 是一款面向 macOS 27 及以上版本的原生菜单栏管理工具，目前处于预览阶段。当前版本可以把正在运行的应用分为「常显」和「隐藏」两组，分组保存在本机。已验证的功能见下方实测表。

## Mac 菜单栏图标太多怎么办

在 macOS 27 上，打开「系统设置 → 菜单栏」，在「允许在菜单栏显示」下关闭对应应用的开关，即可隐藏它的图标。重新打开开关即可恢复显示。StowRow 的用途是一起收起或恢复一组图标。 [Apple 菜单栏设置指南](https://support.apple.com/zh-cn/guide/mac-help/mchlad96d366/27/mac/27)

## 为什么做 StowRow

StowRow 起于用 Hidden Bar 整理 Mac 菜单栏的经历。macOS 27 改变了旧版靠占位符收起图标的方式，也让我们重新考虑怎么给图标分组。Hidden Bar 的直装版已支持在 macOS 27 收起图标，并允许以箭头为边界按位置分组。 [Hidden Bar 使用手册](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

我们想做一个能同时看见两个分组的设置面板。目标交互是右键点开面板，把应用拖入「常显」或「隐藏」，再用左键一键收起或恢复整个隐藏组。分组按应用保存，菜单栏图标调整顺序后仍沿用原来的分组。

## 下载预览版

[GitHub Releases](https://github.com/Jambo2018/stow-row/releases) 提供适用于 Apple 芯片、运行 macOS 27 及以上版本的 ZIP。解压后得到 StowRow.app，发布页另附 SHA-256 校验文件。预览版采用临时签名，首次打开时可能被 Gatekeeper 拦截。

## 从源码构建预览版

使用 macOS 27 或更新版本，以及对应 macOS 27 的 Apple 命令行开发工具。在项目目录中运行：

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

脚本在 SwiftPM 忽略的构建目录中生成应用包并进行本地临时签名。启动预览无需申请辅助功能或屏幕录制权限。

## 使用预览

- 展开「常显」或「隐藏」，选择运行中的应用并指定分组。StowRow 按应用的 Bundle ID 在本机保存分组，应用退出后也会保留。
- 「显示全部」暂时把两个分组的条目放到同一列表。「返回分组」或系统发出唤醒通知后恢复分组视图。
- 「暂停预览」也会显示全部条目，同时停用分组编辑。「恢复预览」可返回分组视图。同一次运行期间，暂停状态会保留到系统唤醒后，退出 StowRow 则结束暂停。
- 在「设置 · 语言」中选择「跟随 macOS」「简体中文」或「English」。菜单栏图标的提示文字即时更新，重新展开菜单即可看到切换后的界面，无需重启。重启后会保留所选语言和应用分组。默认按照 macOS 的首选语言顺序使用第一个受支持的语言，没有匹配项时使用英文。

列表来自正在运行的应用。WPS 云服务运行时也会列出。条目只提供预览分组操作。

## 验证

```sh
swift test --disable-xctest
swift run StowRow --self-check
xcrun --sdk macosx swift Scripts/probe-menu-bar.swift
xcrun --sdk macosx swift Scripts/probe-menu-bar.swift --fixture
```

探针默认报告当前进程是否有辅助功能授权，以及 PasteNow 和 WPS 云服务是否在运行。已有授权时，它只统计应用暴露的菜单栏操作。`--fixture` 使用探针自行创建的临时状态项和原生菜单，检查 AppKit 可见性和菜单跟踪，不改动其他应用的设置。

### Mac mini 实测 · macOS 27.2.1（26B131）

| 验收项目 | 实测结果 |
| --- | --- |
| 单元测试与构建 | 6 项单测通过，覆盖语言持久化、旧版分组和预览唤醒状态。应用包构建成功，签名验证和自检通过。 |
| 探针自建状态项 | AppKit 依次报告显示、隐藏、恢复显示。探针自建的原生菜单进入并退出跟踪。屏幕窗口列表未能独立确认图标外观的变化。 |
| 第三方图标收起、恢复和原菜单 | 待验证。PasteNow 正在运行，运行列表中未发现 WPS 云服务，探针无辅助功能授权。 |
| 实际休眠与唤醒 | 待验证。单测在进程内覆盖预览收到唤醒后的状态切换。 |

[AppKit 公开的状态项 API](https://developer.apple.com/documentation/appkit/nsstatusitem) 控制 StowRow 自己创建的状态项。第三方图标收起和恢复仍没有经过验证的受支持机制。预览保持系统菜单栏图标原位。

## 鸣谢

- **Hidden Bar（Console Labs）** 是项目的起点，也为 macOS 27 上如何收起和恢复图标提供了参考。 [项目仓库](https://github.com/consolelabs/hidden)
- **Katazuke（Wada Digital Lab）** 启发了菜单栏的一键入口。 [产品官网](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** 启发了图标的常显与隐藏分组。
- **MenuBarHider** 的实验性系统设置模式，为研究 macOS 逐应用的菜单栏显示开关提供了技术参考。 [实现说明](https://github.com/happy666End/MenuBarHider#hiding-methods)

也感谢 macOS 27 兼容性调研中查阅过的其他项目。 [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## 许可

[MIT](LICENSE)。StowRow 使用原创 Swift 代码，运行时使用 macOS 自带的 SF Symbols，项目未打包第三方依赖或素材。
