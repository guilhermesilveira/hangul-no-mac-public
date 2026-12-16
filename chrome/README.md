# Hangul na Web · 한

Aprenda coreano enquanto lê em português ou inglês no Chrome. Na frase “Levei um livro para casa”, a extensão pode mostrar “Levei um **책** para casa”. A tradução ocupa o lugar da palavra na própria linha e fica ali até você pedir o original.

**[Baixar Hangul na Web 0.1.0 para Chrome](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/download/chrome-v0.1.0/Hangul-na-Web-0.1.0.zip)** · [Versão de teste e verificação SHA-256](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/chrome-v0.1.0)

![Leitura em português com palavras em coreano, a palavra aprendida 거리 pontilhada e o original leite revelado após o clique.](docs/leitura.png)

## Instalar e testar

1. Extraia o ZIP e deixe a pasta em um local permanente. Quem já tem o código pode usar diretamente a pasta [extension](extension).
2. No Chrome de computador, abra `chrome://extensions` e ative **Modo do desenvolvedor**.
3. Clique em **Carregar sem compactação** (*Load unpacked*) e selecione a pasta que contém `manifest.json`. Veja também o [guia do Chrome](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world#load-unpacked).
4. Abra o menu de extensões, fixe **Hangul na Web** e clique em **Testar em uma leitura**. O texto de exemplo tem versões em português e em inglês. O progresso nele também conta.
5. Recarregue as páginas que já estavam abertas. Em um site que quer ler sem mudanças, abra o ícone e clique em **Pausar aqui**.

A extensão é independente do app de macOS. Dispensa Acessibilidade, captura de tela, conta e chave de API. A versão de teste é distribuída pelo GitHub. Para atualizá-la, exporte o progresso, substitua os arquivos na mesma pasta, clique em **Recarregar** na ficha da extensão e recarregue as abas.

## Como uma palavra passa a aparecer sempre

| Durante a leitura | O que acontece |
| --- | --- |
| A palavra em coreano fica visível por 2 segundos contínuos | Ganha 5 pontos, uma vez por palavra por página. A aba precisa estar ativa e em foco. |
| Você lê a palavra em 20 páginas | Ao atingir 100 pontos, ela passa a aparecer em coreano nas próximas leituras. |
| Você deixa o mouse sobre a tradução por cerca de meio segundo | Ela vai direto a 100 pontos. O sublinhado verde fica pontilhado. |
| Você clica na tradução | A grafia original aparece em âmbar até outro clique. Enter e espaço também alternam. Um clique rápido não marca a palavra como aprendida. |
| Você seleciona uma palavra do texto original e abre a extensão | Pode marcar **Já sei esta palavra** ou adicionar uma tradução ao vocabulário. |

O padrão é **5% de palavras novas ou em estudo**, além das aprendidas. Em um trecho de 100 palavras com 12 ocorrências aprendidas e traduções suficientes, a meta é ver 17 em coreano. O controle vai de 0% a 100%. Com 0% ficam só as aprendidas. Com 100% aparecem todas as ocorrências elegíveis. Não há limite diário.

A extensão distribui as escolhas ao longo da leitura e dá preferência a palavras diferentes. Em trechos curtos, pode escolher uma primeira palavra mesmo quando o arredondamento daria zero. O número efetivo depende do vocabulário disponível e de como o site organiza o texto.

Uma palavra repetida no mesmo artigo, escondida, encoberta no centro ou fora da tela não rende pontos extras. É preciso que pelo menos 80% da ocorrência esteja na área visível. Sair da aba interrompe a contagem dos 2 segundos. Recarregar a página ou navegar para outro artigo inicia uma nova oportunidade. Pular para outro parágrafo com uma âncora mantém a contagem da leitura atual.

## Minhas palavras

- O dicionário inclui 1.162 conceitos, com 2.792 formas em português e 2.345 em inglês. Formas relacionadas compartilham o progresso. Aprender **집** em “casa” também vale para “casas”, “house” e “home”.
- Em **Minhas palavras**, procure pelo original ou pelo coreano. **Já sei** antecipa o aprendizado e **Voltar a estudar** zera aquela palavra.
- Em **Adicionar palavra**, informe uma forma em português ou inglês e a tradução em hangul. A tradução pessoal tem prioridade para aquela grafia naquele idioma. Desmarque **Já sei essa palavra** se quiser estudá-la aos poucos.
- Em navegadores compatíveis, **Sugerir com o tradutor do Chrome** consulta primeiro o dicionário e pode usar o [tradutor local do Chrome](https://developer.chrome.com/docs/ai/translator-api) para a palavra escolhida. O Chrome pode precisar baixar o pacote de idiomas. Confira o sentido antes de salvar. A leitura normal funciona com o vocabulário local, inclusive sem esse recurso.
- Em **Ajustes**, escolha o idioma de origem, mude a meta de 20 aparições para 4 ou desligue o avanço passivo. A detecção automática combina o idioma declarado no texto com pistas das frases.
- Para levar seu progresso a outro computador, use **Exportar** e **Importar** em **Ajustes**. O arquivo contém as palavras pessoais e as pontuações. A importação mantém o maior progresso e preserva traduções pessoais já existentes. Guarde a cópia antes de remover a extensão ou trocar de perfil.

## Alcance e privacidade

O Chrome solicita acesso a sites HTTP e HTTPS para que o [script de conteúdo](https://developer.chrome.com/docs/extensions/develop/concepts/content-scripts) possa alterar o texto exibido. O trabalho é feito no navegador, em pequenos blocos. A extensão localiza trechos em segundo plano, escolhe palavras perto da área visível e acompanha mudanças na página. A seleção permanece estável durante a leitura. Pausar restaura o original.

O vocabulário e as configurações ficam no [armazenamento local do perfil](https://developer.chrome.com/docs/extensions/reference/api/storage). A extensão registra o domínio só quando você pausa um site. Não guarda histórico de navegação, frases, imagens nem endereços das páginas lidas. Não envia os textos a servidores de tradução. Como a mudança faz parte do conteúdo da página, o próprio site pode ver o texto alterado e o estilo das palavras. Copiar uma passagem pode incluir o coreano. Pause a leitura se precisar do texto integral original.

Os menus do Chrome e de outros programas continuam no idioma do sistema. O leitor pula links, botões, formulários, editores, código, áreas de navegação e trechos marcados para não traduzir. Atua no documento HTML principal. Páginas internas do Chrome, documentos protegidos, PDFs, imagens, quadros incorporados e janelas anônimas ficam fora. Sites que redesenham o texto continuamente podem desfazer as mudanças.

As traduções são de vocabulário. Verbos aparecem em forma de dicionário. A ordem das palavras e a gramática continuam as da página. Há filtros para ambiguidades comuns, mas uma palavra com vários sentidos pode receber uma tradução inadequada. Clique para conferir o original ou cadastre uma tradução pessoal.

## Desenvolvimento

O diretório [extension](extension) é a extensão completa, sem etapa de compilação. Os testes usam Node.js 20 ou mais recente e o Playwright como dependência de desenvolvimento. Execute a partir de `chrome/`.

```sh
npm ci
npm test
npx playwright install chromium
npm run test:browser
FULL_EXPOSURES=1 npm run test:browser
npm run package
```

O teste de navegador usa um perfil temporário e páginas sintéticas interceptadas localmente. A versão longa percorre 20 páginas com três ocorrências da mesma palavra em cada uma. Também confere que o original revelado e a tradução ao lado continuam visíveis por mais de 30 segundos. A suíte testa persistência após fechar e reabrir o navegador, foco, rolagem, texto encoberto, atalhos, navegação dinâmica, pausas e exportação. O teste curto começa os dois últimos passos com 90 pontos.

O empacotamento requer `zip` e `unzip`. Ele seleciona os 20 arquivos da extensão e grava o ZIP e seu SHA-256 em `dist/` na raiz do repositório. Para testar uma cópia já extraída, use `FULL_EXPOSURES=1 node tests/browser.cjs /caminho/da/pasta`.
