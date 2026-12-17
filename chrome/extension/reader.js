'use strict';

// Scoring uses vocabulary IDs. Only the optional remote reader sends context.
(() => {
  if (!document.body || document.contentType !== 'text/html' || window.top !== window) return;
  const skip = [
    'head', 'script', 'style', 'noscript', 'template', 'form', 'input', 'textarea', 'select',
    'option', 'button', 'label', 'fieldset', 'datalist', 'a', 'area', 'nav', 'summary',
    'pre', 'code', 'kbd', 'samp', 'var', 'svg', 'math', 'canvas', 'audio', 'video', 'iframe',
    'object', 'embed', 'ruby', 'rt', '[hidden]', '[inert]', '[aria-hidden="true"]', '[aria-live]',
    '[contenteditable]', '[translate="no"]', '.notranslate', '[data-hangul-skip]', '[data-private]', '[aria-private]',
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

  // A label is often split into "Data de " and <strong>Envio</strong>.
  // Walk only nearby inline formatting, never through an entire cell, link,
  // hidden field, different language or another paragraph looking for context.
  const formatting = new Set(['SPAN','B','STRONG','EM','I','U','S','SMALL','MARK','ABBR','BDI','Q']);
  function inline(element) {
    if (!formatting.has(element?.tagName) || element.hasAttribute('lang') || element.matches(skip)) return false;
    const style = getComputedStyle(element);
    return (style.display === 'inline' || style.display === 'contents') &&
      style.visibility === 'visible' && style.opacity !== '0' && style.position === 'static';
  }

  function passage(node) {
    const parts = [node];
    if (node.length > 2048) return parts;
    let length = node.length;
    function extend(side, edge) {
      let cursor = node, steps = 0;
      while (steps++ < 32) {
        while (!cursor[side]) {
          if (++steps > 32 || !inline(cursor.parentElement)) return;
          cursor = cursor.parentElement;
        }
        cursor = cursor[side];
        if (cursor.nodeType === Node.COMMENT_NODE) continue;
        while (cursor.nodeType === Node.ELEMENT_NODE) {
          if (++steps > 32 || !inline(cursor) || !cursor[edge]) return;
          cursor = cursor[edge];
        }
        if (cursor.nodeType !== Node.TEXT_NODE || owners.has(cursor) || length + cursor.length > 2048) return;
        // Inline labels and numeric values sometimes touch in the HTML and
        // are only separated by a CSS margin. Avoid swallowing the last word.
        const [left, right] = side === 'nextSibling' ? [parts.at(-1), cursor] : [cursor, parts[0]];
        if ((/\p{L}$/u.test(left.data) && /^\d/.test(right.data)) ||
            (/\d$/.test(left.data) && /^\p{L}/u.test(right.data))) return;
        length += cursor.length;
        if (side === 'nextSibling') parts.push(cursor);
        else parts.unshift(cursor);
      }
    }
    extend('previousSibling','lastChild');
    extend('nextSibling','firstChild');
    return parts;
  }

  // Never promote a fragment cut off by a link, editor or skipped inline node.
  function atEdge(node, side) {
    for (let n=0; n<40; n++) {
      if (node[side]) {
        node = node[side];
        if (node.nodeType === Node.COMMENT_NODE || (node.nodeType === Node.TEXT_NODE && !node.data.trim())) continue;
        return node.tagName === 'BR';
      }
      if (!inline(node.parentElement)) return true;
      node = node.parentElement;
    }
    return false;
  }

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

  // Network work stays outside the idle scan. Do not translate entire articles
  // on navigation. Keep a single batch in flight and discard stale DOM ranges.
  const requests = [];
  let titles = new WeakMap();
  let generation = 0, sending = false, lastError = '', pageLang = '', targetPage = false;
  const onScreen = new IntersectionObserver(entries => {
    if (!running) return;
    for (const { target, isIntersecting } of entries) {
      if (!isIntersecting) continue;
      onScreen.unobserve(target);
      const children = pending.get(target);
      if (children) for (const node of children) ready.add(node);
      pending.delete(target);
    }
    if (ready.size) schedule();
  });
  // Only keep candidates from passages already encountered. Every spelling
  // points to its outstanding occurrences, including earlier paragraphs.
  const waiting = new Map(), visibleBlocks = new Set(), byParent = new Map();
  const viewport = new IntersectionObserver(entries => {
    if (!running) return;
    for (const {target, isIntersecting} of entries) {
      for (const block of byParent.get(target) || []) {
        if (!isIntersecting) { visibleBlocks.delete(block); continue; }
        visibleBlocks.add(block);
        if (block.deferred.length) requests.push(...block.deferred.splice(0));
      }
    }
    pump();
  });

  function track(block) {
    block.rev = generation;
    block.group = new Set();
    block.group.block = block;
    block.deferred = [];
    block.parent = block.parts[0].parentElement;
    if (!byParent.has(block.parent)) {
      byParent.set(block.parent,new Set());
      viewport.observe(block.parent);
    }
    const siblings = byParent.get(block.parent);
    if (state.prefs.remote || visibleBlocks.has(siblings.values().next().value)) visibleBlocks.add(block);
    siblings.add(block);
    let offset = 0;
    for (const anchor of block.parts) {
      const record = {anchor, parent:anchor.parentNode, original:anchor.data, prefix:anchor.data,
        group:block.group, offset, cut:0, siblings:[]};
      block.group.add(record);
      records.add(record);
      owners.set(anchor,record);
      offset += anchor.length;
    }
    if (state.prefs.remote) {
      block.leftEdge = atEdge(block.parts[0],'previousSibling');
      block.rightEdge = atEdge(block.parts.at(-1),'nextSibling');
      const article = block.parent.closest('article, [role="article"]') || document.body;
      if (!titles.has(article)) titles.set(article,HNContext.title(article));
      block.heading = titles.get(article);
    }
    for (const hit of block.hits) {
      hit.block = block;
      const key = HN.studyKey(hit);
      if (!waiting.has(key)) waiting.set(key,new Set());
      waiting.get(key).add(hit);
    }
  }

  function untrack(block) {
    if (block.removed) return;
    block.removed = true;
    visibleBlocks.delete(block);
    const siblings = byParent.get(block.parent);
    if (siblings && siblings.delete(block) && !siblings.size) {
      byParent.delete(block.parent);
      viewport.unobserve(block.parent);
    }
    for (const hit of block.hits) {
      const key = HN.studyKey(hit), remaining = waiting.get(key);
      if (remaining && remaining.delete(hit) && !remaining.size) waiting.delete(key);
    }
  }

  function current(block) {
    if (!running || block.removed || generation !== block.rev || page !== route()) return false;
    for (const {anchor, prefix, parent} of block.group) {
      if (anchor.data !== prefix || anchor.parentNode !== parent || !valid(parent) ||
          (state.prefs.remote && (parent.closest('[aria-private], [data-private]') ||
          !parent.checkVisibility({checkOpacity:true,checkVisibilityCSS:true}))) ||
          HNContext.norm(parent.closest('[lang]')?.lang) !== block.hint) return false;
    }
    return true;
  }

  // A draw is shared across occurrences. Resolve the meaning of each use
  // separately so the match and the departure in "partida" keep distinct IDs.
  function activate(keys, attempts = 0) {
    const changed = new Set(), jobs = [];
    for (const key of keys) {
      const occurrences = waiting.get(key);
      if (!occurrences) continue;
      waiting.delete(key);
      for (const hit of occurrences) {
        const {block} = hit;
        if (block.removed) continue;
        if (!hit.remote) {
          hit.result = hit;
        } else {
          hit.allowNewSense = planner.allowNewSense(key);
          const item = HNContext.request(block.text,hit,block.heading);
          if (item) {
            const job = {block,hit,item};
            if (visibleBlocks.has(block)) jobs.push(job);
            else block.deferred.push(job);
            continue;
          }
          hit.result = HNContext.resolve(hit,'',state,true);
        }
        if (hit.result) changed.add(block);
      }
    }
    if (attempts > 1 && !changed.size && jobs.length) {
      const draw = {remaining:jobs.length, attempts:attempts - 1, shown:false};
      for (const job of jobs) job.draw = draw;
    }
    if (attempts) requests.unshift(...jobs);
    else requests.push(...jobs);
    for (const block of changed) if (current(block)) render(block);
    if (attempts > 1 && !jobs.length && !changed.size) refill(attempts - 1);
    if (requests.length) pump();
  }

  function refill(attempts = 3) {
    if (!running || !visible() || !state.prefs.density || !waiting.size) return;
    const here = new Set();
    for (const block of visibleBlocks) {
      if (!current(block)) continue;
      for (const hit of block.hits) {
        const key = HN.studyKey(hit);
        if (waiting.has(key)) here.add(key);
      }
    }
    const next = planner.refill(here.size ? here : waiting.keys());
    if (next) activate([next],attempts);
  }

  // Request the original sentence only once every resolved sense is known.
  // The server receives neither a word list nor the learner's progress.
  function promote(block) {
    if (!state.prefs.remote || !block.hits.some(h=>h.result && state.scores.get(h.result.id) === 100)) return;
    block.spans ??= HNContext.sentenceSpans(block.text,block.hits,block.lang,block.leftEdge,block.rightEdge);
    for (const span of block.spans) {
      if (span.queued) continue;
      const item = HNContext.sentenceRequest(span,state.scores,block.heading);
      if (!item) continue;
      span.queued = true;
      const job = {block,span,item};
      if (visibleBlocks.has(block)) requests.push(job);
      else block.deferred.push(job);
    }
  }

  async function pump() {
    if (!running || sending || !visible() || !requests.length) return;
    // Identical context needs one response even if the page repeats a label.
    // Group only within this batch. No long-lived cache of reading text.
    const batch = [], items = [], positions = new Map();
    while (requests.length && batch.length < 128) {
      if (batch.length && !!batch[0].span !== !!requests[0].span) break;
      const job = requests[0], key = JSON.stringify(job.item);
      if (!positions.has(key) && items.length === (job.span ? 2 : 8)) break;
      requests.shift();
      if (job.block.removed) continue;
      if (!visibleBlocks.has(job.block)) job.block.deferred.push(job);
      else if (current(job.block)) {
        if (!positions.has(key)) {
          positions.set(key,items.length);
          items.push(job.item);
        }
        job.position = positions.get(key);
        batch.push(job);
      }
    }
    if (!batch.length) { schedule(); return; }
    sending = true;
    const rev = generation;
    const {target, remoteRevision:revision} = state.prefs;
    let answers;
    try {
      const reply = await HN.send({ type:'translate', target, revision, items });
      if (rev !== generation) return;
      if (reply.inactive) {
        requests.unshift(...batch);
        active = false;
        refreshActivity();
        return;
      }
      lastError = '';
      answers = reply.translations;
    } catch (err) {
      if (rev !== generation) return;
      lastError = err.message;
    } finally {
      if (rev === generation) sending = false;
    }
    if (rev !== generation || changedPage()) return;
    const changed = new Set();
    for (const {block,hit,span,position,draw} of batch) {
      if (!current(block)) continue;
      if (span) {
        const ko = answers?.[position];
        if (HN.validSentence(target,ko,span.raw)) {
          span.result = {ko,start:span.start,raw:span.raw,lang:span.lang,ids:span.terms.map(t=>t.result.id)};
          changed.add(block);
        }
        continue;
      }
      hit.result = HNContext.resolve(hit, answers?.[position], state, !answers);
      if (hit.result) changed.add(block);
      if (draw) {
        if (hit.result) draw.shown = true;
        if (!--draw.remaining && !draw.shown && answers) refill(draw.attempts);
      }
    }
    for (const block of changed) render(block);
    if (requests.length) pump();
    if (ready.size || scan.length) schedule();
  }


  function stage(text) {
    const parent = text.parentElement;
    if (!parent || owners.has(text) || visited.has(text) || !text.length || text.length > 32768) return;
    if (text.length === 1 && (!state.prefs.remote || !HNContext.script(text.data))) return;
    if (text.length < 16 && !text.data.trim()) return;
    if (!pending.has(parent)) {
      pending.set(parent, new Set());
      (state.prefs.remote ? onScreen : near).observe(parent);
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
    if (scheduleId !== null || !running || document.hidden || (state.prefs.remote && (!visible() || requests.length >= 32))) return;
    scheduleId = requestIdleCallback(work, { timeout: 160 });
  }

  function work(deadline) {
    scheduleId = null;
    if (!running || document.hidden || (state.prefs.remote && !visible())) return;
    const until = performance.now() + Math.min(6, Math.max(2, deadline.timeRemaining()));
    const blocks = [];
    let size = 0, steps = 0;
    for (const node of ready) {
      ready.delete(node);
      const parent = node.parentElement;
      if (!visited.has(node) && !owners.has(node) && node.length <= 32768 && valid(parent)) {
        const parts = passage(node);
        for (const part of parts) {
          visited.add(part);
          ready.delete(part);
        }
        if (state.prefs.remote && (!parent.checkVisibility({checkOpacity:true, checkVisibilityCSS:true}) ||
            parent.closest('[aria-private], [data-private]'))) continue;
        const hint = HNContext.norm(parent.closest('[lang]')?.lang);
        const text = parts.map(part => part.data).join('');
        const block = HNContext.block(text, hint, state, pageLang);
        blocks.push({ parts, text, hint, ...block });
        size += block.size;
      }
      if (++steps >= 128 || size >= 240 || performance.now() >= until) break;
    }
    if (blocks.length) {
      for (const block of blocks) if (block.hits.length) track(block);
      const picked = planner.pick(blocks,state.scores);
      activate(new Set(Array.from(picked,HN.studyKey)));
    }
    if (requests.length) pump();
    let done = 0;
    while (done < scan.length && steps++ < 450 && performance.now() < until) {
      if (scan[done].next().done) done++;
    }
    if (done) scan.splice(0, done);
    if (scan.length || ready.size) schedule();
  }

  // Patch only the affected passage. Keep the original text nodes and
  // existing interactive spans, including focus, click state and dwell time.
  const retired = new WeakSet();
  function render(block) {
    promote(block);
    const full = new Map();
    for (const span of block.spans || []) {
      if (!span.result || span.terms.some(t=>words.get(t.result.tag)?.original)) continue;
      for (const term of span.terms) full.set(term,null);
      full.set(span.terms[0],span.result);
    }
    const hits = block.hits.map(hit=>full.has(hit) ? full.get(hit) : hit.result).filter(Boolean);
    let taken = 0, i = 0;
    for (const record of block.group) {
      const {offset,original} = record;
      const end = offset + original.length;
      const cut = Math.max(0,Math.min(end,taken) - offset);
      const local = [];
      while (i < hits.length && hits[i].start < end) {
        const hit = hits[i++];
        local.push(hit);
        taken = hit.start + hit.raw.length;
      }
      renderPart(record,local,cut);
    }
  }

  function makeTag(hit) {
    const {id, raw, ko, lang, start} = hit;
    const tag = document.createElement('span');
    const info = {id, raw, ko, lang, start, ids:hit.ids, original:false};
    words.set(tag,info);
    tag.className = info.ids ? 'hnw-word hnw-sentence' : 'hnw-word';
    tag.setAttribute('role','button');
    tag.tabIndex = 0;
    tag.lang = state.prefs.target;
    tag.textContent = ko;
    tag.setAttribute('aria-pressed','false');
    paint(tag,info);
    tag.addEventListener('pointermove',point);
    tag.addEventListener('pointerleave',leave);
    tag.addEventListener('pointerdown',leave);
    tag.addEventListener('click',reveal);
    tag.addEventListener('keydown',key);
    if (canCount(info)) exposure.observe(tag);
    return tag;
  }

  function removeNode(node,parent) {
    owners.delete(node);
    if (words.delete(node)) {
      exposure.unobserve(node);
      inView.delete(node);
      if (node === hover) cancelHover();
    }
    if (node.parentNode === parent) {
      retired.add(node);
      node.remove();
    }
  }

  function renderPart(record,hits,cut) {
    const {anchor,parent,offset,original} = record;
    const prefix = original.slice(cut,hits.length ? hits[0].start - offset : original.length);
    record.cut = cut;
    record.prefix = prefix;
    if (anchor.data !== prefix) anchor.data = prefix;
    const next = [];
    for (let i = 0; i < hits.length; i++) {
      const hit = hits[i], end = hit.start - offset + hit.raw.length;
      if (!hit.tag || !words.has(hit.tag)) hit.tag = makeTag(hit);
      next.push(hit.tag);
      const after = original.slice(end,i + 1 < hits.length ? hits[i+1].start - offset : original.length);
      if (after) {
        if (hit.after?.data !== after) hit.after = document.createTextNode(after);
        next.push(hit.after);
      }
    }
    const keep = new Set(next);
    for (const node of record.siblings) if (!keep.has(node)) removeNode(node,parent);
    record.siblings = next;
    let last = anchor;
    for (const node of next) {
      owners.set(node,record);
      if (last.nextSibling !== node) parent.insertBefore(node,last.nextSibling);
      last = node;
    }
  }

  function paint(tag, info) {
    const learned = info.ids || state.scores.get(info.id) === 100;
    tag.dataset.hnw = info.original ? 'original' : learned ? 'known' : 'new';
    tag.setAttribute('aria-label', info.original
      ? info.raw + ' · Mostrar tradução'
      : info.ko + ' · Mostrar original');
  }

  function discard(record, roots) {
    for (const member of record.group) {
      if (roots && member.anchor.isConnected) roots.add(member.anchor);
      restore(member);
    }
  }

  function restore(record) {
    if (!records.delete(record)) return;
    untrack(record.group.block);
    const { anchor, parent, prefix, original, siblings } = record;
    owners.delete(anchor);
    visited.delete(anchor);
    if (original !== prefix && anchor.data === prefix) anchor.data = original;
    for (const part of siblings) removeNode(part,parent);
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
        !info || info.ids || info.original || state.scores.get(info.id) === 100 || !visible()) return;
    cancelHover();
    hover = tag;
    dwellId = setTimeout(() => {
      if (hover !== tag || !tag.isConnected || !tag.matches(':hover') || !visible() ||
          info.original || state.scores.get(info.id) === 100 || !window.getSelection()?.isCollapsed) return;
      credited.add(info.id);
      const rev = generation;
      saveScore([info.id], 'learn').then(saved => {
        if (saved && rev === generation && !changedPage()) refill();
      });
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
      tag.lang = state.prefs.target;
      if (canCount(info)) exposure.observe(tag);
    }
    tag.setAttribute('aria-pressed', String(info.original));
    tag.textContent = info.original ? info.raw : info.ko;
    paint(tag, info);
    if (!info.original && !info.ids) {
      const block = owners.get(tag)?.group.block;
      if (block?.spans?.some(s=>s.result) && current(block)) render(block);
    }
  }

  function canCount(info) {
    return state.prefs.encounters && !info.ids && !info.original && !credited.has(info.id) && state.scores.get(info.id) !== 100;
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
          return false;
        }
      }
      return true;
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
      if (!parent.isConnected && pending.delete(parent)) { near.unobserve(parent); onScreen.unobserve(parent); }
      yield;
    } while (walker.nextNode());
  }

  // A framework can add the rest of a label later. Release just the passage
  // at the insertion edge so the next idle slice sees its original text.
  function revisitEdge(parent, node, side, edge, roots) {
    for (let step = 0; step < 12; step++) {
      if (!node) {
        if (!formatting.has(parent?.tagName) || parent.matches(skip)) return;
        node = parent[side];
        parent = parent.parentElement;
        continue;
      }
      const record = owners.get(node);
      if (record) {
        discard(record, roots);
        return;
      }
      if (node.nodeType === Node.COMMENT_NODE) node = node[side];
      else if (formatting.has(node.tagName) && !node.matches(skip) && node[edge]) node = node[edge];
      else return;
    }
  }

  const changes = new MutationObserver(mutations => {
    if (!running || changedPage()) return;
    const roots = new Set();
    let removed = false, moved = false;
    for (const mutation of mutations) {
      const target = mutation.target;
      if (mutation.type === 'attributes' && mutation.attributeName === 'lang' && !owners.has(target) &&
          (target === document.documentElement || valid(target))) {
        start();
        return;
      }
      if (targetPage) continue;
      if (mutation.type === 'characterData') {
        const record = owners.get(target);
        if (record && (record.anchor !== target || target.data === record.prefix)) continue;
        if (record) discard(record, roots);
        visited.delete(target);
        roots.add(target);
      } else if (mutation.type === 'attributes') {
        if (owners.has(target)) continue;
        for (const record of records) {
          if (target.contains(record.anchor)) {
            discard(record, roots);
          }
        }
        if (valid(target)) roots.add(target);
      } else {
        if (owners.has(target)) continue;
        for (const node of mutation.removedNodes) {
          if (retired.delete(node)) continue;
          const record = owners.get(node);
          if (record) discard(record, roots);
          else if (node.nodeType === Node.ELEMENT_NODE) {
            removed = true;
            if (node.isConnected) moved = true;
            else scan.push(release(node));
          } else if (node.nodeType === Node.TEXT_NODE) {
            ready.delete(node);
            pending.get(target)?.delete(node);
          }
        }
        let appended = false;
        for (const node of mutation.addedNodes) {
          if (owners.has(node) || !node.isConnected) continue;
          roots.add(node);
          if (node.nodeType === Node.TEXT_NODE || (formatting.has(node.tagName) && !node.matches(skip))) appended = true;
        }
        if (appended) {
          revisitEdge(target, mutation.previousSibling, 'previousSibling', 'lastChild', roots);
          revisitEdge(target, mutation.nextSibling, 'nextSibling', 'firstChild', roots);
        }
      }
    }
    // One sweep per mutation batch, even if a framework replaced many nodes.
    if (removed) for (const item of records) {
      if (!item.anchor.isConnected || item.anchor.parentNode !== item.parent || (moved && !valid(item.parent))) discard(item, roots);
    }
    for (const root of roots) scan.push(walk(root));
    if (scan.length) schedule();
  });

  function stop() {
    running = false;
    changes.disconnect();
    near.disconnect();
    onScreen.disconnect();
    viewport.disconnect();
    generation++;
    requests.length = 0;
    titles = new WeakMap();
    sending = false;
    lastError = '';
    targetPage = false;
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
    for (const record of records) restore(record);
    waiting.clear();
    byParent.clear();
    visibleBlocks.clear();
  }

  async function start() {
    stop();
    if (!state?.prefs.enabled || state.prefs.paused.includes(host) || !document.body) return;
    pageLang = demo ? (location.search === '?en' ? 'en' : 'pt') :
      HNContext.norm(document.documentElement.lang || document.querySelector('meta[http-equiv="content-language" i], meta[property="og:locale"]')?.content);
    const rev = generation;
    if (state.prefs.remote && (!pageLang || pageLang === 'und')) {
      const sample = document.querySelector('article p, main p, p');
      if (sample && valid(sample) && sample.checkVisibility({checkOpacity:true,checkVisibilityCSS:true})) {
        const text = sample.textContent.slice(0,900);
        pageLang = HNContext.script(text);
        if (!pageLang && text.length >= 40) {
          try {
            const guess = await chrome.i18n.detectLanguage(text);
            if (rev !== generation) return;
            const first = guess.languages[0];
            const code = HNContext.norm(first?.language);
            if (first?.percentage >= 75 && HN.isLang(code)) pageLang = code;
          } catch { /* Local word cues still work without a declared language. */ }
        }
      }
    }
    if (rev !== generation) return;
    targetPage = pageLang === state.prefs.target || state.prefs.source === state.prefs.target;
    running = true;
    let random = seed;
    planner = new HN.Planner(state.prefs.density, () => {
      random = (Math.imul(1664525, random) + 1013904223) >>> 0;
      return random / 4294967296;
    });
    changes.observe(document.documentElement, {
      childList: true, subtree: true, characterData: true, attributes: true,
      attributeFilter: ['lang', 'translate', 'hidden', 'inert', 'aria-hidden', 'contenteditable',
        'role', 'aria-live', 'onclick', 'tabindex', 'data-hangul-skip', 'data-private', 'aria-private']
    });
    if (!targetPage) scan.push(walk(document.body));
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
    if (!document.hidden && requests.length) pump();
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

  function rebuildIndex() {
    const index = HN.dictionary(state.custom,state.prefs.target);
    state.index = index;
    state.studied = new Map();
    for (const id of state.scores.keys()) remember(id);
  }
  function remember(id) {
    const entry = HN.aiEntry(id);
    if (!entry || entry.target !== state.prefs.target) return;
    const key = entry.lang + ':' + entry.word;
    if (!state.studied.has(key)) state.studied.set(key,new Set());
    if (state.scores.get(id)) state.studied.get(key).add(id);
    else state.studied.get(key).delete(id);
  }

  function update(changes, area) {
    if (area !== 'local' || !state) return;
    let rebuild = false;
    const updated = new Set();
    if (changes.settings) {
      const before = state.prefs, after = HN.settings(changes.settings.newValue);
      rebuild = before.enabled !== after.enabled || before.density !== after.density ||
        before.source !== after.source || before.target !== after.target ||
        before.remote !== after.remote || before.remoteRevision !== after.remoteRevision ||
        before.encounters !== after.encounters ||
        before.paused.includes(host) !== after.paused.includes(host);
      state.prefs = after;
      if (before.target !== after.target) rebuildIndex();
    }
    if (changes.custom) {
      state.custom = changes.custom.newValue || [];
      rebuildIndex();
      rebuild = true;
    }
    for (const [key, value] of Object.entries(changes)) {
      if (!key.startsWith('score:')) continue;
      const id = key.slice(6), score = HN.score(value.newValue);
      if (score) state.scores.set(id, score);
      else state.scores.delete(id);
      remember(id);
      if (value.oldValue === 100 && score < 100) rebuild = true;
      updated.add(id);
    }
    if (rebuild) { start(); return; }
    if (!running || !updated.size) return;
    const learned = new Set(), keys = new Set();
    for (const [tag, info] of words) if (updated.has(info.id)) {
      paint(tag, info);
      if (state.scores.get(info.id) === 100) learned.add(owners.get(tag).group.block);
    }
    // Also cover a word learned via the popup, a backup or another tab.
    for (const id of updated) {
      if (!state.scores.has(id) || (!state.prefs.density && state.scores.get(id) !== 100)) continue;
      const ai = HN.aiEntry(id);
      if (ai && ai.target !== state.prefs.target) continue;
      const key = ai ? (state.prefs.target === 'ko' && state.index[ai.lang]?.get(ai.word)?.id) ||
        '?' + ai.lang + ':' + ai.word : id;
      if (waiting.has(key)) {
        planner.used.add(key);
        keys.add(key);
      }
    }
    for (const block of learned) if (current(block)) promote(block);
    activate(keys);
  }

  // When some words have already changed, native Selection offsets refer to
  // the generated fragments. Recover the offsets in the original passage.
  function boundary(node, offset) {
    if (node.nodeType !== Node.TEXT_NODE) return;
    const tag = node.parentElement, info = words.get(tag);
    if (info && !info.original) return;
    const parent = info ? tag.parentElement : tag;
    if (!valid(parent)) return;
    const record = owners.get(info ? tag : node);
    if (!record) return { parent, offset };
    let start;
    if (info) start = info.start;
    else if (record.anchor === node) start = record.offset + record.cut;
    else {
      const previous = words.get(node.previousSibling);
      if (!previous) return;
      start = previous.start + previous.raw.length;
    }
    return { parent, group: record.group, offset: start + offset };
  }

  function selectedWord() {
    const selection = window.getSelection();
    if (!running || targetPage || !selection || selection.isCollapsed || selection.rangeCount !== 1) return;
    const range = selection.getRangeAt(0);
    const start = boundary(range.startContainer, range.startOffset);
    const end = boundary(range.endContainer, range.endOffset);
    if (!start || !end || start.group !== end.group) return;
    let text;
    if (start.group) {
      text = [...start.group].map(record => record.original).join('');
    } else {
      const parts = passage(range.startContainer);
      if (!parts.includes(range.endContainer)) return;
      text = '';
      for (const part of parts) {
        if (part === range.startContainer) start.offset += text.length;
        if (part === range.endContainer) end.offset += text.length;
        text += part.data;
      }
    }
    if (end.offset <= start.offset || end.offset - start.offset > 66 ||
        text.slice(start.offset, end.offset) !== range.toString()) return;
    const hint = start.parent.closest('[lang]')?.lang?.toLowerCase().split(/[-_]/)[0];
    if (hint === state.prefs.target) return;
    if (start.group) {
      for (const record of start.group) for (const node of record.siblings) {
        const shown = words.get(node);
        if (shown?.original && !shown.ids && shown.start <= start.offset && end.offset <= shown.start + shown.raw.length) {
          return { word:shown.raw, ko:shown.ko, id:shown.id, lang:shown.lang,
            known:state.scores.get(shown.id) === 100 };
        }
      }
    }
    const from = Math.max(0, start.offset - 256);
    if (state.prefs.remote || state.prefs.target !== 'ko' || !['auto','pt','en'].includes(state.prefs.source)) {
      const block = HNContext.block(text.slice(from,end.offset+256),hint,state,pageLang);
      if (!block.lang) return;
      const hit = block.hits.find(h=>h.start <= start.offset-from && end.offset-from <= h.start+h.raw.length);
      if (hit && !hit.remote) return {word:hit.raw,lang:hit.lang,id:hit.id,ko:hit.ko,known:state.scores.get(hit.id)===100};
      // An unknown sense must not mark a different dictionary entry as learned.
      const word = hit?.raw || range.toString().trim();
      const lang = hit?.lang || block.lang;
      return /^[\p{L}\p{M}]+(?:[ ’'-][\p{L}\p{M}]+){0,5}$/u.test(word) ? {word,lang} : null;
    }
    const item = HN.selection(text.slice(from, end.offset + 256), start.offset - from, end.offset - from,
      hint, state.prefs.source, state.index);
    return item && { ...item, known: state.scores.get(item.id) === 100 };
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
      if (info.ids) for (const id of info.ids) known.add(id);
      else (state?.scores.get(info.id) === 100 ? known : found).add(info.id);
    }
    reply({ host, running, targetPage, lastError, fresh: found.size, known: known.size });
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
