import Foundation

/// The localized resources in Chromium and Electron frameworks are keyed by
/// numeric ID. v5 may store the same text once under several IDs, and those
/// aliases can differ across languages. Never align by row position.
enum ChromiumStrings {
    static func read(_ data: Data) -> [String: String]? {
        data.withUnsafeBytes { bytes -> [String: String]? in
            func u16(_ at: Int) -> Int {
                Int(UInt16(littleEndian: bytes.loadUnaligned(fromByteOffset: at, as: UInt16.self)))
            }
            func u32(_ at: Int) -> Int {
                Int(UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: at, as: UInt32.self)))
            }
            guard bytes.count >= 12, u32(0) == 5, bytes[4] == 1 || bytes[4] == 2 else { return nil }
            let encoding: String.Encoding = bytes[4] == 1 ? .utf8 : .utf16LittleEndian
            let rows = u16(8), aliases = u16(10)
            let aliasStart = 12 + (rows + 1) * 6
            let firstText = aliasStart + aliases * 4
            guard rows > 0, rows + aliases <= 32_768, firstText <= bytes.count,
                  u32(14) == firstText, u32(14 + rows * 6) == bytes.count else { return nil }

            var text: [String: String] = [:]
            var seen = Set<Int>()
            for i in 0..<rows {
                let p = 12 + 6 * i, id = u16(p)
                let start = u32(p + 2), end = u32(p + 8)
                guard seen.insert(id).inserted, start <= end, end <= bytes.count else { return nil }
                guard start < end, end - start <= 256,
                      let label = String(bytes: bytes[start..<end], encoding: encoding) else { continue }
                text[String(id)] = stripMnemonic(label)
            }
            for i in 0..<aliases {
                let p = aliasStart + i * 4, id = u16(p), row = u16(p + 2)
                guard row < rows, seen.insert(id).inserted else { return nil }
                text[String(id)] = text[String(u16(12 + row * 6))]
            }
            return text
        }
    }

    private static func stripMnemonic(_ label: String) -> String {
        guard label.contains("&") else { return label }
        var result = ""
        var index = label.startIndex
        while index < label.endIndex {
            let c = label[index]
            index = label.index(after: index)
            if c == "(", index < label.endIndex, label[index] == "&" {
                let key = label.index(after: index)
                if key < label.endIndex, label[key].isASCII, label[key].isLetter {
                    let end = label.index(after: key)
                    if end < label.endIndex, label[end] == ")" {
                        index = label.index(after: end)
                        continue
                    }
                }
            }
            if c == "&", index < label.endIndex {
                if label[index].isLetter { continue }
                if label[index] == "&" { index = label.index(after: index) }
            }
            result.append(c)
        }
        return result
    }
}
