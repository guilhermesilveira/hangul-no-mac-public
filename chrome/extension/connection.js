'use strict';
// Imported only into the extension service worker. IndexedDB here belongs to
// the extension origin. Content scripts use their page's origin and only see
// the enabled flag and a revision in chrome.storage.local.
const connection = (() => {
  const active = new Set();
  let opening, revision = 0;
  let retryAfter = 0, failure = '';
  function store() {
    if (!opening) {
      opening = new Promise((resolve, reject) => {
        const request = indexedDB.open('translation-service', 1);
        request.onupgradeneeded = () => request.result.createObjectStore('connection');
        request.onsuccess = () => resolve(request.result);
        request.onerror = () => reject(new Error('Não foi possível abrir a configuração.'));
      }).catch(e => { opening = undefined; throw e; });
    }
    return opening;
  }

  async function credentials(value) {
    const db = await store();
    return new Promise((resolve, reject) => {
      const tx = db.transaction('connection', value === undefined ? 'readonly' : 'readwrite');
      const table = tx.objectStore('connection');
      const req = value === undefined ? table.get('server') : value ? table.put(value, 'server') : table.delete('server');
      tx.oncomplete = () => resolve(req.result);
      tx.onabort = () => reject(new Error('Não foi possível acessar a configuração.'));
    });
  }

  function origin(value) {
    let url;
    try { url = new URL(value); } catch { /* Use the same error for all invalid URLs. */ }
    if (url?.protocol !== 'https:' || url.username || url.password || url.pathname !== '/' || url.search || url.hash) {
      throw new Error('Use um endereço HTTPS sem caminho, usuário ou parâmetros.');
    }
    return url.origin;
  }
  function stop() {
    revision++;
    retryAfter = 0;
    for (const controller of active) controller.abort();
  }

  async function call(config, route, body) {
    if (!config || origin(config.url) !== config.url) {
      throw new Error('Configure o endereço do servidor em Ajustes.');
    }
    const controller = new AbortController();
    active.add(controller);
    const timer = setTimeout(() => controller.abort(), 23000);
    try {
      const result = await fetch(config.url + '/v1/' + route, {
        method: 'POST', credentials: 'omit', cache: 'no-store', redirect: 'error', referrerPolicy: 'no-referrer',
        headers: { Authorization: 'Bearer ' + config.token, 'Content-Type': 'application/json' },
        body: JSON.stringify(body), signal: controller.signal
      });
      if (result.status === 401 || result.status === 403) throw new Error('Token recusado. Confira o token em Ajustes.');
      if (result.status === 429) throw new Error('Servidor ocupado. Tente novamente em instantes.');
      if (!result.ok || !result.headers.get('Content-Type')?.startsWith('application/json')) throw new TypeError();
      const reader = result.body.getReader();
      let size = 0, text = '';
      const decoder = new TextDecoder();
      for (;;) {
        const {done, value} = await reader.read();
        if (done) break;
        if ((size += value.byteLength) > 8192) { await reader.cancel(); throw new TypeError(); }
        text += decoder.decode(value, {stream:true});
      }
      return JSON.parse(text + decoder.decode());
    } catch (e) {
      if (/^(Token recusado|Servidor ocupado)/.test(e.message)) throw e;
      throw new Error('Não foi possível consultar o servidor. Confira o endereço e a conexão.');
    } finally {
      clearTimeout(timer);
      active.delete(controller);
    }
  }

  async function info() {
    const saved = await credentials();
    return { url: saved?.url || '', configured: !!saved, protocol: 2 };
  }

  async function configure(message) {
    const old = await credentials();
    const prefs = HN.settings((await chrome.storage.local.get('settings')).settings);
    if (message.action === 'save') {
      const url = origin(message.url);
      const token = message.token || (old?.url === url && old.token);
      if (typeof token !== 'string' || !/^[A-Za-z0-9._~-]{32,192}$/.test(token)) {
        throw new Error('Informe o token privado desse servidor.');
      }
      const config = { url, token };
      const response = await call(config, 'check', {});
      if (response?.ok !== true || response.version !== 1) throw new Error('Servidor incompatível.');
      await credentials(config);
      prefs.remote = true;
    } else if (message.action === 'pause' || message.action === 'forget') {
      prefs.remote = false;
      if (message.action === 'forget') await credentials(null);
    } else throw new Error('Ação desconhecida.');
    stop();
    prefs.remoteRevision++;
    await chrome.storage.local.set({ settings: prefs });
    return info();
  }

  function safeItem(item, target, full) {
    if (!item || !(item.source === 'auto' || HN.isLang(item.source)) || item.source === target) return false;
    if (full ? item.kind !== 'sentence' || item.term !== undefined : item.kind !== undefined) return false;
    const limits = [['sentence',360],['heading',140]];
    if (!full) limits.push(['term',64]);
    for (const [key, limit] of limits) {
      const s = item[key];
      if (typeof s !== 'string' || s.length > limit || /[<>\p{Cc}\p{Cf}｜@]|https?:\/\/|www\./iu.test(s)) return false;
    }
    if (full) return /\p{L}/u.test(item.sentence);
    return HN.termKey(item.sentence).includes(HN.termKey(item.term)) &&
      /^[\p{L}\p{M}]+(?:[ ’'-][\p{L}\p{M}]+){0,5}$/u.test(item.term);
  }

  async function translate(message, sender, fromUI) {
    const requestRevision = revision;
    const prefs = HN.settings((await chrome.storage.local.get('settings')).settings);
    if (!prefs.remote || prefs.target !== message.target || prefs.remoteRevision !== message.revision) {
      throw new Error('A conexão foi alterada.');
    }
    if (!fromUI) {
      if (!prefs.enabled || sender.frameId !== 0 || !sender.tab?.active || !/^https?:\/\//.test(sender.url) ||
          prefs.paused.includes(new URL(sender.url).hostname)) return { inactive: true };
      const selected = await chrome.tabs.get(sender.tab.id).catch(() => null);
      if (!selected?.active) return { inactive: true };
    }
    const { target, items } = message;
    const full = items?.[0]?.kind === 'sentence';
    if (!Array.isArray(items) || !items.length || items.length > (full ? 2 : 8) || items.some(x => !safeItem(x, target, full))) {
      throw new Error('Trecho inválido.');
    }
    // Explicit allowlist. A page cannot choose the destination, model, headers
    // or an arbitrary JSON payload.
    const fields = items.map(({source,term,sentence,heading}) => full ?
      {kind:'sentence',source,sentence,heading} : {source,term,sentence,heading});
    if (!fromUI && Date.now() < retryAfter) throw new Error(failure);
    const config = await credentials();
    if (requestRevision !== revision) throw new Error('A conexão foi alterada.');
    let translations;
    try {
      ({ translations } = await call(config, 'translate', {target, items:fields}));
      retryAfter = 0;
    } catch (error) {
      if (!full && requestRevision === revision) {
        retryAfter = Date.now() + 10000;
        failure = error.message;
      }
      throw error;
    }
    if (!Array.isArray(translations) || translations.length !== items.length) throw new Error('Resposta inválida.');
    const results = fields.map((item, i) => {
      const ko = translations[i];
      if (full) return HN.validSentence(target,ko,item.sentence) ? ko : '';
      if (!HN.validTranslation(target, ko)) return '';
      const id = HN.aiId(target, item.source, item.term, ko);
      if (!HN.aiEntry(id)) return '';
      return ko;
    });
    return { translations: results };
  }
  return { info, configure, translate, stop };
})();
