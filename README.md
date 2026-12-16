# Hangul no Mac · 한

Aprenda coreano nos menus, botões, abas e barras de ferramentas que já usa. O Mac continua no idioma original. O Hangul consulta os recursos de idioma do aplicativo em primeiro plano e sugere uma tradução perto do controle.

No Notas, por exemplo, o mesmo **Buscar** pode corresponder a **찾기** no menu ou **검색** em um botão. O Hangul cruza o rótulo completo com o tipo do controle e seu identificador de Acessibilidade, quando disponível. Se ainda houver duas respostas igualmente plausíveis, deixa o original visível.

## Para testar em outro Mac

1. Baixe **[Hangul-no-Mac-0.3.0-universal.zip](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/download/v0.3.0/Hangul-no-Mac-0.3.0-universal.zip)** na [versão de teste](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.3.0). O pacote já traz o executável para Macs Intel e Apple Silicon com macOS 13 ou posterior.
2. Descompacte e arraste **Hangul no Mac.app** para **Aplicativos** antes de abrir. A assinatura é local (ad hoc), sem notarização da Apple. Se aparecer um aviso de desenvolvedor não verificado, confira a origem do download e siga a [orientação da Apple](https://support.apple.com/pt-br/102445) para esse app. Mantenha as proteções gerais do Mac habilitadas.
3. Abra o app e clique em **Pedir permissão…**. Ative **Hangul no Mac** em **Ajustes do Sistema → Privacidade e Segurança → Acessibilidade**. Essa é uma permissão ampla. O app usa apenas consultas de leitura e notificações. Ele não pede gravação de tela nem monitoramento do teclado. Se o macOS pedir, encerre o app e abra de novo.
4. Volte ao Finder e abra **Arquivo** ou **File**. Procure `파일` e uma segunda palavra próxima a outro comando. Pare sobre **Abrir** ou **Open** para ver `열기`. Use um documento de teste selecionado para que o comando esteja habilitado.
5. Alterne entre Finder e Notas com **⌘ Tab**. Deixe uma janela com barra de ferramentas em foco. Ao entrar no app, o Hangul procura um comando visível para sugerir. Fique no mesmo app por **30 segundos** para ver outra sugestão, mesmo sem mexer no mouse.

Em **한 → Ajustes e palavras → Ajustes**, confira a origem da última palavra e a duração da última consulta. Fechar essa janela deixa o Hangul ativo. Veja o [roteiro de teste](docs/TESTE.md) para conferir a troca de app, o modelo local e a persistência do progresso.

## Quanto coreano aparece

Em **Ritmo das sugestões**, escolha **1, 2 ou 3 etiquetas verdes** por vez, além da azul do ponteiro. O padrão é uma. Menus estreitos e janelas com poucos comandos podem mostrar menos.

- **Sugerir ao trocar de app** procura uma palavra assim que o novo app assume o foco. Funciona com ⌘ Tab, Dock e clique em outra janela. A consulta começa após uma espera curta para a interface se acomodar.
- **Renovar no mesmo app** dá uma nova oportunidade a cada **15 s, 30 s, 1 min ou 2 min**. O padrão é 30 s. O sorteio favorece palavras menos vistas e pula as da rodada automática anterior. Se não houver alternativa visível, a rodada passa em branco. Depois de três minutos de inatividade, as sugestões automáticas ficam suspensas até o Mac voltar a ser usado.
- **Sugerir ao apontar e clicar** acrescenta vizinhos do menu ou grupo em uso. As três opções são independentes. **Apenas menus** pausa as sugestões automáticas e mantém as interações nos menus.

## De onde vêm as traduções

O Hangul usa primeiro o pacote do próprio app. Cruza a mesma chave em português ou inglês com a versão coreana em arquivos `.strings`, `.loctable`, `locale.pak` e catálogos gettext `.mo` compatíveis. Se faltar uma tradução, consulta o vocabulário da categoria do app, as tabelas de interface do macOS e os 256 comandos da versão inicial. O total pode crescer conforme os programas usados.

A versão 0.3 inclui 154 entradas em 12 categorias. Há comandos de navegadores, terminais, mensageiros, ferramentas de desenvolvimento, arquivos, visualização, ajustes, notas, sincronização, rede, bancos de dados e planilhas. Exemplos incluem Chrome, Ghostty, ZapFast, T3 Code, Finder, Pré-Visualização, Dropbox, Tailscale, Postico e Numbers. Os [perfis e rótulos](Sources/HangulCore/AppContext.swift) ficam no executável e funcionam sem rede.

### Quando faltar a tradução

Escolha o modo em **Ajustes**. Os dois recursos automáticos são opcionais e trabalham em segundo plano no macOS 26 ou posterior.

| Modo | O que acontece |
| --- | --- |
| **Apple Intelligence** (padrão) | Em um Mac compatível com Apple Silicon, tenta o [modelo local do sistema](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel). Usa o tipo de controle e a categoria do app para dar contexto. Se não houver resposta válida, tenta o Tradutor para frases de pacotes com idioma conhecido. |
| **Tradutor da Apple** | Usa apenas o [Tradutor local](https://developer.apple.com/documentation/translation/translationsession/init(installedsource:target:)) para frases dos pacotes, com português ou inglês e coreano já instalados. |
| **Só dicionários** | Usa exclusivamente as traduções prontas. Funciona também em Macs Intel e em versões anteriores do macOS a partir da 13. |

**Testar tradução** experimenta “Agrupar camadas” e mostra a origem e o tempo da resposta quando disponível. O teste não depende da Acessibilidade nem altera o aprendizado. O Hangul não baixa modelos ou idiomas, não precisa de chave de API e segue com os dicionários se os recursos do sistema estiverem indisponíveis. Uma tradução automática pode errar, por isso o original permanece visível.

## Como o ritmo funciona

A etiqueta azul acompanha o comando em foco. As verdes sugerem outros comandos visíveis. Ao apontar para a sugestão, ela pode virar a palavra principal. Os cliques seguem para o app original.

- O ponteiro precisa parar por cerca de **180 ms**. Um clique pode mostrar a palavra imediatamente. As pistas de interação duram até **2,8 s** e as automáticas até **4 s**.
- O progresso avança por encontros visíveis de pelo menos **450 ms**. Passar o mouse e clicar enquanto o mesmo rótulo continua na tela conta uma vez. Não há cotas, virada de dia ou revisão obrigatória.
- Nos dois primeiros encontros, o original segue visível com uma pista em coreano. A partir do terceiro, o coreano vem primeiro no par. Depois de quatro encontros completos, ele pode cobrir o texto de menus com espaço suficiente. Nos demais controles, a etiqueta fica ao lado.
- Pare por mais **1,1 s** sobre um item avançado para ver a tradução de apoio. Duas consultas consecutivas em encontros distintos com o original coberto devolvem a palavra ao estágio bilíngue. Uma consulta isolada não rebaixa a palavra.
- Em **한 → Ajustes e palavras → Palavras**, escolha manualmente o estágio de qualquer comando. Há também uma opção rápida de mais ajuda para a última palavra reconhecida.

A contagem representa exposição. Ela não mede fluência. `Abrir`, `Abrir…` e `Open` compartilham um único progresso, mesmo em programas diferentes.

## Limites e privacidade

O app depende do que cada programa expõe à Acessibilidade do macOS. Menus nativos, botões, caixas de seleção, opções de rádio, abas e barras de ferramentas são candidatos. Campos editáveis, texto de documentos, células de tabelas e descrições de janelas não são fontes de vocabulário. Um rótulo dinâmico como “Copiar relatório.pdf” não corresponde a “Copiar”.

Em modo **Apple Intelligence**, um comando ausente dos dicionários ainda pode ser reconhecido pelo título curto de um item de menu com atalho ou de um controle cujo identificador confirme a ação. O modelo recebe só o rótulo e contexto genérico. O app não lê teclas digitadas. A identificação depende dos metadados que cada programa fornece. Use **Só dicionários** para restringir as sugestões às traduções prontas.

O processamento é local. O Hangul não usa OCR, imagens da tela, conta, telemetria nem histórico de cliques. O progresso antigo ocupa 256 bytes. Cada expressão nova com progresso acrescenta nove bytes aos dados das preferências de `br.com.guilhermesilveira.HangulNoMac`. O identificador deriva da expressão coreana. Aplicativos diferentes compartilham a mesma descoberta quando ensinam o mesmo texto coreano.

**Palavras** mostra primeiro os rótulos descobertos na sessão atual. Ao encerrar, permanecem os identificadores e as pontuações. Os textos das descobertas reaparecem na lista assim que forem reconhecidos novamente. Ler uma tabela de idioma não conta como encontro.

O app só lê os controles do programa em primeiro plano. Ele ignora a própria interface e alguns gerenciadores de senha. Uma interface desenhada pelo próprio app ou um menu fechado antes de responder pode não mostrar nada. A posição exata do texto é estimada a partir do retângulo de Acessibilidade. Traduções automáticas e comandos reconhecidos como sensíveis, como apagar ou comprar, ficam ao lado. Em caso de desalinhamento, desligue **Coreano sobre o texto conhecido** em **한**.

## Desenvolvimento

O projeto usa Swift, AppKit e SwiftUI, sem dependências externas. O pacote foi compilado com Swift 6.3.3 e SDK do macOS 26.5. A versão mínima do executável é macOS 13. Os scripts usam o conjunto de ferramentas validado quando ele já existe ou o Swift compatível do ambiente.

```sh
./scripts/check.sh
./scripts/check.sh -c release
./scripts/package.sh
./scripts/verify.sh dist/Hangul-no-Mac-0.3.0-universal.zip
```

Os testes usam elementos simulados e não precisam de Acessibilidade. Para conferir também os pacotes locais do Finder, Notas, Calculadora, AppKit, Chrome e Ghostty, quando presentes, use `HANGUL_CHECK_LOCAL_PACKS=1 ./scripts/check.sh -c release`. Os exemplos de texto podem variar entre versões desses aplicativos. O empacotamento gera um ZIP universal e o respectivo SHA-256 em `dist/`. Esses comandos não instalam nem abrem o aplicativo.

Consulte as [decisões técnicas](docs/ARQUITETURA.md) para entender o custo das consultas e como acrescentar vocabulário.
