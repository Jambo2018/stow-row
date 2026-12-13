import AppKit
import SwiftUI
import StowRowCore

enum AppState {
    case enabled, managed, off, unregistered
    var canToggle: Bool { self != .unregistered }

    func label(_ language: Language) -> String? {
        switch self {
        case .enabled: return nil
        case .managed: return language.string("Menu bar switch off", "菜单栏开关已关闭")
        case .off: return language.string("Off in macOS", "系统已关闭")
        case .unregistered: return language.string("No switch found", "未找到菜单栏开关")
        }
    }
}

struct SettingsApplication: Identifiable {
    let id: String
    let name: String
    let icon: NSImage?
    let group: StowRowCore.Group
    let isAssigned: Bool
    let state: AppState
    let isRunning: Bool

    var iconOpacity: Double { isRunning ? 1 : 0.45 }
    func canAssign(_ target: StowRowCore.Group) -> Bool { !isAssigned || group != target }
    var canReveal: Bool { state == .managed && isRunning }

    func detail(_ language: Language) -> String? {
        let status = state.label(language)
        guard !isRunning else { return status }
        return [status, language.string("Not running", "未运行")].compactMap { $0 }.joined(separator: " · ")
    }
}

enum NewAppPolicy: String, CaseIterable { case show, ask, hide }
enum PanelPage { case layout, settings, welcome, quick }
enum PanelAction {
    case access, toggle, showAll, restore, retry, systemSettings
    case move(String, StowRowCore.Group), reveal(String), acknowledge(String)
    case login(Bool), hotKeys(Bool), update, ignoreUpdate, quit
}

final class PanelModel: ObservableObject {
    let language: Language
    var action: (PanelAction) -> Void = { _ in }
    @Published var page: PanelPage = .layout
    @Published var query = ""
    @Published var searchRequest = 0
    @Published var apps: [SettingsApplication] = []
    @Published var mode: RevealMode = .expanded
    @Published var message: String?
    @Published var pending: [String] = []
    @Published var needsRecovery = false
    @Published var hasAccess = false
    @Published var busy = false
    @Published var login = false
    @Published var approvalNeeded = false
    @Published var isPaused = false
    @Published var newApps = Set<String>()
    @Published var hotKeys = false
    @Published var usesPermanent = false
    @Published var delay: Int { didSet { defaults.set(delay, forKey: "delay"); scheduleChanged?() } }
    @Published var startHidden: Bool { didSet { defaults.set(startHidden, forKey: "startHidden") } }
    @Published var thirdGroup: Bool { didSet { defaults.set(thirdGroup, forKey: "thirdGroup") } }
    @Published var secondRow: Bool { didSet { defaults.set(secondRow, forKey: "secondRow") } }
    @Published var policy: NewAppPolicy { didSet { defaults.set(policy.rawValue, forKey: "newPolicy") } }
    @Published var checkDaily: Bool { didSet { defaults.set(checkDaily, forKey: "checkDaily") } }
    var scheduleChanged: (() -> Void)?
    private let defaults: UserDefaults

    init(language: Language, defaults: UserDefaults = .standard) {
        self.language = language
        self.defaults = defaults
        // An unset delay keeps the original click-to-show, click-to-hide behavior.
        delay = defaults.integer(forKey: "delay")
        thirdGroup = defaults.bool(forKey: "thirdGroup")
        startHidden = defaults.bool(forKey: "startHidden")
        secondRow = defaults.bool(forKey: "secondRow")
        policy = defaults.string(forKey: "newPolicy").flatMap(NewAppPolicy.init) ?? .show
        checkDaily = defaults.object(forKey: "checkDaily") as? Bool ?? true
    }

    var groups: [StowRowCore.Group] { thirdGroup || usesPermanent ? [.visible, .tucked, .permanent] : [.visible, .tucked] }
    var revealable: [SettingsApplication] { apps.filter(\.canReveal) }
    var hasTargets: Bool { apps.contains { $0.group != .visible && $0.state.canToggle } }
    var hasTuckedTargets: Bool { apps.contains { $0.group == .tucked && $0.state.canToggle } }
    var canToggleGroup: Bool { hasTuckedTargets || mode == .all }
    var canEdit: Bool { hasAccess && !busy && !needsRecovery }

    func move(_ id: String, to group: StowRowCore.Group) -> Bool {
        guard canEdit, groups.contains(group),
              let app = apps.first(where: { $0.id == id }), app.canAssign(group) else { return false }
        action(.move(id, group))
        return true
    }
}
