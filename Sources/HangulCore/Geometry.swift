import Foundation
import CoreGraphics

public enum Geometry {
    /// A detached practice card is deliberately inset from every control.
    /// Try the far corner first and stay within the front window if it fits.
    public static func practice(size: CGSize, window: CGRect?, screen: CGRect,
                                pointer: CGPoint?, avoiding other: [CGRect]) -> CGRect? {
        let area = (window ?? screen).intersection(screen)
        let inset = area.insetBy(dx: 18, dy: 18)
        let safe = inset.width >= size.width && inset.height >= size.height ? inset : screen.insetBy(dx: 12, dy: 12)
        guard !area.isNull, safe.width >= size.width, safe.height >= size.height else { return nil }
        let top = max(safe.minY, safe.maxY - size.height - min(84, safe.height * 0.18))
        for y in [top, safe.minY] {
            for x in [safe.maxX - size.width, safe.minX] {
                let frame = CGRect(origin: CGPoint(x: x, y: y), size: size).integral
                guard screen.contains(frame),
                      !other.contains(where: { $0.insetBy(dx: -5, dy: -5).intersects(frame) }),
                      !(pointer.map { frame.insetBy(dx: -10, dy: -10).contains($0) } ?? false) else { continue }
                return frame
            }
        }
        return nil
    }

    // The primary display is screens[0], not necessarily NSScreen.main.
    public static func flip(_ frame: CGRect, primaryTop: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryTop - frame.maxY, width: frame.width, height: frame.height)
    }

    /// Place a click-through tag beside the control, never on a different
    /// display. Prefer the outside edge of a menu, then the other side.
    public static func adjacent(to box: CGRect, size: CGSize, screen: CGRect, menu: Bool,
                                avoiding occupied: [CGRect]) -> CGRect? {
        let safe = screen.insetBy(dx: 5, dy: 5)
        guard safe.width >= size.width, safe.height >= size.height, screen.intersects(box)
        else { return nil }
        let x = min(max(box.midX - size.width / 2, safe.minX), safe.maxX - size.width)
        let y = min(max(box.midY - size.height / 2, safe.minY), safe.maxY - size.height)
        let horizontal = [CGPoint(x: box.maxX + 6, y: y),
                          CGPoint(x: box.minX - size.width - 6, y: y)]
        let vertical = [CGPoint(x: x, y: box.minY - size.height - 6),
                        CGPoint(x: x, y: box.maxY + 6)]
        // A vertical fallback for a menu would obscure a different row. If
        // the neighboring rows collide, try nudging the second chip instead.
        var candidates = menu ? horizontal : vertical + horizontal
        for obstacle in occupied where menu {
            for p in horizontal {
                for y2 in [obstacle.minY - size.height - 5, obstacle.maxY + 5]
                    where abs(y2 - y) <= min(box.height * 0.7, 15) {
                    candidates.append(CGPoint(x: p.x, y: y2))
                }
            }
        }
        for p in candidates {
            let frame = CGRect(origin: p, size: size).integral
            if safe.contains(frame), !occupied.contains(where: { $0.insetBy(dx: -3, dy: -3).intersects(frame) }) {
                return frame
            }
        }
        return nil
    }

    /// Mask only the text region of a known menu command. Leave a checkmark
    /// gutter and shortcut area. Non-menu controls always use external tags.
    public static func labelRegion(for target: Target, box: CGRect, source: CGFloat,
                                   translation: CGFloat) -> CGRect? {
        guard target.hasExactTitle, target.match.mayCoverOriginal,
              (18...50).contains(box.height) else { return nil }
        switch target.role {
        case .menuBarItem:
            guard translation + 6 <= box.width, source + 28 >= box.width else { return nil }
            return box.insetBy(dx: 1, dy: 1).integral
        case .menuItem:
            let width = max(source + 24, translation + 12).rounded(.up)
            guard width + 18 + 52 <= box.width else { return nil }
            return CGRect(x: box.minX + 16, y: box.minY + 1, width: width, height: box.height - 2).integral
        default: return nil
        }
    }
}
