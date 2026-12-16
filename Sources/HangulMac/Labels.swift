import AppKit
import HangulCore

/// Lives on the main thread. Only the primary and one suggestion may be
/// displayed. Credits are committed when a visible visit actually ends.
final class Labels {
    enum Reason { case hover, click, menu }
    private let preferences: Preferences
    private var visits: Visits
    private let front = LabelPanel(extra: false)
    private let bonus = LabelPanel(extra: true)
    private var expire: DispatchWorkItem?
    private var hint: DispatchWorkItem?
    private var reason: Reason = .hover
    private var showingHint = false
    private var primaryFrame: CGRect?
    private(set) var primary: Target?
    private(set) var extra: Suggestion?
    private(set) var previousID: Int?
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(_ preferences: Preferences) {
        self.preferences = preferences
        self.visits = Visits(book: preferences.book)
    }

    func target(at point: CGPoint) -> Target? {
        if let primary, primary.frame.contains(point) { return primary }
        if let other = extra?.target, other.frame.contains(point) { return other }
        return nil
    }

    func show(_ target: Target?, suggestion: Suggestion?, reason: Reason) {
        expire?.cancel()
        let same = primary == target && self.reason == reason
        if !same {
            hint?.cancel()
            showingHint = false
        }
        self.reason = reason
        primary = target
        extra = suggestion?.target.id == target?.id ? nil : suggestion
        draw()
        guard primary != nil || extra != nil else { return }
        if let id = extra?.target.id { previousID = id }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: end)
    }

    private func draw() {
        primaryFrame = nil
        var visible: Set<Int> = []
        if let primary {
            primaryFrame = front.present(primary, stage: visits.book.stage(primary.id),
                                         reveal: showingHint, detached: reason == .click,
                                         inline: preferences.inline, avoiding: nil)
            if primaryFrame != nil {
                visible.insert(primary.id)
                preferences.remember(primary.match, primary: true)
            }
        } else { front.hide() }
        if let extra {
            if bonus.present(extra.target, stage: visits.book.stage(extra.target.id),
                             reveal: false, detached: false, inline: preferences.inline,
                             avoiding: primaryFrame) != nil {
                visible.insert(extra.target.id)
                preferences.remember(extra.target.match, primary: primaryFrame == nil)
            }
        } else { bonus.hide() }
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
        extra = nil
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
        visits = Visits()
        preferences.clearSession()
        preferences.save(visits.book)
    }
}
