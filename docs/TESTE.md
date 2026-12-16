# Primeiro teste em outro Mac

O ZIP contém um app universal de teste. Use um Mac com macOS 13 ou posterior. A verificação automática cobre a lógica e o pacote. Os passos abaixo dependem de uma sessão gráfica com Acessibilidade autorizada.

## Antes de começar

- Se quiser conferir os bytes, baixe o ZIP e o arquivo de mesmo nome terminado em `.sha256` na [página da versão](https://github.com/guilhermesilveira/hangul-no-mac-public/releases/tag/v0.2.0). Na pasta dos dois arquivos, execute `shasum -a 256 -c Hangul-no-Mac-0.2.0-universal.zip.sha256`. Em caso de divergência, não abra o arquivo.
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

## Testar as descobertas da versão 0.2

1. Ligue **Descobrir na janela ativa**, desligue **Apenas menus** e deixe uma janela com barra de ferramentas em primeiro plano. Mova o ponteiro e pare sobre uma área vazia. Após cerca de oito segundos, pode aparecer uma sugestão verde. Espere mais dois intervalos sem tocar no mouse. A janela parada não deve acumular encontros. Mova o ponteiro para permitir outra oportunidade.
2. Experimente um comando específico do programa. No Chrome em português, procure **Transmitir** no menu, se disponível. A tradução do pacote pode aparecer como **전송**. No Notas, compare **Buscar** no menu com o botão de busca. Quando os dois expõem esse mesmo título, o menu pode fornecer **찾기** e o botão **검색**. Os rótulos variam conforme a versão e o idioma.
3. Confira **한 → Ajustes e palavras → Ajustes → Recursos de idioma**. O número de candidatos vem das tabelas do último app e pode incluir frases sem controle visível. Verifique a origem da última etiqueta. Se o programa não tiver uma tabela legível, o macOS e o vocabulário básico ainda podem reconhecer comandos comuns.
4. Em **Palavras**, procure uma descoberta. Deixe a etiqueta visível por pelo menos meio segundo em dois encontros distintos e confira **Em prática**. Ao encerrar e reabrir o Hangul, o nome sai da lista até o comando aparecer de novo. O estágio deve continuar de onde parou. Se já usava a versão 0.1, confira também um comando aprendido antes de atualizar.
5. Desligue **Descobrir na janela ativa**. O mouse e os menus continuam funcionando. Depois ligue **Apenas menus** e confirme que os botões e a descoberta periódica ficam suspensos.

O teste da tradução automática é opcional. Ele exige macOS 26 ou posterior, idiomas de origem e coreano já instalados e um rótulo de pacote sem tradução correspondente. A primeira consulta pode levar mais tempo. O original fica visível. Sem os idiomas instalados, nenhuma caixa de download deve ser aberta.

## Se uma etiqueta não aparecer

1. Confira **한**, o estado da permissão e os ajustes **Apenas menus** e **Uma palavra extra**. O app não observa a própria janela.
2. Experimente um item habilitado e curto, como **Arquivo → Nova Pasta**. Espere a leitura inicial do pacote ao trocar de programa. A sugestão pode ser omitida por falta de espaço, tempo ou vizinhos elegíveis, por uma ambiguidade ou porque o título não corresponde a um rótulo conhecido em português ou inglês.
3. Em **Ajustes**, confira a última medição. Ela mostra o número de consultas e o tempo do processamento em segundo plano. Não inclui a espera do mouse nem a apresentação gráfica. Não há histórico.
4. Se um app específico falhar, compare com o Finder. Para comunicar o resultado, bastam o programa e a versão, o título genérico do comando, a versão do macOS, a posição do monitor e a medição. Não é preciso enviar capturas de documentos ou nomes de arquivos.

Para retirar o aplicativo, use **한 → Sair do Hangul no Mac**, revogue a permissão de Acessibilidade e remova o app de Aplicativos. Para zerar o aprendizado antes de removê-lo, use **Palavras → Recomeçar tudo**.
