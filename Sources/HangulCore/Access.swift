import Foundation
import CoreGraphics

public enum Role: String, Sendable {
    case menuBarItem = "AXMenuBarItem", menuItem = "AXMenuItem", menu = "AXMenu"
    case button = "AXButton", checkbox = "AXCheckBox", radio = "AXRadioButton"
    case popup = "AXPopUpButton", menuButton = "AXMenuButton", tab = "AXTab", toggle = "AXSwitch"
    case toolbar = "AXToolbar", group = "AXGroup", radioGroup = "AXRadioGroup", tabGroup = "AXTabGroup"
    case window = "AXWindow", sheet = "AXSheet", splitGroup = "AXSplitGroup"
    case scrollArea = "AXScrollArea", layoutArea = "AXLayoutArea", layoutItem = "AXLayoutItem"
    case webArea = "AXWebArea", disclosure = "AXDisclosureTriangle", toggleButton = "AXToggleButton"
    case image = "AXImage", staticText = "AXStaticText"
    case other

    public var isMenuControl: Bool { self == .menuItem || self == .menuBarItem }

    public var isGroup: Bool {
        switch self {
        case .toolbar, .group, .radioGroup, .tabGroup, .sheet, .splitGroup: return true
        default: return false
        }
    }

    public var isControl: Bool {
        switch self {
        case .menuItem, .menuBarItem, .button, .checkbox, .radio, .popup, .menuButton, .tab, .toggle,
             .toggleButton, .disclosure:
            return true
        default: return false
        }
    }
}

public struct Attributes {
    public let title: String?
    public let description: String?
    public let identifier: String?
    public let help: String?
    public let subrole: String?
    public let hasShortcut: Bool
    public let frame: CGRect
    public let enabled: Bool

    public init(title: String?, description: String?, frame: CGRect, enabled: Bool,
                identifier: String? = nil, hasShortcut: Bool = false, help: String? = nil, subrole: String? = nil) {
        self.title = title
        self.description = description
        self.identifier = identifier
        self.help = help
        self.subrole = subrole
        self.hasShortcut = hasShortcut
        self.frame = frame
        self.enabled = enabled
    }

    // Prefer names supplied by the app. Only use help text as an exact
    // dictionary key for an otherwise unnamed control. Never read AXValue.
    var label: String {
        if let title, !title.isEmpty { return title }
        if let description, !description.isEmpty { return description }
        return help ?? ""
    }

    var windowButton: String? {
        switch subrole {
        case "AXCloseButton": return "Fechar janela"
        case "AXMinimizeButton": return "Minimizar"
        case "AXFullScreenButton": return "Tela cheia"
        case "AXZoomButton": return "Zoom"
        default: return nil
        }
    }
}

/// Only matched commands leave the inspection. No AX reference is retained here.
/// All coordinates use the AX origin at the top left of the primary display.
public struct Target: Equatable, Sendable {
    public let match: Match
    public let frame: CGRect
    public let role: Role
    public let hasExactTitle: Bool
    public let isWindowButton: Bool
    public var id: Int { match.word.id }

    public init?(role: Role, attributes: Attributes, commands: Commands = Commands(), toolbar: Bool = false) {
        let box = attributes.frame
        guard role.isControl, attributes.enabled, box.origin.x.isFinite, box.origin.y.isFinite,
              (8...1200).contains(box.width), (8...140).contains(box.height) else { return nil }
        let fromTitle = attributes.title?.isEmpty == false
        let windowButton = role == .button ? attributes.windowButton : nil
        // A custom title cannot be rescued by a generic AXDescription.
        guard let result = commands.lookup(windowButton ?? attributes.label,
                                           role: role, identifier: attributes.identifier, title: fromTitle,
                                           shortcut: attributes.hasShortcut, frame: box,
                                           allowModel: windowButton == nil && (fromTitle || attributes.description?.isEmpty == false),
                                           toolbar: toolbar)
        else { return nil }
        self.match = result
        self.frame = box
        self.role = role
        self.hasExactTitle = fromTitle && windowButton == nil
        self.isWindowButton = windowButton != nil
    }
}

/// Deliberately no way to read AXValue, selected text, window contents or
/// enumerate a tree. Implementations may return nil on timeouts.
public protocol AccessReading {
    associatedtype Element
    func role(_ element: Element) -> Role
    func parent(_ element: Element) -> Element?
    func attributes(_ element: Element, role: Role) -> Attributes?
    func count(_ container: Element) -> Int
    func slice(_ container: Element, start: Int, limit: Int) -> [Element]
    var exhausted: Bool { get }
    var remainingCalls: Int { get }
}

public extension AccessReading {
    var remainingCalls: Int { exhausted ? 0 : .max }
}

public struct Probe<Reader: AccessReading> {
    public static var menuLimit: Int { 24 }
    public static var controlLimit: Int { 10 }
    public static var candidateLimit: Int { 10 }

    public typealias Node = Reader.Element
    let reader: Reader
    let menusOnly: Bool
    let commands: Commands
    let progress: ProgressBook?
    let layout: WindowLayout
    let useHitHints: Bool

    public init(_ reader: Reader, menusOnly: Bool, commands: Commands = Commands(),
                progress: ProgressBook? = nil, layout: WindowLayout = .standard, useHitHints: Bool = true) {
        self.reader = reader
        self.menusOnly = menusOnly
        self.commands = commands
        self.progress = progress
        self.layout = layout
        self.useHitHints = useHitHints
    }

    public func target(_ node: Node, role: Role) -> Target? {
        guard role.isControl, !menusOnly || role.isMenuControl,
              let attributes = reader.attributes(node, role: role) else { return nil }
        if let result = Target(role: role, attributes: attributes, commands: commands) { return result }
        // "Avançar" can mean Next in a dialog. Only a confirmed browser
        // toolbar can break the tie in favor of Forward.
        guard role == .button, commands.navigationLabel(attributes.label) != nil,
              !reader.exhausted, let parent = reader.parent(node), reader.role(parent) == .toolbar
        else { return nil }
        return Target(role: role, attributes: attributes, commands: commands, toolbar: true)
    }

    /// A button may hit-test as its icon or label. Only its immediate parent
    /// can promote that decoration to a control. Never read the decoration.
    public func resolve(_ hit: Node) -> (Node, Role) {
        let kind = reader.role(hit)
        if (kind == .image || kind == .staticText), let parent = reader.parent(hit) {
            return (parent, reader.role(parent))
        }
        return (hit, kind)
    }

    /// One bounded slice, no recursion. Long lists can contribute entries near
    /// the end as well. No sampling from tables, documents or whole windows.
    public func extra<R: RandomNumberGenerator>(
        in group: Node, role: Role, excluding: Int?, previous: Int?,
        viewport: CGRect, using generator: inout R
    ) -> Target? {
        neighbors(in: group, role: role, excluding: Set([excluding].compactMap { $0 }),
                  previous: Set([previous].compactMap { $0 }), quantity: 1,
                  viewport: viewport, using: &generator, visible: { _ in true }).first
    }

    /// All the requested neighbors share one sample and the same AX budget.
    func neighbors<R: RandomNumberGenerator>(
        in group: Node, role: Role, excluding: Set<Int>, previous: Set<Int>, quantity: Int,
        viewport: CGRect, using generator: inout R, visible: (Target) -> Bool
    ) -> [Target] {
        let menu = role == .menu
        guard quantity > 0, menu || (role.isGroup && !menusOnly), !reader.exhausted else { return [] }
        let count = reader.count(group)
        guard count > 0 else { return [] }
        let limit = min(count, menu ? Self.menuLimit : Self.controlLimit)
        let offset = Int.random(in: 0...(count - limit), using: &generator)
        let sample = reader.slice(group, start: offset, limit: limit).prefix(limit)
        var used = excluding
        var selected = [Target](), fallback = [Target]()
        for child in sample.shuffled(using: &generator).prefix(Self.candidateLimit) {
            if reader.exhausted || selected.count >= quantity { break }
            let kind = reader.role(child)
            guard kind.isControl, (menu ? kind == .menuItem : !kind.isMenuControl),
                  let candidate = target(child, role: kind), !used.contains(candidate.id),
                  viewport.contains(CGPoint(x: candidate.frame.midX, y: candidate.frame.midY)),
                  visible(candidate) else { continue }
            used.insert(candidate.id)
            if previous.contains(candidate.id) { fallback.append(candidate) }
            else { selected.append(candidate) }
        }
        return selected + fallback.prefix(quantity - selected.count)
    }
}
