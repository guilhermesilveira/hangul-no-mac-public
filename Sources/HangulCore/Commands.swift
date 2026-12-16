import Foundation

public enum SourceLanguage: String, Hashable, Sendable { case pt, en, unknown }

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

        func sameMeaning(as other: Entry) -> Bool {
            korean == other.korean && kind == other.kind && input.language == other.input.language
        }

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
        // Some bundles ship an empty value or copy the original into ko.
        // Keep that literal for local translation, but reject invalid formats.
        if let korean, translation == nil {
            guard korean.utf8.prefix(129).count <= 128,
                  korean.trimmingCharacters(in: .whitespaces).isEmpty || Lexicon.key(korean) == normalized
            else { return }
        }
        let entry = Entry(input: TranslationInput(label: label, language: language),
                          korean: translation, identifier: key, kind: kind)
        if var bucket = index[normalized] {
            guard !bucket.isEmpty, !bucket.contains(entry) else { return }
            // Repeated resource IDs are common in Chrome. At capacity,
            // collapse equivalent variants before rejecting a new meaning.
            if bucket.count == 12 {
                if bucket.contains(where: { $0.sameMeaning(as: entry) }) { return }
                guard let redundant = bucket.indices.last(where: { i in
                    bucket.prefix(i).contains { $0.sameMeaning(as: bucket[i]) }
                }) else { index[normalized] = []; return }
                bucket.remove(at: redundant)
            }
            bucket.append(entry)
            index[normalized] = bucket
        } else {
            index[normalized] = [entry]
        }
    }

    enum Answer { case absent, ambiguous, found(Entry) }
    func find(_ normalized: String, role: Role, identifier: String?, preferred: String? = nil) -> Answer {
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
        if tied, let preferred, let match = entries.first(where: {
            $0.korean == preferred && $0.rank(role: role, identifier: identifier) == best
        }) { return .found(match) }
        return tied ? .ambiguous : .found(winner)
    }
}

/// One resolver per bounded AX request. Misses are collected for the
/// asynchronous on-device translator, never awaited by the pointer path.
public final class Commands {
    private let application: LanguagePack
    private let system: LanguagePack
    private let bundled: LanguagePack
    private let context: AppContext
    private let mode: TranslationMode
    private let translated: [TranslationInput: ModelAnswer]
    public private(set) var missing: [TranslationInput] = []
    public private(set) var pendingFrames: [TranslationInput: CGRect] = [:]

    public init(application: LanguagePack = LanguagePack(), system: LanguagePack = LanguagePack(),
                bundled: LanguagePack = LanguagePack(), context: AppContext = .general,
                mode: TranslationMode = .automatic, translated: [TranslationInput: ModelAnswer] = [:]) {
        self.application = application
        self.system = system
        self.bundled = bundled
        self.context = context
        self.mode = mode
        self.translated = translated
    }

    func navigationLabel(_ text: String) -> String? {
        guard context == .browser, let word = Lexicon.standard.lookup(text)?.word,
              ["Back", "Forward"].contains(word.english) else { return nil }
        return word.korean
    }

    public func lookup(_ text: String, role: Role, identifier: String? = nil,
                       title: Bool = false, shortcut: Bool = false, frame: CGRect? = nil,
                       allowModel: Bool = true, toolbar: Bool = false) -> Match? {
        guard role.isControl, let normalized = Lexicon.key(text) else { return nil }
        var pending: TranslationInput?
        for (pack, origin) in [(application, Origin.application), (bundled, .bundled), (system, .system)] {
            let preferred = toolbar && role == .button && origin == .application ? navigationLabel(text) : nil
            switch pack.find(normalized, role: role, identifier: identifier, preferred: preferred) {
            case .ambiguous: return nil
            case .absent: continue
            case .found(let entry):
                if let korean = entry.korean { return match(entry.input, korean, origin) }
                if pending == nil {
                    pending = TranslationInput(label: entry.input.label, language: entry.input.language,
                                               context: context, role: role)
                }
            }
        }
        if let common = Lexicon.standard.lookup(text) { return common }
        guard allowModel, mode != .disabled else { return nil }
        if pending == nil, mode == .automatic, title {
            pending = TranslationInput.action(text, role: role, context: context,
                                              identifier: identifier, shortcut: shortcut)
        }
        guard let pending else { return nil }
        if let answer = translated[pending] {
            return match(pending, answer.korean, answer.origin)
        }
        if missing.count < 4 && !missing.contains(pending) {
            missing.append(pending)
            pendingFrames[pending] = frame
        }
        return nil
    }

    private func match(_ input: TranslationInput, _ korean: String, _ origin: Origin) -> Match {
        Match(word: .localized(input.label, language: input.language, korean: korean),
              label: input.label, origin: origin)
    }
}
