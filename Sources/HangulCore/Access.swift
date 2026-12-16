import Foundation
import CoreGraphics

public enum Role: String, Sendable {
    case menuBarItem = "AXMenuBarItem", menuItem = "AXMenuItem", menu = "AXMenu"
    case button = "AXButton", checkbox = "AXCheckBox", radio = "AXRadioButton"
    case popup = "AXPopUpButton", menuButton = "AXMenuButton", tab = "AXTab", toggle = "AXSwitch"
    case toolbar = "AXToolbar", group = "AXGroup", radioGroup = "AXRadioGroup", tabGroup = "AXTabGroup"
    case window = "AXWindow", sheet = "AXSheet", splitGroup = "AXSplitGroup"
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
        case .menuItem, .menuBarItem, .button, .checkbox, .radio, .popup, .menuButton, .tab, .toggle:
            return true
        default: return false
        }
    }
}

public struct Attributes {
    public let title: String?
    public let description: String?
    public let identifier: String?
    public let frame: CGRect
    public let enabled: Bool

    public init(title: String?, description: String?, frame: CGRect, enabled: Bool,
                identifier: String? = nil) {
        self.title = title
        self.description = description
        self.identifier = identifier
        self.frame = frame
        self.enabled = enabled
    }
}

/// A snapshot never contains an arbitrary app string or an AX reference.
/// All coordinates use the AX origin at the top left of the primary display.
public struct Target: Equatable, Sendable {
    public let match: Match
    public let frame: CGRect
    public let role: Role
    public let hasExactTitle: Bool
    public var id: Int { match.word.id }

    public init?(role: Role, attributes: Attributes, commands: Commands = Commands()) {
        let box = attributes.frame
        guard role.isControl, attributes.enabled, box.origin.x.isFinite, box.origin.y.isFinite,
              (8...1200).contains(box.width), (8...140).contains(box.height) else { return nil }
        let title = attributes.title ?? ""
        let fromTitle = !title.isEmpty
        // A custom title cannot be rescued by a generic AXDescription.
        guard let result = commands.lookup(fromTitle ? title : attributes.description ?? "",
                                           role: role, identifier: attributes.identifier)
        else { return nil }
        self.match = result
        self.frame = box
        self.role = role
        self.hasExactTitle = fromTitle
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
}

public struct Probe<Reader: AccessReading> {
    public static var menuLimit: Int { 24 }
    public static var controlLimit: Int { 10 }
    public static var candidateLimit: Int { 10 }

    public typealias Node = Reader.Element
    let reader: Reader
    let menusOnly: Bool
    let commands: Commands

    public init(_ reader: Reader, menusOnly: Bool, commands: Commands = Commands()) {
        self.reader = reader
        self.menusOnly = menusOnly
        self.commands = commands
    }

    public func target(_ node: Node, role: Role) -> Target? {
        guard role.isControl, !menusOnly || role.isMenuControl,
              let attributes = reader.attributes(node, role: role) else { return nil }
        return Target(role: role, attributes: attributes, commands: commands)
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
        let menu = role == .menu
        guard menu || (role.isGroup && !menusOnly), !reader.exhausted else { return nil }
        let count = reader.count(group)
        guard count > 0 else { return nil }
        let limit = min(count, menu ? Self.menuLimit : Self.controlLimit)
        let offset = Int.random(in: 0...(count - limit), using: &generator)
        let sample = reader.slice(group, start: offset, limit: limit).prefix(limit)
        var fallback: Target?
        for child in sample.shuffled(using: &generator).prefix(Self.candidateLimit) {
            if reader.exhausted { break }
            let kind = reader.role(child)
            guard kind.isControl, (menu ? kind == .menuItem : !kind.isMenuControl),
                  let candidate = target(child, role: kind), candidate.id != excluding,
                  viewport.contains(CGPoint(x: candidate.frame.midX, y: candidate.frame.midY))
            else { continue }
            if candidate.id != previous { return candidate }
            fallback = candidate
        }
        return fallback
    }
}
