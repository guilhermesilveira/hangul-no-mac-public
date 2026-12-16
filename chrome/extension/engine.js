// Shared by the isolated reader, extension pages and the sole storage writer.
'use strict';
const HN = (() => {
  const defaults = Object.freeze({
    enabled: true, density: 5, target: 'ko', remote: false, source: 'auto', encounters: 20, paused: []
  });
  const languages = Object.freeze({
    ko: 'Coreano', pt: 'Português', en: 'Inglês', ja: 'Japonês', es: 'Espanhol', fr: 'Francês',
    de: 'Alemão', it: 'Italiano', zh: 'Chinês simplificado', nl: 'Holandês', ru: 'Russo',
    tr: 'Turco', pl: 'Polonês', ar: 'Árabe', hi: 'Hindi', vi: 'Vietnamita'
  });
  const isLang = code => typeof code === 'string' && Object.hasOwn(languages, code);
  const hoverMs = 450;
  const exposureMs = 2000;
  const normalize = s => s.normalize('NFC').toLowerCase();
  const korean = /^[가-힣]+(?: [가-힣]+){0,5}$/u;
  const termKey = text => normalize(text.trim()).replace(/\s+/gu, ' ').replace(/\be-mails?\b/g, s => s.replace('-', ''));
  const scoreTarget = id => id.startsWith('!:') ? id.split(':')[1] :
    id.startsWith('@') && id.split(':').length === 3 ? id.slice(1,3) : 'ko';
  const scoreKey = id => 'score:' + id;
  const customKey = (lang, term, target) => '@' + (target === 'ko' ? '' : target + ':') + lang + ':' + term;
  const score = n => Number.isInteger(n) && n >= 0 && n <= 100 && n % 5 === 0 ? n : 0;

  function settings(value = {}) {
    const s = value || {};
    return {
      enabled: typeof s.enabled === 'boolean' ? s.enabled : true,
      density: Number.isInteger(s.density) ? Math.min(100, Math.max(0, s.density)) : defaults.density,
      source: isLang(s.source) ? s.source : 'auto',
      target: isLang(s.target) ? s.target : 'ko',
      remote: s.remote === true,
      remoteRevision: Number.isSafeInteger(s.remoteRevision) ? s.remoteRevision : 0,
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

  // Keep the original score keys and serialized "ko" value for older backups.
  const phrase = /^[\p{L}\p{M}]+(?:[ ’'-][\p{L}\p{M}]+){0,5}$/u;
  function validTranslation(target, text) {
    if (typeof text !== 'string' || !isLang(target) || text.length > 64) return false;
    if (target === 'ko') return korean.test(text) && text.length <= 32;
    const script = { ja: /[\p{sc=Han}\p{sc=Katakana}\p{sc=Hiragana}]/u, zh: /\p{sc=Han}/u,
      ru: /\p{sc=Cyrillic}/u, ar: /\p{sc=Arabic}/u, hi: /\p{sc=Devanagari}/u };
    return phrase.test(text) && (script[target] || /\p{sc=Latin}/u).test(text);
  }

  function personal(lang, text, translation, target = 'ko') {
    if (!isLang(lang) || target === lang || typeof text !== 'string' || typeof translation !== 'string') return null;
    const word = termKey(text);
    const ko = translation.trim().normalize('NFC').replace(/ +/g, ' ');
    if ((!/[\p{sc=Han}\p{sc=Hiragana}\p{sc=Katakana}가-힣]/u.test(word) && word.length < 2) ||
        word.length > 64 || !phrase.test(word) || !validTranslation(target, ko)) return null;
    return { id: customKey(lang, word, target), lang, word, ko, ...(target === 'ko' ? {} : { target }) };
  }

  function aiId(target, lang, word, ko) {
    return ['!',target,lang,termKey(word),ko].join(':');
  }
  function aiEntry(id) {
    if (typeof id !== 'string' || !id.startsWith('!:') || id.length > 145) return null;
    const [,target,lang,word,ko] = id.split(':');
    if (!isLang(target) || (!isLang(lang) && lang !== 'auto') || target === lang || !word ||
        word.length > 64 || !phrase.test(word) || !validTranslation(target, ko) ||
        termKey(ko) === word || id !== aiId(target,lang,word,ko)) return null;
    return { id, target, lang, word, ko, pt: [], en: [], [lang]: [word], ai: true };
  }

  const forms = list => list.split(' ').filter(Boolean).flatMap(word =>
    word.endsWith('+') ? [word.slice(0, -1), word.slice(0, -1) + 's'] : [word]);

  function dictionary(custom = [], target = 'ko') {
    const entries = new Map();
    const pt = new Map();
    const en = new Map();
    const prefixes = new Set(), overrides = new Map();
    const add = entry => {
      if (entries.has(entry.id)) throw new Error('Chave repetida no vocabulário: ' + entry.id);
      entries.set(entry.id, entry);
      for (const lang of ['pt', 'en']) {
        const index = lang === 'pt' ? pt : en;
        for (const token of entry[lang]) {
          if (!entry.personal && index.has(token)) throw new Error('Forma repetida em ' + lang + ': ' + token);
          index.set(token, entry);
          // Only try longer forms when the preceding words are a real prefix.
          for (let pos = token.indexOf(' '); pos !== -1; pos = token.indexOf(' ', pos + 1)) {
            prefixes.add(token.slice(0, pos));
          }
        }
      }
    };
    for (const line of HANGUL_WORDS.trim().split('\n')) {
      if (!line || line.startsWith('#')) continue;
      const [portuguese, english, ko] = line.split('|');
      const pt = forms(portuguese);
      add({ id: pt[0], pt, en: forms(english), ko, personal: false });
    }
    for (const line of HANGUL_EXPRESSIONS.trim().split('\n')) {
      if (!line || line.startsWith('#')) continue;
      const [portuguese, english, ko] = line.split('|');
      const pt = portuguese.split('/');
      add({ id: pt[0], pt, en: english ? english.split('/') : [], ko, personal: false });
    }
    // These cues help with dictionary search but aren't aliases. For example,
    // finding "eu envio" must not teach that the pronoun is part of 보내다.
    for (const [form, id] of firstPerson) entries.get(id).example = 'eu ' + form;
    for (const [form, id] of thirdPerson) entries.get(id).example = 'ela ' + form;
    entries.get('envio').example = 'o envio do pedido';
    entries.get('data de envio').example = 'data de envio da encomenda';
    entries.get('data de submissão').example = 'data de envio do formulário';
    entries.get('data de transmissão').example = 'data de envio dos dados';
    entries.get('data de envio da mensagem').example = 'data de envio do e-mail';
    for (const c of custom) {
      const item = personal(c.lang, c.word, c.ko, c.target);
      if (item && (item.target || 'ko') === target && !entries.has(item.id)) {
        const customEntry = { ...item, pt: [], en: [], [item.lang]: [item.word], personal: true };
        overrides.set(item.lang + ':' + item.word, customEntry);
        add(customEntry);
      }
    }
    return { entries, pt, en, prefixes, overrides };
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
    function push(raw, start, key) {
      const last = result.at(-1);
      const gap = last && text.slice(last.start + last.raw.length, start);
      const joined = !!gap && /^\s+$/u.test(gap) && !/\n\s*\n/.test(gap);
      result.push({ raw, key, start, joined });
    }
    for (const chunk of text.matchAll(/\S+/gu)) {
      const email = /^[(“"']?(e-mails?)[.,!?:;)”"']?$/i.exec(chunk[0]);
      if (email) {
        push(email[1], chunk.index + chunk[0].indexOf(email[1]), termKey(email[1]));
        continue;
      }
      if (/[@#_/\\=]|(?:[\p{L}\d]\.[\p{L}\d])|(?:\p{L}[-'’]\p{L})/u.test(chunk[0])) continue;
      for (const match of chunk[0].matchAll(/[\p{L}\p{M}\d]+/gu)) {
        const raw = match[0];
        if (!/^[\p{Script=Latin}\p{M}]+$/u.test(raw)) continue;
        push(raw, chunk.index + match.index, normalize(raw));
      }
    }
    return result;
  }

  function neighbor(tokens, i, delta) {
    const direction = Math.sign(delta);
    for (let n = 0; n < Math.abs(delta); n++) {
      if (!tokens[direction === 1 ? i + 1 : i]?.joined) return '';
      i += direction;
    }
    return tokens[i].key;
  }

  // For frequent false friends, keep the original unless the nearby words
  // support the dictionary sense. An explicit personal translation wins.
  function fits(text, tokens, i) {
    const { key, raw, start } = tokens[i];
    const before = neighbor(tokens, i, -1), after = neighbor(tokens, i, 1);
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
      case 'rio': return after !== 'de' || neighbor(tokens, i, 2) !== 'janeiro';
      case 'janeiro': return before !== 'de' || neighbor(tokens, i, -2) !== 'rio';
      case 'new': case 'nova': return !/^(york|jersey|zealand|zelândia|orleans|delhi|délhi)$/.test(after);
      case 'meia': return !/^(hora|noite|dúzia|idade|entrada|volta|parte)$/.test(after) && before !== 'e';
      case 'vale': return after !== 'a' && after !== 'mais' && after !== 'menos';
      case 'right': case 'left': return /^(the|on|turn|your|my|its|our|from|to|far)$/.test(before) || after === 'side';
      case 'estado': case 'estados': case 'state': case 'states':
        return after !== 'unidos' && before !== 'united' && after !== 'de';
      case 'presente': return !/^(estava|está|esteve|faz|se|estar|no)$/.test(before);
      case 'obrigado': case 'obrigada': return after !== 'a' && after !== 'pela' && before !== 'foi';
      case 'forma': return !/^(da|de|dessa|desta|qualquer|uma)$/.test(before);
      case 'tempo': return before !== 'do' || neighbor(tokens, i, -2) !== 'previsão';
      case 'capital': return !/^(financeiro|financeira|social|próprio|markets|market|gains)$/.test(after);
      case 'medida': return before !== 'à';
      default: return true;
    }
  }

  // Keep learnable meanings separate. For example, the score for the verb
  // "enviar" must never mark its noun or a shipping date as learned.
  const firstPerson = new Map([
    ['envio', 'enviar'], ['estudo', 'estudar'], ['trabalho', 'trabalhar'],
    ['caminho', 'caminhar'], ['acordo', 'acordar'], ['desenho', 'desenhar']
  ]);
  const thirdPerson = new Map([
    ['ajuda', 'ajudar'], ['espera', 'esperar'], ['compra', 'comprar'],
    ['cozinha', 'cozinhar'], ['dança', 'dançar'], ['pergunta', 'perguntar'],
    ['visita', 'visitar'], ['conversa', 'conversar']
  ]);
  const submission = /^(formulários?|inscriç(?:ão|ões)|candidaturas?|declaraç(?:ão|ões)|trabalhos?|tarefas?|relatórios?|propostas?|exercícios?|assignments?|applications?|submissions?|forms?)$/;
  const correspondence = /^(emails?|mensagem|mensagens|correio|messages?|mail)$/;
  const parcel = /^(pedidos?|produtos?|encomendas?|mercadorias?|pacotes?|orders?|parcels?|packages?)$/;

  function domain(tokens, start, end) {
    // Inspect only the nearest few words within the same clause. A second
    // label, punctuation or a conjunction stops the search in that direction.
    let left = start, right = end;
    for (let d = 0; d < 5; d++) {
      for (const direction of [1, -1]) {
        const at = direction === 1 ? right : left;
        if (at === null) continue;
        const key = neighbor(tokens, at, direction);
        const next = !key || /^(e|ou|mas|and|or|but)$/.test(key) ? null : at + direction;
        if (direction === 1) right = next;
        else left = next;
        if (next === null) continue;
        if (submission.test(key)) return 'submission';
        if (parcel.test(key)) return 'parcel';
        if (correspondence.test(key)) return 'mail';
        if (/^(dados|data|arquivos?|files?)$/.test(key)) return 'transfer';
      }
    }
    return null;
  }

  function contextual(entry, tokens, start, end, index) {
    if (entry.personal) return entry;
    const { key } = tokens[start];
    const use = id => index.entries.get(id);
    if (key === 'help' && start === end) {
      const left = neighbor(tokens, start, -1), right = neighbor(tokens, end, 1);
      if ((!left && !right) || /^(for|some|your|our|the|need|needs|get|with)$/.test(left)) return use('ajuda');
    }
    if (start === end && index.pt.get(key) === entry) {
      const before = neighbor(tokens, start, -1), after = neighbor(tokens, start, 1);
      const previous = neighbor(tokens, start, -2);
      if (firstPerson.has(key) && (before === 'eu' ||
          (previous === 'eu' && /^(não|já|sempre|também|ainda|mesmo|só|te|lhe)$/.test(before)))) {
        return use(firstPerson.get(key));
      }
      if (thirdPerson.has(key) && /^(ele|ela|você|quem|alguém|ninguém|isso|me|nos|te|lhe)$/.test(before)) {
        return use(thirdPerson.get(key));
      }
      if (key === 'envio') {
        const noun = /^(o|um|do|no|ao|pelo|seu|meu|nosso|este|esse|sem|de|para|por|após|com|cada)$/.test(before);
        if (!noun && (/^(sempre|quando|depois|nunca|não|te|lhe|já|também|geralmente)$/.test(before) ||
            /^(o|os|a|as|um|uma|meu|minha|este|esta|isso|hoje|amanhã|agora|mensagens|emails|arquivos|documentos)$/.test(after))) {
          return use('enviar');
        }
        if (!noun && before && !/^(de|do|da|dos|das)$/.test(after)) return null;
        if (domain(tokens, start, end) === 'submission') return use('submissão');
      }
      if (key === 'banco' && /^(sentei|sentou|sentar|sentado|sentada)$/.test(previous)) return use('banco de praça');
      if (key === 'conta' && /^(criar|acesse|acessar|excluir|desativar|recuperar|conectar)$/.test(before)) {
        return use('conta de usuário');
      }
    }
    if (entry.id === 'data de envio' || entry.id === 'data de entrega') {
      const context = domain(tokens, start, end);
      if (context === 'submission') return use('data de submissão');
      if (entry.id === 'data de envio' && context === 'mail') return use('data de envio da mensagem');
      if (entry.id === 'data de envio' && context === 'transfer') return use('data de transmissão');
    }
    if ((entry.id === 'prazo de envio' || entry.id === 'prazo de entrega') &&
        domain(tokens, start, end) === 'submission') return use('prazo de submissão');
    return entry;
  }

  // Resolve spans *before* sampling. Even an unselected expression owns its
  // whole range, so a familiar component cannot leak through a different sense.
  function expression(tokens, start, lang, source, index) {
    let key = tokens[start].key, best;
    for (let n = start + 1; n < tokens.length && index.prefixes.has(key) && tokens[n].joined; n++) {
      key += ' ' + tokens[n].key;
      let entry = index[lang]?.get(key);
      // A short Portuguese heading is common even on a page marked lang="en".
      if (!entry && source === 'auto') {
        const pt = index.pt.get(key), en = index.en.get(key);
        if (!pt || !en || pt === en) entry = pt || en;
      }
      if (entry) best = { entry, end: n };
    }
    return best;
  }

  function analyze(text, hint, source, index) {
    const tokens = tokenize(text);
    const lang = language(tokens, hint, source);
    if (!lang) return { size: 0, hits: [], lang: null };
    const hits = [];
    let size = 0;
    for (let n = 0; n < tokens.length; n++, size++) {
      const t = tokens[n];
      const span = expression(tokens, n, lang, source, index);
      let item = span?.entry;
      if (!item && lang === 'auto') {
        const a = index.pt.get(t.key), b = index.en.get(t.key);
        if (a && b && a.id !== b.id) continue;
        item = a || b;
      } else if (!item) item = index[lang].get(t.key);
      if (!item || (!span && !item.personal && !fits(text, tokens, n))) continue;
      const end = span?.end ?? n;
      const raw = span ? text.slice(t.start, tokens[end].start + tokens[end].raw.length) : t.raw;
      const key = span ? termKey(raw) : t.key;
      const origin = index.pt.get(key) === item && (lang !== 'en' || index.en.get(key) !== item) ? 'pt' : 'en';
      item = contextual(item, tokens, n, end, index);
      if (item) hits.push({ start: t.start, raw, index: size, id: item.id, ko: item.ko, lang: origin });
      n = end;
    }
    return { size, hits, lang };
  }

  // Use the same contextual decision for the selection shortcut as for the
  // page. Return only the chosen term, never the surrounding passage.
  function selection(text, start, end, hint, source, index) {
    const selected = text.slice(start, end), word = selected.trim();
    if (!word || word.length > 64 || /\n\s*\n/.test(word)) return null;
    start += selected.indexOf(word);
    end = start + word.length;
    const block = analyze(text, hint, source, index);
    if (!block.lang) return null;
    const hit = block.hits.find(h => h.start <= start && end <= h.start + h.raw.length);
    if (hit && hit.raw.length <= 64 && (start === hit.start || /\s/.test(text[start - 1])) &&
        (end === hit.start + hit.raw.length || /\s/.test(text[end]))) {
      return { word: hit.raw, lang: hit.lang, id: hit.id, ko: hit.ko };
    }
    const lang = block.lang === 'auto' ? 'pt' : block.lang;
    return personal(lang, word, '예') ? { word, lang } : null;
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
    const prefs = settings(data.settings), index = dictionary(custom, prefs.target);
    const studied = new Map();
    for (const id of scores.keys()) {
      const item = aiEntry(id);
      if (!item || item.target !== prefs.target) continue;
      index.entries.set(id, item);
      const key = item.lang + ':' + item.word;
      if (!studied.has(key)) studied.set(key, new Set());
      studied.get(key).add(id);
    }
    return { prefs, scores, custom, index, studied };
  }

  async function send(message) {
    const reply = await chrome.runtime.sendMessage(message);
    if (!reply?.ok) throw new Error(reply?.error || 'Não foi possível salvar neste navegador.');
    return reply;
  }

  return Object.freeze({ defaults, settings, languages, isLang, tokenize, language, aiId, aiEntry, validTranslation, validHost, score, scoreKey, scoreTarget, advance, normalize, termKey, personal,
    dictionary, read, analyze, selection, Planner, send, exposureMs, hoverMs });
})();
