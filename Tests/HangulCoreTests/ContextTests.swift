import CoreGraphics
@testable import HangulCore
import Testing

/// Synthetic AX adapter. No real Mac window, TCC permission or app is involved.
private final class Scene: ContextReading {
    enum Item: String {
        case bar, menu, open, copy, rename, secret, blank, toolbar, back, icon, unknown, home, field, window
    }

    var shown = true
    var commands = Commands()
    var windowContents: [Item] = [.toolbar, .field, .blank]
    var windowAvailable = true
    var toolbarContents: [Item] = [.back, .unknown, .home]
    var hidden = false
    var alien = false
    var slices: [Item] = []
    var queried: [Item] = []
    var exhausted: Bool { false }

    func owns(_ node: Item) -> Bool { !alien }
    func focusedWindow() -> Item? { windowAvailable ? .window : nil }
    func same(_ a: Item, _ b: Item) -> Bool { a == b }
    func shownMenu(_ node: Item) -> Item? { shown && node == .bar ? .menu : nil }

    func hit(_ point: CGPoint) -> Item? {
        guard !alien else { return nil }
        switch Int(point.y / 25) {
        case 0: return hidden ? .blank : .bar
        case 1: return hidden ? .blank : .open
        case 2: return hidden ? .blank : .copy
        case 3: return hidden ? .blank : .rename
        case 4: return .secret
        case 5: return .blank
        case 6: return hidden ? .blank : .icon
        case 7: return hidden ? .blank : .unknown
        case 8: return hidden ? .blank : .home
        case 9: return .field
        case 10: return .toolbar
        default: return nil
        }
    }

    func role(_ element: Item) -> Role {
        switch element {
        case .bar: return .menuBarItem
        case .menu: return .menu
        case .open, .copy, .rename, .secret: return .menuItem
        case .blank, .field: return .other
        case .toolbar: return .toolbar
        case .window: return .window
        case .back, .unknown, .home: return .button
        case .icon: return .image
        }
    }

    func parent(_ element: Item) -> Item? {
        switch element {
        case .menu: return .bar
        case .open, .copy, .rename, .secret: return .menu
        case .icon: return .back
        case .back, .unknown, .home: return .toolbar
        default: return nil
        }
    }

    func attributes(_ element: Item, role: Role) -> Attributes? {
        queried.append(element)
        let data: (Int, String)
        switch element {
        case .bar: data = (0, "File")
        case .open: data = (1, "Abrir…")
        case .copy: data = (2, "Copy")
        case .rename: data = (3, "Renomear")
        case .secret: data = (4, "Copiar “minha senha”")
        case .back: data = (6, "Voltar")
        case .unknown: data = (7, "Botão customizado")
        case .home: data = (8, "Home")
        default:
            Issue.record("A query reached non-control metadata")
            return nil
        }
        let rect = CGRect(x: 10, y: 25 * data.0, width: 255, height: 25)
        return Attributes(title: data.1, description: nil, frame: rect, enabled: true)
    }

    private func children(_ element: Item) -> [Item] {
        switch element {
        case .bar: return [.menu]
        case .menu: return [.open, .copy, .rename, .secret]
        case .toolbar: return toolbarContents
        case .window: return windowContents
        default:
            Issue.record("Tried to expand an unrelated node")
            return []
        }
    }
    func count(_ container: Item) -> Int { children(container).count }
    func slice(_ container: Item, start: Int, limit: Int) -> [Item] {
        slices.append(container)
        return Array(children(container).dropFirst(start).prefix(limit))
    }

    func run(_ event: Interaction<Item>, menusOnly: Bool = false, extra: Bool = true,
             prior: Neighbor<Item>? = nil, quantity: Int = 1) -> Resolution<Item> {
        let probe = Probe(self, menusOnly: menusOnly, commands: commands)
        var rng = SystemRandomNumberGenerator()
        return probe.examine(event, screen: CGRect(x: 0, y: 0, width: 800, height: 600),
                             includeExtra: extra, existing: [prior].compactMap { $0 },
                             previous: Set([prior?.target.id].compactMap { $0 }), quantity: quantity,
                             using: &rng)
    }
}

@Test func clickingFileAndOpeningAMenuShowOneStableNeighbor() throws {
    let scene = Scene()
    let click = scene.run(.click(CGPoint(x: 33, y: 10)))
    #expect(click.primary?.match.word.korean == "파일")
    let first = try #require(click.extra)
    #expect(first.group == .menu && first.target.id != click.primary?.id)
    let signal = scene.run(.opened(.menu), prior: first)
    #expect(signal.primary?.id == click.primary?.id)
    #expect(signal.extra?.target == first.target)
    #expect(scene.slices == [.menu])
    let point = CGPoint(x: first.target.frame.midX, y: first.target.frame.midY)
    let focus = scene.run(.hover(point), prior: first)
    #expect(focus.primary?.id == first.target.id)
    let replacement = try #require(focus.extra)
    #expect(replacement.target.id != first.target.id)
    let choice = scene.run(.selected(.open), prior: replacement)
    #expect(choice.primary?.match.word.korean == "열기")
    #expect(choice.extra == nil)
}

@Test func aHeaderWithoutShownMenuFallsBackToOneDirectChild() {
    let scene = Scene()
    scene.shown = false
    let result = scene.run(.click(CGPoint(x: 24, y: 10)))
    #expect(result.extra != nil)
    #expect(scene.slices == [.bar, .menu])
    scene.slices.removeAll()
    #expect(scene.run(.hover(CGPoint(x: 24, y: 10))).extra == nil)
    #expect(scene.slices.isEmpty)
}

@Test func occludedCommandsAndStaleAppsDoNotLeakSuggestions() {
    let scene = Scene()
    let initial = scene.run(.opened(.menu))
    scene.hidden = true
    #expect(scene.run(.opened(.menu), prior: initial.extra).extra == nil)
    scene.alien = true
    scene.queried.removeAll()
    #expect(scene.run(.opened(.menu)).primary == nil)
    #expect(scene.run(.selected(.open)).primary == nil)
    #expect(scene.run(.click(CGPoint(x: 20, y: 110))).primary == nil)
    #expect(scene.queried.isEmpty)
}

@Test func toolbarUsesTheControlAroundAnIconAndIgnoresEditableFields() {
    let scene = Scene()
    let icon = scene.run(.hover(CGPoint(x: 35, y: 160)))
    #expect(icon.primary?.match.word.korean == "뒤로")
    #expect(icon.extra?.target.match.word.korean == "홈")
    #expect(scene.run(.click(CGPoint(x: 35, y: 185))).extra != nil)
    #expect(scene.run(.hover(CGPoint(x: 35, y: 260))).extra != nil)
    scene.slices.removeAll()
    scene.queried.removeAll()
    let field = scene.run(.hover(CGPoint(x: 35, y: 237)))
    #expect(field.primary == nil && field.extra == nil)
    let disabled = scene.run(.hover(CGPoint(x: 35, y: 160)), menusOnly: true)
    #expect(disabled.primary == nil && disabled.extra == nil)
    #expect(scene.slices.isEmpty && scene.queried.isEmpty)
    let single = scene.run(.click(CGPoint(x: 35, y: 160)), extra: false)
    #expect(single.primary != nil && single.extra == nil && scene.slices.isEmpty)
}

@Test func windowSamplingOnlyLooksAtOneShallowGroupAndChecksVisibility() throws {
    let scene = Scene()
    let first = scene.run(.sample)
    let chosen = try #require(first.extra)
    #expect(first.primary == nil && chosen.group == .toolbar)
    #expect(scene.slices == [.window, .toolbar])
    #expect(!scene.queried.contains(.field) && !scene.queried.contains(.window))
    let next = try #require(scene.run(.sample, prior: chosen).extra)
    #expect(next.target.id != chosen.target.id)
    scene.hidden = true
    #expect(scene.run(.sample).extra == nil)
    scene.slices.removeAll()
    scene.queried.removeAll()
    scene.hidden = false
    #expect(scene.run(.sample, menusOnly: true).extra == nil)
    scene.alien = true
    #expect(scene.run(.sample).extra == nil)
    scene.alien = false
    scene.windowAvailable = false
    #expect(scene.run(.sample).extra == nil)
    #expect(scene.slices.isEmpty && scene.queried.isEmpty)
}

@Test func newlyPackagedButtonIsDiscoveredByTimerPointerClickAndNeighbor() throws {
    let scene = Scene()
    scene.toolbarContents = [.unknown, .field, .blank]
    let point = CGPoint(x: 35, y: 185)
    #expect(scene.run(.sample).extra == nil)
    #expect(scene.run(.hover(point)).primary == nil)
    var pack = LanguagePack()
    pack.add("Botão customizado", language: .pt, korean: "맞춤 버튼", key: "custom", kind: .control)
    scene.commands = Commands(application: pack)
    let fresh = try #require(scene.run(.sample).extra)
    #expect(fresh.target.role == .button && fresh.target.match.word.korean == "맞춤 버튼")
    #expect(scene.run(.hover(point)).primary == fresh.target)
    #expect(scene.run(.click(point)).primary == fresh.target)
    #expect(scene.run(.hover(CGPoint(x: 35, y: 160))).extra?.target == fresh.target)
    #expect(scene.run(.sample, prior: fresh).extra == nil)
    scene.windowContents = [.unknown]
    #expect(scene.run(.sample).extra?.group == .window)
}

@Test func immediateSwitchAndThirtySecondRotationWithoutMouseActivity() {
    var schedule = Discovery()
    schedule.configure(pid: 1, onSwitch: true, seconds: 30, now: 0)
    let early = schedule.take(at: 0.05, busy: false, idleFor: 0)
    let activated = schedule.take(at: 0.2, busy: false, idleFor: 0)
    schedule.configure(pid: 1, onSwitch: true, seconds: 30, now: 5)
    let oldEightSecondTick = schedule.take(at: 8.2, busy: false, idleFor: 8)
    let first = schedule.take(at: 30.3, busy: false, idleFor: 30)
    let next = schedule.take(at: 60.4, busy: false, idleFor: 60)
    #expect(!early && activated && !oldEightSecondTick && first && next)
    schedule.configure(pid: 2, onSwitch: true, seconds: 30, now: 61)
    schedule.configure(pid: 3, onSwitch: true, seconds: 30, now: 61.1)
    let transient = schedule.take(at: 61.2, busy: false, idleFor: 0)
    let final = schedule.take(at: 61.3, busy: false, idleFor: 0)
    #expect(!transient && final)
}

@Test func timerRespectsActivityPauseAndIndependentOptions() {
    var schedule = Discovery()
    schedule.configure(pid: 4, onSwitch: false, seconds: 60, now: 10)
    #expect(schedule.due == 70)
    schedule.activity(at: 69.98)
    let moving = schedule.take(at: 70, busy: false, idleFor: 0)
    let busy = schedule.take(at: 70.4, busy: true, idleFor: 0)
    let ready = schedule.take(at: 70.8, busy: false, idleFor: 0)
    let unattended = schedule.take(at: 280, busy: false, idleFor: 210)
    #expect(!moving && !busy && ready && !unattended && schedule.due == 340)
    schedule.configure(pid: nil, onSwitch: true, seconds: 60, now: 281)
    #expect(schedule.due == nil)
    schedule.configure(pid: 4, onSwitch: true, seconds: nil, now: 282)
    let once = schedule.take(at: 282.2, busy: false, idleFor: 0)
    #expect(once && schedule.due == nil)
    schedule.configure(pid: 5, onSwitch: false, seconds: nil, now: 300)
    #expect(schedule.due == nil)
}

@Test func multipleLabelsAreDistinctStableAndShareASingleSlice() throws {
    let scene = Scene()
    let menu = scene.run(.opened(.menu), quantity: 99)
    #expect(menu.extras.count == 3)
    let ids = Set(menu.extras.map { $0.target.id })
    #expect(ids.count == 3)
    #expect(scene.slices == [.menu])
    #expect(!ids.contains(try #require(menu.primary).id))
    var rng = SystemRandomNumberGenerator()
    let retained = Probe(scene, menusOnly: false).examine(.opened(.menu),
        screen: CGRect(x: 0, y: 0, width: 800, height: 600), includeExtra: true,
        existing: menu.extras, previous: ids, quantity: 3, using: &rng)
    #expect(retained.extras.map { $0.target } == menu.extras.map { $0.target })
    #expect(scene.slices == [.menu])
    #expect(scene.run(.opened(.menu), quantity: 2).extras.count == 2)
    #expect(scene.run(.opened(.menu), extra: false, quantity: 3).extras.isEmpty)
    var pack = LanguagePack()
    pack.add("Botão customizado", language: .pt, korean: "맞춤 버튼", key: "custom", kind: .control)
    scene.commands = Commands(application: pack)
    let cues = scene.run(.sample, quantity: 3).extras
    #expect(cues.count == 3 && Set(cues.map { $0.target.id }).count == 3)
}

@Test func automaticSuggestionsNeverFallBackToMenuHeadings() {
    let scene = Scene()
    scene.windowAvailable = false
    #expect(scene.run(.sample).extras.isEmpty)
    #expect(scene.slices.isEmpty && scene.queried.isEmpty)
    scene.windowAvailable = true
    scene.windowContents = [.bar, .menu, .copy, .field]
    #expect(scene.run(.sample).extras.isEmpty)
    #expect(scene.slices == [.window] && scene.queried.isEmpty)
    scene.alien = true
    #expect(scene.run(.sample).extras.isEmpty)
    #expect(scene.slices == [.window] && scene.queried.isEmpty)
}

@Test func anAsynchronousResultMustStillMatchTheVisibleControl() throws {
    let scene = Scene()
    scene.toolbarContents = [.unknown]
    var pack = LanguagePack()
    pack.add("Botão customizado", language: .pt, korean: nil, key: "custom", kind: .control)
    scene.commands = Commands(application: pack)
    #expect(scene.run(.sample).extras.isEmpty)
    let input = try #require(scene.commands.missing.first)
    let frame = try #require(scene.commands.pendingFrames[input])
    let answer = try #require(ModelAnswer("맞춤 버튼", origin: .intelligence))
    scene.commands = Commands(application: pack, translated: [input: answer])
    let late = Interaction<Scene.Item>.translated(frame, input)
    #expect(scene.run(late).extra?.target.match.origin == .intelligence)
    #expect(scene.run(.translated(frame.offsetBy(dx: 0, dy: 25), input)).extras.isEmpty)
    scene.hidden = true
    #expect(scene.run(late).extras.isEmpty)
    scene.hidden = false
    scene.commands = Commands()
    #expect(scene.run(late).extras.isEmpty)
}

@Test func automaticRoundPrefersUnseenLabelsThenTheLowestScore() throws {
    let scene = Scene()
    var progress = ProgressBook()
    let back = try #require(Lexicon.standard.lookup("Voltar")).word.id
    let home = try #require(Lexicon.standard.lookup("Home")).word.id
    progress.move(back, to: .korean)
    let probe = Probe(scene, menusOnly: false, progress: progress)
    var rng = SystemRandomNumberGenerator()
    func select(_ previous: Set<Int>) -> Int? {
        probe.examine(.sample, screen: CGRect(x: 0, y: 0, width: 800, height: 600),
                      includeExtra: true, existing: [], previous: previous, using: &rng).extra?.target.id
    }
    for _ in 0..<20 { #expect(select([]) == home) }
    #expect(select([home]) == back)
    #expect(select([home, back]) == nil)
}

@Test func pendingModelInputMustBeVisibleAndBelongToTheCurrentWindow() throws {
    let scene = Scene()
    scene.toolbarContents = [.unknown]
    var pack = LanguagePack()
    pack.add("Botão customizado", language: .pt, korean: nil, key: "custom", kind: .control)
    scene.commands = Commands(application: pack)
    _ = scene.run(.sample)
    let probe = Probe(scene, menusOnly: false, commands: scene.commands)
    let screen = CGRect(x: 0, y: 0, width: 800, height: 600)
    #expect(probe.visibleMisses(for: .sample, screen: screen).count == 1)
    #expect(probe.visibleMisses(for: .sample, screen: .zero).isEmpty)
    scene.hidden = true
    #expect(probe.visibleMisses(for: .sample, screen: screen).isEmpty)
    scene.hidden = false
    scene.alien = true
    #expect(probe.visibleMisses(for: .sample, screen: screen).isEmpty)
}

@Test func missingActivityDoesNotCauseCatchUpBursts() {
    var clock = Discovery()
    clock.configure(pid: 42, onSwitch: false, seconds: 8, now: 0)
    #expect(clock.due == 30)
    let menuStayedOpen = clock.take(at: 34, busy: true, idleFor: 0)
    #expect(!menuStayedOpen && clock.due == 64)
    let idle = clock.take(at: 500, busy: false, idleFor: 300)
    let tooEarly = clock.take(at: 501, busy: false, idleFor: 0)
    #expect(!idle && !tooEarly && clock.due == 530)
    let next = clock.take(at: 530, busy: false, idleFor: 1)
    #expect(next && clock.due == 560)
}

@Test func checkingAnOpenMenuDoesNotReadTitlesOrTraverseChildren() {
    let scene = Scene()
    let point = CGPoint(x: 15, y: 35)
    #expect(scene.run(.menuCheck(point)).menuVisible == true)
    scene.hidden = true
    #expect(scene.run(.menuCheck(point)).menuVisible == false)
    #expect(scene.queried.isEmpty && scene.slices.isEmpty)
}

@Test func motionAloneCannotStarveALayoutForever() {
    var clock = Discovery()
    clock.configure(pid: 1, onSwitch: true, seconds: 30, now: 0)
    clock.activity(at: 0.14)
    let early = clock.take(at: 0.16, busy: false, idleFor: 0)
    clock.activity(at: 3.8)
    let deferred = clock.take(at: 3.81, busy: false, idleFor: 0)
    #expect(!early && deferred)
}
