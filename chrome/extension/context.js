'use strict';
// These helpers run in the isolated content script. They never receive the
// endpoint or its token. Only selected words get a request, after sampling.
const HNContext = (() => {
  const stopWords = new Set(('que uma para com dos das aos nas nos pelo pela pelas pelos não são foi era sei como também por mais sem ' +
    'quando muito sua seu seus suas ser esse essa está esta entre sobre ele ela eles elas isso mas onde tudo ' +
    'the and for from with this that their they these you your had have has would was were which not are its his her ' +
    'about there those who she our how will into out but can one all what than then any just only ' +
    'los las les der die das del una unos que con por para des une pour dans est aux und den von ein eine mit').split(' '));
  const nonLatin = new Set(['ko','ja','zh','ar','hi','ru']);
  const segmenters = new Map();
  const clear = s => s.normalize('NFC').replace(/[\p{Cc}\p{Cf}<>｜\s]+/gu,' ').trim();
  const sensitive = /@|(?:https?:\/\/|www\.)\S+|(?:\d[\s./-]?){7}|[\w.-]{18,}[\d_][\w.-]{6,}|\b(?:password|senha|authorization|bearer|token|secret|api[-_ ]?key)\b/i;
  const norm = s => s?.trim().toLowerCase().split(/[-_]/)[0] || '';
  function script(text) {
    if (/[가-힣]/u.test(text)) return 'ko';
    if (/[\p{sc=Katakana}\p{sc=Hiragana}]/u.test(text)) return 'ja';
    if (/\p{sc=Han}/u.test(text)) return 'zh';
    if (/\p{sc=Arabic}/u.test(text)) return 'ar';
    if (/\p{sc=Devanagari}/u.test(text)) return 'hi';
    if (/\p{sc=Cyrillic}/u.test(text)) return 'ru';
    return '';
  }
  function source(text, hint, prefs, pageLang) {
    hint = norm(hint);
    if (hint === prefs.target || pageLang === prefs.target) return null;
    const native = script(text);
    if (native === prefs.target && (text.match(/[a-z]/gi) || []).length < 4) return null;
    if (prefs.source !== 'auto') return prefs.source === prefs.target ? null : prefs.source;
    if (!hint || hint === 'und' || hint === 'mul') hint = pageLang;
    if (hint && !['en','pt','und','mul'].includes(hint)) return HN.isLang(hint) ? hint : null;
    const lang = native && !hint ? native : HN.language(HN.tokenize(text.slice(0,1200)), hint, 'auto');
    return lang === prefs.target ? null : lang;
  }
  function tokensFor(text, lang) {
    if (!nonLatin.has(lang)) return HN.tokenize(text);
    if (!segmenters.has(lang)) segmenters.set(lang, new Intl.Segmenter(lang, {granularity:'word'}));
    const out = [];
    for (const {segment:raw,index:start,isWordLike} of segmenters.get(lang).segment(text)) {
      if (!isWordLike || !/^[\p{L}\p{M}]+$/u.test(raw)) continue;
      out.push({raw, start, key:HN.termKey(raw)});
    }
    return out;
  }

  function block(text, hint, state, pageLang) {
    const { prefs, index, studied, scores } = state;
    const empty = { hits:[], size:0 };
    if (norm(hint) === prefs.target || pageLang === prefs.target) return empty;
    if (!prefs.remote && prefs.target === 'ko' && ['auto','pt','en'].includes(prefs.source) &&
        (prefs.source !== 'auto' || !hint || ['pt','en','und'].includes(norm(hint)))) {
      return HN.analyze(text, hint, prefs.source, index);
    }
    const lang = source(text, hint, prefs, pageLang);
    if (!lang) return empty;
    const local = ['pt','en','auto'].includes(lang) ? HN.analyze(text, hint, prefs.source, index) : empty;
    const spans = new Map(local.hits.map(h => [h.start,h]));
    const hits = [], tokens = tokensFor(text,lang);
    let size = 0;
    for (let pos = 0; pos < tokens.length; pos++, size++) {
      const token = tokens[pos], start = token.start;
      let built = spans.get(start);
      const from = built?.lang || lang;
      if (from === prefs.target) continue;
      if (!built && index.overrides.size) {
        for (let j = Math.min(tokens.length - 1, pos + 5); j >= pos; j--) {
          const raw = text.slice(start,tokens[j].start + tokens[j].raw.length);
          const personal = index.overrides.get(from + ':' + HN.termKey(raw));
          if (personal) { built = { start, raw, id:personal.id, ko:personal.ko, lang:from }; break; }
        }
      }
      const raw = built?.raw || token.raw;
      while (pos + 1 < tokens.length && tokens[pos + 1].start < start + raw.length) pos++;
      if (built && index.entries.get(built.id)?.personal) {
        hits.push({ ...built, index:size });
        continue;
      }
      if (!prefs.remote) continue;
      const key = HN.termKey(raw);
      if (!built && (raw.length > 40 || (!nonLatin.has(from) && (raw.length < 3 || stopWords.has(key))) ||
          /^[A-Z]{2,}$/u.test(raw) || /[^\p{L}\p{M} ]/u.test(raw))) continue;
      const prior = studied.get(from + ':' + key) || [];
      const fallback = prefs.target === 'ko' ? built : null;
      let id = fallback?.id || '?' + from + ':' + key;
      for (const seen of prior) if ((scores.get(seen) || 0) > (scores.get(id) || 0)) id = seen;
      const hit = { start, raw, index:size, lang:from, id, fallback, remote:true };
      // Don't lose the distinction between a shipping date, a submission date
      // and a delivery date when an approved expression is already specific.
      if (fallback && ['data de submissão','data de transmissão','data de envio da mensagem',
          'data de entrega','banco de praça'].includes(fallback.id)) {
        hits.push({ ...fallback, index:size });
      } else {
        hits.push(hit);
      }
    }
    return { size, hits, lang };
  }

  function title(article) {
    function plain(node) {
      if (!node || node.closest('form, [contenteditable], [hidden], [aria-hidden="true"], [data-private], [data-hangul-skip], [translate="no"]') ||
          !node.checkVisibility({checkOpacity:true,checkVisibilityCSS:true})) return '';
      return node.textContent;
    }
    const category = document.querySelector('meta[property="article:section"]')?.content ||
      plain(article?.querySelector('[itemprop="articleSection"], [rel~="category"]'));
    const h = plain(article?.querySelector('h1') || document.querySelector('h1')) || document.title || '';
    const label = clear([category.slice(0,46),h.slice(0,130)].filter(Boolean).join(' — ')).slice(0,140);
    return sensitive.test(label) ? '' : label;
  }
  function request(text, hit, heading) {
    const {start,raw,lang} = hit;
    const left = text.slice(Math.max(0, start - 145),start).split(/[.!?。！？\n]/u).pop();
    const right = text.slice(start + raw.length,start + raw.length + 145).match(/^[^.!?。！？\n]*[.!?。！？]?/u)[0];
    const sentence = clear(left + raw + right), term = clear(raw);
    if (sensitive.test(text.slice(Math.max(0,start-145),start+raw.length+145)) ||
        !term || term.length > 64 || !/^[\p{L}\p{M}]+(?:[ ’'-][\p{L}\p{M}]+){0,5}$/u.test(term)) return null;
    return {source:lang, term, sentence, heading};
  }

  // A missing short word is not automatically grammar. In "eu li o livro",
  // "li" must be learned; the reader does not teach "eu" and "o" separately.
  // If a connector *is* a vocabulary hit (e.g. a personal entry), it counts.
  const connectors = {
    pt:'a o as os um uma uns umas e ou mas não eu me te ele ela eles elas nós nos vós se lhe lhes tu você vocês seu sua que de do da dos das em no na nas num numa à às ao aos por pelo pela pelos pelas para com sem sou é foi era são está estão ser',
    en:'a an the i you he she it we they me him her us them my his its our your their at to in by on for of from and or but not that as with am is are was were be been being do does did will has had have',
    es:'el la los las un una unos unas de del al en para por con y o a que se yo tú él ella es son',
    fr:'le la les un une des du de à au aux en pour par avec et ou je tu il elle on est',
    de:'der die das den dem des ein eine einen einem einer und oder mit von zu in im am auf ist',
    it:'il la lo gli le un una di con da del e in a per è',
    nl:'de het een en of in op van met is'
  };
  const grammar = new Map(Object.entries(connectors).map(([lang,s])=>[lang,new Set(s.split(' '))]));
  const breakers = new Map();
  function sentenceSpans(text, hits, lang, leftEdge = true, rightEdge = true) {
    if (!hits.length || !Intl.Segmenter) return [];
    const locale = HN.isLang(lang) ? lang : undefined;
    if (!breakers.has(locale)) breakers.set(locale,new Intl.Segmenter(locale,{granularity:'sentence'}));
    const spans = [];
    let i = 0;
    for (const {index,segment} of breakers.get(locale).segment(text)) {
      const raw = segment.trim();
      if (!raw || raw.length > 360 || /[<>｜#_\\=]/u.test(raw)) continue;
      const start = index + segment.indexOf(raw), end = start + raw.length;
      const terminal = /[.!?…؟।。！？][”’"'»)\]]*$/u.test(raw);
      if ((!leftEdge && !index) || (!terminal && (!rightEdge || index + segment.length < text.length)) ||
          sensitive.test(text.slice(Math.max(0,start-145),end+145))) continue;
      while (i < hits.length && hits[i].start < start) i++;
      const first = i;
      while (i < hits.length && hits[i].start < end) i++;
      if (first === i) continue;
      const terms = hits.slice(first,i);
      const source = locale || terms[0].lang;
      const glue = grammar.get(source);
      const covered = gap => {
        for (const match of gap.matchAll(/[\p{L}\p{M}]+/gu)) if (!glue?.has(HN.termKey(match[0]))) return false;
        return true;
      };
      let cursor = start;
      const complete = terms.every(hit => {
        if ((hit.lang !== source && hit.lang !== 'auto') || !covered(text.slice(cursor,hit.start))) return false;
        cursor = hit.start + hit.raw.length;
        return cursor <= end;
      });
      if (!complete || !covered(text.slice(cursor,end))) continue;
      // A standalone label is already one translation unit.
      if (terms.length === 1 && (!terminal || !/\p{L}/u.test(raw.replace(terms[0].raw,'')))) continue;
      spans.push({start,raw,lang:source,terms});
    }
    return spans;
  }

  function sentenceRequest(span, scores, heading) {
    if (!span.terms.every(hit=>hit.result && scores.get(hit.result.id) === 100)) return;
    const sentence = clear(span.raw);
    if (!sentence || sentence.length > 360 || sensitive.test(sentence)) return;
    return {kind:'sentence',source:span.lang,sentence,heading};
  }

  // The model may translate "leu" as "책을 읽었다", duplicating the book
  // beside it. Use the dictionary verb only for a matching predicate stem.
  // Compare decomposed Hangul to recognize contractions such as 시 → 셨.
  function sameVerb(fallback, answer) {
    if (!fallback || !/(ar|er|ir)$/.test(fallback.id) || !/^[가-힣]+다$/.test(fallback.ko) ||
        !/(다|요|어|아|기|는|음)$/.test(answer)) return false;
    const verb = answer.split(' ').at(-1).normalize('NFD');
    const stem = fallback.ko.slice(0,-1).normalize('NFD');
    const contracted = stem.replace(/ᅵ$/u,'ᅧ').replace(/ᅩ$/u,'ᅪ').replace(/ᅮ$/u,'ᅯ').replace(/하$/u,'해');
    return verb.startsWith(stem) || verb.startsWith(contracted);
  }

  function resolve(hit, ko, state, unavailable = false) {
    const { prefs, scores } = state;
    if (unavailable) {
      // A known spelling in the server vocabulary is not evidence that
      // the dictionary fallback is the learned sense.
      return hit.fallback && (prefs.density || scores.get(hit.fallback.id) === 100) ? hit.fallback : null;
    }
    if (!HN.validTranslation(prefs.target, ko)) return null;
    // A common transliteration of Portuguese "banco" is not a Korean seat.
    if (prefs.target === 'ko' && hit.lang === 'pt' && HN.termKey(hit.raw) === 'banco' && ko === '벤코') return null;
    const exact = HN.aiId(prefs.target,hit.lang,hit.raw,ko);
    const local = hit.fallback?.ko === ko || (prefs.target === 'ko' && sameVerb(hit.fallback,ko));
    let id = local ? hit.fallback.id : exact;
    if (local) {
      ko = hit.fallback.ko;
      // Keep a stronger score earned before conjugations were grouped.
      const previous = HN.aiEntry(hit.id);
      if (previous && sameVerb(hit.fallback,previous.ko) && (scores.get(hit.id)||0) > (scores.get(id)||0)) id = hit.id;
    }
    // An already familiar spelling can denote a new sense. This lookup
    // bypassed sampling, so only admit that sense at the configured density.
    if (!prefs.density && scores.get(id) !== 100) return null;
    if (scores.get(hit.id) === 100 && !scores.has(id) && prefs.density < 100 && !hit.allowNewSense) return null;
    if (id.startsWith('!:') && !HN.aiEntry(id)) return null;
    return {id,lang:hit.lang,raw:hit.raw,start:hit.start,ko};
  }
  return { block, title, request, resolve, norm, script, sentenceSpans, sentenceRequest };
})();
