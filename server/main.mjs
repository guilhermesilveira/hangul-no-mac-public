import { readFileSync, statSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';
import { api } from './http.mjs';
import { ollama } from './translator.mjs';

const file = process.argv[2];
if (!file || (process.platform !== 'win32' && (statSync(file).mode & 0o077))) {
  throw new Error('Informe o arquivo de conexão privado, acessível somente pelo dono.');
}
const { token } = JSON.parse(readFileSync(file, 'utf8'));
const port = Number(process.env.TRANSLATION_PORT || 43128);
const generate = ollama({ port: Number(process.env.OLLAMA_PORT || 11434), model: process.env.TRANSLATION_MODEL,
  keepAlive: process.env.MODEL_KEEP_ALIVE === '-1' ? -1 : process.env.MODEL_KEEP_ALIVE || '30m' });
const server = api(token, generate);
server.listen(port, '127.0.0.1');
for (const signal of ['SIGTERM','SIGINT']) process.once(signal, () => server.close());

async function warmup() {
  // The local runtime may start a few seconds later than this process at login.
  for (const wait of [0, 2000, 5000, 10000, 20000]) {
    await delay(wait);
    try {
      await generate({ source: 'en', target: 'ko', heading: '', sentence: 'I read a book.', term: 'book' },
        AbortSignal.timeout(45000));
      return;
    } catch { /* Retry without persisting any model input or output. */ }
  }
  console.error('O modelo será carregado no primeiro pedido.');
}
if (process.env.MODEL_WARMUP === '1') warmup();
