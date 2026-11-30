import AppKit
import ServiceManagement
import StowRowCore
import SwiftUI

private final class App: NSObject, NSApplicationDelegate {
    private let preferences = Preferences(defaults: UserDefaults(suiteName: "app.stowrow.prototype")!)
    private let visibility = MenuBarVisibility()
    private var status: NSStatusItem?
    private var settingsWindow: SettingsApplicationGrid.Panel?
    private var settingsHost: NSHostingController<SettingsView>?
    private var settingsMessage: String?
    private let loginItem: LaunchAtLogin
    private var layout = Layout()

    private var language: Language { Language.system(preferred: Locale.preferredLanguages) }

    init(loginItem: LaunchAtLogin = .system) {
        self.loginItem = loginItem
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        layout = preferences.layout
        try? visibility.restore()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseDown])

            let settingsView = StatusItemSettingsView(frame: button.bounds)
            settingsView.autoresizingMask = [.width, .height]
            settingsView.openSettings = { [weak self] in self?.openSettingsAfterStatusClick() }
            button.addSubview(settingsView)
        }
        status = item
        updateStatusButton()

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    private func t(_ english: String, _ chinese: String) -> String {
        language.string(english, chinese)
    }

    private func updateStatusButton() {
        guard let button = status?.button else { return }
        let collapsed = visibility.hasChangesToRestore
        let label: String
        if collapsed {
            label = t("StowRow · Show hidden icons", "StowRow · 显示已收起图标")
        } else {
            label = t("StowRow · Hide selected icons", "StowRow · 收起所选图标")
        }
        button.image = NSImage(systemSymbolName: collapsed ? "tray" : "tray.full", accessibilityDescription: label)
        button.title = button.image == nil ? "StowRow" : ""
        button.toolTip = label + t(" · Right-click for settings", " · 右键打开设置")
        button.setAccessibilityLabel(label)
    }

    @objc private func statusClicked() {
        if StatusItemSettingsView.isSettingsClick(NSApp.currentEvent,
                                                 controlPressed: NSEvent.modifierFlags.contains(.control)) {
            openSettingsAfterStatusClick()
        } else {
            toggleVisibility()
        }
    }

    private func openSettingsAfterStatusClick() {
        let clickLocation = NSEvent.mouseLocation
        DispatchQueue.main.async { [weak self] in
            self?.showSettings(clickLocation: clickLocation)
        }
    }

    private func toggleVisibility() {
        settingsMessage = nil
        do {
            if visibility.hasChangesToRestore {
                try visibility.restore()
            } else {
                guard !layout.hiddenBundleIdentifiers.isEmpty else {
                    showSettings()
                    return
                }
                let registered = try visibility.states()
                let entries = applicationEntries(registered: registered)
                let selected = hiddenSwitches(in: entries, layout: layout, registered: registered)
                if try visibility.hide(selected) == 0 {
                    settingsMessage = t("Choose an app whose icon is enabled in macOS.", "请选择一个在系统设置中已打开菜单栏图标的应用。")
                    showSettings()
                }
            }
            refresh()
        } catch {
            reportVisibilityError()
            showSettings()
        }
    }

    private func canManage(_ id: String) -> Bool {
        id != Bundle.main.bundleIdentifier && !id.hasPrefix("com.apple.")
    }

    private struct ApplicationEntry {
        let url: URL
        var family: ApplicationFamily
    }

    private func owner(for identifier: String, locatedAt url: URL?, locate: (String) -> URL?) -> (String, URL)? {
        let outerURL = url.flatMap { ApplicationFamily.outerApplicationURL(containing: $0.resolvingSymlinksInPath()) }
        let outerID = outerURL.flatMap { Bundle(url: $0)?.bundleIdentifier }
        if let outerURL, let outerID, outerID != identifier {
            return (outerID, outerURL)
        }

        // Launch Services can report an embedded helper without its bundle path.
        let knownOwners: [String]
        switch identifier {
        case "com.tencent.flue.WeChatAppEx", "com.tencent.xinWeChat.WeChatHelper", "com.tencent.xinWeChat.xplayer":
            knownOwners = ["com.tencent.xinWeChat"]
        case "cn.wps.wpscloudsvr", "cn.wps.wpslaunchhelper":
            knownOwners = ["com.kingsoft.wpsoffice.mac", "com.kingsoft.wpsoffice.mac.global"]
        default:
            guard let outerURL, let outerID else { return nil }
            return (outerID, outerURL)
        }

        for ownerID in knownOwners {
            if let ownerURL = locate(ownerID), Bundle(url: ownerURL)?.bundleIdentifier == ownerID {
                return (ownerID, ownerURL)
            }
        }
        return nil
    }

    private func applicationEntries(registered: [String: Bool]?) -> [ApplicationEntry] {
        let workspace = NSWorkspace.shared
        var running: [String: NSRunningApplication] = [:]
        for app in workspace.runningApplications {
            guard let identifier = app.bundleIdentifier, canManage(identifier) else { continue }
            if running[identifier]?.bundleURL == nil {
                running[identifier] = app
            }
        }
        func locate(_ identifier: String) -> URL? {
            running[identifier]?.bundleURL
                ?? workspace.urlForApplication(withBundleIdentifier: identifier)
                ?? running[identifier]?.executableURL
        }
        let candidates = registered.map { Set($0.keys) } ?? Set(running.compactMap { identifier, app in
            app.activationPolicy == .prohibited ? nil : identifier
        })

        var entries: [String: ApplicationEntry] = [:]
        let identifiers = candidates.union(layout.hiddenBundleIdentifiers)
        for identifier in identifiers where canManage(identifier) {
            guard let (ownerID, ownerURL) = owner(for: identifier, locatedAt: locate(identifier), locate: locate),
                  canManage(ownerID) else { continue }
            if entries[ownerID] == nil {
                entries[ownerID] = ApplicationEntry(url: ownerURL, family: ApplicationFamily(identifier: ownerID))
            }
            entries[ownerID]?.family.members.insert(identifier)
        }
        return Array(entries.values)
    }

    private func hiddenSwitches(in entries: [ApplicationEntry], layout: StowRowCore.Layout, registered: [String: Bool]) -> Set<String> {
        var selected = Set<String>()
        for entry in entries where layout.group(for: entry.family) == .tucked {
            selected.formUnion(entry.family.registeredMembers(in: registered))
        }
        return selected
    }

    private func settingsApplications(_ entries: [ApplicationEntry], registered: [String: Bool]?,
                                      managed: Set<String>) -> [SettingsApplication] {
        entries.map { entry in
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: entry.family.identifier).first
            let bundle = Bundle(url: entry.url)
            let name: String
            switch entry.family.identifier {
            case "com.kingsoft.wpsoffice.mac", "com.kingsoft.wpsoffice.mac.global":
                name = "WPS Office"
            case "com.tencent.xinWeChat":
                name = t("WeChat", "微信")
            default:
                name = app?.localizedName
                    ?? bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                    ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
                    ?? entry.url.deletingPathExtension().lastPathComponent
            }
            let switches = entry.family.registeredMembers(in: registered ?? [:])
            let disabled = !switches.isEmpty && switches.allSatisfy { registered?[$0] == false && !managed.contains($0) }
            return SettingsApplication(id: entry.family.identifier, name: name,
                                       icon: NSWorkspace.shared.icon(forFile: entry.url.path),
                                       group: layout.group(for: entry.family), isDisabledInSystemSettings: disabled)
        }.sorted { lhs, rhs in
            let order = lhs.name.localizedStandardCompare(rhs.name)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }

    private func makeSettingsView() -> SettingsView {
        let registered = try? visibility.states()
        let managed = (try? visibility.recordedIdentifiers()) ?? []
        let entries = applicationEntries(registered: registered)
        let loginStatus = loginItem.status()
        let approvalMessage = loginStatus == .requiresApproval
            ? t("Allow StowRow in System Settings → General → Login Items & Extensions.",
                "请在「系统设置 → 通用 → 登录项与扩展」中允许 StowRow。")
            : nil
        return SettingsView(
            language: language,
            launchesAtLogin: LaunchAtLogin.isSelected(loginStatus),
            apps: settingsApplications(entries, registered: registered, managed: managed),
            hasAccess: registered != nil,
            message: settingsMessage ?? approvalMessage,
            move: { [weak self] in self?.move($0, to: $1) ?? false },
            requestLaunchAtLogin: { [weak self] in self?.confirmLaunchAtLogin($0) },
            requestAccess: { [weak self] in self?.requestFolderAccess() },
            quit: { NSApp.terminate(nil) }
        )
    }

    private func settingsFrame(clickLocation: NSPoint?) -> NSRect? {
        let buttonLocation = status?.button.flatMap { button -> NSPoint? in
            guard let window = button.window else { return nil }
            let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
            return NSPoint(x: rect.midX, y: rect.midY)
        }
        let screens = NSScreen.screens
        func menuBarScreen(for point: NSPoint?) -> NSScreen? {
            guard let point else { return nil }
            return screens.first {
                SettingsPanelPlacement.isMenuBarPoint(point, on: $0.frame, visibleFrame: $0.visibleFrame)
            }
        }

        let clickScreen = menuBarScreen(for: clickLocation)
        let buttonScreen = menuBarScreen(for: buttonLocation)
        guard let screen = clickScreen ?? buttonScreen ?? NSScreen.main ?? screens.first else { return nil }
        let anchorX: CGFloat?
        if let clickLocation, clickScreen != nil {
            if let buttonLocation, buttonScreen === clickScreen, abs(buttonLocation.x - clickLocation.x) < 24 {
                anchorX = buttonLocation.x
            } else {
                anchorX = clickLocation.x
            }
        } else {
            anchorX = buttonLocation.flatMap { buttonScreen == nil ? nil : $0.x }
        }
        return SettingsPanelPlacement.frame(size: NSSize(width: 360, height: 552),
                                            in: screen.visibleFrame, anchorX: anchorX)
    }

    private func showSettings(clickLocation: NSPoint? = nil) {
        guard let frame = settingsFrame(clickLocation: clickLocation) else { return }
        if let settingsWindow, let settingsHost {
            settingsHost.rootView = makeSettingsView()
            settingsWindow.title = t("StowRow Settings", "StowRow 设置")
            settingsWindow.setFrame(frame, display: true)
            settingsWindow.present()
            return
        }

        let host = NSHostingController(rootView: makeSettingsView())
        host.sizingOptions = []
        let material = NSVisualEffectView()
        material.material = .popover
        material.blendingMode = .behindWindow
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = 16
        material.layer?.masksToBounds = true

        let content = NSViewController()
        content.view = material
        content.addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        material.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: material.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: material.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: material.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: material.bottomAnchor)
        ])

        let window = SettingsApplicationGrid.Panel(
            contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        window.title = t("StowRow Settings", "StowRow 设置")
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.contentViewController = content
        window.setFrame(frame, display: true)
        settingsHost = host
        settingsWindow = window
        window.present()
    }

    private func refresh() {
        updateStatusButton()
        if settingsWindow?.isVisible == true {
            settingsWindow?.title = t("StowRow Settings", "StowRow 设置")
            settingsHost?.rootView = makeSettingsView()
        }
    }

    private func move(_ id: String, to group: StowRowCore.Group) -> Bool {
        let registered = try? visibility.states()
        let entries = applicationEntries(registered: registered)
        guard let family = entries.first(where: { $0.family.identifier == id })?.family,
              layout.group(for: family) != group else { return false }
        var updated = layout
        updated.move(family, to: group)
        settingsMessage = nil
        do {
            if visibility.hasChangesToRestore {
                guard let registered else { throw MenuBarVisibility.Failure.accessRequired }
                _ = try visibility.hide(hiddenSwitches(in: entries, layout: updated, registered: registered))
            }
            layout = updated
            preferences.layout = layout
            refresh()
            return true
        } catch {
            reportVisibilityError()
            refresh()
            return false
        }
    }

    private func confirmLaunchAtLogin(_ enabled: Bool) {
        guard let window = settingsWindow, window.attachedSheet == nil else { return }
        guard enabled != LaunchAtLogin.isSelected(loginItem.status()) else {
            refresh()
            return
        }

        let alert = NSAlert()
        alert.messageText = enabled
            ? t("Launch StowRow at login?", "登录时自动启动 StowRow？")
            : t("Stop launching StowRow at login?", "关闭 StowRow 登录时启动？")
        alert.informativeText = enabled
            ? t("StowRow will open automatically when you log in to your Mac.",
                "登录这台 Mac 时，StowRow 将自动打开。")
            : t("You can open StowRow from Applications whenever you need it.",
                "需要时，你仍可从「应用程序」打开 StowRow。")
        alert.addButton(withTitle: enabled ? t("Enable", "开启") : t("Disable", "关闭"))
        alert.addButton(withTitle: t("Cancel", "取消")).keyEquivalent = "\u{1B}"
        alert.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            if response == .alertFirstButtonReturn {
                self.settingsMessage = nil
                do {
                    try self.loginItem.setEnabled(enabled)
                } catch {
                    self.settingsMessage = self.t(
                        "Couldn’t change login behavior. Check System Settings → General → Login Items & Extensions.",
                        "未能更改登录时启动设置。请检查「系统设置 → 通用 → 登录项与扩展」。"
                    )
                }
            }
            self.refresh()
        }
    }

    private func requestFolderAccess() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.directoryURL = visibility.settingsFolder
        panel.message = t(
            "Select this Control Center folder to let StowRow change per-app menu bar switches.",
            "请选择当前的 Control Center 文件夹，让 StowRow 修改逐应用菜单栏显示开关。"
        )
        panel.prompt = t("Allow Access", "允许访问")
        guard let settingsWindow else { return }
        panel.beginSheetModal(for: settingsWindow) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                try self.visibility.rememberAccess(to: url)
                try self.visibility.restore()
                self.settingsMessage = nil
            } catch {
                self.reportVisibilityError()
            }
            self.refresh()
        }
    }

    private func reportVisibilityError() {
        settingsMessage = t(
            "Couldn’t update the menu bar. Check Control Center folder access or the app switches in System Settings → Menu Bar.",
            "未能更新菜单栏。请检查 Control Center 文件夹授权，或在「系统设置 → 菜单栏」中查看应用开关。"
        )
    }

    @objc private func didWake(_ notification: Notification) {
        refresh()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        do {
            try visibility.restore()
            return .terminateNow
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = t("Couldn’t restore menu bar icons", "未能恢复菜单栏图标")
            alert.informativeText = t(
                "Keep StowRow open to retry, or quit and let it try again next time it opens.",
                "可保留 StowRow 以重试，或退出并在下次启动时再次尝试恢复。"
            )
            alert.addButton(withTitle: t("Keep StowRow Open", "保留 StowRow"))
            alert.addButton(withTitle: t("Quit", "退出"))
            return alert.runModal() == .alertSecondButtonReturn ? .terminateNow : .terminateCancel
        }
    }
}

if CommandLine.arguments.dropFirst() == ["--self-check"] {
    var layout = Layout()
    layout.move("example.preview-only", to: .tucked)
    var mode = PreviewMode.grouped
    mode.toggleShowAll()
    guard layout.group(for: "example.preview-only") == .tucked,
          !mode.showsGroups,
          Language.system(preferred: ["zh-Hans-CN"]) == .simplifiedChinese else { exit(1) }
    mode.togglePause()
    mode.didWake()
    guard !mode.canMoveItems, layout.group(for: "example.preview-only") == .tucked else { exit(1) }
    mode.togglePause()
    layout.reset()
    guard mode.showsGroups, layout.group(for: "example.preview-only") == .visible else { exit(1) }
    print("StowRow self-check passed")
} else {
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    let delegate = App()
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
}
