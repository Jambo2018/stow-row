import Foundation
import Testing
@testable import StowRowCore

struct RecoveryTests {
    private func domain(_ states: [String: Bool]) throws -> Data {
        var rows: [Any] = []
        for (id, enabled) in states {
            rows.append(["bundle": ["_0": id]])
            rows.append(["isAllowed": enabled, "custom": 123])
        }
        let tracked = try PropertyListSerialization.data(fromPropertyList: rows, format: .binary, options: 0)
        return try PropertyListSerialization.data(fromPropertyList: ["trackedApplications": tracked, "other": "keep"],
                                                  format: .binary, options: 0)
    }

    final class Store: SwitchStorage {
        var state: MenuBarSwitches
        var journal = [String: Bool]()
        var refuseOnce = false
        var rejectAfterWrite = false
        var observedJournal = [String: Bool]()
        init(_ data: Data) throws { state = try MenuBarSwitches(data: data) }
        func recorded() throws -> [String: Bool] { journal }
        func record(_ originals: [String: Bool]) throws { journal = originals }
        func read() throws -> MenuBarSwitches { state }
        func write(_ next: MenuBarSwitches) throws {
            observedJournal = journal
            if refuseOnce { refuseOnce = false; throw VisibilityIssue.rejected }
            state = try MenuBarSwitches(data: next.encoded())
            if rejectAfterWrite { rejectAfterWrite = false; throw VisibilityIssue.timedOut }
        }
    }

    @Test func missingSwitchSurvivesRestoreAndBlocksMoreEdits() throws {
        let store = try Store(domain(["a": true, "b": true, "off": false]))
        try store.apply(hiding: ["a", "b", "off"])
        #expect(store.observedJournal == ["a": true, "b": true])
        store.state = try MenuBarSwitches(data: domain(["b": false, "off": false]))
        #expect(throws: VisibilityIssue.recoveryRequired) { try store.apply(hiding: ["b"]) }
        let partial = try store.apply(hiding: nil)
        #expect(partial.allowed == ["b": true, "off": false])
        #expect(partial.unresolved == ["a"])
        #expect(store.journal == ["a": true])
        store.state = try MenuBarSwitches(data: domain(["a": false, "b": true, "off": false]))
        let done = try store.apply(hiding: nil)
        #expect(done.owned.isEmpty && done.allowed["a"] == true && done.allowed["off"] == false)
    }

    @Test func assignedSwitchesFollowTheGroupRegardlessOfInitialValue() throws {
        let original = ["cc": false, "pinned": false, "private": true, "other": false, "helper": true]
        let store = try Store(domain(original))
        let app = ApplicationFamily(identifier: "cc", members: ["helper"])
        let apps = [app, ApplicationFamily(identifier: "private"), ApplicationFamily(identifier: "pinned"),
                    ApplicationFamily(identifier: "other"), ApplicationFamily(identifier: "missing")]
        var layout = Layout()
        layout.move(app, to: .tucked)
        layout.move("private", to: .permanent)
        layout.move("pinned", to: .visible)
        layout.move("missing", to: .tucked)
        let saved = try Profiles.imported(Profiles(original: layout).exported())[.standard]
        func apply(_ mode: RevealMode, to profile: Layout) throws -> [String: Bool] {
            let plan = mode.plan(apps, layout: profile, registered: store.state.states)
            return try store.apply(hiding: plan.hiding, showing: plan.showing).allowed
        }

        let expanded = try apply(.expanded, to: saved)
        #expect(expanded == ["cc": true, "pinned": true, "private": false, "other": false, "helper": true])
        #expect(store.observedJournal == ["cc": false, "pinned": false, "private": true])
        let collapsed = try apply(.collapsed, to: saved)
        #expect(collapsed == ["cc": false, "pinned": true, "private": false, "other": false, "helper": false])
        #expect(try apply(.single("cc", fromCollapsed: true), to: saved) == expanded)
        #expect(try apply(.all, to: saved)["private"] == true)
        #expect(try apply(.expanded, to: saved) == expanded)
        #expect(try apply(.expanded, to: Layout()) == original)
        #expect(store.journal.isEmpty)
    }

    @Test func initiallyOffAppCanBeTheOnlyHiddenApp() throws {
        let store = try Store(domain(["app": false, "untouched": false]))
        let app = ApplicationFamily(identifier: "app")
        var layout = Layout()
        layout.move(app, to: .tucked)
        for group in [Group.tucked, .permanent, .visible] {
            layout.move(app, to: group)
            for mode in [RevealMode.collapsed, .expanded, .all] {
                let plan = mode.plan([app], layout: layout, registered: store.state.states)
                let state = try store.apply(hiding: plan.hiding, showing: plan.showing)
                let visible = group == .visible || mode == .all || (group == .tucked && mode == .expanded)
                #expect(state.allowed == ["app": visible, "untouched": false])
            }
        }
        #expect(try store.apply(hiding: nil).allowed["app"] == false)
    }

    @Test func failedEnableAndMissingOriginallyOffSwitchAreRecoverable() throws {
        let store = try Store(domain(["off": false, "on": true]))
        store.rejectAfterWrite = true
        #expect(throws: VisibilityIssue.timedOut) { try store.apply(hiding: ["on"], showing: ["off"]) }
        #expect(store.state.states == ["off": false, "on": true])
        #expect(store.journal.isEmpty)
        try store.apply(hiding: ["on"], showing: ["off"])
        store.state = try MenuBarSwitches(data: domain(["on": false]))
        #expect(try store.apply(hiding: nil).unresolved == ["off"])
        #expect(store.journal == ["off": false])
        store.state = try MenuBarSwitches(data: domain(["off": true, "on": true]))
        #expect(try store.apply(hiding: nil).allowed == ["off": false, "on": true])
    }

    @Test func failedRegroupRestoresJustThisEdit() throws {
        let store = try Store(domain(["a": true, "b": true, "off": false]))
        let initial = try store.apply(hiding: ["a"])
        store.refuseOnce = true
        #expect(throws: VisibilityIssue.rejected) { try store.apply(hiding: ["a", "b"]) }
        #expect(try store.inspect() == initial)
        store.rejectAfterWrite = true
        #expect(throws: VisibilityIssue.timedOut) { try store.apply(hiding: ["b"]) }
        #expect(try store.inspect() == initial)
    }

    @Test func isolatedDefaultsAndJournalSurviveRelaunch() throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        let path = directory.appendingPathComponent("isolated")
        let journal = directory.appendingPathComponent("restore.json")
        let file = path.appendingPathExtension("plist")
        try domain(["a": true, "b": false]).write(to: file)
        let store = SystemSwitchStorage(domain: path.path, journal: journal)
        var stale = try store.read()
        let hidden = try store.apply(hiding: ["a", "b"])
        #expect(hidden.owned == ["a"])
        stale.setAllowed(true, for: ["b"])
        #expect(throws: VisibilityIssue.conflict) { try store.write(stale) }
        let reopened = SystemSwitchStorage(domain: path.path, journal: journal)
        let restored = try reopened.apply(hiding: nil)
        #expect(restored.allowed == ["a": true, "b": false])
        #expect(!files.fileExists(atPath: journal.path))
        let saved = try PropertyListSerialization.propertyList(from: reopened.read().encoded(), format: nil)
        #expect((saved as? [String: Any])?["other"] as? String == "keep")
        try store.apply(hiding: ["a"], showing: ["b"])
        #expect(try reopened.recorded() == ["a": true, "b": false])
        #expect(try reopened.apply(hiding: nil).allowed == ["a": true, "b": false])
        try Data("broken".utf8).write(to: journal)
        #expect(throws: VisibilityIssue.journal) { try reopened.apply(hiding: nil) }
    }

    @Test func profileRoundTripTemporaryRevealAndRestoreAll() throws {
        var profiles = Profiles(original: Layout())
        profiles[.work].move("a", to: .tucked)
        profiles[.work].move("b", to: .permanent)
        profiles[.work].move("c", to: .tucked)
        let saved = try Profiles.imported(profiles.exported())
        #expect(saved == profiles)
        #expect(saved[.standard].hiddenBundleIdentifiers.isEmpty)
        let apps = [ApplicationFamily(identifier: "a", members: ["helper"]), ApplicationFamily(identifier: "b"),
                    ApplicationFamily(identifier: "c")]
        let states = ["a": true, "helper": true, "b": true, "c": true]
        let layout = saved[.work]
        #expect(RevealMode.expanded.selection(apps, layout: layout, registered: states) == ["b"])
        #expect(RevealMode.single("a", fromCollapsed: true).selection(apps, layout: layout, registered: states) == ["b", "c"])
        #expect(RevealMode.all.selection(apps, layout: layout, registered: states).isEmpty)
        profiles[.work].move("com.apple.clock", to: .tucked)
        #expect(throws: ProfileError.invalidFile) { try Profiles.imported(profiles.exported()) }
    }

    @Test func manualToggleStaysOpenUnlessRehideIsEnabled() {
        #expect(RevealMode.expanded.rehideDelay(configured: 0) == nil)
        #expect(RevealMode.collapsed.rehideDelay(configured: 10) == nil)
        for delay in [5, 10, 30, 60] {
            #expect(RevealMode.expanded.rehideDelay(configured: delay) == delay)
        }
        for mode in [RevealMode.all, .single("a", fromCollapsed: true), .single("a", fromCollapsed: false)] {
            #expect(mode.rehideDelay(configured: 0) == 10)
            #expect(mode.rehideDelay(configured: 30) == 30)
        }
    }

    @Test func rehideCountsOnlyUninterruptedTimeOutside() {
        var clock = RehideClock()
        let results = [
            clock.shouldClose(at: 0, delay: 10, engaged: false),
            clock.shouldClose(at: 11, delay: 10, engaged: true),
            clock.shouldClose(at: 12, delay: 10, engaged: false),
            clock.shouldClose(at: 22, delay: 10, engaged: false),
            clock.shouldClose(at: 40, delay: 0, engaged: false)
        ]
        #expect(results == [false, false, false, true, false])
    }

    @Test func updateFeedRejectsUnrelatedDownloads() throws {
        let installed = try #require(ReleaseVersion("0.2.0"))
        let url = "https://github.com/Jambo2018/stow-row/releases"
        func manifest(_ download: String) throws -> Data {
            try JSONSerialization.data(withJSONObject: ["version": "0.4.0", "download": download,
                "release": "\(url)/tag/v0.4.0", "sha256": String(repeating: "a", count: 64)])
        }
        let data = try manifest("\(url)/download/v0.4.0/StowRow-v0.4.0-macos-arm64.zip")
        let available = try ReleaseUpdate.published(in: data, after: installed)
        let update = try #require(available)
        #expect(try ReleaseUpdate.published(in: data, after: update.version) == nil)
        #expect(throws: URLError.self) {
            try ReleaseUpdate.published(in: manifest("https://example.net/other.zip"), after: installed)
        }
    }
}
