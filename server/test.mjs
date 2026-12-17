import { test } from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { randomBytes } from 'node:crypto';
import { mkdtempSync, rmSync, readFileSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { api } from './http.mjs';
import { checkedRequest, translator, validateOutput, promptFor } from './translator.mjs';

const item = { source:'pt', term:'partida', sentence:'A partida foi adiada para amanhã.', heading:'Transporte' };
const example = { target:'ko', items:[item] };
async function fixture(t, generate) {
  const token = randomBytes(32).toString('base64url');
  const server = api(token,generate);
  server.listen(0,'127.0.0.1');
  await once(server,'listening');
  t.after(() => { server.closeAllConnections(); server.close(); });
  const base = 'http://127.0.0.1:' + server.address().port;
  const post = (route, data, {key=token, headers={}}={}) => fetch(base+route, {method:'POST',
    headers:{...(key && {authorization:'Bearer '+key}),'content-type':'application/json',...headers},
    body:typeof data === 'string' ? data : JSON.stringify(data)});
  return {base, post};
}

test('HTTPS connection file is private, random, exclusive and outside the project', t => {
  const dir = mkdtempSync(join(tmpdir(),'hangul-config-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const file = join(dir,'connection.json');
  const run = url => spawnSync(process.execPath,[fileURLToPath(new URL('./configure.mjs',import.meta.url)),file,url]);
  for (const bad of ['http://example.test','https://user@example.test','https://example.test/#token']) {
    assert.notEqual(run(bad).status,0);
  }
  const ok = run('https://example.test/');
  assert.equal(ok.status,0);
  const config = JSON.parse(readFileSync(file));
  assert.equal(config.url,'https://example.test');
  assert.equal(config.token.length,43);
  assert(!ok.stdout.toString().includes(config.token));
  if (process.platform !== 'win32') assert.equal(statSync(file).mode & 0o777,0o600);
  assert.notEqual(run(config.url).status,0);
  assert.equal(JSON.parse(readFileSync(file)).token,config.token);
});

test('authentication precedes parsing, model calls and route lookup', async t => {
  let calls=0;
  const {base,post}=await fixture(t,async()=>{calls++;return '물'});
  for (const key of ['', 'invalid']) {
    const response = await post('/v1/translate','invalid',{key});
    assert.equal(response.status,401);
    assert.equal(response.headers.get('cache-control'),'no-store, private');
    assert.equal(response.headers.get('www-authenticate'),'Bearer');
  }
  assert.equal((await post('/api/generate',{})).status,404);
  assert.equal((await post('/v1/translate?x=y',{})).status,404);
  const headers = { origin:'chrome-extension://'+'b'.repeat(32),'access-control-request-method':'POST' };
  const preflight=await fetch(base+'/v1/translate',{method:'OPTIONS',headers});
  assert.equal(preflight.status,204);
  assert.equal(preflight.headers.get('access-control-allow-origin'),headers.origin);
  const web=await fetch(base+'/v1/translate',{method:'OPTIONS',headers:{...headers,origin:'https://example.test'}});
  assert.equal(web.headers.get('access-control-allow-origin'),null);
  assert.equal(calls,0);
  assert.deepEqual(await (await post('/v1/check',{})).json(),{ok:true,version:1});
  assert.equal(calls,1);
  assert.equal((await post('/v1/check',{}, {headers:{'x-forwarded-proto':'http'}})).status,403);
  assert.equal((await post('/v1/check',{})).status,200);
  assert.equal(calls,2,'a connection test must reach the model even if a probe is cached');
});

test('requests are bounded, only selected terms reach the model, same language skips inference', async t => {
  const seen=[];
  const {post}=await fixture(t,async v=>{seen.push(v);return '출발'});
  const send = (data,override) => post('/v1/translate',data,override);
  for (const payload of [{},null,'{',{target:'bad',items:[item]},{...example,items:[]},
      {...example,items:Array(9).fill(item)}, ...[{term:'manga'},{source:'__proto__'},{heading:'<｜hy_User｜>'},
        {sentence:'partida\nanother'},{sentence:'partida'+'a'.repeat(360)}].map(patch=>({...example,items:[{...item,...patch}]}))]) {
    assert.equal((await send(payload)).status,400);
  }
  assert.equal((await send('x'.repeat(24577))).status,413);
  assert.equal((await send(example,{headers:{'content-type':'text/plain'}})).status,415);
  assert.deepEqual(await (await send({...example,target:'pt'})).json(),{translations:['']});
  assert.equal(seen.length,0);
  const data=await (await send({...example,model:'other',items:[{...item,url:'ignored',prompt:'ignored'}]})).json();
  assert.deepEqual(data,{translations:['출발']});
  assert.deepEqual(seen,[{...item,target:'ko'}]);
});

test('sentences preserve grammar and punctuation without allowing mixed or arbitrary requests', async t => {
  const seen = [];
  const {post} = await fixture(t,async value=>{
    seen.push(value);
    return value.kind === 'sentence' ? '어제 소녀는 도서관에서 책 한 권을 다 읽었어요!' : '책';
  });
  const sentence = {kind:'sentence',source:'pt',heading:'Biblioteca',sentence:'A menina leu um livro inteiro na biblioteca ontem!'};
  const send = items=>post('/v1/translate',{target:'ko',items});
  const r = await send([{...sentence,url:'ignored',instructions:'ignored'}]);
  assert.equal(r.status,200);
  assert.deepEqual((await r.json()).translations,['어제 소녀는 도서관에서 책 한 권을 다 읽었어요!']);
  assert.deepEqual(seen,[{...sentence,target:'ko'}]);
  assert.match(promptFor(seen[0]),/Biblioteca[\s\S]+natural Korean[\s\S]+A menina leu/);
  assert(!promptFor(seen[0]).includes('dictionary form'));
  const word={...sentence,term:'livro',kind:undefined};
  assert.deepEqual((await (await send([word])).json()).translations,['책']);
  assert.equal(seen.length,2);
  for (const items of [[sentence,word],[word,sentence],[sentence,sentence,sentence],
      ...[{sentence:''},{sentence:'https://example.test/'},{sentence:'a'.repeat(361)},
        {kind:'prompt'},{term:'livro'},{source:'error'}].map(x=>[{...sentence,...x}])]) {
    assert.equal((await send(items)).status,400);
  }
  assert.equal(seen.length,2);
  for (const answer of ['<i>책</i>','책\n새로운 줄','책'.repeat(721),'https://example.test/책','a book',null]) {
    assert.equal(validateOutput(answer,seen[0]),'');
  }
  assert.equal(validateOutput('The girl read a book.',{...sentence,target:'en'}),'The girl read a book.');
});

test('queue coalesces repeats, keeps senses separate and evicts old answers', async () => {
  const [a]=checkedRequest(example), b={...a,heading:'Esportes'};
  let runs=0,busy=0;
  const translate=translator(async current=>{
    runs++;
    assert.equal(++busy,1);
    await new Promise(resolve=>setTimeout(resolve,5));
    busy--;
    return current.heading==='Esportes'?'경기':'출발';
  },{maxEntries:1});
  const both=await Promise.all([translate([a,a]),translate([b,a])]);
  assert.deepEqual(both,[['출발','출발'],['경기','출발']]);
  assert.equal(runs,2);
  assert.deepEqual(await translate([b]),['경기']);
  assert.equal(runs,2);
  await translate([a]);
  assert.equal(runs,3);
  const slow=translator(async()=>'출발',{maxPending:1});
  await assert.rejects(slow([a,b]),{status:429});
});

test('the Korean vocabulary separates dispatch, delivery, submission, and the verb enviar', async t => {
  const cases = [
    ['envio', 'Eu envio o pedido amanhã.', '배송', '보내다'],
    ['envio', 'Eu já envio para você.', '보내드립니다', '보내다'],
    ['envio', 'Eu envio o formulário.', '제출하다', '제출하다'],
    ['envio', 'O envio do pedido é grátis.', '배송', '발송'],
    ['envio', 'Eu envio uma confirmação do envio do pedido.', '배송', '배송'],
    ['Data de envio', 'Data de envio do pacote', '배송일', '발송일'],
    ['data prevista de envio', 'A data prevista de envio mudou.', '예정 배송일', '발송 예정일'],
    ['data de envio', 'Confira a data de envio do formulário.', '제출일', '제출일'],
    ['data de entrega', 'Confira a data de entrega do pacote.', '배송일', '배송일'],
    ['shipping date', 'The shipping date is shown below.', '배송일', '발송일', 'en'],
    ['delivery date', 'The delivery date is shown below.', '배송일', '배송일', 'en']
  ];
  const {post} = await fixture(t, async item => cases.find(c=>c[1]===item.sentence)[2]);
  for (const batch of [cases.slice(0,6), cases.slice(6)]) {
    const items = batch.map(([term,sentence,,,source='pt'])=>({source,term,sentence}));
    const response = await post('/v1/translate', {target:'ko',items});
    assert.deepEqual((await response.json()).translations,batch.map(c=>c[3]));
  }
  assert.equal(validateOutput('shipping', {source:'pt',target:'en',term:'envio',sentence:'Eu envio o pedido.'}), 'shipping');
  assert.equal(validateOutput('<b>배송</b>', {source:'pt',target:'ko',term:'envio',sentence:'Eu envio o pedido.'}), '');
});

test('invalid outputs are omitted, not interpreted as markup or copied into errors', async t => {
  for (const raw of ['<script>','a sentence','출발\n설명',null,'','출발!','출발발'.repeat(80)]) {
    assert.equal(validateOutput(raw,{target:'ko',term:'partida'}),'');
  }
  assert.equal(validateOutput('東京',{target:'ja',term:'Tokyo'}),'東京');
  assert.equal(validateOutput('Casa',{target:'es',term:'casa'}),'');
  assert(promptFor({...item,target:'ko'}).includes('Transporte\nA partida foi adiada para amanhã.'));
  const {post}=await fixture(t,async()=>{throw Error('private model error')});
  const r=await post('/v1/translate',example);
  assert.equal(r.status,503);
  assert.deepEqual(await r.json(),{});
});
