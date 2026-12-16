# Hangul no Mac · 한

Aprenda coreano nos menus, botões, abas e barras de ferramentas que já usa. O Mac continua no idioma original. O Hangul consulta os recursos de idioma do aplicativo em primeiro plano e sugere uma tradução perto do controle.

No Notas, por exemplo, o mesmo **Buscar** pode corresponder a **찾기** no menu ou **검색** em um botão. O Hangul cruza o rótulo completo com o tipo do controle e seu identificador de Acessibilidade, quando disponível. Se ainda houver duas respostas igualmente plausíveis, deixa o original visível.

## Para testar em outro Mac

1. Baixe **[Hangul-no-Mac-0.2.0-universal.zip](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/download/v0.2.0/Hangul-no-Mac-0.2.0-universal.zip)** na [versão de teste](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.2.0). O pacote já traz o executável para Macs Intel e Apple Silicon com macOS 13 ou posterior.
2. Descompacte e arraste **Hangul no Mac.app** para **Aplicativos** antes de abrir. A assinatura é local (ad hoc), sem notarização da Apple. Se aparecer um aviso de desenvolvedor não verificado, confira a origem do download e siga a [orientação da Apple](https://support.apple.com/pt-br/102445) para esse app. Mantenha as proteções gerais do Mac habilitadas.
3. Abra o app e clique em **Pedir permissão…**. Ative **Hangul no Mac** em **Ajustes do Sistema → Privacidade e Segurança → Acessibilidade**. Essa é uma permissão ampla. O app usa apenas consultas de leitura e notificações. Ele não pede gravação de tela nem monitoramento do teclado. Se o macOS pedir, encerre o app e abra de novo.
4. Volte ao Finder e abra **Arquivo** ou **File**. Procure `파일` e uma segunda palavra próxima a outro comando. Pare sobre **Abrir** ou **Open** para ver `열기`. Use um documento de teste selecionado para que o comando esteja habilitado.
5. Feche o menu, mova o ponteiro na janela e deixe-o parado por alguns segundos. Um controle visível pode receber uma sugestão verde. Em **한 → Ajustes e palavras**, confira de onde veio a última tradução ou desligue **Descobrir na janela ativa**. Fechar os ajustes deixa o app ativo.

Veja o [roteiro de teste e diagnóstico](docs/TESTE.md) para verificar outros controles, a persistência do progresso e a latência no Mac de destino.

## Como surgem comandos novos

1. Ao ativar um app, o Hangul procura os rótulos em português e inglês e os equivalentes em coreano usando as mesmas chaves. Lê tabelas de localização do macOS e pacotes de idioma compatíveis do Chromium e do Electron.
2. Quando falta um par, procura nos recursos de controles compartilhados do macOS e no vocabulário básico. Os 256 comandos da versão inicial continuam disponíveis para preservar o progresso.
3. Se o pacote contém o rótulo original sem tradução, o Hangul pode usar a [tradução local da Apple](https://developer.apple.com/documentation/translation/translationsession/init(installedsource:target:)) no macOS 26 ou posterior, com os dois idiomas já instalados. Ele não solicita downloads. Um texto desconhecido encontrado na janela nunca é enviado ao tradutor.

As consultas acontecem ao apontar, clicar ou abrir menus. **Descobrir na janela ativa** também dá uma oportunidade de sugestão a cada oito segundos quando houve atividade. O Hangul examina um trecho da janela e até um grupo de controles. Só mostra uma sugestão após conferir o centro do controle na tela. **Apenas menus** suspende essa busca. **Uma palavra extra** controla o sorteio de um vizinho durante a interação.

## Como o ritmo funciona

A etiqueta azul acompanha o comando em foco. A verde sugere um vizinho visível. Ao apontar para a sugestão, ela pode virar a palavra principal. Os cliques seguem para o app original.

- O ponteiro precisa parar por cerca de **180 ms**. Um clique pode mostrar a palavra imediatamente. A etiqueta dura até **2,8 s**.
- O progresso avança por encontros visíveis de pelo menos **450 ms**. Passar o mouse e clicar enquanto o mesmo rótulo continua na tela conta uma vez. Não há cotas, virada de dia ou revisão obrigatória.
- Nos dois primeiros encontros, o original segue visível com uma pista em coreano. A partir do terceiro, o coreano vem primeiro no par. Depois de quatro encontros completos, ele pode cobrir o texto de menus com espaço suficiente. Nos demais controles, a etiqueta fica ao lado.
- Pare por mais **1,1 s** sobre um item avançado para ver a tradução de apoio. Duas consultas consecutivas em encontros distintos com o original coberto devolvem a palavra ao estágio bilíngue. Uma consulta isolada não rebaixa a palavra.
- Em **한 → Ajustes e palavras → Palavras**, escolha manualmente o estágio de qualquer comando. Há também uma opção rápida de mais ajuda para a última palavra reconhecida.

A contagem representa exposição. Ela não mede fluência. `Abrir`, `Abrir…` e `Open` compartilham um único progresso, mesmo em programas diferentes.

## Limites e privacidade

O app depende do que cada programa expõe à Acessibilidade do macOS. Menus nativos, botões, caixas de seleção, opções de rádio, abas e barras de ferramentas são candidatos. Campos editáveis, texto de documentos, células de tabelas e descrições de janelas não são fontes de vocabulário. Um rótulo dinâmico como “Copiar relatório.pdf” não corresponde a “Copiar”.

O processamento é local. O Hangul não usa OCR, imagens da tela, conta, telemetria nem histórico de cliques. O progresso antigo ocupa 256 bytes. Cada expressão nova com progresso acrescenta nove bytes aos dados das preferências de `br.com.guilhermesilveira.HangulNoMac`. O identificador deriva da expressão coreana. Aplicativos diferentes compartilham a mesma descoberta quando ensinam o mesmo texto coreano.

**Palavras** mostra primeiro os rótulos descobertos na sessão atual. Ao encerrar, permanecem os identificadores e as pontuações. Os textos das descobertas reaparecem na lista assim que forem reconhecidos novamente. Ler uma tabela de idioma não conta como encontro.

O app só lê os controles do programa em primeiro plano. Ele ignora a própria interface e alguns gerenciadores de senha. Uma interface desenhada pelo próprio app ou um menu fechado antes de responder pode não mostrar nada. A posição exata do texto é estimada a partir do retângulo de Acessibilidade. Traduções automáticas e comandos reconhecidos como sensíveis, como apagar ou comprar, ficam ao lado. Em caso de desalinhamento, desligue **Coreano sobre o texto conhecido** em **한**.

## Desenvolvimento

O projeto usa Swift, AppKit e SwiftUI, sem dependências externas. O pacote foi compilado com Swift 6.3.3 e SDK do macOS 26.5. A versão mínima do executável é macOS 13. Os scripts usam o conjunto de ferramentas validado quando ele já existe ou o Swift compatível do ambiente.

```sh
./scripts/check.sh
./scripts/check.sh -c release
./scripts/package.sh
./scripts/verify.sh dist/Hangul-no-Mac-0.2.0-universal.zip
```

Os testes usam elementos simulados e não precisam de Acessibilidade. Para conferir também os pacotes locais do Finder, Notas, Calculadora, AppKit e Chrome, quando presente, use `HANGUL_CHECK_LOCAL_PACKS=1 ./scripts/check.sh -c release`. Os exemplos de texto podem variar entre versões desses aplicativos. O empacotamento gera um ZIP universal e o respectivo SHA-256 em `dist/`. Esses comandos não instalam nem abrem o aplicativo.

Consulte as [decisões técnicas](docs/ARQUITETURA.md) para entender o custo das consultas e como acrescentar vocabulário.
