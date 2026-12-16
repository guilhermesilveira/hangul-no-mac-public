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
        return "Ativo nos outros apps"
    }

    private var preferencesView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !preferences.trusted { permissionView }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Experimente no Finder").font(.headline)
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
                    Text("Pare sobre um botão ou abra o menu Arquivo. A etiqueta azul acompanha você. A verde sugere outro comando visível.")
                    Text("O Hangul procura a tradução do próprio app e usa os recursos do macOS e o vocabulário básico como apoio.")
                    Text("Após quatro encontros, o coreano ganha destaque. Pare sobre ele por mais um segundo para rever o original.")
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16).background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
                option("Apenas menus", detail: "Desative para incluir botões, abas e controles de barras de ferramentas.", binding: $preferences.menusOnly)
                option("Descobrir na janela ativa", detail: "A cada 8 segundos, se houve atividade, procura um controle visível para sugerir. A pausa e o modo Apenas menus suspendem a busca.", binding: $preferences.discovery)
                    .disabled(preferences.menusOnly)
                option("Uma palavra extra", detail: "Sorteia outro comando visível ao lado do que você está usando.", binding: $preferences.extra)
                option("Coreano sobre o texto conhecido", detail: "Em menus, cobre o título quando há espaço. Desative para usar sempre uma etiqueta ao lado.", binding: $preferences.inline)
                Text("Feche a janela e procure 한 na barra de menus para pausar ou ajustar o app.").font(.callout).foregroundStyle(.secondary)
                if let pack = preferences.lastPack {
                    Divider()
                    Label("Recursos de idioma", systemImage: "character.book.closed").font(.headline)
                    Text("\(pack.labels) rótulos candidatos no último app · \(pack.system) no macOS\(pack.truncated ? " · leitura parcial" : "")")
                        .font(.callout).monospacedDigit()
                    if let word = preferences.last, let origin = preferences.lastOrigin {
                        Text("\(word.original) → \(word.korean) · \(origin.label)").font(.callout)
                    }
                    Text("Só entram no progresso as etiquetas que você teve tempo de ver. Se um rótulo do pacote vier sem coreano, o macOS 26 ou posterior pode traduzi-lo com os idiomas já instalados.")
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
        case .system: return "Pacote do macOS"
        case .common: return "Vocabulário básico"
        case .onDevice: return "Tradução no Mac"
        }
    }
}
