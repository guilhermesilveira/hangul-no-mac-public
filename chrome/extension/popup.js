'use strict';
const $ = id => document.getElementById(id);
let tab, prefs = HN.settings(), host = '', pending;
const number = (n, single, plural) => n + ' ' + (n === 1 ? single : plural);

function showDensity(value) {
  $('amount').value = value + '%';
  $('density').value = value;
  $('density').style.setProperty('--pct', value + '%');
  $('minus').disabled = value === 0;
  $('plus').disabled = value === 100;
  $('ratio').textContent = !value ? 'Só aprendidas' :
    value === 100 ? 'Todas as disponíveis' : value <= 20 ? '≈ 1 a cada ' + Math.round(100 / value) + ' palavras' : value + ' a cada 100 palavras';
}

async function pageStatus() {
  const status = tab?.id && await chrome.tabs.sendMessage(tab.id, { type: 'status' }).catch(() => null);
  host = status?.host || '';
  const paused = prefs.paused.includes(host);
  $('pause').hidden = !host || !prefs.enabled;
  $('pause').textContent = paused ? 'Retomar aqui' : 'Pausar aqui';
  $('host').textContent = host || 'Nesta página';
  $('tab-info').textContent = !prefs.enabled ? 'Leitura pausada em todos os sites.' :
    paused ? 'Leitura pausada neste site.' :
    !status ? 'Abra um site ou recarregue a página após instalar.' :
    status.targetPage ? 'Esta página já está no idioma de estudo.' :
    status.lastError ? status.lastError :
    !prefs.remote && prefs.target !== 'ko' ? 'Conecte um servidor nos Ajustes para traduzir.' :
    status.known + status.fresh === 0 ? 'Sem palavras traduzidas neste trecho.' :
    number(status.fresh, 'nova', 'novas') + ' · ' + number(status.known, 'aprendida', 'aprendidas');
}

async function selectionShortcut() {
  const item = prefs.enabled && tab?.id && await chrome.tabs.sendMessage(tab.id, { type: 'selection' }).catch(() => null);
  $('selection').hidden = !item;
  $('hints').hidden = !!item;
  if (!item) return;
  $('selected-word').textContent = item.word;
  $('selected-ko').textContent = item.ko || '';
  $('selected-lang').textContent = HN.languages[item.lang] || 'Seleção';
  const button = $('save-selection');
  button.textContent = !item.id ? 'Adicionar ao vocabulário' : item.known ? 'Aprendida' :
    /\s/.test(item.word) ? 'Já sei esta expressão' : 'Já sei esta palavra';
  button.disabled = item.known;
  // Do not put the selection in a URL, browser history or temporary storage.
  const edit = () => chrome.tabs.create({ url: chrome.runtime.getURL('library.html#selecionada'), openerTabId: tab.id });
  $('edit-selection').hidden = !item.id;
  $('edit-selection').onclick = edit;
  button.onclick = item.id ? () => save({ type: 'score', ids: [item.id], action: 'learn' }) : edit;
}

async function refresh() {
  const data = await chrome.storage.local.get(null);
  prefs = HN.settings(data.settings);
  $('enabled').checked = prefs.enabled;
  $('state').textContent = prefs.enabled ? 'Ativo' : 'Pausado';
  showDensity(prefs.density);
  $('destination').textContent = HN.languages[prefs.target] + ' · ' +
    (prefs.remote ? 'Servidor ativo' : 'Dicionário local');
  const total = Object.keys(data).filter(k => k.startsWith('score:') && data[k] === 100 &&
    HN.scoreTarget(k.slice(6)) === prefs.target).length;
  $('total').textContent = number(total, 'aprendida', 'aprendidas');
  $('passive').textContent = prefs.encounters
    ? '2 s na tela valem +5% por página. Com ' + prefs.encounters + ' aparições, a palavra fica aprendida.'
    : 'A leitura sem passar o mouse não soma pontos.';
  clearTimeout(pending);
  await Promise.all([pageStatus(), selectionShortcut()]);
  pending = setTimeout(pageStatus, 380);
}

async function save(message) {
  try {
    await HN.send(message);
    $('error').hidden = true;
    await refresh();
  } catch (error) {
    $('error').textContent = error.message;
    $('error').hidden = false;
  }
}

const patch = changes => save({ type: 'settings', patch: changes });
$('enabled').onchange = e => patch({ enabled: e.target.checked });
$('density').oninput = e => showDensity(+e.target.value);
$('density').onchange = e => patch({ density: +e.target.value });
$('minus').onclick = () => patch({ density: +$('density').value - 1 });
$('plus').onclick = () => patch({ density: +$('density').value + 1 });
$('pause').onclick = () => save({ type: 'site', host, pause: !prefs.paused.includes(host) });

chrome.tabs.query({ active: true, currentWindow: true }).then(tabs => {
  tab = tabs[0];
  chrome.storage.onChanged.addListener(refresh);
  refresh();
});
