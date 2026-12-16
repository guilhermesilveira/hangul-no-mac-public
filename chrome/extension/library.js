'use strict';
const $ = id => document.getElementById(id);
const pageSize = 30;
let model, view = null, page = 0, flash, revision = 0, translation = 0;
const collator = new Intl.Collator('pt-BR');
const fold = value => value.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();
const amount = (n, one, many) => n + ' ' + (n === 1 ? one : many);
const make = (tag, text, cls) => {
  const element = document.createElement(tag);
  if (text) element.textContent = text;
  if (cls) element.className = cls;
  return element;
};

function notify(message) {
  clearTimeout(flash);
  $('feedback').textContent = message;
  $('feedback').hidden = false;
  flash = setTimeout(() => { $('feedback').hidden = true; }, 3000);
}

function selectView(name) {
  view = name;
  page = 0;
  $('query').value = '';
  showWords();
}

async function change(message) {
  try {
    await HN.send(message);
    await load();
  } catch (e) {
    notify(e.message);
  }
}

function row(entry) {
  const n = model.scores.get(entry.id) || 0;
  const li = make('li');
  const ko = make('span', entry.ko, 'korean');
  ko.lang = 'ko';
  const first = entry.pt[0] || entry.en[0];
  const source = make('div', first, 'source');
  source.lang = entry.pt.length ? 'pt' : 'en';
  if (entry.pt.length && entry.en.length && entry.en[0] !== entry.pt[0]) {
    const en = make('small', entry.en[0]);
    en.lang = 'en';
    source.append(en);
  } else if (entry.personal) source.append(make('small', entry.pt.length ? 'Português' : 'Inglês'));
  if (entry.example) source.append(make('small', '“' + entry.example + '”', 'example'));
  const progress = make('div', '', 'progress');
  if (n === 100) progress.append(make('span', 'Aprendida', 'badge'));
  else if (n > 0) {
    progress.textContent = n + '%';
    const bar = make('span'), fill = make('i');
    fill.style.width = n + '%';
    bar.append(fill);
    progress.append(bar);
  } else progress.append(make('small', 'Nova', 'muted'));
  const actions = make('div', '', 'actions');
  const action = make('button', n === 100 ? 'Voltar a estudar' : 'Já sei');
  action.setAttribute('aria-label', action.textContent + ' · ' + first);
  action.onclick = async () => {
    await change({ type: 'score', ids: [entry.id], action: n === 100 ? 'review' : 'learn' });
  };
  actions.append(action);
  if (entry.personal) {
    const remove = make('button', '×', 'remove');
    remove.title = 'Excluir tradução pessoal';
    remove.setAttribute('aria-label', 'Excluir tradução de ' + first);
    remove.onclick = () => {
      if (confirm('Excluir a tradução pessoal de “' + first + '” e os pontos dela?')) change({ type: 'remove', id: entry.id });
    };
    actions.append(remove);
  }
  li.append(ko, source, progress, actions);
  return li;
}

function showWords() {
  const query = fold($('query').value.trim());
  const filters = { progress: n => n > 0 && n < 100, learned: n => n === 100,
    added: (_n, item) => item.personal, all: () => true };
  for (const button of document.querySelectorAll('[data-view]')) {
    button.setAttribute('aria-pressed', String(button.dataset.view === view));
  }
  const list = [...model.index.entries.values()].filter(item => {
    if (!filters[view](model.scores.get(item.id) || 0, item)) return false;
    return !query || [item.ko, ...item.pt, ...item.en, item.example || ''].some(form => fold(form).includes(query));
  });
  const rank = item => {
    if (!query) return 0;
    if ([item.ko, ...item.pt, ...item.en].some(value => fold(value) === query)) return 0;
    if (item.example && fold(item.example).includes(query)) return item.example.split(' ').length <= 2 ? 1 : 2;
    return 3;
  };
  list.sort((a, b) => rank(a) - rank(b) ||
    (view === 'progress' && model.scores.get(b.id) - model.scores.get(a.id)) ||
    collator.compare(a.pt[0] || a.en[0], b.pt[0] || b.en[0]));
  page = Math.min(page, Math.max(0, Math.ceil(list.length / pageSize) - 1));
  const start = page * pageSize;
  const shown = list.slice(start, start + pageSize);
  $('items').replaceChildren(...shown.map(row));
  $('columns').hidden = !list.length;
  $('empty').hidden = !!list.length;
  $('prev').disabled = !page;
  $('next').disabled = start + shown.length >= list.length;
  $('prev').parentElement.hidden = list.length <= pageSize;
  $('count').textContent = list.length ? (list.length > pageSize ? (start + 1) + '–' + (start + shown.length) + ' de ' : '') +
    amount(list.length, 'termo', 'termos') : '';
  if (!list.length) {
    const descriptions = {
      progress: ['Comece com uma leitura', 'As palavras que permanecerem 2 segundos na tela aparecem aqui com o progresso de cada uma.', 'Testar leitura'],
      learned: ['Sua primeira palavra', 'Deixe o mouse sobre uma palavra em coreano por meio segundo ou marque “Já sei” no dicionário.', 'Explorar dicionário'],
      added: ['Traga seu próprio vocabulário', 'Selecione uma palavra ou expressão na página e abra a extensão, ou adicione a tradução aqui.', 'Adicionar ao vocabulário']
    };
    const [title, help, label] = query ? ['Nenhuma palavra encontrada', 'Tente outra grafia ou uma das formas em coreano.', 'Limpar busca'] : descriptions[view];
    $('empty-title').textContent = title;
    $('empty-text').textContent = help;
    $('empty-action').textContent = label;
    $('empty-action').onclick = () => {
      if (query) selectView(view);
      else if (view === 'progress') location.href = 'demo.html';
      else if (view === 'added') openAdd();
      else selectView('all');
    };
  }
}

function display() {
  if (!model) return;
  const settings = location.hash === '#ajustes';
  $('settings').hidden = !settings;
  $('library').hidden = settings;
  $('nav').href = settings ? '#palavras' : '#ajustes';
  $('nav').textContent = settings ? 'Minhas palavras' : 'Ajustes';
  if (!settings) {
    const scores = [...model.scores.values()];
    const learned = scores.filter(n => n === 100).length;
    const learning = scores.length - learned;
    $('summary').textContent = amount(learned, 'aprendida', 'aprendidas') + ' · ' + learning + ' em estudo';
    if (!view) view = learning ? 'progress' : learned ? 'learned' : 'all';
    showWords();
    return;
  }
  const prefs = model.prefs;
  $('enabled').checked = prefs.enabled;
  for (const key of ['density', 'source', 'encounters']) $(key).value = prefs[key];
  const hosts = prefs.paused.map(host => {
    const item = make('div', '', 'pref');
    const resume = make('button', 'Retomar', 'link');
    resume.onclick = () => change({ type: 'site', host, pause: false });
    item.append(make('p', host), resume);
    return item;
  });
  if (!hosts.length) hosts.push(make('p', 'Nenhum site pausado. Use “Pausar aqui” no ícone da extensão para adicionar um.', 'pref muted'));
  $('sites').replaceChildren(...hosts);
}

async function load() {
  const current = ++revision;
  const data = await chrome.storage.local.get(null);
  if (current !== revision) return;
  model = HN.read(data);
  display();
}

const help = 'O Chrome pode baixar um pacote de idiomas. A tradução usa o texto do campo Original no aparelho.';
function stopSuggestion() {
  translation++;
  $('suggest').disabled = false;
  $('support').textContent = 'Translator' in self ? help : 'O tradutor do Chrome não está disponível. Você pode digitar em coreano.';
}
function openAdd() {
  $('add').reset();
  $('add-error').hidden = true;
  $('suggest').hidden = !('Translator' in self);
  stopSuggestion();
  $('dialog').showModal();
  $('word').focus();
}

async function suggest() {
  const value = $('word').value.trim();
  const lang = $('language').value;
  if (!HN.personal(lang, value, '예')) {
    $('support').textContent = 'Use de uma a seis palavras em português ou inglês, sem pontuação.';
    $('word').focus();
    return;
  }
  const id = ++translation;
  $('suggest').disabled = true;
  const status = text => { if (translation === id) $('support').textContent = text; };
  let translator;
  try {
    const item = model.index[lang].get(HN.termKey(value));
    if (item && !$('ko').value.trim()) {
      $('ko').value = item.ko;
      status('Tradução do dicionário. Clique de novo para consultar o Chrome sobre a expressão inteira.');
      return;
    }
    status('Preparando o tradutor do Chrome…');
    const pair = { sourceLanguage: lang, targetLanguage: 'ko' };
    if (await Translator.availability(pair) === 'unavailable') throw new Error();
    if (translation !== id) return;
    translator = await Translator.create({ ...pair, monitor(monitor) {
      monitor.addEventListener('downloadprogress', e => status('Baixando idioma · ' + Math.round(e.loaded * 100) + '%'));
    } });
    if (translation !== id) return;
    const ko = await translator.translate(value);
    const checked = HN.personal(lang, value, ko);
    if (!checked) throw new Error();
    if (translation === id) $('ko').value = checked.ko;
    status('Sugestão do Chrome. Confira o sentido antes de salvar.');
  } catch {
    status('O Chrome não conseguiu sugerir uma tradução. Digite em coreano ou tente novamente.');
  } finally {
    translator?.destroy();
    if (translation === id) $('suggest').disabled = false;
  }
}

$('new').onclick = openAdd;
$('cancel').onclick = () => $('dialog').close();
$('dialog').onclose = stopSuggestion;
$('suggest').onclick = suggest;
for (const key of ['word', 'language', 'ko']) $(key).oninput = stopSuggestion;
$('add').onsubmit = async event => {
  event.preventDefault();
  const item = HN.personal($('language').value, $('word').value, $('ko').value);
  try {
    if (!item) throw new Error('Use de uma a seis palavras sem pontuação e uma tradução curta em hangul.');
    await HN.send({ type: 'add', item, learned: $('learned').checked });
    $('dialog').close();
    await load();
    selectView('added');
    notify('Tradução salva neste navegador.');
  } catch (error) {
    $('add-error').textContent = error.message;
    $('add-error').hidden = false;
  }
};

for (const button of document.querySelectorAll('[data-view]')) button.onclick = () => selectView(button.dataset.view);
$('query').oninput = () => { page = 0; showWords(); };
function turn(delta) {
  page += delta;
  showWords();
  window.scrollTo(0, 0);
}
$('prev').onclick = () => turn(-1);
$('next').onclick = () => turn(1);
for (const key of ['density', 'encounters', 'enabled', 'source']) {
  $(key).onchange = event => {
    const el = event.target;
    const v = key === 'enabled' ? el.checked : key === 'source' ? el.value : Math.round(Number(el.value));
    change({ type: 'settings', patch: { [key]: v } });
  };
}
$('reset').onclick = async () => {
  if (confirm('Zerar a pontuação de todas as palavras, inclusive as aprendidas?')) {
    await change({ type: 'reset' });
    view = null;
  }
};
$('export').onclick = () => {
  const payload = { format: 'hangul-web-1', words: [...model.scores], custom: model.custom };
  const url = URL.createObjectURL(new Blob([JSON.stringify(payload)], { type: 'application/json' }));
  const link = make('a');
  link.href = url;
  link.download = 'hangul-vocabulario.json';
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 2000);
};
$('import').onclick = () => $('file').click();
$('file').onchange = async () => {
  const file = $('file').files[0];
  if (!file) return;
  try {
    if (file.size > 12 * 1024 * 1024) throw new Error('O arquivo ultrapassa 12 MB.');
    const payload = JSON.parse(await file.text());
    await HN.send({ type: 'import', payload });
    await load();
    notify('Progresso importado.');
  } catch (e) {
    notify(e instanceof SyntaxError ? 'Arquivo inválido.' : e.message);
  } finally { $('file').value = ''; }
};
window.addEventListener('hashchange', () => { display(); window.scrollTo(0, 0); });
chrome.storage.onChanged.addListener(load);
load().then(async () => {
  if (location.hash !== '#selecionada') return;
  history.replaceState(null, '', 'library.html');
  const tab = await chrome.tabs.getCurrent();
  const selection = tab?.openerTabId &&
    await chrome.tabs.sendMessage(tab.openerTabId, { type: 'selection' }).catch(() => null);
  openAdd();
  if (!selection) return;
  $('word').value = selection.word;
  $('language').value = selection.lang;
  $('ko').value = selection.ko || '';
  $('ko').focus();
});
