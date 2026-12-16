import AppKit
import SwiftUI
import HangulCore

private extension Stage {
    var label: String {
        switch self {
        case .introduction: return "Com apoio"
        case .practice: return "Em prática"
        case .korean: return "Só coreano"
        }
    }
}

private final class PanelState: ObservableObject {
    @Published var vocabulary = false
    @Published var search = ""
    @Published var learnedOnly = false
    @Published var reset = false
    @Published var pairs = ""
    @Published var sample = ""
    @Published var testing = false
    private var task: Task<Void, Never>?

    func cancelTest() {
        task?.cancel()
        task = nil
        testing = false
        sample = ""
    }

    func test(_ mode: TranslationMode) {
        cancelTest()
        testing = true
        task = Task { @MainActor [weak self] in
            let start = ProcessInfo.processInfo.systemUptime
            let answer = await MacModels.answer(.example, mode: mode)
            guard !Task.isCancelled, let self else { return }
            self.testing = false
            let time = Int((ProcessInfo.processInfo.systemUptime - start) * 1000)
            if let answer {
                self.sample = "\(TranslationInput.example.label) → \(answer.korean) · \(answer.origin.label) · \(time) ms"
            } else {
                self.sample = "Sem resultado para este exemplo. Confira a disponibilidade do modelo e dos idiomas acima."
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var preferences: Preferences
    @StateObject private var ui = PanelState()
    private let ink = Color(red: 0.065, green: 0.14, blue: 0.24)
    private let mint = Color(red: 0.62, green: 0.96, blue: 0.88)
    private let sea = Color(red: 0.03, green: 0.29, blue: 0.30)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("한").font(.system(size: 28, weight: .bold))
                    .frame(width: 48, height: 48).foregroundColor(mint)
                    .background(ink, in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hangul no Mac").font(.title2.bold())
                    Text(status).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Seção", selection: $ui.vocabulary) {
                    Text("Ajustes").tag(false)
                    Text("Palavras").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 184)
            }.padding(20)
            Divider()
            if ui.vocabulary { wordsView } else { preferencesView }
            Divider()
            HStack {
                Image(systemName: "lock.shield")
                Text("Tudo local. Sem gravação da tela ou do teclado.").font(.caption)
                Spacer()
                if preferences.trusted {
                    Button(preferences.paused ? "Retomar etiquetas" : "Pausar etiquetas") {
                        preferences.paused.toggle()
                    }
                }
            }.foregroundStyle(.secondary).padding(.horizontal, 20).padding(.vertical, 12)
        }.frame(minWidth: 525, minHeight: 435)
        .alert("Recomeçar todas as palavras?", isPresented: $ui.reset) {
            Button("Cancelar", role: .cancel) {}
            Button("Recomeçar", role: .destructive) { preferences.onReset?() }
        } message: {
            Text("Todas as palavras voltam ao primeiro estágio. Os ajustes ficam como estão.")
        }
    }

    private var status: String {
        if !preferences.trusted { return "Aguardando Acessibilidade" }
        if preferences.paused { return "Etiquetas pausadas" }
        if preferences.menusOnly { return "Apenas menus · sugestões na janela desligadas" }
        if !preferences.discovery && !preferences.onSwitch { return "Sugestões automáticas desligadas" }
        return "Ativo nos outros apps"
    }

    private var preferencesView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !preferences.trusted { permissionView }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Experimente em outra janela").font(.headline)
                    HStack(spacing: 10) {
                        Text("Arquivo").fontWeight(.semibold)
                        Text("파일").foregroundStyle(mint).fontWeight(.semibold)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(ink, in: RoundedRectangle(cornerRadius: 7))
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        Text("Nova Pasta")
                        if preferences.extra {
                            Text("새로운 폴더").foregroundStyle(mint).fontWeight(.semibold)
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(sea, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }.font(.body)
                    Text("Alterne para o Chrome ou o T3 Code. A sugestão verde fica na janela até a próxima troca. Para escolher outra antes disso, use 한 → Sugerir agora.")
                    Text("Ao abrir um menu, a dica fica enquanto ele estiver aberto. Ao clicar em um comando, a confirmação azul dura alguns segundos.")
                    Text("Após quatro encontros, o coreano ganha destaque. Pare sobre ele por mais um segundo para rever o original.")
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                rhythmView
                Divider()
                translationView
                Divider()
                option("Apenas menus", detail: "Limita as etiquetas aos menus que você usa e suspende sugestões automáticas na janela.", binding: $preferences.menusOnly)
                option("Coreano sobre o texto conhecido", detail: "Em menus, cobre o título quando há espaço. Desative para usar sempre uma etiqueta ao lado.", binding: $preferences.inline)
                Text("Feche a janela e procure 한 na barra de menus para pausar ou ajustar o app.").font(.callout).foregroundStyle(.secondary)
                if let window = preferences.lastWindow {
                    Divider()
                    Label("Última busca na janela", systemImage: "macwindow").font(.headline)
                    Text(window.outcome).font(.callout)
                    Text("\(window.calls) consultas AX em \(window.milliseconds, specifier: "%.1f") ms")
                        .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                if let pack = preferences.lastPack {
                    Divider()
                    Label("Recursos de idioma", systemImage: "character.book.closed").font(.headline)
                    Text("\(pack.labels) candidatos no último app · \(pack.bundled) no vocabulário específico · \(pack.system) no macOS\(pack.truncated ? " · leitura parcial" : "")")
                        .font(.callout).monospacedDigit()
                    if let word = preferences.last, let origin = preferences.lastOrigin {
                        Text("\(word.original) → \(word.korean) · \(origin.label)").font(.callout)
                    }
                    Text("Só entram no progresso as etiquetas que você teve tempo de ver.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let last = preferences.lastProbe {
                    Divider()
                    Label("Última consulta de Acessibilidade", systemImage: "speedometer").font(.headline)
                    Text("\(last.calls) consultas AX em \(last.milliseconds, specifier: "%.1f") ms · \(last.matched ? "comando reconhecido" : "sem comando reconhecido")")
                        .font(.callout).monospacedDigit()
                    Text("Apenas a última medição fica na memória enquanto o app está aberto.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var rhythmView: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Ritmo das sugestões", systemImage: "timer").font(.headline)
            HStack {
                Text("Etiquetas verdes por vez").fontWeight(.medium)
                Spacer()
                Picker("Quantidade de sugestões", selection: $preferences.suggestionCount) {
                    ForEach(1...3, id: \.self) { n in Text("\(n)").tag(n) }
                }.labelsHidden().pickerStyle(.segmented).frame(width: 148)
            }
            Text("É o máximo de sugestões simultâneas, além da etiqueta azul do ponteiro. A quantidade depende do espaço livre.")
                .font(.callout).foregroundStyle(.secondary)
            option("Sugerir ao trocar de app", detail: "Ao usar ⌘ Tab ou mudar de aplicativo, mostra uma sugestão assim que a janela estiver pronta.", binding: $preferences.onSwitch)
                .disabled(preferences.menusOnly)
            option("Renovar no mesmo app", detail: "O intervalo indica quando trocar a palavra. A sugestão continua visível entre as trocas. Pausa após três minutos sem atividade.", binding: $preferences.discovery)
                .disabled(preferences.menusOnly)
            HStack {
                Text("Intervalo").fontWeight(.medium)
                Spacer()
                Picker("Intervalo", selection: $preferences.interval) {
                    ForEach(Discovery.intervals, id: \.self) { seconds in
                        Text(seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min").tag(seconds)
                    }
                }.labelsHidden().pickerStyle(.segmented).frame(width: 264)
            }.disabled(preferences.menusOnly || !preferences.discovery)
            option("Cartão de prática", detail: "Se nenhum botão ou aba servir, mostra uma expressão do app em um canto. O cartão se afasta do ponteiro.", binding: $preferences.practice)
                .disabled(preferences.menusOnly)
            option("Sugerir ao apontar e clicar", detail: "Inclui comandos vizinhos do mesmo grupo ou menu.", binding: $preferences.extra)
        }
    }

    private var translationView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Quando faltar a tradução", systemImage: "character.bubble").font(.headline)
            Picker("Tradução local", selection: $preferences.translationMode) {
                Text("Apple Intelligence").tag(TranslationMode.automatic)
                Text("Tradutor da Apple").tag(TranslationMode.translator)
                Text("Só dicionários").tag(TranslationMode.disabled)
            }.labelsHidden().pickerStyle(.segmented)
            Group {
                switch preferences.translationMode {
                case .automatic:
                    Text(MacModels.status).fontWeight(.medium)
                    Text("Usa o modelo do Mac para rótulos sem tradução e títulos curtos de comandos identificáveis. Se faltar o modelo, tenta o Tradutor da Apple para frases dos pacotes.")
                case .translator:
                    Text("Traduz frases dos pacotes de idioma no macOS 26 ou posterior, quando o par de idiomas já está instalado.")
                case .disabled:
                    Text("Usa as traduções prontas do aplicativo, do Hangul e do macOS. Todos os modelos ficam desligados.")
                }
            }.font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if preferences.translationMode != .disabled {
                Text(ui.pairs.isEmpty ? "Conferindo idiomas do Tradutor…" : ui.pairs)
                    .font(.caption).foregroundStyle(.secondary)
                    .task(id: preferences.translationMode) {
                        let value = await MacModels.installedPairs()
                        if !Task.isCancelled { ui.pairs = value }
                    }
                HStack(spacing: 10) {
                    Button(ui.testing ? "Cancelar teste" : "Testar tradução") {
                        if ui.testing { ui.cancelTest() } else { ui.test(preferences.translationMode) }
                    }
                    if ui.testing { ProgressView().controlSize(.small) }
                    Text(ui.sample.isEmpty ? "Usa “\(TranslationInput.example.label)” sem alterar seu progresso." : ui.sample)
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                .id(preferences.translationMode)
                .onDisappear { ui.cancelTest() }
            }
        }
    }

    private var permissionView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Permita a Acessibilidade", systemImage: "accessibility").font(.headline)
            Text("O macOS exige essa permissão para identificar os comandos dos outros apps. Em Privacidade e Segurança → Acessibilidade, ative Hangul no Mac.")
            HStack {
                Button("Pedir permissão…") { preferences.onPermission?() }.buttonStyle(.borderedProminent)
                Button("Abrir Ajustes do Sistema") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Conferir") { preferences.onCheck?() }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .padding(16).background(.blue.opacity(0.09), in: RoundedRectangle(cornerRadius: 14))
    }

    private func option(_ title: String, detail: String, binding: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle(title, isOn: binding).labelsHidden().toggleStyle(.switch)
        }
    }

    private var filteredWords: [Word] {
        (Array(preferences.session.values) + Lexicon.standard.words).filter { word in
            (!ui.learnedOnly || preferences.book.score(word.id) > 0) &&
            (ui.search.isEmpty || word.korean.contains(ui.search) ||
                word.labels.contains(where: { $0.localizedCaseInsensitiveContains(ui.search) }))
        }.sorted {
            if $0.isDiscovered != $1.isDiscovered { return $0.isDiscovered }
            return $0.original.localizedStandardCompare($1.original) == .orderedAscending
        }
    }

    private var wordsView: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                TextField("Buscar em português, inglês ou coreano", text: $ui.search)
                    .textFieldStyle(.roundedBorder)
                Toggle("Só as que já vi", isOn: $ui.learnedOnly)
            }
            let words = filteredWords
            Text("As descobertas desta sessão aparecem primeiro. Ao encerrar, o progresso fica salvo e os rótulos voltam à lista quando reaparecem nos apps.")
                .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            List(words) { word in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(word.original).fontWeight(.medium)
                        Text(word.isDiscovered ? "Descoberta" : word.english)
                            .foregroundStyle(.secondary).font(.caption)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Text(word.korean).font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Picker("Estágio de \(word.original)", selection: Binding(
                        get: { preferences.book.stage(word.id).rawValue },
                        set: { raw in
                            if let stage = Stage(rawValue: raw) { preferences.onMove?(word.id, stage) }
                        }
                    )) {
                        ForEach(Stage.allCases, id: \.rawValue) { value in
                            Text(value.label).tag(value.rawValue)
                        }
                    }.labelsHidden().frame(width: 126)
                }.padding(.vertical, 5)
            }.listStyle(.inset(alternatesRowBackgrounds: true))
            HStack {
                Text("\(words.count) na lista · \(preferences.book.discoveryCount) descobertas com progresso")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Recomeçar tudo…") { ui.reset = true }
            }
        }.padding(20)
    }
}

private extension Origin {
    var label: String {
        switch self {
        case .application: return "Pacote do app"
        case .bundled: return "Vocabulário do app no Hangul"
        case .intelligence: return "Apple Intelligence no Mac"
        case .system: return "Pacote do macOS"
        case .common: return "Vocabulário básico"
        case .onDevice: return "Tradução no Mac"
        }
    }
}
