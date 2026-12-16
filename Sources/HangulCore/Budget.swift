import Foundation

/// One budget per pointer stop, click, menu event or sample. Check before each
/// remote attribute lookup. The last in-flight call has its own AX timeout.
public struct Budget {
    public static let maxCalls = 30
    public static let duration: TimeInterval = 0.080
    public static let messageTimeout: Float = 0.035
    public private(set) var calls = 0
    private let start: TimeInterval
    private var stopped = false

    public init(now: TimeInterval) { start = now }
    public func exhausted(at time: TimeInterval) -> Bool {
        stopped || calls >= Self.maxCalls || time - start >= Self.duration
    }
    public mutating func take(at time: TimeInterval) -> Bool {
        if exhausted(at: time) { return false }
        calls += 1
        return true
    }
    public mutating func stop() { stopped = true }
}
