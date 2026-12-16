import Foundation

/// Window suggestions and direct interactions have independent lifetimes.
/// A transient click must never erase the next automatic suggestion.
public enum CueReason { case menu, hover, click }

public struct Presentation<Node> {
    public private(set) var primary: Target?
    public private(set) var reason: CueReason?
    public private(set) var menuOpen = false
    public private(set) var window: CGRect?
    public private(set) var practice: Match?
    public private(set) var automatic: [Neighbor<Node>] = []
    private var temporary: [Neighbor<Node>] = []
    private var menuBase: (header: Target?, suggestions: [Neighbor<Node>])?

    public init() {}

    public var expiry: TimeInterval? {
        guard let reason, reason != .menu, !menuOpen else { return nil }
        return 2.8
    }

    public var hasAutomatic: Bool { practice != nil || !automatic.isEmpty }
    public var isShowingWindow: Bool {
        !menuOpen && reason != .menu && primary?.role.isMenuControl != true && temporary.isEmpty
    }

    public var suggestions: [Neighbor<Node>] {
        let list = isShowingWindow ? automatic : temporary
        return list.filter { $0.target.id != primary?.id }
    }

    public mutating func replaceWindow(_ items: [Neighbor<Node>], practice: Match?, in frame: CGRect?) {
        guard !menuOpen else { return }
        window = frame
        automatic = items.filter { !$0.target.role.isMenuControl }
        self.practice = practice
    }

    public mutating func openMenu() {
        clear()
        menuOpen = true
    }

    public mutating func show(_ target: Target?, suggestions: [Neighbor<Node>], reason: CueReason) {
        self.reason = reason
        primary = target
        temporary = suggestions.filter { $0.target.id != target?.id }
        if menuOpen, reason == .menu || target?.role == .menuBarItem {
            menuBase = (target, temporary)
        }
    }

    public mutating func leave() {
        guard reason == .hover else { return }
        if menuOpen, let menuBase {
            // Heading and original green rows stay available when the
            // pointer leaves a translated item for a separator or gap.
            primary = menuBase.header
            temporary = menuBase.suggestions
            reason = .menu
        } else if menuOpen {
            primary = nil
        } else {
            endInteraction()
        }
    }

    public mutating func endInteraction(keepClick: Bool = false) {
        temporary = []
        if keepClick && reason == .click { return }
        primary = nil
        reason = nil
    }

    public mutating func clearWindow() {
        automatic = []
        practice = nil
        window = nil
    }

    public mutating func clear(keepClick: Bool = false) {
        menuOpen = false
        menuBase = nil
        clearWindow()
        endInteraction(keepClick: keepClick)
    }
}
