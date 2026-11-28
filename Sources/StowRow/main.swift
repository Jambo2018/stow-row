import AppKit
import StowRowCore

private final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private struct Candidate {
        let id: String
        let name: String
    }

    private struct Move {
        let id: String
        let group: Group
    }

    private let preferences = Preferences(defaults: UserDefaults(suiteName: "app.stowrow.prototype")!)
    private var status: NSStatusItem?
    private var preference = LanguagePreference.system
    private var layout = Layout()
    private var mode = PreviewMode.grouped

    private var language: Language { preference.language(preferred: Locale.preferredLanguages) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        preference = preferences.language
        layout = preferences.layout

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        status = item
        updateStatusButton()

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil
        )
    }

    private func t(_ english: String, _ chinese: String) -> String {
        language.string(english, chinese)
    }

    private func updateStatusButton() {
        guard let button = status?.button else { return }
        let label = mode == .paused
            ? t("StowRow — preview paused", "StowRow · 预览已暂停")
            : t("StowRow — menu bar layout preview", "StowRow · 菜单栏布局预览")
        button.image = NSImage(systemSymbolName: "tray.full", accessibilityDescription: label)
        button.title = button.image == nil ? "StowRow" : ""
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }

    private func candidates() -> [Candidate] {
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications.compactMap { app -> Candidate? in
            guard let id = app.bundleIdentifier, let name = app.localizedName,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  app.activationPolicy == .regular || app.activationPolicy == .accessory ||
                    id == "cn.wps.wpscloudsvr",
                  seen.insert(id).inserted else { return nil }
            let displayName = id == "cn.wps.wpscloudsvr" ? t("WPS Cloud Service", "WPS 云服务") : name
            return Candidate(id: id, name: displayName)
        }.sorted { lhs, rhs in
            let order = lhs.name.localizedStandardCompare(rhs.name)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, action: Selector? = nil, value: Any? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = value
        menu.addItem(item)
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === status?.menu else { return }
        rebuildMenu(menu)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        updateStatusButton()

        add(menu, t("Layout preview · running apps", "布局预览 · 运行中的应用"))
        add(menu, t("System menu bar controls unavailable", "暂无法控制系统菜单栏"))
        menu.addItem(.separator())

        let apps = candidates()
        if mode.showsGroups {
            for group in Group.allCases {
                let matches = apps.filter { layout.group(for: $0.id) == group }
                add(menu, group.title(language)).submenu = list(matches)
            }
        } else {
            add(menu, t("All Apps", "全部应用")).submenu = list(apps)
        }

        menu.addItem(.separator())
        if mode != .paused {
            let title = mode == .showAll ? t("Show Groups", "返回分组") : t("Show All", "显示全部")
            add(menu, title, action: #selector(toggleShowAll))
        }
        let pauseTitle = mode == .paused ? t("Resume Preview", "恢复预览") : t("Pause Preview", "暂停预览")
        add(menu, pauseTitle, action: #selector(togglePause))

        menu.addItem(.separator())
        let languages = NSMenu()
        for option in LanguagePreference.allCases {
            let title: String
            switch option {
            case .system: title = t("Follow macOS", "跟随 macOS")
            case .simplifiedChinese: title = "简体中文"
            case .english: title = "English"
            }
            let item = add(languages, title, action: #selector(setLanguage(_:)), value: option.rawValue)
            item.state = option == preference ? .on : .off
        }
        add(menu, t("Settings · Language", "设置 · 语言")).submenu = languages
        add(menu, t("Quit StowRow", "退出 StowRow"), action: #selector(quit))
    }

    private func list(_ apps: [Candidate]) -> NSMenu {
        let menu = NSMenu()
        if apps.isEmpty {
            add(menu, t("No apps", "暂无应用"))
        }
        for app in apps {
            let item = add(menu, app.name)
            guard mode.canMoveItems else { continue }
            let choices = NSMenu()
            for group in Group.allCases {
                let choice = add(choices, group.title(language), action: #selector(move(_:)),
                                 value: Move(id: app.id, group: group))
                choice.state = layout.group(for: app.id) == group ? .on : .off
            }
            item.submenu = choices
        }
        return menu
    }

    @objc private func toggleShowAll() {
        mode.toggleShowAll()
    }

    @objc private func togglePause() {
        mode.togglePause()
        updateStatusButton()
    }

    @objc private func move(_ sender: NSMenuItem) {
        guard mode.canMoveItems, let move = sender.representedObject as? Move else { return }
        layout.move(move.id, to: move.group)
        preferences.layout = layout
    }

    @objc private func setLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let chosen = LanguagePreference(rawValue: raw) else { return }
        preference = chosen
        preferences.language = chosen
        updateStatusButton()
    }

    @objc private func didWake(_ notification: Notification) {
        mode.didWake()
        updateStatusButton()
    }

    @objc private func quit() { NSApplication.shared.terminate(nil) }
}

if CommandLine.arguments.dropFirst() == ["--self-check"] {
    var layout = Layout()
    layout.move("example.preview-only", to: .tucked)
    var mode = PreviewMode.grouped
    mode.toggleShowAll()
    guard layout.group(for: "example.preview-only") == .tucked,
          !mode.showsGroups,
          LanguagePreference.system.language(preferred: ["zh-Hans-CN"]) == .simplifiedChinese else { exit(1) }
    mode.togglePause()
    mode.didWake()
    guard !mode.canMoveItems, layout.group(for: "example.preview-only") == .tucked else { exit(1) }
    mode.togglePause()
    layout.reset()
    guard mode.showsGroups, layout.group(for: "example.preview-only") == .visible else { exit(1) }
    print("StowRow self-check passed (preview state)")
} else {
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    let delegate = App()
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
}
