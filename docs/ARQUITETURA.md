# Acessibilidade, custo e aprendizado

## Caminho de uma interação

O app acompanha a troca do aplicativo ativo com `NSWorkspace`. O [observador de Acessibilidade](https://developer.apple.com/documentation/applicationservices/axuielement_h) acompanha abertura, escolha e fechamento de menus, movimentação e foco de janelas do processo atual. A abertura pode receber uma segunda tentativa após 115 ms se o menu ainda não tiver posicionado os itens.

O [monitor de mouse do AppKit](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html) recebe movimentos e cliques. Uma parada de 180 ms gera uma consulta. Enquanto um menu está aberto, um temporizador de 90 ms confere **apenas a posição do ponteiro**, por até 12 segundos, para menus que consomem os eventos de movimento. Ele não chama Acessibilidade se o ponteiro não se move. A verificação periódica da permissão também não percorre a interface.

[AXUIElementCopyElementAtPosition](https://developer.apple.com/documentation/applicationservices/1462077-axuielementcopyelementatposition) localiza um elemento. O app verifica o PID e lê o papel antes de buscar metadados. Se o mouse estiver sobre uma imagem ou texto estático, somente o pai imediato pode qualificá-lo como controle. Nenhum conteúdo é extraído da imagem ou do texto estático.

Para cada controle elegível, o app solicita em lote título, descrição acessível, identificador, ajuda, subtipo, posição, tamanho e estado habilitado. A descrição só participa quando o título está ausente. Se ambos faltarem, a ajuda precisa coincidir por inteiro com um comando conhecido. Em itens de menu, o app verifica se existe uma letra de atalho cadastrada. Subtipos de janela permitem reconhecer botões como **Minimizar** mesmo sem título. O app não pede valores de campos, seleção, títulos de janelas, área de transferência ou pixels da tela.

## Troca de aplicativo e sugestões na janela

[Discovery.swift](../Sources/HangulCore/Discovery.swift) usa o tempo de atividade do sistema. A mudança de processo agenda uma busca após 150 ms para acomodar a nova janela. Em uma sequência rápida de ⌘ Tab, vale o último destino. O Hangul não registra os atalhos. O intervalo de renovação padrão é 30 s, com opções de 15, 60 e 120 s. A troca de app e a renovação são independentes. **Apenas menus**, pausa, falta de permissão ou repouso suspendem as sugestões da janela. Após três minutos sem atividade agregada do Mac, elas saem da tela e o Hangul não acumula rodadas.

Um movimento recente adia a busca por uma breve pausa de 300 ms. O agendador tenta de novo após 350 ms por até 3,5 s, sem consultar Acessibilidade enquanto espera. Passado esse prazo, o movimento contínuo do mouse deixa de impedir uma rodada. Um menu aberto, uma consulta em curso ou os recursos de idioma ainda carregando podem adiá-la. Uma sugestão visível não impede a próxima rodada. **한 → Sugerir agora** antecipa a busca.

[AXBridge.swift](../Sources/HangulMac/AXBridge.swift) lê o papel da aplicação uma vez ao iniciar a observação do Chrome ou do T3 Code. Essa consulta é um sinal de uso de Acessibilidade no [Chromium](https://github.com/chromium/chromium/blob/main/chrome/browser/chrome_browser_application_mac.mm#L360-L375) e no [Electron](https://github.com/electron/electron/blob/main/shell/browser/mac/electron_application.mm#L248-L264). O Hangul não escreve atributos nem altera as preferências do navegador.

[Context.swift](../Sources/HangulCore/Context.swift) começa pela janela em foco. No Chrome e no T3 Code, [WindowLayout.swift](../Sources/HangulCore/WindowLayout.swift) fornece no máximo três pontos para consultar o que existe nas barras e bordas. Cada ponto precisa corresponder a um controle do processo ativo. A etiqueta usa a posição e o tamanho reais fornecidos pelo app, com confirmação pelo centro do controle. A busca também segue pequenas amostras de grupos estruturais, priorizando barras de ferramentas, abas e opções de rádio.

O Chrome mantém o conteúdo da página fora da busca por descendentes. Somente no cliente do T3 Code a busca pode atravessar um `AXWebArea` para chegar aos controles da própria interface. A busca para diante de outra área web, campos, documentos, listas e tabelas. Não lê o conteúdo de textos estáticos, páginas ou conversas. Se a primeira tentativa não confirmar um controle, há uma única nova tentativa após 850 ms nesses programas, dedicada aos grupos estruturais. A barra de menus fica fora das buscas automáticas.

[Presentation.swift](../Sources/HangulCore/Presentation.swift) separa a sugestão da janela das dicas de interação. A rodada prefere palavras menos vistas e evita repetir a anterior. Uma sugestão fica até a próxima substituição, perda de validade do controle, mudança de contexto ou pausa. A cada quatro segundos, o Hangul verifica apenas os pontos já ancorados. Se um controle desaparecer, refaz a busca. Um cartão **Prática** bilíngue pode ocupar um canto quando faltar um novo controle ou espaço. Ele usa comandos da categoria do app ou comandos comuns e não representa um botão visível. Com o cartão desligado, a única etiqueta válida pode continuar após nova verificação.

Um clique ou uma dica ao apontar fora de menus dura até 2,8 s. O menu aberto mantém as dicas até o fechamento. Se faltarem notificações de fechamento, uma verificação a cada 1,5 s confere o papel em um único ponto de uma linha ou da área do menu. Fechar o menu ou mudar de janela agenda a próxima busca em até 350 ms, sujeita à disponibilidade do aplicativo. Os painéis evitam as outras etiquetas e os demais controles selecionados. As sugestões só contam se forem exibidas.

## Como a tradução é escolhida

[PackReader.swift](../Sources/HangulCore/PackReader.swift) lê apenas recursos locais do app em primeiro plano e tabelas de interface do AppKit. O índice é criado em segundo plano, fora da fila de consultas AX. O cache em memória guarda o AppKit e os dois últimos pacotes, separados por URL e processo. Trocar de app invalida o trabalho pendente. Um ponto de repouso ou menu ainda aberto pode ser consultado ao terminar a leitura. Um clique muito cedo pode passar sem pista e nunca é reproduzido.

- Em [arquivos de strings da Apple](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/LoadingResources/Strings/Strings.html), cruza a mesma chave na mesma tabela dos diretórios de português ou inglês e coreano. Reconhece arquivos de texto e listas de propriedades compiladas. Se só houver uma chave em inglês legível como rótulo, ela ainda precisa coincidir com o controle inteiro.
- Em tabelas `.loctable` compatíveis, seleciona os dicionários desses idiomas e ignora entradas complexas, como regras de plural. O formato é observado nos recursos instalados e pode variar por versão.
- Para Chrome, Chromium e Electron, [ChromiumStrings.swift](../Sources/HangulCore/ChromiumStrings.swift) interpreta `locale.pak` [DataPack v5](https://github.com/chromium/chromium/blob/main/tools/grit/grit/format/data_pack.py) nos locais conhecidos dos frameworks. Confere intervalos, expande códigos alternativos e remove marcadores de atalhos. O pareamento usa o identificador numérico. Esse pacote frequentemente cobre só os controles do navegador embutido. O Hangul não abre perfis ou extensões.
- No T3 Code identificado pelo pacote local, [T3Catalog.swift](../Sources/HangulCore/T3Catalog.swift) lê o índice do `app.asar` e as regiões dos três catálogos `pt-BR`, `en` e `ko` pelo deslocamento declarado. Aceita apenas rótulos literais e referências a constantes literais. Não extrai o arquivo nem executa JavaScript. Se o formato for incompatível, tenta as tabelas gerais do Electron.
- Para apps como Ghostty, [Gettext.swift](../Sources/HangulCore/Gettext.swift) interpreta catálogos `.mo` UTF-8 em `locale/*/LC_MESSAGES`. Confere as duas ordens de bytes, preserva o contexto da chave ao procurar o par e recusa plurais e referências fora do arquivo.

[Commands.swift](../Sources/HangulCore/Commands.swift) exige a correspondência integral, ignorando caixa, espaços redundantes e reticências finais. Considera o papel do controle, a finalidade indicada pelo nome da tabela e a coincidência com o identificador de Acessibilidade. Entradas repetidas com o mesmo sentido podem compartilhar espaço no índice. Para **Voltar** e **Avançar** em um botão confirmado na barra do navegador, pode desempatar a favor da tradução de navegação presente no próprio pacote. Se a ambiguidade persistir, omite a etiqueta. O total de candidatos dos pacotes pode incluir rótulos ausentes da tela ou sem par coreano. Variáveis, caminhos e mensagens longas ficam de fora.

A tradução do programa tem prioridade. Em seguida vêm as entradas incluídas por [categoria de app](../Sources/HangulCore/AppContext.swift), as tabelas do AppKit e o vocabulário básico. Valores vazios ou idênticos à origem no pacote coreano contam como traduções ausentes. Uma entrada só gera uma etiqueta ancorada quando um controle compatível aparece. Os cartões usam listas curtas de ações por categoria, sem enviar pedidos a modelos.

### Tradução local em segundo plano

[ModelTranslation.swift](../Sources/HangulCore/ModelTranslation.swift) separa a decisão de traduzir da integração com o sistema em [MacModels.swift](../Sources/HangulMac/MacModels.swift). Os modos são os seguintes.

- **Só dicionários** desliga os dois modelos.
- **Tradutor da Apple** usa a [sessão com idiomas instalados](https://developer.apple.com/documentation/translation/translationsession/init(installedsource:target:)) para uma frase literal de um recurso em português ou inglês. Não solicita download.
- **Apple Intelligence** tenta primeiro o [modelo local padrão](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) no Apple Silicon. Verifica a disponibilidade, o suporte a idiomas e a versão do sistema. Uma sessão nova por rótulo recebe o idioma de origem, a categoria genérica do app, o tipo de controle e o rótulo entre aspas. A amostragem é determinística, com saída de até 32 tokens. Em caso de indisponibilidade, erro ou resposta inválida, ainda pode usar o Tradutor nas frases de recursos. Os dois caminhos automáticos exigem macOS 26 ou posterior nesta implementação.

O último modo permite ainda um título curto de Acessibilidade sem correspondência nos recursos. O título precisa vir de item de menu com atalho de letra ou de um botão ou opção cujo identificador contenha o título normalizado e um marcador de ação. São aceitas até cinco palavras e 38 caracteres latinos, espaços ou hífens. Descrições acessíveis, abas e campos de texto não habilitam essa exceção. Essa regra é uma heurística e depende de o app declarar os controles corretamente. O modelo não recebe nome ou identificador do programa, caminho do arquivo, nome de janela, teclas, captura de tela nem controles vizinhos.

[Translations.swift](../Sources/HangulMac/Translations.swift) usa uma fila separada da leitura dos recursos e das consultas AX. Antes de enfileirar vizinhos, confere a visibilidade dentro do mesmo orçamento de leitura. Verifica cancelamento e geração antes de aplicar resultados. A troca de app cancela as pendências e descarta o cache de títulos externos aos pacotes. A mudança de modo limpa o cache de traduções. Um resultado só gera sugestão automática tardia se a consulta ainda estiver válida em até cinco segundos e o controle for confirmado pelo ponto, papel e rótulo. Ao apontar, a posição precisa continuar válida. Cliques nunca são reproduzidos.

O filtro aceita apenas respostas curtas com hangul, sem instruções de formatação ou múltiplas linhas. A tradução pode errar o sentido e sempre aparece ao lado do original. **Testar tradução** chama o mesmo resolvedor com uma entrada fixa, sem usar Acessibilidade, cache ou pontuação.

O leitor não carrega código dos programas. Não usa arquivos simbólicos como tabelas e rejeita diretórios de recursos que apontem para fora do app. A leitura é parcial se encontrar recursos excessivamente grandes. Formatos proprietários, idiomas ausentes, controles com nomes variáveis ou inacessíveis e chaves sem correspondência podem não produzir pista.

## Limites de trabalho

| Operação | Limite |
| --- | --- |
| Consultas de leitura em andamento | Uma em execução e uma pendente substituível. Eventos de clique e menu têm precedência sobre movimento e sobre a amostra periódica. |
| Filhos de um menu | Uma [fatia](https://developer.apple.com/documentation/applicationservices/1462060-axuielementcopyattributevalues) de até 24 referências diretas. |
| Controles em grupo, barra de ferramentas ou abas | Até 10 referências diretas. Não há descida recursiva. |
| Janela ativa | Até três pontos de consulta e sete contêineres, incluindo a janela. Até sete referências na janela e seis por grupo. Para duas sugestões, até seis por fatia. Para três, até quatro. No máximo seis candidatos por tentativa. |
| Manutenção | A cada 4 s, apenas os centros dos controles ancorados. Num menu aberto, um ponto a cada 1,5 s para detectar o fechamento. Nenhum percurso da janela nesses passos. |
| Leitura de pacotes | Até 4.096 entradas por diretório consultado, 480 tabelas, 960 tentativas de abrir arquivos, 6 MiB por tabela e 16 MiB por índice. No ASAR do T3, até 2 MiB para o índice de arquivos e 2 MiB por idioma, dentro do total. Até 48 mil linhas de origem e 18 mil rótulos normalizados por índice. |
| Tradução no dispositivo | Até quatro candidatos por consulta. Uma tarefa por vez na fila de sugestões e até oito pendentes. Até 128 respostas e 128 falhas em memória. Falhas aguardam 60 s antes de nova tentativa. |
| Candidatos sorteados na interação | Até 10. O app ignora o próprio comando, prefere não repetir a sugestão anterior e confere a visibilidade pelo centro do controle. |
| Consultas por tentativa | Até 30 operações de leitura contabilizadas. O app para de emitir novas consultas depois de 80 ms. |
| Mensagem para outro processo | [Timeout solicitado ao macOS](https://developer.apple.com/documentation/applicationservices/1459345-axuielementsetmessagingtimeout) de 35 ms. Um erro de comunicação interrompe a tentativa. |
| Painéis | Um principal e até três de sugestão, reaproveitados. Não assumem o foco nem [interceptam cliques](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents). |

Os limites de tempo controlam a carga. A latência observada varia conforme a resposta do app. Uma chamada em curso pode acabar depois do prazo. A contagem não inclui a instalação do observador, a consulta da permissão, comparações de identidade e leitura do PID. O custo interno de cada chamada depende do aplicativo observado. Ao mudar de app, fechar o menu, rolar, trocar de mesa ou pausar, resultados pendentes perdem a validade.

Sem uma posição confiável, o Hangul omite a etiqueta ancorada. O cartão de prática, quando ativado, escolhe um canto livre e se afasta do ponteiro. As coordenadas de Acessibilidade têm origem superior esquerda e são convertidas para as do AppKit usando a tela primária. A área exata da tipografia não está disponível em todos os apps. A cobertura é opcional e restrita a títulos de menus conhecidos com folga para marcas e atalhos. Botões e controles recebem apenas etiquetas externas.

## Progresso

Os índices de [Lexicon.swift](../Sources/HangulCore/Lexicon.swift) preservam os 256 bytes da versão anterior. Um par já conhecido mantém o mesmo índice. Para os demais, o Hangul calcula um identificador determinístico com 62 bits do SHA-256 da expressão coreana normalizada em NFC e um bit de separação dos índices antigos. Isso reúne as descobertas por texto coreano em qualquer app. Dois sentidos com traduções coreanas distintas podem evoluir separadamente. Dois usos da mesma expressão coreana nova compartilham a pontuação, mesmo que as origens sejam diferentes.

[Progress.swift](../Sources/HangulCore/Progress.swift) armazena um identificador de oito bytes e um byte de progresso por nova expressão pontuada. Os três bits inferiores representam de zero a quatro encontros. O bit de valor oito registra uma consulta de apoio recente no estágio avançado. O primeiro pedido mantém o estágio. Uma nova exposição sem pedido limpa o sinal. Dois pedidos consecutivos em encontros separados reduzem a pontuação para dois.

Os textos descobertos ficam na lista de palavras só durante a sessão. O progresso sobrevive ao encerramento, sem guardar texto, histórico de cliques, identificadores de apps ou datas nas preferências de aprendizado. A visita termina quando a etiqueta some ou muda de palavra. Exige ao menos 450 ms visíveis. Se uma sugestão se torna o comando principal sem sair da tela, continua sendo a mesma visita. Não há cotas nem virada de dia.

Os testes cobrem a estabilidade dos índices antigos, a descoberta de 600 comandos sem cadastro, conflitos de contexto, pacotes sintéticos, o custo de uma janela virtual de um milhão de itens, trocas rápidas de app, rodadas com relógio simulado, descarte de respostas atrasadas e a fila de tradução com modelos simulados. O [teste de fluxo](../scripts/check-flow.sh) exercita o coordenador e o relógio real com janelas simuladas do Chrome e do T3. A checagem de pacotes instalados é opcional e não usa Acessibilidade.

## Mapa do projeto

- [HangulCore](../Sources/HangulCore) contém vocabulário, regras, escolha dos controles, coordenadas e orçamento de consultas. Pode ser testado sem abrir uma janela.
- [HangulMac](../Sources/HangulMac) contém o adaptador de Acessibilidade, a coordenação de eventos, a barra de menus, os painéis e os ajustes.
- [Testes](../Tests/HangulCoreTests) reproduzem as consultas em memória. A [verificação manual](TESTE.md) cobre as particularidades do Mac de destino.
- [Empacotamento](../scripts/package.sh) gera e assina localmente o aplicativo. A [verificação](../scripts/verify.sh) extrai o ZIP e examina assinatura, dependências, versões mínimas, arquiteturas e símbolos importados, sem executar o programa.
