import Foundation
import CoreGraphics

public protocol ContextReading: AccessReading {
    func hit(_ point: CGPoint) -> Element?
    func owns(_ node: Element) -> Bool
    func shownMenu(_ node: Element) -> Element?
    func same(_ a: Element, _ b: Element) -> Bool
}

private extension Role {
    var isSpecificGroup: Bool { self == .toolbar || self == .tabGroup || self == .radioGroup }
}

public enum Interaction<Node> {
    case hover(CGPoint)
    case click(CGPoint)
    case opened(Node)
    case selected(Node)

    public var isHover: Bool {
        if case .hover = self { return true }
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

    private func isVisible(_ candidate: Target) -> Bool {
        let point = CGPoint(x: candidate.frame.midX, y: candidate.frame.midY)
        guard let hit = reader.hit(point) else { return false }
        let (node, role) = resolve(hit)
        guard role == candidate.role, let found = target(node, role: role) else { return false }
        return found.id == candidate.id && found.frame.insetBy(dx: -1, dy: -1).contains(point)
    }
}
