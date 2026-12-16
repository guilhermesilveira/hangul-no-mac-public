import Foundation
import CryptoKit
import Testing
@testable import HangulCore

@Test func storageOffsetsRemainStable() {
    // Add terms at the end. A change to the original order requires a migration.
    let ids = Lexicon.standard.words.prefix(256).map(\.english).joined(separator: "\n")
    let digest = SHA256.hash(data: Data(ids.utf8)).map { String(format: "%02x", $0) }.joined()
    #expect(digest == "58393951e0cf141c8ded55ca8563130da0611a84d77ee95b59a9f5b1b9d9e1d9")
}

@Test func dictionaryIsExactAndShared() throws {
    let lexicon = Lexicon.standard
    let open = try #require(lexicon.lookup("Abrir…"))
    #expect(open.word.id == 0)
    #expect(open.word.korean == "열기")
    #expect(lexicon.lookup("OPEN...")?.word == open.word)
    #expect(lexicon.lookup("   NOVA  ABA ")?.word.korean == "새로운 탭")
    #expect(lexicon.lookup("Copiar")?.word == lexicon.lookup("Copy")?.word)
    for label in ["Abrir “relatório”", "Abrir\n", "Salvar\t", "Copiar 3 Itens", "Excluir",
                  "Pagar", "Delete", "Permitir", "Enviar", "123", "Open a secret", String(repeating:"X", count: 400)] {
        #expect(lexicon.lookup(label) == nil)
    }
    for word in lexicon.words {
        for label in word.labels { #expect(lexicon.lookup(label)?.word == word) }
        #expect(word.korean.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) })
    }
}

@Test func sharedExposureAndHintRules() {
    var progress = ProgressBook()
    for expected in [Stage.introduction, .practice, .practice, .korean, .korean] {
        progress.record(0, revealed: false)
        #expect(progress.stage(0) == expected)
    }
    #expect(progress.stage(1) == .introduction)
    progress.record(0, revealed: true)
    #expect(progress.stage(0) == .korean)
    progress.record(0, revealed: false)
    progress.record(0, revealed: true)
    #expect(progress.stage(0) == .korean)
    progress = ProgressBook(saved: progress.data)
    progress.record(0, revealed: true)
    #expect(progress.stage(0) == .practice)
    progress.move(0, to: .korean)
    #expect(progress.stage(0) == .korean)
    progress.move(0, to: .introduction)
    #expect(progress.score(0) == 0)
}

@Test func noLimitPerDayOrGrowthOverTime() {
    var progress = ProgressBook()
    let count = Lexicon.standard.words.count
    for word in Lexicon.standard.words { progress.record(word.id, revealed: false) }
    for i in 0..<1_000_000 { progress.record(i % count, revealed: false) }
    #expect(progress.data.count == count)
    #expect(progress.data.allSatisfy { $0 == 4 })
    let invalid = ProgressBook(saved: Data([253, 1, 9, 12, 3, 7, 5]))
    #expect(Array(invalid.data.prefix(8)) == [0, 1, 0, 12, 3, 0, 0, 0])
    #expect(ProgressBook(saved: Data(repeating: 1, count: 100_000)).data.count == count)
}

@Test func exposuresUseVisitsNotPointerEvents() {
    var visits = Visits()
    visits.display([0], now: 0)
    visits.display([], now: 0.12)
    #expect(visits.book.score(0) == 0)
    for i in 0..<100 { visits.display([0, 1], now: 1 + Double(i)/100) }
    visits.display([1], now: 2)
    #expect(visits.book.score(0) == 1)
    visits.display([1, 2], now: 3)
    visits.display([], now: 3.2)
    #expect(visits.book.score(1) == 1)
    #expect(visits.book.score(2) == 0)
    visits.move(2, to: .korean)
    for t in [4.0, 8.0] {
        visits.display([2], now: t)
        visits.reveal(2)
        visits.reveal(2)
        visits.display([], now: t + 1)
    }
    #expect(visits.book.stage(2) == .practice)
}
