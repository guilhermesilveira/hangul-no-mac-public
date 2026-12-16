import Foundation
import CoreGraphics

/// Coalesces continuous movement into one stop. All times are monotonic.
public struct Dwell {
    public static let delay: TimeInterval = 0.18
    private var origin: CGPoint?
    private var point: CGPoint?
    private var deadline: TimeInterval?

    public init() {}

    public mutating func move(to location: CGPoint, now: TimeInterval) {
        if let origin, abs(location.x - origin.x) <= 3, abs(location.y - origin.y) <= 3 {
            point = location
            return
        }
        origin = location
        point = location
        deadline = now + Self.delay
    }

    public var due: TimeInterval? { deadline }

    public mutating func take(now: TimeInterval) -> CGPoint? {
        guard let deadline, now >= deadline else { return nil }
        self.deadline = nil
        return point
    }
}
