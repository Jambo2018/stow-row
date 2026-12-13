import Foundation

public enum Language: Equatable {
    case simplifiedChinese, english

    public static func system(preferred identifiers: [String]) -> Language {
        for identifier in identifiers {
            let parts = identifier.lowercased()
                .replacingOccurrences(of: "_", with: "-").split(separator: "-")
            switch parts.first {
            case "en":
                return .english
            case "zh":
                if parts.contains("hans") { return .simplifiedChinese }
                if !parts.contains("hant"), !parts.contains("tw"),
                   !parts.contains("hk"), !parts.contains("mo") {
                    return .simplifiedChinese
                }
            default:
                continue
            }
        }
        return .english
    }

    public func string(_ english: String, _ chinese: String) -> String {
        self == .simplifiedChinese ? chinese : english
    }
}

public enum Group: String, CaseIterable {
    case visible, tucked, permanent

    public func title(_ language: Language) -> String {
        switch self {
        case .visible: return language.string("Always visible", "常显")
        case .tucked: return language.string("Hidden", "隐藏")
        case .permanent: return language.string("Always hidden", "始终隐藏")
        }
    }
}

// App-level menu bar assignments.
public struct Layout: Codable, Equatable {
    private var groups: [String: String] = [:]

    public init() {}

    public func group(for identifier: String) -> Group {
        switch groups[identifier] {
        case Group.tucked.rawValue, "keptOut": return .tucked
        case Group.permanent.rawValue: return .permanent
        default: return .visible
        }
    }

    public var hiddenBundleIdentifiers: Set<String> {
        Set(groups.keys.filter { group(for: $0) != .visible })
    }

    public mutating func move(_ identifier: String, to group: Group) {
        guard !identifier.isEmpty else { return }
        groups[identifier] = group.rawValue
    }

    public func group(for family: ApplicationFamily) -> Group {
        assignment(for: family) ?? .visible
    }

    // Unassigned apps share the visible row, but keep their own macOS settings.
    public func assignment(for family: ApplicationFamily) -> Group? {
        if let value = groups[family.identifier], Group(rawValue: value) != nil || value == "keptOut" {
            return group(for: family.identifier)
        }
        if family.members.contains(where: { group(for: $0) == .permanent }) { return .permanent }
        if family.members.contains(where: { group(for: $0) == .tucked }) { return .tucked }
        return family.members.contains { groups[$0] == Group.visible.rawValue } ? .visible : nil
    }

    public mutating func move(_ family: ApplicationFamily, to group: Group) {
        for identifier in family.members where identifier != family.identifier {
            groups.removeValue(forKey: identifier)
        }
        // Keep explicit app choices even if a legacy helper is discovered later.
        groups[family.identifier] = group.rawValue
    }

    public var usesPermanentGroup: Bool { groups.values.contains(Group.permanent.rawValue) }

    func validateImport() throws {
        guard groups.count <= 5000, groups.allSatisfy({ key, value in
            !key.isEmpty && key.utf8.count <= 255 && !key.hasPrefix("com.apple.") &&
            key != "io.github.jambo2018.StowRow" && (Group(rawValue: value) != nil || value == "keptOut")
        }) else { throw ProfileError.invalidFile }
    }

    public mutating func reset() {
        groups.removeAll()
    }
}

public enum PreviewMode {
    case grouped, showAll, paused

    public var showsGroups: Bool { self == .grouped }
    public var canMoveItems: Bool { self != .paused }

    public mutating func toggleShowAll() {
        guard self != .paused else { return }
        self = self == .grouped ? .showAll : .grouped
    }

    public mutating func togglePause() {
        self = self == .paused ? .grouped : .paused
    }

    public mutating func didWake() {
        if self == .showAll { self = .grouped }
    }
}

public struct Preferences {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public var savedLayout: Layout? {
        if let data = defaults.data(forKey: "layout"),
           let layout = try? JSONDecoder().decode(Layout.self, from: data) {
            return layout
        }
        guard let data = defaults.data(forKey: "profiles"),
              let profiles = try? Profiles.imported(data) else { return nil }
        return profiles.selectedLayout
    }

    public var layout: Layout {
        get { savedLayout ?? Layout() }
        nonmutating set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                defaults.set(encoded, forKey: "layout")
            }
        }
    }
}
