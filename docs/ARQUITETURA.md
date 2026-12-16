# Acessibilidade, custo e aprendizado

## Caminho de uma interação

O app acompanha a troca do aplicativo ativo com `NSWorkspace`. O [observador de Acessibilidade](https://developer.apple.com/documentation/applicationservices/axuielement_h) acompanha abertura, escolha e fechamento de menus, movimentação e foco de janelas do processo atual. A abertura pode receber uma segunda tentativa após 115 ms se o menu ainda não tiver posicionado os itens.

O [monitor de mouse do AppKit](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html) recebe movimentos e cliques. Uma parada de 180 ms gera uma consulta. Enquanto um menu está aberto, um temporizador de 90 ms confere **apenas a posição do ponteiro**, por até 12 segundos, para menus que consomem os eventos de movimento. Ele não chama Acessibilidade se o ponteiro não se move. A verificação periódica da permissão também não percorre a interface.

[AXUIElementCopyElementAtPosition](https://developer.apple.com/documentation/applicationservices/1462077-axuielementcopyelementatposition) localiza um elemento. O app verifica o PID e lê o papel antes de buscar metadados. Se o mouse estiver sobre uma imagem ou texto estático, somente o pai imediato pode qualificá-lo como controle. Nenhum conteúdo é extraído da imagem ou do texto estático.

Para um controle elegível, o app pede em lote título, descrição acessível, identificador, posição, tamanho e estado habilitado. A descrição só participa quando o título está ausente. O identificador serve para desempatar a consulta e não é gravado. O app não solicita o valor de campos, a seleção, o título de janelas, a área de transferência ou pixels da tela.

## Descoberta periódica

[Discovery.swift](../Sources/HangulCore/Discovery.swift) habilita uma oportunidade a cada oito segundos. Ativação de app, mudança de janela, movimento e clique indicam atividade. Aguarda pelo menos meio segundo sem movimento, dá prioridade à interação do usuário e consome a oportunidade. Sem nova atividade, o temporizador não inicia mais leituras. O modo de menus, a pausa e a perda de permissão suspendem a descoberta.

[Context.swift](../Sources/HangulCore/Context.swift) parte da janela em foco do processo ativo. Sorteia uma fatia dos filhos diretos e pode abrir uma única fatia de um grupo, com preferência por barras de ferramentas, abas e opções de rádio. Não entra na estrutura de documentos, tabelas ou páginas web. Só lê metadados de controles elegíveis. Confirma a tradução, o papel e a posição pelo ponto central do controle, descarta o que estiver encoberto e pode exibir uma sugestão verde. Uma consulta periódica não entra na fila se outra inspeção já estiver em curso.

O ponteiro pode alcançar diretamente controles aninhados que a amostra rasa não alcança. A integração depende dos papéis que cada programa expõe. Um app que desenha os próprios widgets pode não fornecer metadados úteis.

## Como a tradução é escolhida

[PackReader.swift](../Sources/HangulCore/PackReader.swift) lê apenas recursos locais do app em primeiro plano e tabelas de interface do AppKit. O índice é criado em segundo plano, fora da fila de consultas AX. O cache em memória guarda o AppKit e os dois últimos pacotes, separados por URL e processo. Trocar de app invalida o trabalho pendente. Um ponto de repouso ou menu ainda aberto pode ser consultado ao terminar a leitura. Um clique muito cedo pode passar sem pista e nunca é reproduzido.

- Em [arquivos de strings da Apple](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/LoadingResources/Strings/Strings.html), cruza a mesma chave na mesma tabela dos diretórios de português ou inglês e coreano. Reconhece arquivos de texto e listas de propriedades compiladas. Se só houver uma chave em inglês legível como rótulo, ela ainda precisa coincidir com o controle inteiro.
- Em tabelas `.loctable` compatíveis, seleciona os dicionários desses idiomas e ignora entradas complexas, como regras de plural. O formato é observado nos recursos instalados e pode variar por versão.
- Para Chrome, Chromium e Electron, [ChromiumStrings.swift](../Sources/HangulCore/ChromiumStrings.swift) interpreta `locale.pak` [DataPack v5](https://github.com/chromium/chromium/blob/main/tools/grit/grit/format/data_pack.py) nos locais conhecidos dos frameworks. Confere intervalos, expande códigos alternativos e remove marcadores de atalhos. O pareamento usa o identificador numérico. Esse pacote frequentemente cobre só os controles do navegador embutido. Não abre arquivos ASAR, perfis ou extensões.

[Commands.swift](../Sources/HangulCore/Commands.swift) exige a correspondência integral, ignorando caixa, espaços redundantes e reticências finais. Considera o papel do controle, a finalidade indicada pelo nome da tabela e a coincidência com o identificador de Acessibilidade. Em caso de empate entre coreanos diferentes, omite a etiqueta. Rótulos curtos dos pacotes são candidatos, não uma contagem de comandos visíveis ou traduzidos. Variáveis, caminhos e mensagens longas ficam de fora.

A tradução do programa tem prioridade. Depois vêm tabelas do AppKit e o vocabulário básico. Se ainda faltar a tradução de um rótulo que consta no pacote, [Translations.swift](../Sources/HangulMac/Translations.swift) verifica a disponibilidade dos dois idiomas no macOS 26 ou posterior. A [sessão com idiomas instalados](https://developer.apple.com/documentation/translation/translationsession/init(installedsource:target:)) recebe apenas a frase literal do recurso. Não recebe o texto bruto de Acessibilidade, o nome do app ou o conteúdo da janela. O modelo traduz a frase isolada e pode errar o sentido. A etiqueta automática sempre fica ao lado. O app não solicita downloads de idiomas.

O leitor não carrega código dos programas. Não usa arquivos simbólicos como tabelas e rejeita diretórios de recursos que apontem para fora do app. A leitura é parcial se encontrar recursos excessivamente grandes. Formatos proprietários, idiomas ausentes, controles com nomes variáveis ou inacessíveis e chaves sem correspondência podem não produzir pista.

## Limites de trabalho

| Operação | Limite |
| --- | --- |
| Consultas de leitura em andamento | Uma em execução e uma pendente substituível. Eventos de clique e menu têm precedência sobre movimento e sobre a amostra periódica. |
| Filhos de um menu | Uma [fatia](https://developer.apple.com/documentation/applicationservices/1462060-axuielementcopyattributevalues) de até 24 referências diretas. |
| Controles em grupo, barra de ferramentas ou abas | Até 10 referências diretas. Não há descida recursiva. |
| Janela ativa | Até oito filhos da janela e oito de um grupo. No máximo seis candidatos são avaliados antes da confirmação de visibilidade. |
| Leitura de pacotes | Até 4.096 entradas por diretório consultado, 480 tabelas, 960 tentativas de abrir arquivos, 6 MiB por arquivo e 16 MiB por índice. Até 48 mil linhas de origem e 18 mil rótulos normalizados por índice. |
| Tradução no dispositivo | Um lote de até quatro rótulos por vez e até 128 tentativas memorizadas por ativação antes de renovar o cache. |
| Candidatos sorteados na interação | Até 10. O app ignora o próprio comando, prefere não repetir a sugestão anterior e confere a visibilidade pelo centro do controle. |
| Consultas por tentativa | Até 30 operações de leitura contabilizadas. O app para de emitir novas consultas depois de 80 ms. |
| Mensagem para outro processo | [Timeout solicitado ao macOS](https://developer.apple.com/documentation/applicationservices/1459345-axuielementsetmessagingtimeout) de 35 ms. Um erro de comunicação interrompe a tentativa. |
| Painéis | Dois, reaproveitados. Não assumem o foco nem [interceptam cliques](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents). |

Os limites de tempo são controles de carga, não garantias de latência. Uma chamada em curso pode acabar depois do prazo. A contagem não inclui a instalação do observador, a consulta da permissão, comparações de identidade e leitura do PID. O custo interno de cada chamada depende do aplicativo observado. Ao mudar de app, fechar o menu, rolar, trocar de mesa ou pausar, resultados pendentes perdem a validade.

Quando não há posição confiável, o app prefere omitir a pista. As coordenadas de Acessibilidade têm origem superior esquerda e são convertidas para as do AppKit usando a tela primária. A área exata da tipografia não está disponível em todos os apps. A cobertura é opcional e restrita a títulos de menus conhecidos com folga para marcas e atalhos. Botões e controles recebem apenas etiquetas externas.

## Progresso

Os índices de [Lexicon.swift](../Sources/HangulCore/Lexicon.swift) preservam os 256 bytes da versão anterior. Um par já conhecido mantém o mesmo índice. Para os demais, o Hangul calcula um identificador determinístico com 62 bits do SHA-256 da expressão coreana normalizada em NFC e um bit de separação dos índices antigos. Isso reúne as descobertas por texto coreano em qualquer app. Dois sentidos com traduções coreanas distintas podem evoluir separadamente. Dois usos da mesma expressão coreana nova compartilham a pontuação, mesmo que as origens sejam diferentes.

[Progress.swift](../Sources/HangulCore/Progress.swift) armazena um identificador de oito bytes e um byte de progresso por nova expressão pontuada. Os três bits inferiores representam de zero a quatro encontros. O bit de valor oito registra uma consulta de apoio recente no estágio avançado. O primeiro pedido mantém o estágio. Uma nova exposição sem pedido limpa o sinal. Dois pedidos consecutivos em encontros separados reduzem a pontuação para dois.

Os textos descobertos ficam na lista de palavras só durante a sessão. O progresso sobrevive ao encerramento, sem guardar texto, histórico de cliques, identificadores de apps ou datas nas preferências de aprendizado. A visita termina quando a etiqueta some ou muda de palavra. Exige ao menos 450 ms visíveis. Se uma sugestão se torna o comando principal sem sair da tela, continua sendo a mesma visita. Não há cotas nem virada de dia.

Os testes cobrem a estabilidade dos índices antigos, a descoberta de 600 comandos sem cadastro, conflitos de contexto, pacotes sintéticos e o custo de uma janela virtual de um milhão de itens. A checagem de pacotes instalados é opcional e não usa Acessibilidade.

## Mapa do projeto

- [HangulCore](../Sources/HangulCore) contém vocabulário, regras, escolha dos controles, coordenadas e orçamento de consultas. Pode ser testado sem abrir uma janela.
- [HangulMac](../Sources/HangulMac) contém o adaptador de Acessibilidade, a coordenação de eventos, a barra de menus, os painéis e os ajustes.
- [Testes](../Tests/HangulCoreTests) reproduzem as consultas em memória. A [verificação manual](TESTE.md) cobre as particularidades do Mac de destino.
- [Empacotamento](../scripts/package.sh) gera e assina localmente o aplicativo. A [verificação](../scripts/verify.sh) extrai o ZIP e examina assinatura, dependências, versões mínimas, arquiteturas e símbolos importados, sem executar o programa.
