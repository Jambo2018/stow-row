# StowRow — Mac 菜单栏图标管理工具

[English](README.md) · [产品页](https://jambo2018.github.io/stow-row/) · [下载 v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) · [兼容性](#兼容性)

StowRow 是一款开源 Mac 菜单栏工具，按应用分组，一键收起或恢复整组隐藏图标。右键点击 StowRow 图标，即可设置「常显」和「隐藏」两组。当前构建的测试情况见 [Mac mini 实测](#mac-mini-实测--macos-272126b131)。

## 界面截图

菜单栏图标分成两片时，隐藏组处于显示状态。点击收起隐藏组，图标会合成一块。再点一次即可恢复显示。

<img src="docs/assets/menu-bar-states.png" width="168" height="84" alt="左侧是两片分开的展开图标，右侧是合为一块的收起图标，上下分别是浅色和深色外观。">

截图来自 **0.4.6 源码版**，使用示例应用并开启了快捷键。公开的 0.2.0 预览版不含搜索、第二行和首次引导。要体验截图中的界面，可[从源码构建](#build-from-source)。

搜索与分组：常显组 6 个，隐藏组 5 个。Docker 和 Notion 未运行，图标淡显。隐藏组的示例应用均在运行，因此用原色显示。

<p>
  <img src="docs/assets/layout-zh.png" width="297" height="399" alt="浅色面板：常显组有 6 个应用，其中 Docker 和 Notion 图标淡显。隐藏组的 5 个应用均在运行，图标为原色。">
  <img src="docs/assets/layout-dark-zh.png" width="297" height="399" alt="深色面板：常显组有 6 个应用，其中 Docker 和 Notion 图标淡显。隐藏组的 5 个应用均在运行，图标为原色。">
</p>

首次启动：确认指定文件夹、分组、点击收起

<p>
  <img src="docs/assets/welcome-zh.png" width="297" height="399" alt="浅色 · 首次启动：确认指定文件夹、分组、点击收起">
  <img src="docs/assets/welcome-dark-zh.png" width="297" height="399" alt="深色 · 首次启动：确认指定文件夹、分组、点击收起">
</p>

第二行：点击图标临时显示一个应用

<p>
  <img src="docs/assets/quick-zh.png" width="297" height="78" alt="浅色 · 第二行：点击图标临时显示一个应用">
  <img src="docs/assets/quick-dark-zh.png" width="297" height="78" alt="深色 · 第二行：点击图标临时显示一个应用">
</p>

设置：启动与收起、菜单栏、更新。「退出 StowRow」位于左下角。

<p>
  <img src="docs/assets/settings-zh.png" width="297" height="399" alt="浅色设置页，退出 StowRow 位于左下角">
  <img src="docs/assets/settings-dark-zh.png" width="297" height="399" alt="深色设置页，退出 StowRow 位于左下角">
</p>

## Mac 菜单栏图标太多怎么办

在 macOS 27 上，打开「系统设置 → 菜单栏」，在「允许在菜单栏显示」下关闭对应应用的开关，即可隐藏它的图标。重新打开开关即可恢复显示。StowRow 的用途是一起收起或恢复一组图标。 [Apple 菜单栏设置指南](https://support.apple.com/zh-cn/guide/mac-help/mchlad96d366/27/mac/27)

## 为什么做 StowRow

StowRow 起于用 Hidden Bar 整理 Mac 菜单栏的经历。macOS 27 改变了旧版靠占位符收起图标的方式，也让我们重新考虑怎么给图标分组。Hidden Bar 的直装版已支持在 macOS 27 收起图标，也支持按应用固定分组。我们仍偏爱在一个面板里直接拖动，并让核心操作无需辅助功能或录屏授权。[与 Hidden Bar 对比](docs/hidden-bar/index.html)  [Hidden Bar 使用手册](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

我们想做一个能同时看见两个分组的设置面板。目标交互是右键点开面板，把应用拖入「常显」或「隐藏」，再用左键一键收起或恢复整个隐藏组。分组按应用保存，菜单栏图标调整顺序后仍沿用原来的分组。

## 下载预览版

[下载适用于 Apple 芯片的 StowRow v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip)，需运行 macOS 27 或更新版本。解压后将 StowRow.app 拖入「应用程序」并打开。预览版采用临时签名，首次打开时可能被 Gatekeeper 拦截。 [发布说明与 SHA-256 校验文件](https://github.com/Jambo2018/stow-row/releases/tag/v0.2.0)

Homebrew 通过本仓库的 Cask 安装同一个公开版本。更新或卸载前先正常退出，确认图标已恢复。

```sh
brew tap jambo2018/stow-row https://github.com/Jambo2018/stow-row
brew install --cask jambo2018/stow-row/stowrow
```

## 从源码构建预览版

使用 Apple 芯片 Mac、macOS 27 和完整的 Xcode 27（需提取专注模式元数据）。在项目目录中运行：

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

使用 `Scripts/capture.sh` 可在装有指定示例应用的 Mac 上更新双语浅色和深色截图。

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

发布 vX.Y.Z 后，工作流用已上传的 SHA256SUMS 更新两个 README、产品页、Cask 和 [更新清单](docs/update.json)，并请求重建 Pages。正式签名与公证见 [发布说明](RELEASING.md)。

<a id="build-from-source"></a>

## 从源码构建

在装有 Xcode 27、运行 macOS 27 的 Apple 芯片 Mac 上，在仓库目录运行：

```sh
Scripts/build-app.sh release
```

打开 `.build/StowRow.app`。若旧版正在运行，先正常退出，让它恢复已更改的菜单栏开关。

## 使用 StowRow

1. 首次启动确认已选中的 Control Center 文件夹。若使用 0.2.0，请先右键菜单栏图标，再选「授权控制菜单栏…」。StowRow 只切换已注册的第三方应用菜单栏开关。一个应用及其后台组件共用分组。
2. 右键打开面板，拖动或右键移动应用。分组按应用标识保存在本机。悬停看名称，点面板外或按 Esc 关闭。
3. 左键点击 StowRow 收起「隐藏」组，再点一次展开。默认会保持展开，直到你再次手动收起。「常显」组不受影响。

### 0.4.6 源码版

- **分组决定显示**：即使系统开关原本关闭，移入「隐藏」也会立即跟随当前收起或展开状态。设为「常显」会保持开关开启，「始终隐藏」在普通展开时仍保持关闭。已保存的分组同样生效。
- **未分组的应用**也列在「常显」一栏，保留系统原有设置。右键选择「设为常显」会打开显示开关；也可以拖入「隐藏」，或点搜索结果旁的「…」分组。
- **图标亮度**：运行中的应用用原色，未运行的应用淡显。若要确认菜单栏开关状态，请搜索应用名称。
- **只找一个应用**：输入应用名称或 Bundle ID，回车临时显示首个正在运行且已收起的匹配项。点原生图标打开它的菜单。
- **第二行**：开启「点击时打开第二行」后，左键可从已收起的运行中应用里选一个临时显示。点右侧的箭头仍能切换整组。此选项默认关闭。
- **快捷键**：在齿轮设置中开启。⌃⌥H 切换整组，⌃⌥F 搜索，⌃⌥B 打开第二行。启用「始终隐藏」后，普通展开不显示该组；按住 Option 点击 StowRow 可临时显示全部。
- **自动收起**：「离开后自动收起」默认为「从不」。可选 5、10、30 或 60 秒，离开菜单栏和面板后开始计时。升级时保留你选过的时长。选择「从不」时，单项临时显示和按住 Option 临时显示全部仍按 10 秒计时。若打开了菜单，点一下菜单栏外的区域重新计时。
- **新应用和启动**：新识别的应用默认常显，可设为询问或放入隐藏组。登录时启动和启动后自动收起分别设置。登录项的开启与关闭均需确认。
- **更新**：默认启动后及运行期间约每天检查一次 GitHub Pages 清单。发现新版本时图标增加提示点，设置里可查看发布页、手动检查或忽略该版本。更新需手动下载替换。

### 点击后菜单栏没有变化

右键打开面板，确认目标应用在「隐藏」组。使用 0.4.6 时，搜索应用名即可查看状态。

- **系统已关闭**：给应用指定分组。
- **未找到菜单栏开关**：打开应用，等待它注册菜单栏开关。
- **未运行**：先启动应用。应用没有运行时，没有可切换的图标。

若开关变化但图标不变，报告兼容性问题时请注明是无法收起还是无法恢复、应用版本和是否有独立的后台组件。

### 如果图标没有回来

右键点击 StowRow，打开齿轮设置后选择左下角的「退出 StowRow」，即可把开关恢复到原来的状态。若开关已打开但图标仍未出现，保存工作后可尝试退出并重新打开对应应用。

意外中断后，重新打开 StowRow 即可尝试恢复。如果仍有项目待恢复，请重新打开对应应用，必要时重新授权并点「重试恢复」。卸载前请确认恢复结果。若 StowRow 无法运行，请在「系统设置 → 菜单栏」核对开关。

## 兼容性

| 项目 | 当前验证结果 |
| --- | --- |
| Apple 芯片、macOS 27+ | arm64 预览版已在 macOS 27.2.1 上构建并启动。 |
| StowRow 菜单栏按钮 | 0.4.1 在 Mac mini 上连续展开、收起一组应用，系统设置中六项开关同步打开、关闭。 |
| Snipaste 2.9.2-Beta | 加入隐藏组后，左键收起和展开时，系统菜单栏中的按钮随之消失、恢复。 |
| ChatGPT 26.1209.22210 | 在 macOS 27.2.1 上，关闭开关后图标仍在，重启菜单栏服务后才消失。随后分别用 StowRow 和系统设置打开开关，图标都没有恢复。 |
| PasteNow | 早期版本已验证收起、单独显示和超时自动收起。原生菜单能否打开仍待确认。 |
| WPS 云服务 | 验收时服务未运行，图标行为待实测。 |
| 飞书（Lark.app） | 0.4.2 中，原生图标可随整组手动收起、展开。搜索后单独显示飞书，超时仍会自动收起。 |
| 微信 | 应用分组示例，待实机验证。 |
| 刘海屏、多显示器、实际休眠与唤醒 | 待实机验证。 |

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
| 单元测试与构建 | 覆盖系统语言选择、分组持久化、临时偏好域的真实读写、恢复记录、改组回滚、布局迁移和更新清单。 |
| 探针自建状态项 | AppKit 依次报告显示、隐藏、恢复显示。探针自建的原生菜单进入并退出跟踪。屏幕窗口列表未能独立确认图标外观的变化。 |
| 同一会话的新旧版对照 | 菜单栏服务重启、ChatGPT 图标消失后，本机 0.2.0、0.4.1 和换回旧版偏好导入方式的 0.4.1 均能收起并恢复 Snipaste，均未能恢复 ChatGPT。此对照只验证了 ChatGPT 的恢复问题，不能解释它最初为何无法收起。 |
| 飞书默认行为 | 保持飞书运行，0.2.0、0.4.1 和 0.4.2 都能收起和恢复同一个图标。整组展开后，0.4.1 约 11 秒就自动收起；0.4.2 一直显示到约 22 秒后再次手动点击。用搜索单独显示飞书时，约 11 秒后仍会自动收起。 |
| 只显示 PasteNow | 收起 PasteNow 后，收起数从 3 变为 4。搜索并按回车，菜单栏恢复一个按钮，收起数降至 3，超时后回到 4。撤销分组后 PasteNow 回到「常显」，其余 3 项仍收起。 |
| 实际休眠与唤醒 | 待验证。单测在进程内覆盖预览收到唤醒后的状态切换。 |

## 鸣谢

- **Hidden Bar（Console Labs）** 是项目的起点，也为 macOS 27 上如何收起和恢复图标提供了参考。 [项目仓库](https://github.com/consolelabs/hidden)
- **Katazuke（Wada Digital Lab）** 启发了菜单栏的一键入口。 [产品官网](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** 启发了图标的常显与隐藏分组。
- **MenuBarHider** 的实验性系统设置模式，为研究 macOS 逐应用的菜单栏显示开关提供了技术参考。 [实现说明](https://github.com/happy666End/MenuBarHider#hiding-methods)

也感谢 macOS 27 兼容性调研中查阅过的其他项目。 [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## 许可

[MIT](LICENSE)。StowRow 使用原创 Swift 代码和应用图标，运行时使用 macOS 自带的 SF Symbols，项目未打包第三方依赖或素材。
