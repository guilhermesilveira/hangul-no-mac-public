# Hangul na Web · 한

Aprenda idiomas enquanto lê no Chrome. O dicionário local traduz do português e do inglês para o coreano. Um servidor opcional permite escolher entre 16 idiomas de estudo e traduz as frases que você já consegue ler por inteiro.

**[Baixar Hangul na Web 0.4.0 para Chrome](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/download/chrome-v0.4.0/Hangul-na-Web-0.4.0.zip)** · [Versão de teste e verificação SHA-256](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/chrome-v0.4.0)

![Leitura em português com palavras em coreano, a palavra aprendida 거리 pontilhada e o original leite revelado após o clique.](docs/leitura.png)

## Instalar e testar

1. Extraia o ZIP e deixe a pasta em um local permanente. Quem já tem o código pode usar diretamente a pasta [extension](extension).
2. No Chrome de computador, abra `chrome://extensions` e ative **Modo do desenvolvedor**.
3. Clique em **Carregar sem compactação** (*Load unpacked*) e selecione a pasta que contém `manifest.json`. Veja também o [guia do Chrome](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world#load-unpacked).
4. Abra o menu de extensões, fixe **Hangul na Web** e clique em **Testar em uma leitura**. O texto de exemplo tem versões em português e em inglês. O progresso nele também conta.
5. Recarregue as páginas que já estavam abertas. Em um site que quer ler sem mudanças, abra o ícone e clique em **Pausar aqui**.

A extensão é independente do app de macOS. O modo local dispensa Acessibilidade, captura de tela, conta e chave de API. A versão de teste é distribuída pelo GitHub.

### Atualizar preservando o progresso

1. Exporte uma cópia do progresso em **Ajustes**. Feche as abas da extensão.
2. Substitua os arquivos na mesma pasta que o Chrome já usa. Mantenha `manifest.json` diretamente nessa pasta.
3. Em `chrome://extensions`, clique na seta circular **Recarregar** do Hangul na Web. Confira a versão **0.4.0** e recarregue as páginas onde quer ler.

Se aparecer **Ação desconhecida** ao abrir os Ajustes ou testar a conexão, o Chrome pode estar executando a versão antiga em segundo plano. Recarregue a extensão antes de tentar de novo. A tela nova também oferece um botão **Recarregar extensão** quando detecta essa situação. Evite remover a extensão, pois isso apaga o armazenamento local.

## Tradução por servidor

1. Abra o ícone da extensão e entre em **Ajustes**.
2. Selecione **Idioma que quero aprender**. Deixe **Idioma da página** em **Detectar**, ou indique a origem se o site informar o idioma errado.
3. Em **Servidor de tradução**, importe o arquivo de conexão privado ou cole o endereço HTTPS e o token. Confira o destino e clique em **Testar e conectar**. A confirmação exige que o modelo responda a um pedido de teste.
4. Abra uma matéria. O servidor pode traduzir palavras fora do dicionário. O conteúdo continua legível enquanto as respostas chegam. Páginas e trechos identificados no idioma de estudo são preservados.

O servidor é opcional. O modelo fica no computador que hospeda o [serviço de tradução](../server/README.md). URL e token são definidos por quem opera o serviço. A extensão distribuída não traz um servidor pré-configurado.

Os idiomas disponíveis são alemão, árabe, chinês simplificado, coreano, espanhol, francês, hindi, holandês, inglês, italiano, japonês, polonês, português, russo, turco e vietnamita. A qualidade varia conforme o idioma. A divisão de palavras e o reconhecimento automático podem falhar em textos curtos ou mistos.

O contexto distingue, por exemplo, “partida” em uma final de futebol (**경기**) e no horário de uma viagem (**출발**). O leitor envia a expressão com parte da frase e até 140 caracteres de título ou seção. As chamadas reúnem até oito expressões. O progresso dos novos termos usa a origem, o destino, a palavra e a tradução recebida. É uma aproximação do sentido. Variações de tradução podem criar entradas diferentes.

**Pausar servidor** conserva o acesso no perfil. **Esquecer acesso** remove URL e token desse perfil. O progresso continua salvo. Em coreano, o dicionário local continua disponível ao pausar o servidor ou se a conexão falhar. Em outras línguas, sem servidor o leitor usa apenas as traduções pessoais disponíveis.

## Como uma palavra passa a aparecer sempre

| Durante a leitura | O que acontece |
| --- | --- |
| A palavra traduzida fica visível por 2 segundos contínuos | Ganha 5 pontos, uma vez por palavra por página. A aba precisa estar ativa e em foco. |
| Você lê a palavra em 20 páginas | Ao atingir 100 pontos, ela passa a aparecer traduzida nas próximas leituras. |
| Você deixa o mouse sobre a tradução por cerca de meio segundo | A palavra vai a 100 pontos em todas as ocorrências. Outra palavra disponível entra na hora, de preferência no trecho visível. |
| Você clica na tradução | A grafia original aparece em âmbar até outro clique. Enter e espaço também alternam. Um clique rápido não marca a palavra como aprendida. |
| Você seleciona uma palavra ou expressão no original e abre a extensão | Pode marcar **Já sei**, personalizar uma tradução existente ou cadastrar uma nova. |

O padrão é **5% de palavras novas**. Em um trecho de 100 palavras, o leitor tenta sortear cinco termos diferentes, além dos que você conhece e dos que estão em estudo. Se “livro” for escolhido e aparecer seis vezes, as seis ocorrências mudam. As repetições ocupam uma só vaga. O leitor aplica a escolha também em parágrafos anteriores e nos que vão entrando na tela. Cada ocorrência é interpretada em seu próprio contexto.

A meta vai de 0% a 100%. Com 0% ficam só as aprendidas. Com 100% aparecem todas as ocorrências elegíveis. Em trechos curtos, o leitor pode escolher uma primeira palavra mesmo quando o arredondamento daria zero. Não há limite diário. A disponibilidade de traduções e as repetições influenciam quanto do texto aparece no outro idioma.

Uma palavra repetida no mesmo artigo, escondida, encoberta no centro ou fora da tela não rende pontos extras. É preciso que pelo menos 80% da ocorrência esteja na área visível. Sair da aba interrompe a contagem dos 2 segundos. Recarregar a página ou navegar para outro artigo inicia uma nova oportunidade. Pular para outro parágrafo com uma âncora mantém a contagem da leitura atual.

## Da palavra à frase

Com o servidor conectado, a extensão pede uma tradução da frase inteira quando todas as palavras de estudo daquela frase chegam a 100 pontos. O modelo recebe a frase original e o contexto do título ou da seção. Assim pode ajustar ordem, concordância, partículas e tempo verbal. Artigos, preposições e outros elementos gramaticais que o leitor reconhece e não ensina separadamente acompanham a frase. Uma palavra desconhecida que não seja reconhecida como gramatical impede a troca.

Por exemplo, em “A menina leu um livro”, você pode ver “A 소녀 읽다 um 책” enquanto estuda. Depois de aprender as três palavras, a frase pode virar **그 소녀는 책을 읽었다.** Clique para ler o original inteiro. Se você já revelou uma palavra, o leitor espera que volte à tradução para agrupar a frase.

Cada frase do parágrafo avança separadamente. Uma frase longa demais, cortada por uma área protegida, com indícios de dados sensíveis ou sem uma resposta válida continua com as traduções individuais. A frase inteira nunca vira uma entrada no vocabulário ou no backup.

## Como o dicionário local usa o contexto

No rótulo de uma encomenda, “Data de envio” vira **발송일**. Clicar revela o rótulo inteiro. Em “Eu envio o pedido”, a mesma grafia corresponde ao verbo **보내다**. Para conferir esses usos, abra **Minhas palavras → Dicionário** e busque `envio`.

| Texto da página | Termo em coreano | Sentido |
| --- | --- | --- |
| O **envio** do pedido | 발송 | A remessa |
| Eu **envio** o pedido | 보내다 | Enviar, na forma de dicionário |
| **Data de envio** da encomenda | 발송일 | Dia da expedição |
| **Data prevista de envio** | 발송 예정일 | Previsão de expedição |
| **Data de envio** do formulário | 제출일 | Dia da submissão |
| **Data de envio** do e-mail | 보낸 날짜 | Dia em que a mensagem foi enviada |
| **Data de entrega** | 배송일 | Dia da entrega |

![Busca por envio com o substantivo, o verbo e os diferentes tipos de data separados no dicionário.](docs/sentidos.png)

Antes de sortear o que estudar, o leitor procura a expressão mais longa que conhece. Cada expressão ocupa uma vaga e tem pontuação própria. “Data de envio” e “shipping date” compartilham o progresso. Aprender “enviar” ou “data” isoladamente não ativa nenhuma parte desse rótulo.

Para alguns termos ambíguos, o leitor consulta as palavras próximas, até cinco de cada lado, dentro do mesmo trecho. Ele reconhece formatação simples como “Data de **envio**” e trata links, controles e células diferentes como limites. Os pontos antigos de “enviar” permanecem no verbo. A versão 0.1.0 não registrava o contexto de cada aparição, então os novos sentidos começam separados.

## Minhas palavras

- O dicionário local de coreano inclui 1.264 conceitos, com 3.012 formas em português e 2.515 em inglês. Formas relacionadas compartilham o progresso. Aprender **집** em “casa” também vale para “casas”, “house” e “home”.
- Em **Minhas palavras**, procure pelo original, pela tradução ou por um exemplo. **Já sei** antecipa o aprendizado e **Voltar a estudar** zera aquela palavra.
- Para corrigir uma tradução, clique nela na página, selecione o texto revelado, abra o ícone da extensão e escolha **Personalizar tradução**. Selecionar só “envio” em “Data de envio” também recupera a expressão completa.
- Em **Adicionar ao vocabulário**, informe até seis palavras e a tradução no idioma de estudo. A tradução pessoal tem prioridade para a mesma expressão no idioma escolhido. Dê preferência ao trecho específico. Assim, uma tradução para “cor da parede” mantém “parede” independente. Desmarque **Já sei** para estudá-la aos poucos.
- Com o servidor ativo, **Sugerir com o servidor** envia o campo Original e os idiomas. No modo local, em navegadores compatíveis, **Sugerir com o tradutor do Chrome** pode consultar o [tradutor local do Chrome](https://developer.chrome.com/docs/ai/translator-api) usando o campo Original inteiro. Se o campo de tradução estiver vazio, o primeiro clique aproveita uma tradução do dicionário quando há uma disponível. Clique novamente para pedir outra sugestão ao Chrome. Ele pode precisar baixar o pacote de idiomas. Confira o sentido antes de salvar.
- Em **Ajustes**, escolha o idioma de origem, mude a meta de 20 aparições para 4 ou desligue o avanço passivo. A detecção automática combina o idioma declarado no texto com pistas das frases.
- Para levar seu progresso a outro computador, use **Exportar** e **Importar** em **Ajustes**. O arquivo contém as palavras pessoais e as pontuações. A importação mantém o maior progresso e preserva traduções pessoais já existentes. Guarde a cópia antes de remover a extensão ou trocar de perfil.

## Alcance e privacidade

O Chrome solicita acesso a sites HTTP e HTTPS para que o [script de conteúdo](https://developer.chrome.com/docs/extensions/develop/concepts/content-scripts) possa alterar o texto exibido. O trabalho é feito no navegador, em pequenos blocos. A extensão localiza trechos em segundo plano, escolhe palavras perto da área visível e acompanha mudanças na página. A seleção permanece estável durante a leitura. Pausar restaura o original.

O vocabulário e as configurações ficam no [armazenamento local do perfil](https://developer.chrome.com/docs/extensions/reference/api/storage). A extensão registra o domínio só quando você pausa um site. Não guarda histórico de navegação, frases, imagens nem endereços das páginas lidas. O modo local não envia texto ao servidor de tradução. As credenciais do modo remoto ficam em IndexedDB na origem da extensão e são excluídas do backup. Não compartilhe o arquivo de conexão. Como a mudança faz parte do conteúdo da página, o próprio site pode ver o texto alterado e o estilo das palavras. Copiar uma passagem pode incluir o coreano. Pause a leitura se precisar do texto integral original.

Os menus do Chrome e de outros programas continuam no idioma do sistema. O leitor pula links, botões, formulários, editores, código, áreas de navegação e trechos marcados para não traduzir. Atua no documento HTML principal. Páginas internas do Chrome, documentos protegidos, PDFs, imagens, quadros incorporados e janelas anônimas ficam fora. Sites que redesenham o texto continuamente podem desfazer as mudanças.

Quando o servidor está ativo, ele recebe trechos do conteúdo de páginas habilitadas. A extensão não inclui URL de navegação, cookies, histórico nem a lista de palavras aprendidas na requisição. Mesmo assim, textos e títulos podem conter dados pessoais. Pause a leitura em sites sensíveis e use apenas um servidor em que você confie. O serviço e o proxy HTTPS podem processar esses dados.

Antes de completar a frase, o leitor conserva a ordem do texto original. Para verbos reconhecidos em coreano, ele tenta agrupar conjugações na forma de dicionário. As regras locais cobrem sentidos e expressões conhecidos. Em outros casos, uma palavra ambígua ainda pode receber uma tradução inadequada. Clique para conferir o original ou cadastre uma tradução pessoal.

## Desenvolvimento

O diretório [extension](extension) é a extensão completa, sem etapa de compilação. Os testes usam Node.js 22 ou mais recente e o Playwright como dependência de desenvolvimento. Execute a partir de `chrome/`.

```sh
npm ci
npm test
npm run test:server
npx playwright install chromium
npm run test:browser
FULL_EXPOSURES=1 npm run test:browser
npm run package
```

O teste de navegador usa um perfil temporário e páginas sintéticas interceptadas localmente. A versão longa percorre 20 páginas com três ocorrências da mesma palavra em cada uma. Também confere que o original revelado e a tradução ao lado continuam visíveis por mais de 30 segundos. A suíte testa persistência após fechar e reabrir o navegador, foco, rolagem, texto encoberto, atalhos, navegação dinâmica, pausas e exportação. O teste curto começa os dois últimos passos com 90 pontos.

A suíte de conexão usa respostas simuladas na camada de rede do Chrome, credenciais descartáveis e páginas fictícias. Ela verifica a atualização da extensão, os pedidos enviados, a troca de idioma, os sentidos, a reposição de termos, as frases completas, a revelação do original, a exportação e a persistência entre reinícios.

O empacotamento requer `zip` e `unzip`. Ele seleciona os 22 arquivos da extensão e grava o ZIP e seu SHA-256 em `dist/` na raiz do repositório. Para testar uma cópia já extraída, use `FULL_EXPOSURES=1 node tests/browser.cjs /caminho/da/pasta`.
