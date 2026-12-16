import { randomBytes } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const [, , destination, address] = process.argv;
if (!destination || !address) throw new Error('Informe um arquivo privado fora do projeto e o endereço HTTPS.');
const file = resolve(destination);
if (file.startsWith(resolve(dirname(fileURLToPath(import.meta.url)), '..') + sep)) {
  throw new Error('Guarde as credenciais fora do repositório.');
}
const url = new URL(address);
if (url.protocol !== 'https:' || url.pathname !== '/' || url.search || url.hash || url.username || url.password) {
  throw new Error('Use uma origem HTTPS sem caminho, usuário ou parâmetros.');
}
mkdirSync(dirname(file), { recursive: true, mode: 0o700 });
const credential = { url: url.origin, token: randomBytes(32).toString('base64url') };
writeFileSync(file, JSON.stringify(credential, null, 2) + '\n', { mode: 0o600, flag: 'wx' });
