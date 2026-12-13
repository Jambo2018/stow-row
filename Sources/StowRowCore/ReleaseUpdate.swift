import Foundation

public struct ReleaseVersion: Comparable, CustomStringConvertible {
    private let components: [Int]

    public init?(_ string: String) {
        let parts = string.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        let components = parts.compactMap { Int($0) }
        guard components.count == 3 else { return nil }
        self.components = components
    }

    public var description: String { components.map(String.init).joined(separator: ".") }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.components.lexicographicallyPrecedes(rhs.components)
    }
}

public struct ReleaseUpdate: Equatable {
    public let version: ReleaseVersion
    public var releasePage: URL {
        URL(string: "https://github.com/Jambo2018/stow-row/releases/tag/v\(version)")!
    }

    public static func published(in data: Data, after current: ReleaseVersion) throws -> ReleaseUpdate? {
        struct Manifest: Decodable {
            let version: String
            let download: URL
            let release: URL
            let sha256: String
        }
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard let version = ReleaseVersion(manifest.version), manifest.version == version.description else {
            throw URLError(.cannotParseResponse)
        }
        let update = ReleaseUpdate(version: version)
        let file = version.description == "0.2.0" ? "StowRow-macos-arm64.zip" : "StowRow-v\(version)-macos-arm64.zip"
        guard manifest.release == update.releasePage,
              manifest.download.absoluteString == "https://github.com/Jambo2018/stow-row/releases/download/v\(version)/\(file)",
              manifest.sha256.utf8.count == 64, manifest.sha256.allSatisfy(\.isHexDigit) else {
            throw URLError(.cannotParseResponse)
        }
        return version > current ? update : nil
    }

    public static func newest(in data: Data, after installedVersion: ReleaseVersion) throws -> ReleaseUpdate? {
        try JSONDecoder().decode([Release].self, from: data)
            .compactMap(\.availableUpdate)
            .filter { $0.version > installedVersion }
            .max { $0.version < $1.version }
    }

    private struct Release: Decodable {
        let tagName: String
        let draft: Bool
        let publishedAt: String?
        let assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case publishedAt = "published_at"
            case draft, assets
        }

        var availableUpdate: ReleaseUpdate? {
            guard !draft, publishedAt != nil,
                  let version = ReleaseVersion(String(tagName.dropFirst())), tagName == "v\(version)" else { return nil }
            let names = Set(assets.filter { $0.state == "uploaded" && $0.size > 0 }.map(\.name))
            let archive = "StowRow-v\(version)-macos-arm64.zip"
            let legacyArchive = tagName == "v0.2.0" && names.contains("StowRow-macos-arm64.zip")
            guard names.contains("SHA256SUMS"), names.contains(archive) || legacyArchive else { return nil }
            return ReleaseUpdate(version: version)
        }
    }

    private struct Asset: Decodable {
        let name: String
        let state: String
        let size: Int
    }
}
