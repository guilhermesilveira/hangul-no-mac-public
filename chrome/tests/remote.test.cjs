'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const scripts = ['words','engine','context'].map(name=>fs.readFileSync(path.join(__dirname,'../extension/'+name+'.js'),'utf8'));
const { HN:H, HNContext:C } = vm.runInNewContext(scripts.join('\n')+'\n;({HN,HNContext})');
const state = (prefs={},data={})=>H.read({settings:{remote:true,...prefs},...data});
const block=(s='A partida foi adiada para amanhã.',prefs={},lang='pt')=>C.block(s,lang,state(prefs),'');
const find=(b,raw)=>b.hits.find(h=>h.raw===raw);
test('remote is opt-in and every available target is also supported by the server',async()=>{
  const {languages}=await import('../../server/translator.mjs');
  assert.deepEqual(Object.keys(H.languages).sort(),Object.keys(languages).sort());
  assert.equal(H.settings().remote,false);
  assert.equal(H.settings().target,'ko');
  assert.equal(H.settings({target:'constructor',remote:'true'}).remote,false);
  assert.equal(H.settings({target:'__proto__'}).target,'ko');
  assert.equal(H.settings({target:'ja'}).target,'ja');
  assert.equal(C.block('casa','es',state({remote:false,source:'pt'}),'es').hits[0].ko,'집');
  assert.equal(require('../extension/manifest.json').host_permissions,undefined);
});
test('ordinary vocabulary beyond the built-in lexicon gets short contextual requests',()=>{
  const story='Na agricultura. A pitanga amadureceu no quintal. Depois veio a chuva.';
  const term=find(block(story),'pitanga');
  assert(term?.remote);
  assert(!term.fallback);
  const req=C.request(story,term,'Frutas da estação');
  assert.deepEqual({...req},{source:'pt',sentence:'A pitanga amadureceu no quintal.',term:'pitanga',heading:'Frutas da estação'});
  assert.equal(C.request('O token secreto venceu.',{start:8,raw:'secreto',lang:'pt'},''),null);
  assert.equal(C.request('Enviar para teste@example.test.',{start:0,raw:'Enviar',lang:'pt'},''),null);
  const text='a'.repeat(500)+' manga '+'b'.repeat(500);
  assert(C.request(text,{start:501,raw:'manga',lang:'pt'},'').sentence.length<=360);
});
test('a page or passage already in the target language never gets translated',()=>{
  for (const target of Object.keys(H.languages)) {
    assert.equal(block('A partida mudou.',{target},target+'-BR').hits.length,0);
    assert.equal(C.block('The word house','en',state({target}),target).hits.length,0);
  }
  assert.equal(block('A casa da menina na cidade',{target:'pt'},'').hits.length,0);
  assert.equal(block('The house is in the city',{target:'en'},'').hits.length,0);
  assert.equal(block('한국어 문장입니다.',{target:'ko'},'').hits.length,0);
  assert.equal(block('A menina viu a casa.',{target:'pt',source:'pt'},'en').hits.length,0);
  assert(block('私の名前は太郎です。',{target:'ko'},'ja').hits.length>0);
  assert.equal(find(block('El viento sopla.',{target:'de'},'es'),'viento').lang,'es');
});
test('dictionary, personal phrases and target-specific corrections preserve their own IDs',()=>{
  const custom=[H.personal('pt','data de envio','발송일'),H.personal('pt','data de envio','発送日','ja')];
  assert.equal(custom[0].id,'@pt:data de envio');
  assert.equal(custom[1].id,'@ja:pt:data de envio');
  for (const [target,value] of [['ko','발송일'],['ja','発送日']]){
    const s=state({target},{custom});
    const [hit]=C.block('Data de envio','pt',s,'pt').hits;
    assert.equal(hit.ko,value);
    assert(!hit.remote);
    assert.equal(H.scoreTarget(hit.id),target);
  }
  const s=state({target:'fr',remote:false});
  assert.equal(C.block('A casa bonita','pt',s,'pt').hits.length,0);
  const hit=find(block(),'partida');
  assert.equal(C.resolve(hit,'출발',state()).id,'partida');
  assert.equal(C.resolve(hit,'',state(),true).ko,'출발');
  assert.equal(C.resolve(hit,'<script>',state()),null);
  assert.equal(C.resolve(find(block('O banco da rua'),'banco'),'벤코',state()),null);
});
test('learning one meaning cannot silently promote another or transfer progress to another target',()=>{
  const original='A partida foi adiada para amanhã.';
  const match=C.resolve(find(block(),'partida'),'경기',state());
  assert.equal(match.id,'!:ko:pt:partida:경기');
  const data={[H.scoreKey(match.id)]:100};
  const review=state({density:0},data);
  const candidates=C.block(original,'pt',review,'pt');
  const [known]=new H.Planner(0).pick([candidates],review.scores);
  assert.equal(known.raw,'partida');
  assert.equal(C.resolve(known,'경기',review).id,match.id);
  assert.equal(C.resolve(known,'출발',review),null);
  assert.equal(C.resolve(known,'출발',state({density:100},data)).id,'partida');
  const japanese=state({target:'ja',density:0},data);
  assert.equal(new H.Planner(0).pick([C.block(original,'pt',japanese,'pt')],japanese.scores).size,0);
  assert.equal(H.aiEntry('!:ko:pt:partida:<b>'),null);
  assert.equal(H.aiEntry('!:ja:pt:partida:경기'),null);
  assert.equal(H.aiEntry('!:ja:pt:partida:出発:extra'),null);
});
test('no support for generic network forwarding or untrusted script sources',()=>{
  const manifest=require('../extension/manifest.json');
  assert.deepEqual(manifest.permissions,['storage']);
  assert.equal(manifest.optional_host_permissions,undefined);
  assert.match(manifest.content_security_policy.extension_pages,/script-src 'self';/);
  assert.match(manifest.content_security_policy.extension_pages,/connect-src https:;/);
  assert(!manifest.content_scripts[0].js.includes('connection.js'));
});
