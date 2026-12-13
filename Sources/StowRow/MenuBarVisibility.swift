import Foundation
import StowRowCore

// All bookmarks, journal IO and subprocesses run on this actor, never on the UI thread.
actor MenuBarVisibility {
    static let settingsFolder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter", isDirectory: true)
    private let defaults = UserDefaults.standard
    private let bookmarkKey = "menuBarSettingsFolder"
    private let storage = SystemSwitchStorage(
        domain: MenuBarVisibility.settingsFolder.appendingPathComponent("Library/Preferences/group.com.apple.controlcenter").path,
        journal: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/StowRow/menu-bar-restore.json")
    )

    func pending() throws -> Set<String> { Set(try storage.recorded().keys) }
    func hasAccessGrant() -> Bool { defaults.data(forKey: bookmarkKey) != nil }

    func rememberAccess(to url: URL) throws {
        guard isExpected(url) else { throw VisibilityIssue.access }
        let bookmark = try makeBookmark(url)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        _ = try storage.read()
        defaults.set(bookmark, forKey: bookmarkKey)
    }

    func inspect() throws -> SwitchState { try withAccess { try storage.inspect() } }
    func apply(_ plan: SwitchPlan?) throws -> SwitchState {
        try withAccess { try storage.apply(hiding: plan?.hiding, showing: plan?.showing ?? []) }
    }

    private func isExpected(_ url: URL) -> Bool {
        url.resolvingSymlinksInPath().path == Self.settingsFolder.resolvingSymlinksInPath().path
    }

    private func makeBookmark(_ url: URL) throws -> Data {
        if let bookmark = try? url.bookmarkData(options: .withSecurityScope) { return bookmark }
        return try url.bookmarkData()
    }

    private func withAccess<T>(_ operation: () throws -> T) throws -> T {
        var stale = false
        guard let data = defaults.data(forKey: bookmarkKey),
              let url = (try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                                  bookmarkDataIsStale: &stale))
                ?? (try? URL(resolvingBookmarkData: data, options: .withoutUI, bookmarkDataIsStale: &stale)),
              isExpected(url) else { throw VisibilityIssue.access }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if stale { defaults.set(try makeBookmark(url), forKey: bookmarkKey) }
        return try operation()
    }
}
