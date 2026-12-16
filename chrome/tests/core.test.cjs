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
      assert.match(token, /^[\p{Script=Latin}\p{M}]+$/u);
      assert.equal(dict[lang].get(token).id, row.id, token);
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
    assert.equal(hits.length, Math.min(100, 12 + density));
    if (density === 5) assert.equal(new Set(hits.map(h => h.id)).size, 6);
  }
});

test('Bookkeeping is shared by adjacent fragments, even with repeated markup', () => {
  const planner = new H.Planner(5);
  let n = 0;
  for (let i = 0; i < 100; i++) n += planner.pick([analyze('livro')], new Map()).size;
  assert.equal(n, 5);
  const sparse = new H.Planner(5);
  sparse.pick([analyze('zzzzz '.repeat(2000))], new Map());
  assert(sparse.pick([analyze('casa livro dia sol lua')], new Map()).size <= 1);
  const grouped = new H.Planner(5);
  assert.equal(grouped.pick(Array.from({length:100},()=>analyze('livro')),new Map()).size, 5);
});

test('Proportions stay bounded with unknown words and partial progress on a long article', () => {
  for (const target of [1,5,17,23,50,100]) {
    const planner = new H.Planner(target);
    let total = 0, chosen = 0;
    for (let i = 0; i < 100; i++) {
      const portion = analyze('casa casa livro dia zzz escola mar tempo minuto café '.repeat(1 + i%9));
      const chosenHere = [...planner.pick([portion], new Map([['casa',100],['dia',25]]))];
      assert.equal(chosenHere.filter(h=>h.id==='casa').length, 2 * (1 + i % 9));
      total += portion.size;
      chosen += chosenHere.filter(h=>h.id!=='casa').length;
    }
    assert(Math.abs(chosen - total * Math.min(70, target) / 100) <= 1, target + '%');
  }
});

test('Personal entries override only the chosen source and validate both sides', () => {
  const record = H.personal('pt', 'Casa', '가정');
  const d = H.dictionary([record]);
  assert.equal(d.pt.get('casa').ko, '가정');
  assert.equal(d.en.get('house').ko, '집');
  for (const source of ['<script>', 'meu nome', 'nome@example.org', 'abc1', '', 'café.casa', '__proto__'])
    assert.equal(H.personal('pt',source,'단어'), null);
  for (const ko of ['hello','집<script>', 'a집', '집 1', '']) assert.equal(H.personal('pt','casa',ko),null);
  assert.equal(H.personal('zz','casa','집'),null);
  assert.equal(H.settings({density: 5000}).density,100);
  assert.equal(H.settings({encounters: 2}).encounters,20);
  assert.equal(H.settings({paused:['site.com','site.com','https://site.com/private']}).paused.length,1);
});
