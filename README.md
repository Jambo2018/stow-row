# StowRow — macOS menu bar manager

[简体中文](README.zh-CN.md) · [Product page](https://jambo2018.github.io/stow-row/en/) · [Download v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) · [Compatibility](#compatibility)

StowRow is an open-source macOS utility that groups menu bar icons by app and tucks away or restores the Hidden group with one click. Right-click the StowRow icon to set up the **Always visible** and **Hidden** groups. See the [verification results](#macos-2721-26b131-on-mac-mini) for the current build.

## Screenshots

The split menu bar icon means the hidden group is visible. Click to tuck the group away and the icon closes into one shape. Click again to restore the group.

<img src="docs/assets/menu-bar-states.png" width="224" alt="The split expanded icon on the left and the solid tucked icon on the right, shown in light and dark appearances.">

The settings panel opens below the StowRow menu bar icon. These light and dark previews use sample apps.

<p>
  <img src="docs/assets/layout-en.png" width="300" alt="Light settings panel with Always visible above Hidden and a Launch at Login checkbox.">
  <img src="docs/assets/layout-dark-en.png" width="300" alt="Dark settings panel with Always visible above Hidden and a Launch at Login checkbox.">
</p>

## How to hide menu bar icons on macOS 27

Open **System Settings → Menu Bar**. Under **Allow in the Menu Bar**, turn off the switch for an app to hide its icon. Turn the switch back on to show the icon again. StowRow is designed for switching a group of icons together. [Apple’s menu bar settings guide](https://support.apple.com/en-asia/guide/mac-help/mchlad96d366/mac)

## Why we built StowRow

StowRow grew out of using Hidden Bar to tidy the Mac menu bar. macOS 27 changed how the older spacer-based approach worked and prompted a fresh look at the workflow. Hidden Bar’s direct-download build supports hiding icons on macOS 27 and uses its arrow as a boundary for position-based grouping. [Hidden Bar manual](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

We wanted to organize apps in a small panel where both groups were visible at once. The intended workflow is to right-click the StowRow icon, drag apps between **Always visible** and **Hidden**, then left-click to hide or reveal the whole hidden group. Groups are saved by app, so changing the order of icons in the menu bar leaves those choices in place.

## Download the preview

[Download StowRow v0.2.0 for Apple silicon](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) on macOS 27 or later. Unzip it, move StowRow.app to Applications, and open it. The preview uses an ad-hoc signature and Gatekeeper may block it on first launch. [Release notes and SHA-256 checksum](https://github.com/Jambo2018/stow-row/releases/tag/v0.2.0)

## Build the preview from source

Use macOS 27 or later with the Apple command-line developer tools for macOS 27. From the project directory:

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

The script creates and ad-hoc signs a local app bundle in SwiftPM's ignored build directory.

Use the packaging script to build a distribution ZIP locally.

```sh
Scripts/package-app.sh release
```

The script prints the path to the versioned ZIP under `.build/packages/`. It takes the version from the built app and writes a matching `SHA256SUMS` file beside the ZIP.

## Publish a tagged preview

Tag the commit you want to build, then push that tag to GitHub.

```sh
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Support/Info.plist)
tag="v$version"
git tag -a "$tag" -m "StowRow $tag"
git push origin "refs/tags/$tag"
```

The workflow builds the commit named by the pushed tag and attaches the app ZIP and SHA-256 checksums to a GitHub prerelease titled with the tag name.

## Use StowRow

1. Right-click the StowRow icon to open the panel below it. Click outside the panel or press Esc to dismiss it. When access is needed, choose **Allow Menu Bar Access…** and select the Control Center folder shown in the picker. StowRow uses access to that folder to update the per-app switches in **System Settings → Menu Bar**.
2. Drag app icons between **Always visible** and **Hidden**. Hover over an icon to see the app name, or use its context menu to move it. StowRow saves assignments by bundle identifier.
3. Left-click the StowRow icon to hide the apps in **Hidden**. Click again to show them. Changes made while the group is hidden apply immediately.

Each app appears once in the layout. Embedded helpers share their main app’s icon and group. StowRow applies that group to the registered menu bar switches for the main app and its helpers. StowRow records the switches it disables and attempts to restore them when you click Quit and on the next launch after an interrupted run. Apps already switched off in macOS stay off.

The interface follows the macOS preferred language list and supports English and Simplified Chinese. Use **Launch at Login** to add or remove StowRow from macOS login items. Both changes require confirmation. StowRow saves your groups locally. Group assignments come from the settings panel. Position-based grouping in the system menu bar is currently unavailable.

The system preference format is undocumented and may change with macOS. Avoid changing per-app switches in System Settings during a StowRow hide or restore operation.

## Compatibility

| Item | Current evidence |
| --- | --- |
| Apple silicon, macOS 27+ | The arm64 preview builds and launches on macOS 27.2.1. |
| StowRow menu bar control | Hide, restore, and the two icon states passed with an isolated sample on Mac mini. |
| Third-party menu bar items | PasteNow and WPS Cloud Service hide and restore are still being verified. |
| Physical sleep and wake | Still being verified on hardware. |

To help, try one app in the Hidden group and report whether its icon disappears and comes back. [Report a compatibility result](https://github.com/Jambo2018/stow-row/issues/new?template=menu-bar-compatibility.yml)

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
| Unit tests and build | Tests cover system language selection, saved groups, the group-list wake transition, and editing menu bar switches in fixture data. |
| Probe’s own status item | AppKit reported visible, hidden, then restored. The probe’s original native menu entered and exited AppKit tracking. The on-screen window list did not independently confirm icon visibility. |
| Third-party hide and restore | Live verification requires the Control Center folder grant in the running app. |
| Physical sleep and wake | Still unverified. The tests exercise the preview's wake transition in process. |

## Acknowledgments

- **Hidden Bar (Console Labs)** provided the original hide-and-reveal workflow and a reference for macOS 27 compatibility. [Project](https://github.com/consolelabs/hidden)
- **Katazuke (Wada Digital Lab)** inspired the one-click menu bar entry point. [Website](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** inspired separating icons into visible and hidden groups.
- **MenuBarHider** provided a technical reference for the system’s per-app menu bar switches through its experimental System Settings method. [Implementation notes](https://github.com/happy666End/MenuBarHider#hiding-methods)

Thanks also to the projects we consulted while researching macOS 27 compatibility. [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## License

[MIT](LICENSE). StowRow contains original Swift code, includes original app artwork, uses macOS-provided SF Symbols at runtime, and bundles no third-party dependencies or assets.
