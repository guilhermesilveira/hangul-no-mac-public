import Foundation
import Testing
@testable import HangulCore

private func archive(badOffset: String? = nil, symlink: Bool = false) throws -> Data {
    func source(_ label: String, variable: String) -> Data {
        Data("var \(variable)=`\(label)`,all={a00152beb1dfb9b0:\(variable),\"882244668800aaff\":`\(label)`};export{\(variable) as a00152beb1dfb9b0};".utf8)
    }
    let en = source("Join Sheets", variable: "a")
    let pt = source("Unir planilhas", variable: "q")
    let ko = source("시트 합치기", variable: "ne")
    var korean: [String: Any] = ["offset": badOffset ?? String(en.count + pt.count), "size": ko.count]
    if symlink { korean["link"] = "outside" }
    var tree: [String: Any] = [
        "en-sample.js": ["offset": "0", "size": en.count],
        "pt-BR-sample.js": ["offset": String(en.count), "size": pt.count],
        "ko-sample.js": korean,
        "app.js": ["offset": String(en.count + pt.count + ko.count), "size": 200_000_000]
    ]
    for part in ["assets", "client", "dist", "server", "apps"] { tree = [part: ["files": tree]] }
    let json = try JSONSerialization.data(withJSONObject: ["files": tree])
    let count = (json.count + 3) / 4 * 4
    var data = Data()
    for n in [4, count + 8, count + 4, json.count] {
        withUnsafeBytes(of: UInt32(n).littleEndian) { data.append(contentsOf: $0) }
    }
    data.append(json)
    data.append(Data(repeating: 0, count: count - json.count))
    data.append(en)
    data.append(pt)
    data.append(ko)
    return data
}

@Test func onlyThreeT3CatalogRangesAreReadAndPairedByStableKey() throws {
    let data = try archive()
    var reads = [Range<Int>]()
    let result = T3Catalog.read(length: data.count + 200_000_000, cancelled: { false }) { start, size in
        let region = start..<(start + size)
        reads.append(region)
        guard region.upperBound <= data.count else { Issue.record("read unrelated script"); return nil }
        return data.subdata(in: region)
    }
    let catalogs = try #require(result)
    #expect(reads.count == 5 && reads.map(\.count).reduce(0, +) <= data.count)
    for id in ["a00152beb1dfb9b0", "882244668800aaff"] {
        #expect(catalogs.english?[id] == "Join Sheets")
        #expect(catalogs.portuguese?[id] == "Unir planilhas")
        #expect(catalogs.korean?[id] == "시트 합치기")
    }
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let app = dir.appendingPathComponent("Notebook.app")
    let contents = app.appendingPathComponent("Contents")
    let resources = contents.appendingPathComponent("Resources")
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    let name = resources.appendingPathComponent("app.asar")
    try data.write(to: name)
    func read(_ id: String) throws -> LanguagePack {
        let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id],
                                                       format: .binary, options: 0)
        try info.write(to: contents.appendingPathComponent("Info.plist"))
        return LanguagePack.application(at: app)
    }
    #expect(try read("other.electron.app").count == 0)
    let pack = try read(T3Catalog.bundleID)
    let commands = Commands(application: pack)
    #expect(commands.lookup("Join Sheets", role: .button)?.word.korean == "시트 합치기")
    #expect(commands.lookup("Unir planilhas", role: .button)?.origin == .application)
    let outside = dir.appendingPathComponent("elsewhere")
    try FileManager.default.moveItem(at: name, to: outside)
    try FileManager.default.createSymbolicLink(at: name, withDestinationURL: outside)
    #expect(try read(T3Catalog.bundleID).count == 0)
}

@Test func malformedOrDynamicT3CatalogEntriesAreSkipped() throws {
    let text = #"var x=`Select`,q={a000000000000000:x,"1000000000000000":`Name $1`,b000000000000000:[`Plural`],c000000000000000:`Test\nTitle`,d000000000000000:fn(`Text`)};export{x as a000000000000000};"#
    let safe = T3Catalog.parse(Data(text.utf8))
    #expect(safe == ["a000000000000000": "Select"])
    #expect(T3Catalog.parse(Data(text.utf8), cancelled: { true }) == nil)
    #expect(T3Catalog.parse(Data([0x80, 0x81])) == nil)
    #expect(T3Catalog.parse(Data(repeating: 64, count: T3Catalog.maxPart + 1)) == nil)
    func parse(_ data: Data) -> T3Catalog.Catalogs? {
        T3Catalog.read(length: data.count, cancelled: { false }) { offset, count in
            guard offset >= 0, count <= data.count - offset else {
                Issue.record("out of bounds access"); return nil
            }
            return data.subdata(in: offset..<(offset + count))
        }
    }
    for offset in ["-1", "9223372036854775807", "not-a-number"] {
        #expect(try parse(archive(badOffset: offset))?.korean == nil)
    }
    #expect(try parse(archive(symlink: true))?.korean == nil)
    let bytes = try archive()
    for cut in [0, 5, 15, 17, bytes.count / 3] { #expect(parse(bytes.prefix(cut)) == nil) }
    for position in [0, 4, 8, 12] {
        var tampered = bytes
        tampered[position] ^= 0xff
        #expect(parse(tampered) == nil)
    }
    let cancelled = T3Catalog.read(length: bytes.count, cancelled: { true }) { offset, size in
        #expect(offset == 0 && size == 16)
        return bytes.subdata(in: offset..<(offset + size))
    }
    #expect(cancelled == nil)
}
