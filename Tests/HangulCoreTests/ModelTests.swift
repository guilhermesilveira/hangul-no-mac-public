import Foundation
import Testing
@testable import HangulCore

@Test func completeAppSupplementsAreUsableOfflineAndIsolated() throws {
    let profiles: [(String, AppContext, String, String)] = [
        ("com.google.Chrome", .browser, "Transmitir", "전송"),
        ("com.mitchellh.ghostty", .terminal, "Split Right", "오른쪽으로 창 나누기"),
        ("me.paolino.fastsapp", .messaging, "Arquivar conversa", "채팅 보관"),
        ("net.whatsapp.WhatsApp", .messaging, "Forward", "전달"),
        ("com.t3tools.t3code", .development, "Review Changes", "변경 사항 검토"),
        ("com.apple.Preview", .preview, "Export as PDF", "PDF로 내보내기"),
        ("com.apple.systempreferences", .settings, "Teclado", "키보드")
    ]
    for (bundle, profile, label, korean) in profiles {
        #expect(AppContext(bundleID: bundle) == profile)
        let commands = Commands(bundled: profile.bundled(), context: profile, mode: .disabled)
        let hit = try #require(commands.lookup(label, role: .button))
        #expect(hit.origin == .bundled && hit.word.korean == korean)
        #expect(commands.missing.isEmpty)
    }
    #expect(AppContext(bundleID: "unrelated.program") == .general)
    #expect(Commands().lookup("Review Changes", role: .button) == nil)
    var pairs = 0
    for app in AppContext.allCases {
        let commands = Commands(bundled: app.bundled(), context: app)
        for row in app.phrases.split(separator: "\n") {
            let columns = row.split(separator: "|").map(String.init)
            try #require(columns.count == 3)
            for label in columns.prefix(2) {
                let match = try #require(commands.lookup(label, role: .button), "Missing \(label)")
                #expect(match.origin == .bundled && match.word.korean == columns[2])
            }
            pairs += 1
        }
    }
    #expect(pairs > 120)
}

@Test func nativePairsWinAndConflictsNeverReachAModel() {
    var app = LanguagePack()
    app.add("Review Changes", language: .en, korean: "변경 내용 확인", key: "review", kind: .generic)
    let commands = Commands(application: app, bundled: AppContext.development.bundled(), context: .development)
    #expect(commands.lookup("Review Changes", role: .button)?.word.korean == "변경 내용 확인")
    app.add("Review Changes", language: .en, korean: "검토", key: "review2", kind: .generic)
    let conflict = Commands(application: app, bundled: AppContext.development.bundled())
    #expect(conflict.lookup("Review Changes", role: .menuItem, title: true, shortcut: true) == nil)
    #expect(conflict.missing.isEmpty)
}

@Test func unlistedTitlesRequireActionEvidenceAndNeverUseDescriptions() throws {
    let commands = Commands(context: .development)
    for role in [Role.menuItem, .menuBarItem, .button, .tab, .popup, .image, .staticText, .other] {
        #expect(commands.lookup("Maria Silva", role: role, title: true) == nil)
    }
    for label in ["Export file.pdf", "Edit 302", "Copy “a”", "Move /Users", "A\nB", "someone@example.org",
                  "One two three four five six", "Stop: here"] {
        _ = commands.lookup(label, role: .menuItem, title: true, shortcut: true)
    }
    _ = commands.lookup("Maria Silva", role: .button, identifier: "contactButton", title: true)
    _ = commands.lookup("Merge Layers", role: .button, identifier: "mergeLayersButton", title: false)
    _ = commands.lookup("Merge Layers", role: .tab, identifier: "mergeLayersButton", title: true)
    #expect(commands.missing.isEmpty)
    let rect = CGRect(x: 20, y: 30, width: 100, height: 24)
    let action = Attributes(title: "Merge Layers", description: nil, frame: rect, enabled: true,
                            identifier: "toolbar.mergeLayersButton")
    #expect(Target(role: .button, attributes: action, commands: commands) == nil)
    let input = try #require(commands.missing.first)
    #expect(input.language == .unknown && input.label == "Merge Layers" && input.role == .button)
    #expect(input.context == .development && commands.pendingFrames[input] == rect)
    #expect(input.prompt.contains("button") && !input.prompt.contains("toolbar.mergeLayersButton"))
    _ = commands.lookup("Merge Layers", role: .menuItem, title: true, shortcut: true)
    #expect(commands.missing.count == 2 && commands.missing.last?.role == .menuItem)
    for mode in [TranslationMode.disabled, .translator] {
        let limited = Commands(mode: mode)
        _ = limited.lookup("Merge Layers", role: .menuItem, title: true, shortcut: true)
        #expect(limited.missing.isEmpty)
    }
}

@Test func localModelIsOptionalAndAnswersAreValidated() async throws {
    let input = TranslationInput(label: "Merge Layers", language: .en, role: .button)
    let reply = await LocalTranslation.resolve(input, mode: .automatic,
        intelligence: { _ in "레이어 병합" }, translator: { _ in Issue.record("Unnecessary fallback"); return nil })
    #expect(reply?.origin == .intelligence && reply?.korean == "레이어 병합")
    let fallback = await LocalTranslation.resolve(input, mode: .automatic,
        intelligence: { _ in "SKIP" }, translator: { _ in "레이어 합치기" })
    #expect(fallback?.origin == .onDevice && fallback?.korean == "레이어 합치기")
    let basic = await LocalTranslation.resolve(input, mode: .translator,
        intelligence: { _ in Issue.record("Model disabled"); return nil }, translator: { _ in "레이어 병합" })
    #expect(basic?.origin == .onDevice)
    let none = await LocalTranslation.resolve(input, mode: .disabled,
        intelligence: { _ in Issue.record("Disabled"); return nil },
        translator: { _ in Issue.record("Disabled"); return nil })
    #expect(none == nil)
    let unlisted = TranslationInput(label: "Merge Layers", language: .unknown, role: .button)
    let unsupported = await LocalTranslation.resolve(unlisted, mode: .automatic,
        intelligence: { _ in nil }, translator: { _ in Issue.record("Missing known language"); return nil })
    #expect(unsupported == nil)
    for bad in ["", "SKIP", "레이어\n병합", "번역 결과: 병합", "정답입니다", "파일 /tmp", String(repeating: "가", count: 50)] {
        #expect(ModelAnswer(bad, origin: .intelligence) == nil)
    }
}

@Test func pendingWorkIsDeduplicatedBoundedAndInvalidatedOnAppSwitch() throws {
    let reply = try #require(ModelAnswer("레이어 병합", origin: .intelligence))
    var queue = TranslationQueue()
    let packaged = TranslationInput(label: "Merge Layers", language: .en)
    let other = TranslationInput(label: "Sort Layers", language: .unknown)
    queue.enqueue([packaged, packaged, other], now: 0)
    let one = queue.take()
    let two = queue.take()
    #expect(one == packaged && two == nil)
    queue.finish(packaged, answer: reply, now: 0)
    let action = queue.take()
    #expect(action == other)
    queue.finish(other, answer: reply, now: 0)
    #expect(queue.answers.count == 2)
    queue.switchApp()
    #expect(queue.answers[packaged] == reply && queue.answers[other] == nil)
    queue.enqueue([other], now: 1)
    _ = queue.take()
    queue.switchApp()
    queue.finish(other, answer: reply, now: 2)
    #expect(queue.answers[other] == nil)
    for n in 0..<100 {
        queue.enqueue([TranslationInput(label: "Layer \(n)", language: .en)], now: 3)
    }
    var count = 0
    while let job = queue.take() {
        queue.finish(job, answer: nil, now: 4)
        count += 1
    }
    #expect(count == 8)
    for n in 0..<400 {
        let request = TranslationInput(label: "Command \(n)", language: .en)
        queue.enqueue([request], now: 3)
        _ = queue.take()
        queue.finish(request, answer: reply, now: 4)
    }
    #expect(queue.answers.count <= 128)
}
