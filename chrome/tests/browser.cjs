'use strict';
// Exercise the unpacked MV3 package in an isolated, temporary Chrome profile.
// All test sites are local fixtures intercepted by Playwright, no web server.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require('playwright');

const extension = path.resolve(process.argv[2] || path.join(__dirname, '../extension'));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'hangul-web-check-'));
const profile = path.join(tmp, 'profile');
const errors = [], sites = new Map();
const elapsed = Date.now();
const log = text => console.log(((Date.now() - elapsed) / 1000).toFixed(1) + 's · ' + text);
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
const design = '<style>body{font:22px/1.75 Georgia;margin:50px;max-width:840px}p{margin:8px} .gap{height:1600px}</style>';
let ctx, web, ui, base;
async function eventually(label, check, timeout = 5000) {
  const end = Date.now() + timeout;
  do {
    if (await check()) return;
    await pause(70);
  } while (Date.now() < end);
  throw new Error('Timed out: ' + label);
}
const total = (sel='.hnw-word') => web.locator(sel).count();
const text = sel => web.locator(sel).textContent();
const count = async (n, selector='.hnw-word') => eventually(selector + ' = ' + n, async () => (await total(selector)) === n);
const storage = () => ui.evaluate(() => chrome.storage.local.get(null));
const score = async id => (await storage())['score:'+id] || 0;
const expectScore = async (id,n) => eventually(id+' = '+n, async () => await score(id)===n);
async function send(message) {
  const reply = await ui.evaluate(msg => chrome.runtime.sendMessage(msg), message);
  assert.equal(reply?.ok,true,reply?.error || 'worker');
}
const prefs = patch => send({ type: 'settings', patch });
const site = (host, value) => send({ type: 'site',host,pause:value });
async function popupForActiveTab() {
  const newPage=ctx.waitForEvent('page');
  await ui.evaluate(()=>chrome.tabs.create({url:chrome.runtime.getURL('popup.html'),active:false}));
  const popup=await newPage;
  observe(popup);
  await popup.locator('#host').getByText('leitura.test').waitFor();
  return popup;
}
async function selectText(css) {
  await web.evaluate(selector => {
    const selection = window.getSelection(), range = document.createRange();
    range.selectNodeContents(document.querySelector(selector).firstChild);
    selection.removeAllRanges();
    selection.addRange(range);
  }, css);
}
function observe(page) {
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text().slice(0,260)); });
}
async function launch() {
  ctx = await chromium.launchPersistentContext(profile,{
    headless:true, channel:'chromium', viewport:{width:1240,height:860},
    args:['--disable-extensions-except='+extension, '--load-extension='+extension]
  });
  ctx.setDefaultTimeout(4500);
  await ctx.route('https://**/*', async route => {
    const body = sites.get(route.request().url());
    if (body) return route.fulfill({body,contentType:'text/html; charset=utf-8'});
    await route.fulfill({status:204,body:''});
  });
  const worker=ctx.serviceWorkers()[0]||await ctx.waitForEvent('serviceworker',{timeout:13000});
  base=worker.url().replace(/worker\.js$/,'');
  assert(base.startsWith('chrome-extension://'));
  web=ctx.pages()[0]||await ctx.newPage();
  ui=await ctx.newPage();
  observe(web);
  observe(ui);
  await ui.goto(base+'library.html');
  await ui.locator('#count').waitFor({state:'attached'});
  await web.bringToFront();
  log('Extension loaded · '+await ctx.browser().version());
}
async function visit(name,html,lang='pt',origin='leitura.test') {
  const url='https://'+origin+'/'+name;
  sites.set(url,'<!DOCTYPE html><html lang="'+lang+'"><meta charset="utf-8">'+design+'<body>'+html+'</body></html>');
  await web.bringToFront();
  await web.mouse.move(1,1);
  await web.goto(url);
  await web.waitForFunction(()=>document.hasFocus() && !document.hidden);
}

async function contextChecks() {
  await prefs({density:100});
  const markup = 'Data <em>de</em> <strong>Envio</strong>: 18/12';
  await visit('contexto',
    '<p id="ship">Data de Envio: 18/12</p><p id="split">'+markup+'</p>'+
    '<p id="form">Data de <b>envio</b> do formulário</p><p id="mail">Data de envio do e-mail</p>'+
    '<p id="verb">Eu <strong>envio</strong> o pedido.</p><p id="noun">Envio</p>'+
    '<p id="mutable">Data de <strong>envio</strong></p>'+
    '<p id="number"><span>Data de envio</span><span>18/12</span></p>'+
    '<p id="private">Data de <a href="/">envio</a></p>'+
    '<table><tbody><tr><td>Data de</td><td>Envio</td></tr></tbody></table>'+
    '<p id="later">Data de </p><p id="more">Pedido, data de <b>envio e livro.</b></p>'+
    '<script>window.ref=document.querySelector("#split strong").firstChild;</script>');
  await eventually('a whole shipping label',async()=>await text('#ship')==='발송일: 18/12');
  assert.equal(await text('#split'),'발송일: 18/12');
  assert.equal(await total('#split .hnw-word'),1);
  assert.equal(await text('#form'),'제출일 do 양식');
  assert.equal(await text('#mail'),'보낸 날짜 do 이메일');
  assert.equal(await text('#verb'),'Eu 보내다 o 주문.');
  assert.equal(await text('#noun'),'발송');
  assert.equal(await text('#more'),'주문, 발송일 e 책.');
  assert.equal(await text('#number > span:first-child'),'발송일');
  assert.equal(await text('#number > span:last-child'),'18/12');
  assert.equal(await text('#private a'),'envio');
  assert(!(await text('#private')).includes('발송일'));
  assert.equal(await text('td:last-child'),'발송');
  const split = web.locator('#split .hnw-word');
  await split.click();
  assert.equal(await text('#split'),'Data de Envio: 18/12');
  await split.click();
  await web.mouse.move(2,2);
  await expectScore('data de envio',5);
  await expectScore('envio',5);
  await expectScore('enviar',5);
  assert.equal(await score('data de submissão'),5);
  await split.hover();
  await expectScore('data de envio',100);
  assert.equal(await score('enviar'),5);
  assert.equal(await score('envio'),5);
  await web.mouse.move(2,2);
  await web.evaluate(()=>document.querySelector('#mutable strong').firstChild.data='entrega');
  await eventually('a formatted word changed',async()=>await text('#mutable')==='배송일');
  await web.evaluate(()=>document.querySelector('#later').insertAdjacentHTML('beforeend','<span>envio</span>'));
  await eventually('inline suffix added after first render',async()=>await text('#later')==='발송일');
  await prefs({enabled:false});
  await count(0);
  assert.equal(await web.locator('#split').innerHTML(),markup);
  assert(await web.evaluate(()=>window.ref===document.querySelector('#split strong').firstChild));
  assert.equal(await text('#mutable'),'Data de entrega');
  assert.equal(await text('#more'),'Pedido, data de envio e livro.');
  await prefs({enabled:true,density:0});
  await visit('context-en','<p>Shipping date · Delivery date · Send</p>','en','other.test');
  await count(1);
  assert.equal(await text('p'),'발송일 · Delivery date · Send');
  log('Contextual dates, inline formatting, live changes, independent noun and verb progress, English reuse');

  await send({type:'reset'});
  await send({type:'score',action:'learn',ids:['enviar']});
  await visit('selecionar-rotulo','<p id="label">Data de <strong>Envio</strong></p><p id="subject">Eu envio</p><p id="single">Envio</p>');
  await count(1);
  assert.equal(await text('#subject'),'Eu 보내다');
  assert.equal(await text('#label'),'Data de Envio');
  assert.equal(await text('#single'),'Envio');
  await selectText('#label strong');
  const popup=await popupForActiveTab();
  await popup.getByText('Data de Envio').waitFor();
  assert.equal(await popup.locator('#selected-ko').textContent(),'발송일');
  const newPage=ctx.waitForEvent('page');
  await popup.getByRole('button',{name:'Personalizar tradução'}).click();
  const edit=await newPage;
  observe(edit);
  await edit.locator('#dialog').waitFor();
  assert.equal(await edit.locator('#word').inputValue(),'Data de Envio');
  assert.equal(await edit.locator('#ko').inputValue(),'발송일');
  await edit.locator('#ko').fill('발송 날짜');
  await edit.locator('#add [type="submit"]').click();
  await expectScore('@pt:data de envio',100);
  await edit.close();
  await popup.close();
  await web.bringToFront();
  await eventually('custom label in place',async()=>await text('#label')==='발송 날짜');
  assert.equal(await text('#subject'),'Eu 보내다');
  assert.equal(await text('#single'),'Envio');
  assert(!JSON.stringify(await storage()).includes('Eu envio'));
  const reveal=web.locator('#label .hnw-word');
  await reveal.click();
  await selectText('#label .hnw-word');
  const selected=await popupForActiveTab();
  await selected.getByText('발송 날짜').waitFor();
  await selected.close();
  await web.bringToFront();
  await send({type:'remove',id:'@pt:data de envio'});
  await send({type:'reset'});
  await visit('expressao-pessoal','<p id="custom">Cor da parede</p><p id="word">Parede</p>');
  await selectText('#custom');
  const custom=await popupForActiveTab();
  await custom.getByText('Cor da parede').waitFor();
  const addPage=ctx.waitForEvent('page');
  await custom.getByRole('button',{name:'Adicionar ao vocabulário'}).click();
  const make=await addPage;
  observe(make);
  await make.locator('#dialog').waitFor();
  assert.equal(await make.locator('#word').inputValue(),'Cor da parede');
  await make.locator('#ko').fill('벽 색깔');
  await make.locator('#add [type="submit"]').click();
  await expectScore('@pt:cor da parede',100);
  await make.close();
  await custom.close();
  await web.bringToFront();
  await eventually('personal expression',async()=>await text('#custom')==='벽 색깔');
  assert.equal(await text('#word'),'Parede');
  await send({type:'remove',id:'@pt:cor da parede'});
  await ui.bringToFront();
  await ui.locator('[data-view="all"]').click();
  await ui.locator('#query').fill('envio');
  for (const example of ['eu envio','o envio do pedido','data de envio da encomenda','data de envio do formulário']) {
    await ui.locator('#items').getByText('“'+example+'”',{exact:true}).waitFor();
  }
  await ui.locator('#query').fill('');
  await web.bringToFront();
  log('Selecting part of a label uses the full meaning. Manual phrase overrides stay local to that expression');
}

async function exercise() {
  await launch();
  assert.deepEqual(await storage(),{});
  await contextChecks();
  const original = '<p id="story">Casa! Flores, flores e um livro.</p><p id="other">Café.</p>';
  const protectedText = '<div id="protected"><a href="/test">casa</a><button>livro</button><input value="casa">'+
    '<textarea>livro</textarea><div contenteditable="true"><p>casa</p></div><span role="button">casa</span>'+
    '<nav>casa</nav><form><p>casa</p></form><svg><text>casa</text></svg><pre>casa</pre><code>casa</code>'+
    '<i hidden>casa</i><p translate="no">casa</p><div class="notranslate">casa</div>'+
    '<p lang="es">casa</p><span aria-hidden="true">casa</span><p>https://casa.test/casa gato@example.org</p></div>';
  await prefs({density:100});
  await visit('palavras',original+protectedText);
  await count(5);
  assert.equal(await text('#story'),'집! 꽃, 꽃 e um 책.');
  assert.equal(await total('#protected .hnw-word'),0);
  const house=web.locator('#story span').first();
  await house.click();
  assert.equal(await house.textContent(),'Casa');
  await web.locator('#other .hnw-word').hover();
  await expectScore('café',100);
  await expectScore('flor',5);
  assert.equal(await score('casa'),0);
  assert.equal(await score('livro'),5);
  assert.equal(await house.textContent(),'Casa');
  await house.click();
  assert.equal(await house.textContent(),'집');
  await house.press('Enter');
  assert.equal(await house.textContent(),'Casa');
  await house.press('Space');
  await web.mouse.move(3,2);
  await house.hover();
  await expectScore('casa',100);
  assert.equal(await house.getAttribute('data-hnw'),'known');
  assert.equal(await score('flor'),5);
  assert.equal(await total('.hnw-word .hnw-word'),0);
  log('Inline swap, stable click, keyboard, hover, 5% once, protected elements');

  await prefs({density:0});
  await count(2);
  await visit('aliases','<p>Houses, coffee, home, flowers and a book.</p>','en','other.test');
  await count(3);
  assert.equal(await text('p'),'집, 커피, 집, flowers and a book.');
  await send({type:'reset'});
  await send({type:'score',action:'learn',ids:['casa']});
  await visit('density','<p>'+('casa '.repeat(12)+'livro dia cidade rua carro árvore flor gato '.repeat(11)).trim()+'</p>');
  await prefs({density:5});
  await count(67);
  assert.equal(await total('[data-hnw="known"]'),12);
  const drawn = await web.locator('[data-hnw="new"]').allTextContents();
  assert.equal(new Set(drawn).size,5);
  for (const word of new Set(drawn)) assert.equal(drawn.filter(x=>x===word).length,11);
  await site('leitura.test',true);
  await count(0);
  assert.equal(await text('p'),('casa '.repeat(12)+'livro dia cidade rua carro árvore flor gato '.repeat(11)).trim());
  await site('leitura.test',false);
  await count(67);
  await prefs({enabled:false});
  await count(0);
  await prefs({enabled:true,density:100});
  await count(100);
  log('Cross-site aliases, 12 learned plus all occurrences of 5 new terms, global and site pause');

  await prefs({density:1, encounters:0});
  await send({type:'reset'});
  await visit('repor','<p id="first">Casa dia livro gato flor.</p><p id="again">Livro flor gato dia casa.</p><p id="more"></p>');
  await count(2);
  const drawnWord = await web.locator('#first .hnw-word').first().textContent();
  assert.equal(await web.locator('#again .hnw-word').innerText(),drawnWord);
  await web.locator('#again .hnw-word').click();
  const originalWord = await web.locator('#again .hnw-word').innerText();
  await web.evaluate(()=>{window.initial=document.querySelector('#first .hnw-word')});
  await web.mouse.move(1,1);
  await web.locator('#first .hnw-word').hover();
  await count(4);
  assert(await web.evaluate(()=>window.initial.isConnected && window.initial.dataset.hnw==='known'));
  assert.equal(await web.locator('#again [data-hnw="original"]').innerText(),originalWord);
  const nextWord = await web.locator('#first [data-hnw="new"]').innerText();
  assert.notEqual(nextWord,drawnWord);
  assert.equal(await web.locator('#again [data-hnw="new"]').innerText(),nextWord);
  await web.mouse.move(1,1);
  await web.locator('#more').evaluate(p=>p.textContent='Dia casa gato livro flor.');
  await count(6);
  await web.locator('#more [data-hnw="new"]').hover();
  await count(9);
  await web.mouse.move(1,1);
  assert.equal(await total('[data-hnw="new"]'),3);
  await prefs({enabled:false});
  await count(0);
  assert.equal(await text('#first'),'Casa dia livro gato flor.');
  assert.equal(await text('#again'),'Livro flor gato dia casa.');
  await prefs({enabled:true,density:100,encounters:20});
  log('Hover refills a word in-place across previous and future occurrences, preserving clicked originals');

  await send({type:'reset'});
  await visit('dobra','<p id="top">Gato gato gato.</p><p id="covered" style="position:relative">Banana<span id="mask" style="position:absolute;inset:0;background:white"></span></p>'+
    '<p style="opacity:0">Janela</p><div class="gap"></div><p id="low">Praia</p><div class="gap"></div>');
  await count(3,'#top .hnw-word');
  await expectScore('gato',5);
  assert.equal(await score('praia'),0);
  assert.equal(await score('janela'),0);
  assert.equal(await score('banana'),0);
  assert.equal(await total('#low .hnw-word'),0);
  await web.locator('#low').scrollIntoViewIfNeeded();
  await count(1,'#low .hnw-word');
  await ui.bringToFront();
  assert(await ui.evaluate(async () => (await chrome.tabs.getCurrent()).active));
  await pause(2450);
  assert.equal(await score('praia'),0,'background tab');
  await web.bringToFront();
  await expectScore('praia',5);
  await web.locator('#top').scrollIntoViewIfNeeded();
  await web.evaluate(()=>document.getElementById('mask').remove());
  await expectScore('banana',5);
  assert.equal(await score('gato'),5,'repeat on same page');
  log('Offscreen, hidden, occluded and inactive text earns nothing. No double counting on scroll');

  const n=3000;
  await visit('artigo-longo','<main>'+'<p>Livro, flor, estrela.</p>'.repeat(n)+'<p id="end">Nuvem.</p></main>');
  await web.locator('main > p:first-child .hnw-word').first().waitFor();
  await pause(550);
  const firstBatch=await total();
  assert(firstBatch>0 && firstBatch<150,'only text near viewport should be replaced');
  assert.equal(await text('#end'),'Nuvem.');
  await web.locator('#end').scrollIntoViewIfNeeded();
  await eventually('last paragraph translated on scroll',async()=>await text('#end')==='구름.');
  const lastBatch=await total();
  assert(lastBatch<300 && lastBatch>firstBatch);
  await web.evaluate(()=>document.querySelector('main').replaceChildren(document.querySelector('#end')));
  await count(1);
  assert.equal(await text('#end'),'구름.');
  await web.evaluate(()=>{
    const button=document.createElement('button');
    document.body.append(button);
    button.append(document.querySelector('#end'));
  });
  await count(0);
  assert.equal(await text('#end'),'Nuvem.');
  await web.evaluate(()=>document.querySelector('main').append(document.querySelector('#end')));
  await count(1);
  log(n+' paragraphs · '+firstBatch+' inline words initially, '+lastBatch+' after jumping to end. Moved nodes restored');

  await visit('mutations','<p id="dynamic">Janela.</p><div id="feed"></div><script>window.anchor = document.querySelector("#dynamic").firstChild; window.clicks=0; document.querySelector("#dynamic").addEventListener("click",()=>window.clicks++)</script>');
  await count(1);
  await web.evaluate(()=>{ window.anchor.data='Montanha!'; });
  await eventually('same text anchor updated',async()=>await text('#dynamic')==='산!');
  await web.evaluate(()=>{document.querySelector('#feed').innerHTML='<p>Sol e lua.</p>';});
  await count(3);
  await web.evaluate(()=>{document.querySelector('#feed p').textContent='Floresta.';});
  await eventually('replacement',async()=>await text('#feed p')==='숲.');
  await web.evaluate(()=>document.querySelector('#feed').setAttribute('contenteditable','true'));
  await eventually('restore editor', async()=>await text('#feed p')==='Floresta.');
  await web.evaluate(()=>document.querySelector('#feed').removeAttribute('contenteditable'));
  await eventually('remove editor', async()=>await text('#feed p')==='숲.');
  await expectScore('montanha',5);
  await web.evaluate(()=>history.pushState({},'','#titulo'));
  await pause(2250);
  assert.equal(await score('montanha'),5);
  await web.evaluate(()=>history.pushState({},'','/outro-artigo'));
  await expectScore('montanha',10);
  await prefs({enabled:false});
  await count(0);
  assert.equal(await text('#dynamic'),'Montanha!');
  assert.equal(await text('#feed p'),'Floresta.');
  assert(await web.evaluate(()=>document.querySelector('#dynamic').firstChild===window.anchor));
  await web.locator('#dynamic').click();
  assert.equal(await web.evaluate(()=>window.clicks),1);
  await prefs({enabled:true});
  await count(2);
  log('React-style text update, inserted and replaced nodes, protected editor, SPA, original listeners');

  await ui.bringToFront();
  await ui.goto(base+'library.html');
  await ui.locator('#new').click();
  await ui.locator('#word').fill('girassol');
  await ui.locator('#ko').fill('해바라기');
  await ui.locator('#add [type="submit"]').click();
  await ui.locator('#items').getByText('해바라기').waitFor();
  await prefs({density:0});
  await visit('manual','<p>Girassol, gato, casas.</p>');
  await count(1);
  assert.equal(await text('p'),'해바라기, gato, casas.');
  await ui.bringToFront();
  await ui.locator('[data-view="all"]').click();
  await ui.locator('#query').fill('árvore');
  await ui.locator('#items').getByRole('button',{name:/Já sei.*árvore/}).click();
  await expectScore('árvore',100);
  await ui.locator('#nav').click();
  const download=ui.waitForEvent('download');
  await ui.locator('#export').click();
  const backup=path.join(tmp,'backup.json');
  await (await download).saveAs(backup);
  const payload=JSON.parse(fs.readFileSync(backup,'utf8'));
  assert.deepEqual(Object.keys(payload).sort(),['custom','format','words']);
  assert.equal(payload.custom[0].word,'girassol');
  assert(!JSON.stringify(payload).includes('leitura.test'));
  await send({type:'reset'});
  assert.equal(await score('árvore'),0);
  await ui.locator('#file').setInputFiles(backup);
  await expectScore('árvore',100);
  const beforeInvalid=await storage();
  const bad=await ui.evaluate(()=>chrome.runtime.sendMessage({type:'import',payload:{
    format:'hangul-web-1',custom:[],words:[['livro',100],['casa',101]]
  }}));
  assert.equal(bad.ok,false);
  assert.deepEqual(await storage(),beforeInvalid);
  await Promise.all(Array.from({length:4},()=>send({type:'score',action:'learn',ids:['tigre']})));
  assert.equal(await score('tigre'),100);
  await ui.locator('#encounters').selectOption('0');
  await eventually('passive disabled',async()=> (await storage()).settings.encounters===0);
  await prefs({density:100});
  await visit('manual-off','<p>Girassol, árvore e nuvem.</p>');
  await count(3);
  await pause(2400);
  assert.equal(await score('nuvem'),0);
  log('Custom words, vocabulary search, manual mark, backup, restore, hover-only mode');

  await web.bringToFront();
  const popup=await popupForActiveTab();
  await popup.locator('#pause').click();
  await count(0);
  await popup.getByRole('button',{name:'Retomar aqui'}).waitFor();
  await popup.locator('#pause').click();
  await web.bringToFront();
  await count(3);
  await popup.close();
  await prefs({density:0});
  await visit('selecao','<p id="selected">Foguete</p><p id="known">Janela</p><p contenteditable="true">Segredo</p><p>Árvore</p>');
  await count(1);
  await selectText('#selected');
  const unknown=await popupForActiveTab();
  await unknown.getByText('Foguete').waitFor();
  const newPage=ctx.waitForEvent('page');
  await unknown.locator('#save-selection').click();
  const addition=await newPage;
  observe(addition);
  await addition.locator('#dialog').waitFor();
  assert.equal(await addition.locator('#word').inputValue(),'Foguete');
  assert(!addition.url().toLowerCase().includes('foguete'));
  assert(!JSON.stringify(await storage()).toLowerCase().includes('foguete'));
  await addition.locator('#ko').fill('로켓');
  await addition.locator('#add [type="submit"]').click();
  await expectScore('@pt:foguete',100);
  await addition.close();
  await unknown.close();
  await web.bringToFront();
  await eventually('custom selection', async()=>await text('#selected')==='로켓');
  await selectText('#known');
  const familiar=await popupForActiveTab();
  await familiar.getByText('창문').waitFor();
  await familiar.getByRole('button',{name:'Já sei esta palavra'}).click();
  await expectScore('janela',100);
  await familiar.close();
  await web.bringToFront();
  await selectText('[contenteditable]');
  const guarded=await popupForActiveTab();
  assert.equal(await guarded.locator('#selection').isVisible(),false);
  await guarded.close();
  assert.equal(await score('segredo'),0);
  log('Selection shortcuts learn known terms, prefill new ones and skip editable text');
  await prefs({density:5});
  await web.bringToFront();
  await web.goto(base+'demo.html');
  await web.locator('.story .hnw-word').first().waitFor();
  await web.locator('#toggle').click();
  await count(0);
  await web.locator('#toggle').click();
  await web.locator('.story .hnw-word').first().waitFor();
  await web.locator('#en').click();
  await web.locator('#en-story .hnw-word').first().waitFor();
  assert.equal(await total('#pt-story .hnw-word'),0);
  log('Popup talks to active site. Demo uses the real reader in Portuguese and English');

  await prefs({density:100,encounters:20});
  await send({type:'reset'});
  const rounds=process.env.FULL_EXPOSURES==='1'?20:2;
  if(rounds===2) await ui.evaluate(()=>chrome.storage.local.set({'score:chuva':90}));
  for(let i=1;i<=rounds;i++) {
    await visit('rain-'+i,'<p>Chuva, chuva, chuva.</p>');
    await count(3);
    await expectScore('chuva',100-(rounds-i)*5);
    if (i%5===0 || i===rounds) log('Passive learning · '+i+'/'+rounds);
  }
  await prefs({density:0});
  await ctx.close();
  ctx=null;
  await launch();
  await visit('persist','<p>Rain, rain and a book.</p>','en');
  await count(2);
  assert.equal(await text('p'),'비, 비 and a book.');
  assert.equal(await score('chuva'),100);
  assert.equal(await total('[data-hnw="new"]'),0);
  log('A learned word stays in Korean after a complete browser restart');
  if (rounds===20) {
    const reveal=web.locator('p .hnw-word').first();
    await reveal.click();
    assert.equal(await text('p'),'Rain, 비 and a book.');
    await web.mouse.move(2,2);
    await pause(31500);
    assert.equal(await text('p'),'Rain, 비 and a book.');
    await reveal.click();
    assert.equal(await text('p'),'비, 비 and a book.');
    log('Original and translation both stay in place beyond 30 seconds');
  }
  const data=await storage();
  assert(!JSON.stringify(data).includes('leitura.test'));
  assert(!JSON.stringify(data).includes('persist'));
  assert.deepEqual(errors,[]);
}

exercise().catch(async e=>{
  console.error(e);
  if(web && !web.isClosed()) console.error((await web.locator('body').innerText().catch(()=>'' )).slice(0,300));
  if(errors.length) console.error(errors);
  process.exitCode=1;
}).finally(async()=>{
  if(ctx) await ctx.close();
  fs.rmSync(tmp,{force:true,recursive:true});
});
