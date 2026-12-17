'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const files = ['words', 'engine'].map(f => fs.readFileSync(path.join(__dirname, '../extension/' + f + '.js'), 'utf8'));
const H = vm.runInNewContext(files.join('\n') + '\n; HN');
const dict = H.dictionary();
const analyze = (t, lang = 'pt', src = 'auto') => H.analyze(t, lang, src, dict);
const list = (t, lang, src) => Array.from(analyze(t, lang, src).hits, x => x.ko);

test('Manifest V3 only requests storage and the two web schemes, with no remote scripts', () => {
  const m = require('../extension/manifest.json');
  assert.equal(m.manifest_version, 3);
  assert.deepEqual(m.permissions, ['storage']);
  assert.equal(m.incognito, 'not_allowed');
  assert.deepEqual(m.content_scripts[0].matches, ['http://*/*','https://*/*']);
  assert.equal(m.content_scripts[0].all_frames, undefined);
  for (const file of [m.action.default_popup, m.options_page, m.background.service_worker,
    ...Object.values(m.icons), ...m.content_scripts[0].js, ...m.content_scripts[0].css]) {
    assert(fs.existsSync(path.join(__dirname, '../extension/', file)), file);
  }
});

test('Every alias resolves unambiguously and every Korean gloss is Hangul', t => {
  t.diagnostic(dict.entries.size + ' concepts · ' + dict.pt.size + ' Portuguese forms · ' + dict.en.size + ' English forms');
  assert(dict.entries.size >= 1100 && dict.pt.size > 2500 && dict.en.size > 2100);
  for (const [key, row] of dict.entries) {
    assert.equal(row.id, key);
    assert.equal(row.id, row.pt[0]);
    assert.match(row.ko, /^[가-힣]+(?: [가-힣]+){0,3}$/u);
    for (const lang of ['en', 'pt']) for (const token of row[lang]) {
      assert.equal(H.normalize(token), token);
      assert.match(token, /^[\p{Script=Latin}\p{M}]+(?: [\p{Script=Latin}\p{M}]+){0,5}$/u);
      assert.equal(dict[lang].get(token).id, row.id, token);
      if (token.includes(' ')) {
        const result = analyze(token, lang);
        assert.equal(result.size, 1, token);
        assert.equal(result.hits[0]?.id, row.id, token);
      }
    }
  }
});

test('PT and EN share conceptual progress and preserve case, accents and UTF-16 offsets', () => {
  const phrase = '🌊 ÁGUA, Casa! casas... Cafe\u0301 — árvores.';
  const block = analyze(phrase);
  assert.deepEqual(Array.from(block.hits, h => h.ko), ['물', '집', '집', '커피', '나무']);
  for (const hit of block.hits) assert.equal(phrase.slice(hit.start, hit.start + hit.raw.length), hit.raw);
  assert.equal(analyze('houses', 'en').hits[0].id, 'casa');
  assert.equal(analyze('flores').hits[0].id, analyze('flower', 'en').hits[0].id);
  assert.deepEqual(list('The water in the city', 'pt'), ['물','도시']);
  assert.deepEqual(list('A casa da menina na cidade', 'en'), ['집','소녀','도시']);
  assert.deepEqual(list('casa', 'es'), []);
  assert.deepEqual(list('casa', 'es', 'pt'), ['집']);
});

test('No translated fragments in usernames, URLs, identifiers, paths, filenames or mixed tokens', () => {
  const samples = ['https://casa.net/livro', '@casa', 'casa-azul', 'casa@example.org', '#casa', 'casa42', 'casa_2',
    'livro.pdf', '/home/casa/livro', 'user=casa', '집casa', 'word42', 'my_house', "house’s"];
  for (const token of samples) {
    for (const lang of ['pt', 'en']) assert.deepEqual(list(token, lang), [], token);
  }
});

test('Skip common homographs, names and idioms that would teach the wrong sense', () => {
  const cases = ['Segundo a', 'Rio de Janeiro', 'Nova York', 'à medida que', 'de forma', 'vale a', 'Estados Unidos'];
  for (const phrase of cases) assert.deepEqual(list(phrase), [], phrase);
  for (const phrase of ['Apple may', 'May I', 'the second', 'New York', 'United States', 'it is right']) {
    assert.deepEqual(list(phrase, 'en'), [], phrase);
  }
  assert.deepEqual(list('um segundo'), ['초']);
  assert.deepEqual(list('in May', 'en'), ['오월']);
  assert.deepEqual(list('a river, an apple', 'en'), ['강', '사과']);
  const index = H.dictionary([H.personal('en','apple','애플')]);
  assert.equal(H.analyze('Apple', 'en', 'auto', index).hits[0].ko, '애플');
});

test('Five points per exposure, never more than 100, or one intentional hover', () => {
  let value = 0;
  for (let i = 1; i <= 20; i++) {
    value = H.advance(value, 'seen', H.defaults.encounters);
    assert.equal(value, 5 * i);
  }
  assert.equal(H.advance(value, 'seen', 20), 100);
  assert.equal(H.advance(15, 'seen', 4), 100);
  assert.equal(H.advance(0, 'seen', 0), 0);
  assert.equal(H.advance(5, 'learn', 0), 100);
  assert.equal(H.advance(100, 'review'), 0);
  assert.equal(H.advance(40, 'click'), 40);
  assert.equal(H.advance(10, 'leave'), 10);
});

test('Learned words appear everywhere and consume none of the 5% allowance', () => {
  const block = analyze('casa '.repeat(12) + 'livro dia cidade rua carro árvore flor gato '.repeat(11));
  assert.equal(block.size, 100);
  for (const density of [0, 1, 5, 15, 60, 100]) {
    const set = new H.Planner(density).pick([block], new Map([['casa',100]]));
    const hits = [...set];
    assert.equal(hits.filter(x => x.id === 'casa').length, 12);
    assert.equal(hits.length, 12 + 11 * Math.min(8,density));
    for (const id of new Set(hits.map(h=>h.id))) {
      assert.equal(hits.filter(h=>h.id===id).length,block.hits.filter(h=>h.id===id).length);
    }
    if (density === 5) assert.equal(new Set(hits.map(h => h.id)).size, 6);
  }
});

test('Bookkeeping is shared by adjacent fragments, even with repeated markup', () => {
  const planner = new H.Planner(5);
  let n = 0;
  for (let i = 0; i < 100; i++) n += planner.pick([analyze('livro')], new Map()).size;
  assert.equal(n,100);
  assert.equal(planner.fresh.size,1);
  const sparse = new H.Planner(5);
  sparse.pick([analyze('zzzzz '.repeat(2000))], new Map());
  assert(sparse.pick([analyze('casa livro dia sol lua')], new Map()).size <= 1);
  const grouped = new H.Planner(5);
  assert.equal(grouped.pick(Array.from({length:100},()=>analyze('livro')),new Map()).size,100);
});

test('New choices scale with reading volume. Reviews repeat without consuming new choices', () => {
  for (const target of [1,5,17,23,50,100]) {
    const planner = new H.Planner(target);
    const scores = new Map([['casa',100],['dia',25]]);
    let chosen = 0;
    for (let i = 0; i < 100; i++) {
      const terms = ['casa','casa','dia','dia',...Array.from({length:5},(_,j)=>i+'-'+j)];
      const portion = {size:10,hits:terms.map((id,index)=>({id,index}))};
      const selected = [...planner.pick([portion],scores)];
      assert.equal(selected.filter(h=>h.id==='casa').length,2);
      assert.equal(selected.filter(h=>h.id==='dia').length,2);
      chosen += selected.filter(h=>!scores.has(h.id)).length;
    }
    assert.equal(chosen,10 * Math.min(target,50));
  }
});

test('A hover refills one distinct slot and repeats it without spending the next budget', () => {
  const planner = new H.Planner(1,()=>0.3);
  const block = analyze('casa casa livro livro dia dia gato gato');
  const chosen = [...planner.pick([block],new Map())];
  assert.equal(chosen.length,2);
  const before = planner.credit;
  const next = planner.refill(new Set(block.hits.map(H.studyKey)));
  assert(next && next!==chosen[0].id);
  assert.equal(planner.credit,before);
  assert.equal(planner.pick([block],new Map([[chosen[0].id,100]])).size,4);
  assert.equal(planner.refill(planner.used.keys()),undefined);
  const onlyKnown = new H.Planner(0);
  assert.equal(onlyKnown.pick([block],new Map([['livro',5],['dia',100]])).size,2);
  assert.equal(onlyKnown.refill(['gato']),undefined);
});

test('Personal entries override only the chosen source and validate both sides', () => {
  const record = H.personal('pt', 'Casa', '가정');
  const d = H.dictionary([record]);
  assert.equal(d.pt.get('casa').ko, '가정');
  assert.equal(d.en.get('house').ko, '집');
  for (const source of ['<script>', 'um dois três quatro cinco seis sete', 'a', 'nome@example.org', 'abc1', '', 'café.casa', '__proto__'])
    assert.equal(H.personal('pt',source,'단어'), null);
  for (const ko of ['hello','집<script>', 'a집', '집 1', '']) assert.equal(H.personal('pt','casa',ko),null);
  assert.equal(H.personal('zz','casa','집'),null);
  assert.equal(H.settings({density: 5000}).density,100);
  assert.equal(H.settings({encounters: 2}).encounters,20);
  assert.equal(H.settings({paused:['site.com','site.com','https://site.com/private']}).paused.length,1);
});

test('A label, a noun and a verb have independent meanings and independent scores', () => {
  const cases = [
    ['Data de Envio:', 'data de envio', '발송일'], ['Data do envio', 'data de envio', '발송일'],
    ['Envio', 'envio', '발송'], ['O envio do pedido', 'envio', '발송'], ['Envios', 'envio', '발송'],
    ['Eu envio o pedido', 'enviar', '보내다'], ['Eu não envio', 'enviar', '보내다'],
    ['Envio o formulário', 'enviar', '보내다'], ['enviei ontem', 'enviar', '보내다'],
    ['Data de envio do formulário', 'data de submissão', '제출일'],
    ['Prazo de envio do trabalho', 'prazo de submissão', '제출 기한'],
    ['Data de envio do e-mail', 'data de envio da mensagem', '보낸 날짜'],
    ['Data de envio dos dados', 'data de transmissão', '전송일'],
    ['Data de entrega', 'data de entrega', '배송일'],
    ['Forma de pagamento', 'forma de pagamento', '결제 수단'],
    ['Banco de dados', 'banco de dados', '데이터베이스'],
    ['Sentei no banco', 'banco de praça', '벤치'], ['Banco', 'banco', '은행'],
    ['Ajuda', 'ajuda', '도움'], ['Ela me ajuda', 'ajudar', '돕다'],
    ['Ele espera', 'esperar', '기다리다'], ['Lista de espera', 'lista de espera', '대기자 명단']
  ];
  for (const [phrase,id,ko] of cases) {
    const hit = analyze(phrase).hits[0];
    assert.equal(hit?.id, id, phrase);
    assert.equal(hit.ko, ko, phrase);
  }
  const page = analyze('Data de envio. O envio. Eu envio. Enviar.');
  assert.deepEqual(Array.from(page.hits, x=>x.id), ['data de envio','envio','enviar','enviar']);
  const choose = id => [...new H.Planner(0).pick([page],new Map([[id,100]]))].map(x=>x.raw);
  assert.deepEqual(choose('enviar'),['envio','Enviar']);
  assert.deepEqual(choose('data de envio'),['Data de envio']);
  assert.deepEqual(choose('envio'),['envio']);
  assert.deepEqual(choose('data'),[]);
});

test('The longest expression is atomic, preserves source offsets and can override a wrong page language', () => {
  const t = '📦 Data de\u00A0Envio prevista: 12/04.   DATA DE ENVIO';
  const block = analyze(t, 'en');
  assert.equal(block.size,2);
  assert.deepEqual(Array.from(block.hits, h => h.ko),['발송 예정일','발송일']);
  for (const h of block.hits) assert.equal(t.slice(h.start,h.start+h.raw.length),h.raw);
  assert.equal(block.hits[0].raw, 'Data de\u00A0Envio prevista');
  assert.equal(analyze('Data de envio','pt').hits[0].id, analyze('Shipping date','en').hits[0].id);
  assert.deepEqual(list('Shipping date', 'pt'), ['발송일']);
  assert.deepEqual(list('Data e hora de envio'), ['발송 일시']);
  assert.deepEqual(list('Data prevista para a entrega'), ['배송 예정일']);
  assert.deepEqual(list('Help', 'en'), ['도움']);
  assert.deepEqual(list('Help me', 'en'), ['돕다']);
  assert.deepEqual(list('Data de envio','es'), []);
  assert.deepEqual(list('Shipping date', 'pt','pt'), []);
  for (const s of ['data. de envio', 'data de, envio', 'data ! de envio', 'data 1 de envio',
    'data de #foo envio','data de\n\nenvio','data de envio@example.org','data de envio.pdf']) {
    assert(!list(s).includes('발송일'), s);
  }
  assert.equal(analyze('Formulário. Data de envio').hits.at(-1).ko,'발송일');
  assert.equal(analyze('Data de envio e formulário').hits[0].ko,'발송일');
  assert.equal(analyze('Data de envio do pedido. Eu envio um formulário.').hits[0].ko,'발송일');
});

test('The vocabulary examples resolve to the same meaning when encountered on a page', () => {
  for (const entry of dict.entries.values()) {
    if (!entry.example) continue;
    assert(analyze(entry.example).hits.some(hit => hit.id === entry.id), entry.example);
  }
});

test('An expression uses one teaching slot even when it has multiple words', () => {
  const block = analyze('data de envio, '.repeat(12) + 'livro dia cidade rua carro árvore flor gato '.repeat(11));
  const picked = [...new H.Planner(5).pick([block],new Map([['data de envio',100]]))];
  assert.equal(block.size,100);
  assert.equal(picked.length,67);
  assert.equal(new Set(picked.map(h=>h.id)).size,6);
  assert.equal(picked.filter(p=>p.ko==='발송일').length,12);
  assert(!picked.some(p=>['envio','data','enviar'].includes(p.id)));
});

test('Personal expressions match the entire selection and leave components and other languages alone', () => {
  const personal = H.personal('pt','  Data   DE\u00A0envio  ','발송 날짜');
  assert.equal(personal.word,'data de envio');
  const index = H.dictionary([personal, H.personal('pt','cor da parede','벽 색깔')]);
  const read = (t, lang='pt') => H.analyze(t,lang,'auto',index).hits;
  assert.equal(read('DATA de envio')[0].id,personal.id);
  assert.equal(read('Data de envio')[0].ko,'발송 날짜');
  assert.equal(read('Envio')[0].ko,'발송');
  assert.equal(read('Eu envio')[0].ko,'보내다');
  assert.equal(read('Shipping date','en')[0].ko,'발송일');
  assert.equal(read('A cor da parede.')[0].ko,'벽 색깔');
  assert.equal(read('A cor da parede.').length,1);
  assert.equal(read('parede')[0].ko,'벽');
});

test('Selecting a component resolves the same meaning as the reader without exposing the rest of the text', () => {
  function select(phrase, word, hint='pt') {
    const i = phrase.indexOf(word);
    return H.selection(phrase, i, i+word.length, hint, 'auto', dict);
  }
  assert.deepEqual({...select('Data de Envio: 12/04', 'Envio','en')},
    {word:'Data de Envio', lang:'pt', id:'data de envio', ko:'발송일'});
  assert.equal(select('Eu envio o pedido.', 'envio').ko, '보내다');
  assert.equal(select('Data de envio do formulário', 'envio').ko,'제출일');
  assert.equal(select('O envio do pedido', 'envio').ko,'발송');
  assert.deepEqual({...select('Aqui tem cor da parede.', 'cor da parede')}, {word:'cor da parede',lang:'pt'});
  assert.equal(select('meu@email.test', 'meu@email.test'), null);
  assert.equal(select('um dois três quatro cinco seis sete','um dois três quatro cinco seis sete'), null);
  assert.equal(select('Data de envio', 'envio','es'), null);
});
