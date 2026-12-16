import Foundation
import CoreGraphics

public protocol ContextReading: AccessReading {
    func focusedWindow() -> Element?
    func hit(_ point: CGPoint) -> Element?
    func owns(_ node: Element) -> Bool
    func shownMenu(_ node: Element) -> Element?
    func same(_ a: Element, _ b: Element) -> Bool
}

private extension Role {
    var isSpecificGroup: Bool { self == .toolbar || self == .tabGroup || self == .radioGroup }
}

public enum Interaction<Node> {
    case sample
    case hover(CGPoint)
    case click(CGPoint)
    case opened(Node)
    case selected(Node)

    public var isHover: Bool {
        if case .hover = self { return true }
        return false
    }

    public var isSample: Bool {
        if case .sample = self { return true }
        return false
    }
}

public struct Neighbor<Node> {
    public let group: Node
    public let target: Target
}

public struct Resolution<Node> {
    public var primary: Target?
    public var extra: Neighbor<Node>?
}

public extension Probe where Reader: ContextReading {
    /// Resolve the active control and at most one visible neighbor. Both
    /// the macOS adapter and the in-memory tests use this exact path.
    func examine<R: RandomNumberGenerator>(
        _ trigger: Interaction<Node>, screen: CGRect, includeExtra: Bool,
        existing: Neighbor<Node>?, previous: Int?, using generator: inout R
    ) -> Resolution<Node> {
        var result = Resolution<Node>()
        var container: Node?
        var source: Node?
        var kind = Role.other
        var touch: CGPoint?
        var allowSuggestion = includeExtra

        switch trigger {
        case .sample:
            if !menusOnly {
                result.extra = sampleWindow(screen: screen, previous: previous, using: &generator)
            }
            return result
        case .opened(let menu):
            guard reader.owns(menu), reader.role(menu) == .menu else { return result }
            container = menu
            if let header = reader.parent(menu) {
                kind = reader.role(header)
                if kind.isMenuControl { source = header }
            }
        case .selected(let item):
            guard reader.owns(item) else { return result }
            allowSuggestion = false
            kind = reader.role(item)
            if kind.isMenuControl { source = item }
        case .hover(let point), .click(let point):
            touch = point
            if let hit = reader.hit(point) {
                let (node, role) = resolve(hit)
                kind = role
                if kind.isControl { source = node }
                if kind == .menu || (!menusOnly && kind.isSpecificGroup) { container = node }
            }
        }

        if let source {
            if let primary = target(source, role: kind),
               screen.contains(CGPoint(x: primary.frame.midX, y: primary.frame.midY)),
               touch.map({ primary.frame.insetBy(dx: -2, dy: -2).contains($0) }) ?? true {
                result.primary = primary
            }
            if allowSuggestion && container == nil {
                if kind == .menuBarItem {
                    container = reader.shownMenu(source)
                    // A few apps expose AXChildren instead of AXShownMenuUIElement.
                    if case .click = trigger, container == nil {
                        container = reader.slice(source, start: 0, limit: 1).first
                    }
                } else if kind == .menuItem || result.primary != nil {
                    container = reader.parent(source)
                } else if !menusOnly, let parent = reader.parent(source), reader.role(parent).isSpecificGroup {
                    // An unknown button in a toolbar can still have a familiar neighbor.
                    container = parent
                }
            }
        }

        if allowSuggestion, let group = container, !reader.exhausted {
            let role = reader.role(group)
            if (role == .menu || (!menusOnly && role.isGroup)),
               let existing, reader.same(group, existing.group),
               existing.target.id != result.primary?.id, isVisible(existing.target) {
                result.extra = existing
            } else if let target = self.extra(in: group, role: role, excluding: result.primary?.id,
                                              previous: previous, viewport: screen, using: &generator),
                      isVisible(target) {
                result.extra = Neighbor(group: group, target: target)
            }
        }
        return result
    }

    /// One random slice of the focused window, plus at most one shallow
    /// group. No document traversal. Window and group titles are never read.
    private func sampleWindow<R: RandomNumberGenerator>(
        screen: CGRect, previous: Int?, using generator: inout R
    ) -> Neighbor<Node>? {
        guard !reader.exhausted, let window = reader.focusedWindow(), reader.owns(window),
              [.window, .sheet].contains(reader.role(window)) else { return nil }
        func slice(_ group: Node, using generator: inout R) -> [Node] {
            guard !reader.exhausted else { return [] }
            let count = reader.count(group)
            guard count > 0 else { return [] }
            let limit = min(count, 8)
            let start = Int.random(in: 0...(count - limit), using: &generator)
            return reader.slice(group, start: start, limit: limit).prefix(limit).shuffled(using: &generator)
        }
        var controls: [(node: Node, role: Role, group: Node)] = []
        var groups: [(Node, Role)] = []
        for child in slice(window, using: &generator) {
            guard !reader.exhausted else { return nil }
            let kind = reader.role(child)
            if kind.isControl && !kind.isMenuControl { controls.append((child, kind, window)) }
            if kind.isGroup { groups.append((child, kind)) }
        }
        // Favor toolbars and tab groups while still giving other visible
        // groups a chance on later samples of the same window.
        let preferred = groups.first(where: { $0.1.isSpecificGroup })
        let choice = Int.random(in: 0..<3, using: &generator) == 0 ? groups.first : preferred ?? groups.first
        if let (group, _) = choice {
            for child in slice(group, using: &generator) {
                guard !reader.exhausted else { return nil }
                let kind = reader.role(child)
                if kind.isControl && !kind.isMenuControl { controls.append((child, kind, group)) }
            }
        }
        for item in controls.shuffled(using: &generator).prefix(6) {
            guard !reader.exhausted else { break }
            guard let candidate = target(item.node, role: item.role), candidate.id != previous,
                  screen.contains(CGPoint(x: candidate.frame.midX, y: candidate.frame.midY)),
                  isVisible(candidate) else { continue }
            return Neighbor(group: item.group, target: candidate)
        }
        return nil
    }

    private func isVisible(_ candidate: Target) -> Bool {
        let point = CGPoint(x: candidate.frame.midX, y: candidate.frame.midY)
        guard let hit = reader.hit(point) else { return false }
        let (node, role) = resolve(hit)
        guard role == candidate.role, let found = target(node, role: role) else { return false }
        return found.match == candidate.match && found.frame.insetBy(dx: -1, dy: -1).contains(point)
    }
}
