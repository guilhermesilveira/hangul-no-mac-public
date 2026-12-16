import Foundation
import Testing
@testable import HangulCore

private final class Fixture {
    let root: URL
    var app: URL { root.appendingPathComponent("Fixture.app", isDirectory: true) }
    var resources: URL { app.appendingPathComponent("Contents/Resources", isDirectory: true) }
    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: root) }

    func write(_ bytes: Data, _ name: String, in folder: URL? = nil) throws {
        let url = (folder ?? resources).appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: url)
    }
    func plist(_ values: [String: Any], _ name: String) throws {
        try write(PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0), name)
    }
}

@Test func matchesSameKeyInSameTableAndUsesTheControlContext() throws {
    let files = try Fixture()
    try files.plist(["42.title": "Buscar", "onlyPT": "Avaliar Camadas"], "pt_BR.lproj/MainMenu.strings")
    try files.plist(["42.title": "찾기", "onlyKO": "내보내기"], "ko.lproj/MainMenu.strings")
    try files.plist(["pt-BR": ["42.title": "Buscar", "other": ["plural": "not a label"]],
                     "en": ["42.title": "Search"], "ko": ["42.title": "검색", "onlyPT": "닫기"]],
                    "Toolbar.loctable")
    let pack = LanguagePack.application(at: files.app)
    let commands = Commands(application: pack)
    let menu = try #require(commands.lookup("Buscar…", role: .menuItem))
    #expect(menu.origin == .application && menu.word.korean == "찾기")
    #expect(commands.lookup("Buscar", role: .button)?.word.korean == "검색")
    #expect(commands.lookup("Buscar", role: .menuItem, identifier: "42")?.word.korean == "찾기")
    #expect(commands.lookup("Buscar", role: .button, identifier: "42")?.word.korean == "검색")
    #expect(commands.lookup("Search", role: .checkbox)?.word.korean == "검색")
    #expect(commands.lookup("Avaliar Camadas", role: .menuItem) == nil)
    #expect(commands.missing.first?.label == "Avaliar Camadas")
    #expect(commands.lookup("Buscar", role: .staticText) == nil)
    #expect(pack.filesRead == 3)
}

@Test func ambiguousLiteralRequiresAnIdentifierAndCanOverrideTheBase() throws {
    let files = try Fixture()
    try files.plist(["en": ["filter.title": "Open", "action.title": "Open"],
                     "ko": ["filter.title": "열림", "action.title": "열기"]], "Localizable.loctable")
    let commands = Commands(application: LanguagePack.application(at: files.app))
    #expect(commands.lookup("Open", role: .button) == nil)
    #expect(commands.lookup("Open", role: .button, identifier: "unknown") == nil)
    #expect(commands.lookup("Open", role: .button, identifier: "filter")?.word.korean == "열림")
    let action = try #require(commands.lookup("Open", role: .button, identifier: "action.title"))
    #expect(action.word.id == 0 && action.origin == .application)
    #expect(commands.lookup("File", role: .menuBarItem)?.origin == .common)
    #expect(commands.missing.isEmpty)
}

@Test func literalKeysWorkWhenEnglishIsTheDevelopmentLanguage() throws {
    let files = try Fixture()
    try files.plist(["Merge Layers": "레이어 병합", "cmdMergeLayers": "레이어 병합",
                     "834.title": "뒤로", "ACTION": "액션", "Merge %@": "병합"],
                    "ko.lproj/Localizable.strings")
    let pack = LanguagePack.application(at: files.app)
    #expect(pack.count == 1)
    let commands = Commands(application: pack)
    #expect(commands.lookup("Merge Layers", role: .button)?.word.korean == "레이어 병합")
    #expect(commands.lookup("cmdMergeLayers", role: .button) == nil)
}

@Test func variableAndFreeTextNeverGetTranslatedEvenOnStandardButtons() throws {
    let files = try Fixture()
    let unsuitable = ["Nome %@", "Sort {selection}", "Pasta /Documents", "Ocultar ^0",
                      "Maria\nSilva", "Conferir relatório.pdf", "Abrir “João”", "mailto:user@example.org",
                      String(repeating: "x", count: 160)]
    let originals = Dictionary(uniqueKeysWithValues: unsuitable.enumerated().map { (String($0.offset), $0.element) })
    try files.plist(["pt": originals, "ko": ["0": "%@ 열기"]], "Labels.loctable")
    let pack = LanguagePack.application(at: files.app)
    #expect(pack.count == 0)
    let commands = Commands(application: pack)
    for label in unsuitable + ["Relatório de Maria", "Conta pessoal"] {
        #expect(commands.lookup(label, role: .button) == nil)
        #expect(commands.lookup(label, role: .menuItem) == nil)
    }
    #expect(commands.missing.isEmpty)
}

@Test func readsTextStringsAndOnlyTranslatesPackagedMisses() throws {
    let files = try Fixture()
    let english = "/* UI */\n\"layers\" = \"Merge Layers\";\n\"zoom\" = \"Zoom Layer\";\n"
    try files.write(try #require(english.data(using: .utf16)), "en.lproj/Controls.strings")
    try files.write(Data("\"layers\" = \"레이어 병합\";\n".utf8), "ko.lproj/Controls.strings")
    let pack = LanguagePack.application(at: files.app)
    let commands = Commands(application: pack)
    #expect(commands.lookup("Merge Layers", role: .button)?.word.korean == "레이어 병합")
    #expect(commands.lookup("zoom  layer...", role: .button) == nil)
    #expect(commands.lookup("My layer", role: .button) == nil)
    #expect(commands.lookup("Zoom Layer", role: .button) == nil)
    #expect(commands.missing.count == 1)
    let input = try #require(commands.missing.first)
    #expect(input.label == "Zoom Layer" && input.language == .en)
    let filled = Commands(application: pack, translated: [input: try #require(ModelAnswer("레이어 확대", origin: .onDevice))])
    #expect(filled.lookup("Zoom Layer", role: .button)?.origin == .onDevice)
    #expect(ModelAnswer("not Hangul", origin: .onDevice) == nil)
    #expect(Commands(system: pack).lookup("Merge Layers", role: .button)?.origin == .system)
}

@Test func loadIsBoundedCancellableAndCannotFollowFilesOutsideTheBundle() throws {
    let files = try Fixture()
    let list = ["en": ["one": "Export Grid"], "ko": ["one": "격자 내보내기"]]
    try files.plist(list, "nested/Extra.loctable")
    try files.plist(list, "InfoPlist.loctable")
    try files.write(Data(repeating: 0, count: 6 * 1024 * 1024 + 1), "TooBig.loctable")
    try files.write(Data([0, 10, 255, 0]), "Broken.loctable")
    try files.plist(list, "Localizable.loctable")
    let outside = files.root.appendingPathComponent("Outside.loctable")
    let link = files.resources.appendingPathComponent("Localizable.loctable")
    try FileManager.default.moveItem(at: link, to: outside)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
    let pack = LanguagePack.application(at: files.app)
    #expect(pack.count == 0 && pack.truncated)
    #expect(pack.bytesRead == 4)
    #expect(LanguagePack.application(at: files.app, cancelled: { true }).filesRead == 0)
    #expect(LanguagePack.application(at: files.root).count == 0)
}

@Test func moreThan256NewCommandsWorkWithoutPreconfiguration() throws {
    let files = try Fixture()
    var source = [String: String](), translations = [String: String]()
    for offset in 0..<600 {
        source[String(offset)] = "Ativar " + String(UnicodeScalar(0x4e00 + offset)!)
        translations[String(offset)] = "선택 " + String(UnicodeScalar(0xac00 + offset)!)
    }
    try files.plist(["pt": source, "ko": translations], "Actions.loctable")
    let pack = LanguagePack.application(at: files.app)
    #expect(pack.count == 600)
    let commands = Commands(application: pack)
    var ids = Set<Int>()
    for (key, label) in source {
        let match = try #require(commands.lookup(label, role: .toggle))
        #expect(match.word.korean == translations[key])
        #expect(match.word.isDiscovered)
        ids.insert(match.word.id)
    }
    #expect(ids.count == 600 && commands.missing.isEmpty)
}

private func dataPack(_ entries: [(UInt16, String)], aliases: [(UInt16, UInt16)] = []) -> Data {
    var bytes = Data()
    func append<T: FixedWidthInteger>(_ value: T) {
        withUnsafeBytes(of: value.littleEndian) { bytes.append(contentsOf: $0) }
    }
    append(UInt32(5))
    append(UInt32(1))
    append(UInt16(entries.count))
    append(UInt16(aliases.count))
    var offset = 12 + (entries.count + 1) * 6 + aliases.count * 4
    for (id, text) in entries {
        append(id)
        append(UInt32(offset))
        offset += text.utf8.count
    }
    append(UInt16(0))
    append(UInt32(offset))
    for (id, index) in aliases {
        append(id)
        append(index)
    }
    for (_, text) in entries { bytes.append(contentsOf: text.utf8) }
    return bytes
}

@Test func chromiumPairsIDsNotPositionsAndResolvesMnemonicAliases() throws {
    let files = try Fixture()
    let framework = files.app.appendingPathComponent("Contents/Frameworks/Electron Framework.framework/Resources")
    let pt = dataPack([(101, "&Transmitir…"), (305, "Mais &ferramentas")], aliases: [(400, 0)])
    let ko = dataPack([(305, "도구 더보기(&M)"), (400, "전송(&C)…")], aliases: [(101, 1)])
    try files.write(pt, "pt_BR.lproj/locale.pak", in: framework)
    try files.write(ko, "ko.lproj/locale.pak", in: framework)
    let pack = LanguagePack.application(at: files.app)
    #expect(pack.count == 2 && pack.filesRead == 2)
    let commands = Commands(application: pack)
    #expect(commands.lookup("Transmitir", role: .menuItem)?.word.korean == "전송")
    #expect(commands.lookup("Mais ferramentas", role: .button)?.word.korean == "도구 더보기")
}

@Test func unlocalizedValuesAndPakWithNoKoreanCanUseTheLocalModel() throws {
    let files = try Fixture()
    try files.plist(["en": ["a": "Import Styles", "b": "Join Sheets", "c": "Detach Layers"],
                     "ko": ["a": "Import Styles", "b": " ", "c": "%@ 레이어"]], "Controls.loctable")
    let framework = files.app.appendingPathComponent("Contents/Frameworks/Electron Framework.framework/Resources")
    try files.write(dataPack([(93, "Agrupar janelas")]), "pt_BR.lproj/locale.pak", in: framework)
    let commands = Commands(application: LanguagePack.application(at: files.app), mode: .translator)
    for title in ["Import Styles", "Join Sheets", "Detach Layers", "Agrupar janelas"] {
        #expect(commands.lookup(title, role: .button) == nil)
    }
    #expect(commands.missing.map(\.label) == ["Import Styles", "Join Sheets", "Agrupar janelas"])
    #expect(commands.missing.map(\.language) == [.en, .en, .pt])
}

@Test func malformedDataPacksFailClosed() {
    let valid = dataPack([(99, "Export a layer")])
    #expect(ChromiumStrings.read(valid)?["99"] == "Export a layer")
    for n in 0..<valid.count { #expect(ChromiumStrings.read(valid.prefix(n)) == nil) }
    for index in [0, 4, 8, 10, 14, 20] {
        var bytes = valid
        bytes[index] = .max
        #expect(ChromiumStrings.read(bytes) == nil)
    }
    #expect(ChromiumStrings.read(dataPack([(1, "First")], aliases: [(2, 99)])) == nil)
    #expect(ChromiumStrings.read(dataPack([(1, "First"), (1, "Second")])) == nil)
}

@Test func machineTranslationsAndConsequentialCommandsNeverCoverTheSource() throws {
    var pack = LanguagePack()
    pack.add("Delete Layer", language: .en, korean: "레이어 삭제", key: "delete", kind: .menu)
    pack.add("Split Layer", language: .en, korean: nil, key: "split", kind: .menu)
    let model = [TranslationInput(label: "Split Layer", language: .en, role: .menuItem):
                 try #require(ModelAnswer("레이어 분할", origin: .onDevice))]
    let resolver = Commands(application: pack, translated: model)
    let box = CGRect(x: 10, y: 10, width: 350, height: 25)
    for label in ["Delete Layer", "Split Layer"] {
        let info = Attributes(title: label, description: nil, frame: box, enabled: true)
        let target = try #require(Target(role: .menuItem, attributes: info, commands: resolver))
        #expect(Geometry.labelRegion(for: target, box: box, source: 80, translation: 48) == nil)
    }
}

@Test func gettextHandlesBothByteOrdersContextAndInvalidOffsets() throws {
    func mo(_ source: String, _ target: String, bigEndian: Bool) -> Data {
        let first = Data(source.utf8), last = Data(target.utf8)
        var bytes = Data()
        let words = [0x950412de, 0, 1, 28, 36, 0, 0, first.count, 44, last.count, 45 + first.count]
        for n in words {
            let value = bigEndian ? UInt32(n).bigEndian : UInt32(n).littleEndian
            withUnsafeBytes(of: value) { bytes.append(contentsOf: $0) }
        }
        bytes.append(first)
        bytes.append(0)
        bytes.append(last)
        bytes.append(0)
        return bytes
    }
    let files = try Fixture()
    let key = "terminal\u{04}Split Right"
    let korean = mo(key, "오른쪽으로 창 나누기", bigEndian: true)
    try files.write(korean, "locale/ko_KR.UTF-8/LC_MESSAGES/app.mo")
    try files.write(mo(key, "Dividir à direita", bigEndian: false), "locale/pt_BR.UTF-8/LC_MESSAGES/app.mo")
    let app = LanguagePack.application(at: files.app)
    let resolver = Commands(application: app)
    #expect(resolver.lookup("Split Right", role: .menuItem)?.word.korean == "오른쪽으로 창 나누기")
    #expect(resolver.lookup("Dividir à direita", role: .button)?.origin == .application)
    for i in 0..<korean.count {
        #expect(Gettext.read(korean.prefix(i))?.isEmpty != false)
    }
    for n in [0, 4, 8, 12, 16, 28, 32, 36, 40] {
        var bad = korean
        bad[n] = 0xff
        #expect(Gettext.read(bad)?.isEmpty != false)
    }
    #expect(Gettext.read(mo("Tab\0Tabs", "탭", bigEndian: false))?.isEmpty == true)
}

@Test func repeatedKeysKeepTheTranslationAndLateConflictsStillNeedContext() {
    var pack = LanguagePack()
    for n in 0..<80 {
        pack.add("Avançar", language: .pt, korean: "앞으로", key: "toolbar\(n)", kind: .generic)
    }
    let before = Commands(application: pack, context: .browser)
    #expect(before.lookup("Avançar", role: .button)?.word.korean == "앞으로")
    pack.add("Avançar", language: .pt, korean: "다음", key: "wizard", kind: .generic)
    let browser = Commands(application: pack, context: .browser)
    #expect(browser.lookup("Avançar", role: .button) == nil)
    #expect(browser.lookup("Avançar", role: .button, toolbar: true)?.word.korean == "앞으로")
    #expect(browser.lookup("Avançar", role: .button, identifier: "wizard", toolbar: true)?.word.korean == "다음")
    #expect(browser.lookup("Avançar", role: .menuItem, toolbar: true) == nil)
    #expect(Commands(application: pack).lookup("Avançar", role: .button, toolbar: true) == nil)
    #expect(browser.missing.isEmpty)
    for n in 0..<18 {
        pack.add("Avançar", language: .pt, korean: "작업 \(n)", key: "other\(n)", kind: .generic)
    }
    #expect(Commands(application: pack, context: .browser).lookup("Avançar", role: .button, toolbar: true) == nil)
}
