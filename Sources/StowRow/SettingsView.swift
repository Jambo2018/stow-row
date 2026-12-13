import SwiftUI
import StowRowCore

struct SettingsView: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var updates: UpdateChecker
    @FocusState private var searching: Bool

    private let sectionHeaderHeight: CGFloat = 32

    private var language: Language { model.language }
    private func t(_ en: String, _ zh: String) -> String { language.string(en, zh) }
    private func run(_ action: PanelAction) { model.action(action) }
    private var matches: [SettingsApplication] {
        let q = model.query.trimmingCharacters(in: .whitespacesAndNewlines)
        return model.apps.filter { q.isEmpty || $0.name.localizedStandardContains(q) || $0.id.localizedStandardContains(q) }
            .sorted { $0.canReveal && !$1.canReveal }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.page == .quick {
                quickRow
            } else {
                header
                if model.page == .settings {
                    options
                } else if model.page == .welcome {
                    welcome
                } else if model.needsRecovery || !model.hasAccess {
                    recovery
                } else {
                    layout
                }
                if let message = model.message {
                    Text(message).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                footer
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
        .onChange(of: model.searchRequest) { _, _ in
            DispatchQueue.main.async { searching = true }
        }
        .onAppear { if model.searchRequest > 0 { searching = true } }
    }

    private var header: some View {
        HStack(spacing: 10) {
            if model.page == .settings {
                Button { model.page = model.hasAccess || model.needsRecovery ? .layout : .welcome } label: {
                    Image(systemName: "chevron.left")
                }.accessibilityLabel(t("Back", "返回")).buttonStyle(.borderless)
                Text(t("Settings", "设置")).font(.system(size: 17, weight: .semibold))
            } else {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 26, height: 26)
                Text("StowRow").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button { model.page = .settings } label: {
                    Image(systemName: "gearshape").overlay(alignment: .topTrailing) {
                        if updates.available != nil { Circle().fill(.blue).frame(width: 7, height: 7).offset(x: 3, y: -2) }
                    }
                }.accessibilityLabel(t("Settings", "设置")).buttonStyle(.borderless)
            }
        }
    }

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(t("Make room in your menu bar", "给菜单栏留点空间")).font(.title.bold())
                Text(t("Keep everyday apps in view. Bring the others back with a click.",
                       "把常用的留在眼前，偶尔用的随时找回来。")).foregroundStyle(.secondary)
                guide("folder", t("Allow access to one folder", "允许访问一个文件夹"),
                      t("Confirm the selected Control Center folder. StowRow changes per-app menu bar switches there. No screen recording or Accessibility permission is needed.",
                        "确认已选中的 Control Center 文件夹，用来切换系统的逐应用显示开关。无需录屏或辅助功能权限。"))
                guide("square.grid.2x2", t("Drag apps into Hidden", "把应用拖进「隐藏」"),
                      t("Assigned apps follow their group even if their switch was off. Other apps keep their macOS settings.",
                        "分组后，原本关闭的图标也会随组展开。未分组的应用保留系统设置。"))
                guide("cursorarrow.click", t("Click to hide or reveal", "点击收起或展开"),
                      t("By default, icons stay visible until you click again. Right-click for settings. Quit normally to restore the switches StowRow changed.",
                        "默认展开后保持显示，再点一次收起。右键打开设置。正常退出时，StowRow 会恢复自己改动的开关。"))
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func guide(_ symbol: String, _ title: String, _ subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title3).foregroundStyle(.tint).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var recovery: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
                Text(model.needsRecovery ? t("Restoration pending", "仍有图标待恢复") : t("Menu bar unavailable", "无法读取菜单栏"))
                    .font(.title2.bold())
                Text(t("Hiding is paused. Retry, or check the switches in System Settings → Menu Bar. Reopen StowRow before removing it.",
                       "已暂停收起。请重试，或在「系统设置 → 菜单栏」检查开关。卸载前请先重新打开 StowRow 完成恢复。"))
                ForEach(model.pending, id: \.self) { Text($0).font(.callout.monospaced()).textSelection(.enabled) }
                Button(t("Choose folder again…", "重新授权文件夹…")) { run(.access) }
                Button(t("Open Menu Bar settings", "打开系统菜单栏设置")) { run(.systemSettings) }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var layout: some View {
        HStack {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(t("Find an app", "搜索应用"), text: $model.query)
                .textFieldStyle(.plain).focused($searching)
                .onSubmit {
                    if let app = matches.first(where: \.canReveal) { run(.reveal(app.id)) }
                }
            if !model.query.isEmpty {
                Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).accessibilityLabel(t("Clear", "清空"))
            } else if model.hotKeys { Text("⌃⌥F").foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

        if let app = model.apps.first(where: { model.newApps.contains($0.id) && $0.state.canToggle }) {
            HStack {
                Text(t("New: ", "新增：") + app.name).lineLimit(1)
                Spacer()
                Button(t("Keep", "保留")) { run(.acknowledge(app.id)) }
                Button(t("Hide", "移到隐藏")) { _ = model.move(app.id, to: .tucked) }
            }.disabled(model.busy)
        }
        if model.query.isEmpty {
            if model.apps.isEmpty {
                ContentUnavailableView(t("No registered apps", "未找到已注册的应用"), systemImage: "menubar.rectangle",
                    description: Text(t("Start a third-party menu bar app, then retry.", "请启动一个第三方菜单栏应用，再点刷新。")))
                Button(t("Refresh", "刷新")) { run(.retry) }
            } else {
                grids
            }
        } else {
            results
        }
    }

    private var grids: some View {
        GeometryReader { geo in
            let gap: CGFloat = 10
            let count = CGFloat(model.groups.count)
            let available = geo.size.height - gap * (count - 1)
            let minimum = sectionHeaderHeight + 1 + SettingsApplicationGrid.preferredHeight(appCount: 1, width: geo.size.width)
            let heights = model.groups.map { group in
                sectionHeaderHeight + 1 + SettingsApplicationGrid.preferredHeight(
                    appCount: model.apps.filter { $0.group == group }.count, width: geo.size.width)
            }
            let natural = heights.reduce(0, +)
            let extra = max(0, available - natural) / count
            let needed = natural - minimum * count
            let fit = needed > 0 ? min(1, max(0, available - minimum * count) / needed) : 1
            ScrollView {
                VStack(spacing: gap) {
                    ForEach(Array(model.groups.enumerated()), id: \.element) { i, group in
                        grid(group).frame(height: minimum + (heights[i] - minimum) * fit + extra)
                    }
                }
            }.scrollBounceBehavior(.basedOnSize)
        }
    }

    private func grid(_ group: StowRowCore.Group) -> some View {
        let members = model.apps.filter { $0.group == group }
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: group == .visible ? "pin" : (group == .tucked ? "tray" : "eye.slash"))
                    .foregroundStyle(.secondary)
                Text(group.title(language)).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(members.count.formatted()).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }.padding(.horizontal, 12).frame(height: sectionHeaderHeight)
            Divider()
            SettingsApplicationGrid(title: group.title(language), apps: members, group: group,
                                    groups: model.groups, language: language,
                                    reveal: { run(.reveal($0)) }, move: model.move)
                .overlay {
                    if members.isEmpty {
                        Text(t("Drop apps here", "将应用拖到这里")).foregroundStyle(.secondary).allowsHitTesting(false)
                    }
                }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(.rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(.separator.opacity(0.55)).allowsHitTesting(false) }
        .disabled(model.busy)
    }

    private var results: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if matches.isEmpty { Text(t("No matches", "没有匹配的应用")).foregroundStyle(.secondary) }
                ForEach(matches) { app in
                    HStack {
                        appIcon(app, size: 28)
                        VStack(alignment: .leading) {
                            Text(app.name).lineLimit(1)
                            Text(app.detail(language) ?? app.group.title(language)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if app.canReveal {
                            Button(t("Show", "临时显示")) { run(.reveal(app.id)) }
                        }
                        Menu {
                            ForEach(model.groups.filter(app.canAssign), id: \.self) { group in
                                Button(group.title(language)) { _ = model.move(app.id, to: group) }
                            }
                        } label: { Image(systemName: "ellipsis.circle") }.fixedSize()
                    }
                }
            }
        }.disabled(model.busy)
    }

    private func appIcon(_ app: SettingsApplication, size: CGFloat) -> some View {
        Group {
            if let icon = app.icon { Image(nsImage: icon).resizable() }
            else { Image(systemName: "app").resizable() }
        }
        .aspectRatio(contentMode: .fit)
        .frame(width: size, height: size)
        .opacity(app.iconOpacity)
    }

    private var quickRow: some View {
        HStack(spacing: 12) {
            if model.revealable.isEmpty { Text(t("No running apps to show", "没有可显示的运行中应用")) }
            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(model.revealable) { app in
                        Button { run(.reveal(app.id)) } label: {
                            VStack(spacing: 4) {
                                appIcon(app, size: 30)
                                Text(app.name).lineLimit(1).font(.caption)
                            }.frame(width: 56)
                        }.buttonStyle(.plain).help(app.name)
                    }
                }
            }
            Button { run(.toggle) } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                .help(t("Toggle group", "切换整组"))
        }.disabled(model.busy)
    }

    private var options: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                settingsSection(t("Startup & hiding", "启动与收起")) {
                    settingToggle(t("Launch at login", "登录时启动"),
                                  isOn: Binding(get: { model.login }, set: { run(.login($0)) }))
                    if model.approvalNeeded {
                        settingNote(t("Allow StowRow in Login Items.", "请在系统登录项中允许 StowRow。"))
                    }
                    settingToggle(t("Collapse on launch", "启动后自动收起"), isOn: $model.startHidden)
                    settingRow(t("Rehide after leaving", "离开后自动收起")) {
                        Picker(t("Rehide after leaving", "离开后自动收起"), selection: $model.delay) {
                            Text(t("Never", "从不")).tag(0)
                            ForEach([5, 10, 30, 60], id: \.self) {
                                Text(t("\($0) seconds", "\($0) 秒")).tag($0)
                            }
                        }.labelsHidden()
                    }
                }
                Divider()
                settingsSection(t("Menu bar", "菜单栏")) {
                    settingToggle(t("Show a quick row on click", "点击时打开第二行"), isOn: $model.secondRow)
                    settingToggle(t("Always hidden section", "显示「始终隐藏」组"), isOn: $model.thirdGroup)
                        .disabled(model.usesPermanent)
                    if model.usesPermanent {
                        settingNote(t("Move its apps out before disabling.", "移出组内应用后可关闭此分组。"))
                    }
                    settingRow(t("New apps", "新增应用")) {
                        Picker(t("New apps", "新增应用"), selection: $model.policy) {
                            Text(t("Keep visible", "常显")).tag(NewAppPolicy.show)
                            Text(t("Ask me", "询问")).tag(NewAppPolicy.ask)
                            Text(t("Move to Hidden", "放入隐藏组")).tag(NewAppPolicy.hide)
                        }.labelsHidden()
                    }
                    settingToggle(t("Global shortcuts", "全局快捷键"),
                                  isOn: Binding(get: { model.hotKeys }, set: { run(.hotKeys($0)) }))
                    if model.hotKeys {
                        settingNote(t("⌃⌥H Toggle    ⌃⌥F Search    ⌃⌥B Quick row",
                                      "⌃⌥H 收起／展开    ⌃⌥F 搜索    ⌃⌥B 第二行"))
                    }
                }
                Divider()
                settingsSection(t("Updates", "更新")) {
                    settingToggle(t("Check daily", "每天自动检查"), isOn: $model.checkDaily)
                    HStack {
                        Text("StowRow " + (updates.installedVersion?.description ?? "dev"))
                            .foregroundStyle(.secondary).monospacedDigit()
                        Spacer()
                        Button(t("Check for Updates", "检查更新")) { run(.update) }
                            .disabled(updates.status == .checking || updates.installedVersion == nil)
                    }.frame(minHeight: 26).controlSize(.small)
                    if let update = updates.available {
                        HStack {
                            Link(t("View v\(update.version)", "查看 v\(update.version)"), destination: update.releasePage)
                            Button(t("Skip version", "忽略此版本")) { run(.ignoreUpdate) }
                        }
                    }
                    switch updates.status {
                    case .failed: settingNote(t("Check failed. Try later.", "检查失败，请稍后重试。"))
                    case .upToDate: settingNote(t("Up to date", "已是最新版本"))
                    case .checking: settingNote(t("Checking…", "正在检查…"))
                    case .idle: EmptyView()
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollBounceBehavior(.basedOnSize)
        .disabled(model.busy)
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader).padding(.bottom, 4)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func settingRow<Control: View>(_ title: String, @ViewBuilder control: () -> Control) -> some View {
        HStack {
            Text(title).accessibilityHidden(true)
            Spacer()
            control()
        }
        .frame(minHeight: 26)
        .controlSize(.small)
    }

    private func settingToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        settingRow(title) { Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch) }
    }

    private func settingNote(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var footer: some View {
        if model.page == .settings {
            VStack(alignment: .leading, spacing: 10) {
                Divider()
                Button(t("Quit StowRow", "退出 StowRow")) { run(.quit) }.disabled(model.busy)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if model.page == .welcome || model.needsRecovery || !model.hasAccess {
            HStack(spacing: 10) {
                if model.busy { ProgressView().controlSize(.small) }
                Button { primary() } label: {
                    Text(primaryTitle).frame(maxWidth: .infinity).padding(.vertical, 4)
                }
                .controlSize(.large).buttonStyle(.borderedProminent)
                .tint(Color(red: 0.02, green: 0.43, blue: 0.58))
                .disabled(model.busy)
            }
        }
    }

    private var primaryTitle: String {
        if model.page == .welcome { return t("Allow Menu Bar Access…", "授权控制菜单栏…") }
        if model.needsRecovery { return t("Retry restore", "重试恢复") }
        return t("Retry", "重试")
    }

    private func primary() {
        if model.page == .welcome { run(.access) }
        else if model.needsRecovery { run(.restore) }
        else { run(.retry) }
    }
}
