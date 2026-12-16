# Acessibilidade, custo e aprendizado

## Caminho de uma interação

O app acompanha a troca do aplicativo ativo com `NSWorkspace`. O [observador de Acessibilidade](https://developer.apple.com/documentation/applicationservices/axuielement_h) acompanha abertura, escolha e fechamento de menus, movimentação e foco de janelas do processo atual. A abertura pode receber uma segunda tentativa após 115 ms se o menu ainda não tiver posicionado os itens.

O [monitor de mouse do AppKit](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html) recebe movimentos e cliques. Uma parada de 180 ms gera uma consulta. Enquanto um menu está aberto, um temporizador de 90 ms confere **apenas a posição do ponteiro**, por até 12 segundos, para menus que consomem os eventos de movimento. Ele não chama Acessibilidade se o ponteiro não se move. A verificação periódica da permissão também não percorre a interface.

[AXUIElementCopyElementAtPosition](https://developer.apple.com/documentation/applicationservices/1462077-axuielementcopyelementatposition) localiza um elemento. O app verifica o PID e lê o papel antes de buscar metadados. Se o mouse estiver sobre uma imagem ou texto estático, somente o pai imediato pode qualificá-lo como controle. Nenhum conteúdo é extraído da imagem ou do texto estático.

Para um controle elegível, o app pede em lote título, descrição acessível, identificador, posição, tamanho e estado habilitado. A descrição só participa quando o título está ausente. O identificador ajuda a desempatar a consulta e a confirmar nomes de ações. Em itens de menu, o app verifica se existe uma letra de atalho cadastrada. Nenhum desses dados entra no pedido ao modelo ou no armazenamento de progresso. O app não solicita o valor de campos, a seleção, o título de janelas, a área de transferência ou pixels da tela.

## Troca de aplicativo e descoberta periódica

[Discovery.swift](../Sources/HangulCore/Discovery.swift) usa o tempo de atividade do sistema. A mudança de processo agenda uma oportunidade após 150 ms para acomodar a nova janela. O Hangul acompanha a ativação pelo `NSWorkspace`, sem registrar atalhos. Em uma sequência rápida de ⌘ Tab vale somente o último destino. Outra notificação do mesmo processo preserva o prazo em curso.

A próxima oportunidade chega 30 segundos depois por padrão. Os intervalos disponíveis são 15, 30, 60 e 120 segundos. As opções de troca e renovação são independentes. No modo **Apenas menus**, com a permissão revogada, em repouso ou durante a pausa, a descoberta automática para. Se o contador agregado do macOS indicar três minutos sem interação, o Hangul pula a oportunidade. Não guarda quais eventos ocorreram nem acumula rodadas para a volta.

A sugestão dá prioridade à atividade do usuário. Exige 300 ms sem movimento recente e aguarda se houver um menu aberto, uma etiqueta já visível, uma consulta AX em curso ou um pacote ainda carregando. O agendador pode tentar novamente em 350 ms por até 3,5 s. Essa espera não emite novas leituras AX.

[Context.swift](../Sources/HangulCore/Context.swift) sorteia uma fatia dos filhos diretos da janela em foco e pode ler uma fatia de um único grupo. Favorece barras de ferramentas, abas e opções de rádio. Se não houver candidatos e ainda houver tempo, tenta os títulos visíveis da barra de menus sem abrir um menu. A consulta não entra em documentos, tabelas ou páginas web. O ponteiro pode alcançar diretamente um controle aninhado que a amostra rasa não encontre.

Uma rodada automática exclui as expressões da última rodada exibida no mesmo app e dá preferência a pontuações menores, com desempate aleatório. Confere o centro de cada controle antes de exibir a etiqueta por até quatro segundos. A interação por mouse sorteia vizinhos do mesmo grupo e mantém os já exibidos enquanto continuam válidos. A posição das outras etiquetas e a dos demais comandos selecionados contam como obstáculos. Se faltar espaço, a sugestão é omitida, sem pontuar.

## Como a tradução é escolhida

[PackReader.swift](../Sources/HangulCore/PackReader.swift) lê apenas recursos locais do app em primeiro plano e tabelas de interface do AppKit. O índice é criado em segundo plano, fora da fila de consultas AX. O cache em memória guarda o AppKit e os dois últimos pacotes, separados por URL e processo. Trocar de app invalida o trabalho pendente. Um ponto de repouso ou menu ainda aberto pode ser consultado ao terminar a leitura. Um clique muito cedo pode passar sem pista e nunca é reproduzido.

- Em [arquivos de strings da Apple](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/LoadingResources/Strings/Strings.html), cruza a mesma chave na mesma tabela dos diretórios de português ou inglês e coreano. Reconhece arquivos de texto e listas de propriedades compiladas. Se só houver uma chave em inglês legível como rótulo, ela ainda precisa coincidir com o controle inteiro.
- Em tabelas `.loctable` compatíveis, seleciona os dicionários desses idiomas e ignora entradas complexas, como regras de plural. O formato é observado nos recursos instalados e pode variar por versão.
- Para Chrome, Chromium e Electron, [ChromiumStrings.swift](../Sources/HangulCore/ChromiumStrings.swift) interpreta `locale.pak` [DataPack v5](https://github.com/chromium/chromium/blob/main/tools/grit/grit/format/data_pack.py) nos locais conhecidos dos frameworks. Confere intervalos, expande códigos alternativos e remove marcadores de atalhos. O pareamento usa o identificador numérico. Esse pacote frequentemente cobre só os controles do navegador embutido. Não abre arquivos ASAR, perfis ou extensões.
- Para apps como Ghostty, [Gettext.swift](../Sources/HangulCore/Gettext.swift) interpreta catálogos `.mo` UTF-8 em `locale/*/LC_MESSAGES`. Confere as duas ordens de bytes, preserva o contexto da chave ao procurar o par e recusa plurais e referências fora do arquivo.

[Commands.swift](../Sources/HangulCore/Commands.swift) exige a correspondência integral, ignorando caixa, espaços redundantes e reticências finais. Considera o papel do controle, a finalidade indicada pelo nome da tabela e a coincidência com o identificador de Acessibilidade. Em caso de empate entre coreanos diferentes, omite a etiqueta. O total de candidatos dos pacotes pode incluir rótulos ausentes da tela ou sem par coreano. Variáveis, caminhos e mensagens longas ficam de fora.

A tradução do programa tem prioridade. Em seguida vêm as entradas incluídas por [categoria de app](../Sources/HangulCore/AppContext.swift), as tabelas do AppKit e o vocabulário básico. Valores vazios ou idênticos à origem no pacote coreano contam como traduções ausentes. O conteúdo dos pacotes não gera sugestões até que um controle compatível apareça.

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
| Janela ativa | Até sete referências da janela e seis de um grupo. Para duas sugestões, até seis em cada fatia. Para três, até quatro em cada uma. A seleção avalia até seis candidatos e reserva leituras para validar a visibilidade antes de tentar a barra de menus. Esta usa até oito títulos dentro do mesmo orçamento. |
| Leitura de pacotes | Até 4.096 entradas por diretório consultado, 480 tabelas, 960 tentativas de abrir arquivos, 6 MiB por arquivo e 16 MiB por índice. Até 48 mil linhas de origem e 18 mil rótulos normalizados por índice. |
| Tradução no dispositivo | Até quatro candidatos por consulta. Uma tarefa por vez na fila de sugestões e até oito pendentes. Até 128 respostas e 128 falhas em memória. Falhas aguardam 60 s antes de nova tentativa. |
| Candidatos sorteados na interação | Até 10. O app ignora o próprio comando, prefere não repetir a sugestão anterior e confere a visibilidade pelo centro do controle. |
| Consultas por tentativa | Até 30 operações de leitura contabilizadas. O app para de emitir novas consultas depois de 80 ms. |
| Mensagem para outro processo | [Timeout solicitado ao macOS](https://developer.apple.com/documentation/applicationservices/1459345-axuielementsetmessagingtimeout) de 35 ms. Um erro de comunicação interrompe a tentativa. |
| Painéis | Um principal e até três de sugestão, reaproveitados. Não assumem o foco nem [interceptam cliques](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents). |

Os limites de tempo controlam a carga. A latência observada varia conforme a resposta do app. Uma chamada em curso pode acabar depois do prazo. A contagem não inclui a instalação do observador, a consulta da permissão, comparações de identidade e leitura do PID. O custo interno de cada chamada depende do aplicativo observado. Ao mudar de app, fechar o menu, rolar, trocar de mesa ou pausar, resultados pendentes perdem a validade.

Quando não há posição confiável, o app prefere omitir a pista. As coordenadas de Acessibilidade têm origem superior esquerda e são convertidas para as do AppKit usando a tela primária. A área exata da tipografia não está disponível em todos os apps. A cobertura é opcional e restrita a títulos de menus conhecidos com folga para marcas e atalhos. Botões e controles recebem apenas etiquetas externas.

## Progresso

Os índices de [Lexicon.swift](../Sources/HangulCore/Lexicon.swift) preservam os 256 bytes da versão anterior. Um par já conhecido mantém o mesmo índice. Para os demais, o Hangul calcula um identificador determinístico com 62 bits do SHA-256 da expressão coreana normalizada em NFC e um bit de separação dos índices antigos. Isso reúne as descobertas por texto coreano em qualquer app. Dois sentidos com traduções coreanas distintas podem evoluir separadamente. Dois usos da mesma expressão coreana nova compartilham a pontuação, mesmo que as origens sejam diferentes.

[Progress.swift](../Sources/HangulCore/Progress.swift) armazena um identificador de oito bytes e um byte de progresso por nova expressão pontuada. Os três bits inferiores representam de zero a quatro encontros. O bit de valor oito registra uma consulta de apoio recente no estágio avançado. O primeiro pedido mantém o estágio. Uma nova exposição sem pedido limpa o sinal. Dois pedidos consecutivos em encontros separados reduzem a pontuação para dois.

Os textos descobertos ficam na lista de palavras só durante a sessão. O progresso sobrevive ao encerramento, sem guardar texto, histórico de cliques, identificadores de apps ou datas nas preferências de aprendizado. A visita termina quando a etiqueta some ou muda de palavra. Exige ao menos 450 ms visíveis. Se uma sugestão se torna o comando principal sem sair da tela, continua sendo a mesma visita. Não há cotas nem virada de dia.

Os testes cobrem a estabilidade dos índices antigos, a descoberta de 600 comandos sem cadastro, conflitos de contexto, pacotes sintéticos o custo de uma janela virtual de um milhão de itens, trocas rápidas de app, rodadas com relógio simulado, descarte de respostas atrasadas e a fila de tradução com modelos simulados. A checagem de pacotes instalados é opcional e não usa Acessibilidade.

## Mapa do projeto

- [HangulCore](../Sources/HangulCore) contém vocabulário, regras, escolha dos controles, coordenadas e orçamento de consultas. Pode ser testado sem abrir uma janela.
- [HangulMac](../Sources/HangulMac) contém o adaptador de Acessibilidade, a coordenação de eventos, a barra de menus, os painéis e os ajustes.
- [Testes](../Tests/HangulCoreTests) reproduzem as consultas em memória. A [verificação manual](TESTE.md) cobre as particularidades do Mac de destino.
- [Empacotamento](../scripts/package.sh) gera e assina localmente o aplicativo. A [verificação](../scripts/verify.sh) extrai o ZIP e examina assinatura, dependências, versões mínimas, arquiteturas e símbolos importados, sem executar o programa.
