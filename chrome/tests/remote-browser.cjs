'use strict';
// Real MV3 worker, settings, IndexedDB and reader. Network fixtures replace the
// worker's fetch so this suite needs no token, external DNS or production host.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const os = require('node:os');
const path = require('node:path');
const { randomBytes } = require('node:crypto');
const { chromium } = require('playwright');
const extension = path.resolve(process.argv[2] || path.join(__dirname,'../extension'));
const tmp = fs.mkdtempSync(path.join(os.tmpdir(),'hangul-context-'));
const profile = path.join(tmp,'profile');
const url = 'https://translation.test', token = randomBytes(32).toString('base64url');
const errors = [];
const pause = ms => new Promise(resolve=>setTimeout(resolve,ms));
let ctx,sw,ui,web,html,number=0;
async function launch() {
  ctx=await chromium.launchPersistentContext(profile, {headless:true,channel:'chromium',
    args:['--disable-extensions-except='+extension,'--load-extension='+extension]});
  ctx.setDefaultTimeout(6500);
  sw=ctx.serviceWorkers()[0] || await ctx.waitForEvent('serviceworker');
  await sw.evaluate(({url,token})=>{
    self.requests=[];
    self.mode='ready';
    self.fetch=async (address,init)=>{
      const body=JSON.parse(init.body);
      const authenticated=init.headers.Authorization==='Bearer '+token;
      self.requests.push({address,body,authenticated,redirect:init.redirect,referrer:init.referrerPolicy,cookies:init.credentials});
      if(!address.startsWith(url+'/v1/')) throw Error('unexpected destination');
      if(!authenticated) return Response.json({},{status:401});
      if(address===url+'/v1/check') return Response.json({ok:true,version:1});
      if(self.mode==='failed') throw Error('private networking details');
      if(self.mode==='slow') await new Promise(r=>setTimeout(r,550));
      const translations=body.items.map(x=>{
        const k=x.term.toLowerCase();
        if(k==='partida') {
          if(body.target==='ja')return '試合';
          return x.heading.startsWith('Esportes')?'경기':'출발';
        }
        if(k==='pitanga')return body.target==='ja'?'ピタンガ':'피탕가';
        if(k==='malicioso')return '<img src=x>';
        if(k==='água')return '물';
        if(k==='manga')return '망고';
        if(k==='house')return '집';
        return '';
      });
      return Response.json({translations});
    };
  },{url,token});
  await ctx.route('https://leitura.test/**',r=>r.fulfill({body:html,contentType:'text/html; charset=utf-8'}));
  ui=ctx.pages()[0] || await ctx.newPage();
  web=await ctx.newPage();
  for(const p of [ui,web])p.on('pageerror',err=>errors.push(err.message));
  await ui.bringToFront();
  await ui.goto(sw.url().replace('worker.js','library.html#ajustes'));
  await ui.locator('#connection').waitFor();
}
const data=()=>ui.evaluate(()=>chrome.storage.local.get(null));
const requests=()=>sw.evaluate(()=>self.requests);
const clear=()=>sw.evaluate(()=>{self.requests=[]});
const mode=v=>sw.evaluate(x=>{self.mode=x},v);
async function configure() {
  await ui.locator('#connect').click();
  await ui.waitForFunction(()=>!document.getElementById('connect').disabled);
}
async function set(patch) {
  const result=await ui.evaluate(patch=>chrome.runtime.sendMessage({type:'settings',patch}),patch);
  assert(result.ok,result.error);
}
async function visit(content, lang='pt-BR', section='Esportes') {
  html='<!DOCTYPE html><html lang="'+lang+'"><meta charset="utf-8"><meta property="article:section" content="'+section+'">'+
    '<style>body{font:25px/1.8 Georgia;margin:45px}p{margin:10px}</style><article>'+content+'</article></html>';
  await web.bringToFront();
  await web.mouse.move(1,1);
  await web.goto('https://leitura.test/materia-'+(++number)+'?q=never-send-a-url');
  await web.waitForFunction(()=>document.hasFocus());
}
async function until(fn) {
  const end=Date.now()+6500;
  do { if(await fn())return; await pause(55); } while(Date.now()<end);
  throw Error('Timeout: '+fn.toString().slice(0,150));
}
const tags=()=>web.locator('p .hnw-word').allTextContents();
const contains=async word=>(await tags()).includes(word);
const waitWord=word=>until(()=>contains(word));

async function run() {
  await launch();
  await ui.locator('#server-url').fill('http://translation.test');
  await ui.locator('#server-token').fill(token);
  await configure();
  assert.equal((await requests()).length,0);
  await ui.locator('#server-url').fill(url);
  await ui.locator('#server-token').fill('x'.repeat(46));
  await configure();
  assert.match(await ui.locator('#connection-status').innerText(),/recusado/);
  assert(!(await data()).settings?.remote);
  await ui.locator('#connection-file').setInputFiles({name:'sample.json',mimeType:'application/json',
    buffer:Buffer.from(JSON.stringify({url,token}))});
  await ui.waitForFunction(()=>document.getElementById('server-token').value.length===43);
  await configure();
  assert.equal((await data()).settings.remote,true);
  assert.equal(await ui.locator('#server-token').inputValue(),'');
  assert(!(await data()).token);
  for(const secret of [url,token])assert(!JSON.stringify(await data()).includes(secret));
  const before=(await requests()).length;
  await ui.locator('#server-url').fill('https://different.test');
  await configure();
  assert.equal((await requests()).length,before,'changing origin cannot reuse a token');
  await set({density:100});
  await clear();
  const text='A partida foi adiada para amanhã.';
  await visit('<h1>Final do campeonato</h1><p>'+text+'</p><p>Pitanga, malicioso.</p>'+
    '<form><p>formularioignorado</p></form><p hidden>segredooculto</p><p lang="ko">manga</p>'+
    '<p translate="no">semtraducao</p><p>senha de teste confidencial</p>'+
    '<p>nobody@example.test mande email</p><p contenteditable>editorprivado</p>'+
    '<p style="margin-top:2000px">foradatela</p>');
  await waitWord('경기');
  await waitWord('피탕가');
  assert.equal(await web.locator('img').count(),0);
  const sent=await requests();
  assert(sent.length>=1);
  assert(sent.every(r=>r.authenticated&&r.address===url+'/v1/translate'&&r.cookies==='omit'&&r.redirect==='error'&&r.referrer==='no-referrer'));
  assert(sent.every(r=>r.body.items.length<=8));
  const wire=JSON.stringify(sent);
  for(const name of ['leitura.test','never-send','formularioignorado','segredooculto','semtraducao','confidencial',
      'nobody','editorprivado','foradatela','manga',token])assert(!wire.includes(name),'unexpected context '+(name===token?'token':name));
  assert(wire.includes('Esportes') && wire.includes('Final do campeonato'));
  const entry=web.locator('p .hnw-word').first();
  await entry.click();
  assert.equal(await entry.innerText(),'partida');
  await web.evaluate(()=>{const x=document.querySelector('p .hnw-word');const range=document.createRange();range.selectNodeContents(x.firstChild);getSelection().removeAllRanges();getSelection().addRange(range)});
  const selected=await ui.evaluate(async()=>{
    const [tab]=await chrome.tabs.query({active:true,currentWindow:true});
    return chrome.tabs.sendMessage(tab.id,{type:'selection'});
  });
  assert.equal(selected.ko,'경기');
  assert(!JSON.stringify(selected).includes('amanhã'));
  await web.evaluate(()=>getSelection().removeAllRanges());
  await entry.click();
  await web.mouse.move(1,1);await entry.hover();
  const score='score:!:ko:pt:partida:경기';
  await until(async()=>(await data())[score]===100);
  await until(async()=>(await data())['score:!:ko:pt:pitanga:피탕가']===5);
  console.log('Context, privacy, reveal, manual selection, hover and exposure passed');

  await visit('<p>'+text+'</p>','pt','Transporte');
  await waitWord('출발');
  await set({density:0});await visit('<p>'+text+'</p>','pt','Transporte');
  await pause(350);
  assert.equal((await tags()).length,0);
  await visit('<p>'+text+'</p>');
  await waitWord('경기');
  await set({target:'ja',density:100});
  await waitWord('試合');
  assert.equal(await web.locator('p .hnw-word').first().getAttribute('lang'),'ja');
  await clear();await visit('<p>'+text+'</p>','ja-JP');
  await pause(350);
  assert.equal((await requests()).length,0);
  await set({target:'ko'});
  await visit('<p>Antes da mudança, partida.</p>','pt');
  await waitWord('경기');
  await mode('slow');
  await clear();
  await visit('<p>A partida está marcada.</p>');
  await until(async()=>(await requests()).length>0);
  await web.locator('p').evaluate(p=>p.textContent='Manga madura.');
  await waitWord('망고');
  assert(!await contains('경기'));
  await mode('failed');
  await visit('<p>Água e pitanga.</p>');
  await waitWord('물');
  assert(!await contains('피탕가'));
  await mode('ready');
  console.log('Different senses, target changes, stale reply cancellation and offline fallback passed');

  await ui.bringToFront();
  const download=ui.waitForEvent('download');
  await ui.locator('#export').click();
  const pathBackup=path.join(tmp,'backup.json');
  await (await download).saveAs(pathBackup);
  const payload=JSON.parse(fs.readFileSync(pathBackup,'utf8'));
  assert(payload.words.some(([id,v])=>id===score.slice(6)&&v===100));
  for(const secret of [url,token,'campeonato','amanhã']) assert(!JSON.stringify(payload).includes(secret));
  await ui.evaluate(()=>chrome.runtime.sendMessage({type:'reset'}));
  await ui.locator('#file').setInputFiles(pathBackup);
  await until(async()=>(await data())[score]===100);
  await ctx.close();
  await launch();
  await until(async()=>await ui.locator('#server-url').inputValue()===url);
  assert.equal(await ui.locator('#server-token').inputValue(),'');
  await visit('<p>'+text+'</p>');
  await waitWord('경기');
  await ui.bringToFront();
  await ui.locator('#disconnect').click();
  await until(async()=>!(await data()).settings.remote);
  await clear();
  await visit('<p>Pitanga.</p>');
  await pause(350);
  assert.equal((await requests()).length,0);
  await ui.bringToFront();
  await ui.locator('#forget').click();
  await until(async()=>await ui.locator('#server-url').inputValue()==='');
  assert((await data())[score]===100);
  assert.deepEqual(errors,[]);
  console.log('Credential isolation, backup, restart, pause and removal passed');
}
run().catch(e=>{console.error(e); process.exitCode=1}).finally(async()=>{
  if(ctx)await ctx.close();
  fs.rmSync(tmp,{force:true,recursive:true});
});
