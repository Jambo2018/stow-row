import Foundation
import Testing
@testable import StowRowCore

struct ModelsTests {
    @Test func localePriorityAndFallback() {
        #expect(Language.system(preferred: ["ja-JP", "zh-Hans"]) == .simplifiedChinese)
        #expect(Language.system(preferred: ["en-GB", "zh-CN"]) == .english)
        #expect(Language.system(preferred: ["zh_Hant_TW"]) == .english)
        #expect(Language.system(preferred: ["zh-HK"]) == .english)
        #expect(Language.system(preferred: ["zh-Hans-HK"]) == .simplifiedChinese)
        #expect(Language.system(preferred: ["fr-FR"]) == .english)
        #expect(Language.system(preferred: []) == .english)
    }

    @Test func movePersistAndResetStayIndependent() throws {
        var layout = Layout()
        #expect(layout.group(for: "a") == .visible)
        layout.move("a", to: .tucked)
        layout.move("b", to: .tucked)
        let restored = try JSONDecoder().decode(Layout.self, from: JSONEncoder().encode(layout))
        #expect(restored == layout)
        layout.move("a", to: .visible)
        #expect(layout.group(for: "b") == .tucked)
        layout.reset()
        #expect(layout.group(for: "b") == .visible)
    }

    @Test func readsLegacyAndUnknownGroups() throws {
        let data = Data(#"{"groups":{"a":"unknown","b":"keptOut","c":"tucked"}}"#.utf8)
        let layout = try JSONDecoder().decode(Layout.self, from: data)
        #expect(layout.group(for: "a") == .visible)
        #expect(layout.group(for: "b") == .tucked)
        #expect(layout.group(for: "c") == .tucked)
        #expect(layout.hiddenBundleIdentifiers == ["b", "c"])
    }

    @Test func layoutPersistsWithAnOlderLanguageSetting() throws {
        let suite = "app.stowrow.tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("simplifiedChinese", forKey: "language")
        let prefs = Preferences(defaults: defaults)
        var layout = prefs.layout
        layout.move("cn.wps.wpscloudsvr", to: .tucked)
        prefs.layout = layout

        let reopened = Preferences(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(reopened.layout == layout)
    }

    @Test func singleLayoutKeepsPreviousAssignments() throws {
        let suite = "app.stowrow.tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let prefs = Preferences(defaults: defaults)
        var standard = Layout()
        standard.move("a", to: .tucked)
        var profiles = Profiles(original: standard)
        profiles.selected = .home
        defaults.set(try profiles.exported(), forKey: "profiles")
        #expect(prefs.savedLayout == standard)

        profiles[.work].move("b", to: .permanent)
        profiles.selected = .work
        defaults.set(try profiles.exported(), forKey: "profiles")
        #expect(prefs.savedLayout == profiles[.work])

        prefs.layout = Layout()
        #expect(prefs.savedLayout == Layout())
        #expect(try Profiles.imported(#require(defaults.data(forKey: "profiles"))) == profiles)
    }

    @Test func showAllAndPauseHandleWake() {
        var mode = PreviewMode.grouped
        mode.toggleShowAll()
        #expect(!mode.showsGroups)
        #expect(mode.canMoveItems)
        mode.didWake()
        #expect(mode.showsGroups)

        mode.toggleShowAll()
        mode.togglePause()
        #expect(!mode.showsGroups)
        #expect(!mode.canMoveItems)
        mode.toggleShowAll()
        mode.didWake()
        #expect(mode == .paused)
        mode.togglePause()
        #expect(mode == .grouped)
    }
}
