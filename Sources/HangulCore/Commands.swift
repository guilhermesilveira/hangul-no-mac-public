import Foundation

public enum SourceLanguage: String, Hashable, Sendable { case pt, en }

/// Only sourced from a shipped language table. No AX title is forwarded to a
/// model, even for a menu item or button that looks like a short command.
public struct TranslationInput: Hashable, Sendable {
    public let label: String
    public let language: SourceLanguage
}

/// Localized UI resources can also contain document templates, diagnostics,
/// placeholders or markup. Keep only short, literal, whole labels.
enum CommandText {
    private static let allowed = CharacterSet.letters.union(.nonBaseCharacters)
        .union(CharacterSet(charactersIn: " -‑–+&'’():,0123456789°"))
    static func clean(_ raw: String, korean: Bool = false) -> String? {
        guard raw.utf8.prefix(129).count <= 128 else { return nil }
        var text = raw.trimmingCharacters(in: .whitespaces)
        if text.hasSuffix("…") { text.removeLast() }
        else if text.hasSuffix("...") { text.removeLast(3) }
        guard !text.isEmpty, text.count <= 56, text.split(separator: " ").count <= 8,
              text.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        if korean {
            guard text.unicodeScalars.contains(where: { (0xac00...0xd7a3).contains($0.value) }) else { return nil }
        } else {
            guard text.unicodeScalars.contains(where: { $0.value < 0x0250 && CharacterSet.letters.contains($0) })
            else { return nil }
        }
        return text
    }

    // NSLocalizedString often uses a literal English key without shipping a
    // separate English table. Never expose an opaque key such as 42.title.
    static func looksLikeSource(_ key: String) -> Bool {
        guard key.utf8.prefix(61).count <= 60, key.first?.isUppercase == true,
              key.contains(where: \.isLowercase),
              key.allSatisfy({ $0.isASCII && ($0.isLetter || $0 == " " || $0 == "-") })
        else { return false }
        return key.split(whereSeparator: { $0 == " " || $0 == "-" }).allSatisfy { part in
            part.dropFirst().allSatisfy(\.isLowercase)
        }
    }
}

/// A reverse index for one app. The localization key has meaning only inside
/// its table. Pair the languages there, then disambiguate by AX ID and role.
public struct LanguagePack: Sendable {
    enum Kind: Sendable {
        case menu, control, generic
        init(table: String) {
            let name = table.lowercased()
            if name.contains("menu") { self = .menu }
            else if ["toolbar", "button", "panel", "dialog", "preferences", "sidebar", "inspector", "tabview"]
                .contains(where: name.contains) { self = .control }
            else { self = .generic }
        }
    }

    struct Entry: Equatable, Sendable {
        let input: TranslationInput
        let korean: String?
        let identifier: String
        let kind: Kind

        func rank(role: Role, identifier ax: String?) -> Int {
            let context = kind == .generic ? 1 : 2
            if kind != .generic && (kind == .menu) != role.isMenuControl { return 0 }
            if let ax, !ax.isEmpty, ax.utf8.prefix(161).count <= 160,
               identifier == ax || identifier == ax + ".title" || identifier == ax + ".label" ||
               identifier == ax + ".accessibilityLabel" { return 3 + context }
            return context
        }
    }

    // Empty bucket is an overflow marker. Do not resolve an ambiguous label
    // from a prefix of a long list of possible translations.
    private var index: [String: [Entry]] = [:]
    public var count: Int { index.count }
    public internal(set) var bytesRead = 0
    public internal(set) var filesRead = 0
    public internal(set) var truncated = false
    public init() {}

    mutating func add(_ source: String, language: SourceLanguage, korean: String?,
                      key: String, kind: Kind) {
        guard let label = CommandText.clean(source), let normalized = Lexicon.key(label),
              !key.isEmpty, key.utf8.prefix(161).count <= 160 else { return }
        let translation = korean.flatMap { CommandText.clean($0, korean: true) }
        // A variable, missing glyph or untranslated value isn't a Korean pair.
        guard korean == nil || translation != nil else { return }
        let entry = Entry(input: TranslationInput(label: label, language: language),
                          korean: translation, identifier: key, kind: kind)
        if var bucket = index[normalized] {
            guard !bucket.isEmpty, !bucket.contains(entry) else { return }
            if bucket.count == 12 { index[normalized] = []; return }
            bucket.append(entry)
            index[normalized] = bucket
        } else {
            index[normalized] = [entry]
        }
    }

    enum Answer { case absent, ambiguous, found(Entry) }
    func find(_ normalized: String, role: Role, identifier: String?) -> Answer {
        guard let entries = index[normalized] else { return .absent }
        guard !entries.isEmpty else { return .ambiguous }
        var best = 0
        var winner: Entry?
        var tied = false
        for entry in entries {
            let rank = entry.rank(role: role, identifier: identifier)
            guard rank > 0, rank >= best else { continue }
            if rank > best || (winner?.korean == nil && entry.korean != nil) {
                best = rank
                winner = entry
                tied = false
            } else if entry.korean != nil && winner?.korean != entry.korean {
                tied = true
            }
        }
        guard let winner else { return .absent }
        return tied ? .ambiguous : .found(winner)
    }
}

/// One resolver per bounded AX request. Misses are collected for the
/// asynchronous on-device translator, never awaited by the pointer path.
public final class Commands {
    private let application: LanguagePack
    private let system: LanguagePack
    private let translated: [TranslationInput: String]
    public private(set) var missing: [TranslationInput] = []

    public init(application: LanguagePack = LanguagePack(), system: LanguagePack = LanguagePack(),
                translated: [TranslationInput: String] = [:]) {
        self.application = application
        self.system = system
        self.translated = translated
    }

    public func lookup(_ text: String, role: Role, identifier: String? = nil) -> Match? {
        guard role.isControl, let normalized = Lexicon.key(text) else { return nil }
        var pending: TranslationInput?
        for (pack, origin) in [(application, Origin.application), (system, Origin.system)] {
            switch pack.find(normalized, role: role, identifier: identifier) {
            case .ambiguous: return nil
            case .absent: continue
            case .found(let entry):
                if let korean = entry.korean { return match(entry.input, korean, origin) }
                if pending == nil { pending = entry.input }
            }
        }
        if let common = Lexicon.standard.lookup(text) { return common }
        guard let pending else { return nil }
        if let ko = translated[pending], let clean = CommandText.clean(ko, korean: true) {
            return match(pending, clean, .onDevice)
        }
        if missing.count < 4 && !missing.contains(pending) { missing.append(pending) }
        return nil
    }

    private func match(_ input: TranslationInput, _ korean: String, _ origin: Origin) -> Match {
        Match(word: .localized(input.label, language: input.language, korean: korean),
              label: input.label, origin: origin)
    }
}
