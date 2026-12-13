import AppKit
import Carbon
import StowRowCore

@MainActor
final class HotKeys {
    enum Action: UInt32 { case toggle = 1, search, quick }
    private var refs: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private let action: (Action) -> Void
    static let signature: OSType = 0x53545257

    init(action: @escaping (Action) -> Void) {
        self.action = action
    }

    func setEnabled(_ enabled: Bool) -> Bool {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        if let handler { RemoveEventHandler(handler); self.handler = nil }
        guard enabled else { return true }

        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard result == noErr, let key = Action(rawValue: id.id) else { return OSStatus(eventNotHandledErr) }
            return MainActor.assumeIsolated {
                guard id.signature == HotKeys.signature else { return OSStatus(eventNotHandledErr) }
                Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().action(key)
                return noErr
            }
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard installed == noErr else { return false }

        let keys: [(Int, Action)] = [(kVK_ANSI_H, .toggle), (kVK_ANSI_F, .search), (kVK_ANSI_B, .quick)]
        for (code, key) in keys {
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(UInt32(code), UInt32(controlKey | optionKey),
                EventHotKeyID(signature: Self.signature, id: key.rawValue), GetApplicationEventTarget(), 0, &ref)
            guard status == noErr, let ref else {
                _ = setEnabled(false)
                return false
            }
            refs.append(ref)
        }
        return true
    }
}

@MainActor
final class AutoHide {
    private var timer: Timer?
    private var monitor: Any?
    private var clock = RehideClock()
    private var trackingMenu = false

    func stop() {
        timer?.invalidate()
        timer = nil
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        trackingMenu = false
        clock = RehideClock()
    }

    private var overBar: Bool {
        let location = NSEvent.mouseLocation
        return NSScreen.screens.contains {
            SettingsPanelPlacement.isMenuBarPoint(location, on: $0.frame, visibleFrame: $0.visibleFrame)
        }
    }

    func start(seconds: Int, panel: NSWindow?, close: @escaping () -> Void) {
        stop()
        guard seconds > 0 else { return }
        // A menu bar click can open another app's menu. Without Accessibility, err on
        // the side of leaving it open until the next click away from the bar.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self else { return }
            self.trackingMenu = self.overBar
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self, weak panel] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let engaged = self.overBar || self.trackingMenu || NSEvent.pressedMouseButtons != 0 ||
                    panel?.isVisible == true || NSApp.modalWindow != nil
                if self.clock.shouldClose(at: ProcessInfo.processInfo.systemUptime, delay: seconds, engaged: engaged) {
                    self.stop()
                    close()
                }
            }
        }
        timer?.tolerance = 0.1
    }
}
