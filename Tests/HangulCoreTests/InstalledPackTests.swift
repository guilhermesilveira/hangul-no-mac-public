import Foundation
import HangulCore
import Testing

/// Opt in to a smoke test against the local versions of commercial apps.
/// Reads their public localization resources only, without launching them.
/// These example labels may change when the OS or an application is updated.
@Test(.enabled(if: ProcessInfo.processInfo.environment["HANGUL_CHECK_LOCAL_PACKS"] == "1"))
func installedLanguagePacks() throws {
    func read(_ name: String, at path: String) -> Commands {
        let start = ProcessInfo.processInfo.systemUptime
        let pack = LanguagePack.application(at: URL(fileURLWithPath: path))
        let elapsed = Int(1000 * (ProcessInfo.processInfo.systemUptime - start))
        print("\(name) · \(pack.count) candidatos · \(pack.filesRead) arquivos · \(elapsed) ms")
        #expect(pack.count > 0 && pack.filesRead <= 960 && pack.bytesRead <= 16 * 1024 * 1024)
        return Commands(application: pack)
    }

    let finder = read("Finder", at: "/System/Library/CoreServices/Finder.app")
    let button = try #require(finder.lookup("Buscas Recentes", role: .button))
    #expect(button.origin == .application && button.word.korean == "최근 검색")
    #expect(button.word.isDiscovered)
    let notes = read("Notas", at: "/System/Applications/Notes.app")
    let menu = try #require(notes.lookup("Buscar", role: .menuItem))
    let search = try #require(notes.lookup("Buscar", role: .button))
    #expect(menu.origin == .application && menu.word.korean == "찾기")
    #expect(search.origin == .application && search.word.korean == "검색")
    let calculator = read("Calculadora", at: "/System/Applications/Calculator.app")
    #expect(calculator.lookup("Última Expressão", role: .button)?.word.korean == "최근 표현식")

    let chromePath = "/Applications/Google Chrome.app"
    if FileManager.default.fileExists(atPath: chromePath) {
        let chrome = read("Chrome", at: chromePath)
        #expect(chrome.lookup("Transmitir", role: .menuItem)?.word.korean == "전송")
        #expect(chrome.lookup("Favoritos", role: .button)?.word.korean == "북마크")
    }
    let ghosttyPath = "/Applications/Ghostty.app"
    if FileManager.default.fileExists(atPath: ghosttyPath) {
        let terminal = read("Ghostty", at: ghosttyPath)
        #expect(terminal.lookup("Dividir à direita", role: .menuItem)?.word.korean == "오른쪽으로 창 나누기")
        #expect(terminal.lookup("Split Right", role: .menuItem)?.origin == .application)
    }
    let system = LanguagePack.appKit()
    #expect(system.count > 0)
    #expect(Commands(system: system).lookup("Imprimir", role: .menuItem)?.origin == .system)
}
