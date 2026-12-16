import Foundation

/// One opportunity per activation or burst of user activity. A timer by
/// itself never earns another exposure on an unattended computer.
public struct Discovery {
    public static let interval: TimeInterval = 8
    private var lastActivity: TimeInterval?
    private var pending = false

    public init() {}

    public mutating func activity(at now: TimeInterval) {
        lastActivity = now
        pending = true
    }

    public func quiet(at now: TimeInterval) -> Bool {
        guard let lastActivity else { return false }
        return now - lastActivity >= 0.5
    }

    public mutating func take(at now: TimeInterval, busy: Bool) -> Bool {
        guard pending, !busy, quiet(at: now) else { return false }
        pending = false
        return true
    }
}
