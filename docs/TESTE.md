# Primeiro teste em outro Mac

O ZIP contém um app universal de teste. Use um Mac com macOS 13 ou posterior. A verificação automática cobre a lógica e o pacote. Os passos abaixo dependem de uma sessão gráfica com Acessibilidade autorizada.

## Antes de começar

- Se quiser conferir os bytes, baixe o ZIP e o arquivo de mesmo nome terminado em `.sha256` na [página da versão](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.3.0). Na pasta dos dois arquivos, execute `shasum -a 256 -c Hangul-no-Mac-0.3.0-universal.zip.sha256`. Em caso de divergência, não abra o arquivo.
- Mova o app descompactado para Aplicativos. A primeira abertura pode exigir a confirmação individual descrita pela [Apple](https://support.apple.com/pt-br/102445). Não prossiga se o sistema informar que encontrou software malicioso ou que o pacote está danificado.
- Autorize o app em **Privacidade e Segurança → Acessibilidade**. Consulte a [explicação da permissão](https://support.apple.com/pt-br/guide/mac-help/mh43185/mac). A janela inicial deve mostrar **Ativo nos outros apps**. Se o indicador continuar pendente, use **Conferir** ou saia pelo menu **한** e reabra o app. Depois de atualizar um binário com assinatura local, pode ser preciso retirar a entrada antiga e autorizar a nova cópia.

## Roteiro rápido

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
| Feche o menu, role o conteúdo e troque de app ou de mesa. | Etiquetas ancoradas saem. Uma tradução de clique pode permanecer brevemente após o fechamento do menu. |
| Pause pelo menu 한, retome, saia e abra de novo. | As etiquetas param durante a pausa e o progresso sobrevive à reinicialização. |

## Troca de app e ritmo de exposição

1. Em **한 → Ajustes e palavras → Ajustes → Ritmo das sugestões**, confira se **Apenas menus** está desligado, ligue **Sugerir ao trocar de app** e **Renovar no mesmo app**, selecione **30 s** e uma etiqueta. Feche os ajustes. Alterne entre Finder e Notas com **⌘ Tab**. Se a janela oferecer controles compatíveis, procure uma sugestão verde logo após a troca, sem esperar meio minuto. Faça duas trocas rápidas e confirme que as etiquetas do app anterior não aparecem no novo.
2. Fique na mesma janela com uma barra de ferramentas visível e o ponteiro em uma área vazia. Aguarde duas rodadas de 30 s sem mover o mouse. Havendo alternativas, a sugestão muda e sai após quatro segundos. Uma rodada pode ficar vazia se a janela só oferecer os mesmos comandos, se estiver ocupada ou se os controles estiverem encobertos. Depois de três minutos sem atividade do Mac, as rodadas param de gerar etiquetas.
3. Mude para **3** etiquetas e **15 s**. Abra um menu grande com **Sugerir ao apontar e clicar** ligado. Deve ser possível ver até três sugestões verdes diferentes além da azul. Confira que os cliques passam para o menu. Experimente um menu estreito e verifique que as etiquetas que não couberem são omitidas.
4. Desligue só **Renovar no mesmo app**. Alterne entre programas e aguarde 35 segundos. A sugestão ao entrar continua disponível e o relógio para. Inverta os dois controles e confira o comportamento oposto. **Apenas menus** suspende ambas as formas automáticas. O ponteiro continua funcionando em menus. Feche e reabra o app para conferir se as preferências foram mantidas.

## Traduções prontas e modelos locais

1. Em **Quando faltar a tradução**, selecione **Só dicionários**. No Ghostty, experimente **Split Right** ou **Dividir à direita**. No Chrome, procure **Transmitir**, quando disponível. As traduções esperadas são **오른쪽으로 창 나누기** e **전송**. Compare **Buscar** no menu e em um botão do Notas. Dependendo do pacote, o menu pode fornecer **찾기** e o botão **검색**. Os rótulos variam com a versão e o idioma.
2. Confira **Ajustes → Recursos de idioma**. Os totais referem-se a rótulos candidatos e podem incluir frases sem controle visível. Confira a origem da última etiqueta. O programa pode ter traduções prontas mesmo sem um pacote legível.
3. Selecione **Apple Intelligence**. Leia o estado do modelo local e dos dois pares de idiomas. Clique em **Testar tradução**. O teste usa “Agrupar camadas” e exibe a tradução, a origem e o tempo se houver uma resposta válida. Repita com **Tradutor da Apple**. O primeiro uso pode demorar mais. O teste não deve adicionar uma palavra ao seu progresso.
4. Em um Mac sem os recursos necessários, espere uma indicação de indisponibilidade, sem pedido de download. As traduções prontas continuam disponíveis. Em um Mac compatível, tente um comando sem tradução, com título curto e atalho de letra. Quando o modelo conseguir traduzi-lo, a etiqueta ficará ao lado do original. Mude de app durante a espera e confira que a resposta antiga não aparece no destino.
5. Em **Palavras**, selecione um comando descoberto na sessão. Em dois encontros distintos, deixe cada etiqueta visível por mais de meio segundo e confira **Em prática**. Ao reabrir o Hangul, o nome descoberto sai da lista até o comando aparecer de novo. O estágio deve continuar de onde parou. Se atualizou de uma versão anterior, confira também uma palavra aprendida antes da atualização.

## Se uma etiqueta não aparecer

1. Confira **한**, o estado da permissão e os ajustes **Apenas menus** e **Sugerir ao apontar e clicar**. O app não observa a própria janela.
2. Experimente um item habilitado e curto, como **Arquivo → Nova Pasta**. Espere a leitura inicial do pacote ao trocar de programa. A sugestão pode ser omitida por falta de espaço, tempo ou vizinhos elegíveis, por uma ambiguidade ou porque o título não corresponde a um rótulo conhecido em português ou inglês.
3. Em **Ajustes**, confira a última medição. Ela mostra o número de consultas e o tempo do processamento em segundo plano. Não inclui a espera do mouse nem a apresentação gráfica. Não há histórico.
4. Se um app específico falhar, compare com o Finder. Para comunicar o resultado, bastam o programa e a versão, o título genérico do comando, a versão do macOS, a posição do monitor e a medição. Não é preciso enviar capturas de documentos ou nomes de arquivos.

Para retirar o aplicativo, use **한 → Sair do Hangul no Mac**, revogue a permissão de Acessibilidade e remova o app de Aplicativos. Para zerar o aprendizado antes de removê-lo, use **Palavras → Recomeçar tudo**.
