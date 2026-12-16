import Combine
import Foundation
import HangulCore

final class Preferences: ObservableObject {
    private enum Key {
        static let progress = "words-v1"
        static let discovered = "discovered-scores-v2"
        static let discovery = "window-sampling"
        static let translation = "translation-mode"
        static let suggestions = "number-of-suggestions"
        static let interval = "suggestion-seconds"
        static let onSwitch = "suggest-on-activation"
        static let practice = "practice-without-anchor"
        static let menus = "menus-only"
        static let extra = "one-more"
        static let inline = "inline-when-ready"
        static let paused = "paused"
    }

    private let storage = UserDefaults.standard
    @Published private(set) var book: ProgressBook
    @Published var trusted = false
    @Published var last: Word?
    @Published private(set) var session: [Int: Word] = [:]
    var lastOrigin: Origin?
    var lastPack: (labels: Int, system: Int, bundled: Int, truncated: Bool)?
    // Ephemeral snapshot for testing on the destination machine. No log.
    var lastProbe: (calls: Int, milliseconds: Double, matched: Bool)?
    var lastWindow: (calls: Int, milliseconds: Double, outcome: String)?
    @Published var paused: Bool { didSet { change(Key.paused, paused) } }
    @Published var menusOnly: Bool { didSet { change(Key.menus, menusOnly) } }
    @Published var extra: Bool { didSet { change(Key.extra, extra) } }
    @Published var discovery: Bool { didSet { change(Key.discovery, discovery) } }
    @Published var translationMode: TranslationMode { didSet { change(Key.translation, translationMode.rawValue) } }
    @Published var suggestionCount: Int { didSet { change(Key.suggestions, suggestionCount) } }
    @Published var interval: Int { didSet { change(Key.interval, interval) } }
    @Published var onSwitch: Bool { didSet { change(Key.onSwitch, onSwitch) } }
    @Published var practice: Bool { didSet { change(Key.practice, practice) } }
    @Published var inline: Bool { didSet { change(Key.inline, inline) } }
    var onChange: (() -> Void)?
    var onMove: ((Int, Stage) -> Void)?
    var onReset: (() -> Void)?
    var onPermission: (() -> Void)?
    var onCheck: (() -> Void)?

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [Key.extra: true, Key.inline: true, Key.discovery: true, Key.practice: true,
                                     Key.interval: Discovery.defaultSeconds, Key.suggestions: 1])
        self.translationMode = TranslationMode(rawValue: defaults.string(forKey: Key.translation) ?? "") ?? .automatic
        self.suggestionCount = min(3, max(1, defaults.integer(forKey: Key.suggestions)))
        let seconds = defaults.integer(forKey: Key.interval)
        self.interval = Discovery.intervals.contains(seconds) ? seconds : Discovery.defaultSeconds
        self.onSwitch = defaults.object(forKey: Key.onSwitch) as? Bool ?? defaults.bool(forKey: Key.discovery)
        self.book = ProgressBook(saved: defaults.data(forKey: Key.progress),
                                 discovered: defaults.data(forKey: Key.discovered))
        self.discovery = defaults.bool(forKey: Key.discovery)
        self.practice = defaults.bool(forKey: Key.practice)
        self.paused = defaults.bool(forKey: Key.paused)
        self.menusOnly = defaults.bool(forKey: Key.menus)
        self.extra = defaults.bool(forKey: Key.extra)
        self.inline = defaults.bool(forKey: Key.inline)
    }

    private func change(_ key: String, _ value: Any) {
        storage.set(value, forKey: key)
        onChange?()
    }

    func save(_ newBook: ProgressBook) {
        let data = newBook.data
        let baselineChanged = data != book.data
        let discoveredChanged = book.discovered != newBook.discovered
        guard baselineChanged || discoveredChanged else { return }
        book = newBook
        if baselineChanged { storage.set(data, forKey: Key.progress) }
        if discoveredChanged { storage.set(book.discovered, forKey: Key.discovered) }
    }

    func remember(_ match: Match, primary: Bool) {
        let word = match.word
        if word.isDiscovered, session[word.id] != word { session[word.id] = word }
        if primary {
            if last != word { last = word }
            lastOrigin = match.origin
        }
    }

    func clearSession() {
        session.removeAll()
        last = nil
        lastOrigin = nil
    }
}
