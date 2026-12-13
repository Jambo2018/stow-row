import Foundation
import Testing
@testable import StowRowCore

struct ApplicationFamilyTests {
    @Test func registeredSwitchDoesNotMeanRunning() {
        let family = ApplicationFamily(identifier: "app", members: ["helper"])
        #expect(family.registeredMembers(in: ["helper": false]) == ["helper"])
        #expect(!family.isRunning(in: ["app.other"]))
        #expect(family.isRunning(in: ["helper"]))
        #expect(family.isRunning(in: ["app"]))
    }

    @Test func findsOuterApplicationForWechatPageAndWPSHelper() {
        let paths = [
            "/Applications/WeChat.app/Contents/MacOS/WeChatAppEx.app": "/Applications/WeChat.app",
            "/Applications/wpsoffice.app/Contents/SharedSupport/wpscloudsvr.app": "/Applications/wpsoffice.app",
            "/Applications/wpsoffice.app/Contents/Library/LoginItems/wpslaunchhelper.app/Contents/MacOS/wpslaunchhelper":
                "/Applications/wpsoffice.app",
            "/Applications/PasteNow.app": "/Applications/PasteNow.app"
        ]
        for (path, expected) in paths {
            #expect(ApplicationFamily.outerApplicationURL(containing: URL(fileURLWithPath: path))?.path == expected)
        }
        #expect(ApplicationFamily.outerApplicationURL(containing: URL(fileURLWithPath: "/usr/libexec/helper")) == nil)
    }

    @Test func groupsLegacyChoicesAndKeepsAnExplicitAppChoice() {
        var layout = Layout()
        let page = "com.tencent.flue.WeChatAppEx"
        let owner = "com.tencent.xinWeChat"
        let family = ApplicationFamily(identifier: owner, members: [page])
        layout.move(page, to: .tucked)
        #expect(layout.group(for: family) == .tucked)

        layout.move(family, to: .visible)
        #expect(layout.group(for: family) == .visible)
        #expect(layout.hiddenBundleIdentifiers.isEmpty)

        let unseenHelper = "com.tencent.xinWeChat.WeChatHelper"
        layout.move(unseenHelper, to: .tucked)
        #expect(layout.group(for: ApplicationFamily(identifier: owner, members: [page, unseenHelper])) == .visible)

        layout.move(family, to: .tucked)
        #expect(layout.group(for: family) == .tucked)
        #expect(layout.hiddenBundleIdentifiers.contains(owner))
    }

    @Test func resolvesOnlyRegisteredSwitchesForOneApplication() {
        let family = ApplicationFamily(identifier: "com.kingsoft.wpsoffice.mac",
                                       members: ["cn.wps.wpscloudsvr", "cn.wps.wpslaunchhelper"])
        let states = ["com.kingsoft.wpsoffice.mac": false, "cn.wps.wpscloudsvr": true, "unrelated": true]
        #expect(family.registeredMembers(in: states) == ["com.kingsoft.wpsoffice.mac", "cn.wps.wpscloudsvr"])
    }
}
