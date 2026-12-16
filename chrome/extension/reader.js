'use strict';

// The same isolated reader runs on the bundled practice article. Nothing from
// a page (including its URL, title and sentences) is sent to the word store.
(() => {
  if (!document.body || document.contentType !== 'text/html' || window.top !== window) return;
  const skip = [
    'head', 'script', 'style', 'noscript', 'template', 'form', 'input', 'textarea', 'select',
    'option', 'button', 'label', 'fieldset', 'datalist', 'a', 'area', 'nav', 'summary',
    'pre', 'code', 'kbd', 'samp', 'var', 'svg', 'math', 'canvas', 'audio', 'video', 'iframe',
    'object', 'embed', 'ruby', 'rt', '[hidden]', '[inert]', '[aria-hidden="true"]', '[aria-live]',
    '[contenteditable]', '[translate="no"]', '.notranslate', '[data-hangul-skip]',
    '[onclick]', '[onmousedown]', '[draggable="true"]', '[tabindex]:not([tabindex="-1"])',
    '[role="button"]', '[role="link"]', '[role="menu"]', '[role="menuitem"]', '[role="log"]',
    '[role="option"]', '[role="search"]', '[role="navigation"]', '[role="combobox"]',
    '[role="checkbox"]', '[role="radio"]', '[role="switch"]', '[role="tab"]',
    '[role="textbox"]', '[role="searchbox"]', '[role="slider"]', '.hnw-word'
  ].join(',');
  const demo = location.protocol === 'chrome-extension:';
  const host = demo ? '' : location.hostname;
  const route = () => location.pathname + location.search + (/^#[!/]/.test(location.hash) ? location.hash : '');
  let page = route(), state, running = false, scheduleId = null, planner;
  let pending = new WeakMap(), visited = new WeakSet();
  const scan = [], ready = new Set(), records = new Set(), owners = new WeakMap();
  const words = new Map(), credited = new Set(), inView = new Map();
  let checkId = null, hover = null, dwellId = null;
  let seed = crypto.getRandomValues(new Uint32Array(1))[0];
  let active = demo, activityVersion = 0;
  const visible = () => active && !document.hidden && document.hasFocus();
  const valid = parent => parent?.isConnected && document.body?.contains(parent) &&
    !parent.isContentEditable && document.designMode !== 'on' && !parent.closest(skip);

  // First find parents of text nodes, in small batches. Text is tokenized only
  // near the viewport. A long article does not score anything below the fold.
  const near = new IntersectionObserver(entries => {
    if (!running) return;
    for (const entry of entries) {
      if (!entry.isIntersecting) continue;
      const parent = entry.target;
      near.unobserve(parent);
      const children = pending.get(parent);
      if (children) for (const node of children) ready.add(node);
      pending.delete(parent);
    }
    if (ready.size) schedule();
  }, { rootMargin: '320px 0px' });

  function stage(text) {
    const parent = text.parentElement;
    if (!parent || owners.has(text) || visited.has(text) || text.length < 2 || text.length > 32768) return;
    if (text.length < 16 && !text.data.trim()) return;
    if (!pending.has(parent)) {
      pending.set(parent, new Set());
      near.observe(parent);
    }
    pending.get(parent).add(text);
  }

  function* walk(root) {
    if (!root.isConnected || owners.has(root)) return;
    if (root.nodeType === Node.TEXT_NODE) {
      if (valid(root.parentElement)) stage(root);
      return;
    }
    if (root.nodeType !== Node.ELEMENT_NODE || !valid(root)) return;
    let node = root;
    while (node && root.contains(node)) {
      let enter = !owners.has(node);
      if (enter && node.nodeType === Node.ELEMENT_NODE && node.matches(skip)) enter = false;
      if (enter && node.nodeType === Node.TEXT_NODE) stage(node);
      if (enter && node.firstChild) node = node.firstChild;
      else {
        while (node !== root && !node.nextSibling) node = node.parentNode;
        if (node === root) return;
        node = node.nextSibling;
      }
      yield;
    }
  }

  function schedule() {
    if (scheduleId !== null || !running || document.hidden) return;
    scheduleId = requestIdleCallback(work, { timeout: 160 });
  }

  function work(deadline) {
    scheduleId = null;
    if (!running || document.hidden) return;
    const until = performance.now() + Math.min(6, Math.max(2, deadline.timeRemaining()));
    const blocks = [];
    let size = 0, steps = 0;
    for (const node of ready) {
      ready.delete(node);
      const parent = node.parentElement;
      if (!visited.has(node) && !owners.has(node) && node.length <= 32768 && valid(parent)) {
        visited.add(node);
        const hint = parent.closest('[lang]')?.getAttribute('lang')?.toLowerCase().split(/[-_]/)[0];
        const block = HN.analyze(node.data, hint, state.prefs.source, state.index);
        blocks.push({ node, ...block });
        size += block.size;
      }
      if (++steps >= 128 || size >= 240 || performance.now() >= until) break;
    }
    if (blocks.length) {
      const picked = planner.pick(blocks, state.scores);
      for (const block of blocks) {
        const hits = block.hits.filter(item => picked.has(item));
        if (hits.length) render(block.node, hits);
      }
    }
    let done = 0;
    while (done < scan.length && steps++ < 450 && performance.now() < until) {
      if (scan[done].next().done) done++;
    }
    if (done) scan.splice(0, done);
    if (scan.length || ready.size) schedule();
  }

  // Keep the site's original Text object in place. Frameworks may retain a
  // reference to that node and update it in place on the next navigation.
  function render(anchor, hits) {
    const parent = anchor.parentNode;
    if (!parent?.isConnected) return;
    const original = anchor.data;
    const record = { anchor, parent, original, prefix: original.slice(0, hits[0].start), siblings: [] };
    const fragment = document.createDocumentFragment();
    const add = node => {
      owners.set(node, record);
      record.siblings.push(node);
      fragment.append(node);
    };
    for (let i = 0; i < hits.length; i++) {
      const { id, raw, ko, start } = hits[i];
      const tag = document.createElement('span');
      const info = { id, raw, ko, original: false };
      words.set(tag, info);
      tag.className = 'hnw-word';
      tag.setAttribute('role', 'button');
      tag.tabIndex = 0;
      tag.lang = 'ko';
      tag.textContent = ko;
      tag.setAttribute('aria-pressed', 'false');
      paint(tag, info);
      tag.addEventListener('pointermove', point);
      tag.addEventListener('pointerleave', leave);
      tag.addEventListener('pointerdown', leave);
      tag.addEventListener('click', reveal);
      tag.addEventListener('keydown', key);
      add(tag);
      const after = original.slice(start + raw.length, hits[i + 1]?.start ?? original.length);
      if (after) add(document.createTextNode(after));
      if (canCount(info)) exposure.observe(tag);
    }
    records.add(record);
    owners.set(anchor, record);
    anchor.data = record.prefix;
    parent.insertBefore(fragment, anchor.nextSibling);
  }

  function paint(tag, info) {
    const learned = state.scores.get(info.id) === 100;
    tag.dataset.hnw = info.original ? 'original' : learned ? 'known' : 'new';
    tag.setAttribute('aria-label', info.original
      ? info.raw + ' · Mostrar coreano'
      : info.ko + ' · Mostrar original');
  }

  function discard(record) {
    if (!records.delete(record)) return;
    const { anchor, parent, prefix, original, siblings } = record;
    owners.delete(anchor);
    visited.delete(anchor);
    if (anchor.data === prefix) anchor.data = original;
    for (const part of siblings) {
      owners.delete(part);
      if (words.delete(part)) {
        exposure.unobserve(part);
        inView.delete(part);
        if (part === hover) cancelHover();
      }
      if (part.parentNode === parent) part.remove();
    }
  }

  function cancelHover() {
    clearTimeout(dwellId);
    dwellId = null;
    hover = null;
  }

  function leave(event) {
    if (event.currentTarget === hover) cancelHover();
  }

  // A layout shift beneath a parked cursor is not a gesture. Waiting briefly
  // also lets a quick click reveal the answer without teaching the word.
  function point(event) {
    const tag = event.currentTarget, info = words.get(tag);
    if (hover === tag || !event.isTrusted || event.pointerType !== 'mouse' || event.buttons ||
        !info || info.original || state.scores.get(info.id) === 100 || !visible()) return;
    cancelHover();
    hover = tag;
    dwellId = setTimeout(() => {
      if (hover !== tag || !tag.isConnected || !tag.matches(':hover') || !visible() ||
          info.original || !window.getSelection()?.isCollapsed) return;
      credited.add(info.id);
      saveScore([info.id], 'learn');
    }, HN.hoverMs);
  }

  function key(event) {
    if ((event.key === 'Enter' || event.key === ' ') && !event.repeat) reveal(event);
  }

  function reveal(event) {
    const tag = event.currentTarget, info = words.get(tag);
    if (!info || !event.isTrusted || !window.getSelection()?.isCollapsed) return;
    event.preventDefault();
    event.stopPropagation();
    cancelHover();
    info.original = !info.original;
    if (info.original) {
      inView.delete(tag);
      exposure.unobserve(tag);
      tag.removeAttribute('lang');
    } else {
      tag.lang = 'ko';
      if (canCount(info)) exposure.observe(tag);
    }
    tag.setAttribute('aria-pressed', String(info.original));
    tag.textContent = info.original ? info.raw : info.ko;
    paint(tag, info);
  }

  function canCount(info) {
    return state.prefs.encounters && !info.original && !credited.has(info.id) && state.scores.get(info.id) !== 100;
  }

  const exposure = new IntersectionObserver(entries => {
    if (!running) return;
    for (const item of entries) {
      const info = words.get(item.target);
      if (!info || !canCount(info) || item.intersectionRatio < 0.8 || !item.isIntersecting) {
        inView.delete(item.target);
      } else if (!inView.has(item.target)) inView.set(item.target, null);
    }
    checkVisibility();
  }, { threshold: [0, 0.8, 1] });

  function uncovered(tag) {
    if (!tag.isConnected || !tag.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })) return false;
    const rect = tag.getBoundingClientRect();
    const x = rect.left + rect.width / 2, y = rect.top + rect.height / 2;
    return rect.width > 0 && rect.height > 0 && document.elementFromPoint(x, y) === tag;
  }

  function checkVisibility() {
    clearTimeout(checkId);
    checkId = null;
    if (!running || !visible() || !inView.size) return;
    const now = performance.now(), ids = new Set();
    for (const [tag, since] of inView) {
      const info = words.get(tag);
      if (!info || !canCount(info)) {
        inView.delete(tag);
        exposure.unobserve(tag);
      } else if (!uncovered(tag)) {
        inView.set(tag, null);
      } else if (since === null) {
        inView.set(tag, now);
      } else if (now - since >= HN.exposureMs) {
        ids.add(info.id);
        credited.add(info.id);
        exposure.unobserve(tag);
        inView.delete(tag);
      }
    }
    if (ids.size) saveScore([...ids], 'seen');
    if (inView.size) checkId = setTimeout(checkVisibility, 250);
  }

  async function saveScore(ids, action) {
    try {
      for (let i = 0; i < ids.length; i += 256) {
        const result = await HN.send({ type: 'score', action, ids: ids.slice(i, i + 256) });
        if (result.inactive) {
          for (const id of ids.slice(i)) credited.delete(id);
          for (const [tag, info] of words) if (canCount(info)) exposure.observe(tag);
          refreshActivity();
          break;
        }
      }
    } catch {
      if (!chrome.runtime?.id) stop();
      else for (const id of ids) credited.delete(id);
    }
  }

  function* release(root) {
    // An infinite feed may remove blocks before they reach the viewport.
    // Unsubscribe in idle slices, just as when the blocks were inserted.
    if (root.isConnected) return;
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT);
    do {
      const parent = walker.currentNode;
      if (!parent.isConnected && pending.delete(parent)) near.unobserve(parent);
      yield;
    } while (walker.nextNode());
  }

  const changes = new MutationObserver(mutations => {
    if (!running || changedPage()) return;
    const roots = new Set();
    let removed = false, moved = false;
    for (const mutation of mutations) {
      const target = mutation.target;
      if (mutation.type === 'characterData') {
        const record = owners.get(target);
        if (record && (record.anchor !== target || target.data === record.prefix)) continue;
        if (record) discard(record);
        visited.delete(target);
        roots.add(target);
      } else if (mutation.type === 'attributes') {
        if (owners.has(target)) continue;
        for (const record of records) {
          if (target.contains(record.anchor)) {
            discard(record);
          }
        }
        if (valid(target)) roots.add(target);
      } else {
        if (owners.has(target)) continue;
        for (const node of mutation.removedNodes) {
          const record = owners.get(node);
          if (record) discard(record);
          else if (node.nodeType === Node.ELEMENT_NODE) {
            removed = true;
            if (node.isConnected) moved = true;
            else scan.push(release(node));
          } else if (node.nodeType === Node.TEXT_NODE) {
            ready.delete(node);
            pending.get(target)?.delete(node);
          }
        }
        for (const node of mutation.addedNodes) if (!owners.has(node)) roots.add(node);
      }
    }
    // One sweep per mutation batch, even if a framework replaced many nodes.
    if (removed) for (const item of records) {
      if (!item.anchor.isConnected || item.anchor.parentNode !== item.parent || (moved && !valid(item.parent))) discard(item);
    }
    for (const root of roots) scan.push(walk(root));
    if (scan.length) schedule();
  });

  function stop() {
    running = false;
    changes.disconnect();
    near.disconnect();
    exposure.disconnect();
    cancelIdleCallback(scheduleId);
    clearTimeout(checkId);
    cancelHover();
    scheduleId = null;
    scan.length = 0;
    ready.clear();
    inView.clear();
    pending = new WeakMap();
    visited = new WeakSet();
    for (const record of records) discard(record);
  }

  function start() {
    stop();
    if (!state?.prefs.enabled || state.prefs.paused.includes(host) || !document.body) return;
    running = true;
    let random = seed;
    planner = new HN.Planner(state.prefs.density, () => {
      random = (Math.imul(1664525, random) + 1013904223) >>> 0;
      return random / 4294967296;
    });
    changes.observe(document.documentElement, {
      childList: true, subtree: true, characterData: true, attributes: true,
      attributeFilter: ['lang', 'translate', 'hidden', 'inert', 'aria-hidden', 'contenteditable',
        'role', 'aria-live', 'onclick', 'tabindex', 'data-hangul-skip']
    });
    scan.push(walk(document.body));
    schedule();
  }

  function changedPage() {
    if (page === route()) return false;
    page = route();
    credited.clear();
    seed = crypto.getRandomValues(new Uint32Array(1))[0];
    start();
    return true;
  }

  function visibility() {
    cancelHover();
    for (const tag of inView.keys()) inView.set(tag, null);
    checkVisibility();
    if (!document.hidden && (scan.length || ready.size)) schedule();
  }

  function refreshActivity() {
    visibility();
    if (demo || document.hidden) return;
    const version = ++activityVersion;
    HN.send({ type: 'activity' }).then(result => {
      if (version !== activityVersion || active === result.active) return;
      active = result.active;
      visibility();
    }).catch(() => stop());
  }

  function update(changes, area) {
    if (area !== 'local' || !state) return;
    let rebuild = false;
    const updated = new Set();
    if (changes.settings) {
      const before = state.prefs, after = HN.settings(changes.settings.newValue);
      rebuild = before.enabled !== after.enabled || before.density !== after.density ||
        before.source !== after.source || before.encounters !== after.encounters ||
        before.paused.includes(host) !== after.paused.includes(host);
      state.prefs = after;
    }
    if (changes.custom) {
      state.index = HN.dictionary(changes.custom.newValue || []);
      rebuild = true;
    }
    for (const [key, value] of Object.entries(changes)) {
      if (!key.startsWith('score:')) continue;
      const id = key.slice(6), score = HN.score(value.newValue);
      if (score) state.scores.set(id, score);
      else state.scores.delete(id);
      if (value.oldValue === 100 && score < 100) rebuild = true;
      updated.add(id);
    }
    if (rebuild) start();
    else for (const [tag, info] of words) if (updated.has(info.id)) paint(tag, info);
  }

  // Only the extension's selection shortcut asks for this. Read at most one
  // word from a normal text node, never an input, editor or whole selection.
  function selectedWord() {
    const selection = window.getSelection();
    if (!running || !selection || selection.isCollapsed || selection.rangeCount !== 1) return;
    const range = selection.getRangeAt(0), node = range.startContainer;
    if (node.nodeType !== Node.TEXT_NODE || node !== range.endContainer ||
        range.endOffset - range.startOffset > 42 || !valid(node.parentElement)) return;
    const word = node.data.slice(range.startOffset, range.endOffset).trim();
    const hint = node.parentElement.closest('[lang]')?.lang?.toLowerCase().split(/[-_]/)[0];
    const context = node.data.slice(Math.max(0, range.startOffset - 240), range.endOffset + 240);
    let { lang } = HN.analyze(context, hint, state.prefs.source, state.index);
    const token = HN.normalize(word);
    if (lang === 'auto') lang = state.index.en.has(token) && !state.index.pt.has(token) ? 'en' : 'pt';
    if (!HN.personal(lang, token, '예')) return;
    const entry = state.index[lang].get(token);
    return { word, lang, id: entry?.id, ko: entry?.ko, known: state.scores.get(entry?.id) === 100 };
  }

  chrome.runtime.onMessage.addListener((message, _sender, reply) => {
    if (message.type === 'active') {
      activityVersion++;
      active = message.active;
      visibility();
      return;
    }
    if (message.type === 'selection') {
      reply(selectedWord() || null);
      return;
    }
    if (message.type !== 'status') return;
    const found = new Set(), known = new Set();
    for (const info of words.values()) {
      (state?.scores.get(info.id) === 100 ? known : found).add(info.id);
    }
    reply({ host, running, fresh: found.size, known: known.size });
  });
  document.addEventListener('visibilitychange', refreshActivity);
  window.addEventListener('blur', visibility);
  window.addEventListener('focus', refreshActivity);
  window.addEventListener('pageshow', refreshActivity);
  window.addEventListener('pagehide', visibility);
  window.addEventListener('popstate', changedPage);
  window.navigation?.addEventListener('currententrychange', changedPage);
  chrome.storage.onChanged.addListener(update);
  refreshActivity();
  chrome.storage.local.get(null).then(data => {
    state = HN.read(data);
    start();
  });
})();
