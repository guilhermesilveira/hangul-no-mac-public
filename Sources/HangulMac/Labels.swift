import AppKit
import HangulCore

/// One primary and up to three nonoverlapping suggestions. Credits are
/// committed only for panels that actually fit and completed a visible visit.
final class Labels {
    enum Reason { case hover, click, menu, automatic }
    private let preferences: Preferences
    private var visits: Visits
    private let front = LabelPanel(extra: false)
    private var panels: [LabelPanel] = []
    private var expire: DispatchWorkItem?
    private var hint: DispatchWorkItem?
    private var reason: Reason = .hover
    private var showingHint = false
    private var primaryFrame: CGRect?
    private(set) var primary: Target?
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

    func show(_ target: Target?, suggestions: [Suggestion] = [], reason: Reason) {
        expire?.cancel()
        let same = primary == target && self.reason == reason
        if !same {
            hint?.cancel()
            showingHint = false
        }
        self.reason = reason
        primary = target
        extras = Array(suggestions.filter { $0.target.id != target?.id }.prefix(preferences.suggestionCount))
        draw()
        guard primary != nil || !extras.isEmpty else { return }
        if !extras.isEmpty { previousIDs = Set(extras.map { $0.target.id }) }
        if reason == .automatic, !extras.isEmpty { previousAutomatic = previousIDs }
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
        let end = DispatchWorkItem { [weak self] in self?.clear() }
        expire = end
        DispatchQueue.main.asyncAfter(deadline: .now() + (reason == .automatic ? 4 : 2.8), execute: end)
    }

    private func draw() {
        primaryFrame = nil
        var visible: Set<Int> = []
        let targets = [primary].compactMap { $0 } + extras.map(\.target)
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        func otherControls(_ id: Int) -> [CGRect] {
            targets.compactMap { $0.id == id ? nil : Geometry.flip($0.frame, primaryTop: top) }
        }
        if let primary {
            primaryFrame = front.present(primary, stage: visits.book.stage(primary.id),
                                         reveal: showingHint, detached: reason == .click,
                                         inline: preferences.inline, avoiding: otherControls(primary.id))
            if primaryFrame != nil {
                visible.insert(primary.id)
                preferences.remember(primary.match, primary: true)
            }
        } else { front.hide() }
        var occupied = [primaryFrame].compactMap { $0 }
        var shown: [Suggestion] = []
        while panels.count < extras.count { panels.append(LabelPanel(extra: true)) }
        for (i, panel) in panels.enumerated() {
            guard i < extras.count else { panel.hide(); continue }
            let suggestion = extras[i], target = suggestion.target
            guard let frame = panel.present(target, stage: visits.book.stage(target.id),
                                            reveal: false, detached: false, inline: preferences.inline,
                                            avoiding: occupied + otherControls(target.id)) else { continue }
            occupied.append(frame)
            preferences.remember(target.match, primary: visible.isEmpty)
            visible.insert(target.id)
            shown.append(suggestion)
        }
        extras = shown
        if visits.display(visible, now: now) { preferences.save(visits.book) }
    }

    func leave(_ point: CGPoint) {
        guard reason == .hover, let primary, !primary.frame.contains(point) else { return }
        self.primary = nil
        hint?.cancel()
        draw()
    }

    func clear(keepClick: Bool = false) {
        hint?.cancel()
        extras.removeAll()
        if !keepClick || reason != .click {
            expire?.cancel()
            primary = nil
            showingHint = false
            front.hide()
        }
        draw()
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
