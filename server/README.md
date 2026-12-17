# Servidor de tradução do Hangul na Web

O serviço traduz expressões em contexto e frases completas. Uma instalação atende vários navegadores. O [Hy-MT3-1.8B](https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF) roda no Ollama do servidor. O navegador só precisa da [extensão](../chrome/README.md), do endereço HTTPS e do token.

## Preparação

Use Node.js 22 ou mais recente e uma versão do [Ollama](https://ollama.com/download) compatível com a arquitetura `hunyuan-dense`. O serviço usa apenas módulos nativos do Node.js. Execute os comandos na raiz do projeto.

1. Inicie um Ollama local dedicado. Use uma porta livre e mantenha a API na interface de loopback. Se já existir um serviço local, use a porta dele no próximo passo.

```sh
OLLAMA_HOST=127.0.0.1:11434 OLLAMA_NO_CLOUD=1 OLLAMA_NUM_PARALLEL=1 ollama serve
```

2. Em outro terminal, baixe a [versão GGUF do modelo](https://huggingface.co/docs/hub/ollama). O arquivo Q8_0 tem cerca de 1,9 GB. O consumo durante a inferência é maior.

```sh
OLLAMA_HOST=127.0.0.1:11434 ollama pull hf.co/tencent/Hy-MT3-1.8B-GGUF:Q8_0
```

3. Reserve um nome HTTPS sob seu controle. Configure um proxy reverso ou um [túnel](https://developers.cloudflare.com/tunnel/advanced/local-management/create-local-tunnel/) que encaminhe apenas esse endereço a `http://127.0.0.1:43128`. Mantenha a porta do Ollama privada. Exija TLS no proxy, preserve o cabeçalho Authorization e não registre esse cabeçalho nem o corpo das requisições. O navegador precisa enviar POST e, quando houver uma verificação de origem, OPTIONS.

4. Crie um arquivo privado fora do repositório. Substitua o domínio de exemplo pelo seu.

```sh
node server/configure.mjs "$HOME/.config/hangul/conexao.json" https://traducao.example
```

O comando gera um token aleatório de 256 bits. O JSON tem dois campos, `url` e `token`. O arquivo é criado com permissão 0600 e não sobrescreve um anterior. Qualquer pessoa que tenha acesso a ele pode usar o serviço. Transfira-o por um canal privado. Para trocar o token, gere outro arquivo, reinicie o serviço com o novo caminho e atualize os navegadores.

5. Inicie a API. Para mantê-la após reiniciar a máquina, execute tanto a API quanto o Ollama e o proxy sob o gerenciador de serviços do sistema.

```sh
OLLAMA_PORT=11434 MODEL_WARMUP=1 MODEL_KEEP_ALIVE=-1 \
  node server/main.mjs "$HOME/.config/hangul/conexao.json"
```

6. Em **Ajustes → Servidor de tradução**, escolha **Importar conexão**, confira o endereço e clique em **Testar e conectar**. A verificação pede uma tradução de teste ao modelo. O navegador pode estar em outro computador.

## Configuração do processo

| Variável | Padrão | Efeito |
| --- | --- | --- |
| `TRANSLATION_PORT` | `43128` | Porta local da API da extensão |
| `OLLAMA_PORT` | `11434` | Porta do Ollama no mesmo servidor |
| `TRANSLATION_MODEL` | `hf.co/tencent/Hy-MT3-1.8B-GGUF:Q8_0` | Modelo instalado localmente, compatível com o formato de mensagens do Hy-MT3 |
| `MODEL_WARMUP` | Desativado | Com `1`, faz uma tradução curta na inicialização |
| `MODEL_KEEP_ALIVE` | `30m` | Duração da permanência em memória. Com `-1`, pede ao Ollama para manter o modelo carregado |

A API usa o [modo bruto de geração do Ollama](https://docs.ollama.com/api/generate) com o formato nativo de uma mensagem do Hy-MT3. O valor de `TRANSLATION_MODEL` permite experimentar outras quantizações da família. Trocar a família do modelo exige revisar esse formato e os testes.

## Contrato e privacidade

Envie JSON com `Content-Type: application/json` e `Authorization: Bearer <token>` em cada POST. A verificação de CORS para extensões é independente dessa autenticação.

- `POST /v1/check` recebe `{}` e retorna `{"ok":true,"version":1}` quando a tradução de teste funciona.
- `POST /v1/translate` recebe o idioma de destino e de uma a oito expressões. Cada objeto tem o idioma de origem, a expressão, a frase e um título opcional. Os campos têm no máximo 64 caracteres para a expressão, 360 para a frase e 140 para o título.

```json
{
  "target": "ko",
  "items": [
    {
      "source": "pt",
      "term": "partida",
      "sentence": "A partida foi adiada para amanhã.",
      "heading": "Esportes — Final do campeonato de futebol"
    }
  ]
}
```

Uma resposta possível é `{"translations":["경기"]}`. A ordem é preservada. Uma string vazia indica que a extensão deve manter o texto original. A qualidade depende do par de idiomas e do contexto. A saída do modelo é tratada como texto.

Para traduzir frases inteiras, envie um lote separado com até duas frases, usando a mesma rota. Indique `"kind": "sentence"` em cada item e omita `term`. O limite por frase é 360 caracteres na entrada e 720 na saída. A extensão decide quando solicitar essa tradução. O servidor não recebe as pontuações.

```json
{
  "target": "ko",
  "items": [
    {
      "kind": "sentence",
      "source": "pt",
      "sentence": "A menina leu um livro.",
      "heading": "Leitura"
    }
  ]
}
```

Uma resposta possível é `{"translations":["그 소녀는 책을 읽었다."]}`. O serviço usa uma instrução própria para traduzir a frase, preservando a conjugação e a pontuação.

Em coreano, o serviço corrige algumas confusões observadas no modelo para manter o progresso compatível com o dicionário da extensão. Por exemplo, “eu envio” pode exigir o verbo 보내다, enquanto o envio de uma encomenda é 발송. O serviço também distingue a data de expedição (발송일) da data de entrega (배송일). A correção preserva o sentido de 제출일 quando o contexto indica o envio de um formulário.

O serviço rejeita credenciais inválidas com 401, entradas inválidas com 400, corpos grandes com 413 e filas cheias com 429. Quando o modelo está indisponível, retorna 503. Só existe uma geração por vez, com até 32 itens pendentes. Um cache em memória guarda até 2.048 hashes de pedidos e suas traduções por até uma hora. O serviço não cria um banco de frases, histórico ou registros de corpos. O proxy e o runtime do modelo também processam os trechos. Administre os logs desses componentes em separado.

## Testar

```sh
node --test server/test.mjs
```

Os testes usam um servidor HTTP em porta efêmera, uma função de tradução simulada e um token temporário. Nenhum dado de acesso real é necessário.
