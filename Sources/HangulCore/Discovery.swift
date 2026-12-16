import Foundation

/// Monotonic, event-driven schedule. A switch gets a short layout settling
/// delay. Staying in the same app advances the clock even with a still mouse.
public struct Discovery {
    public static let intervals = [15, 30, 60, 120]
    public static let defaultSeconds = 30
    public static let switchDelay = 0.15
    public static let idleLimit: TimeInterval = 180
    public private(set) var due: TimeInterval?
    private var current: Int32?
    private var period: TimeInterval?
    private var onSwitch = false
    private var lastMotion: TimeInterval?
    private var retryUntil: TimeInterval = 0

    public init() {}

    public mutating func configure(pid: Int32?, onSwitch: Bool, seconds: Int?, now: TimeInterval) {
        let changed = current != pid
        let interval = seconds.map { TimeInterval(Self.intervals.contains($0) ? $0 : Self.defaultSeconds) }
        guard changed || self.onSwitch != onSwitch || period != interval else { return }
        current = pid
        self.onSwitch = onSwitch
        period = interval
        if changed { lastMotion = nil }
        let delay = (changed && onSwitch) ? Self.switchDelay : period
        schedule(pid == nil ? nil : delay.map { now + $0 })
    }

    private mutating func schedule(_ time: TimeInterval?) {
        due = time
        retryUntil = (time ?? 0) + 3.5
    }

    public mutating func activity(at now: TimeInterval) { lastMotion = now }

    /// A closed menu, changed window or discarded result should not leave the
    /// screen blank until the next interval. Collapse bursts into one request.
    public mutating func restore(at now: TimeInterval) {
        guard current != nil, period != nil || onSwitch else { return }
        let next = now + 0.35
        if due.map({ $0 > next }) ?? true { schedule(next) }
    }

    public mutating func suggestNow(at now: TimeInterval) {
        guard current != nil else { return }
        schedule(now + Self.switchDelay)
    }

    public func quiet(at now: TimeInterval) -> Bool {
        guard let lastMotion else { return true }
        return now - lastMotion >= 0.3
    }

    /// Busy windows get a brief grace period without a new AX query.
    /// No catch-up burst when a device wakes or the user returns.
    public mutating func take(at now: TimeInterval, busy: Bool, idleFor: TimeInterval) -> Bool {
        guard let due, now >= due else { return false }
        // Motion may defer a cue briefly. Moving the mouse continuously
        // must not skip an entire round when the AX worker is available.
        let blocked = busy || (!quiet(at: now) && now < retryUntil)
        if blocked && now < retryUntil && idleFor < Self.idleLimit {
            self.due = now + 0.35
            return false
        }
        schedule(period.map { now + $0 })
        return !blocked && idleFor < Self.idleLimit
    }
}
