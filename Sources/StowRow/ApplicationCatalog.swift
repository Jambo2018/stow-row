import AppKit
import StowRowCore

@MainActor
struct ApplicationCatalog {
    let language: Language

    private func canManage(_ id: String) -> Bool {
        id != "io.github.jambo2018.StowRow" && id != Bundle.main.bundleIdentifier && !id.hasPrefix("com.apple.")
    }

    struct ApplicationEntry {
        let url: URL?
        var family: ApplicationFamily
        var isRunning = false
    }

    private func owner(for identifier: String, locatedAt url: URL?, locate: (String) -> URL?) -> (String, URL)? {
        let outerURL = url.flatMap { ApplicationFamily.outerApplicationURL(containing: $0.resolvingSymlinksInPath()) }
        let outerID = outerURL.flatMap { Bundle(url: $0)?.bundleIdentifier }
        if let outerURL, let outerID, outerID != identifier {
            return (outerID, outerURL)
        }

        // Launch Services can report an embedded helper without its bundle path.
        let knownOwners: [String]
        switch identifier {
        case "com.tencent.flue.WeChatAppEx", "com.tencent.xinWeChat.WeChatHelper", "com.tencent.xinWeChat.xplayer":
            knownOwners = ["com.tencent.xinWeChat"]
        case "cn.wps.wpscloudsvr", "cn.wps.wpslaunchhelper":
            knownOwners = ["com.kingsoft.wpsoffice.mac", "com.kingsoft.wpsoffice.mac.global"]
        default:
            guard let outerURL, let outerID else { return nil }
            return (outerID, outerURL)
        }

        for ownerID in knownOwners {
            if let ownerURL = locate(ownerID), Bundle(url: ownerURL)?.bundleIdentifier == ownerID {
                return (ownerID, ownerURL)
            }
        }
        return nil
    }

    func entries(registered: [String: Bool], layout: StowRowCore.Layout) -> [ApplicationEntry] {
        let workspace = NSWorkspace.shared
        var running: [String: NSRunningApplication] = [:]
        for app in workspace.runningApplications {
            guard let identifier = app.bundleIdentifier, canManage(identifier) else { continue }
            if running[identifier]?.bundleURL == nil {
                running[identifier] = app
            }
        }
        func locate(_ identifier: String) -> URL? {
            running[identifier]?.bundleURL
                ?? workspace.urlForApplication(withBundleIdentifier: identifier)
                ?? running[identifier]?.executableURL
        }
        let candidates = Set(registered.keys)
        var entries: [String: ApplicationEntry] = [:]
        let identifiers = candidates.union(layout.hiddenBundleIdentifiers)
        for identifier in identifiers where canManage(identifier) {
            guard let (ownerID, ownerURL) = owner(for: identifier, locatedAt: locate(identifier), locate: locate),
                  canManage(ownerID) else {
                if layout.hiddenBundleIdentifiers.contains(identifier) {
                    entries[identifier] = ApplicationEntry(url: nil, family: ApplicationFamily(identifier: identifier))
                }
                continue
            }
            if entries[ownerID] == nil {
                entries[ownerID] = ApplicationEntry(url: ownerURL, family: ApplicationFamily(identifier: ownerID))
            }
            entries[ownerID]?.family.members.insert(identifier)
        }
        let runningIDs = Set(running.keys)
        return entries.values.map { entry in
            var entry = entry
            entry.isRunning = entry.family.isRunning(in: runningIDs)
            return entry
        }
    }

    func applications(_ entries: [ApplicationEntry], layout: StowRowCore.Layout, switches state: SwitchState, mode: RevealMode) -> [SettingsApplication] {
        entries.map { entry in
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: entry.family.identifier).first
            let bundle = entry.url.flatMap(Bundle.init(url:))
            let name: String
            switch entry.family.identifier {
            case "com.kingsoft.wpsoffice.mac", "com.kingsoft.wpsoffice.mac.global":
                name = "WPS Office"
            case "com.tencent.xinWeChat":
                name = language.string("WeChat", "微信")
            default:
                name = app?.localizedName
                    ?? bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                    ?? bundle?.object(forInfoDictionaryKey: "CFBundleName") as? String
                    ?? entry.url?.deletingPathExtension().lastPathComponent ?? entry.family.identifier
            }
            let switches = entry.family.registeredMembers(in: state.allowed)
            let assignment = layout.assignment(for: entry.family)
            let group = assignment ?? .visible
            let status: AppState
            if switches.isEmpty { status = .unregistered }
            else if switches.contains(where: { state.allowed[$0] == true }) { status = .enabled }
            else if mode.hides(group, id: entry.family.identifier) { status = .managed }
            else { status = .off }
            return SettingsApplication(id: entry.family.identifier, name: name,
                                       icon: entry.url.map { NSWorkspace.shared.icon(forFile: $0.path) },
                                       group: group, isAssigned: assignment != nil, state: status,
                                       isRunning: entry.isRunning)
        }.sorted { lhs, rhs in
            let order = lhs.name.localizedStandardCompare(rhs.name)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
    }
}
