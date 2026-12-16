import Foundation
import HangulCore

/// Immutable, copy-on-write snapshot for one AX inspection.
struct Dictionaries: Sendable {
    var application = LanguagePack()
    var system = LanguagePack()
    var context = AppContext.general
    var bundled = LanguagePack()
    var mode = TranslationMode.automatic
    var translated: [TranslationInput: ModelAnswer] = [:]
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

/// The main thread only swaps snapshots. Cancellation and generation checks
/// prevent late results from one program affecting a different program.
final class Translations {
    private let cache = PackCache()
    private var loading: Task<Void, Never>?
    private var translating: Task<Void, Never>?
    private var work = TranslationQueue()
    private var pid: pid_t?
    private var generation = 0
    private(set) var dictionaries = Dictionaries()
    private(set) var ready = false
    var onReady: ((TranslationInput?) -> Void)?

    func activate(_ next: pid_t?, url: URL?, context: AppContext = .general,
                  mode: TranslationMode = .automatic) {
        guard pid != next || mode != dictionaries.mode else { return }
        if mode != dictionaries.mode { work = TranslationQueue() }
        work.switchApp()
        pid = next
        ready = false
        generation &+= 1
        let token = generation
        loading?.cancel()
        translating?.cancel()
        translating = nil
        dictionaries = Dictionaries(mode: mode)
        guard let next else { return }
        loading = Task.detached(priority: .utility) { [weak self, cache] in
            guard var packs = await cache.load(url, pid: next), !Task.isCancelled else { return }
            packs.context = context
            packs.bundled = context.bundled()
            packs.mode = mode
            let snapshot = packs
            await MainActor.run { [weak self] in
                guard let self, self.generation == token else { return }
                self.dictionaries = snapshot
                self.dictionaries.translated = self.work.answers
                self.ready = true
                self.onReady?(nil)
            }
        }
    }

    func fill(_ missing: [TranslationInput]) {
        guard ready, !missing.isEmpty, dictionaries.mode != .disabled else { return }
        work.enqueue(missing, now: ProcessInfo.processInfo.systemUptime)
        startNext()
    }

    private func startNext() {
        guard translating == nil, let input = work.take() else { return }
        let token = generation, mode = dictionaries.mode
        translating = Task.detached(priority: .utility) { [weak self] in
            let answer = await MacModels.answer(input, mode: mode)
            guard !Task.isCancelled else { return }
            await MainActor.run { [weak self] in
                guard let self, self.generation == token else { return }
                self.translating = nil
                self.work.finish(input, answer: answer, now: ProcessInfo.processInfo.systemUptime)
                if answer != nil {
                    self.dictionaries.translated = self.work.answers
                    self.onReady?(input)
                }
                self.startNext()
            }
        }
    }
}
