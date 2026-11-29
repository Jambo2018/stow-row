import AppKit
import StowRowCore
import SwiftUI

private final class App: NSObject, NSApplicationDelegate {
    private let preferences = Preferences(defaults: UserDefaults(suiteName: "app.stowrow.prototype")!)
    private let visibility = MenuBarVisibility()
    private var status: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var settingsHost: NSHostingController<SettingsView>?
    private var settingsMessage: String?
    private var preference = LanguagePreference.system
    private var layout = Layout()
    private var isPaused = false

    private var language: Language { preference.language(preferred: Locale.preferredLanguages) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        preference = preferences.language
        layout = preferences.layout
        try? visibility.restore()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(statusClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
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
        if isPaused {
            label = t("StowRow · Paused", "StowRow · 已暂停")
        } else if collapsed {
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
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.type == .rightMouseDown ||
            event?.modifierFlags.contains(.control) == true {
            showSettings()
        } else {
            toggleVisibility()
        }
    }

    private func toggleVisibility() {
        guard !isPaused else {
            showSettings()
            return
        }
        settingsMessage = nil
        do {
            if visibility.hasChangesToRestore {
                try visibility.restore()
            } else {
                let selected = layout.hiddenBundleIdentifiers.filter(canManage)
                guard !selected.isEmpty else {
                    showSettings()
                    return
                }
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

    private func settingsApplications(registered: [String: Bool]?, managed: Set<String>) -> [SettingsApplication] {
        let workspace = NSWorkspace.shared
        var running: [String: NSRunningApplication] = [:]
        for app in workspace.runningApplications {
            guard let id = app.bundleIdentifier, canManage(id) else { continue }
            if registered != nil || app.activationPolicy == .regular || app.activationPolicy == .accessory ||
                id == "cn.wps.wpscloudsvr" {
                running[id] = app
            }
        }
        let registeredIDs = registered.map { Set($0.keys.filter(canManage)) }
        let identifiers = (registeredIDs ?? Set(running.keys)).union(layout.hiddenBundleIdentifiers.filter(canManage))
        return identifiers.compactMap { id -> SettingsApplication? in
            let app = running[id]
            let url = app?.bundleURL ?? workspace.urlForApplication(withBundleIdentifier: id)
            guard app != nil || url != nil || layout.group(for: id) == .tucked else { return nil }
            let icon = app?.icon ?? url.map { workspace.icon(forFile: $0.path) }
            let name: String
            if id == "cn.wps.wpscloudsvr" {
                name = t("WPS Cloud Service", "WPS 云服务")
            } else {
                name = app?.localizedName
                    ?? url.map { $0.deletingPathExtension().lastPathComponent }
                    ?? id
            }
            return SettingsApplication(id: id, name: name, icon: icon, group: layout.group(for: id),
                                       isDisabledInSystemSettings: registered?[id] == false && !managed.contains(id))
        }.sorted { lhs, rhs in
            let order = lhs.name.localizedStandardCompare(rhs.name)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }

    private func makeSettingsView() -> SettingsView {
        let registered = try? visibility.states()
        let managed = (try? visibility.recordedIdentifiers()) ?? []
        let canCollapse = layout.hiddenBundleIdentifiers.contains { canManage($0) && registered?[$0] == true }
        return SettingsView(
            language: language,
            preference: preference,
            apps: settingsApplications(registered: registered, managed: managed),
            hasAccess: registered != nil,
            isCollapsed: visibility.hasChangesToRestore,
            isPaused: isPaused,
            canCollapse: canCollapse,
            message: settingsMessage ?? (isPaused ? t("Menu bar management is paused.", "菜单栏管理已暂停。") : nil),
            move: { [weak self] in self?.move($0, to: $1) ?? false },
            setLanguage: { [weak self] in self?.setLanguage($0) },
            requestAccess: { [weak self] in self?.requestFolderAccess() },
            toggleVisibility: { [weak self] in self?.toggleVisibility() },
            togglePause: { [weak self] in self?.togglePause() },
            quit: { NSApp.terminate(nil) }
        )
    }

    private func showSettings() {
        if let settingsWindow, let settingsHost {
            settingsHost.rootView = makeSettingsView()
            settingsWindow.title = t("StowRow Settings", "StowRow 设置")
            settingsWindow.makeKeyAndOrderFront(nil)
            settingsWindow.orderFrontRegardless()
            return
        }

        let host = NSHostingController(rootView: makeSettingsView())
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 680, height: 460),
            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        window.title = t("StowRow Settings", "StowRow 设置")
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.contentViewController = host
        window.minSize = NSSize(width: 540, height: 400)
        window.setContentSize(NSSize(width: 680, height: 460))
        window.center()
        settingsHost = host
        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    private func refresh() {
        updateStatusButton()
        if settingsWindow?.isVisible == true {
            settingsWindow?.title = t("StowRow Settings", "StowRow 设置")
            settingsHost?.rootView = makeSettingsView()
        }
    }

    private func move(_ id: String, to group: StowRowCore.Group) -> Bool {
        guard canManage(id), layout.group(for: id) != group else { return false }
        var updated = layout
        updated.move(id, to: group)
        settingsMessage = nil
        do {
            if visibility.hasChangesToRestore {
                _ = try visibility.hide(updated.hiddenBundleIdentifiers.filter(canManage))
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

    private func setLanguage(_ chosen: LanguagePreference) {
        preference = chosen
        preferences.language = chosen
        settingsMessage = nil
        refresh()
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

    private func togglePause() {
        settingsMessage = nil
        do {
            try visibility.restore()
            isPaused.toggle()
        } catch {
            reportVisibilityError()
        }
        refresh()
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
          LanguagePreference.system.language(preferred: ["zh-Hans-CN"]) == .simplifiedChinese else { exit(1) }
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
