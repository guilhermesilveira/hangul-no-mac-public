import Foundation
import CoreGraphics

public protocol ContextReading: AccessReading {
    func focusedWindow() -> Element?
    func menuBar() -> Element?
    func hit(_ point: CGPoint) -> Element?
    func owns(_ node: Element) -> Bool
    func shownMenu(_ node: Element) -> Element?
    func same(_ a: Element, _ b: Element) -> Bool
}

public extension ContextReading {
    func menuBar() -> Element? { nil }
}

private extension Role {
    var isSpecificGroup: Bool { self == .toolbar || self == .tabGroup || self == .radioGroup }
}

public enum Interaction<Node> {
    case sample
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
}

public extension Probe where Reader: ContextReading {
    /// A title found while sampling siblings may be offscreen or occluded.
    /// Check it against a real hit before passing a miss to either model.
    func visibleMisses(for trigger: Interaction<Node>, screen: CGRect, skipping count: Int = 0) -> [TranslationInput] {
        commands.missing.dropFirst(count).filter { input in
            guard let box = commands.pendingFrames[input] else { return false }
            let center = CGPoint(x: box.midX, y: box.midY)
            guard screen.contains(center) else { return false }
            switch trigger {
            case .click(let point), .hover(let point):
                if box.contains(point) { return true } // hit-tested by examine
            case .selected: return true
            case .translated: return false
            case .sample, .opened: break
            }
            guard !reader.exhausted, let hit = reader.hit(center) else { return false }
            let (node, role) = resolve(hit)
            guard role == input.role, let info = reader.attributes(node, role: role),
                  info.enabled, info.frame.contains(center) else { return false }
            let title = info.title ?? ""
            let label = title.isEmpty ? info.description ?? "" : title
            return Lexicon.key(label) == Lexicon.key(input.label)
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
        // Reserve the remaining AX calls for validating actual window labels
        // before spending any on the optional menu-bar fallback.
        let checked = commands.missing.count
        result.missing = visibleMisses(for: trigger, screen: screen)
        if case .sample = trigger, !menusOnly, result.extras.isEmpty, !reader.exhausted {
            result.extras = sampleMenuBar(screen: screen, previous: previous, quantity: limit, using: &generator)
            result.missing += visibleMisses(for: trigger, screen: screen, skipping: checked)
        }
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
        case .sample:
            if !menusOnly {
                result.extras = sampleWindow(screen: screen, previous: previous, quantity: limit, using: &generator)
            }
            return result
        case .translated(let box, let input):
            // The worker may have finished after a click, a layout change
            // or a new window. Reacquire and verify exactly the old control.
            let point = CGPoint(x: box.midX, y: box.midY)
            guard !menusOnly, screen.contains(point), let hit = reader.hit(point) else { return result }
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

    /// One random slice of the focused window, plus at most one shallow
    /// group. No document traversal. Window and group titles are never read.
    private func sampleWindow<R: RandomNumberGenerator>(
        screen: CGRect, previous: Set<Int>, quantity: Int, using generator: inout R
    ) -> [Neighbor<Node>] {
        guard !reader.exhausted, let window = reader.focusedWindow(), reader.owns(window),
              [.window, .sheet].contains(reader.role(window)) else { return [] }
        func slice(_ group: Node, cap: Int, using generator: inout R) -> [Node] {
            guard !reader.exhausted else { return [] }
            let count = reader.count(group)
            guard count > 0 else { return [] }
            // Leave at least five of the 30 reads for checking the center
            // of a control, including the case where we hit its child icon.
            let limit = min(count, cap, 10 - 2 * quantity)
            let start = Int.random(in: 0...(count - limit), using: &generator)
            return reader.slice(group, start: start, limit: limit).prefix(limit).shuffled(using: &generator)
        }
        var controls: [(node: Node, role: Role, group: Node)] = []
        var groups: [(Node, Role)] = []
        for child in slice(window, cap: 7, using: &generator) {
            guard !reader.exhausted else { return [] }
            let kind = reader.role(child)
            if kind.isControl && !kind.isMenuControl { controls.append((child, kind, window)) }
            if kind.isGroup { groups.append((child, kind)) }
        }
        // Favor toolbars and tab groups while still giving other visible
        // groups a chance on later samples of the same window.
        let preferred = groups.first(where: { $0.1.isSpecificGroup })
        let choice = Int.random(in: 0..<3, using: &generator) == 0 ? groups.first : preferred ?? groups.first
        if let (group, _) = choice {
            for child in slice(group, cap: 6, using: &generator) {
                guard !reader.exhausted else { return [] }
                let kind = reader.role(child)
                if kind.isControl && !kind.isMenuControl { controls.append((child, kind, group)) }
            }
        }
        return pick(controls.shuffled(using: &generator), screen: screen, previous: previous, quantity: quantity)
    }

    /// Terminals and document-only windows often have no eligible button.
    /// Try their visible menu headings without opening any menu.
    private func sampleMenuBar<R: RandomNumberGenerator>(
        screen: CGRect, previous: Set<Int>, quantity: Int, using generator: inout R
    ) -> [Neighbor<Node>] {
        guard let bar = reader.menuBar(), reader.owns(bar) else { return [] }
        let count = reader.count(bar)
        guard count > 0 else { return [] }
        let n = min(count, 8)
        let offset = Int.random(in: 0...(count - n), using: &generator)
        var controls: [(Node, Role, Node)] = []
        for item in reader.slice(bar, start: offset, limit: n).prefix(n).shuffled(using: &generator) {
            guard !reader.exhausted else { break }
            if reader.role(item) == .menuBarItem { controls.append((item, .menuBarItem, bar)) }
        }
        return pick(controls, screen: screen, previous: previous, quantity: quantity)
    }

    /// Prefer a first encounter over a review. Still random among equal
    /// scores, and never repeat a member of the previous automatic round.
    private func pick(_ controls: [(Node, Role, Node)], screen: CGRect,
                      previous: Set<Int>, quantity: Int) -> [Neighbor<Node>] {
        var pool: [(element: Node, target: Target, group: Node, score: Int)] = []
        for (node, role, group) in controls.prefix(6) {
            guard !reader.exhausted else { break }
            guard let item = target(node, role: role), !previous.contains(item.id),
                  screen.contains(CGPoint(x: item.frame.midX, y: item.frame.midY)) else { continue }
            pool.append((node, item, group, progress?.score(item.id) ?? 0))
        }
        var result: [Neighbor<Node>] = []
        var used = Set<Int>()
        for (node, candidate, group, _) in pool.sorted(by: { $0.score < $1.score }) {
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
        return found.match == candidate.match && found.frame.insetBy(dx: -1, dy: -1).contains(point)
    }
}
