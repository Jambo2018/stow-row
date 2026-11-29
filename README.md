# StowRow — macOS menu bar manager

[简体中文](README.zh-CN.md)

StowRow is a native menu bar manager in development for macOS 27 and later. The current build previews **Always visible** and **Hidden** groups for running apps. Group assignments are stored locally. See the compatibility table below for what has been tested.

## How to hide menu bar icons on macOS 27

Open **System Settings → Menu Bar**. Under **Allow in the Menu Bar**, turn off the switch for an app to hide its icon. Turn the switch back on to show the icon again. StowRow is designed for switching a group of icons together. [Apple’s menu bar settings guide](https://support.apple.com/en-asia/guide/mac-help/mchlad96d366/mac)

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

## License

[MIT](LICENSE). StowRow contains original Swift code, uses macOS-provided SF Symbols at runtime, and bundles no third-party dependencies or assets. Katazuke inspired the one-click entry point and BarFold inspired the two-group layout.
