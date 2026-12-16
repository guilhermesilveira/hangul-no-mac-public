// Shared by the isolated reader, extension pages and the sole storage writer.
'use strict';
const HN = (() => {
  const defaults = Object.freeze({
    enabled: true, density: 5, source: 'auto', encounters: 20, paused: []
  });
  const hoverMs = 450;
  const exposureMs = 2000;
  const normalize = s => s.normalize('NFC').toLowerCase();
  const latin = /^\p{Script=Latin}[\p{Script=Latin}\p{M}]{1,39}$/u;
  const korean = /^[가-힣]+(?: [가-힣]+){0,3}$/u;
  const scoreKey = id => 'score:' + id;
  const customKey = (lang, term) => '@' + lang + ':' + term;
  const score = n => Number.isInteger(n) && n >= 0 && n <= 100 && n % 5 === 0 ? n : 0;

  function settings(value = {}) {
    const s = value || {};
    return {
      enabled: typeof s.enabled === 'boolean' ? s.enabled : true,
      density: Number.isInteger(s.density) ? Math.min(100, Math.max(0, s.density)) : defaults.density,
      source: ['pt', 'en'].includes(s.source) ? s.source : 'auto',
      encounters: [0, 4, 20].includes(s.encounters) ? s.encounters : defaults.encounters,
      paused: Array.isArray(s.paused) ? [...new Set(s.paused.filter(validHost))] : []
    };
  }

  function validHost(host) {
    return typeof host === 'string' && /^[a-z\d.\-_\[\]:]{1,253}$/i.test(host);
  }

  function advance(before, action, encounters = 20) {
    const n = score(before);
    if (action === 'learn') return 100;
    if (action === 'review') return 0;
    if (action !== 'seen' || !encounters || n === 100) return n;
    return n + 5 >= 5 * encounters ? 100 : Math.min(100, n + 5);
  }

  function personal(lang, text, translation) {
    if (!['pt', 'en'].includes(lang) || typeof text !== 'string' || typeof translation !== 'string') return null;
    const word = normalize(text.trim());
    const ko = translation.trim().normalize('NFC').replace(/ +/g, ' ');
    if (!latin.test(word) || !korean.test(ko) || ko.length > 32) return null;
    return { id: customKey(lang, word), lang, word, ko };
  }

  const forms = list => list.split(' ').filter(Boolean).flatMap(word =>
    word.endsWith('+') ? [word.slice(0, -1), word.slice(0, -1) + 's'] : [word]);

  function dictionary(custom = []) {
    const entries = new Map();
    const pt = new Map();
    const en = new Map();
    const add = entry => {
      if (entries.has(entry.id)) throw new Error('Chave repetida no vocabulário: ' + entry.id);
      entries.set(entry.id, entry);
      for (const lang of ['pt', 'en']) {
        const index = lang === 'pt' ? pt : en;
        for (const token of entry[lang]) {
          if (!entry.personal && index.has(token)) throw new Error('Forma repetida em ' + lang + ': ' + token);
          index.set(token, entry);
        }
      }
    };
    for (const line of HANGUL_WORDS.trim().split('\n')) {
      if (!line || line.startsWith('#')) continue;
      const [portuguese, english, ko] = line.split('|');
      const pt = forms(portuguese);
      add({ id: pt[0], pt, en: forms(english), ko, personal: false });
    }
    for (const c of custom) {
      const item = personal(c.lang, c.word, c.ko);
      if (item && !entries.has(item.id)) {
        add({ id: item.id, pt: [], en: [], [item.lang]: [item.word], ko: item.ko, personal: true });
      }
    }
    return { entries, pt, en };
  }

  const evidence = {
    pt: new Set('aos à às as ao até com como da das de do dos em ela ele essa esse esta está eu foi mais muito na nas no nos não nossa o os ou para pela pelo por que quando se sem ser seu sua são também tem uma um uns você é'.split(' ')),
    en: new Set('an and are as at be been by can did does for from had have has he her his how in is its it my of on or our she that the their they this to was will what when where we which with you your'.split(' '))
  };

  function language(tokens, hint, override) {
    if (override === 'pt' || override === 'en') return override;
    let pt = 0, en = 0;
    for (const token of tokens.slice(0, 100)) {
      if (evidence.pt.has(token.key)) pt++;
      if (evidence.en.has(token.key)) en++;
      if (/[ãõç]/.test(token.key)) pt += 2;
    }
    if (hint && !['pt', 'en', 'und'].includes(hint)) return null;
    if (pt - en >= 2) return 'pt';
    if (en - pt >= 2) return 'en';
    if (hint === 'pt' || hint === 'en') return hint;
    return pt === en ? 'auto' : pt > en ? 'pt' : 'en';
  }

  // Preserve offsets in the original string, including combining marks and
  // characters outside the BMP. Never translate a piece of an address or URL.
  function tokenize(text) {
    const result = [];
    for (const chunk of text.matchAll(/\S+/gu)) {
      if (/[@#_/\\=]|(?:[\p{L}\d]\.[\p{L}\d])|(?:\p{L}[-'’]\p{L})/u.test(chunk[0])) continue;
      for (const match of chunk[0].matchAll(/[\p{L}\p{M}\d]+/gu)) {
        const raw = match[0];
        if (!/^[\p{Script=Latin}\p{M}]+$/u.test(raw)) continue;
        result.push({ raw, key: normalize(raw), start: chunk.index + match.index });
      }
    }
    return result;
  }

  // For frequent false friends, keep the original unless the nearby words
  // support the dictionary sense. An explicit personal translation wins.
  function fits(text, tokens, i) {
    const { key, raw, start } = tokens[i];
    const before = tokens[i - 1]?.key, after = tokens[i + 1]?.key;
    switch (key) {
      case 'may':
        return raw === 'May' && (/^(in|of|by|during|since|until|from|last|next|this)$/.test(before) ||
          /^\s+\d/.test(text.slice(start + 3, start + 8)) || /\d\s+$/.test(text.slice(Math.max(0, start - 6), start)));
      case 'march': return raw === 'March';
      case 'apple': return raw === 'apple';
      case 'usa': return raw !== 'USA';
      case 'second': case 'segundo':
        return /^(per|one|each|every|por|um|cada|meio)$/.test(before) ||
          /\d\s+$/.test(text.slice(Math.max(0, start - 6), start));
      case 'rio': return after !== 'de' || tokens[i + 2]?.key !== 'janeiro';
      case 'janeiro': return before !== 'de' || tokens[i - 2]?.key !== 'rio';
      case 'new': case 'nova': return !/^(york|jersey|zealand|zelândia|orleans|delhi|délhi)$/.test(after);
      case 'meia': return !/^(hora|noite|dúzia|idade|entrada|volta|parte)$/.test(after) && before !== 'e';
      case 'vale': return after !== 'a' && after !== 'mais' && after !== 'menos';
      case 'right': case 'left': return /^(the|on|turn|your|my|its|our|from|to|far)$/.test(before) || after === 'side';
      case 'estado': case 'estados': case 'state': case 'states':
        return after !== 'unidos' && before !== 'united' && after !== 'de';
      case 'presente': return !/^(estava|está|esteve|faz|se|estar|no)$/.test(before);
      case 'obrigado': case 'obrigada': return after !== 'a' && after !== 'pela' && before !== 'foi';
      case 'forma': return !/^(da|de|dessa|desta|qualquer|uma)$/.test(before);
      case 'tempo': return before !== 'do' || tokens[i - 2]?.key !== 'previsão';
      case 'capital': return !/^(financeiro|financeira|social|próprio|markets|market|gains)$/.test(after);
      case 'medida': return before !== 'à';
      default: return true;
    }
  }

  function analyze(text, hint, source, index) {
    const tokens = tokenize(text);
    const lang = language(tokens, hint, source);
    if (!lang) return { size: 0, hits: [], lang: null };
    const hits = [];
    for (let n = 0; n < tokens.length; n++) {
      const t = tokens[n];
      let item;
      if (lang === 'auto') {
        const a = index.pt.get(t.key), b = index.en.get(t.key);
        if (a && b && a.id !== b.id) continue;
        item = a || b;
      } else item = index[lang].get(t.key);
      if (!item || (!item.personal && !fits(text, tokens, n))) continue;
      hits.push({ start: t.start, raw: t.raw, index: n, id: item.id, ko: item.ko });
    }
    return { size: tokens.length, hits, lang };
  }

  // Carry fractional slots between nearby text nodes. A headline with five
  // inline styles has the same budget as the equivalent single text node.
  // Mastered words are free. Reviews share the new-word budget.
  class Planner {
    constructor(density, random = Math.random) {
      this.density = density;
      this.random = random;
      this.credit = 0;
      this.chosen = 0;
      this.used = new Set();
    }

    pick(blocks, scores) {
      const chosen = new Set(), candidates = [];
      let size = 0;
      for (const block of blocks) {
        for (const hit of block.hits) {
          const progress = scores.get(hit.id) || 0;
          if (progress === 100) chosen.add(hit);
          else candidates.push({ hit, progress, pos: size + hit.index, tie: this.random() });
        }
        size += block.size;
      }
      if (!this.density || !size) return chosen;
      this.credit += size * this.density / 100;
      const slots = Math.min(candidates.length, Math.max(this.chosen ? 0 : 1, Math.round(this.credit)));
      // Never accumulate a debt from whole sections without translations.
      this.credit = Math.min(0.5, this.credit - slots);
      if (!slots) return chosen;
      const occupied = new Set(), picked = [];
      const sorted = candidates.map(item => {
        const band = Math.min(slots - 1, Math.floor(item.pos * slots / size));
        const review = item.progress > 0;
        const priority = (this.used.has(item.hit.id) ? 2 : 0) +
          (review === ((band + this.chosen) % 3 === 2) ? 0 : 1);
        return { ...item, priority, band };
      }).sort((a, b) => a.priority - b.priority || a.tie - b.tie);
      // First spread out across the passage. Then use remaining distinct
      // words, finally repeated occurrences if the user requested a high %.
      for (let pass = 0; pass < 3 && picked.length < slots; pass++) {
        for (const item of sorted) {
          if (picked.length === slots) break;
          if (chosen.has(item.hit) || (!pass && occupied.has(item.band)) ||
              (pass < 2 && this.used.has(item.hit.id))) continue;
          chosen.add(item.hit);
          this.used.add(item.hit.id);
          picked.push(item);
          occupied.add(item.band);
        }
      }
      this.chosen += picked.length;
      return chosen;
    }
  }

  function read(data) {
    const scores = new Map();
    for (const [key, value] of Object.entries(data)) {
      if (key.startsWith('score:') && score(value)) scores.set(key.slice(6), value);
    }
    const custom = Array.isArray(data.custom) ? data.custom : [];
    return { prefs: settings(data.settings), scores, custom, index: dictionary(custom) };
  }

  async function send(message) {
    const reply = await chrome.runtime.sendMessage(message);
    if (!reply?.ok) throw new Error(reply?.error || 'Não foi possível salvar neste navegador.');
    return reply;
  }

  return Object.freeze({ defaults, settings, validHost, score, scoreKey, advance, normalize, personal,
    dictionary, read, analyze, Planner, send, exposureMs, hoverMs });
})();
