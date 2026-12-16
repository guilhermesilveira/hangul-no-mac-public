import AppKit
import HangulCore

enum Pointer {
    static var desktop: CGRect? {
        guard let primary = NSScreen.screens.first else { return nil }
        return NSScreen.screens.reduce(CGRect.null) {
            $0.union(Geometry.flip($1.frame, primaryTop: primary.frame.maxY))
        }
    }

    // The aggregate idle counter never exposes a key, character or event.
    static var idleTime: TimeInterval {
        guard let any = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
    }

    static func location() -> CGPoint? {
        guard let top = NSScreen.screens.first?.frame.maxY else { return nil }
        let point = NSEvent.mouseLocation
        return CGPoint(x: point.x, y: top - point.y)
    }

    static func screen(at point: CGPoint?) -> CGRect? {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return nil }
        if let point, let found = screens.map({ Geometry.flip($0.frame, primaryTop: primary.frame.maxY) })
            .first(where: { $0.contains(point) }) { return found }
        return Geometry.flip((NSScreen.main ?? primary).frame, primaryTop: primary.frame.maxY)
    }
}

/// A global mouse monitor observes other applications. No keyboard monitor,
/// event tap or screen recording. This does not issue AX queries per move.
final class MouseMonitor {
    private var token: Any?
    private var dwell = Dwell()
    private var timer: DispatchWorkItem?
    private var tracking: Timer?
    private var drag = false
    private var previousPoint: CGPoint?
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    var onMove: ((CGPoint) -> Void)?
    var onStop: ((CGPoint) -> Void)?
    var onClick: ((CGPoint) -> Void)?
    var onInvalidate: (() -> Void)?

    func enable(_ active: Bool) {
        if !active {
            if let token { NSEvent.removeMonitor(token) }
            token = nil
            reset()
            return
        }
        guard token == nil else { return }
        token = NSEvent.addGlobalMonitorForEvents(
            matching: [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
                       .scrollWheel, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            self?.receive(event)
        }
    }

    private func receive(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved: if let point = Pointer.location() { move(point) }
        case .leftMouseDragged:
            drag = true
            if tracking != nil, let point = Pointer.location() { move(point) }
            else { cancelDwell(); onInvalidate?() }
        case .leftMouseDown:
            drag = false
            cancelDwell()
            if let point = Pointer.location() { onClick?(point) }
        case .leftMouseUp:
            if drag, tracking != nil, let point = Pointer.location() { onClick?(point) }
            drag = false
        default:
            reset()
            onInvalidate?()
        }
    }

    /// Some AppKit menus consume motion during their event-tracking loop.
    /// Sample only coordinates, only while a menu is open, with a hard expiry.
    func trackMenu() {
        tracking?.invalidate()
        previousPoint = Pointer.location()
        let until = now + 12
        let pulse = Timer(timeInterval: 0.09, repeats: true) { [weak self] timer in
            guard let self, self.now < until else {
                timer.invalidate()
                self?.tracking = nil
                return
            }
            if let point = Pointer.location(), point != self.previousPoint { self.move(point) }
        }
        tracking = pulse
        RunLoop.main.add(pulse, forMode: .common)
    }

    private func move(_ point: CGPoint) {
        previousPoint = point
        onMove?(point)
        dwell.move(to: point, now: now)
        if timer == nil { schedule() }
    }

    private func schedule() {
        guard let due = dwell.due else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.timer = nil
            if let point = self.dwell.take(now: self.now) {
                self.onStop?(point)
            } else { self.schedule() }
        }
        timer = item
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.001, due - now), execute: item)
    }

    private func cancelDwell() {
        timer?.cancel()
        timer = nil
        dwell = Dwell()
    }

    func reset() {
        cancelDwell()
        tracking?.invalidate()
        tracking = nil
        drag = false
        previousPoint = nil
    }
}
