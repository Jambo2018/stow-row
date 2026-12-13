import Foundation

public struct ApplicationFamily {
    public let identifier: String
    public var members: Set<String>

    public init(identifier: String, members: Set<String> = []) {
        self.identifier = identifier
        self.members = members
    }

    public func registeredMembers(in states: [String: Bool]) -> Set<String> {
        members.union([identifier]).filter { states[$0] != nil }
    }

    public func isRunning(in identifiers: Set<String>) -> Bool {
        identifiers.contains(identifier) || !members.isDisjoint(with: identifiers)
    }

    public static func outerApplicationURL(containing url: URL) -> URL? {
        let components = url.standardizedFileURL.pathComponents
        guard let appIndex = components.firstIndex(where: { $0.lowercased().hasSuffix(".app") }) else {
            return nil
        }
        return URL(fileURLWithPath: NSString.path(withComponents: Array(components[...appIndex])),
                   isDirectory: true)
    }
}
