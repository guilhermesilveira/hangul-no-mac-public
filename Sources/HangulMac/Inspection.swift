import ApplicationServices
import Foundation
import HangulCore

typealias Trigger = Interaction<AXUIElement>
typealias Suggestion = Neighbor<AXUIElement>

/// Element references cross queues as opaque CF handles. Only the serial
/// worker ever sends AX queries. No live application object is mutated.
struct Inspection: @unchecked Sendable {
    let pid: pid_t
    let trigger: Trigger
    let screen: CGRect
    let menusOnly: Bool
    let includeExtra: Bool
    let existing: [Suggestion]
    let previous: Set<Int>
    let quantity: Int
    let layout: WindowLayout
    let showPractice: Bool
    let progress: ProgressBook
    let dictionaries: Dictionaries
    var useHitHints = true

    struct Result: @unchecked Sendable {
        var primary: Target?
        var extras: [Suggestion] = []
        var calls = 0
        var elapsed: TimeInterval = 0
        var missing: [TranslationInput] = []
        var pendingFrames: [TranslationInput: CGRect] = [:]
        var window: CGRect?
        var practice: Match?
        var menuVisible: Bool?
        var menuFrame: CGRect?

        var menuPoint: CGPoint? {
            let targets = [primary].compactMap { $0 } + extras.map(\.target)
            if let frame = targets.first(where: { $0.role == .menuItem })?.frame {
                return CGPoint(x: frame.minX + 5, y: frame.midY)
            }
            guard let frame = menuFrame, frame.width >= 12, frame.height >= 10 else { return nil }
            return CGPoint(x: frame.minX + 5, y: min(frame.midY, frame.minY + 16))
        }
    }

    func run(system: AXUIElement) -> Result {
        let start = ProcessInfo.processInfo.systemUptime
        let reader = AXReader(system: system, pid: pid)
        let commands = Commands(application: dictionaries.application, system: dictionaries.system,
                                bundled: dictionaries.bundled, context: dictionaries.context,
                                mode: dictionaries.mode, translated: dictionaries.translated)
        let probe = Probe(reader, menusOnly: menusOnly, commands: commands, progress: progress, layout: layout,
                          useHitHints: useHitHints)
        var generator = SystemRandomNumberGenerator()
        let result = probe.examine(trigger, screen: screen, includeExtra: includeExtra,
                                   existing: existing, previous: previous, quantity: quantity, using: &generator)
        let missing = result.missing
        var practice: Match?
        if case .sample = trigger, !menusOnly, showPractice {
            practice = layout.practice(commands: commands, context: dictionaries.context,
                                       previous: previous, progress: progress, using: &generator)
        }
        return Result(primary: result.primary, extras: result.extras, calls: reader.calls,
                      elapsed: ProcessInfo.processInfo.systemUptime - start, missing: missing,
                      pendingFrames: commands.pendingFrames.filter { missing.contains($0.key) },
                      window: result.window, practice: practice, menuVisible: result.menuVisible, menuFrame: result.menuFrame)
    }
}
