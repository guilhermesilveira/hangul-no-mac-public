import ApplicationServices
import Foundation
import HangulCore

/// Created on the AX serial queue for a single probe. This adapter has no
/// writes, no actions and no reference to the clipboard, screen or AXValue text.
final class AXReader: ContextReading {
    typealias Element = AXUIElement
    private let system: AXUIElement
    private let pid: pid_t
    private var budget: Budget
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    var exhausted: Bool { budget.exhausted(at: now) }
    var remainingCalls: Int { max(0, Budget.maxCalls - budget.calls) }
    var calls: Int { budget.calls }

    init(system: AXUIElement, pid: pid_t) {
        self.system = system
        self.pid = pid
        self.budget = Budget(now: ProcessInfo.processInfo.systemUptime)
    }

    private func take() -> Bool {
        budget.take(at: ProcessInfo.processInfo.systemUptime)
    }

    private func ok(_ error: AXError) -> Bool {
        if error == .cannotComplete || error == .apiDisabled { budget.stop() }
        return error == .success
    }

    func same(_ a: Element, _ b: Element) -> Bool { CFEqual(a, b) }

    func owns(_ element: Element) -> Bool {
        var owner: pid_t = 0
        return AXUIElementGetPid(element, &owner) == .success && owner == pid
    }

    func hit(_ point: CGPoint) -> Element? {
        var node: Element?
        guard take(),
              ok(AXUIElementCopyElementAtPosition(system, Float(point.x), Float(point.y), &node)),
              let node, owns(node) else { return nil }
        return node
    }

    private func read(_ node: Element, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard take(), ok(AXUIElementCopyAttributeValue(node, attribute as CFString, &value))
        else { return nil }
        return value
    }

    func role(_ element: Element) -> Role {
        guard owns(element), let name = read(element, kAXRoleAttribute) as? String else { return .other }
        return Role(rawValue: name) ?? .other
    }

    func focusedWindow() -> Element? { appElement(kAXFocusedWindowAttribute) ?? appElement(kAXMainWindowAttribute) }

    func bounds(_ window: Element) -> CGRect? {
        var result: CFArray?
        let names = [kAXPositionAttribute, kAXSizeAttribute] as CFArray
        guard take(), ok(AXUIElementCopyMultipleAttributeValues(window, names, [], &result)),
              let pair = result as? [AnyObject], pair.count == 2 else { return nil }
        return rect(pair[0], pair[1])
    }

    private func rect(_ positionValue: AnyObject, _ sizeValue: AnyObject) -> CGRect? {
        guard CFGetTypeID(positionValue) == AXValueGetTypeID(),
              CFGetTypeID(sizeValue) == AXValueGetTypeID() else { return nil }
        var position = CGPoint.zero, size = CGSize.zero
        let p = positionValue as! AXValue, s = sizeValue as! AXValue
        guard AXValueGetType(p) == .cgPoint, AXValueGetType(s) == .cgSize,
              AXValueGetValue(p, .cgPoint, &position), AXValueGetValue(s, .cgSize, &size),
              position.x.isFinite, position.y.isFinite,
              size.width.isFinite, size.width > 0, size.height.isFinite, size.height > 0 else { return nil }
        return CGRect(origin: position, size: size)
    }

    private func appElement(_ key: String) -> Element? {
        let app = AXUIElementCreateApplication(pid)
        guard let value = read(app, key),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! Element)
    }

    func parent(_ element: Element) -> Element? {
        guard let value = read(element, kAXParentAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! Element)
    }

    func shownMenu(_ element: Element) -> Element? {
        guard let value = read(element, kAXShownMenuUIElementAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! Element)
    }

    func attributes(_ element: Element, role: Role) -> Attributes? {
        guard role.isControl, take() else { return nil }
        var names = [kAXTitleAttribute, kAXDescriptionAttribute, kAXPositionAttribute,
                     kAXSizeAttribute, kAXEnabledAttribute, kAXIdentifierAttribute,
                     kAXHelpAttribute, kAXSubroleAttribute]
        if role == .menuItem { names.append(kAXMenuItemCmdCharAttribute) }
        var result: CFArray?
        guard ok(AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &result)),
              let fields = result as? [AnyObject], fields.count == names.count,
              let frame = rect(fields[2], fields[3])
        else { return nil }
        let shortcut = fields.count == 9 ? (fields[8] as? String) : nil
        return Attributes(title: fields[0] as? String, description: fields[1] as? String,
                          frame: frame,
                          enabled: (fields[4] as? NSNumber)?.boolValue ?? true,
                          identifier: fields[5] as? String,
                          hasShortcut: shortcut?.count == 1 && shortcut?.first?.isLetter == true,
                          help: fields[6] as? String, subrole: fields[7] as? String)
    }

    func count(_ container: Element) -> Int {
        var total = 0
        guard take(), ok(AXUIElementGetAttributeValueCount(container, kAXChildrenAttribute as CFString, &total))
        else { return 0 }
        return total
    }

    func slice(_ container: Element, start: Int, limit: Int) -> [Element] {
        guard limit > 0, limit <= Probe<AXReader>.menuLimit, take() else { return [] }
        var values: CFArray?
        guard ok(AXUIElementCopyAttributeValues(container, kAXChildrenAttribute as CFString, start, limit, &values))
        else { return [] }
        return (values as? [AXUIElement]) ?? []
    }
}
