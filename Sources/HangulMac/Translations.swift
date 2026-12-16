import Foundation
import HangulCore
#if canImport(Translation) && compiler(>=6.2)
import Translation
#endif

/// Immutable, copy-on-write snapshot for one AX inspection.
struct Dictionaries: Sendable {
    var application = LanguagePack()
    var system = LanguagePack()
    var translated: [TranslationInput: String] = [:]
}

/// One utility worker for disk access, independent of the AX mailbox. A short
/// cache handles Cmd-Tab without keeping an index of every installed app.
private actor PackCache {
    private var system: LanguagePack?
    private var recent: [(url: URL, pid: pid_t, pack: LanguagePack)] = []

    func load(_ url: URL?, pid: pid_t) -> Dictionaries? {
        guard !Task.isCancelled else { return nil }
        if system == nil {
            let built = LanguagePack.appKit { Task.isCancelled }
            guard !Task.isCancelled else { return nil }
            system = built
        }
        var dictionaries = Dictionaries()
        if let system { dictionaries.system = system }
        guard let url else { return dictionaries }
        if let old = recent.firstIndex(where: { $0.url == url && $0.pid == pid }) {
            dictionaries.application = recent.remove(at: old).pack
        } else {
            dictionaries.application = LanguagePack.application(at: url) { Task.isCancelled }
            guard !Task.isCancelled else { return nil }
        }
        recent.insert((url, pid, dictionaries.application), at: 0)
        if recent.count > 2 { recent.removeLast() }
        return dictionaries
    }
}

private enum Offline {
    static func translate(_ requests: [TranslationInput]) async -> [TranslationInput: String] {
        var result: [TranslationInput: String] = [:]
        #if canImport(Translation) && compiler(>=6.2)
        if #available(macOS 26, *) {
            let korean = Locale.Language(identifier: "ko")
            for language in Set(requests.map(\.language)) {
                if Task.isCancelled { break }
                let source = Locale.Language(identifier: language.rawValue)
                let availability = LanguageAvailability()
                guard await availability.status(from: source, to: korean) == .installed,
                      !Task.isCancelled else { continue }
                // This initializer can only use models already on the Mac.
                let session = TranslationSession(installedSource: source, target: korean)
                for input in requests where input.language == language {
                    if Task.isCancelled { session.cancel(); break }
                    result[input] = try? await session.translate(input.label).targetText
                }
            }
        }
        #endif
        return result
    }
}

/// The main thread only swaps snapshots. Cancellation and generation checks
/// prevent late results from one program affecting a different program.
final class Translations {
    private let cache = PackCache()
    private var loading: Task<Void, Never>?
    private var translating: Task<Void, Never>?
    private var attempted = Set<TranslationInput>()
    private var pid: pid_t?
    private var generation = 0
    private(set) var dictionaries = Dictionaries()
    private(set) var ready = false
    var onReady: (() -> Void)?

    func activate(_ next: pid_t?, url: URL?) {
        guard pid != next else { return }
        pid = next
        ready = false
        generation &+= 1
        let token = generation
        loading?.cancel()
        translating?.cancel()
        translating = nil
        attempted.removeAll()
        dictionaries = Dictionaries()
        guard let next else { return }
        loading = Task.detached(priority: .utility) { [weak self, cache] in
            guard let snapshot = await cache.load(url, pid: next), !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.generation == token else { return }
                self.dictionaries = snapshot
                self.ready = true
                self.onReady?()
            }
        }
    }

    func fill(_ missing: [TranslationInput]) {
        guard pid != nil, !missing.isEmpty, translating == nil else { return }
        let batch = Array(missing.filter { !attempted.contains($0) }.prefix(4))
        guard !batch.isEmpty else { return }
        if attempted.count + batch.count > 128 {
            attempted.removeAll()
            dictionaries.translated.removeAll()
        }
        attempted.formUnion(batch)
        let token = generation
        translating = Task.detached(priority: .utility) { [weak self] in
            let results = await Offline.translate(batch)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.generation == token else { return }
                self.translating = nil
                if !results.isEmpty {
                    self.dictionaries.translated.merge(results) { _, new in new }
                    self.onReady?()
                }
            }
        }
    }
}
