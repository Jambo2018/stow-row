import Foundation

public struct MenuBarSwitches {
    public enum UnsupportedFormat: Error {
        case menuBarSettings
    }

    private static let key = "trackedApplications"
    private let domain: [String: Any]
    public let originalTrackedData: Data
    private var rows: [Any]
    private let indexByBundle: [String: Int]

    public init(data: Data) throws {
        guard let domain = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let recorded = domain[Self.key] as? Data,
              let rows = try PropertyListSerialization.propertyList(from: recorded, format: nil) as? [Any],
              rows.count.isMultiple(of: 2) else { throw UnsupportedFormat.menuBarSettings }

        var indices: [String: Int] = [:]
        for index in stride(from: 0, to: rows.count, by: 2) {
            guard let entry = rows[index] as? [String: Any],
                  let bundle = entry["bundle"] as? [String: Any],
                  let identifier = bundle["_0"] as? String, !identifier.isEmpty else { continue }
            guard indices[identifier] == nil else { throw UnsupportedFormat.menuBarSettings }
            guard let settings = rows[index + 1] as? [String: Any],
                  settings["isAllowed"] is Bool else { continue }
            indices[identifier] = index + 1
        }
        self.originalTrackedData = recorded
        self.domain = domain
        self.rows = rows
        indexByBundle = indices
    }

    public var states: [String: Bool] {
        indexByBundle.compactMapValues { (rows[$0] as? [String: Any])?["isAllowed"] as? Bool }
    }

    public mutating func setAllowed(_ allowed: Bool, for identifiers: Set<String>) {
        for identifier in identifiers {
            guard let index = indexByBundle[identifier], var settings = rows[index] as? [String: Any] else { continue }
            settings["isAllowed"] = allowed
            rows[index] = settings
        }
    }

    public func trackedData() throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: rows, format: .binary, options: 0)
    }

    public func encoded() throws -> Data {
        var updated = domain
        updated[Self.key] = try trackedData()
        return try PropertyListSerialization.data(fromPropertyList: updated, format: .binary, options: 0)
    }
}
