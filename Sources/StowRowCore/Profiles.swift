import Foundation

public enum Profile: String, CaseIterable, Codable {
    case standard, work, meeting, home
}

public enum ProfileError: Error { case invalidFile }

public struct Profiles: Codable, Equatable {
    private var version = 1
    private var layouts: [String: Layout]
    public var selected: Profile = .standard

    public init(original: Layout) {
        layouts = [Profile.standard.rawValue: original]
    }

    public subscript(profile: Profile) -> Layout {
        get { layouts[profile.rawValue] ?? Layout() }
        set { layouts[profile.rawValue] = newValue }
    }

    // An unused profile may have been selected without ever saving a layout.
    var selectedLayout: Layout { layouts[selected.rawValue] ?? self[.standard] }

    public func exported() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public static func imported(_ data: Data) throws -> Self {
        guard data.count <= 2_000_000 else { throw ProfileError.invalidFile }
        let value = try JSONDecoder().decode(Self.self, from: data)
        guard value.version == 1, value.layouts["standard"] != nil else { throw ProfileError.invalidFile }
        for (name, layout) in value.layouts {
            guard Profile(rawValue: name) != nil else { throw ProfileError.invalidFile }
            try layout.validateImport()
        }
        return value
    }
}

public struct SwitchPlan: Equatable {
    public fileprivate(set) var hiding = Set<String>()
    public fileprivate(set) var showing = Set<String>()
}

public enum RevealMode: Equatable {
    case collapsed, expanded, all, single(String, fromCollapsed: Bool)

    public var isExpandedSingle: Bool {
        if case .single(_, false) = self { return true }
        return false
    }

    public var isCollapsed: Bool {
        switch self {
        case .collapsed, .single(_, true): return true
        default: return false
        }
    }

    public func rehideDelay(configured seconds: Int) -> Int? {
        switch self {
        case .collapsed: return nil
        case .expanded: return seconds > 0 ? seconds : nil
        case .single, .all: return seconds > 0 ? seconds : 10
        }
    }

    public func hides(_ group: Group, id: String) -> Bool {
        switch self {
        case .all: return false
        case .single(let app, _) where app == id: return false
        default: return group == .permanent || (isCollapsed && group == .tucked)
        }
    }

    public func plan(_ entries: [ApplicationFamily], layout: Layout, registered: [String: Bool]) -> SwitchPlan {
        var plan = SwitchPlan()
        for family in entries {
            guard let group = layout.assignment(for: family) else { continue }
            let members = family.registeredMembers(in: registered)
            if hides(group, id: family.identifier) {
                plan.hiding.formUnion(members)
            } else {
                plan.showing.formUnion(members)
            }
        }
        return plan
    }

    public func selection(_ entries: [ApplicationFamily], layout: Layout, registered: [String: Bool]) -> Set<String> {
        plan(entries, layout: layout, registered: registered).hiding
    }
}

public struct RehideClock {
    private var outsideSince: TimeInterval?
    public init() {}
    public mutating func shouldClose(at now: TimeInterval, delay: Int, engaged: Bool) -> Bool {
        guard delay > 0, !engaged else { outsideSince = nil; return false }
        guard let start = outsideSince else { outsideSince = now; return false }
        return now - start >= Double(delay)
    }
}
