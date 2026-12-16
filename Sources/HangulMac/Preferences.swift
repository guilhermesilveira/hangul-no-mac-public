import Combine
import Foundation
import HangulCore

final class Preferences: ObservableObject {
    private enum Key {
        static let progress = "words-v1"
        static let menus = "menus-only"
        static let extra = "one-more"
        static let inline = "inline-when-ready"
        static let paused = "paused"
    }

    private let storage = UserDefaults.standard
    @Published private(set) var book: ProgressBook
    @Published var trusted = false
    @Published var last: Word?
    // Ephemeral snapshot for testing on the destination machine. No log.
    var lastProbe: (calls: Int, milliseconds: Double, matched: Bool)?
    @Published var paused: Bool { didSet { change(Key.paused, paused) } }
    @Published var menusOnly: Bool { didSet { change(Key.menus, menusOnly) } }
    @Published var extra: Bool { didSet { change(Key.extra, extra) } }
    @Published var inline: Bool { didSet { change(Key.inline, inline) } }
    var onChange: (() -> Void)?
    var onMove: ((Int, Stage) -> Void)?
    var onReset: (() -> Void)?
    var onPermission: (() -> Void)?
    var onCheck: (() -> Void)?

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [Key.extra: true, Key.inline: true])
        self.book = ProgressBook(saved: defaults.data(forKey: Key.progress))
        self.paused = defaults.bool(forKey: Key.paused)
        self.menusOnly = defaults.bool(forKey: Key.menus)
        self.extra = defaults.bool(forKey: Key.extra)
        self.inline = defaults.bool(forKey: Key.inline)
    }

    private func change(_ key: String, _ value: Bool) {
        storage.set(value, forKey: key)
        onChange?()
    }

    func save(_ newBook: ProgressBook) {
        let data = newBook.data
        guard data != book.data else { return }
        book = newBook
        storage.set(data, forKey: Key.progress)
    }
}
