import Foundation

public enum Stage: Int, CaseIterable, Sendable {
    case introduction, practice, korean
}

public struct ProgressBook: Sendable {
    // 0...4 exposures in the low bits. One extra bit records a recent hint.
    private static let hint: UInt8 = 8
    private var bytes: [UInt8]
    // One 64-bit expression ID and one score per discovery, independent of
    // how often it appears. Store neither app identities nor observed text.
    private var offsets: [Int: Int] = [:]
    public private(set) var discovered = Data()
    public var discoveryCount: Int { offsets.count }

    public init(saved: Data? = nil, discovered: Data? = nil) {
        let count = Lexicon.standard.words.count
        bytes = [UInt8](repeating: 0, count: count)
        for (i, byte) in (saved ?? Data()).prefix(count).enumerated() where Self.valid(byte) {
            bytes[i] = byte
        }
        guard let discovered, discovered.count.isMultiple(of: 9) else { return }
        for start in stride(from: discovered.startIndex, to: discovered.endIndex, by: 9) {
            let raw = discovered[start..<(start + 8)].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
            let value = discovered[start + 8]
            guard let id = Int(exactly: raw), id >= Word.dynamicStart, Self.valid(value) else { continue }
            put(value, for: id)
        }
    }

    private static func valid(_ byte: UInt8) -> Bool { byte <= 4 || byte == (4 | hint) }

    public var data: Data { Data(bytes) }

    private func value(_ id: Int) -> UInt8 {
        if bytes.indices.contains(id) { return bytes[id] }
        return offsets[id].map { discovered[$0] } ?? 0
    }

    private mutating func put(_ value: UInt8, for id: Int) {
        if bytes.indices.contains(id) {
            bytes[id] = value
        } else if let offset = offsets[id] {
            if discovered[offset] != value { discovered[offset] = value }
        } else if id >= Word.dynamicStart, value > 0 {
            withUnsafeBytes(of: UInt64(id).bigEndian) { discovered.append(contentsOf: $0) }
            offsets[id] = discovered.count
            discovered.append(value)
        }
    }

    public func score(_ id: Int) -> Int { Int(value(id) & 7) }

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
            put((value(id) & Self.hint == 0) ? (4 | Self.hint) : 2, for: id)
        } else {
            put(UInt8(min(score(id) + 1, 4)), for: id)
        }
    }

    public mutating func move(_ id: Int, to stage: Stage) {
        put(UInt8(stage.rawValue * 2), for: id)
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
