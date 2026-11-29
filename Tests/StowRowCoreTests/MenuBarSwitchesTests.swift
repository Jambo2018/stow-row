import Foundation
import Testing
@testable import StowRowCore

struct MenuBarSwitchesTests {
    @Test func togglesOnlyRegisteredSelectionsAndPreservesMetadata() throws {
        let rows: [Any] = [
            ["bundle": ["_0": "example.selected"]], ["isAllowed": true, "location": "saved"],
            ["bundle": ["_0": "example.disabled"]], ["isAllowed": false],
            ["system": ["_0": "clock"]], ["isAllowed": true]
        ]
        let tracked = try PropertyListSerialization.data(fromPropertyList: rows, format: .binary, options: 0)
        let input = try PropertyListSerialization.data(
            fromPropertyList: ["trackedApplications": tracked, "unrelated": "keep"],
            format: .binary, options: 0
        )

        var switches = try MenuBarSwitches(data: input)
        switches.setAllowed(false, for: ["example.selected", "example.unknown"])
        let hidden = try switches.encoded()
        #expect(try MenuBarSwitches(data: hidden).states == ["example.selected": false, "example.disabled": false])
        let output = try #require(PropertyListSerialization.propertyList(from: hidden, format: nil) as? [String: Any])
        let outputTracked = try #require(output["trackedApplications"] as? Data)
        let outputRows = try #require(PropertyListSerialization.propertyList(from: outputTracked, format: nil) as? [Any])
        #expect(output["unrelated"] as? String == "keep")
        #expect(outputRows.count == rows.count)
        #expect((outputRows[1] as? [String: Any])?["location"] as? String == "saved")
        #expect((outputRows[5] as? [String: Bool])?["isAllowed"] == true)

        switches.setAllowed(true, for: ["example.selected"])
        #expect(try MenuBarSwitches(data: switches.encoded()).states == ["example.selected": true, "example.disabled": false])
    }

    @Test func rejectsUnrecognizedSettingsDomains() throws {
        let input = try PropertyListSerialization.data(fromPropertyList: ["unrelated": true], format: .binary, options: 0)
        #expect(throws: MenuBarSwitches.UnsupportedFormat.self) { try MenuBarSwitches(data: input) }
    }
}
