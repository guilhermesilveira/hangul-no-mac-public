import { createHash } from 'node:crypto';

export const languages = Object.freeze({
  ko: 'Korean', pt: 'Brazilian Portuguese', en: 'English', ja: 'Japanese', es: 'Spanish',
  fr: 'French', de: 'German', it: 'Italian', zh: 'Simplified Chinese', nl: 'Dutch',
  ru: 'Russian', tr: 'Turkish', pl: 'Polish', ar: 'Arabic', hi: 'Hindi', vi: 'Vietnamese'
});
export const defaultModel = 'hf.co/tencent/Hy-MT3-1.8B-GGUF:Q8_0';
const sha = text => createHash('sha256').update(text).digest('hex');
const sourceWords = /^[\p{L}\p{M}]+(?:[ ’'-][\p{L}\p{M}]+){0,5}$/u;
const script = { ko: /[가-힣]/u, ja: /[\p{sc=Han}\p{sc=Katakana}\p{sc=Hiragana}]/u,
  zh: /\p{sc=Han}/u, ru: /\p{sc=Cyrillic}/u, ar: /\p{sc=Arabic}/u, hi: /\p{sc=Devanagari}/u };
const normalize = s => s.normalize('NFC').toLowerCase().replace(/\s+/gu,' ').trim();

export class RequestError extends Error {
  constructor(status) { super('Request failed'); this.status = status; }
}

function checkText(s, max) {
  if (typeof s !== 'string' || s.length > max || /[\p{Cc}\p{Cf}<>｜]/u.test(s)) throw new RequestError(400);
  return s.trim().normalize('NFC');
}
export function checkedRequest(body) {
  const { target, items } = body || {};
  if (typeof target !== 'string' || !Object.hasOwn(languages, target) ||
      !Array.isArray(items) || !items.length || items.length > 8) throw new RequestError(400);
  const sentences = items[0]?.kind === 'sentence';
  if (sentences && items.length > 2) throw new RequestError(400);
  return items.map(item => {
    const source = item?.source;
    if (typeof source !== 'string' || !(source === 'auto' || Object.hasOwn(languages, source))) throw new RequestError(400);
    const sentence = checkText(item.sentence, 360);
    const heading = checkText(item.heading ?? '', 140);
    if (sentences) {
      if (item.kind !== 'sentence' || item.term !== undefined || !/\p{L}/u.test(sentence) ||
          /@|https?:\/\/|www\./iu.test(sentence)) throw new RequestError(400);
      return { kind:'sentence', source, target, sentence, heading };
    }
    if (item.kind !== undefined) throw new RequestError(400);
    const term = checkText(item.term, 64);
    if (!sourceWords.test(term) || !normalize(sentence).includes(normalize(term))) throw new RequestError(400);
    return { source, target, term, sentence, heading };
  });
}

// Keep these senses aligned with the reader's vocabulary IDs. Hy-MT3 can
// return the delivery date for the day an order leaves the warehouse, or
// a shipping noun for "eu envio". Preserve other senses, e.g. 제출일.
function koreanShippingSense(answer, {source, term, sentence = ''}) {
  if (source !== 'pt' && source !== 'en') return answer;
  const key = normalize(term);
  if (source === 'pt' && key === 'envio') {
    const text = normalize(sentence);
    // No position is supplied when a sentence contains both senses.
    if (text.match(/(?<!\p{L})envio(?!\p{L})/gu)?.length !== 1) return answer;
    if (/(?<!\p{L})eu (?:(?:não|já|sempre|também|ainda|te|lhe) )?envio(?!\p{L})/u.test(text) &&
        (!answer.endsWith('다') || answer.endsWith('니다'))) return '보내다';
    if (/(?<!\p{L})(?:o|do|no|pelo) envio (?:do|da|de) (?:pedido|pacote|encomenda)(?!\p{L})/u.test(text)) return '발송';
  }
  if (/^(?:배송|배달)(?:일| 날짜| 일자)$/.test(answer) &&
      /^(?:data (?:de envio|do envio|de expedição|de postagem)|(?:shipping|ship|shipment|dispatch) date|date of (?:shipment|dispatch))$/.test(key)) {
    return '발송일';
  }
  if (/^(?:예정 )?(?:배송|배달) ?(?:예정)?일$/.test(answer) &&
      /^(?:data (?:prevista (?:de|para(?: o)?)|estimada de) envio|data de envio prevista|(?:estimated|expected|scheduled) ship(?:ping)? date)$/.test(key)) {
    return '발송 예정일';
  }
  return answer;
}

export function validateOutput(raw, item) {
  const { target, term } = item;
  if (item.kind === 'sentence') {
    if (typeof raw !== 'string' || raw.length > 720) return '';
    const answer = raw.trim().normalize('NFC');
    if (/[\p{Cc}\p{Cf}<>｜@]|https?:\/\/|www\./iu.test(answer) ||
        !(script[target] || /\p{sc=Latin}/u).test(answer) || normalize(answer) === normalize(item.sentence)) return '';
    return answer;
  }
  if (typeof raw !== 'string' || raw.length > 120 || /[\r\n]/.test(raw.trim())) return '';
  const answer = raw.trim().normalize('NFC').replace(/\s+/gu,' ').replace(/^[“"「]|[”"」。.]$/gu,'');
  if (!answer || answer.length > 64 || !sourceWords.test(answer) || normalize(answer) === normalize(term) ||
      !(script[target] || /\p{sc=Latin}/u).test(answer)) return '';
  if (target === 'ko' && !/^[가-힣]+(?: [가-힣]+){0,5}$/u.test(answer)) return '';
  return target === 'ko' ? koreanShippingSense(answer, item) : answer;
}

// Some Ollama imports of Hy-MT3 omit the user content from their chat template.
// Use the model's native single-message format. Never append previous requests.
export function promptFor({ heading, sentence, term, source, target, kind }) {
  const context = [heading, sentence].filter(Boolean).join('\n');
  const from = source === 'auto' ? '' : languages[source] + ' ';
  const to = languages[target];
  if (kind === 'sentence') {
    const topic = heading ? heading + '\n\nThe above is context only. ' : '';
    return '<｜hy_begin▁of▁sentence｜><｜hy_User｜>' + topic + 'Translate the following ' + from +
      'sentence into natural ' + to + '. Only output the translated sentence, without any explanation:\n\n' +
      sentence + '<｜hy_Assistant｜>';
  }
  // Vocabulary needs the uninflected sense. Longer labels need the entire
  // phrase, e.g. a shipping date is not a deadline or a delivery date.
  const instruction = /\s/u.test(term)
    ? 'expression into ' + to + '. Only output the translated expression, without translating the context or adding any explanation:'
    : 'phrase into ' + to + '. Output only the ' + to + ' dictionary form for the correct sense in this context:';
  return '<｜hy_begin▁of▁sentence｜><｜hy_User｜>' + context +
    '\n\nThe above is context only. Translate the following ' + from + instruction +
    '\n\n' + term + '<｜hy_Assistant｜>';
}

export function ollama({ port = 11434, model = defaultModel, keepAlive = '30m' } = {}) {
  if (!Number.isInteger(port) || port < 1 || port > 65535 || typeof model !== 'string' ||
      !/^[\w./:-]+$/.test(model) || /cloud/i.test(model)) throw new Error('Configuração local inválida.');
  return async (item, signal) => {
    const response = await fetch('http://127.0.0.1:' + port + '/api/generate', {
      method: 'POST', redirect: 'error', signal,
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ model, prompt: promptFor(item), raw: true, stream: false,
        keep_alive: keepAlive, options: { temperature: 0, repeat_penalty: 1.05, num_ctx: 2048,
          num_predict: item.kind === 'sentence' ? 384 : 36,
          stop: ['<｜hy_place▁holder▁no▁2｜>', '<｜hy_place▁holder▁no▁8｜>'] } })
    });
    if (!response.ok) { await response.body?.cancel(); throw new RequestError(503); }
    const result = await response.json();
    if (!result.done || result.error || result.done_reason === 'length') return '';
    return result.response;
  };
}

// Keep only a digest of the context and a short answer. Limit both memory and
// work waiting behind a single model. No persistence, log or user session.
export function translator(generate, { maxEntries = 2048, maxPending = 32, ttl = 3600000 } = {}) {
  const cache = new Map(), pending = new Map();
  let tail = Promise.resolve();
  function translate(item, refresh) {
    if (item.source === item.target) return Promise.resolve('');
    const key = sha(JSON.stringify(item));
    const before = cache.get(key);
    if (!refresh && before && before.until > Date.now()) {
      cache.delete(key);
      cache.set(key, before);
      return Promise.resolve(before.answer);
    }
    if (pending.has(key)) return pending.get(key);
    if (pending.size >= maxPending) throw new RequestError(429);
    const end = Date.now() + 20000;
    const job = tail.then(async () => {
      if (Date.now() >= end) throw new RequestError(503);
      const result = await generate(item, AbortSignal.timeout(Math.max(1, end - Date.now())));
      const answer = validateOutput(result, item);
      cache.set(key, { answer, until: Date.now() + ttl });
      if (cache.size > maxEntries) cache.delete(cache.keys().next().value);
      return answer;
    }).finally(() => pending.delete(key));
    pending.set(key, job);
    tail = job.catch(() => {});
    return job;
  }
  return async (items, refresh = false) => {
    if (items.length + pending.size > maxPending) throw new RequestError(429);
    return Promise.all(items.map(item => translate(item, refresh)));
  };
}
