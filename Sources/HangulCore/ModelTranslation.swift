import Foundation

public enum TranslationMode: String, CaseIterable, Sendable {
    case automatic, translator, disabled
}

/// No app ID, document, shortcut or control identifier enters a prompt.
public struct TranslationInput: Hashable, Sendable {
    public static let example = TranslationInput(label: "Agrupar camadas", language: .pt,
                                                context: .preview, role: .menuItem)
    public let label: String
    public let language: SourceLanguage
    public let context: AppContext
    public let role: Role

    init(label: String, language: SourceLanguage, context: AppContext = .general, role: Role = .other) {
        self.label = label
        self.language = language
        self.context = context
        self.role = role
    }

    public var prompt: String {
        let control: String
        switch role {
        case .menuBarItem, .menuItem: control = "menu command"
        case .checkbox, .radio, .toggle: control = "setting or option"
        case .tab: control = "tab"
        default: control = "button"
        }
        let source = language == .unknown ? "English or Portuguese" : language == .pt ? "Portuguese" : "English"
        return "Localize a \(source) \(control) in a \(context.rawValue) app into Korean. Label in quotes: \"\(label)\""
    }

    /// A missing resource is not permission to translate arbitrary AX content.
    /// Require an actual menu shortcut, or a semantic action ID that confirms
    /// the complete title. Descriptions and titles of tabs are ineligible.
    static func action(_ raw: String, role: Role, context: AppContext, identifier: String?,
                       shortcut: Bool) -> TranslationInput? {
        guard let label = CommandText.clean(raw), (2...38).contains(label.count),
              label.split(separator: " ").count <= 5,
              label.unicodeScalars.allSatisfy({ $0 == " " || $0 == "-" ||
                  ($0.value < 0x0250 && CharacterSet.letters.contains($0)) }) else { return nil }
        if role != .menuItem || !shortcut {
            guard [.button, .menuButton, .checkbox, .toggle, .radio].contains(role),
                  let identifier, identifier.utf8.prefix(129).count <= 128,
                  identifier.allSatisfy({ $0.isASCII && ($0.isLetter || "._-".contains($0)) })
            else { return nil }
            let key = identifier.lowercased().filter(\.isLetter)
            let name = label.folding(options: .diacriticInsensitive, locale: Locale(identifier: "pt_BR"))
                .lowercased().filter(\.isLetter)
            guard ["button", "toolbar", "command", "action", "toggle", "checkbox", "btn"]
                    .contains(where: key.contains), name.count >= 3, key.contains(name) else { return nil }
        }
        return TranslationInput(label: label, language: .unknown, context: context, role: role)
    }
}

public struct ModelAnswer: Sendable, Equatable {
    public let korean: String
    public let origin: Origin

    init?(_ raw: String, origin: Origin) {
        guard let text = CommandText.clean(raw, korean: true), text.count <= 36,
              text.split(separator: " ").count <= 6, !text.contains(":"),
              !text.hasSuffix("입니다"), !text.hasSuffix("습니다"),
              !text.contains("번역 결과") else { return nil }
        self.korean = text
        self.origin = origin
    }
}

public enum LocalTranslation {
    public typealias Engine = (TranslationInput) async -> String?

    /// A fresh on-device model session gets one short command at a time.
    /// Apple Translation can still serve packaged labels with known languages.
    public static func resolve(_ input: TranslationInput, mode: TranslationMode,
                               intelligence: Engine, translator: Engine) async -> ModelAnswer? {
        guard mode != .disabled, !Task.isCancelled else { return nil }
        if mode == .automatic, let text = await intelligence(input),
           let answer = ModelAnswer(text, origin: .intelligence), !Task.isCancelled { return answer }
        guard input.language != .unknown, !Task.isCancelled, let text = await translator(input),
              !Task.isCancelled else { return nil }
        return ModelAnswer(text, origin: .onDevice)
    }
}

/// The worker takes exactly one command at a time. Keep pending work bounded
/// and prefer the latest interaction to old neighbors during a pointer sweep.
public struct TranslationQueue {
    public private(set) var answers: [TranslationInput: ModelAnswer] = [:]
    private var failures: [TranslationInput: TimeInterval] = [:]
    private var queue = [TranslationInput]()
    private var active: TranslationInput?
    public init() {}

    public mutating func enqueue(_ requests: [TranslationInput], now: TimeInterval) {
        for input in requests.prefix(4).reversed() {
            guard input != active, answers[input] == nil,
                  failures[input].map({ now >= $0 }) ?? true else { continue }
            queue.removeAll { $0 == input }
            queue.insert(input, at: 0)
        }
        if queue.count > 8 { queue.removeLast(queue.count - 8) }
    }

    public mutating func take() -> TranslationInput? {
        guard active == nil, !queue.isEmpty else { return nil }
        active = queue.removeFirst()
        return active
    }

    public mutating func finish(_ input: TranslationInput, answer: ModelAnswer?, now: TimeInterval) {
        guard active == input else { return }
        active = nil
        if let answer {
            if answers.count >= 128, let key = answers.keys.first { answers[key] = nil }
            answers[input] = answer
            failures[input] = nil
        } else {
            if failures.count >= 128 { failures.removeAll() }
            failures[input] = now + 60
        }
    }

    public mutating func switchApp() {
        queue.removeAll()
        active = nil
        // Never reuse a non-bundle title in a different app.
        answers = answers.filter { $0.key.language != .unknown }
        failures = failures.filter { $0.key.language != .unknown }
    }
}
