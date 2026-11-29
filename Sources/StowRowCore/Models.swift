import Foundation

public enum LanguagePreference: String, CaseIterable {
    case system, simplifiedChinese, english

    public func language(preferred: [String]) -> Language {
        switch self {
        case .simplifiedChinese:
            return .simplifiedChinese
        case .english:
            return .english
        case .system:
            for identifier in preferred {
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
    }
}

public enum Language: Equatable {
    case simplifiedChinese, english

    public func string(_ english: String, _ chinese: String) -> String {
        self == .simplifiedChinese ? chinese : english
    }
}

public enum Group: String, CaseIterable {
    case visible, tucked

    public func title(_ language: Language) -> String {
        switch self {
        case .visible: return language.string("Always visible", "常显")
        case .tucked: return language.string("Hidden", "隐藏")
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
        default: return .visible
        }
    }

    public var hiddenBundleIdentifiers: Set<String> {
        Set(groups.keys.filter { group(for: $0) == .tucked })
    }

    public mutating func move(_ identifier: String, to group: Group) {
        guard !identifier.isEmpty else { return }
        switch group {
        case .visible: groups.removeValue(forKey: identifier)
        case .tucked: groups[identifier] = group.rawValue
        }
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

    public var language: LanguagePreference {
        get {
            defaults.string(forKey: "language").flatMap(LanguagePreference.init(rawValue:)) ?? .system
        }
        nonmutating set {
            defaults.set(newValue.rawValue, forKey: "language")
        }
    }

    public var layout: Layout {
        get {
            guard let data = defaults.data(forKey: "layout"),
                  let layout = try? JSONDecoder().decode(Layout.self, from: data) else { return Layout() }
            return layout
        }
        nonmutating set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                defaults.set(encoded, forKey: "layout")
            }
        }
    }
}
