import Foundation

/// Literal UTF-8 messages from a GNU gettext catalog. Keys include their
/// optional msgctxt prefix so equal English phrases cannot cross contexts.
enum Gettext {
    static func read(_ data: Data) -> [String: String]? {
        data.withUnsafeBytes { bytes -> [String: String]? in
            guard bytes.count >= 28 else { return nil }
            let magic = bytes.loadUnaligned(as: UInt32.self)
            guard magic == 0x950412de || magic == 0xde120495 else { return nil }
            func integer(_ index: Int) -> Int {
                let n = bytes.loadUnaligned(fromByteOffset: index, as: UInt32.self)
                return Int(magic == 0x950412de ? n : n.byteSwapped)
            }
            let count = integer(8), original = integer(12), localized = integer(16)
            guard integer(4) >> 16 == 0, count <= 16_384, original >= 28, localized >= 28,
                  max(original, localized) + 8 * count <= bytes.count else { return nil }
            func text(at index: Int) -> String? {
                let length = integer(index), offset = integer(index + 4)
                guard length > 0, length <= 160, offset + length < bytes.count,
                      bytes[offset + length] == 0 else { return nil }
                let value = bytes[offset..<(offset + length)]
                guard !value.contains(0) else { return nil } // plural list
                return String(bytes: value, encoding: .utf8)
            }
            var pairs = [String: String]()
            for i in 0..<count {
                if let key = text(at: original + i * 8), let value = text(at: localized + i * 8) {
                    pairs[key] = value
                }
            }
            return pairs
        }
    }
}
