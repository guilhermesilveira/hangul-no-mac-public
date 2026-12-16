'use strict';
importScripts('words.js', 'engine.js', 'connection.js');

// All tabs share one short write queue. Always re-read the affected keys so
// progress survives both concurrent tabs and suspension of the service worker.
let writes = Promise.resolve();
const builtin = HN.dictionary().entries;
const getCustom = async () => (await chrome.storage.local.get('custom')).custom || [];
const customEntry = input => HN.personal(input?.lang, input?.word, input?.ko, input?.target);

// Some environments can report focus in more than one document. The browser
// also knows the selected tab without access to tab URLs or browsing history.
const selected = new Map();
function notify(tabId, active) {
  chrome.tabs.sendMessage(tabId, { type: 'active', active }).catch(() => {});
}
chrome.tabs.onActivated.addListener(({ tabId, windowId }) => {
  const previous = selected.get(windowId);
  if (previous != null && previous !== tabId) notify(previous, false);
  selected.set(windowId, tabId);
  notify(tabId, true);
});
chrome.windows.onRemoved.addListener(windowId => selected.delete(windowId));

async function change(message, trustedPage) {
  const storage = chrome.storage.local;
  if (message.type === 'score') {
    if (!['seen', 'learn', 'review'].includes(message.action) || !Array.isArray(message.ids) ||
        message.ids.length > 256 || (message.action === 'review' && !trustedPage)) throw new Error('Ação inválida.');
    const ids = [...new Set(message.ids)];
    const other = ids.some(id => !builtin.has(id) && !HN.aiEntry(id)) ? new Set((await getCustom()).map(x => x.id)) : new Set();
    const keys = ids.filter(id => builtin.has(id) || other.has(id) || HN.aiEntry(id)).map(HN.scoreKey);
    if (!keys.length) return;
    const data = await storage.get(['settings', ...keys]);
    const { encounters } = HN.settings(data.settings);
    const updates = {}, remove = [];
    for (const key of keys) {
      const n = HN.advance(data[key], message.action, encounters);
      if (n === HN.score(data[key])) continue;
      if (!n) remove.push(key);
      else updates[key] = n;
    }
    if (remove.length) await storage.remove(remove);
    if (Object.keys(updates).length) await storage.set(updates);
    return;
  }

  if (!trustedPage) throw new Error('Apenas a extensão pode alterar os ajustes.');
  if (message.type === 'configure') return connection.configure(message);
  if (message.type === 'settings' || message.type === 'site') {
    const prefs = HN.settings((await storage.get('settings')).settings);
    if (message.type === 'site') {
      if (!HN.validHost(message.host)) throw new Error('Endereço inválido.');
      prefs.paused = prefs.paused.filter(host => host !== message.host);
      if (message.pause) prefs.paused.push(message.host);
    } else {
      for (const k of ['enabled', 'density', 'source', 'target', 'encounters']) {
        if (Object.hasOwn(message.patch, k)) prefs[k] = message.patch[k];
      }
    }
    if (message.type === 'site' || !prefs.enabled || message.patch?.target || message.patch?.source) connection.stop();
    const settings = HN.settings(prefs);
    await storage.set({ settings });
    return { settings };
  }

  if (message.type === 'add') {
    const item = customEntry(message.item);
    if (!item) throw new Error('Confira os idiomas, o original e a tradução.');
    const custom = (await getCustom()).filter(entry => entry.id !== item.id);
    custom.push(item);
    await storage.set({ custom, [HN.scoreKey(item.id)]: message.learned ? 100 : 0 });
    return { id: item.id };
  }
  if (message.type === 'remove') {
    const current = await getCustom();
    if (!current.some(item => item.id === message.id)) return;
    await storage.set({ custom: current.filter(item => item.id !== message.id) });
    await storage.remove(HN.scoreKey(message.id));
    return;
  }
  if (message.type === 'reset') {
    const keys = Object.keys(await storage.get(null)).filter(key => key.startsWith('score:'));
    if (keys.length) await storage.remove(keys);
    return;
  }
  if (message.type === 'import') {
    const payload = message.payload;
    if (payload?.format !== 'hangul-web-1' || !Array.isArray(payload.words) || !Array.isArray(payload.custom)) {
      throw new Error('Escolha um backup válido do Hangul na Web.');
    }
    const items = new Map((await getCustom()).map(item => [item.id, item]));
    for (const data of payload.custom) {
      const item = customEntry(data);
      if (!item) throw new Error('Tradução pessoal inválida no backup.');
      if (!items.has(item.id)) items.set(item.id, item);
    }
    const before = await storage.get(null);
    const updates = { custom: [...items.values()] };
    for (const pair of payload.words) {
      if (!Array.isArray(pair) || pair.length !== 2 || typeof pair[0] !== 'string' || !HN.score(pair[1])) {
        throw new Error('Progresso inválido no backup.');
      }
      const [id, value] = pair;
      if (!builtin.has(id) && !items.has(id) && !HN.aiEntry(id)) continue;
      const key = HN.scoreKey(id);
      updates[key] = Math.max(value, HN.score(before[key]), HN.score(updates[key]));
    }
    await storage.set(updates);
    return;
  }
  throw new Error('Ação desconhecida.');
}

chrome.runtime.onMessage.addListener((message, sender, respond) => {
  if (sender.id !== chrome.runtime.id || typeof message?.type !== 'string') return;
  if (message.type === 'activity') {
    if (sender.tab?.active) selected.set(sender.tab.windowId, sender.tab.id);
    respond({ ok: true, active: sender.tab?.active === true });
    return;
  }
  if (message.type === 'score' && message.action === 'seen' && sender.tab?.active === false) {
    respond({ ok: true, inactive: true });
    return;
  }
  const trusted = sender.url?.startsWith(chrome.runtime.getURL('')) === true;
  const page = sender.url?.split(/[?#]/)[0];
  const library = page === chrome.runtime.getURL('library.html');
  if (message.type === 'configure' && !library) return;
  // Network requests never block progress writes or a pause command.
  if (message.type === 'translate' || message.type === 'connection') {
    if (message.type === 'connection' && !library) return;
    const task = message.type === 'connection' ? connection.info() :
      connection.translate(message, sender, library || page === chrome.runtime.getURL('demo.html'));
    task.then(data => respond({ok:true,...data}), error => respond({ok:false,error:error.message}));
    return true;
  }
  const task = writes.then(() => change(message, trusted));
  writes = task.catch(() => {});
  task.then(data => respond({ ok: true, ...data }), error => respond({ ok: false, error: error.message }));
  return true;
});
