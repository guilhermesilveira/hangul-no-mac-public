import Foundation
import CoreGraphics
import Testing
@testable import HangulCore

private struct Seeded: RandomNumberGenerator {
    private var state: UInt64 = 903
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

/// A virtual list. In particular this never allocates one million controls.
private final class FakeAccess: AccessReading {
    typealias Element = Int
    var size = 8
    var kinds = [Int: Role]()
    var groupRole = Role.menu
    var parentOf: [Int: Int] = [:]
    var titles: [Int: String] = [:]
    var disabled: Set<Int> = []
    var invisible: Set<Int> = []
    var readTitles = [Int]()
    var readParents = [Int]()
    var rolesRead = 0
    var countCalls = 0
    var slices: [Range<Int>] = []
    var exhausted = false

    func role(_ element: Int) -> Role {
        rolesRead += 1
        if element == -1 { return groupRole }
        return kinds[element] ?? (groupRole == .menu ? .menuItem : .button)
    }

    func parent(_ element: Int) -> Int? {
        readParents.append(element)
        return parentOf[element]
    }

    func attributes(_ element: Int, role: Role) -> Attributes? {
        readTitles.append(element)
        let label = titles[element] ?? ["Abrir", "Copy", "Colar", "Voltar"][element % 4]
        let rect = CGRect(x: invisible.contains(element) ? -300 : 20, y: 20 + (element % 16) * 21,
                          width: 190, height: 20)
        return Attributes(title: label, description: nil, frame: rect, enabled: !disabled.contains(element))
    }

    func count(_ container: Int) -> Int { countCalls += 1; return size }

    func slice(_ container: Int, start: Int, limit: Int) -> [Int] {
        let range = start..<(start + limit)
        slices.append(range)
        return Array(range)
    }
}

private let viewport = CGRect(x: 0, y: 0, width: 1200, height: 800)

@Test func noTextFieldsNoTreeWalkAndNoForeignLabels() {
    let fake = FakeAccess()
    let probe = Probe(fake, menusOnly: false)
    var rng = Seeded()
    for raw in ["AXTextArea", "AXTextField", "AXSecureTextField", "AXWebArea", "AXWindow",
                "AXLink", "AXCell", "AXTable", "AXStaticText", "AXImage", "AXDocument"] {
        let role = Role(rawValue: raw) ?? .other
        #expect(probe.target(0, role: role) == nil)
        #expect(probe.extra(in: 0, role: role, excluding: nil, previous: nil,
                            viewport: viewport, using: &rng) == nil)
    }
    #expect(fake.readTitles.isEmpty)
    #expect(fake.slices.isEmpty)
    #expect(fake.countCalls == 0)
    fake.kinds = [1: .staticText, 2: .image, 3: .button]
    fake.parentOf = [1: 2, 2: 3]
    let (node, role) = probe.resolve(1)
    #expect(node == 2 && role == .image)
    #expect(probe.target(node, role: role) == nil)
    #expect(fake.readParents == [1])
    let (button, kind) = probe.resolve(2)
    #expect(probe.target(button, role: kind)?.match.word.korean == "뒤로")
    #expect(fake.readTitles == [3])
}

@Test func menuSamplingIsBoundedEvenForAMillionRows() {
    let reader = FakeAccess()
    reader.size = 1_000_000
    reader.disabled = []
    let probe = Probe(reader, menusOnly: false)
    var rng = Seeded()
    var options = Set<Int>()
    for _ in 0..<500 {
        let before = reader.rolesRead
        let suggestion = probe.extra(in: -1, role: .menu, excluding: 0, previous: nil,
                                     viewport: viewport, using: &rng)
        #expect(reader.rolesRead - before <= 10)
        #expect(suggestion?.id != 0)
        if let suggestion { options.insert(suggestion.id) }
    }
    #expect(reader.slices.count == 500)
    #expect(reader.slices.allSatisfy { $0.count == 24 && $0.upperBound <= reader.size })
    #expect(reader.slices.contains { $0.lowerBound > 900_000 })
    #expect(reader.readParents.isEmpty)
    #expect(options.count == 3)
}

@Test func worstCaseCostAndBudget() {
    let reader = FakeAccess()
    reader.size = 24
    reader.disabled = Set(0..<24)
    var rng = Seeded()
    let probe = Probe(reader, menusOnly: false)
    #expect(probe.extra(in: -1, role: .menu, excluding: nil, previous: nil, viewport: viewport, using: &rng) == nil)
    #expect(reader.readTitles.count == 10)
    reader.exhausted = true
    #expect(probe.extra(in: -1, role: .menu, excluding: nil, previous: nil, viewport: viewport, using: &rng) == nil)
    #expect(reader.countCalls == 1)
    var budget = Budget(now: 0)
    for _ in 0..<30 { let took = budget.take(at: 0.003); #expect(took) }
    let outOfCalls = budget.take(at: 0.004)
    #expect(!outOfCalls)
    budget = Budget(now: 0)
    let outOfTime = budget.take(at: 0.081)
    #expect(!outOfTime)
    budget = Budget(now: 0)
    budget.stop()
    let stopped = budget.take(at: 0.001)
    #expect(!stopped)
}

@Test func randomChoiceExcludesPrimaryHiddenDisabledAndUnknown() {
    let reader = FakeAccess()
    reader.size = 7
    reader.disabled = [0]
    reader.invisible = [1]
    reader.titles[2] = "Abrir /privado"
    reader.kinds[3] = .staticText
    let probe = Probe(reader, menusOnly: false)
    let last = Lexicon.standard.lookup("Copy")!.word.id
    var rng = Seeded()
    for _ in 0..<50 {
        let result = probe.extra(in: -1, role: .menu, excluding: 0, previous: last,
                                 viewport: viewport, using: &rng)
        #expect(result?.match.label == "Colar")
    }
    #expect(!reader.readTitles.contains(3))
    reader.disabled.insert(6)
    #expect(probe.extra(in: -1, role: .menu, excluding: 0, previous: last,
                        viewport: viewport, using: &rng)?.id == last)
}

@Test func controlsRespectMenusOnlyAndContainerPolicy() {
    var rng = Seeded()
    let fake = FakeAccess()
    fake.groupRole = .toolbar
    fake.size = 5_000
    for menusOnly in [true, false] {
        let probe = Probe(fake, menusOnly: menusOnly)
        for role in [Role.button, .popup, .toggle, .radio, .checkbox, .menuButton, .tab] {
            #expect((probe.target(0, role: role) == nil) == menusOnly)
        }
        for group in [Role.toolbar, .tabGroup, .radioGroup, .group] {
            let result = probe.extra(in: -1, role: group, excluding: nil, previous: nil,
                                     viewport: viewport, using: &rng)
            #expect((result == nil) == menusOnly)
        }
        #expect(probe.target(0, role: .menuBarItem) != nil)
        #expect(probe.target(0, role: .menuItem) != nil)
    }
    #expect(fake.slices.count == 4)
    #expect(fake.slices.allSatisfy { $0.count == 10 })
}

@Test func onlyKnownExactMetadataMayProduceLabels() {
    let rect = CGRect(x: 3, y: 4, width: 45, height: 20)
    func make(_ title: String?, _ box: CGRect) -> Target? {
        Target(role: .button, attributes: Attributes(title: title, description: "Abrir", frame: box, enabled: true))
    }
    #expect(make(nil, rect)?.hasExactTitle == false)
    #expect(make("Meu arquivo", rect) == nil)
    #expect(make("Open", .zero) == nil)
    #expect(make("Open", CGRect(x: CGFloat.nan, y: 1, width: 92, height: 20)) == nil)
    #expect(make("Open", CGRect(x: 1, y: 1, width: 5_000, height: 40)) == nil)
    #expect(make("Open", rect)?.hasExactTitle == true)
}

/// The two nested vectors are virtual. The sampler must never request the
/// whole window, descriptions on groups, or a third level of descendants.
private final class LargeWindow: ContextReading {
    var ranges: [Range<Int>] = []
    var reads = 0
    var metadata = 0
    var untranslated = false
    var attemptedMenu = false
    var exhausted: Bool { reads >= 30 }
    func focusedWindow() -> Int? { reads += 1; return -1 }
    func menuBar() -> Int? {
        guard !exhausted else { return nil }
        attemptedMenu = true
        reads += 1
        return -2
    }
    func owns(_ node: Int) -> Bool { true }
    func role(_ node: Int) -> Role {
        reads += 1
        if node == -1 { return .window }
        if node == -3 { return .image }
        return node < 1_000_000 ? .toolbar : .button
    }
    func parent(_ node: Int) -> Int? {
        #expect(node == -3)
        reads += 1
        return 1_000_000
    }
    func attributes(_ node: Int, role: Role) -> Attributes? {
        #expect(role == .button)
        reads += 1
        metadata += 1
        guard untranslated else { return nil }
        return Attributes(title: "Join Sheets", description: nil,
                          frame: CGRect(x: 40, y: 20, width: 96, height: 24), enabled: true)
    }
    func count(_ container: Int) -> Int { reads += 1; return container == -2 ? 0 : 1_000_000 }
    func slice(_ container: Int, start: Int, limit: Int) -> [Int] {
        #expect(container < 1_000_000)
        reads += 1
        let range = start..<(start + limit)
        ranges.append(range)
        return range.map { container == -1 ? $0 : $0 + 1_000_000 }
    }
    func hit(_ point: CGPoint) -> Int? { reads += 1; return untranslated ? -3 : nil }
    func shownMenu(_ node: Int) -> Int? { nil }
    func same(_ a: Int, _ b: Int) -> Bool { a == b }
}

@Test func samplingHugeWindowsIsIndependentOfTheTotalNumberOfChildren() {
    var rng = Seeded()
    let reader = LargeWindow()
    let probe = Probe(reader, menusOnly: false)
    for _ in 0..<100 {
        reader.reads = 0
        reader.metadata = 0
        let resolution = probe.examine(.sample, screen: viewport, includeExtra: false,
                                       existing: [], previous: [], using: &rng)
        #expect(resolution.primary == nil && resolution.extra == nil)
        #expect(reader.reads <= 30 && reader.metadata == 6)
    }
    #expect(reader.ranges.count == 200)
    #expect(reader.ranges.allSatisfy { (6...7).contains($0.count) && $0.upperBound <= 1_000_000 })
    #expect(reader.ranges.contains { $0.lowerBound > 900_000 })
}

@Test func hugeWindowCanValidateALocalTranslationBeforeTryingTheMenuBar() {
    let reader = LargeWindow()
    reader.untranslated = true
    var pack = LanguagePack()
    pack.add("Join Sheets", language: .en, korean: nil, key: "join", kind: .control)
    let probe = Probe(reader, menusOnly: false, commands: Commands(application: pack))
    var rng = Seeded()
    let sample = probe.examine(.sample, screen: viewport, includeExtra: false,
                               existing: [], previous: [], using: &rng)
    #expect(sample.missing.map(\.label) == ["Join Sheets"])
    #expect(!reader.attemptedMenu && reader.reads <= Budget.maxCalls)
}
