import Foundation

package struct SystemSwitchStorage: SwitchStorage {
    let domain: String
    let journal: URL

    package init(domain: String, journal: URL) {
        self.domain = domain
        self.journal = journal
    }

    package func recorded() throws -> [String: Bool] {
        do {
            let data = try Data(contentsOf: journal)
            let decoder = JSONDecoder()
            let originals: [String: Bool]
            if let ids = try? decoder.decode([String].self, from: data) {
                // Older journals only recorded switches that were originally on.
                originals = Dictionary(uniqueKeysWithValues: Set(ids).map { ($0, true) })
            } else {
                originals = try decoder.decode([String: Bool].self, from: data)
            }
            guard originals.keys.allSatisfy({ !$0.isEmpty && !$0.hasPrefix("com.apple.") &&
                $0 != "io.github.jambo2018.StowRow" }) else { throw VisibilityIssue.journal }
            return originals
        } catch CocoaError.fileReadNoSuchFile {
            return [:]
        } catch {
            throw VisibilityIssue.journal
        }
    }

    package func record(_ originals: [String: Bool]) throws {
        let files = FileManager.default
        do {
            if originals.isEmpty {
                if files.fileExists(atPath: journal.path) { try files.removeItem(at: journal) }
            } else {
                try files.createDirectory(at: journal.deletingLastPathComponent(), withIntermediateDirectories: true)
                let encoder = JSONEncoder()
                encoder.outputFormatting = .sortedKeys
                let data = try originals.values.contains(false)
                    ? encoder.encode(originals) : encoder.encode(originals.keys.sorted())
                try data.write(to: journal, options: .atomic)
            }
        } catch {
            throw VisibilityIssue.journal
        }
    }

    package func read() throws -> MenuBarSwitches {
        let data = try runDefaults(["export", domain, "-"])
        do { return try MenuBarSwitches(data: data) }
        catch { throw MenuBarSwitches.UnsupportedFormat.menuBarSettings }
    }

    package func write(_ updated: MenuBarSwitches) throws {
        // Never import the whole Control Center domain. Recheck the opaque key, including
        // fields unknown to StowRow. macOS provides no atomic compare-and-swap for it.
        let data = try updated.trackedData()
        let hex = data.map { String(format: "%02x", $0) }.joined()
        guard try read().originalTrackedData == updated.originalTrackedData else { throw VisibilityIssue.conflict }
        _ = try runDefaults(["write", domain, "trackedApplications", "-data", hex])
    }

    private func runDefaults(_ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let timeout = DispatchWorkItem {
            if process.isRunning { process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
        defer { timeout.cancel() }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if process.terminationReason == .uncaughtSignal { throw VisibilityIssue.timedOut }
        guard process.terminationStatus == 0 else { throw VisibilityIssue.access }
        return data
    }
}
