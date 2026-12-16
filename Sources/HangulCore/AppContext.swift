import Foundation

/// Static context only. No app names, URLs or document titles are sent
/// to either model. The same profile works across installations.
public enum AppContext: String, CaseIterable, Sendable {
    case browser, terminal, messaging, development, files, preview, settings
    case notes, sync, network, database, spreadsheet, general

    public init(bundleID: String?) {
        switch bundleID?.lowercased() ?? "" {
        case "com.google.chrome", "com.google.chrome.beta", "org.chromium.chromium",
             "com.apple.safari", "com.microsoft.edgemac", "org.mozilla.firefox", "com.brave.browser":
            self = .browser
        case "com.mitchellh.ghostty", "com.apple.terminal", "com.googlecode.iterm2", "dev.warp.warp-stable":
            self = .terminal
        case "me.paolino.fastsapp", "net.whatsapp.whatsapp", "com.tdesktop.telegram",
             "ru.keepcoder.telegram", "com.apple.ichat": self = .messaging
        case "com.t3tools.t3code", "com.microsoft.vscode", "com.todesktop.230313mzl4w4u92",
             "com.apple.dt.xcode", "com.openai.codex": self = .development
        case "com.apple.finder": self = .files
        case "com.apple.preview": self = .preview
        case "com.apple.systempreferences": self = .settings
        case "com.apple.notes": self = .notes
        case "com.getdropbox.dropbox": self = .sync
        case "io.tailscale.ipn.macsys", "io.tailscale.ipn.macos": self = .network
        case "at.eggerapps.postico", "at.eggerapps.postico2": self = .database
        case "com.apple.iwork.numbers", "com.microsoft.excel": self = .spreadsheet
        default: self = .general
        }
    }

    /// Small ready-to-use supplements for apps whose UI isn't fully covered
    /// by their localized bundles. The app's matching native pair wins.
    public func bundled() -> LanguagePack {
        var pack = LanguagePack()
        for (i, row) in phrases.split(separator: "\n").enumerated() {
            let columns = row.split(separator: "|").map(String.init)
            guard columns.count == 3 else { continue }
            pack.add(columns[0], language: .pt, korean: columns[2], key: "pt\(i)", kind: .generic)
            pack.add(columns[1], language: .en, korean: columns[2], key: "en\(i)", kind: .generic)
        }
        return pack
    }

    var phrases: String {
        switch self {
        case .browser:
            return """
            Nova janela anônima|New Incognito Window|새 시크릿 창
            Pesquisar guias|Search Tabs|탭 검색
            Pesquisar abas|Search Open Tabs|열린 탭 검색
            Gerenciador de favoritos|Bookmark Manager|북마크 관리자
            Adicionar aos favoritos|Bookmark This Tab|현재 탭 북마크에 추가
            Mostrar barra de favoritos|Show Bookmarks Bar|북마크바 표시
            Adicionar guia ao grupo|Add Tab to Group|그룹에 탭 추가
            Recarregar página|Reload Page|페이지 새로고침
            Copiar endereço do link|Copy Link Address|링크 주소 복사
            Traduzir esta página|Translate This Page|이 페이지 번역
            Preenchimento automático|Autofill|자동 완성
            Extensões|Extensions|확장 프로그램
            Gerenciar extensões|Manage Extensions|확장 프로그램 관리
            Ferramentas do desenvolvedor|Developer Tools|개발자 도구
            Mais ferramentas|More Tools|도구 더보기
            Inspecionar|Inspect|검사
            Transmitir|Cast|전송
            Lista de leitura|Reading List|읽기 목록
            Downloads|Downloads|다운로드
            Reabrir guia fechada|Reopen Closed Tab|닫은 탭 다시 열기
            """
        case .terminal:
            return """
            Nova divisão|New Split|새 분할
            Dividir à direita|Split Right|오른쪽으로 창 나누기
            Dividir à esquerda|Split Left|왼쪽으로 창 나누기
            Dividir para baixo|Split Down|아래로 창 나누기
            Dividir para cima|Split Up|위로 창 나누기
            Fechar divisão|Close Split|분할 창 닫기
            Próxima divisão|Next Split|다음 분할 창
            Divisão anterior|Previous Split|이전 분할 창
            Limpar tela|Clear Screen|화면 지우기
            Limpar histórico de rolagem|Clear Scrollback|스크롤 기록 지우기
            Novo comando|New Command|새 명령
            Paleta de comandos|Command Palette|명령 팔레트
            Recarregar configuração|Reload Configuration|설정 다시 불러오기
            Abrir configuração|Open Configuration|설정 열기
            Redefinir terminal|Reset Terminal|터미널 재설정
            Mostrar inspetor|Show Inspector|인스펙터 보기
            Colar seleção|Paste Selection|선택 항목 붙여넣기
            Renomear aba|Rename Tab|탭 이름 변경
            """
        case .messaging:
            return """
            Nova conversa|New Chat|새 채팅
            Novo grupo|New Group|새 그룹
            Conversas|Chats|채팅
            Conversas arquivadas|Archived Chats|보관된 채팅
            Arquivadas|Archived|보관함
            Não lidas|Unread|읽지 않음
            Grupos|Groups|그룹
            Contatos|Contacts|연락처
            Chamadas|Calls|통화
            Anexar|Attach|첨부
            Anexar arquivo|Attach File|파일 첨부
            Encaminhar|Forward|전달
            Responder|Reply|답장
            Responder em particular|Reply Privately|개인 메시지로 답장
            Marcar como lida|Mark as Read|읽음으로 표시
            Marcar como não lida|Mark as Unread|읽지 않음으로 표시
            Silenciar notificações|Mute Notifications|알림 끄기
            Fixar conversa|Pin Chat|채팅 고정
            Arquivar conversa|Archive Chat|채팅 보관
            Pesquisar na conversa|Search in Chat|채팅에서 검색
            Mensagens favoritas|Starred Messages|중요 메시지
            Mensagem de voz|Voice Message|음성 메시지
            Chamada de vídeo|Video Call|영상 통화
            Chamada de voz|Voice Call|음성 통화
            Enviar mensagem|Send Message|메시지 보내기
            """
        case .development:
            return """
            Novo projeto|New Project|새 프로젝트
            Adicionar projeto|Add Project|프로젝트 추가
            Abrir projeto|Open Project|프로젝트 열기
            Nova conversa|New Chat|새 채팅
            Nova thread|New Thread|새 스레드
            Arquivar thread|Archive Thread|스레드 보관
            Renomear thread|Rename Thread|스레드 이름 변경
            Fixar thread|Pin Thread|스레드 고정
            Threads arquivadas|Archived Threads|보관된 스레드
            Mostrar terminal|Show Terminal|터미널 보기
            Novo terminal|New Terminal|새 터미널
            Alternar terminal|Toggle Terminal|터미널 표시 전환
            Abrir no editor|Open in Editor|편집기에서 열기
            Abrir no terminal|Open in Terminal|터미널에서 열기
            Paleta de comandos|Command Palette|명령 팔레트
            Selecionar modelo|Select Model|모델 선택
            Copiar caminho|Copy Path|경로 복사
            Alterações|Changes|변경 사항
            Ver alterações|View Changes|변경 사항 보기
            Revisar alterações|Review Changes|변경 사항 검토
            Controle do código-fonte|Source Control|소스 제어
            Criar branch|Create Branch|브랜치 만들기
            Nova branch|New Branch|새 브랜치
            Criar solicitação de pull|Create Pull Request|풀 리퀘스트 만들기
            Fazer commit|Commit|커밋
            Enviar alterações|Push|푸시
            Buscar alterações|Fetch|가져오기
            Executar testes|Run Tests|테스트 실행
            Anexar arquivos|Attach Files|파일 첨부
            Interromper geração|Stop Generating|생성 중지
            """
        case .files:
            return """
            Buscas recentes|Recent Searches|최근 검색
            Mostrar opções de visualização|Show View Options|보기 옵션 보기
            Ir para a pasta|Go to Folder|폴더로 이동
            Conectar ao servidor|Connect to Server|서버에 연결
            Comprimir|Compress|압축
            Criar apelido|Make Alias|가상본 만들기
            Ações rápidas|Quick Actions|빠른 동작
            Adicionar à barra lateral|Add to Sidebar|사이드바에 추가
            Agrupar por|Group By|그룹화 기준
            Compartilhar pasta|Share Folder|폴더 공유
            """
        case .preview:
            return """
            Mostrar barra de ferramentas de marcação|Show Markup Toolbar|마크업 도구 막대 보기
            Miniaturas|Thumbnails|축소판
            Folha de contato|Contact Sheet|연락처 시트
            Ajustar tamanho|Adjust Size|크기 조절
            Ajustar cor|Adjust Color|색상 조절
            Girar à esquerda|Rotate Left|왼쪽으로 회전
            Girar à direita|Rotate Right|오른쪽으로 회전
            Exportar como PDF|Export as PDF|PDF로 내보내기
            Anotar|Annotate|주석 달기
            Assinatura|Signature|서명
            Realçar|Highlight|하이라이트
            """
        case .settings:
            return """
            Privacidade e Segurança|Privacy & Security|개인정보 보호 및 보안
            Acessibilidade|Accessibility|손쉬운 사용
            Idioma e Região|Language & Region|언어 및 지역
            Teclado|Keyboard|키보드
            Atalhos de teclado|Keyboard Shortcuts|키보드 단축키
            Aparência|Appearance|화면 모드
            Notificações|Notifications|알림
            Atualização de Software|Software Update|소프트웨어 업데이트
            Armazenamento|Storage|저장 공간
            Central de Controle|Control Center|제어 센터
            """
        case .notes:
            return """
            Nova nota rápida|New Quick Note|새로운 빠른 메모
            Fixar nota|Pin Note|메모 고정
            Bloquear nota|Lock Note|메모 잠그기
            Lista de verificação|Checklist|체크리스트
            Adicionar tabela|Add Table|표 추가
            Escanear documentos|Scan Documents|문서 스캔
            Mostrar anexos|Show Attachments|첨부 파일 보기
            """
        case .sync:
            return """
            Pausar sincronização|Pause Syncing|동기화 일시 정지
            Retomar sincronização|Resume Syncing|동기화 재개
            Sincronização seletiva|Selective Sync|선택적 동기화
            Disponibilizar offline|Make Available Offline|오프라인에서 사용 가능
            Copiar link do Dropbox|Copy Dropbox Link|Dropbox 링크 복사
            Abrir pasta do Dropbox|Open Dropbox Folder|Dropbox 폴더 열기
            """
        case .network:
            return """
            Conectar|Connect|연결
            Desconectar|Disconnect|연결 해제
            Dispositivos|Devices|기기
            Copiar endereço IP|Copy IP Address|IP 주소 복사
            Usar nó de saída|Use Exit Node|출구 노드 사용
            """
        case .database:
            return """
            Nova consulta|New Query|새 쿼리
            Executar consulta|Run Query|쿼리 실행
            Nova tabela|New Table|새 테이블
            Adicionar coluna|Add Column|열 추가
            Nova conexão|New Connection|새 연결
            Mostrar estrutura|Show Structure|구조 보기
            """
        case .spreadsheet:
            return """
            Adicionar folha|Add Sheet|시트 추가
            Adicionar linha|Add Row|행 추가
            Adicionar coluna|Add Column|열 추가
            Mesclar células|Merge Cells|셀 병합
            Editar fórmula|Edit Formula|수식 편집
            Inserir gráfico|Insert Chart|차트 삽입
            """
        case .general: return ""
        }
    }
}
