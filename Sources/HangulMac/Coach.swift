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
    private var layout = WindowLayout.standard
    private var sampleTimer: Timer?
    private var validationTimer: Timer?
    private var idle = false
    private var retryPoint: CGPoint?
    private var pendingCues: [TranslationInput: CGRect] = [:]
    private var cueDeadline: TimeInterval = 0
    private var waitingMenu: AXUIElement?
    private var menuRetry: DispatchWorkItem?
    private var menuCheck: Timer?
    private var warmupRetry: DispatchWorkItem?
    private var retriedWindow = false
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
            if self.idle {
                self.idle = false
                self.restoreWindow()
            }
            self.retryPoint = nil
            if self.hoveredBox?.contains(point) == false { self.hoveredBox = nil }
            self.labels.leave(point)
        }
        mouse.onStop = { [weak self] point in self?.hover(point) }
        mouse.onClick = { [weak self] point in self?.click(point) }
        mouse.onInvalidate = { [weak self] in
            guard let self else { return }
            self.discovery.activity(at: self.now)
            if self.menuIsOpen {
                self.hide()
                self.restoreWindow()
            } else {
                self.bridge.invalidate()
                self.retryPoint = nil
                self.hoveredBox = nil
                self.pendingCues.removeAll()
                self.labels.endInteraction()
                if self.labels.hasAutomatic { self.checkAnchors(after: 0.35) }
                else { self.restoreWindow() }
            }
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
        listen(.default, NSApplication.didChangeScreenParametersNotification) {
            $0.hide()
            $0.restoreWindow()
        }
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
        else { refresh(); restoreWindow() }
    }

    func refresh() {
        let needsRestore = labels.hasAutomatic
        hide()
        idle = false
        let app = NSWorkspace.shared.frontmostApplication
        let excluded = ["com.apple.loginwindow", "com.apple.SecurityAgent", "com.apple.Passwords",
                        "com.apple.keychainaccess", "com.agilebits.onepassword", "com.1password.",
                        "com.bitwarden.", "com.lastpass.", "com.dashlane."]
        let name = app?.bundleIdentifier?.lowercased() ?? ""
        layout = WindowLayout(bundleID: name)
        let allowed = !asleep && !statusMenuIsOpen && preferences.trusted && !preferences.paused &&
            app?.processIdentifier != ProcessInfo.processInfo.processIdentifier &&
            !excluded.contains(where: { name.hasPrefix($0.lowercased()) })
        let pid = allowed ? app?.processIdentifier : nil
        let switched = pid != bridge.pid
        if switched { labels.changedApp() }
        bridge.watch(pid, layout: layout)
        translations.activate(pid, url: app?.bundleURL, context: AppContext(bundleID: name),
                              mode: preferences.translationMode)
        mouse.enable(pid != nil)
        discovery.configure(pid: preferences.menusOnly ? nil : pid, onSwitch: preferences.onSwitch,
                            seconds: preferences.discovery ? preferences.interval : nil, now: now)
        if needsRestore && !switched { discovery.restore(at: now) }
        armDiscovery()
    }

    func suggestNow() {
        guard !preferences.menusOnly, preferences.trusted, !preferences.paused else { return }
        discovery.suggestNow(at: now)
        armDiscovery()
    }

    private func restoreWindow() {
        discovery.restore(at: now)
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
        menuIsOpen || statusMenuIsOpen || preferences.menusOnly || asleep || !translations.ready || bridge.occupied
    }

    private func sampleWindow() {
        defer { armDiscovery() }
        let inactivity = Pointer.idleTime
        if inactivity >= Discovery.idleLimit { suspendSuggestions() }
        guard discovery.take(at: now, busy: busy, idleFor: inactivity) else { return }
        idle = false
        retriedWindow = false
        warmupRetry?.cancel()
        pendingCues.removeAll()
        request(.sample)
    }

    /// Chromium can expose the renderer after its native window. Give it
    /// one more chance without changing the card or moving the 30 s clock.
    private func retryAfterWarmup(previous: Set<Int>) {
        guard layout != .standard, !retriedWindow else { return }
        let retry = DispatchWorkItem { [weak self] in
            guard let self, !self.busy, !self.idle, self.labels.anchors.isEmpty else { return }
            self.retriedWindow = true
            // Spend the second budget entirely on structural controls.
            self.request(.sample, excluding: previous, useHitHints: false)
        }
        warmupRetry?.cancel()
        warmupRetry = retry
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85, execute: retry)
    }

    private func suspendSuggestions() {
        idle = true
        validationTimer?.invalidate()
        pendingCues.removeAll()
        labels.clearWindow()
    }

    /// Only verify already visible anchors. Never traverse a window here.
    /// This also handles sites and apps that do not post a layout notification.
    private func checkAnchors(after delay: TimeInterval = 4) {
        validationTimer?.invalidate()
        validationTimer = nil
        guard labels.hasAutomatic else { return }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self, self.labels.hasAutomatic else { return }
            if Pointer.idleTime >= Discovery.idleLimit {
                self.suspendSuggestions()
                return
            }
            if !self.busy, !self.labels.anchors.isEmpty { self.request(.validate) }
            self.checkAnchors()
        }
        timer.tolerance = delay / 10
        validationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func translationsReady(_ input: TranslationInput?) {
        let sources = translations.dictionaries
        preferences.lastPack = (sources.application.count, sources.system.count,
                                sources.bundled.count, sources.application.truncated)
        if input == nil, preferences.onSwitch, !labels.hasAutomatic, !menuIsOpen, !idle {
            // A slow initial catalog may outlast Discovery's short busy grace.
            restoreWindow()
        }
        if let input, let box = pendingCues.removeValue(forKey: input),
           now < cueDeadline, !busy {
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
        validationTimer?.invalidate()
        warmupRetry?.cancel()
        menuCheck?.invalidate()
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

    private func trackMenu(at point: CGPoint) {
        if !menuIsOpen {
            menuIsOpen = true
            validationTimer?.invalidate()
            warmupRetry?.cancel()
            pendingCues.removeAll()
            labels.openMenu()
            mouse.trackMenu()
        }
        menuCheck?.invalidate()
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] timer in
            guard let self, self.menuIsOpen else { timer.invalidate(); return }
            if !self.bridge.occupied { self.request(.menuCheck(point)) }
        }
        menuCheck = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func request(_ trigger: Trigger, excluding: Set<Int>? = nil, useHitHints: Bool = true) {
        guard let pid = bridge.pid, !statusMenuIsOpen, !preferences.paused, preferences.trusted,
              let screen = trigger.isSample ? Pointer.desktop : Pointer.screen(at: Pointer.location()) else { return }
        // On a cold start wait for the app's own choice of meaning. Never
        // delay the system click, nor replay a click against a changed UI.
        if !translations.ready {
            if case .hover(let point) = trigger { retryPoint = point }
            if case .opened(let menu) = trigger { waitingMenu = menu }
            return
        }
        let existing = trigger.isSample ? labels.anchors : labels.extras
        bridge.send(Inspection(pid: pid, trigger: trigger, screen: screen, menusOnly: preferences.menusOnly,
                               includeExtra: preferences.extra, existing: existing,
                               previous: excluding ?? (trigger.isSample ? labels.previousAutomatic : labels.previousIDs),
                               quantity: preferences.suggestionCount, layout: layout, showPractice: preferences.practice,
                               progress: preferences.book,
                               dictionaries: translations.dictionaries, useHitHints: useHitHints))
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
        if idle { idle = false; restoreWindow() }
        if labels.hasAutomatic { checkAnchors(after: 0.45) }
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
            warmupRetry?.cancel()
            menuCheck?.invalidate()
            validationTimer?.invalidate()
            labels.openMenu()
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
            restoreWindow()
        case kAXFocusedWindowChangedNotification:
            discovery.activity(at: now)
            hide(keepClick: true)
            restoreWindow()
        default:
            hide()
            restoreWindow()
        }
    }

    private func received(_ request: Inspection, _ result: Inspection.Result) {
        guard !statusMenuIsOpen, !preferences.paused, preferences.trusted,
              NSWorkspace.shared.frontmostApplication?.processIdentifier == request.pid else { return }
        let matched = result.primary != nil || !result.extras.isEmpty
        if case .menuCheck = request.trigger {
            if result.menuVisible == false, menuIsOpen {
                hide(keepClick: true)
                restoreWindow()
            }
            return
        }
        if case .validate = request.trigger {
            if result.extras.count != request.existing.count {
                labels.clearWindow()
                restoreWindow()
            }
            return
        }
        preferences.lastProbe = (result.calls, result.elapsed * 1_000, matched)
        translations.fill(result.missing)
        switch request.trigger {
        case .sample, .translated:
            guard !busy, !idle else { return }
            if case .translated = request.trigger {
                guard !result.extras.isEmpty, now < cueDeadline else { return }
                pendingCues.removeAll()
            } else {
                pendingCues = result.extras.isEmpty ? result.pendingFrames : [:]
                cueDeadline = now + 5
                if result.extras.isEmpty {
                    if retriedWindow { return }
                    if result.practice == nil, !labels.anchors.isEmpty {
                        // No alternative and practice is disabled. Keep the
                        // old label only if its original control is still there.
                        self.request(.validate)
                        return
                    }
                    retryAfterWarmup(previous: request.previous)
                }
            }
            labels.replaceWindow(result.extras, practice: result.practice, frame: result.window)
            let outcome: String
            if labels.showingPractice {
                outcome = result.extras.isEmpty ? "Cartão de prática · nenhum novo controle confirmado"
                    : "Cartão de prática · sem espaço junto ao controle"
            } else if !result.extras.isEmpty { outcome = "Controle encontrado na janela" }
            else { outcome = result.missing.isEmpty ? "Nenhum novo controle confirmado" : "Aguardando tradução local" }
            preferences.lastWindow = (result.calls, result.elapsed * 1_000, outcome)
            checkAnchors()
        case .validate, .menuCheck: break
        case .hover(let point):
            guard let actual = Pointer.location(), abs(actual.x - point.x) <= 5,
                  abs(actual.y - point.y) <= 5 else { return }
            retryPoint = result.primary == nil && !result.missing.isEmpty ? point : nil
            if !matched {
                if hoveredBox?.contains(actual) == true { return }
                if !menuIsOpen { labels.endInteraction(keepClick: true) }
                return
            }
            if result.primary?.role == .menuItem { menuRetry?.cancel() }
            if let point = result.menuPoint { trackMenu(at: point) }
            hoveredBox = result.primary?.frame
            labels.show(result.primary, suggestions: result.extras, reason: .hover)
        case .opened:
            guard menuIsOpen else { return }
            if let point = result.menuPoint { trackMenu(at: point) }
            if matched {
                labels.show(result.primary, suggestions: result.extras, reason: .menu)
            }
        case .click:
            if result.primary?.role == .menuBarItem, let point = result.menuPoint {
                trackMenu(at: point)
                labels.show(result.primary, suggestions: result.extras, reason: .menu)
            } else if matched {
                labels.show(result.primary, suggestions: result.extras, reason: .click)
            }
        case .selected:
            if let primary = result.primary {
                labels.show(primary, reason: .click)
            }
        }
    }
}
