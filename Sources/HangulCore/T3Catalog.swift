import Foundation

/// A narrow reader for the three localization tables in T3's local ASAR.
/// The directory is a Chromium pickle. Entries are byte ranges, never paths
/// to open. No script execution, extraction, JS engine or source maps.
enum T3Catalog {
    static let bundleID = "com.t3tools.t3code"
    static let maxPart = 2 * 1024 * 1024
    typealias Table = [String: String]
    typealias Object = [String: Any]

    struct Catalogs {
        var english: Table?
        var portuguese: Table?
        var korean: Table?
    }

    static func read(length: Int, cancelled: () -> Bool, bytes: (Int, Int) -> Data?) -> Catalogs? {
        guard length >= 16, let prefix = bytes(0, 16), prefix.count == 16 else { return nil }
        func word(_ offset: Int) -> Int {
            prefix.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self))) }
        }
        let header = word(4), json = word(12)
        guard word(0) == 4, word(8) + 4 == header, header == 8 + (json + 3) / 4 * 4,
              json > 0, json <= maxPart, 8 + header <= length, !cancelled(),
              let data = bytes(16, json), data.count == json,
              var folder = try? JSONSerialization.jsonObject(with: data) as? Object else { return nil }
        for name in ["apps", "server", "dist", "client", "assets"] {
            guard let files = folder["files"] as? Object, let child = files[name] as? Object else { return nil }
            folder = child
        }
        guard let files = folder["files"] as? Object, files.count <= 4096 else { return nil }
        let base = 8 + header
        func table(_ language: String) -> Table? {
            let prefix = language + "-"
            let keys = files.keys.filter { name in
                name.hasPrefix(prefix) && name.hasSuffix(".js") && name.utf8.count <= 80 &&
                    name.dropFirst(prefix.count).dropLast(3).allSatisfy {
                        $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-")
                    }
            }
            guard keys.count == 1, let item = files[keys[0]] as? Object,
                  item["link"] == nil, item["unpacked"] == nil,
                  let raw = item["offset"] as? String, let start = Int(raw),
                  let size = item["size"] as? Int, size > 0, size <= maxPart,
                  start >= 0, start <= length - base - size, !cancelled(),
                  let data = bytes(base + start, size), data.count == size else { return nil }
            return parse(data, cancelled: cancelled)
        }
        let korean = table("ko")
        let portuguese = table("pt-BR")
        let english = table("en")
        guard !cancelled(), english != nil || portuguese != nil else { return nil }
        return Catalogs(english: english, portuguese: portuguese, korean: korean)
    }

    // Only literal, unescaped strings and references to literal constants.
    // Skip arrays, parameters, template substitutions and expressions.
    private static let definitions = try! NSRegularExpression(
        pattern: #"(?:\bvar |,)([a-zA-Z_$][a-zA-Z_$0-9]{0,11})=`([^`\\$\r\n]{1,64})`(?=[,;])"#)
    private static let entries = try! NSRegularExpression(
        pattern: #"[{,]"?([0-9a-f]{16})"?:(?:`([^`\\$\r\n]{1,64})`|([a-zA-Z_$][a-zA-Z_$0-9]{0,11}))(?=[,}])"#)

    static func parse(_ data: Data, cancelled: () -> Bool = { false }) -> Table? {
        guard data.count <= maxPart, let text = NSString(data: data, encoding: String.Encoding.utf8.rawValue),
              text.hasPrefix("var "), text.contains(";export{") else { return nil }
        var variables = Table(), labels = Table()
        let range = NSRange(location: 0, length: text.length)
        withoutActuallyEscaping(cancelled) { cancelled in
            definitions.enumerateMatches(in: text as String, range: range) { m, _, stop in
                guard let m, variables.count < 8192, !cancelled() else { stop.pointee = true; return }
                variables[text.substring(with: m.range(at: 1))] = text.substring(with: m.range(at: 2))
            }
            entries.enumerateMatches(in: text as String, range: range) { m, _, stop in
                guard let m, labels.count < 16384, !cancelled() else { stop.pointee = true; return }
                let literal = m.range(at: 2)
                let value = literal.location == NSNotFound
                    ? variables[text.substring(with: m.range(at: 3))]
                    : text.substring(with: literal)
                if let value { labels[text.substring(with: m.range(at: 1))] = value }
            }
        }
        return labels.isEmpty || cancelled() ? nil : labels
    }
}
