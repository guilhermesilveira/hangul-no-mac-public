// Boundary doubles for scripts/check-flow.sh. Compiled ONLY into the CLI test.
// The real coordinator, presentation, inspection, translation cache and timers
// run without a native app, AX connection, user defaults or visible panels.
import Foundation
import HangulCore

typealias AXUIElement = Int
struct App {
    var processIdentifier: pid_t
    var bundleIdentifier: String?
    var bundleURL: URL?
}

final class NSWorkspace {
    static let shared = NSWorkspace()
    let notificationCenter = NotificationCenter()
    var frontmostApplication: App?
    static let didActivateApplicationNotification = Notification.Name("activate")
    static let activeSpaceDidChangeNotification = Notification.Name("space")
    static let willSleepNotification = Notification.Name("sleep")
    static let screensDidSleepNotification = Notification.Name("screenSleep")
    static let sessionDidResignActiveNotification = Notification.Name("logout")
    static let didWakeNotification = Notification.Name("wake")
    static let screensDidWakeNotification = Notification.Name("screenWake")
    static let sessionDidBecomeActiveNotification = Notification.Name("login")

    func activate(_ pid: pid_t, _ bundle: String, _ path: String?) {
        frontmostApplication = App(processIdentifier: pid, bundleIdentifier: bundle,
                                   bundleURL: path.map { URL(fileURLWithPath: $0) })
        notificationCenter.post(name: Self.didActivateApplicationNotification, object: nil)
    }
}
enum NSApplication {
    static let didChangeScreenParametersNotification = Notification.Name("displays")
}
struct NSScreen {
    static let screens = [NSScreen()]
    var frame: CGRect { Pointer.area }
}
enum NSEvent { static var mouseLocation: CGPoint { Pointer.position } }

final class UserDefaults {
    static let standard = UserDefaults()
    var values: [String: Any] = ["translation-mode": "disabled"]
    func register(defaults: [String: Any]) { values.merge(defaults) { a, _ in a } }
    func set(_ value: Any, forKey key: String) { values[key] = value }
    func object(forKey key: String) -> Any? { values[key] }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func integer(forKey key: String) -> Int { values[key] as? Int ?? 0 }
    func string(forKey key: String) -> String? { values[key] as? String }
    func data(forKey key: String) -> Data? { values[key] as? Data }
}

enum Pointer {
    static let area = CGRect(x: 0, y: 0, width: 1440, height: 900)
    static var position = CGPoint(x: 650, y: 530)
    static var desktop: CGRect? { area }
    static var idleTime: TimeInterval = 0
    static func screen(at: CGPoint?) -> CGRect? { area }
    static func location() -> CGPoint? { position }
}
final class MouseMonitor {
    static weak var current: MouseMonitor?
    var onMove: ((CGPoint) -> Void)?
    var onStop: ((CGPoint) -> Void)?
    var onClick: ((CGPoint) -> Void)?
    var onInvalidate: (() -> Void)?
    func enable(_ active: Bool) { Self.current = active ? self : nil }
    func trackMenu() {}
    func reset() {}
}

final class LabelPanel {
    static var main: String?
    static var suggestion: String?
    static var card: String?
    let extra: Bool
    var coversOriginal: Bool { false }
    init(extra: Bool) { self.extra = extra }
    func present(_ target: Target, stage: Stage, reveal: Bool, detached: Bool,
                 inline: Bool, avoiding other: [CGRect]) -> CGRect? {
        if extra { Self.suggestion = target.match.word.korean; Self.card = nil }
        else { Self.main = target.match.word.korean }
        return target.frame
    }
    func presentPractice(_ match: Match, window: CGRect?, avoiding other: [CGRect]) -> CGRect? {
        Self.card = match.word.korean
        Self.suggestion = nil
        return CGRect(x: 1100, y: 100, width: 250, height: 35)
    }
    func hide() {
        if extra { Self.suggestion = nil; Self.card = nil } else { Self.main = nil }
    }
}

final class AXReader: ContextReading {
    typealias Element = Int
    static var buttons = ["Voltar", "Downloads", "Extensões"]
    static var open = false
    var calls = 0
    let pid: pid_t
    init(system: Int, pid: pid_t) { self.pid = pid }
    var exhausted: Bool { calls >= Budget.maxCalls }
    var remainingCalls: Int { Budget.maxCalls - calls }
    func focusedWindow() -> Int? { calls += 1; return 0 }
    func bounds(_ window: Int) -> CGRect? {
        calls += 1
        return window == 6 ? rect(7) : Pointer.area
    }
    func owns(_ node: Int) -> Bool { true }
    func shownMenu(_ node: Int) -> Int? { Self.open ? 6 : nil }
    func same(_ a: Int, _ b: Int) -> Bool { a == b }
    func role(_ node: Int) -> Role {
        calls += 1
        switch node {
        case 0: return .window
        case 1: return .group
        case 2: return pid == 3002 ? .webArea : .group
        case 3: return .toolbar
        case 5: return .menuBarItem
        case 6: return .menu
        case 7: return .menuItem
        case 10...: return .button
        default: return .other
        }
    }
    func parent(_ node: Int) -> Int? { calls += 1; return node == 6 ? 5 : node == 7 ? 6 : 3 }
    private func rect(_ node: Int) -> CGRect {
        if node == 5 { return CGRect(x: 80, y: 0, width: 66, height: 24) }
        if node == 7 { return CGRect(x: 80, y: 30, width: 200, height: 24) }
        return CGRect(x: (node - 10) * 100 + 200, y: 135, width: 90, height: 28)
    }
    func hit(_ point: CGPoint) -> Int? {
        calls += 1
        if Self.open && rect(7).contains(point) { return 7 }
        return Self.buttons.indices.map { $0 + 10 }.first { rect($0).contains(point) }
    }
    func attributes(_ element: Int, role: Role) -> Attributes? {
        calls += 1
        let title = element == 5 ? "File" : element == 7 ? "Open" : Self.buttons[element - 10]
        return Attributes(title: title, description: nil, frame: rect(element), enabled: true)
    }
    func count(_ element: Int) -> Int {
        calls += 1
        return element == 3 ? Self.buttons.count : 1
    }
    func slice(_ element: Int, start: Int, limit: Int) -> [Int] {
        calls += 1
        if element == 3 { return Self.buttons.indices.map { $0 + 10 } }
        return [element + 1]
    }
}

final class AXBridge {
    static weak var current: AXBridge?
    static var rounds = 0
    static var checks = 0
    var pid: pid_t?
    var occupied = false
    var onResult: ((Inspection, Inspection.Result) -> Void)?
    var onEvent: ((Int, String) -> Void)?
    func invalidate() {}
    func watch(_ pid: pid_t?, layout: WindowLayout = .standard) {
        self.pid = pid
        Self.current = self
    }
    func send(_ request: Inspection) {
        if case .sample = request.trigger { Self.rounds += 1 }
        if case .validate = request.trigger { Self.checks += 1 }
        let result = request.run(system: 0)
        if case .sample = request.trigger {
            note("Rodada \(Self.rounds) · \(result.extras.map { $0.target.match.label }) · \(Self.checks) verificações anteriores")
        }
        if case .validate = request.trigger, result.extras.count != request.existing.count {
            note("Controle deixou de ser válido")
        }
        precondition(result.calls <= Budget.maxCalls)
        onResult?(request, result)
    }
}
