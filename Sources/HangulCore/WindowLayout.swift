import Foundation

/// Only the named desktop client may expose its own shell as AXWebArea.
/// In Chrome the page is not an application toolbar.
public enum WindowLayout: Sendable {
    case standard, chromium, t3

    public init(bundleID: String?) {
        switch bundleID?.lowercased() {
        case T3Catalog.bundleID: self = .t3
        case "com.google.chrome", "com.google.chrome.beta", "com.google.chrome.canary",
             "org.chromium.chromium", "com.brave.browser", "com.microsoft.edgemac": self = .chromium
        default: self = .standard
        }
    }

    /// Hints for AX hit testing, in points relative to the window. These
    /// are never label positions. The app must confirm an enabled control,
    /// its entire name, actual bounds, owner, and a hit at its own center.
    func hints<R: RandomNumberGenerator>(in frame: CGRect, using rng: inout R) -> [CGPoint] {
        guard frame.width >= 320, frame.height >= 160 else { return [] }
        let points: [(CGFloat, CGFloat)]
        switch self {
        case .standard: return []
        case .chromium:
            // Try two different controls first. Reserve the last hit test
            // for the usual center of Reload, even in a sparse toolbar.
            let choices: [(CGFloat, CGFloat)] = [(20, 63), (frame.width - 90, 63), (90, 55),
                                                 (frame.width - 55, 62), (frame.width - 24, 21), (133, 62)]
            points = Array(choices.shuffled(using: &rng).prefix(2)) + [(89, 63)]
        case .t3:
            let choices: [(CGFloat, CGFloat)] = [(101, 22), (frame.width - 26, 22), (frame.width - 68, 22),
                                                 (26, frame.height - 24), (frame.width - 36, frame.height - 38),
                                                 (218, 23), (22, 63), (frame.width - 105, 22)]
            points = Array(choices.shuffled(using: &rng).prefix(3))
        }
        return points.map { CGPoint(x: frame.minX + $0.0, y: frame.minY + $0.1) }
    }

    public func practice<R: RandomNumberGenerator>(commands: Commands, context: AppContext,
                                                 previous: Set<Int>, progress: ProgressBook,
                                                 using rng: inout R) -> Match? {
        // The detached card never uses an observed title, tab or document.
        // These are action names, looked up against the current local catalog.
        let names: [String]
        switch self {
        case .chromium:
            names = ["Nova guia", "Recarregar esta página", "Downloads", "Extensões", "Avançar",
                     "Voltar", "Ver informações do site", "Pesquisar favoritos", "Mais opções", "Início",
                     "Adicionar esta guia aos favoritos", "Parar de carregar esta página"]
        case .t3:
            names = ["Nova thread", "Abrir terminal", "Abrir no editor", "Alternar barra lateral",
                     "Escolher modelo", "Adicionar projeto", "Anexar arquivos", "Pesquisar threads",
                     "Alterações", "Novo terminal", "Abrir navegador", "Revisar alterações", "Arquivos",
                     "Mostrar terminal", "Abrir configurações", "Copiar mensagem"]
        case .standard:
            names = context.phrases.split(separator: "\n").compactMap { line in
                line.split(separator: "|").first.map(String.init)
            }
        }
        let generic = ["Buscar", "Copiar", "Colar", "Adicionar", "Compartilhar", "Cancelar", "Voltar", "Mais"]
        for list in [names, generic] {
            let options = list.compactMap { commands.lookup($0, role: .button, allowModel: false) }
                .filter { !previous.contains($0.word.id) && $0.label.count <= 34 }
            if let choice = options.shuffled(using: &rng).min(by: {
                progress.score($0.word.id) < progress.score($1.word.id)
            }) { return choice }
        }
        return nil
    }
}
