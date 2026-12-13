# StowRow — macOS menu bar manager

[简体中文](README.zh-CN.md) · [Product page](https://jambo2018.github.io/stow-row/en/) · [Download v0.2.0](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) · [Compatibility](#compatibility)

StowRow is an open-source macOS utility that groups menu bar icons by app and tucks away or restores the Hidden group with one click. Right-click the StowRow icon to set up the **Always visible** and **Hidden** groups. See the [verification results](#macos-2721-26b131-on-mac-mini) for the current build.

## Screenshots

The split menu bar icon means the hidden group is visible. Click to tuck the group away and the icon closes into one shape. Click again to restore the group.

<img src="docs/assets/menu-bar-states.png" width="168" height="84" alt="The split expanded icon on the left and the solid tucked icon on the right, shown in light and dark appearances.">

The screenshots show **0.4.6 built from source**, with sample apps and shortcuts enabled. The published 0.2.0 preview does not include search, the quick row, or the first-run guide. [Build the current version](#build-from-source) to try the interface shown here.

Search and layout: six apps in Always visible and five in Hidden. Docker and Notion are dimmed because they aren’t running. The Hidden group uses normal-color icons here because all five sample apps are running.

<p>
  <img src="docs/assets/layout-en.png" width="297" height="399" alt="Light panel: six apps in Always visible, with dimmed Docker and Notion icons, and five running apps in Hidden.">
  <img src="docs/assets/layout-dark-en.png" width="297" height="399" alt="Dark panel: six apps in Always visible, with dimmed Docker and Notion icons, and five running apps in Hidden.">
</p>

First run: allow the selected folder, group apps and click to hide

<p>
  <img src="docs/assets/welcome-en.png" width="297" height="399" alt="Light · First run: allow the selected folder, group apps and click to hide">
  <img src="docs/assets/welcome-dark-en.png" width="297" height="399" alt="Dark · First run: allow the selected folder, group apps and click to hide">
</p>

Quick row: click to reveal one app temporarily

<p>
  <img src="docs/assets/quick-en.png" width="297" height="78" alt="Light · Quick row: click to reveal one app temporarily">
  <img src="docs/assets/quick-dark-en.png" width="297" height="78" alt="Dark · Quick row: click to reveal one app temporarily">
</p>

Settings: startup, menu bar controls and updates. Quit is at the lower left.

<p>
  <img src="docs/assets/settings-en.png" width="297" height="399" alt="Light settings page, with Quit StowRow at the lower left">
  <img src="docs/assets/settings-dark-en.png" width="297" height="399" alt="Dark settings page, with Quit StowRow at the lower left">
</p>

## How to hide menu bar icons on macOS 27

Open **System Settings → Menu Bar**. Under **Allow in the Menu Bar**, turn off the switch for an app to hide its icon. Turn the switch back on to show the icon again. StowRow is designed for switching a group of icons together. [Apple’s menu bar settings guide](https://support.apple.com/en-asia/guide/mac-help/mchlad96d366/mac)

## Why we built StowRow

StowRow grew out of using Hidden Bar to tidy the Mac menu bar. macOS 27 changed how the older spacer-based approach worked and prompted a fresh look at the workflow. Hidden Bar’s direct-download build supports hiding icons on macOS 27 and now offers pinned per-app sections too. We prefer a single drag-and-drop panel without requiring Accessibility or Screen Recording. [Compare with Hidden Bar](docs/en/hidden-bar/index.html)  [Hidden Bar manual](https://github.com/consolelabs/hidden/blob/develop/docs/MANUAL.md#macos-27-direct-download-build)

We wanted to organize apps in a small panel where both groups were visible at once. The intended workflow is to right-click the StowRow icon, drag apps between **Always visible** and **Hidden**, then left-click to hide or reveal the whole hidden group. Groups are saved by app, so changing the order of icons in the menu bar leaves those choices in place.

## Download the preview

[Download StowRow v0.2.0 for Apple silicon](https://github.com/Jambo2018/stow-row/releases/download/v0.2.0/StowRow-macos-arm64.zip) on macOS 27 or later. Unzip it, move StowRow.app to Applications, and open it. The preview uses an ad-hoc signature and Gatekeeper may block it on first launch. [Release notes and SHA-256 checksum](https://github.com/Jambo2018/stow-row/releases/tag/v0.2.0)

The repository tap installs the same published version. Quit normally and confirm your icons are back before upgrading or uninstalling.

```sh
brew tap jambo2018/stow-row https://github.com/Jambo2018/stow-row
brew install --cask jambo2018/stow-row/stowrow
```

## Build the preview from source

Use an Apple silicon Mac, macOS 27 and Xcode 27, including the App Intents metadata processor. From the project directory:

```sh
Scripts/build-app.sh
open .build/StowRow.app
```

Run `Scripts/capture.sh` on a Mac with the listed sample apps to refresh both languages and appearances.

The build script creates and ad-hoc signs a local app bundle in SwiftPM's ignored build directory.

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

After a vX.Y.Z release the workflow uses the uploaded SHA256SUMS to refresh both READMEs, the site, cask and [update feed](docs/update.json), then requests a Pages rebuild. See [release signing and notarization](RELEASING.md).

## Build from source

On an Apple silicon Mac with macOS 27 and Xcode 27, run this from a checkout of the repository:

```sh
Scripts/build-app.sh release
```

Open `.build/StowRow.app`. Quit any running copy of StowRow before starting this build so it can restore its menu bar switches.

## Use StowRow

1. Confirm the selected Control Center folder on first launch. In 0.2.0, right-click the menu bar icon first and choose **Allow Menu Bar Access…**. Only registered third-party app switches are managed. Helpers share their parent’s group.
2. Right-click to open the panel. Drag an app or use its context menu. Assignments are saved locally by bundle ID. Hover for names. Click outside or press Esc to dismiss.
3. Left-click StowRow to hide the **Hidden** group. Click again to reveal it. By default, it stays open until you hide it again. **Always visible** stays unchanged.

### In the 0.4.6 source build

- **Assignments control the switch.** Hidden follows the current group state, even if the app’s switch was off before you assigned it. Always visible keeps the switch on. Always hidden stays off during normal expansion. This applies to saved assignments too.
- **Unassigned apps** appear in the Always visible row but keep their macOS settings. Right-click an app and choose **Set to Always visible** to enable its menu bar switch, or drag it into Hidden. You can also assign a group from **…** in search results.
- **Icon brightness.** Running apps use their normal icons. Apps that aren’t running are dimmed. Search by name to check the menu bar switch separately.
- **Find one app.** Search by name or bundle ID and press Return to reveal the first running hidden match temporarily. Click its original icon to open its menu.
- **Quick row.** Turn on **Show a quick row on click** to choose a running hidden app instead of revealing the whole group. Use the arrow button on the right to toggle the group. This option is off by default.
- **Shortcuts.** Enable in settings: ⌃⌥H toggles the group, ⌃⌥F searches, ⌃⌥B opens the quick row. The optional Always hidden section stays hidden on normal expansion. Option-click StowRow to show everything temporarily.
- **Rehide after leaving.** The default is **Never**. Choose 5, 10, 30 or 60 seconds to hide the group automatically once you leave the menu bar and panel. Upgrades keep the delay you chose. With **Never**, revealing one app or Option-clicking to show all still starts a 10-second timer. After opening a menu, click outside the bar to restart the timer.
- **New apps and startup.** Keep new apps visible, ask, or assign to Hidden. Launch at login and collapse on launch are independent. Login item changes require confirmation.
- **Updates.** Checks the GitHub Pages feed at startup and about daily by default. A dot signals an update. View the release, skip it or check manually in settings. Download and replace the app yourself.

### If the menu bar looks unchanged

Right-click StowRow and confirm the app is in Hidden. In 0.4.6, search for its name to check its status.

- **Off in macOS:** Assign the app to a group.
- **No switch found:** Open the app and wait for it to register a menu bar switch.
- **Not running:** Start the app first. There is no live icon to toggle while it is closed.

If the switch changes but the icon does not, report which direction failed, the app version and any separate helpers.

### Recover missing icons

Right-click StowRow, open settings and choose **Quit StowRow** to restore the switches to their original states. If a switch is on but the icon is missing, save your work and try reopening the affected app.

After an interruption, reopen StowRow to recover pending switches. If restoration is still pending, reopen affected apps, grant access again if needed and choose **Retry restore**. Confirm restoration before uninstalling. If StowRow cannot run, check the app switches in System Settings → Menu Bar.

## Compatibility

| Item | Current evidence |
| --- | --- |
| Apple silicon, macOS 27+ | The arm64 preview builds and launches on macOS 27.2.1. |
| StowRow menu bar control | In 0.4.1 on a Mac mini, expanding and collapsing the group turned all six switches on and off in System Settings. |
| Snipaste 2.9.2-Beta | The native menu bar button disappeared and returned when toggling the group. |
| ChatGPT 26.1209.22210 | On macOS 27.2.1 the icon stayed visible with the switch off. It disappeared after the menu bar service restarted, but neither StowRow nor System Settings could bring it back by turning the switch on. |
| PasteNow | Hiding, single-app reveal and automatic rehide passed in earlier builds. Opening its native menu remains unverified. |
| WPS Cloud Service | Not running during the test. Its icon still needs a live check. |
| Feishu (Lark.app) | In 0.4.2 the native icon followed manual group clicks. Revealing Feishu alone still timed out. |
| WeChat | Sample app; real icon behavior unverified. |
| Notch, multiple displays, sleep and wake | Pending hardware verification. |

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
| Unit tests and build | Tests cover system language selection, saved groups, isolated defaults round-trips, recovery, rollback, layout migration and update manifests. |
| Probe’s own status item | AppKit reported visible, hidden, then restored. The probe’s original native menu entered and exited AppKit tracking. The on-screen window list did not independently confirm icon visibility. |
| Same-session comparison | With ChatGPT already missing after the menu bar service restart, the local 0.2.0 build, 0.4.1 and a 0.4.1 build using the old preference import all hid and restored Snipaste. None brought ChatGPT back. This comparison covers restoration, not the initial failure to hide ChatGPT. |
| Feishu with default settings | The same running icon hid and returned in 0.2.0, 0.4.1 and 0.4.2. After a group reveal, 0.4.1 hid it automatically after about 11 seconds. In 0.4.2 it stayed visible until the next click, 22 seconds later. Revealing Feishu alone via search still hid it again after about 11 seconds. |
| PasteNow with three other apps hidden | The hidden count rose from 3 to 4. Pressing Return in search restored one menu bar button. The count went back to 4 after the timeout. Undo returned PasteNow to Always visible, leaving the original three hidden. |
| Physical sleep and wake | Still unverified. The tests exercise the preview's wake transition in process. |

## Acknowledgments

- **Hidden Bar (Console Labs)** provided the original hide-and-reveal workflow and a reference for macOS 27 compatibility. [Project](https://github.com/consolelabs/hidden)
- **Katazuke (Wada Digital Lab)** inspired the one-click menu bar entry point. [Website](https://en.wadadigitallab.com/katazuke/mac)
- **BarFold** inspired separating icons into visible and hidden groups.
- **MenuBarHider** provided a technical reference for the system’s per-app menu bar switches through its experimental System Settings method. [Implementation notes](https://github.com/happy666End/MenuBarHider#hiding-methods)

Thanks also to the projects we consulted while researching macOS 27 compatibility. [Thaw](https://github.com/thaw-app/Thaw) · [Cornice](https://github.com/SnowDrit/Cornice#macos-27) · [ellipsis](https://github.com/ronny/ellipsis) · [Stash](https://github.com/brentc22/stash)

## License

[MIT](LICENSE). StowRow contains original Swift code, includes original app artwork, uses macOS-provided SF Symbols at runtime, and bundles no third-party dependencies or assets.
