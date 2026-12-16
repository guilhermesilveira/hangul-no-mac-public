import AppKit
import HangulCore

private final class Badge: NSView {
    var content = NSAttributedString()
    var isExtra = false
    var compact = false

    override func draw(_ dirtyRect: NSRect) {
        let r: CGFloat = compact ? 5 : 9
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: r, yRadius: r)
        let navy = NSColor(srgbRed: 0.065, green: 0.14, blue: 0.24, alpha: 1)
        let teal = NSColor(srgbRed: 0.03, green: 0.29, blue: 0.30, alpha: 1)
        (isExtra ? teal : navy).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.32).setStroke()
        path.lineWidth = 1
        path.stroke()
        let size = content.size()
        content.draw(at: NSPoint(x: floor((bounds.width - size.width) / 2),
                                 y: floor((bounds.height - size.height) / 2)))
    }
}

/// A reusable panel. No event handlers, animation timers, focus
/// changes, accessibility descendants or attempts to perform the host action.
final class LabelPanel: NSPanel {
    private let badge = Badge()
    var coversOriginal: Bool { isVisible && badge.compact }
    override var canBecomeMain: Bool { false }
    override var canBecomeKey: Bool { false }

    init(extra: Bool) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: true)
        badge.isExtra = extra
        badge.autoresizingMask = [.width, .height]
        badge.setAccessibilityElement(false)
        contentView = badge
        isReleasedWhenClosed = false
        backgroundColor = .clear
        isOpaque = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        worksWhenModal = true
        isMovable = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
        setAccessibilityElement(false)
    }

    private func lettering(_ match: Match, stage: Stage, compact: Bool,
                           reveal: Bool, detached: Bool) -> NSAttributedString {
        func piece(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSAttributedString {
            NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
            ])
        }
        let mint = NSColor(srgbRed: 0.62, green: 0.96, blue: 0.88, alpha: 1)
        let ko = piece(match.word.korean, size: compact ? 13 : 15, weight: .semibold, color: compact ? .white : mint)
        let pt = piece(match.label, size: 13, weight: .medium, color: .white)
        let divider = piece("   ·   ", size: 12, weight: .regular, color: .white.withAlphaComponent(0.66))
        let result = NSMutableAttributedString()
        if reveal || (stage == .introduction && detached) {
            result.append(pt)
            result.append(divider)
            result.append(ko)
        } else {
            result.append(ko)
            if stage == .practice {
                result.append(divider)
                result.append(pt)
            }
        }
        return result
    }

    /// Returns the actual frame shown, or nil if the chip doesn't fit safely.
    func present(_ target: Target, stage: Stage, reveal: Bool, detached: Bool,
                 inline: Bool, avoiding other: [CGRect]) -> CGRect? {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return hide() }
        let box = Geometry.flip(target.frame, primaryTop: primary.frame.maxY)
        guard let screen = screens.first(where: { $0.frame.contains(NSPoint(x: box.midX, y: box.midY)) })
        else { return hide() }
        if inline, !detached, !reveal, stage == .korean {
            let content = lettering(target.match, stage: stage, compact: true, reveal: false, detached: false)
            let width = (target.match.label as NSString).size(withAttributes: [.font: NSFont.menuFont(ofSize: 13)]).width
            if let region = Geometry.labelRegion(for: target, box: box, source: width,
                                                  translation: content.size().width),
               region.height >= content.size().height, screen.frame.contains(region),
               !other.contains(where: { $0.intersects(region) }) {
                return display(content, at: region, compact: true)
            }
        }
        // An icon can have a full AXTitle with no visible source text.
        let compactControl = !target.role.isMenuControl && box.width < 1.7 * box.height
        let content = lettering(target.match, stage: stage, compact: false, reveal: reveal,
                                detached: detached || !target.hasExactTitle || compactControl)
        let size = CGSize(width: ceil(content.size().width) + 22, height: ceil(content.size().height) + 10)
        // Prefer the outside edge for menu rows. For a menu header, stay
        // close to the top edge, alongside the list rather than over its rows.
        var anchor = box
        if target.role == .menuBarItem {
            anchor.origin.y = min(box.minY, screen.visibleFrame.maxY) - size.height
            anchor.size.height = size.height
            if box.minX - size.width - 6 > screen.frame.minX + 5 {
                anchor.size.width = screen.frame.maxX - anchor.minX
            } else {
                anchor.size.width = min(max(260, box.width), screen.frame.maxX - anchor.minX)
            }
        }
        guard let rect = Geometry.adjacent(to: anchor, size: size, screen: screen.frame,
                                           menu: target.role.isMenuControl, avoiding: other)
        else { return hide() }
        return display(content, at: rect, compact: false)
    }

    /// A separate bilingual card when no real control can be anchored.
    /// Its position never represents an Accessibility target.
    func presentPractice(_ match: Match, window: CGRect?, avoiding other: [CGRect]) -> CGRect? {
        let screens = NSScreen.screens
        guard let primary = screens.first else { return hide() }
        let area = window.map { Geometry.flip($0, primaryTop: primary.frame.maxY) }
        let pointer = NSEvent.mouseLocation
        func overlap(_ screen: NSScreen) -> CGFloat {
            guard let area else { return 0 }
            let shared = area.intersection(screen.visibleFrame)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        let screen = screens.filter { overlap($0) > 0 }.max { overlap($0) < overlap($1) } ??
            screens.first(where: { $0.frame.contains(pointer) }) ?? primary
        let text = NSMutableAttributedString(string: "Prática    ", attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.78)
        ])
        text.append(lettering(match, stage: .introduction, compact: false, reveal: true, detached: true))
        let size = CGSize(width: ceil(text.size().width) + 26, height: ceil(text.size().height) + 14)
        guard let rect = Geometry.practice(size: size, window: overlap(screen) > 0 ? area : nil,
                                          screen: screen.visibleFrame, pointer: pointer, avoiding: other)
        else { return hide() }
        return display(text, at: rect, compact: false)
    }

    private func display(_ content: NSAttributedString, at rect: CGRect, compact: Bool) -> CGRect {
        badge.content = content
        badge.compact = compact
        hasShadow = !compact
        setFrame(rect, display: false)
        badge.needsDisplay = true
        orderFrontRegardless()
        return rect
    }

    @discardableResult
    func hide() -> CGRect? {
        if isVisible { orderOut(nil) }
        return nil
    }
}
