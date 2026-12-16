import Foundation

public enum Stage: Int, CaseIterable, Sendable {
    case introduction, practice, korean
}

public struct ProgressBook: Sendable {
    // 0...4 exposures in the low bits. One extra bit records a recent hint.
    private static let hint: UInt8 = 8
    private var bytes: [UInt8]

    public init(saved: Data? = nil) {
        let count = Lexicon.standard.words.count
        bytes = [UInt8](repeating: 0, count: count)
        guard let saved else { return }
        for (i, byte) in saved.prefix(count).enumerated() {
            if byte <= 4 || byte == (4 | Self.hint) { bytes[i] = byte }
        }
    }

    public var data: Data { Data(bytes) }

    public func score(_ id: Int) -> Int { Int(bytes[id] & 7) }

    public func stage(_ id: Int) -> Stage {
        switch score(id) {
        case 4: return .korean
        case 2...3: return .practice
        default: return .introduction
        }
    }

    public mutating func record(_ id: Int, revealed: Bool) {
        if revealed && stage(id) == .korean {
            // A single request is free. Two consecutive ones restore support.
            bytes[id] = (bytes[id] & Self.hint == 0) ? (4 | Self.hint) : 2
        } else {
            bytes[id] = UInt8(min(score(id) + 1, 4))
        }
    }

    public mutating func move(_ id: Int, to stage: Stage) {
        bytes[id] = UInt8(stage.rawValue * 2)
    }
}

/// A visit lasts as long as the same label stays on screen. Hover, menu
/// notification, random suggestion and click can all refer to the same visit.
public struct Visits: Sendable {
    public static let minimumDisplay: TimeInterval = 0.45
    public private(set) var book: ProgressBook
    private struct Visit: Sendable {
        let start: TimeInterval
        var revealed = false
    }
    private var visible: [Int: Visit] = [:]

    public init(book: ProgressBook = ProgressBook()) { self.book = book }

    public mutating func reveal(_ id: Int) {
        visible[id]?.revealed = true
    }

    @discardableResult
    public mutating func display(_ ids: Set<Int>, now: TimeInterval) -> Bool {
        var changed = false
        for (id, visit) in visible where !ids.contains(id) {
            if now - visit.start >= Self.minimumDisplay {
                book.record(id, revealed: visit.revealed)
                changed = true
            }
            visible[id] = nil
        }
        for id in ids where visible[id] == nil {
            visible[id] = Visit(start: now)
        }
        return changed
    }

    public mutating func move(_ id: Int, to stage: Stage) {
        visible[id] = nil
        book.move(id, to: stage)
    }
}
