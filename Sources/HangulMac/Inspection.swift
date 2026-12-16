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
    let existing: Suggestion?
    let previous: Int?
    let dictionaries: Dictionaries

    struct Result: @unchecked Sendable {
        var primary: Target?
        var extra: Suggestion?
        var calls = 0
        var elapsed: TimeInterval = 0
        var missing: [TranslationInput] = []
    }

    func run(system: AXUIElement) -> Result {
        let start = ProcessInfo.processInfo.systemUptime
        let reader = AXReader(system: system, pid: pid)
        let commands = Commands(application: dictionaries.application, system: dictionaries.system,
                                translated: dictionaries.translated)
        let probe = Probe(reader, menusOnly: menusOnly, commands: commands)
        var generator = SystemRandomNumberGenerator()
        let result = probe.examine(trigger, screen: screen, includeExtra: includeExtra,
                                   existing: existing, previous: previous, using: &generator)
        return Result(primary: result.primary, extra: result.extra, calls: reader.calls,
                      elapsed: ProcessInfo.processInfo.systemUptime - start, missing: commands.missing)
    }
}
