# Hangul no Mac · 한

Aprenda coreano nos menus e controles que já usa. O Mac continua no idioma original. O app de barra de menus mostra uma tradução perto do ponteiro e pode sugerir mais uma palavra no mesmo grupo. Reconhece 256 comandos em português e inglês.

## Para testar em outro Mac

1. Baixe **[Hangul-no-Mac-0.1.0-universal.zip](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/download/v0.1.0/Hangul-no-Mac-0.1.0-universal.zip)** na [versão de teste](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.1.0). O pacote já traz o executável para Macs Intel e Apple Silicon com macOS 13 ou posterior.
2. Descompacte e arraste **Hangul no Mac.app** para **Aplicativos** antes de abrir. A assinatura é local (ad hoc), sem notarização da Apple. Se aparecer um aviso de desenvolvedor não verificado, confira a origem do download e siga a [orientação da Apple](https://support.apple.com/pt-br/102445) para esse app. Mantenha as proteções gerais do Mac habilitadas.
3. Abra o app e clique em **Pedir permissão…**. Ative **Hangul no Mac** em **Ajustes do Sistema → Privacidade e Segurança → Acessibilidade**. Essa é uma permissão ampla. O app usa apenas consultas de leitura e notificações. Ele não pede gravação de tela nem monitoramento do teclado. Se o macOS pedir, encerre o app e abra de novo.
4. Volte ao Finder e abra **Arquivo** ou **File**. Procure `파일` e uma segunda palavra próxima a outro comando. Pare sobre **Abrir** ou **Open** para ver `열기`. Use um documento de teste selecionado para que o comando esteja habilitado.
5. Clique em **한** na barra de menus para pausar, limitar a menus, desligar a sugestão extra, preservar sempre o texto original ou sair. Fechar a janela de ajustes deixa o app ativo.

Veja o [roteiro de teste e diagnóstico](docs/TESTE.md) para verificar outros controles, a persistência do progresso e a latência no Mac de destino.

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

A busca é local e usa o rótulo completo. Não há OCR, imagens da tela, serviço de tradução, conta, telemetria ou lista de cliques. A cada controle corresponde **um byte** de progresso, totalizando 256 bytes de dados, além dos ajustes do macOS. As opções ficam nas preferências de `br.com.guilhermesilveira.HangulNoMac`. A última palavra e a última medição de tempo ficam só na memória.

O app só lê os controles do programa em primeiro plano. Ele ignora a própria interface e alguns gerenciadores de senha. Uma interface desenhada pelo próprio app ou um menu fechado antes de responder pode não mostrar nada. A posição exata do texto é estimada a partir do retângulo de Acessibilidade. Em caso de desalinhamento, desligue **Coreano sobre o texto conhecido** em **한**.

## Desenvolvimento

O projeto usa Swift, AppKit e SwiftUI, sem dependências externas. O pacote foi compilado com Swift 6.3.3 e SDK do macOS 26.5. A versão mínima do executável é macOS 13. Os scripts usam o conjunto de ferramentas validado quando ele já existe ou o Swift compatível do ambiente.

```sh
./scripts/check.sh
./scripts/check.sh -c release
./scripts/package.sh
./scripts/verify.sh dist/Hangul-no-Mac-0.1.0-universal.zip
```

Os testes usam elementos simulados e não precisam de Acessibilidade. O empacotamento gera um ZIP universal e o respectivo SHA-256 em `dist/`. Esses comandos não instalam nem abrem o aplicativo.

Consulte as [decisões técnicas](docs/ARQUITETURA.md) para entender o custo das consultas e como acrescentar vocabulário.
