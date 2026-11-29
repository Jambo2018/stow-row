import AppKit
import StowRowCore

final class MenuBarVisibility {
    enum Failure: Error {
        case accessRequired
        case rejectedChange
    }

    private let files = FileManager.default
    private let defaults = UserDefaults.standard
    private let bookmarkKey = "menuBarSettingsFolder"

    var settingsFolder: URL {
        files.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.controlcenter", isDirectory: true)
    }

    private var domainPath: String {
        settingsFolder.appendingPathComponent("Library/Preferences/group.com.apple.controlcenter").path
    }

    private var journal: URL {
        files.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/StowRow/menu-bar-restore.json")
    }

    var hasChangesToRestore: Bool { files.fileExists(atPath: journal.path) }

    func rememberAccess(to url: URL) throws {
        guard url.resolvingSymlinksInPath().path == settingsFolder.resolvingSymlinksInPath().path else {
            throw Failure.accessRequired
        }
        let bookmark = try? url.bookmarkData(options: .withSecurityScope)
        defaults.set(try bookmark ?? url.bookmarkData(), forKey: bookmarkKey)
        _ = try states()
    }

    func states() throws -> [String: Bool] {
        try withFolderAccess { try read().states }
    }

    func hide(_ identifiers: Set<String>) throws -> Int {
        try withFolderAccess {
            let owned = try recordedIdentifiers()
            let settings = try read()
            let states = settings.states
            let hiding = identifiers.filter { states[$0] == true }
            let showing = owned.subtracting(identifiers).filter { states[$0] == false }
            let stillHidden = owned.intersection(identifiers).filter { states[$0] == false }
            let next = stillHidden.union(hiding)

            // Record new changes before touching the system switches.
            if !hiding.isEmpty { try record(owned.union(hiding)) }
            if !hiding.isEmpty || !showing.isEmpty {
                do {
                    try write(settings, hiding: hiding, showing: showing)
                } catch {
                    try? restore()
                    throw error
                }
            }
            try record(next)
            return next.count
        }
    }

    func restore() throws {
        guard hasChangesToRestore else { return }
        let identifiers = try recordedIdentifiers()
        try withFolderAccess {
            let settings = try read()
            let states = settings.states
            let disabled = identifiers.filter { states[$0] == false }
            if !disabled.isEmpty {
                try write(settings, hiding: [], showing: disabled)
            }
            try record([])
        }
    }

    func recordedIdentifiers() throws -> Set<String> {
        guard hasChangesToRestore else { return [] }
        return Set(try JSONDecoder().decode([String].self, from: Data(contentsOf: journal)))
    }

    private func record(_ identifiers: Set<String>) throws {
        if identifiers.isEmpty {
            if hasChangesToRestore { try files.removeItem(at: journal) }
            return
        }
        try files.createDirectory(at: journal.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(identifiers.sorted()).write(to: journal, options: .atomic)
    }

    private func withFolderAccess<T>(_ operation: () throws -> T) throws -> T {
        var stale = false
        let bookmark = defaults.data(forKey: bookmarkKey)
        let url = bookmark.flatMap {
            (try? URL(resolvingBookmarkData: $0, options: .withSecurityScope, bookmarkDataIsStale: &stale))
            ?? (try? URL(resolvingBookmarkData: $0, options: .withoutUI, bookmarkDataIsStale: &stale))
        }
        guard let url, url.resolvingSymlinksInPath().path == settingsFolder.resolvingSymlinksInPath().path else {
            throw Failure.accessRequired
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try operation()
    }

    private func read() throws -> MenuBarSwitches {
        let data = try runDefaults(["export", domainPath, "-"])
        return try MenuBarSwitches(data: data)
    }

    private func write(_ snapshot: MenuBarSwitches, hiding: Set<String>, showing: Set<String>) throws {
        var settings = snapshot
        settings.setAllowed(false, for: hiding)
        settings.setAllowed(true, for: showing)
        let staging = files.temporaryDirectory.appendingPathComponent("StowRow-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: staging) }
        let updatedFile = staging.appendingPathComponent("settings.plist")
        try settings.encoded().write(to: updatedFile)
        _ = try runDefaults(["import", domainPath, updatedFile.path])
        let updated = try read().states
        guard hiding.allSatisfy({ updated[$0] == false }),
              showing.allSatisfy({ updated[$0] == true }) else { throw Failure.rejectedChange }
    }

    private func runDefaults(_ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure.accessRequired }
        return data
    }
}
