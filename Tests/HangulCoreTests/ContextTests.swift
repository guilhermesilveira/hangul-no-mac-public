import CoreGraphics
import HangulCore
import Testing

/// Synthetic AX adapter. No real Mac window, TCC permission or app is involved.
private final class Scene: ContextReading {
    enum Item: String {
        case bar, menu, open, copy, rename, secret, blank, toolbar, back, icon, unknown, home, field
    }

    var shown = true
    var hidden = false
    var alien = false
    var slices: [Item] = []
    var queried: [Item] = []
    var exhausted: Bool { false }

    func owns(_ node: Item) -> Bool { !alien }
    func same(_ a: Item, _ b: Item) -> Bool { a == b }
    func shownMenu(_ node: Item) -> Item? { shown && node == .bar ? .menu : nil }

    func hit(_ point: CGPoint) -> Item? {
        guard !alien else { return nil }
        switch Int(point.y / 25) {
        case 0: return .bar
        case 1: return hidden ? .blank : .open
        case 2: return hidden ? .blank : .copy
        case 3: return hidden ? .blank : .rename
        case 4: return .secret
        case 5: return .blank
        case 6: return .icon
        case 7: return .unknown
        case 8: return .home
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
        case .toolbar: return [.back, .unknown, .home]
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
             prior: Neighbor<Item>? = nil) -> Resolution<Item> {
        let probe = Probe(self, menusOnly: menusOnly)
        var rng = SystemRandomNumberGenerator()
        return probe.examine(event, screen: CGRect(x: 0, y: 0, width: 800, height: 600),
                             includeExtra: extra, existing: prior, previous: prior?.target.id,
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
