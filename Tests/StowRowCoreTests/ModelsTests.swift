import Foundation
import Testing
@testable import StowRowCore

struct ModelsTests {
    @Test func localePriorityAndFallback() {
        #expect(LanguagePreference.system.language(preferred: ["ja-JP", "zh-Hans"]) == .simplifiedChinese)
        #expect(LanguagePreference.system.language(preferred: ["en-GB", "zh-CN"]) == .english)
        #expect(LanguagePreference.system.language(preferred: ["zh_Hant_TW"]) == .english)
        #expect(LanguagePreference.system.language(preferred: ["zh-HK"]) == .english)
        #expect(LanguagePreference.system.language(preferred: ["zh-Hans-HK"]) == .simplifiedChinese)
        #expect(LanguagePreference.system.language(preferred: ["fr-FR"]) == .english)
        #expect(LanguagePreference.system.language(preferred: []) == .english)
    }

    @Test func explicitOverride() {
        #expect(LanguagePreference.english.language(preferred: ["zh-Hans-CN"]) == .english)
        #expect(LanguagePreference.simplifiedChinese.language(preferred: ["en-US"]) == .simplifiedChinese)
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

    @Test func languagePersistsWithoutChangingPreviewGroups() throws {
        let suite = "app.stowrow.tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let prefs = Preferences(defaults: defaults)
        #expect(prefs.language == .system)
        var layout = prefs.layout
        layout.move("cn.wps.wpscloudsvr", to: .tucked)
        prefs.layout = layout
        prefs.language = .simplifiedChinese

        let reopened = Preferences(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(reopened.language == .simplifiedChinese)
        #expect(reopened.layout == layout)
        reopened.language = .english
        #expect(prefs.language == .english)
        reopened.language = .system
        #expect(prefs.language == .system)
        #expect(prefs.layout == layout)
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
