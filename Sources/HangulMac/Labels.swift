import AppKit
import HangulCore

/// A temporary interaction can take precedence over the current window,
/// but only a replacement, focus change or invalidation retires that window.
final class Labels {
    private let preferences: Preferences
    private var visits: Visits
    private var state = Presentation<AXUIElement>()
    private let front = LabelPanel(extra: false)
    private var panels: [LabelPanel] = []
    private var expire: DispatchWorkItem?
    private var hint: DispatchWorkItem?
    private var showingHint = false
    private var primaryFrame: CGRect?
    private var practiceFrame: CGRect?
    var primary: Target? { state.primary }
    var hasAutomatic: Bool { state.hasAutomatic }
    var anchors: [Suggestion] { state.automatic }
    var showingPractice: Bool { practiceFrame != nil }
    private(set) var extras: [Suggestion] = []
    private(set) var previousIDs: Set<Int> = []
    private(set) var previousAutomatic: Set<Int> = []
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(_ preferences: Preferences) {
        self.preferences = preferences
        self.visits = Visits(book: preferences.book)
    }

    func target(at point: CGPoint) -> Target? {
        if let primary, primaryFrame != nil, primary.frame.contains(point) { return primary }
        return extras.first(where: { $0.target.frame.contains(point) })?.target
    }

    func changedApp() {
        previousIDs.removeAll()
        previousAutomatic.removeAll()
    }

    func openMenu() {
        cancelInteraction()
        state.openMenu()
        draw()
    }

    func replaceWindow(_ suggestions: [Suggestion], practice: Match?, frame: CGRect?) {
        state.replaceWindow(suggestions, practice: practice, in: frame)
        draw()
    }

    func clearWindow() {
        guard state.hasAutomatic else { return }
        state.clearWindow()
        draw()
    }

    func show(_ target: Target?, suggestions: [Suggestion] = [], reason: CueReason) {
        let same = primary == target && state.reason == reason
        if !same {
            hint?.cancel()
            showingHint = false
        }
        state.show(target, suggestions: suggestions, reason: reason)
        draw()
        scheduleExpiry()
        if !same, reason != .click, let primary, visits.book.stage(primary.id) == .korean {
            let item = DispatchWorkItem { [weak self] in
                guard let self, self.primary == primary, let point = Pointer.location(),
                      primary.frame.contains(point) else { return }
                let wasCovered = self.front.coversOriginal
                self.showingHint = true
                self.draw()
                if wasCovered, self.primaryFrame != nil { self.visits.reveal(primary.id) }
            }
            hint = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: item)
        }
    }

    private func scheduleExpiry() {
        expire?.cancel()
        expire = nil
        guard let delay = state.expiry else { return }
        let end = DispatchWorkItem { [weak self] in self?.endInteraction() }
        expire = end
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: end)
    }

    private func draw() {
        primaryFrame = nil
        practiceFrame = nil
        var visible: Set<Int> = []
        let candidates = Array(state.suggestions.prefix(preferences.suggestionCount))
        let targets = [primary].compactMap { $0 } + candidates.map(\.target)
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        func otherControls(_ id: Int) -> [CGRect] {
            targets.compactMap { $0.id == id ? nil : Geometry.flip($0.frame, primaryTop: top) }
        }
        if let primary {
            primaryFrame = front.present(primary, stage: visits.book.stage(primary.id),
                                         reveal: showingHint, detached: state.reason == .click,
                                         inline: preferences.inline, avoiding: otherControls(primary.id))
            if primaryFrame != nil {
                visible.insert(primary.id)
                preferences.remember(primary.match, primary: true)
            }
        } else { front.hide() }
        var occupied = [primaryFrame].compactMap { $0 }
        var shown: [Suggestion] = []
        while panels.count < candidates.count { panels.append(LabelPanel(extra: true)) }
        for (i, panel) in panels.enumerated() {
            guard i < candidates.count else { panel.hide(); continue }
            let suggestion = candidates[i], target = suggestion.target
            guard let frame = panel.present(target, stage: visits.book.stage(target.id),
                                            reveal: false, detached: false, inline: preferences.inline,
                                            avoiding: occupied + otherControls(target.id)) else { continue }
            occupied.append(frame)
            preferences.remember(target.match, primary: visible.isEmpty)
            visible.insert(target.id)
            shown.append(suggestion)
        }
        extras = shown
        if !shown.isEmpty {
            previousIDs = Set(shown.map { $0.target.id })
            if state.isShowingWindow { previousAutomatic = previousIDs }
        } else if state.isShowingWindow, let practice = state.practice, primary?.id != practice.word.id,
                  state.automatic.isEmpty || primary == nil {
            if panels.isEmpty { panels.append(LabelPanel(extra: true)) }
            practiceFrame = panels[0].presentPractice(practice, window: state.window,
                                                      avoiding: occupied + otherControls(practice.word.id))
            if practiceFrame != nil {
                visible.insert(practice.word.id)
                preferences.remember(practice, primary: primaryFrame == nil)
                previousAutomatic = [practice.word.id]
            }
        }
        if visits.display(visible, now: now) { preferences.save(visits.book) }
    }

    func leave(_ point: CGPoint) {
        if state.reason == .hover, let primary, !primary.frame.contains(point) {
            hint?.cancel()
            showingHint = false
            state.leave()
            draw()
        } else if let practiceFrame, practiceFrame.insetBy(dx: -5, dy: -5).contains(NSEvent.mouseLocation) {
            // Move the card out of the pointer's way without starting a new visit.
            draw()
        }
    }

    private func cancelInteraction() {
        expire?.cancel()
        hint?.cancel()
        showingHint = false
    }

    func endInteraction(keepClick: Bool = false) {
        guard state.reason != nil, !(keepClick && state.reason == .click) else { return }
        cancelInteraction()
        state.endInteraction()
        draw()
    }

    func clear(keepClick: Bool = false) {
        cancelInteraction()
        state.clear(keepClick: keepClick)
        draw()
        scheduleExpiry()
    }

    func update(_ id: Int, stage: Stage) {
        clear()
        visits.move(id, to: stage)
        preferences.save(visits.book)
    }

    func reset() {
        clear()
        changedApp()
        visits = Visits()
        preferences.clearSession()
        preferences.save(visits.book)
    }
}
