import AppKit
import ApplicationServices
import HangulCore

/// All state changes here are on the main run loop. Only AXBridge does IPC.
final class Coach {
    private let preferences: Preferences
    private let labels: Labels
    private let bridge = AXBridge()
    private let mouse = MouseMonitor()
    private let translations = Translations()
    private var discovery = Discovery()
    private var sampleTimer: Timer?
    private var retryPoint: CGPoint?
    private var pendingCues: [TranslationInput: CGRect] = [:]
    private var cueDeadline: TimeInterval = 0
    private var waitingMenu: AXUIElement?
    private var menuRetry: DispatchWorkItem?
    private var asleep = false
    private var menuIsOpen = false
    private var statusMenuIsOpen = false
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []
    private var lastClick: (point: CGPoint, when: TimeInterval)?
    private var hoveredBox: CGRect?
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(_ preferences: Preferences) {
        self.preferences = preferences
        labels = Labels(preferences)
        bridge.onEvent = { [weak self] element, name in self?.event(element, name: name) }
        bridge.onResult = { [weak self] inspection, result in self?.received(inspection, result) }
        translations.onReady = { [weak self] input in self?.translationsReady(input) }
        mouse.onMove = { [weak self] point in
            guard let self else { return }
            self.discovery.activity(at: self.now)
            self.retryPoint = nil
            self.pendingCues.removeAll()
            if self.hoveredBox?.contains(point) == false { self.hoveredBox = nil }
            self.labels.leave(point)
        }
        mouse.onStop = { [weak self] point in self?.hover(point) }
        mouse.onClick = { [weak self] point in self?.click(point) }
        mouse.onInvalidate = { [weak self] in
            guard let self else { return }
            self.discovery.activity(at: self.now)
            self.hide()
        }
        preferences.onMove = { [weak self] id, stage in self?.labels.update(id, stage: stage) }
        preferences.onReset = { [weak self] in self?.labels.reset() }
    }

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        func listen(_ center: NotificationCenter, _ name: Notification.Name,
                    action: @escaping (Coach) -> Void) {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                if let self { action(self) }
            }
            tokens.append((center, token))
        }
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            listen(workspace, name) { $0.refresh() }
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            listen(workspace, name) { $0.asleep = true; $0.refresh() }
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            listen(workspace, name) { $0.asleep = false; $0.refresh() }
        }
        listen(.default, NSApplication.didChangeScreenParametersNotification) { $0.hide() }
        refresh()
    }

    func stop() {
        for (center, token) in tokens { center.removeObserver(token) }
        tokens.removeAll()
        sampleTimer?.invalidate()
        translations.activate(nil, url: nil)
        hide()
        bridge.watch(nil)
        mouse.enable(false)
    }

    func statusMenu(_ open: Bool) {
        statusMenuIsOpen = open
        if open { hide(); mouse.enable(false) }
        else { refresh() }
    }

    func refresh() {
        hide()
        let app = NSWorkspace.shared.frontmostApplication
        let excluded = ["com.apple.loginwindow", "com.apple.SecurityAgent", "com.apple.Passwords",
                        "com.apple.keychainaccess", "com.agilebits.onepassword", "com.1password.",
                        "com.bitwarden.", "com.lastpass.", "com.dashlane."]
        let name = app?.bundleIdentifier?.lowercased() ?? ""
        let allowed = !asleep && !statusMenuIsOpen && preferences.trusted && !preferences.paused &&
            app?.processIdentifier != ProcessInfo.processInfo.processIdentifier &&
            !excluded.contains(where: { name.hasPrefix($0.lowercased()) })
        let pid = allowed ? app?.processIdentifier : nil
        if pid != bridge.pid { labels.changedApp() }
        bridge.watch(pid)
        translations.activate(pid, url: app?.bundleURL, context: AppContext(bundleID: name),
                              mode: preferences.translationMode)
        mouse.enable(pid != nil)
        discovery.configure(pid: preferences.menusOnly ? nil : pid, onSwitch: preferences.onSwitch,
                            seconds: preferences.discovery ? preferences.interval : nil, now: now)
        armDiscovery()
    }

    private func armDiscovery() {
        sampleTimer?.invalidate()
        sampleTimer = nil
        guard let due = discovery.due else { return }
        let delay = max(0.001, due - now)
        let timer = Timer(fire: Date(timeIntervalSinceNow: delay), interval: 0, repeats: false) {
            [weak self] _ in self?.sampleWindow()
        }
        timer.tolerance = min(0.5, delay / 10)
        sampleTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private var busy: Bool {
        menuIsOpen || statusMenuIsOpen || labels.primary != nil || !labels.extras.isEmpty ||
            preferences.menusOnly || asleep || !translations.ready || bridge.occupied
    }

    private func sampleWindow() {
        defer { armDiscovery() }
        guard discovery.take(at: now, busy: busy, idleFor: Pointer.idleTime) else { return }
        pendingCues.removeAll()
        request(.sample)
    }

    private func translationsReady(_ input: TranslationInput?) {
        let sources = translations.dictionaries
        preferences.lastPack = (sources.application.count, sources.system.count,
                                sources.bundled.count, sources.application.truncated)
        if let input, let box = pendingCues.removeValue(forKey: input),
           now < cueDeadline, !busy, discovery.quiet(at: now) {
            request(.translated(box, input))
            return
        }
        if let menu = waitingMenu, menuIsOpen {
            waitingMenu = nil
            request(.opened(menu))
        }
        // The pointer may already be resting on a newly translated command.
        // Never replay a click or a stale menu action.
        if let point = retryPoint {
            retryPoint = nil
            hover(point)
        }
    }

    private func hide(keepClick: Bool = false) {
        menuRetry?.cancel()
        menuRetry = nil
        menuIsOpen = false
        retryPoint = nil
        waitingMenu = nil
        pendingCues.removeAll()
        lastClick = nil
        hoveredBox = nil
        bridge.invalidate()
        mouse.reset()
        labels.clear(keepClick: keepClick)
    }

    private func request(_ trigger: Trigger) {
        guard let pid = bridge.pid, !statusMenuIsOpen, !preferences.paused, preferences.trusted,
              let screen = trigger.isSample ? Pointer.desktop : Pointer.screen(at: Pointer.location()) else { return }
        // On a cold start wait for the app's own choice of meaning. Never
        // delay the system click, nor replay a click against a changed UI.
        if !translations.ready {
            if case .hover(let point) = trigger { retryPoint = point }
            if case .opened(let menu) = trigger { waitingMenu = menu }
            return
        }
        bridge.send(Inspection(pid: pid, trigger: trigger, screen: screen, menusOnly: preferences.menusOnly,
                               includeExtra: preferences.extra, existing: labels.extras,
                               previous: trigger.isSample ? labels.previousAutomatic : labels.previousIDs,
                               quantity: preferences.suggestionCount, progress: preferences.book,
                               dictionaries: translations.dictionaries))
    }

    private func hover(_ point: CGPoint) {
        guard let actual = Pointer.location(), abs(actual.x - point.x) < 5, abs(actual.y - point.y) < 5
        else { return }
        if let lastClick, now - lastClick.when < 0.5,
           abs(lastClick.point.x - point.x) < 5, abs(lastClick.point.y - point.y) < 5 { return }
        if hoveredBox?.contains(point) == true || labels.primary?.frame.contains(point) == true { return }
        if let extra = labels.extras.first(where: { $0.target.frame.contains(point) })?.target {
            // The overlay itself may be topmost for system-wide AX hit testing.
            labels.show(extra, suggestions: labels.extras, reason: .hover)
            hoveredBox = extra.frame
        }
        request(.hover(point))
    }

    private func click(_ point: CGPoint) {
        discovery.activity(at: now)
        retryPoint = nil
        pendingCues.removeAll()
        lastClick = (point, now)
        // Keep the pair for a couple of seconds even if clicking destroys
        // the AX element and closes the menu before the next IPC arrives.
        if let target = labels.target(at: point), target.role != .menuBarItem {
            labels.show(target, suggestions: target.role == .menuItem ? [] : labels.extras, reason: .click)
            return
        }
        request(.click(point))
    }

    private func event(_ element: AXUIElement, name: String) {
        guard !statusMenuIsOpen, bridge.pid != nil else { return }
        switch name {
        case kAXMenuOpenedNotification:
            retryPoint = nil
            waitingMenu = nil
            pendingCues.removeAll()
            menuRetry?.cancel()
            hoveredBox = nil
            bridge.invalidate()
            menuIsOpen = true
            mouse.trackMenu()
            // AXMenuOpened can arrive just before AppKit lays out its rows.
            request(.opened(element))
            let retry = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.menuRetry = nil
                guard self.menuIsOpen, self.labels.extras.isEmpty,
                      self.preferences.extra, self.labels.primary?.role != .menuItem else { return }
                self.request(.opened(element))
            }
            menuRetry = retry
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.115, execute: retry)
        case kAXMenuItemSelectedNotification:
            request(.selected(element))
        case kAXMenuClosedNotification:
            hide(keepClick: true)
        case kAXFocusedWindowChangedNotification:
            discovery.activity(at: now)
            hide(keepClick: true)
        default:
            hide()
        }
    }

    private func received(_ request: Inspection, _ result: Inspection.Result) {
        guard !statusMenuIsOpen, !preferences.paused, preferences.trusted,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == request.pid else { return }
        let matched = result.primary != nil || !result.extras.isEmpty
        preferences.lastProbe = (result.calls, result.elapsed * 1_000, matched)
        translations.fill(result.missing)
        switch request.trigger {
        case .sample, .translated:
            guard !busy, discovery.quiet(at: now) else { return }
            if !result.extras.isEmpty {
                pendingCues.removeAll()
                labels.show(nil, suggestions: result.extras, reason: .automatic)
            } else if case .sample = request.trigger {
                pendingCues = result.pendingFrames
                cueDeadline = now + 5
            }
        case .hover(let point):
            guard let actual = Pointer.location(), abs(actual.x - point.x) <= 5,
                  abs(actual.y - point.y) <= 5 else { return }
            retryPoint = result.primary == nil && !result.missing.isEmpty ? point : nil
            if !matched {
                if hoveredBox?.contains(actual) == true { return }
                if !menuIsOpen { labels.clear(keepClick: true) }
                return
            }
            if result.primary?.role == .menuItem { menuRetry?.cancel() }
            hoveredBox = result.primary?.frame
            labels.show(result.primary, suggestions: result.extras, reason: .hover)
        case .opened:
            guard menuIsOpen else { return }
            if matched {
                labels.show(result.primary, suggestions: result.extras, reason: .menu)
            }
        case .click:
            if matched {
                labels.show(result.primary, suggestions: result.extras, reason: .click)
            }
        case .selected:
            if let primary = result.primary {
                labels.show(primary, reason: .click)
            }
        }
    }
}
