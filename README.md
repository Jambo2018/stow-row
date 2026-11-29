# StowRow — macOS menu bar manager

[简体中文](README.zh-CN.md) · [Product page](https://jambo2018.github.io/stow-row/en/) · [Download preview](https://github.com/Jambo2018/stow-row/releases)

StowRow is a native menu bar manager in development for macOS 27 and later. The current build previews **Always visible** and **Hidden** groups for running apps. Group assignments are stored locally. See the compatibility table below for what has been tested.

## How to hide menu bar icons on macOS 27

Open **System Settings → Menu Bar**. Under **Allow in the Menu Bar**, turn off the switch for an app to hide its icon. Turn the switch back on to show the icon again. StowRow is designed for switching a group of icons together. [Apple’s menu bar settings guide](https://support.apple.com/en-asia/guide/mac-help/mchlad96d366/mac)

## Why we built StowRow

StowRow grew out of using Hidden Bar to tidy the Mac menu bar. macOS 27 changed how the older spacer-based approach worked and prompted a fresh look at the workflow. Hidden Bar’s direct-download build supports hiding icons on macOS 27 and uses its arrow as a boundary for position-based grouping. [Hidden Bar manual](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

We wanted to organize apps in a small panel where both groups were visible at once. The intended workflow is to right-click the StowRow icon, drag apps between **Always visible** and **Hidden**, then left-click to hide or reveal the whole hidden group. Groups are saved by app, so changing the order of icons in the menu bar leaves those choices in place.

## Download the preview

[GitHub Releases](https://github.com/Jambo2018/stow-row/releases) publishes a ZIP for Apple silicon Macs running macOS 27 or later. Unzip it to get StowRow.app. A separate SHA-256 checksum is available on the same release page. Preview builds use an ad-hoc signature, so Gatekeeper may block them on first launch.

## Build the preview from source

Use macOS 27 or later with the Apple command-line developer tools for macOS 27. From the project directory:

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

The script creates and ad-hoc signs a local app bundle in SwiftPM's ignored build directory. The preview starts without requesting Accessibility or Screen Recording access.

## Use the preview

- Open **Always visible** or **Hidden**, select a running app and choose its group. StowRow saves assignments locally by bundle identifier, including assignments for apps that later stop running.
- **Show All** temporarily puts the entries in a single list. **Show Groups** or a wake notification restores the grouped view.
- **Pause Preview** shows the same single list and disables group edits. **Resume Preview** restores the grouped view. Pausing survives sleep during the current run and closing StowRow ends the pause.
- In **Settings · Language**, choose **Follow macOS**, **简体中文**, or **English**. The status icon's tooltip updates immediately and the next menu opening uses the new language. The choice survives a restart and leaves group assignments intact. By default StowRow uses the first supported language in the macOS preferred-language list and falls back to English when none match.

The lists come from running apps and include the WPS Cloud Service helper when it is running. The entries offer preview group assignments only.

## Verify

```sh
swift test --disable-xctest
swift run StowRow --self-check
xcrun --sdk macosx swift Scripts/probe-menu-bar.swift
xcrun --sdk macosx swift Scripts/probe-menu-bar.swift --fixture
```

The default probe reports whether its process has Accessibility access and whether PasteNow and WPS Cloud Service are running. With existing access, it counts their exposed menu bar actions without invoking them. `--fixture` uses a temporary status item and native menu created by the probe. It exercises AppKit visibility changes and native menu tracking without changing other apps’ settings.

### macOS 27.2.1 (26B131) on Mac mini

| Check | Observation |
| --- | --- |
| Unit tests and build | Six tests passed, including language persistence, legacy groups, and the preview wake transition. The app bundle built and passed signature verification and self-check. |
| Probe’s own status item | AppKit reported visible, hidden, then restored. The probe’s original native menu entered and exited AppKit tracking. The on-screen window list did not independently confirm icon visibility. |
| Third-party hide, restore, and original menu | Still unverified. PasteNow was running, WPS Cloud Service was absent from the running application list, and the probe lacked Accessibility authorization. |
| Physical sleep and wake | Still unverified. The tests exercise the preview's wake transition in process. |

The public [AppKit status item API](https://developer.apple.com/documentation/appkit/nsstatusitem) controls status items StowRow creates. We have yet to verify a supported way to hide and restore another app’s icon. The preview keeps system menu bar items in place.

## Acknowledgments

- **Hidden Bar (Console Labs)** provided the original hide-and-reveal workflow and a reference for macOS 27 compatibility. [Project](https://github.com/consolelabs/hidden)
- **Katazuke (Wada Digital Lab)** inspired the one-click menu bar entry point. [Website](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** inspired separating icons into visible and hidden groups.
- **MenuBarHider** provided a technical reference for the system’s per-app menu bar switches through its experimental System Settings method. [Implementation notes](https://github.com/happy666End/MenuBarHider#hiding-methods)

Thanks also to the projects we consulted while researching macOS 27 compatibility. [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## License

[MIT](LICENSE). StowRow contains original Swift code, uses macOS-provided SF Symbols at runtime, and bundles no third-party dependencies or assets.
