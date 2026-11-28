import AppKit
import ApplicationServices

private func reportTargets() {
    let trusted = AXIsProcessTrusted()
    print("Accessibility authorized for this process: \(trusted)")

    let targets: [(String, (NSRunningApplication) -> Bool)] = [
        ("PasteNow", { $0.localizedName?.replacingOccurrences(of: " ", with: "")
            .caseInsensitiveCompare("PasteNow") == .orderedSame }),
        ("WPS Cloud Service", { $0.bundleIdentifier == "cn.wps.wpscloudsvr" })
    ]
    let runningApps = NSWorkspace.shared.runningApplications
    for (name, isTarget) in targets {
        let matches = runningApps.filter(isTarget)
        print("\(name): \(matches.count) matching running processes")
        guard trusted else { continue }

        for app in matches {
            var menu: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(
                AXUIElementCreateApplication(app.processIdentifier), kAXExtrasMenuBarAttribute as CFString, &menu
            )
            guard result == .success, let menu, CFGetTypeID(menu) == AXUIElementGetTypeID() else {
                print("  AXExtrasMenuBar unavailable (AX error \(result.rawValue))")
                continue
            }
            let bar = unsafeDowncast(menu, to: AXUIElement.self)
            var value: CFTypeRef?
            let childrenResult = AXUIElementCopyAttributeValue(bar, kAXChildrenAttribute as CFString, &value)
            guard childrenResult == .success, let items = value as? [AXUIElement] else {
                print("  Menu bar children unavailable (AX error \(childrenResult.rawValue))")
                continue
            }

            var showMenuCount = 0
            var pressCount = 0
            for item in items {
                var actions: CFArray?
                guard AXUIElementCopyActionNames(item, &actions) == .success,
                      let names = actions as? [String] else { continue }
                if names.contains(kAXShowMenuAction as String) { showMenuCount += 1 }
                if names.contains(kAXPressAction as String) { pressCount += 1 }
            }
            print("  AX status items: \(items.count), AXShowMenu: \(showMenuCount), AXPress: \(pressCount)")
        }
    }
}

private final class Fixture: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem?
    private var phases: [Bool] = []
    private var windowEvidence: [Bool?] = []
    private var menuOpened = false
    private var menuClosed = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        status.button?.title = "SR Test"
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "StowRow fixture original menu", action: nil, keyEquivalent: "")
        status.menu = menu
        reportTargets()
        afterLayout {
            self.observe("initial")
            status.isVisible = false
            self.afterLayout {
                self.observe("hidden")
                status.isVisible = true
                self.afterLayout {
                    self.observe("restored")
                    self.checkOriginalMenu()
                }
            }
        }
    }

    private func afterLayout(_ action: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(450), execute: action)
    }

    private func observe(_ phase: String) {
        guard let item else { return }
        phases.append(item.isVisible)
        let windowID = item.button?.window?.windowNumber
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        let listed = windows.flatMap { windows in
            windowID.map { number in
                number > 0 && windows.contains { ($0[kCGWindowNumber as String] as? Int) == number }
            }
        }
        windowEvidence.append(listed)
        let windowResult = listed.map(String.init) ?? "unavailable"
        print("Fixture \(phase): AppKit isVisible=\(item.isVisible), own window listed=\(windowResult)")
    }

    private func checkOriginalMenu() {
        guard let item, let button = item.button, let menu = item.menu else {
            print("Fixture menu unavailable")
            exit(1)
        }
        let timer = Timer(timeInterval: 0.25, repeats: false) { _ in menu.cancelTracking() }
        RunLoop.main.add(timer, forMode: .eventTracking)
        RunLoop.main.add(timer, forMode: .common)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
        timer.invalidate()

        let trackedOriginalMenu = menuOpened && menuClosed
        print("Fixture original NSMenu tracked and closed: \(trackedOriginalMenu)")
        print("Fixture WindowServer visibility confirmed: \(windowEvidence == [true, false, true])")
        NSStatusBar.system.removeStatusItem(item)
        exit(phases == [true, false, true] && trackedOriginalMenu ? 0 : 1)
    }

    func menuWillOpen(_ menu: NSMenu) { menuOpened = true }
    func menuDidClose(_ menu: NSMenu) { menuClosed = true }
}

switch Array(CommandLine.arguments.dropFirst()) {
case []:
    reportTargets()
case ["--fixture"]:
    DispatchQueue.global().asyncAfter(deadline: .now() + .seconds(12)) {
        FileHandle.standardError.write(Data("Fixture timed out\n".utf8))
        exit(2)
    }
    let application = NSApplication.shared
    application.setActivationPolicy(.accessory)
    let fixture = Fixture()
    application.delegate = fixture
    withExtendedLifetime(fixture) { application.run() }
default:
    FileHandle.standardError.write(Data("Usage: swift Scripts/probe-menu-bar.swift [--fixture]\n".utf8))
    exit(64)
}
