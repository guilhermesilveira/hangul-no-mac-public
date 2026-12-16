# Acessibilidade, custo e aprendizado

## Caminho de uma interação

O app acompanha a troca do aplicativo ativo com `NSWorkspace`. O [observador de Acessibilidade](https://developer.apple.com/documentation/applicationservices/axuielement_h) acompanha abertura, escolha e fechamento de menus, movimentação e foco de janelas do processo atual. A abertura pode receber uma segunda tentativa após 115 ms se o menu ainda não tiver posicionado os itens.

O [monitor de mouse do AppKit](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/EventOverview/MonitoringEvents/MonitoringEvents.html) recebe movimentos e cliques. Uma parada de 180 ms gera uma consulta. Enquanto um menu está aberto, um temporizador de 90 ms confere **apenas a posição do ponteiro**, por até 12 segundos, para menus que consomem os eventos de movimento. Ele não chama Acessibilidade se o ponteiro não se move. A verificação periódica da permissão também não percorre a interface.

[AXUIElementCopyElementAtPosition](https://developer.apple.com/documentation/applicationservices/1462077-axuielementcopyelementatposition) localiza um elemento. O app verifica o PID e lê o papel antes de buscar metadados. Se o mouse estiver sobre uma imagem ou texto estático, somente o pai imediato pode qualificá-lo como controle. Nenhum conteúdo é extraído da imagem ou do texto estático.

Para um controle elegível, o app pede em lote título, descrição acessível, posição, tamanho e estado habilitado. A descrição só participa da correspondência quando o título está ausente. A comparação ignora caixa, espaços redundantes e reticências finais. Rótulos com caracteres de controle, textos longos, nomes interpolados ou frases fora do catálogo não entram no progresso. O app não solicita o atributo de conteúdo de campos, a seleção, a lista de janelas, a área de transferência ou pixels da tela.

## Limites de trabalho

| Operação | Limite |
| --- | --- |
| Consultas de leitura em andamento | Uma em execução e uma pendente substituível. Eventos de clique e menu têm precedência sobre movimento. |
| Filhos de um menu | Uma [fatia](https://developer.apple.com/documentation/applicationservices/1462060-axuielementcopyattributevalues) de até 24 referências diretas. |
| Controles em grupo, barra de ferramentas ou abas | Até 10 referências diretas. Não há descida recursiva. |
| Candidatos sorteados | Até 10. O app ignora o próprio comando, prefere não repetir a sugestão anterior e confere a visibilidade pelo centro do controle. |
| Consultas por tentativa | Até 30 operações de leitura contabilizadas. O app para de emitir novas consultas depois de 80 ms. |
| Mensagem para outro processo | [Timeout solicitado ao macOS](https://developer.apple.com/documentation/applicationservices/1459345-axuielementsetmessagingtimeout) de 35 ms. Um erro de comunicação interrompe a tentativa. |
| Painéis | Dois, reaproveitados. Não assumem o foco nem [interceptam cliques](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents). |

Os limites de tempo são controles de carga, não garantias de latência. Uma chamada em curso pode acabar depois do prazo. A contagem não inclui a instalação do observador, a consulta da permissão, comparações de identidade e leitura do PID. O custo interno de cada chamada depende do aplicativo observado. Ao mudar de app, fechar o menu, rolar, trocar de mesa ou pausar, resultados pendentes perdem a validade.

Quando não há posição confiável, o app prefere omitir a pista. As coordenadas de Acessibilidade têm origem superior esquerda e são convertidas para as do AppKit usando a tela primária. A área exata da tipografia não está disponível em todos os apps. A cobertura é opcional e restrita a títulos de menus conhecidos com folga para marcas e atalhos. Botões e controles recebem apenas etiquetas externas.

## Progresso

O índice da linha em [Lexicon.swift](../Sources/HangulCore/Lexicon.swift) identifica o comando, qualquer que seja o processo. Cada linha contém o rótulo em português, o rótulo em inglês, o equivalente coreano e possíveis variantes separadas por barras verticais.

[Progress.swift](../Sources/HangulCore/Progress.swift) guarda um byte por índice. Os três bits inferiores representam de zero a quatro encontros. O bit de valor oito registra uma consulta de apoio recente no estágio avançado. O primeiro pedido mantém o estágio. Uma nova exposição sem pedido limpa o sinal. Dois pedidos consecutivos em encontros separados reduzem a pontuação para dois.

O tempo monotônico serve apenas para perceber a parada do ponteiro, ocultar etiquetas e descartar aparições de menos de 450 ms. A visita termina quando a etiqueta some ou muda de palavra. Se uma sugestão se torna o comando principal sem sair da tela, continua sendo a mesma visita. Nada depende do dia ou de quanto tempo passou desde o último uso.

Para ampliar o catálogo, **acrescente as novas linhas ao final**. Reordenar entradas existentes requer migrar os dados. O teste de estabilidade verifica as 256 primeiras posições. Os testes restantes usam controles sintéticos, incluindo um contêiner virtual de um milhão de itens e um milhão de atualizações de progresso.

## Mapa do projeto

- [HangulCore](../Sources/HangulCore) contém vocabulário, regras, escolha dos controles, coordenadas e orçamento de consultas. Pode ser testado sem abrir uma janela.
- [HangulMac](../Sources/HangulMac) contém o adaptador de Acessibilidade, a coordenação de eventos, a barra de menus, os painéis e os ajustes.
- [Testes](../Tests/HangulCoreTests) reproduzem as consultas em memória. A [verificação manual](TESTE.md) cobre as particularidades do Mac de destino.
- [Empacotamento](../scripts/package.sh) gera e assina localmente o aplicativo. A [verificação](../scripts/verify.sh) extrai o ZIP e examina assinatura, dependências, versões mínimas, arquiteturas e símbolos importados, sem executar o programa.
