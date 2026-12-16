import Foundation
import Testing
@testable import HangulCore

/// Model only AX information. A request for a document or field's metadata
/// fails the test. No screen, input permission or running application.
private final class WindowScene: ContextReading {
    typealias Element = Int
    let frame = CGRect(x: 100, y: 45, width: 1120, height: 780)
    var roles: [Int: Role] = [0: .window, 1: .group, 2: .group, 3: .toolbar, 4: .button]
    var children: [Int: [Int]] = [0: [1], 1: [2], 2: [3], 3: [4]]
    var box = CGRect(x: 170, y: 87, width: 38, height: 36)
    var title: String? = nil
    var description: String? = "Recarregar"
    var help: String?
    var subrole: String?
    var icon = false
    var occluded = false
    var visited = [Int]()
    var metered = 0
    var remainingCalls: Int { Budget.maxCalls - metered }
    var exhausted: Bool { remainingCalls <= 0 }
    var hints = true
    var active = true
    func focusedWindow() -> Int? { metered += 1; return 0 }
    func bounds(_ window: Int) -> CGRect? { metered += 1; return hints ? frame : nil }
    func owns(_ node: Int) -> Bool { active }
    func shownMenu(_ node: Int) -> Int? { Issue.record("Menu queried during a sample"); return nil }
    func same(_ a: Int, _ b: Int) -> Bool { a == b }
    func hit(_ point: CGPoint) -> Int? {
        metered += 1
        guard active, !occluded, box.contains(point) else { return nil }
        return icon ? 9 : 4
    }
    func role(_ node: Int) -> Role {
        metered += 1
        return node == 9 ? .image : roles[node] ?? .other
    }
    func parent(_ node: Int) -> Int? {
        metered += 1
        #expect(node == 9)
        return 4
    }
    func attributes(_ node: Int, role: Role) -> Attributes? {
        metered += 1
        #expect(node == 4 && role == .button)
        return Attributes(title: title, description: description, frame: box, enabled: true,
                          help: help, subrole: subrole)
    }
    func count(_ node: Int) -> Int {
        metered += 1
        visited.append(node)
        return children[node]?.count ?? 0
    }
    func slice(_ node: Int, start: Int, limit: Int) -> [Int] {
        metered += 1
        #expect(limit <= 7)
        return Array((children[node] ?? []).dropFirst(start).prefix(limit))
    }
    func examine(_ action: Interaction<Int>, layout: WindowLayout, previous: [Neighbor<Int>] = [],
                 menusOnly: Bool = false, useHitHints: Bool = true) -> Resolution<Int> {
        var rng = SystemRandomNumberGenerator()
        metered = 0
        visited = []
        let context = layout == .t3 ? AppContext.development : .browser
        let commands = Commands(bundled: context.bundled(), context: context)
        let probe = Probe(self, menusOnly: menusOnly, commands: commands, layout: layout,
                          useHitHints: useHitHints)
        let result = probe.examine(action, screen: frame, includeExtra: true, existing: previous,
                                   previous: Set(previous.map { $0.target.id }), quantity: 1, using: &rng)
        #expect(metered <= Budget.maxCalls)
        return result
    }
}

@Test func chromeToolbarBehindNestedGroupsWithoutReadingPageOrMenu() throws {
    let scene = WindowScene()
    scene.children[2] = [3, 5, 6, 7, 8]
    scene.roles[5] = .webArea
    scene.roles[6] = .other
    scene.roles[7] = .staticText
    scene.roles[8] = .menuBarItem
    scene.hints = false // No help from window coordinates.
    scene.icon = true
    scene.description = nil
    scene.help = "Voltar"
    let result = scene.examine(.sample, layout: .chromium)
    let item = try #require(result.extra)
    #expect(item.target.role == .button && item.target.match.word.korean == "뒤로")
    #expect(!item.target.hasExactTitle)
    #expect(scene.visited == [0, 1, 2, 3])
    #expect(scene.examine(.sample, layout: .chromium, menusOnly: true).extras.isEmpty)
    #expect(scene.metered == 0)
    scene.occluded = true
    #expect(scene.examine(.sample, layout: .chromium).extras.isEmpty)
    scene.occluded = false
    scene.active = false
    #expect(scene.examine(.sample, layout: .chromium).extras.isEmpty)
}

@Test func t3ShellSurvivesWrappersAndStopsAtNestedDocuments() throws {
    let scene = WindowScene()
    scene.box = CGRect(x: 580, y: 450, width: 94, height: 26)
    scene.roles = [0: .window, 1: .group, 2: .scrollArea, 3: .webArea, 4: .button,
                   5: .group, 6: .layoutArea, 7: .webArea, 8: .other]
    scene.children = [0: [1], 1: [2], 2: [3], 3: [5], 5: [6], 6: [4, 7, 8]]
    scene.description = "New thread"
    let result = scene.examine(.sample, layout: WindowLayout(bundleID: "com.t3tools.t3code"))
    #expect(result.extra?.target.match.word.korean == "새 스레드")
    #expect(scene.visited == [0, 1, 2, 3, 5, 6])
    #expect(scene.examine(.sample, layout: .chromium).extras.isEmpty)
    #expect(!scene.visited.contains(3))
    #expect(scene.examine(.sample, layout: .standard).extras.isEmpty)
    #expect(!scene.visited.contains(3))
    scene.children[6] = [1] // A malformed, cyclic group must not run away.
    #expect(scene.examine(.sample, layout: .t3).extras.isEmpty)
    #expect(scene.visited.count <= 7)
}

@Test func windowHitHintsOnlyUseTheConfirmedButtonBounds() throws {
    for layout in [WindowLayout.chromium, .t3] {
        let scene = WindowScene()
        scene.children = [:]
        scene.box = CGRect(x: 100, y: 45, width: 1120, height: 115)
        scene.title = "Voltar"
        let first = scene.examine(.sample, layout: layout)
        let target = try #require(first.extra?.target)
        #expect(target.frame == scene.box)
        #expect(scene.visited.isEmpty)
        let confirmed = scene.examine(.validate, layout: layout, previous: first.extras)
        #expect(confirmed.extra?.target == target)
        #expect(scene.visited.isEmpty && scene.metered <= 3)
        scene.title = "Copiar"
        #expect(scene.examine(.validate, layout: layout, previous: first.extras).extras.isEmpty)
        scene.title = "Voltar"
        scene.box = scene.box.offsetBy(dx: 35, dy: 0)
        #expect(scene.examine(.validate, layout: layout, previous: first.extras).extras.isEmpty)
        scene.occluded = true
        #expect(scene.examine(.sample, layout: layout).extras.isEmpty)
    }
}

@Test func sparseChromeToolbarStillFindsReloadWithoutReadingThePage() {
    let scene = WindowScene()
    scene.children = [:]
    scene.box = CGRect(x: scene.frame.minX + 80, y: scene.frame.minY + 57, width: 18, height: 16)
    for _ in 0..<20 {
        #expect(scene.examine(.sample, layout: .chromium).extra?.target.match.label == "Recarregar")
        #expect(scene.visited.isEmpty)
    }
    #expect(scene.examine(.sample, layout: .chromium, useHitHints: false).extras.isEmpty)
    #expect(scene.visited == [0])
}

@Test func structuralRetryCanSpendTheRemainingBudgetOnDeepT3Controls() {
    let scene = WindowScene()
    scene.description = "New thread"
    scene.box = CGRect(x: 580, y: 450, width: 94, height: 26)
    scene.roles = [0: .window, 1: .group, 2: .scrollArea, 3: .webArea, 4: .button,
                   5: .group, 6: .layoutArea, 7: .group, 8: .other]
    scene.children = [0: [1, 8], 1: [2, 8], 2: [3, 8], 3: [5, 8], 5: [6], 6: [7], 7: [4]]
    let result = scene.examine(.sample, layout: .t3, useHitHints: false)
    #expect(result.extra?.target.match.word.korean == "새 스레드")
    #expect(scene.visited.count == 7)
}

@Test func anonymousTitlebarControlsUseTheirSubroleButNotGenericHelpForNamedButtons() {
    let scene = WindowScene()
    scene.description = nil
    scene.subrole = "AXMinimizeButton"
    let hit = scene.examine(.sample, layout: .standard)
    #expect(hit.extra?.target.isWindowButton == true && hit.extra?.target.match.word.korean == "최소화")
    scene.subrole = nil
    scene.title = "Relatório 2026.pdf"
    scene.help = "Copiar"
    #expect(scene.examine(.sample, layout: .standard).extras.isEmpty)
}

@Test func practiceCardsUseAppVocabularyRotateAndNeverEnqueueAModel() throws {
    var rng = SystemRandomNumberGenerator()
    for (layout, context) in [(WindowLayout.chromium, AppContext.browser), (.t3, .development), (.standard, .general)] {
        let commands = Commands(bundled: context.bundled(), context: context)
        var last = Set<Int>()
        var progress = ProgressBook()
        for _ in 0..<100 {
            let word = try #require(layout.practice(commands: commands, context: context,
                                                    previous: last, progress: progress, using: &rng))
            #expect(!last.contains(word.word.id))
            #expect(!["Arquivo", "Editar", "Janela", "File", "Edit"].contains(word.label))
            #expect(commands.missing.isEmpty)
            last = [word.word.id]
            progress.record(word.word.id, revealed: false)
        }
    }
}

@Test func pinUntilReplacementMenuUntilCloseAndOnlyClickExpires() throws {
    let scene = WindowScene()
    let result = scene.examine(.sample, layout: .standard)
    let first = try #require(result.extra)
    var state = Presentation<Int>()
    state.replaceWindow([first], practice: nil, in: scene.frame)
    #expect(state.suggestions.count == 1 && state.expiry == nil)
    state.endInteraction() // The user paused on an empty part of the window.
    #expect(state.suggestions.first?.target == first.target)
    state.show(first.target, suggestions: [], reason: .hover)
    #expect(state.suggestions.isEmpty)
    state.leave()
    #expect(state.suggestions.first?.target == first.target)
    state.show(first.target, suggestions: [], reason: .click)
    #expect(state.expiry == 2.8)
    scene.title = "Copiar"
    let next = try #require(scene.examine(.sample, layout: .standard).extra)
    state.replaceWindow([next], practice: nil, in: scene.frame)
    state.endInteraction()
    #expect(state.suggestions.first?.target == next.target && state.expiry == nil)
    state.openMenu()
    let menu = try #require(Target(role: .menuItem, attributes: Attributes(title: "Open", description: nil,
                                                                          frame: scene.box, enabled: true)))
    state.show(menu, suggestions: [], reason: .menu)
    #expect(state.expiry == nil && state.primary == menu && !state.hasAutomatic)
    state.show(menu, suggestions: [], reason: .hover)
    #expect(state.expiry == nil)
    state.replaceWindow([next], practice: nil, in: scene.frame)
    #expect(!state.hasAutomatic)
    state.show(menu, suggestions: [], reason: .click)
    state.clear(keepClick: true)
    #expect(state.expiry == 2.8 && state.primary == menu)
    state.replaceWindow([], practice: next.target.match, in: scene.frame)
    state.endInteraction()
    #expect(state.isShowingWindow && state.practice == next.target.match && state.expiry == nil)
    state.clear()
    #expect(!state.hasAutomatic && state.primary == nil && state.suggestions.isEmpty && state.practice == nil)
}

@Test func practiceStaysInWindowAndGetsOutOfTheWay() throws {
    let screen = CGRect(x: -1600, y: -200, width: 1600, height: 920)
    let window = screen.insetBy(dx: 120, dy: 50)
    let size = CGSize(width: 285, height: 38)
    let first = try #require(Geometry.practice(size: size, window: window, screen: screen, pointer: nil, avoiding: []))
    let moved = try #require(Geometry.practice(size: size, window: window, screen: screen,
                                              pointer: CGPoint(x: first.midX, y: first.midY), avoiding: []))
    #expect(window.contains(first) && window.contains(moved) && !first.intersects(moved))
    #expect(Geometry.practice(size: size, window: window, screen: screen, pointer: nil, avoiding: [screen]) == nil)
    #expect(Geometry.practice(size: size, window: nil, screen: .zero, pointer: nil, avoiding: []) == nil)
}

@Test func menuCloseRestoresTheWindowWithoutWaitingThirtySeconds() {
    var clock = Discovery()
    clock.configure(pid: 20, onSwitch: true, seconds: 30, now: 0)
    let initial = clock.take(at: 0.2, busy: false, idleFor: 0)
    #expect(initial)
    clock.restore(at: 2)
    clock.restore(at: 2.1)
    #expect(clock.due == 2.35)
    let restored = clock.take(at: 2.36, busy: false, idleFor: 0)
    #expect(restored && clock.due == 32.36)
    clock.suggestNow(at: 5)
    let manual = clock.take(at: 5.2, busy: false, idleFor: 0)
    #expect(manual)
    clock.configure(pid: nil, onSwitch: true, seconds: 30, now: 6)
    clock.restore(at: 8)
    clock.suggestNow(at: 9)
    #expect(clock.due == nil)
}
