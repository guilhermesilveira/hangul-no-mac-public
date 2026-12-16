'use strict';
(() => {
  const el = id => document.getElementById(id);
  const en = location.search === '?en';
  el('pt-story').hidden = en;
  el('en-story').hidden = !en;
  el(en ? 'en' : 'pt').setAttribute('aria-current', 'page');
  if (en) el('title').textContent = 'A morning in Seoul';
  let original = false;
  const article = document.querySelector('article');
  const value = n => { el('value').value = n + '%'; };
  el('density').oninput = e => value(e.target.value);
  el('density').onchange = e => HN.send({ type: 'settings', patch: { density: +e.target.value } });
  el('toggle').onclick = () => {
    original = !original;
    article.setAttribute('translate', original ? 'no' : 'yes');
    el('toggle').textContent = original ? 'Mostrar tradução' : 'Ver texto original';
  };
  async function refresh() {
    const data = await chrome.storage.local.get(null);
    const prefs = HN.settings(data.settings);
    el('density').value = prefs.density;
    value(prefs.density);
    const mismatch = prefs.source !== 'auto' && prefs.source !== (en ? 'en' : 'pt');
    const paused = !prefs.enabled || (prefs.density === 0 && !Object.values(data).includes(100));
    el('warning').hidden = !paused && !mismatch;
    el('warning').textContent = !prefs.enabled ? 'Ative a extensão nos ajustes para praticar.' :
      mismatch ? 'Escolha o idioma da leitura nos ajustes ou use a detecção automática.' : 'Aumente o percentual para ver palavras novas.';
    const total = Object.entries(data).filter(([k,v]) => k.startsWith('score:') && v === 100 && HN.scoreTarget(k.slice(6)) === prefs.target).length;
    el('progress').textContent = 'Esta leitura também conta. ' + (total === 1 ? '1 palavra aprendida.' : total + ' palavras aprendidas.');
  }
  chrome.storage.onChanged.addListener(refresh);
  refresh();
})();
