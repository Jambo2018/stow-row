# StowRow — Mac 菜单栏图标管理工具

[English](README.md) · [产品页](https://jambo2018.github.io/stow-row/) · [下载 v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) · [兼容性](#兼容性)

StowRow 是一款开源 Mac 菜单栏工具，按应用分组，一键收起或恢复整组隐藏图标。右键点击 StowRow 图标，即可设置「常显」和「隐藏」两组。当前构建的测试情况见 [Mac mini 实测](#mac-mini-实测--macos-272126b131)。

## 界面截图

菜单栏图标分成两片时，隐藏组处于显示状态。点击收起隐藏组，图标会合成一块。再点一次即可恢复显示。

<img src="docs/assets/menu-bar-states.png" width="224" alt="左侧是两片分开的展开图标，右侧是合为一块的收起图标，上下分别是浅色和深色外观。">

设置面板在 StowRow 菜单栏图标下方打开。以下浅色和深色截图使用示例应用。

<p>
  <img src="docs/assets/layout-zh.png" width="300" alt="浅色设置面板，上方为常显组，下方为隐藏组，底部有登录时启动复选框。">
  <img src="docs/assets/layout-dark-zh.png" width="300" alt="深色设置面板，上方为常显组，下方为隐藏组，底部有登录时启动复选框。">
</p>

## Mac 菜单栏图标太多怎么办

在 macOS 27 上，打开「系统设置 → 菜单栏」，在「允许在菜单栏显示」下关闭对应应用的开关，即可隐藏它的图标。重新打开开关即可恢复显示。StowRow 的用途是一起收起或恢复一组图标。 [Apple 菜单栏设置指南](https://support.apple.com/zh-cn/guide/mac-help/mchlad96d366/27/mac/27)

## 为什么做 StowRow

StowRow 起于用 Hidden Bar 整理 Mac 菜单栏的经历。macOS 27 改变了旧版靠占位符收起图标的方式，也让我们重新考虑怎么给图标分组。Hidden Bar 的直装版已支持在 macOS 27 收起图标，并允许以箭头为边界按位置分组。 [Hidden Bar 使用手册](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

我们想做一个能同时看见两个分组的设置面板。目标交互是右键点开面板，把应用拖入「常显」或「隐藏」，再用左键一键收起或恢复整个隐藏组。分组按应用保存，菜单栏图标调整顺序后仍沿用原来的分组。

## 下载预览版

[下载适用于 Apple 芯片的 StowRow v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip)，需运行 macOS 27 或更新版本。解压后将 StowRow.app 拖入「应用程序」并打开。预览版采用临时签名，首次打开时可能被 Gatekeeper 拦截。 [发布说明与 SHA-256 校验文件](https://github.com/Jambo2018/stow-row/releases/tag/v0.2.0)

## 从源码构建预览版

使用 macOS 27 或更新版本，以及对应 macOS 27 的 Apple 命令行开发工具。在项目目录中运行：

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

脚本在 SwiftPM 忽略的构建目录中生成应用包并进行本地临时签名。

要在本地生成发布 ZIP，可运行以下命令。

```sh
Scripts/package-app.sh release
```

脚本从构建完成的应用包读取版本号，输出 `.build/packages/` 下带版本号的 ZIP 路径，并在 ZIP 旁生成对应的 `SHA256SUMS`。

## 通过标签发布预览版

在本地给要构建的提交打标签，然后把这个标签推送到 GitHub。

```sh
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Support/Info.plist)
tag="v$version"
git tag -a "$tag" -m "StowRow $tag"
git push origin "refs/tags/$tag"
```

工作流会构建该标签指向的提交，并把应用 ZIP 和 SHA-256 校验文件添加到 GitHub 预发布版本。发布标题使用标签名称。

## 使用 StowRow

1. 右键点击 StowRow 图标，面板会在图标下方展开。点击面板外部或按 Esc 可关闭。需要授权时，选择「授权控制菜单栏…」，确认选择器中的 Control Center 文件夹。StowRow 通过该文件夹访问「系统设置 → 菜单栏」的逐应用显示开关。
2. 在「常显」和「隐藏」上下两组之间直接拖动应用图标。悬停可查看应用名称，右键图标也能移动。StowRow 按应用的 Bundle ID 保存分组。
3. 左键点击 StowRow 图标，收起「隐藏」组的应用。再次点击即可显示。收起期间调整分组会即时生效。

布局里每个应用只显示一次。应用内的后台组件归入主应用，共用主应用图标和分组。StowRow 将分组应用到主应用及其组件在 macOS 注册的菜单栏开关。StowRow 记录自己关闭的开关，并在点击「退出」或意外退出后的下次启动时尝试恢复。已在系统设置中关闭的应用仍保持关闭。

界面按 macOS 的首选语言显示，支持简体中文和英文。「登录时启动」可添加或移除 StowRow 的系统登录项，两种操作都需要确认。应用分组保存在本机。当前在设置面板里分组，暂未提供按系统菜单栏位置划分的竖线模式。

菜单栏设置的文件格式由 macOS 管理，系统更新可能改变该格式。收起或恢复期间请避免同时在系统设置中改动逐应用开关。

## 兼容性

| 项目 | 当前验证结果 |
| --- | --- |
| Apple 芯片、macOS 27+ | arm64 预览版已在 macOS 27.2.1 上构建并启动。 |
| StowRow 菜单栏按钮 | 在 Mac mini 隔离样例中验证了收起、恢复及图标两态切换。 |
| 第三方菜单栏图标 | PasteNow 和 WPS 云服务的真实收起与恢复仍在验证。 |
| 实际休眠与唤醒 | 仍在实机验证。 |

欢迎把一个常用应用拖入隐藏组，反馈图标能否消失、再次点击后能否恢复。 [报告兼容性结果](https://github.com/Jambo2018/stow-row/issues/new?template=menu-bar-compatibility.yml)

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
| 单元测试与构建 | 覆盖系统语言选择、分组持久化、唤醒后恢复分组视图和逐应用开关数据的读写。 |
| 探针自建状态项 | AppKit 依次报告显示、隐藏、恢复显示。探针自建的原生菜单进入并退出跟踪。屏幕窗口列表未能独立确认图标外观的变化。 |
| 第三方图标收起及恢复 | 需要给运行中的 StowRow 授予 Control Center 文件夹访问权限后进行实机验证。 |
| 实际休眠与唤醒 | 待验证。单测在进程内覆盖预览收到唤醒后的状态切换。 |

## 鸣谢

- **Hidden Bar（Console Labs）** 是项目的起点，也为 macOS 27 上如何收起和恢复图标提供了参考。 [项目仓库](https://github.com/consolelabs/hidden)
- **Katazuke（Wada Digital Lab）** 启发了菜单栏的一键入口。 [产品官网](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** 启发了图标的常显与隐藏分组。
- **MenuBarHider** 的实验性系统设置模式，为研究 macOS 逐应用的菜单栏显示开关提供了技术参考。 [实现说明](https://github.com/happy666End/MenuBarHider#hiding-methods)

也感谢 macOS 27 兼容性调研中查阅过的其他项目。 [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## 许可

[MIT](LICENSE)。StowRow 使用原创 Swift 代码和应用图标，运行时使用 macOS 自带的 SF Symbols，项目未打包第三方依赖或素材。
