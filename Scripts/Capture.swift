import AppKit
import SwiftUI
import StowRowCore

// Render the production views on macOS without opening the user's menu bar, preferences or journal.
@main @MainActor
struct Capture {
    static let assets = URL(fileURLWithPath: "docs/assets", isDirectory: true)
    static let apps = ["WeChat", "Lark", "OneDrive", "Docker", "Snipaste", "Notion",
                       "PasteNow", "wpsoffice", "DingTalk", "BaiduNetdisk", "QQ"]

    static func main() throws {
        let application = NSApplication.shared
        application.setActivationPolicy(.prohibited)
        application.applicationIconImage = NSImage(contentsOfFile: "Support/AppIcon.icns")
        let key = "StowRow.Capture.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: key)!
        defer { defaults.removePersistentDomain(forName: key) }
        let info = try Data(contentsOf: URL(fileURLWithPath: "Support/Info.plist"))
        let metadata = try PropertyListSerialization.propertyList(from: info, format: nil) as? [String: Any]
        let version = (metadata?["CFBundleShortVersionString"] as? String).flatMap { ReleaseVersion($0) }

        for (language, locale) in [(Language.simplifiedChinese, "zh"), (.english, "en")] {
            for dark in [false, true] {
                let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
                application.appearance = appearance
                let model = PanelModel(language: language, defaults: defaults)
                model.hotKeys = true
                model.hasAccess = true
                model.mode = .collapsed
                model.apps = apps.enumerated().map { index, name in
                    let path = "/Applications/\(name).app"
                    precondition(FileManager.default.fileExists(atPath: path), "Missing sample: \(name)")
                    let source = NSWorkspace.shared.icon(forFile: path)
                    let icon = NSImage(data: source.tiffRepresentation!)!
                    let names = ["wpsoffice": "WPS", "BaiduNetdisk": language.string("Baidu", "百度网盘"),
                                 "DingTalk": language.string("DingTalk", "钉钉")]
                    let label = names[name] ?? name
                    let state: AppState = name == "Docker" ? .off : (index < 6 ? .enabled : .managed)
                    return SettingsApplication(id: "sample.\(index)", name: label, icon: icon,
                                               group: index < 6 ? .visible : .tucked, isAssigned: index >= 6,
                                               state: state, isRunning: name != "Docker" && name != "Notion")
                }
                let suffix = (dark ? "-dark" : "") + "-" + locale
                for (page, name) in [(PanelPage.layout, "layout"), (.settings, "settings"), (.welcome, "welcome"), (.quick, "quick")] {
                    model.page = page
                    let view = SettingsView(model: model, updates: UpdateChecker(installedVersion: version))
                        .environment(\.locale, Locale(identifier: locale == "zh" ? "zh-Hans" : "en"))
                        .environment(\.colorScheme, dark ? .dark : .light)
                    try render(view, size: NSSize(width: 396, height: page == .quick ? 104 : 532),
                               appearance: appearance, file: name + suffix)
                }
            }
        }
        try render(VStack(spacing: 0) {
            ForEach([false, true], id: \.self) { dark in
                HStack(spacing: 44) {
                    Image(nsImage: StatusItemIcon.expanded).renderingMode(.template)
                    Image(nsImage: StatusItemIcon.collapsed).renderingMode(.template)
                }.frame(width: 112, height: 28).foregroundStyle(dark ? Color.white : .black)
                    .background(dark ? Color(white: 0.14) : Color(white: 0.94))
            }
        }, size: NSSize(width: 112, height: 56), appearance: NSAppearance(named: .aqua)!, file: "menu-bar-states")
    }

    static func render<V: View>(_ view: V, size: NSSize, appearance: NSAppearance, file: String) throws {
        let frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = appearance
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = frame
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.32))
        host.layoutSubtreeIfNeeded()
        let pixels = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2),
            pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        pixels.size = size
        // Rounded corners are transparent; initialize the pixels outside the view's shape.
        if let data = pixels.bitmapData {
            _ = memset(data, 0, pixels.bytesPerRow * pixels.pixelsHigh)
        }
        host.cacheDisplay(in: frame, to: pixels)
        try pixels.representation(using: .png, properties: [:])!.write(to: assets.appendingPathComponent(file + ".png"))
        window.close()
    }
}
