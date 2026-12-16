import Foundation
import CryptoKit

public struct Word: Equatable, Sendable, Identifiable {
    public let id: Int
    public let portuguese: String
    public let english: String
    public let korean: String
    public let labels: [String]

    // A newly encountered Korean expression has the same ID in every app
    // and in either source language. Reserve the low range for v1 offsets.
    static func localized(_ label: String, language: SourceLanguage, korean: String) -> Word {
        if let known = Lexicon.standard.lookup(label)?.word, known.korean == korean { return known }
        let digest = SHA256.hash(data: Data(korean.precomposedStringWithCanonicalMapping.utf8))
        let bits = digest.prefix(8).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        let id = Int(bits & 0x3fff_ffff_ffff_ffff) | dynamicStart
        return Word(id: id, portuguese: language == .pt ? label : "",
                    english: language != .pt ? label : "", korean: korean, labels: [label])
    }

    static let dynamicStart = 1 << 62
    public var isDiscovered: Bool { id >= Self.dynamicStart }
    public var original: String { portuguese.isEmpty ? english : portuguese }
}

public enum Origin: Sendable {
    case application, bundled, system, common, onDevice, intelligence
}

public struct Match: Equatable, Sendable {
    public let word: Word
    public let label: String
    public let origin: Origin

    init(word: Word, label: String, origin: Origin = .common) {
        self.word = word
        self.label = label
        self.origin = origin
    }

    // Keep the original wording of consequential actions and automatic
    // translations visible, even after the Korean expression is familiar.
    private static let preserve: Set<Substring> = [
        "apagar", "excluir", "destruir", "esvaziar", "remover", "pagar", "comprar",
        "enviar", "publicar", "autorizar", "permitir", "aplicar", "instalar", "substituir",
        "delete", "erase", "destroy", "empty", "remove", "pay", "buy", "purchase",
        "send", "publish", "authorize", "allow", "apply", "install", "replace"
    ]

    var mayCoverOriginal: Bool {
        guard origin != .onDevice, origin != .intelligence,
              let first = label.lowercased().split(separator: " ").first
        else { return false }
        return !Self.preserve.contains(first)
    }
}

public struct Lexicon: Sendable {
    public static let standard = Lexicon()
    public let words: [Word]
    private let index: [String: Match]

    private init() {
        var items = [Word]()
        var aliases = [String: Match]()
        for row in Self.rows.split(separator: "\n") {
            let fields = row.split(separator: "|").map(String.init)
            precondition(fields.count >= 3)
            let labels = [fields[0], fields[1]] + fields.dropFirst(3)
            let word = Word(id: items.count, portuguese: fields[0], english: fields[1],
                            korean: fields[2], labels: labels)
            items.append(word)
            for label in labels {
                guard let key = Self.key(label) else { preconditionFailure("Invalid entry \(label)") }
                if let earlier = aliases[key] {
                    precondition(earlier.word.id == word.id, "Ambiguous control \(label)")
                } else {
                    aliases[key] = Match(word: word, label: label)
                }
            }
        }
        words = items
        index = aliases
    }

    public func lookup(_ text: String) -> Match? {
        guard let key = Self.key(text) else { return nil }
        return index[key]
    }

    // Reject user input, interpolated filenames, menu actions with a selection,
    // long labels and multiline content. Never split phrases into loose words.
    static func key(_ raw: String) -> String? {
        guard raw.utf8.prefix(129).count <= 128,
              !raw.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) })
        else { return nil }
        var label = raw.trimmingCharacters(in: .whitespaces)
        if label.hasSuffix("…") { label.removeLast() }
        else if label.hasSuffix("...") { label.removeLast(3) }
        guard !label.isEmpty else { return nil }
        return label.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
    }

    // v1 storage uses the row number as the byte offset. Append only.
    // PT-BR | EN | KO | additional exact aliases, if any.
    private static let rows = """
    Abrir|Open|열기
    Arquivo|File|파일|Ficheiro
    Editar|Edit|편집
    Visualizar|View|보기|Exibir|Ver
    Ir|Go|이동
    Janela|Window|윈도우
    Ajuda|Help|도움말
    Novo|New|새로 만들기|Nova
    Novo Documento|New Document|새로운 문서
    Nova Janela|New Window|새로운 윈도우
    Nova Janela do Finder|New Finder Window|새로운 Finder 윈도우
    Nova Pasta|New Folder|새로운 폴더
    Nova Aba|New Tab|새로운 탭|Novo Separador|Nova Guia
    Abrir com|Open With|다음으로 열기
    Abrir em Nova Janela|Open in New Window|새로운 윈도우에서 열기
    Abrir em Nova Aba|Open in New Tab|새로운 탭에서 열기|Abrir em Nova Guia
    Abrir Recentes|Open Recent|최근 사용 열기|Abrir Recente
    Abrir Arquivo|Open File|파일 열기
    Abrir Pasta|Open Folder|폴더 열기
    Salvar|Save|저장|Guardar
    Salvar Como|Save As|다음으로 저장|Guardar como
    Duplicar|Duplicate|복제
    Renomear|Rename|이름 변경|Alterar Nome
    Fechar|Close|닫기
    Fechar Janela|Close Window|윈도우 닫기
    Fechar Aba|Close Tab|탭 닫기|Fechar Guia
    Compartilhar|Share|공유
    Imprimir|Print|프린트
    Exportar|Export|내보내기
    Importar|Import|가져오기
    Exportar como PDF|Export as PDF|PDF로 내보내기
    Configurar Página|Page Setup|페이지 설정
    Propriedades|Properties|속성
    Obter Informações|Get Info|정보 가져오기
    Mostrar Inspetor|Show Inspector|인스펙터 보기
    Visualização Rápida|Quick Look|훑어보기
    Mostrar no Finder|Show in Finder|Finder에서 보기|Reveal in Finder
    Mostrar Original|Show Original|원본 보기
    Criar Atalho|Make Alias|가상본 만들기
    Comprimir|Compress|압축
    Desfazer|Undo|실행 취소
    Refazer|Redo|실행 복귀
    Cortar|Cut|오려두기|Recortar
    Copiar|Copy|복사
    Colar|Paste|붙여넣기
    Colar e Combinar Estilo|Paste and Match Style|붙여넣고 스타일 일치시킴|Colar e Adequar Estilo
    Copiar Link|Copy Link|링크 복사|Copiar Endereço do Link|Copy Link Address
    Selecionar Tudo|Select All|전체 선택
    Desmarcar Tudo|Deselect All|전체 선택 해제|Desselecionar Tudo
    Selecionar|Select|선택
    Buscar|Search|검색|Pesquisar|Busca|Pesquisa
    Localizar|Find|찾기|Encontrar
    Localizar Próxima|Find Next|다음 찾기|Localizar Próximo|Buscar Seguinte|Buscar Próximo
    Localizar Anterior|Find Previous|이전 찾기|Buscar Anterior
    Substituir|Replace|대치
    Buscar e Substituir|Find and Replace|찾기 및 대치|Localizar e Substituir
    Ortografia e Gramática|Spelling and Grammar|맞춤법 및 문법
    Substituições|Substitutions|대체
    Transformações|Transformations|변환
    Fala|Speech|말하기
    Começar a Falar|Start Speaking|말하기 시작|Iniciar Fala
    Parar de Falar|Stop Speaking|말하기 중단
    Formato|Format|포맷|Formatar
    Fonte|Font|서체
    Fontes|Fonts|서체 목록
    Mostrar Fontes|Show Fonts|서체 보기
    Negrito|Bold|볼드체
    Itálico|Italic|이탤릭체
    Sublinhado|Underline|밑줄|Sublinhar
    Texto|Text|텍스트
    Estilo|Style|스타일
    Cor|Color|색상|Colour
    Mostrar Cores|Show Colors|색상 보기
    Alinhar à Esquerda|Align Left|왼쪽 정렬
    Alinhar à Direita|Align Right|오른쪽 정렬
    Centralizar|Center|가운데 정렬|Centre
    Inserir|Insert|삽입
    Tabela|Table|표
    Lista|List|목록
    Linha|Line|줄
    Coluna|Column|열
    Página|Page|페이지
    Documento|Document|문서
    Zoom|Zoom|확대/축소
    Ampliar|Zoom In|확대|Aumentar Zoom|Mais Zoom
    Reduzir|Zoom Out|축소|Diminuir Zoom|Menos Zoom
    Tamanho Real|Actual Size|실제 크기|Tamanho Original
    Ajustar à Janela|Fit to Window|윈도우에 맞추기
    Minimizar|Minimize|최소화|Minimise
    Maximizar|Maximize|최대화|Maximise
    Entrar em Tela Cheia|Enter Full Screen|전체 화면 시작|Enter Fullscreen
    Sair da Tela Cheia|Exit Full Screen|전체 화면 종료|Exit Fullscreen
    Tela Cheia|Full Screen|전체 화면|Fullscreen
    Mostrar Tudo|Show All|모두 보기
    Ocultar Outros|Hide Others|기타 가리기
    Trazer Todas para a Frente|Bring All to Front|모두 앞으로 가져오기|Trazer Tudo para Frente
    Mostrar Todas as Abas|Show All Tabs|모든 탭 보기|Mostrar Todas as Guias
    Mostrar Aba Anterior|Show Previous Tab|이전 탭 보기|Mostrar Guia Anterior
    Mostrar Aba Seguinte|Show Next Tab|다음 탭 보기|Mostrar Próxima Aba|Mostrar Próxima Guia
    Mover Aba para Nova Janela|Move Tab to New Window|탭을 새로운 윈도우로 이동
    Mostrar Barra Lateral|Show Sidebar|사이드바 보기
    Ocultar Barra Lateral|Hide Sidebar|사이드바 가리기
    Mostrar Barra de Ferramentas|Show Toolbar|도구 막대 보기
    Ocultar Barra de Ferramentas|Hide Toolbar|도구 막대 가리기
    Personalizar Barra de Ferramentas|Customize Toolbar|도구 막대 사용자화|Customise Toolbar
    Mostrar Barra de Estado|Show Status Bar|상태 막대 보기|Mostrar Barra de Status
    Ocultar Barra de Estado|Hide Status Bar|상태 막대 가리기|Ocultar Barra de Status
    Mostrar Barra de Caminho|Show Path Bar|경로 막대 보기
    Ocultar Barra de Caminho|Hide Path Bar|경로 막대 가리기
    Mostrar Barra de Abas|Show Tab Bar|탭 막대 보기
    Ocultar Barra de Abas|Hide Tab Bar|탭 막대 가리기
    Barra Lateral|Sidebar|사이드바
    Barra de Ferramentas|Toolbar|도구 막대
    Pré-visualização|Preview|미리보기|Pré-visualizar
    Mostrar Pré-visualização|Show Preview|미리보기 보기
    Ocultar Pré-visualização|Hide Preview|미리보기 가리기
    Como Ícones|as Icons|아이콘
    Como Lista|as List|목록
    Como Colunas|as Columns|계층
    Como Galeria|as Gallery|갤러리
    Ordenar por|Sort By|다음으로 정렬|Classificar por
    Agrupar por|Group By|다음으로 그룹화
    Usar Grupos|Use Groups|그룹 사용
    Nome|Name|이름
    Tipo|Kind|종류|Type
    Tamanho|Size|크기
    Data|Date|날짜
    Data de Criação|Date Created|생성일
    Data de Modificação|Date Modified|수정일
    Etiquetas|Tags|태그
    Voltar|Back|뒤로|Go Back
    Avançar|Forward|앞으로
    Ir para Pasta|Go to Folder|폴더로 이동|Ir para a Pasta
    Pasta Pessoal|Home|홈|Início
    Pasta Original|Enclosing Folder|상위 폴더
    Mesa|Desktop|데스크탑|Área de Trabalho
    Documentos|Documents|문서
    Downloads|Downloads|다운로드|Transferências
    Recentes|Recents|최근 사용|Itens Recentes|Recent Items
    Pastas Recentes|Recent Folders|최근 사용 폴더
    Aplicativos|Applications|응용 프로그램|Apps
    Utilitários|Utilities|유틸리티
    Bibliotecas|Libraries|라이브러리
    Biblioteca|Library|라이브러리
    Computador|Computer|컴퓨터
    Rede|Network|네트워크
    Favoritos|Favorites|즐겨찾기|Favourites
    Histórico|History|방문 기록
    Marcadores|Bookmarks|책갈피
    Adicionar Marcador|Add Bookmark|책갈피 추가|Adicionar Favorito|Bookmark This Tab
    Recarregar|Reload|새로고침|Atualizar Página|Refresh|Recarregar Página|Reload Page
    Copiar Imagem|Copy Image|이미지 복사
    Abrir Link em Nova Aba|Open Link in New Tab|새로운 탭에서 링크 열기|Abrir Link em Nova Guia
    Abrir Link em Nova Janela|Open Link in New Window|새로운 윈도우에서 링크 열기
    Traduzir|Translate|번역
    Extensões|Extensions|확장 프로그램
    Ferramentas|Tools|도구
    Serviços|Services|서비스
    Ajustes|Settings|설정|Configurações|Definições
    Preferências|Preferences|환경설정
    Opções|Options|옵션
    Geral|General|일반
    Aparência|Appearance|모양
    Acessibilidade|Accessibility|손쉬운 사용
    Idioma e Região|Language & Region|언어 및 지역|Language and Region
    Idioma|Language|언어
    Teclado|Keyboard|키보드
    Som|Sound|사운드
    Notificações|Notifications|알림
    Tela|Display|디스플레이
    Padrão|Default|기본값
    Detalhes|Details|세부사항
    Informações|Information|정보|Info
    Cancelar|Cancel|취소
    Concluído|Done|완료|Concluir
    Anterior|Previous|이전
    Próximo|Next|다음|Seguinte|Próxima
    Mais|More|더 보기|Mostrar Mais|Show More
    Menos|Less|간단히 보기|Mostrar Menos|Show Less
    Adicionar|Add|추가
    Escolher|Choose|선택
    Mostrar|Show|보기
    Ocultar|Hide|가리기
    Fotos|Photos|사진
    Imagens|Pictures|그림|Images
    Música|Music|음악
    Filmes|Movies|동영상
    Vídeo|Video|비디오
    Áudio|Audio|오디오
    Reproduzir|Play|재생
    Pausar|Pause|일시 정지|Pausa
    Parar|Stop|정지
    Retroceder|Rewind|되감기
    Avançar Rápido|Fast Forward|빨리 감기
    Repetir|Repeat|반복
    Aleatório|Shuffle|임의 재생
    Volume|Volume|음량
    Legendas|Subtitles|자막
    Girar à Direita|Rotate Right|오른쪽으로 회전
    Girar à Esquerda|Rotate Left|왼쪽으로 회전
    Ajustar Tamanho|Adjust Size|크기 조절
    Calendário|Calendar|캘린더
    Hoje|Today|오늘
    Dia|Day|일
    Semana|Week|주
    Mês|Month|월
    Ano|Year|년
    Notas|Notes|메모
    Nova Nota|New Note|새로운 메모
    Nova Mensagem|New Message|새로운 메시지
    Responder|Reply|답장
    Conversa|Conversation|대화
    Terminal|Terminal|터미널
    Executar|Run|실행
    Projeto|Project|프로젝트
    Código|Code|코드
    Depurar|Debug|디버그
    Testar|Test|테스트
    Compilar|Build|빌드
    Navegar|Navigate|탐색
    Seleção|Selection|선택 영역
    Dividir Editor|Split Editor|편집기 분할
    Abrir Seleção|Open Selection|선택 항목 열기
    Sempre Abrir com|Always Open With|항상 선택한 응용 프로그램으로 열기
    Adicionar ao Dock|Add to Dock|Dock에 추가
    Adicionar à Barra Lateral|Add to Sidebar|사이드바에 추가
    Apresentação de Slides|Slideshow|슬라이드쇼|Slide Show
    Aumentar Tamanho do Ícone|Increase Icon Size|아이콘 크기 증가
    Diminuir Tamanho do Ícone|Decrease Icon Size|아이콘 크기 감소
    Buscar por Nome|Search by Name|이름으로 검색|Find by Name
    Compartilhado|Shared|공유
    Copiar como Nome do Caminho|Copy as Pathname|경로 이름으로 복사
    Data da Adição|Date Added|추가된 날짜
    Última Abertura|Date Last Opened|최근 사용일|Last Opened
    Mostrar Conteúdo do Pacote|Show Package Contents|패키지 내용 보기
    Mostrar Janela de Progresso|Show Progress Window|진행 윈도우 보기
    Mostrar Opções de Visualização|Show View Options|보기 옵션
    Mostrar Área de Transferência|Show Clipboard|클립보드 보기
    Nova Pasta Inteligente|New Smart Folder|새로운 스마트 폴더
    Nova Pasta com Seleção|New Folder with Selection|선택 항목을 포함하는 새로운 폴더
    Obter Informações Resumidas|Get Summary Info|요약 정보 가져오기
    Percorrer Janelas|Cycle Through Windows|윈도우 순환
    Personalizar Pasta|Customize Folder|폴더 사용자화|Customise Folder
    Sobre o Finder|About Finder|Finder에 관하여
    Ações Rápidas|Quick Actions|빠른 동작
    Nova Janela Privada|New Private Window|새로운 개인정보 보호 윈도우
    Reabrir Aba Fechada|Reopen Closed Tab|닫은 탭 다시 열기|Reabrir Guia Fechada
    Duplicar Aba|Duplicate Tab|탭 복제|Duplicar Guia
    Fixar Aba|Pin Tab|탭 고정|Fixar Guia
    Desafixar Aba|Unpin Tab|탭 고정 해제|Desafixar Guia
    Página Inicial|Home Page|홈페이지|Homepage
    Lista de Leitura|Reading List|읽기 목록
    Mostrar Leitor|Show Reader|읽기 도구 보기
    Adicionar à Lista de Leitura|Add to Reading List|읽기 목록에 추가
    Ampliar Seleção|Zoom to Selection|선택 부분 확대
    Ajustar à Página|Fit to Page|페이지에 맞추기
    """
}
