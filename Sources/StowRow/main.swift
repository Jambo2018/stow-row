import AppKit
import ServiceManagement
import StowRowCore
import SwiftUI

@MainActor
private final class App: NSObject, NSApplicationDelegate {
    private let defaults = UserDefaults.standard
    private let visibility = MenuBarVisibility()
    private let updates = UpdateChecker()
    private let loginItem = LaunchAtLogin.system
    private let autoHide = AutoHide()
    private var updateTimer: Timer?
    private var status: NSStatusItem?
    private var settingsWindow: SettingsApplicationGrid.Panel?
    private let model = PanelModel(language: .system(preferred: Locale.preferredLanguages))
    private lazy var catalog = ApplicationCatalog(language: model.language)
    private lazy var hotKeys = HotKeys { [weak self] in self?.shortcut($0) }
    private var layout: StowRowCore.Layout
    private var live = SwitchState(allowed: [:], owned: [])
    private var userRevealed = false
    private var terminating = false
    private var pendingToggle = false
    private var rescan: Task<Void, Never>?

    override init() {
        let old = Preferences(defaults: UserDefaults(suiteName: "app.stowrow.prototype")!)
        layout = Preferences(defaults: .standard).savedLayout ?? old.layout
        super.init()
        model.action = { [weak self] action in self?.handle(action) }
        model.scheduleChanged = { [weak self] in self?.scheduleCollapse() }
    }

    private func t(_ en: String, _ zh: String) -> String { model.language.string(en, zh) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let id = Bundle.main.bundleIdentifier,
           let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: {
               $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
           }) {
            other.activate()
            exit(0)
        }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseDown])
            let overlay = StatusItemSettingsView(frame: button.bounds)
            overlay.autoresizingMask = [.width, .height]
            overlay.openSettings = { [weak self] in self?.openSettingsAfterStatusClick() }
            button.addSubview(overlay)
        }
        status = item
        updateStatusButton()
        refreshLogin()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(didWake), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(didLaunchApp), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(didTerminateApp), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        checkForUpdates()
        updateTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkForUpdates() }
        }
        performOperation {
            if self.defaults.bool(forKey: "hotKeys") { self.configureKeys(true) }
            let existing = try await self.visibility.pending()
            if existing.isEmpty, !(await self.visibility.hasAccessGrant()) {
                self.model.page = .welcome
                self.showSettings()
                return
            }
            try await self.connect()
            if self.model.message != nil { self.showSettings() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openPanel()
        return false
    }

    private func performOperation(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !model.busy, !terminating else { return }
        model.busy = true
        model.message = nil
        autoHide.stop()
        Task {
            do { try await operation() }
            catch {
                await self.report(error)
                self.pendingToggle = false
            }
            self.model.busy = false
            self.updateStatusButton()
            if self.terminating { await self.finishQuit(); return }
            self.scheduleCollapse()
            if self.pendingToggle && !self.model.busy {
                self.pendingToggle = false
                self.toggleVisibility()
            }
        }
    }

    private func connect() async throws {
        let pending = try await visibility.pending()
        if !pending.isEmpty { model.needsRecovery = true }
        live = pending.isEmpty ? try await visibility.inspect() : try await visibility.apply(nil)
        model.hasAccess = true
        model.page = .layout
        model.needsRecovery = !live.unresolved.isEmpty
        model.pending = live.unresolved.sorted()
        model.mode = .expanded
        model.isPaused = false
        refreshApps()
        guard !model.needsRecovery else { showSettings(); return }
        try await reconcile(launch: true)
    }

    private func refreshApps() {
        let entries = catalog.entries(registered: live.allowed, layout: layout)
        model.apps = catalog.applications(entries, layout: layout, switches: live, mode: model.mode)
        model.usesPermanent = layout.usesPermanentGroup
        if model.usesPermanent { model.thirdGroup = true }
        refreshLogin()
    }

    private func reconcile(launch: Bool = false) async throws {
        guard model.hasAccess, !model.needsRecovery else { return }
        if !launch { live = try await visibility.inspect(); refreshApps() }
        guard live.unresolved.isEmpty else { throw VisibilityIssue.recoveryRequired }

        let ids = Set(model.apps.filter { $0.state != .unregistered }.map(\.id))
        let known = Set(defaults.stringArray(forKey: "knownApps") ?? Array(ids))
        let added = ids.subtracting(known)
        var next = layout
        model.newApps.formIntersection(ids)
        if model.policy != .ask { model.newApps.removeAll() }
        if !model.isPaused {
            let newApps = model.apps.filter { added.contains($0.id) && $0.state == .enabled && !$0.isAssigned }
            switch model.policy {
            case .show: break
            case .ask:
                model.newApps.formUnion(newApps.map(\.id))
                if !newApps.isEmpty && model.page != .settings { model.page = .layout; showSettings() }
            case .hide:
                for app in newApps { next.move(app.id, to: .tucked) }
            }
        }
        let mode: RevealMode = launch && model.startHidden && next.hiddenBundleIdentifiers.count > 0
            ? .collapsed : model.mode
        if !model.isPaused {
            try await transition(to: mode, layout: next)
            defaults.set(Array(known.union(ids).subtracting(model.newApps)), forKey: "knownApps")
        }
    }

    // Stage the layout until IO has succeeded. A failed edit leaves the last good layout intact.
    private func transition(to mode: RevealMode, layout proposed: StowRowCore.Layout? = nil) async throws {
        guard model.hasAccess && !model.needsRecovery else { throw VisibilityIssue.recoveryRequired }
        let target = proposed ?? layout
        let entries = catalog.entries(registered: live.allowed, layout: target)
        let plan = mode.plan(entries.map(\.family), layout: target, registered: live.allowed)
        let encoded = target != layout ? try JSONEncoder().encode(target) : nil
        // Layout edits while paused only save assignments until the user resumes.
        let editingWhilePaused = model.isPaused && proposed != nil
        let result = editingWhilePaused ? live : try await visibility.apply(plan)
        if let encoded {
            defaults.set(encoded, forKey: "layout")
            layout = target
        }
        live = result
        model.mode = editingWhilePaused ? .all : mode
        refreshApps()
        if model.mode == .collapsed && plan.hiding.isEmpty {
            if target.hiddenBundleIdentifiers.isEmpty { model.mode = .expanded; return }
            model.mode = .expanded
            model.message = t("No menu bar switches found. Start the assigned apps first.", "未找到菜单栏开关，请先启动已分组的应用。")
            showSettings()
        }
    }

    private func restore() async throws {
        if !live.owned.isEmpty { model.needsRecovery = true }
        live = try await visibility.apply(nil)
        model.pending = live.unresolved.sorted()
        model.needsRecovery = !model.pending.isEmpty
        model.hasAccess = true
        userRevealed = false
        model.isPaused = true
        model.mode = .all
        refreshApps()
        if model.needsRecovery {
            model.page = .layout
            showSettings()
        }
    }

    private func toggleVisibility() {
        // A click can arrive while an app launch or opening the panel refreshes the
        // switches. Keep it until the current edit finishes; two clicks cancel out.
        guard !terminating else { return }
        if model.busy { pendingToggle.toggle(); return }
        guard model.canEdit else { openPanel(); return }
        performOperation { [self] in
            // A new status item can register after the launch scan, or before it fires.
            // Resolve this click against macOS, not the last panel snapshot.
            let current = try await visibility.inspect()
            guard current.unresolved.isEmpty else { throw VisibilityIssue.recoveryRequired }
            if current != live {
                live = current
                refreshApps()
            }
            guard model.canToggleGroup else { return }
            let mode: RevealMode = model.mode.isCollapsed || !model.hasTargets ? .expanded : .collapsed
            try await transition(to: mode)
            model.isPaused = false
            userRevealed = mode == .expanded
            if model.page == .quick { settingsWindow?.orderOut(nil) }
        }
    }

    private func reveal(_ id: String) {
        guard model.canEdit, model.revealable.contains(where: { $0.id == id }) else { return }
        performOperation {
            try await self.transition(to: .single(id, fromCollapsed: self.model.mode.isCollapsed))
            self.userRevealed = true
            self.settingsWindow?.orderOut(nil)
        }
    }

    private func move(_ id: String, to group: StowRowCore.Group) {
        guard model.canEdit,
              let entry = catalog.entries(registered: live.allowed, layout: layout).first(where: { $0.family.identifier == id })
        else { return }
        var next = layout
        next.move(entry.family, to: group)
        performOperation {
            try await self.transition(to: self.model.mode, layout: next)
            self.acknowledge(id)
        }
    }

    private func acknowledge(_ id: String) {
        model.newApps.remove(id)
        let known = Set(defaults.stringArray(forKey: "knownApps") ?? [])
        defaults.set(Array(known.union([id])), forKey: "knownApps")
    }

    private func handle(_ action: PanelAction) {
        switch action {
        case .toggle: toggleVisibility()
        case .showAll:
            performOperation { try await self.transition(to: .all); self.model.isPaused = false; self.userRevealed = true }
        case .restore: performOperation { try await self.restore() }
        case .retry: performOperation { try await self.connect() }
        case .reveal(let id): reveal(id)
        case .move(let id, let group): move(id, to: group)
        case .acknowledge(let id): acknowledge(id)
        case .access: requestFolderAccess()
        case .systemSettings:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!)
        case .login(let enabled): confirmLaunchAtLogin(enabled)
        case .hotKeys(let enabled): configureKeys(enabled)
        case .update: checkForUpdates(manually: true)
        case .ignoreUpdate: updates.ignore(); updateStatusButton()
        case .quit: NSApp.terminate(nil)
        }
    }

    private func report(_ error: Error) async {
        let pending = try? await visibility.pending()
        model.pending = pending?.sorted() ?? []
        let state = try? await visibility.inspect()
        let issue = error as? VisibilityIssue
        model.needsRecovery = pending == nil || issue == .recoveryRequired ||
            (!(pending?.isEmpty ?? true) && (pending != live.owned || state == nil || state?.unresolved.isEmpty == false ||
                                           model.needsRecovery || !model.hasAccess))
        if let state {
            live = state
            model.hasAccess = true
            refreshApps()
        } else { model.hasAccess = false }
        model.page = .layout
        switch issue {
        case .access:
            model.message = t("Folder access failed. Choose the Control Center folder again.", "文件夹访问失败，请重新选择 Control Center 文件夹。")
        case .conflict:
            model.message = t("Settings changed during the edit. Check the layout and retry.", "系统设置刚刚发生变化，请检查后重试。")
        case .timedOut:
            model.message = t("macOS did not respond in time. Retry.", "系统响应超时，请重试。")
        case .journal:
            model.message = t("Cannot read or save the recovery record. Check the switches manually.", "无法读写恢复记录，请手动核对系统开关。")
        case .recoveryRequired:
            model.message = t("Some switches are missing. Restart the affected apps and retry.", "部分开关缺失，请重新打开相关应用并重试。")
        case .rejected:
            model.message = t("macOS did not apply all changes. Check Menu Bar settings.", "系统未应用所有更改，请核对菜单栏设置。")
        case nil:
            model.message = error is MenuBarSwitches.UnsupportedFormat
                ? t("Unsupported menu bar settings format. No further writes.", "无法识别系统菜单栏格式，已停止写入。")
                : error.localizedDescription
        }
        showSettings()
    }

    private func scheduleCollapse() {
        autoHide.stop()
        guard userRevealed, model.canEdit, !model.isPaused, model.hasTargets,
              let delay = model.mode.rehideDelay(configured: model.delay) else { return }
        autoHide.start(seconds: delay, panel: settingsWindow) { [weak self] in
            guard let self, self.model.canEdit else { return }
            let next: RevealMode = self.model.mode.isExpandedSingle ? .expanded : .collapsed
            self.userRevealed = false
            self.performOperation { try await self.transition(to: next) }
        }
    }

    private func configureKeys(_ enabled: Bool) {
        model.hotKeys = hotKeys.setEnabled(enabled) && enabled
        defaults.set(model.hotKeys, forKey: "hotKeys")
        if enabled && !model.hotKeys {
            model.message = t("Shortcut unavailable. Check for conflicts.", "快捷键已被占用，请检查冲突。")
        }
    }

    private func shortcut(_ key: HotKeys.Action) {
        guard settingsWindow?.attachedSheet == nil else { return }
        switch key {
        case .toggle: toggleVisibility()
        case .search:
            openPanel()
            model.searchRequest += 1
        case .quick: openPanel(quick: true)
        }
    }

    @objc private func didWake() {
        checkForUpdates()
        queueScan()
    }

    @objc private func didLaunchApp() { queueScan() }

    @objc private func didTerminateApp() {
        if model.canEdit { refreshApps() }
        else { queueScan() }
    }

    private func queueScan() {
        guard model.hasAccess && !model.needsRecovery else { return }
        rescan?.cancel()
        rescan = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            if model.busy { queueScan(); return }
            performOperation { try await self.reconcile() }
        }
    }

    @objc private func displaysChanged() {
        if settingsWindow?.isVisible == true { showSettings() }
    }

    private func checkForUpdates(manually: Bool = false) {
        guard manually || model.checkDaily else { return }
        updates.check(manually: manually) { [weak self] in self?.updateStatusButton() }
    }

    private func updateStatusButton() {
        guard let button = status?.button else { return }
        let collapsed = model.mode.isCollapsed
        var label = collapsed ? t("Show hidden apps", "展开隐藏组") : t("Hide selected apps", "收起隐藏组")
        if model.needsRecovery { label = t("Restore pending", "图标待恢复") }
        else if !model.hasAccess { label = t("Menu bar access needed", "需要菜单栏授权") }
        else if model.mode == .all { label = t("Resume hiding", "恢复收起") }
        else if !model.hasTuckedTargets {
            label = model.hasTargets
                ? t("Option-click to reveal Always hidden apps", "按住 Option 点击以显示「始终隐藏」的应用")
                : t("No hidden apps to toggle", "没有可切换的隐藏应用")
        }
        let icon = collapsed ? StatusItemIcon.collapsed : StatusItemIcon.expanded
        if model.needsRecovery {
            button.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: label)
        } else if updates.available != nil || !model.newApps.isEmpty {
            button.image = StatusItemIcon.badged(icon)
            label += updates.available != nil ? t(" · Update available", " · 有新版本") : t(" · New apps", " · 有新增应用")
        } else { button.image = icon }
        button.imagePosition = .imageOnly
        button.toolTip = "StowRow · " + label + t(" · Right-click for settings", " · 右键打开设置")
        button.setAccessibilityLabel(button.toolTip)
    }

    @objc private func statusClicked() {
        if StatusItemSettingsView.isSettingsClick(NSApp.currentEvent, controlPressed: NSEvent.modifierFlags.contains(.control)) {
            openSettingsAfterStatusClick()
        } else if NSEvent.modifierFlags.contains(.option), model.canEdit {
            handle(.showAll)
        } else if model.secondRow && !model.revealable.isEmpty {
            openPanel(quick: true)
        } else { toggleVisibility() }
    }

    private func openSettingsAfterStatusClick() {
        let point = NSEvent.mouseLocation
        DispatchQueue.main.async { [weak self] in self?.openPanel(point: point) }
    }

    private func openPanel(quick: Bool = false, point: NSPoint? = nil) {
        guard settingsWindow?.attachedSheet == nil else { return }
        model.query = ""
        if model.hasAccess || model.needsRecovery {
            model.page = quick && model.canEdit && !model.revealable.isEmpty ? .quick : .layout
        }
        showSettings(clickLocation: point ?? NSEvent.mouseLocation)
        if model.canEdit { performOperation { try await self.reconcile() } }
    }

    private func makeSettingsView() -> SettingsView { SettingsView(model: model, updates: updates) }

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
        return SettingsPanelPlacement.frame(size: NSSize(width: 396, height: model.page == .quick ? 104 : 532),
                                            in: screen.visibleFrame, anchorX: anchorX)
    }

    private func showSettings(clickLocation: NSPoint? = nil) {
        guard let frame = settingsFrame(clickLocation: clickLocation) else { return }
        if let settingsWindow {
            settingsWindow.title = t("StowRow Settings", "StowRow 设置")
            settingsWindow.setFrame(frame, display: true)
            settingsWindow.present()
            return
        }

        let host = NSHostingController(rootView: makeSettingsView())
        host.sizingOptions = []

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
        window.contentViewController = host
        window.setFrame(frame, display: true)
        settingsWindow = window
        window.present()
    }

    private func confirmLaunchAtLogin(_ enabled: Bool) {
        guard let window = settingsWindow, window.attachedSheet == nil else { return }
        guard enabled != LaunchAtLogin.isSelected(loginItem.status()) else {
            refreshLogin()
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
                self.model.message = nil
                do {
                    try self.loginItem.setEnabled(enabled)
                } catch {
                    self.model.message = self.t(
                        "Couldn’t change login behavior. Check System Settings → General → Login Items & Extensions.",
                        "未能更改登录时启动设置。请检查「系统设置 → 通用 → 登录项与扩展」。"
                    )
                }
            }
            self.refreshLogin()
        }
    }


    private func refreshLogin() {
        let state = loginItem.status()
        model.login = LaunchAtLogin.isSelected(state)
        model.approvalNeeded = state == .requiresApproval
    }

    private func requestFolderAccess() {
        guard let window = settingsWindow else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.directoryURL = MenuBarVisibility.settingsFolder
        panel.message = t("Confirm this Control Center folder to manage per-app menu bar switches.",
                          "确认当前 Control Center 文件夹，允许管理逐应用菜单栏显示开关。")
        panel.prompt = t("Allow Access", "允许访问")
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            self.performOperation {
                try await self.visibility.rememberAccess(to: url)
                try await self.connect()
            }
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if !terminating {
            terminating = true
            autoHide.stop()
            if !model.busy { Task { await self.finishQuit() } }
        }
        return .terminateLater
    }

    private func finishQuit() async {
        do {
            if try await !visibility.pending().isEmpty {
                model.needsRecovery = true
                let state = try await visibility.apply(nil)
                guard state.owned.isEmpty else { throw VisibilityIssue.recoveryRequired }
            }
            NSApp.reply(toApplicationShouldTerminate: true)
        } catch {
            await report(error)
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = t("Some icons could not be restored", "部分图标未能恢复")
            alert.informativeText = t("Stay open to retry, or quit and reopen StowRow before uninstalling.",
                                      "保留应用以重试，或退出后重新打开 StowRow。请先恢复再卸载。")
            alert.addButton(withTitle: t("Keep Open", "保留 StowRow"))
            alert.addButton(withTitle: t("Quit", "退出"))
            let quit = alert.runModal() == .alertSecondButtonReturn
            terminating = quit
            NSApp.reply(toApplicationShouldTerminate: quit)
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        _ = hotKeys.setEnabled(false)
        updateTimer?.invalidate()
        autoHide.stop()
    }
}
if CommandLine.arguments.dropFirst() == ["--self-check"] {
    var layout = Layout()
    layout.move("example.preview-only", to: .tucked)
    layout.move("example.private", to: .permanent)
    let apps = [ApplicationFamily(identifier: "example.preview-only"), ApplicationFamily(identifier: "example.private")]
    let registered = ["example.preview-only": false, "example.private": true]
    guard RevealMode.collapsed.selection(apps, layout: layout, registered: registered).count == 2,
          RevealMode.expanded.plan(apps, layout: layout, registered: registered).showing == ["example.preview-only"],
          RevealMode.all.selection(apps, layout: layout, registered: registered).isEmpty,
          Language.system(preferred: ["zh-Hans-CN"]) == .simplifiedChinese else { exit(1) }
    print("StowRow self-check passed")
} else {
    MainActor.assumeIsolated {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let delegate = App()
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
