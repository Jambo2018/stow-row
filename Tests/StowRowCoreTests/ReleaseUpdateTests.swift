import Foundation
import Testing
@testable import StowRowCore

struct ReleaseUpdateTests {
    @Test func choosesHighestPublishedVersionWithACompleteDownload() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            release("v0.10.0", prerelease: true),
            release("v0.9.9"),
            release("v0.8.0"),
            release("v1.0.0", draft: true),
            release("v2.0.0", published: false),
            release("v3.0.0", archive: "StowRow-v2.9.0-macos-arm64.zip"),
            release("v4.0.0", checksum: false),
            release("v5.0.0", archiveState: "new"),
            release("preview-123"),
            release("v6.0.0-rc.1")
        ])
        let installed = try #require(ReleaseVersion("0.9.0"))
        let result = try ReleaseUpdate.newest(in: data, after: installed)
        let update = try #require(result)
        #expect(update.version.description == "0.10.0")
        #expect(update.releasePage.absoluteString == "https://github.com/Jambo2018/stow-row/releases/tag/v0.10.0")
    }

    @Test func supportsTheExistingPreviewArchiveWithoutPromptingForTheInstalledVersion() throws {
        let data = try JSONSerialization.data(withJSONObject: [
            release("v0.2.0", archive: "StowRow-macos-arm64.zip", prerelease: true),
            release("v0.3.0", archive: "StowRow-macos-arm64.zip")
        ])
        let older = try #require(ReleaseVersion("0.1.0"))
        let current = try #require(ReleaseVersion("0.2.0"))
        let later = try #require(ReleaseVersion("0.3.0"))
        #expect(try ReleaseUpdate.newest(in: data, after: older)?.version == current)
        #expect(try ReleaseUpdate.newest(in: data, after: current) == nil)
        #expect(try ReleaseUpdate.newest(in: data, after: later) == nil)
    }

    @Test func rejectsMalformedVersionComponents() {
        #expect(ReleaseVersion("0.2") == nil)
        #expect(ReleaseVersion("0..2.0") == nil)
        #expect(ReleaseVersion("0.2.+1") == nil)
        #expect(ReleaseVersion("0.2.9223372036854775808") == nil)
    }

    private func release(_ tag: String, draft: Bool = false, published: Bool = true, archive: String? = nil,
                         checksum: Bool = true, archiveState: String = "uploaded", prerelease: Bool = false) -> [String: Any] {
        var assets: [[String: Any]] = [["name": archive ?? "StowRow-\(tag)-macos-arm64.zip", "state": archiveState, "size": 1024]]
        if checksum { assets.append(["name": "SHA256SUMS", "state": "uploaded", "size": 64]) }
        return [
            "tag_name": tag,
            "draft": draft,
            "prerelease": prerelease,
            "published_at": published ? "2026-12-01T00:00:00Z" as Any : NSNull(),
            "assets": assets
        ]
    }
}
