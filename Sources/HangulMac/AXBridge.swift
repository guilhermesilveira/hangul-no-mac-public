import ApplicationServices
import Foundation
import HangulCore

/// Main-thread mailbox, with a single serial worker. At most one probe runs
/// and one waits. A new pointer sample cannot overwrite a click or menu event.
final class AXBridge {
    private static weak var active: AXBridge?
    private let queue = DispatchQueue(label: "br.com.guilhermesilveira.hangul.ax", qos: .userInitiated)
    private let system = AXUIElementCreateSystemWide()
    private var observer: AXObserver?
    private var generation = 0
    private var working = false
    var occupied: Bool { working || pending != nil }
    private var pending: Inspection?
    private(set) var pid: pid_t?
    var onResult: ((Inspection, Inspection.Result) -> Void)?
    var onEvent: ((AXUIElement, String) -> Void)?

    init() {
        AXBridge.active = self
        AXUIElementSetMessagingTimeout(system, Budget.messageTimeout)
    }

    func invalidate() {
        generation &+= 1
        pending = nil
    }

    func watch(_ next: pid_t?, layout: WindowLayout = .standard) {
        guard next != pid else { return }
        invalidate()
        pid = next
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            self.observer = nil
        }
        guard let next else { return }
        queue.async { [weak self] in
            guard let registration = Self.register(next, layout: layout) else { return }
            DispatchQueue.main.async {
                guard let self, self.pid == next, self.observer == nil else { return }
                self.observer = registration.observer
                CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(registration.observer), .commonModes)
            }
        }
    }

    private struct Registration: @unchecked Sendable { let observer: AXObserver }

    private static func register(_ pid: pid_t, layout: WindowLayout) -> Registration? {
        let app = AXUIElementCreateApplication(pid)
        // Chromium and Electron use the application role getter as an
        // accessibility activation signal. Ask once, before probing the
        // window, without setting AXManualAccessibility or any other flag.
        if layout != .standard {
            var role: CFTypeRef?
            _ = AXUIElementCopyAttributeValue(app, kAXRoleAttribute as CFString, &role)
        }
        var candidate: AXObserver?
        let status = AXObserverCreate(pid, { emitter, element, name, _ in
            // Installed only on the main run loop. Stale app events are ignored.
            guard let bridge = AXBridge.active, let current = bridge.observer,
                  CFEqual(emitter, current) else { return }
            bridge.onEvent?(element, name as String)
        }, &candidate)
        guard status == .success, let observer = candidate else { return nil }
        for name in [kAXMenuOpenedNotification, kAXMenuClosedNotification,
                     kAXMenuItemSelectedNotification, kAXFocusedWindowChangedNotification,
                     kAXWindowMovedNotification, kAXWindowResizedNotification,
                     kAXWindowMiniaturizedNotification] {
            let error = AXObserverAddNotification(observer, app, name as CFString, nil)
            // Unsupported notifications are normal. The pointer path is independent.
            if error == .cannotComplete || error == .apiDisabled { break }
        }
        return Registration(observer: observer)
    }

    func send(_ inspect: Inspection) {
        guard inspect.pid == pid else { return }
        if working {
            if inspect.trigger.isSample { return }
            if !inspect.trigger.isHover || pending?.trigger.isHover != false { pending = inspect }
            return
        }
        let ticket = generation
        working = true
        queue.async { [weak self] in
            guard let self else { return }
            let result = autoreleasepool { inspect.run(system: self.system) }
            DispatchQueue.main.async {
                self.working = false
                let followup = self.pending
                self.pending = nil
                if ticket == self.generation, inspect.pid == self.pid,
                   !(inspect.trigger.isHover && followup != nil) {
                    self.onResult?(inspect, result)
                }
                if let followup { self.send(followup) }
            }
        }
    }
}
