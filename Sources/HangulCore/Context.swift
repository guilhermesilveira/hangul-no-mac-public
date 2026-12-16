import Foundation
import CoreGraphics

public protocol ContextReading: AccessReading {
    func focusedWindow() -> Element?
    func bounds(_ window: Element) -> CGRect?
    func hit(_ point: CGPoint) -> Element?
    func owns(_ node: Element) -> Bool
    func shownMenu(_ node: Element) -> Element?
    func same(_ a: Element, _ b: Element) -> Bool
}

public extension ContextReading {
    func bounds(_ window: Element) -> CGRect? { nil }
}

private extension Role {
    var isSpecificGroup: Bool { self == .toolbar || self == .tabGroup || self == .radioGroup }
}

public enum Interaction<Node> {
    case sample
    case validate
    case menuCheck(CGPoint)
    case translated(CGRect, TranslationInput)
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
        if case .validate = self { return true }
        if case .menuCheck = self { return true }
        if case .translated = self { return true }
        return false
    }
}

public struct Neighbor<Node> {
    public let group: Node
    public let target: Target
}

public struct Resolution<Node> {
    public var primary: Target?
    public var extras: [Neighbor<Node>] = []
    public var extra: Neighbor<Node>? { extras.first }
    public var missing: [TranslationInput] = []
    public var window: CGRect?
    public var menuFrame: CGRect?
    public var menuVisible: Bool?
}

public extension Probe where Reader: ContextReading {
    /// A title found while sampling siblings may be offscreen or occluded.
    /// Check it against a real hit before passing a miss to either model.
    func visibleMisses(for trigger: Interaction<Node>, screen: CGRect) -> [TranslationInput] {
        commands.missing.filter { input in
            guard let box = commands.pendingFrames[input] else { return false }
            let center = CGPoint(x: box.midX, y: box.midY)
            guard screen.contains(center) else { return false }
            switch trigger {
            case .click(let point), .hover(let point):
                if box.contains(point) { return true } // hit-tested by examine
            case .selected: return true
            case .translated, .validate, .menuCheck: return false
            case .sample, .opened: break
            }
            guard !reader.exhausted, let hit = reader.hit(center) else { return false }
            let (node, role) = resolve(hit)
            guard role == input.role, let info = reader.attributes(node, role: role),
                  info.enabled, info.frame.contains(center) else { return false }
            return Lexicon.key(info.label) == Lexicon.key(input.label)
        }
    }

    /// Resolve the active control and a bounded set of visible neighbors. Both
    /// the macOS adapter and the in-memory tests use this exact path.
    func examine<R: RandomNumberGenerator>(
        _ trigger: Interaction<Node>, screen: CGRect, includeExtra: Bool,
        existing: [Neighbor<Node>], previous: Set<Int>, quantity: Int = 1, using generator: inout R
    ) -> Resolution<Node> {
        let limit = min(3, max(1, quantity))
        var result = resolveControls(trigger, screen: screen, includeExtra: includeExtra,
                                     existing: existing, previous: previous, limit: limit, using: &generator)
        result.missing = visibleMisses(for: trigger, screen: screen)
        return result
    }

    private func resolveControls<R: RandomNumberGenerator>(
        _ trigger: Interaction<Node>, screen: CGRect, includeExtra: Bool,
        existing: [Neighbor<Node>], previous: Set<Int>, limit: Int, using generator: inout R
    ) -> Resolution<Node> {
        var result = Resolution<Node>()
        var container: Node?
        var source: Node?
        var kind = Role.other
        var touch: CGPoint?
        var allowSuggestion = includeExtra

        switch trigger {
        case .menuCheck(let point):
            // A few applications expose menu rows but skip open/close
            // notifications. Only the role at the edge of one row is needed.
            if let hit = reader.hit(point) {
                let (_, role) = resolve(hit)
                result.menuVisible = role == .menuItem || role == .menu
            } else if !reader.exhausted {
                result.menuVisible = false
            }
            return result
        case .validate:
            if !menusOnly {
                result.extras = existing.prefix(limit).filter { item in
                    let box = item.target.frame
                    return !item.target.role.isMenuControl && screen.contains(CGPoint(x: box.midX, y: box.midY))
                        && isVisible(item.target)
                }
            }
            return result
        case .sample:
            if !menusOnly {
                result.extras = sampleWindow(screen: screen, previous: previous, quantity: limit,
                                             frame: &result.window, using: &generator)
            }
            return result
        case .translated(let box, let input):
            // The worker may have finished after a click, a layout change
            // or a new window. Reacquire and verify exactly the old control.
            let point = CGPoint(x: box.midX, y: box.midY)
            guard !menusOnly, !input.role.isMenuControl, screen.contains(point),
                  let hit = reader.hit(point) else { return result }
            let (node, role) = resolve(hit)
            guard role == input.role, let fresh = target(node, role: role),
                  fresh.match.label == input.label, !previous.contains(fresh.id),
                  fresh.frame.insetBy(dx: -1, dy: -1).contains(point),
                  fresh.match.origin == .intelligence || fresh.match.origin == .onDevice
            else { return result }
            result.extras = [Neighbor(group: node, target: fresh)]
            return result
        case .opened(let menu):
            guard reader.owns(menu), reader.role(menu) == .menu else { return result }
            container = menu
            // Keep a way to detect closing even when no row is translated
            // or the user has turned off the extra green suggestions.
            result.menuFrame = reader.bounds(menu)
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
            guard role == .menu || (!menusOnly && role.isGroup) else { return result }
            var used = Set([result.primary?.id].compactMap { $0 })
            for old in existing.prefix(limit) {
                if reader.same(group, old.group), !used.contains(old.target.id), isVisible(old.target) {
                    result.extras.append(old)
                    used.insert(old.target.id)
                }
            }
            let new = neighbors(in: group, role: role, excluding: used, previous: previous,
                                quantity: limit - result.extras.count, viewport: screen,
                                using: &generator, visible: { isVisible($0) })
            result.extras += new.map { Neighbor(group: group, target: $0) }
        }
        return result
    }

    /// A small set of AX hit tests can bypass many anonymous browser
    /// containers. An alternative walk follows only structural controls,
    /// never fields, lists, tables, documents, menu headings or page text.
    private func sampleWindow<R: RandomNumberGenerator>(
        screen: CGRect, previous: Set<Int>, quantity: Int, frame: inout CGRect?, using generator: inout R
    ) -> [Neighbor<Node>] {
        guard !reader.exhausted, let window = reader.focusedWindow(), reader.owns(window),
              [.window, .sheet].contains(reader.role(window)) else { return [] }
        frame = reader.bounds(window)
        var pool: [(node: Node, target: Target, group: Node)] = []
        var seen: [Node] = []
        func consider(_ node: Node, _ role: Role, _ group: Node, point: CGPoint? = nil) {
            guard role.isControl, !role.isMenuControl, !reader.exhausted,
                  seen.count < 6, !seen.contains(where: { reader.same($0, node) }) else { return }
            seen.append(node)
            guard let item = target(node, role: role), !previous.contains(item.id),
                  point.map({ item.frame.contains($0) }) ?? true else { return }
            let center = CGPoint(x: item.frame.midX, y: item.frame.midY)
            guard screen.contains(center), frame?.contains(center) ?? true else { return }
            pool.append((node, item, group))
        }
        if useHitHints, let frame {
            for point in layout.hints(in: frame, using: &generator) {
                guard !reader.exhausted else { break }
                guard screen.contains(point), let hit = reader.hit(point) else { continue }
                let (node, kind) = resolve(hit)
                consider(node, kind, window, point: point)
                if pool.filter({ !$0.target.isWindowButton }).count >= quantity { break }
            }
        }

        // Examine at most seven containers in total, with deeper steps
        // restricted to small child slices. Never request AXChildren in full.
        var stack: [(node: Node, depth: Int, web: Bool)] = [(window, 0, false)]
        var visited: [Node] = []
        func mayContinue() -> Bool {
            guard !reader.exhausted, seen.count < 6 else { return false }
            if pool.isEmpty && commands.missing.isEmpty { return reader.remainingCalls > 2 }
            return reader.remainingCalls > 5
        }
        while visited.count < 7 && mayContinue(),
              pool.filter({ !$0.target.isWindowButton }).count < quantity,
              let (node, depth, web) = stack.popLast() {
            guard !visited.contains(where: { reader.same($0, node) }) else { continue }
            visited.append(node)
            let count = reader.count(node)
            guard count > 0, !reader.exhausted else { continue }
            let cap = depth == 0 ? 7 : 6
            let limit = min(count, cap, 10 - 2 * quantity)
            let start = Int.random(in: 0...(count - limit), using: &generator)
            var children: [Node]
            if count > limit && layout != .standard && start > 0 {
                // Keep a leading toolbar or app sidebar in the sample even
                // when the rest of a long container is sampled farther down.
                let leading = min(2, start)
                children = reader.slice(node, start: 0, limit: leading)
                if !reader.exhausted {
                    children += reader.slice(node, start: start + leading, limit: limit - leading)
                }
            } else {
                children = reader.slice(node, start: start, limit: limit)
            }
            var groups: [(Node, Role)] = []
            for child in children.prefix(limit).shuffled(using: &generator) {
                guard mayContinue() else { break }
                let kind = reader.role(child)
                if kind.isControl && !kind.isMenuControl {
                    consider(child, kind, node)
                } else if depth < 6, kind.isGroup || kind == .layoutItem || kind == .layoutArea ||
                            kind == .scrollArea || (kind == .webArea && layout == .t3 && !web) {
                    groups.append((child, kind))
                }
            }
            // Search a toolbar ahead of decorative wrappers. Ordinary
            // groups get a new order on subsequent rounds.
            for (group, kind) in groups.sorted(by: { !$0.1.isSpecificGroup && $1.1.isSpecificGroup }) {
                stack.append((group, depth + 1, web || kind == .webArea))
            }
        }
        var result = [Neighbor<Node>]()
        var used = Set<Int>()
        func rank(_ item: Target) -> Int {
            (item.isWindowButton ? 10 : 0) + (progress?.score(item.id) ?? 0)
        }
        for (node, candidate, group) in pool.sorted(by: { rank($0.target) < rank($1.target) }) {
            guard result.count < quantity, !reader.exhausted else { break }
            guard !used.contains(candidate.id), isVisible(candidate, original: node) else { continue }
            used.insert(candidate.id)
            result.append(Neighbor(group: group, target: candidate))
        }
        return result
    }

    private func isVisible(_ candidate: Target, original: Node? = nil) -> Bool {
        let point = CGPoint(x: candidate.frame.midX, y: candidate.frame.midY)
        guard let hit = reader.hit(point) else { return false }
        if let original, reader.same(hit, original) { return true }
        let (node, role) = resolve(hit)
        guard role == candidate.role, let found = target(node, role: role) else { return false }
        return found.match == candidate.match && abs(found.frame.midX - point.x) <= 2
            && abs(found.frame.midY - point.y) <= 2
    }
}
