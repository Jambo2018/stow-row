# StowRow

[简体中文](README.zh-CN.md)

StowRow is a native macOS menu bar prototype. Click its tray icon to group running apps into **Always visible** and **Hidden**. These labels describe StowRow's preview. StowRow currently leaves the system menu bar as it is.

## Build and run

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
```

The self-check exercises preview state. The unit tests cover language selection, persistence, recovery state, and compatibility with the earlier preview. Entries previously set to **Always tucked away** appear under **Hidden**.

Promoting the preview to a system menu bar manager requires a separate validation pass on macOS 27.2.1 (26B131):

| Acceptance check | Status in this prototype |
| --- | --- |
| Move the actual PasteNow and WPS Cloud Service status icons out of view | Pending. System icon discovery and hiding are not implemented. |
| Open each app's original status menu from its hidden entry | Pending. The preview offers group assignment only. |
| Keep system icon group placement after sleep and wake | Pending. Saved preview assignments and the wake state transition have unit coverage. |
| Restore the actual icons on failure, pause, or quit | Pending for system icons. The preview performs no system menu bar changes. |

The project uses the public [AppKit status item API](https://developer.apple.com/documentation/appkit/nsstatusitem) for its own menu bar button. The [Hidden Bar 1.11.1 release notes](https://github.com/consolelabs/hidden/releases/tag/v1.11.1) describe a macOS 27 approach that depends on a private Apple framework. That approach is outside the current implementation.

## License

[MIT](LICENSE). StowRow contains original Swift code, uses macOS-provided SF Symbols at runtime, and bundles no third-party dependencies or assets. Katazuke inspired the one-click entry point and BarFold inspired the two-group layout.
