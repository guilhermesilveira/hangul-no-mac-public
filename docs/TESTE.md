# Primeiro teste em outro Mac

O ZIP contém um app universal de teste. Use um Mac com macOS 13 ou posterior. A verificação automática cobre a lógica e o pacote. Os passos abaixo dependem de uma sessão gráfica com Acessibilidade autorizada.

## Antes de começar

- Se quiser conferir os bytes, baixe o ZIP e o arquivo de mesmo nome terminado em `.sha256` na [página da versão](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.4.0). Na pasta dos dois arquivos, execute `shasum -a 256 -c Hangul-no-Mac-0.4.0-universal.zip.sha256`. Em caso de divergência, não abra o arquivo.
- Se já usa o Hangul, escolha **한 → Sair do Hangul no Mac**. Mova o app descompactado para Aplicativos e substitua a cópia anterior. Ao abrir, confirme **Hangul no Mac 0.4.0** no topo do menu **한**. A primeira abertura pode exigir a confirmação individual descrita pela [Apple](https://support.apple.com/pt-br/102445). Não prossiga se o sistema informar que encontrou software malicioso ou que o pacote está danificado.
- Autorize o app em **Privacidade e Segurança → Acessibilidade**. Consulte a [explicação da permissão](https://support.apple.com/pt-br/guide/mac-help/mh43185/mac). A janela inicial deve mostrar **Ativo nos outros apps**. Se o indicador continuar pendente, use **Conferir** ou saia pelo menu **한** e reabra o app. Depois de atualizar um binário com assinatura local, pode ser preciso retirar a entrada antiga e autorizar a nova cópia.

## Primeiro teste no Chrome e no T3 Code

1. Abra **한 → Ajustes e palavras → Ajustes**. Deixe **Apenas menus** desligado. Em **Ritmo das sugestões**, ative **Sugerir ao trocar de app**, **Renovar no mesmo app** e **Cartão de prática**. Selecione **30 s** e uma etiqueta. Feche os ajustes.
2. Alterne para o **Chrome** com **⌘ Tab**. Deixe a barra de ferramentas à vista e o ponteiro parado em uma área vazia. Sem clicar, procure uma etiqueta verde ao lado de um controle como **Recarregar**, **Downloads** ou **Extensões**. Se a busca não confirmar um controle, procure um cartão **Prática** em um canto.
3. Confira aos 5 e aos 28 segundos se a sugestão continua lá. Por volta de 30 segundos, procure a próxima palavra. Se o botão mudar ou desaparecer, a sugestão pode ser substituída antes. Experimente **한 → Sugerir agora** para adiantar a troca.
4. Alterne para o **T3 Code**. Deixe a barra lateral aberta. Entre os exemplos possíveis estão **New thread**, **Nova thread** e **Adicionar projeto**. Os botões disponíveis dependem do layout e da versão. A etiqueta do Chrome deve sair e uma nova busca deve ocorrer sem esperar 30 segundos. Confira que as mensagens e o conteúdo do editor continuam sem etiquetas.
5. Abra **Arquivo** ou **File** e mantenha o menu aberto por pelo menos cinco segundos. As dicas do menu devem continuar visíveis. Feche com **Esc** e confira se uma sugestão da janela volta sem novo clique. Depois, escolha um comando seguro e confira que a confirmação azul pode durar mais 2,8 segundos.
6. Coloque o ponteiro sobre o cartão **Prática**, quando aparecer. Ele deve mudar de canto. Esse cartão apresenta um termo para estudar e pode usar uma ação ausente da janela. Desligue **Cartão de prática** se desejar apenas sugestões sobre controles localizados. Se houver um único controle adequado, a sugestão ainda pode permanecer na próxima rodada.
7. Consulte **한 → Ajustes e palavras → Ajustes → Última busca na janela**. O resultado distingue um controle encontrado, um cartão de prática e uma tentativa sem controle novo. A medição fica separada das consultas do mouse.

## Variações de ritmo

1. Mude para **3** etiquetas e **15 s**. Abra um menu grande com **Sugerir ao apontar e clicar** ligado. Confira se aparecem até três sugestões verdes diferentes além da azul e se os cliques seguem para o programa. Em áreas estreitas, as etiquetas sem espaço são omitidas.
2. Desligue só **Renovar no mesmo app**. Alterne entre programas e aguarde 35 segundos. A sugestão ao entrar continua disponível e o relógio para. Inverta os dois controles e confira o comportamento oposto. Com os dois desligados, use **Sugerir agora** para uma busca manual.
3. Ative **Apenas menus**. As etiquetas automáticas da janela e os cartões devem sair. O ponteiro continua funcionando nos menus. Desative essa opção antes de voltar ao uso normal. As preferências sobrevivem à reinicialização. Após três minutos de inatividade no Mac, as sugestões automáticas ficam suspensas.

## Menus e aprendizado

| Passo | Resultado esperado |
| --- | --- |
| No Finder, selecione um arquivo comum e abra Arquivo ou File. | Uma pista para `파일` e, se houver outro item compatível, até uma pista verde naquele menu. |
| Pare em Abrir ou Open. Mova o ponteiro para o item verde. | Aparece `열기`. O item verde passa a ser o principal e outro vizinho pode entrar. |
| Escolha um comando seguro, como Nova Pasta em uma pasta temporária. | O Finder executa a ação. Se o app recebeu os dados a tempo, o par fica visível por alguns segundos. |
| Visite Abrir em quatro encontros distintos, deixando a etiqueta aparecer por mais de meio segundo e saindo do item entre eles. | Na próxima visita, `열기` pode ocupar o espaço do texto. Em um menu estreito, fica ao lado. |
| Abra o menu Arquivo no Editor de Texto e volte a Abrir. | O estágio aprendido continua valendo. Se o controle não tiver espaço, confirme o estágio na aba Palavras. |
| Pare sobre a palavra coberta por mais um segundo. Faça isso em dois encontros seguidos. | O original reaparece. Depois do segundo pedido, confira **Em prática** em **한 → Ajustes e palavras → Palavras**. |
| Vá a uma subpasta no Finder e pare sobre o botão Voltar. | Quando o botão expõe Voltar ou Back, aparece `뒤로`. Ative **Apenas menus** para suspender os botões. |
| Digite “Abrir” como texto em um documento. | O texto livre não ganha etiqueta. |
| Feche o menu, role o conteúdo e troque de app ou de mesa. | As sugestões voltam ao contexto da janela ativa. Uma confirmação de clique pode permanecer brevemente após o fechamento do menu. |
| Pause pelo menu 한, retome, saia e abra de novo. | As etiquetas param durante a pausa e o progresso sobrevive à reinicialização. |

## Traduções prontas e modelos locais

1. Em **Quando faltar a tradução**, selecione **Só dicionários**. No Ghostty, experimente **Split Right** ou **Dividir à direita**. No Chrome, procure **Transmitir**, quando disponível. As traduções esperadas são **오른쪽으로 창 나누기** e **전송**. Compare **Buscar** no menu e em um botão do Notas. Dependendo do pacote, o menu pode fornecer **찾기** e o botão **검색**. Os rótulos variam com a versão e o idioma.
2. Confira **Ajustes → Recursos de idioma**. Os totais referem-se a rótulos candidatos e podem incluir frases sem controle visível. Confira a origem da última etiqueta. O programa pode ter traduções prontas mesmo sem um pacote legível.
3. Selecione **Apple Intelligence**. Leia o estado do modelo local e dos dois pares de idiomas. Clique em **Testar tradução**. O teste usa “Agrupar camadas” e exibe a tradução, a origem e o tempo se houver uma resposta válida. Repita com **Tradutor da Apple**. O primeiro uso pode demorar mais. O teste não deve adicionar uma palavra ao seu progresso.
4. Em um Mac sem os recursos necessários, espere uma indicação de indisponibilidade, sem pedido de download. As traduções prontas continuam disponíveis. Em um Mac compatível, tente um comando sem tradução, com título curto e atalho de letra. Quando o modelo conseguir traduzi-lo, a etiqueta ficará ao lado do original. Mude de app durante a espera e confira que a resposta antiga não aparece no destino.
5. Em **Palavras**, selecione um comando descoberto na sessão. Em dois encontros distintos, deixe cada etiqueta visível por mais de meio segundo e confira **Em prática**. Ao reabrir o Hangul, o nome descoberto sai da lista até o comando aparecer de novo. O estágio deve continuar de onde parou. Se atualizou de uma versão anterior, confira também uma palavra aprendida antes da atualização.

## Se uma etiqueta não aparecer

1. Confira a versão no topo de **한**, o estado da permissão e os ajustes de ritmo. O app não observa a própria janela. Com **Apenas menus** desligado, use **한 → Sugerir agora** no Chrome ou no T3 Code.
2. Experimente um item habilitado e curto, como **Arquivo → Nova Pasta**. Espere a leitura inicial do pacote ao trocar de programa. A sugestão pode ser omitida por falta de espaço, tempo ou vizinhos elegíveis, por uma ambiguidade ou porque o título não corresponde a um rótulo conhecido em português ou inglês.
3. Em **Ajustes**, confira a última medição. Ela mostra o número de consultas e o tempo do processamento em segundo plano. Não inclui a espera do mouse nem a apresentação gráfica. Não há histórico.
4. Se um app específico falhar, compare com o Finder. Para comunicar o resultado, bastam o programa e a versão, o título genérico do comando, a versão do macOS, a posição do monitor e a medição. Não é preciso enviar capturas de documentos ou nomes de arquivos.

Para retirar o aplicativo, use **한 → Sair do Hangul no Mac**, revogue a permissão de Acessibilidade e remova o app de Aplicativos. Para zerar o aprendizado antes de removê-lo, use **Palavras → Recomeçar tudo**.
