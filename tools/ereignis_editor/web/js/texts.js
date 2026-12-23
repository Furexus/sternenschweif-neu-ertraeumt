// Reiter „Weggabelungs-Texte“: Bausteine, Abdeckung, Wegarten, Ziele, Vorschau.
import { $t } from './i18n.js';
import { api, toast, confirmBox, modal, shell, History, showWorkspace } from './common.js';
import { el, row, hint, btn, options, selectEl, insertAt, DIM_LABEL, valueLabel, COVERS_LABEL, POOL_ORDER } from './ui.js';
import { store, notify, refreshLabels } from './store.js';
import * as core from './textcore.js';
import { createPreview } from './preview.js';
import { LIB, L, libLeft, libCenter, libInspector } from './lib.js';

const $ = s => document.querySelector(s);
const T = { view: 'pools', pool: 'sky', spec: 0, cell: null, status: 'all', search: '', sel: null, wayType: null, dest: null, key: null, visible: [] };
const hist = new History(() => store.texts, d => { store.texts = d; });
let preview;

// ============================================================ Start & Dateien
export async function initTexts() {
  bindToolbar();
  bindKeys();
  shell.dirty.texts = () => store.textsDirty;
  shell.onShow.texts = () => { render(); preview.refresh(); };
  preview = createPreview($('#tx-preview'), { onPick: pickFromPreview });
  const files = await api('GET', '/api/files?kind=jtx');
  $('#tx-file').replaceChildren(...files.map(f => new Option(f, f)));
  if (files.length) await openTexts(files[0], true);
  store.listeners.add(what => { if (what === 'junctions' && shell.active === 'texts') preview.refresh(); });
}

async function openTexts(name, silent = false) {
  if (!silent && store.textsDirty && !(await confirmBox($t('Ungespeicherte Änderungen'), $t('Die Textdatei hat ungespeicherte Änderungen. Verwerfen?'), $t('Verwerfen')))) {
    $('#tx-file').value = store.textsName; return;
  }
  try {
    const d = await api('GET', '/api/file?name=' + encodeURIComponent(name));
    if (d.format !== 'mireth.junction_texts') throw new Error($t('Keine Weggabelungs-Textdatei.'));
    store.texts = d; store.textsName = name; store.textsDirty = false;
    hist.clear();
    T.sel = null; T.cell = null;
    T.wayType = Object.keys(d.way_types)[0] || null;
    T.dest = Object.keys(d.destinations)[0] || null;
    refreshLabels();
    notify('texts');
    render();
    preview?.refresh();
  } catch (e) { toast(e.message, 'err'); }
}

async function saveTexts() {
  if (!store.texts) return;
  try {
    await api('POST', '/api/file?name=' + encodeURIComponent(store.textsName), store.texts);
    store.textsDirty = false;
    toast($t('Gespeichert: ') + store.textsName, 'ok');
    renderToolbar();
  } catch (e) { toast($t('Speichern fehlgeschlagen: ') + e.message, 'err'); }
}

// ============================================================ Änderungen
const snap = () => hist.snapshot();
let timer = null;
function changed(structural = false) {
  store.textsDirty = true;
  refreshLabels();
  notify('texts');
  if (structural) { render(); preview.refresh(); return; }
  clearTimeout(timer);
  timer = setTimeout(() => { renderToolbar(); renderLeft(); renderCenter(); preview.refresh(); }, 180);
}
function undo(dir) {
  if (!(dir < 0 ? hist.back() : hist.forward())) return;
  store.textsDirty = true;
  refreshLabels();
  render();
  preview.refresh();
}

// ============================================================ Zeichnen
function render() { renderToolbar(); renderLeft(); renderCenter(); renderInspector(); }

function renderToolbar() {
  const t = store.texts;
  $('#tx-state').textContent = t ? $t('{0}{1} von {2} Bausteinen · {3} geprüft', store.textsDirty ? $t('● ungespeichert · ') : '', totalCount(t), t.config.total_target, approvedCount(t)) : '';
  $('#tx-state').classList.toggle('dirty', store.textsDirty);
  document.querySelectorAll('#tx-views button').forEach(b => b.classList.toggle('active', b.dataset.view === T.view));
  $('#tx-undo').disabled = !hist.undo.length;
  $('#tx-redo').disabled = !hist.redo.length;
}
const totalCount = t => Object.values(t.pools).reduce((s, l) => s + l.length, 0)
  + Object.values(t.way_types).reduce((s, w) => s + w.variants.length, 0)
  + Object.values(t.destinations).reduce((s, d) => s + d.variants.length, 0);
const approvedCount = t => Object.values(t.pools).reduce((s, l) => s + l.filter(f => f.status === 'approved').length, 0);

function renderLeft() {
  const box = $('#tx-pools');
  const t = store.texts;
  box.replaceChildren();
  if (!t) return;
  if (libKind()) return libLeft(box, libKind(), libApi());
  if (T.view === 'pools') {
    const pools = [...POOL_ORDER.filter(p => t.config.pools[p]), ...Object.keys(t.config.pools).filter(p => !POOL_ORDER.includes(p))];
    for (const p of pools) {
      const cfg = t.config.pools[p];
      const list = t.pools[p] || [];
      const ok = list.filter(f => f.status === 'approved').length;
      const gaps = core.gapCount(t, p);
      const pct = Math.min(100, 100 * list.length / cfg.target);
      box.append(el('div', { class: 'pool' + (p === T.pool ? ' sel' : ''), onclick: () => { T.pool = p; T.cell = null; T.spec = 0; T.sel = null; render(); } },
        el('div', { class: 'pool-head' }, el('b', {}, cfg.name), el('code', {}, p)),
        el('div', { class: 'bar' }, el('i', { style: `width:${pct}%` }), el('i', { class: 'ok', style: `width:${Math.min(100, 100 * ok / cfg.target)}%` })),
        el('div', { class: 'pool-foot' }, $t('{0}/{1} · {2} geprüft', list.length, cfg.target, ok), gaps ? el('span', { class: 'gap' }, $t('{0} Lücken', gaps)) : el('span', { class: 'nogap' }, $t('Minimum erreicht')))));
    }
  } else {
    const isWays = T.view === 'ways';
    const coll = isWays ? t.way_types : t.destinations;
    for (const [id, x] of Object.entries(coll).sort()) {
      const cur = isWays ? T.wayType : T.dest;
      box.append(el('div', { class: 'pool' + (id === cur ? ' sel' : ''), onclick: () => { if (isWays) T.wayType = id; else T.dest = id; render(); } },
        el('div', { class: 'pool-head' }, el('b', {}, isWays ? x.name : (x.variants[0]?.text || id)), el('code', {}, id)),
        el('div', { class: 'pool-foot' }, $t('{0} Varianten', x.variants.length))));
    }
    box.append(btn(isWays ? $t('+ Wegart') : $t('+ Ziel'), isWays ? newWayType : newDest, 'small'));
  }
}

function renderCenter() {
  const t = store.texts;
  const m = $('#tx-matrix'), bar = $('#tx-listbar'), cards = $('#tx-cards');
  m.replaceChildren(); bar.replaceChildren(); cards.replaceChildren();
  if (!t) return;
  if (libKind()) return libCenter(m, cards, libKind(), libApi());
  if (T.view === 'ways') return renderWayVariants(m, cards);
  if (T.view === 'dests') return renderDestVariants(m, cards);

  // --- Abdeckungsmatrix
  const cov = core.coverage(t, T.pool);
  if (cov.length > 1) m.append(el('div', { class: 'spec-tabs' }, ...cov.map((g, i) => btn(g.axes.map(a => DIM_LABEL[a.dim]).join(' × '), () => { T.spec = i; T.cell = null; renderCenter(); }, i === T.spec ? 'active small' : 'small'))));
  const g = cov[Math.min(T.spec, cov.length - 1)];
  if (g) {
    const table = el('table', { class: 'matrix' });
    const head = el('tr', {}, el('th', {}, g.axes.map(a => DIM_LABEL[a.dim]).join(' \\ ')));
    for (const c of g.cols) head.append(el('th', {}, c == null ? $t('Bausteine') : valueLabel(g.axes[1].dim, c)));
    table.append(head);
    g.rows.forEach((r, ri) => {
      const tr = el('tr', {}, el('th', {}, valueLabel(g.axes[0].dim, r)));
      g.cells[ri].forEach(cell => {
        const key = JSON.stringify(cell.combo);
        const cls = cell.except ? 'c-except' : cell.general >= cell.min ? 'c-ok' : cell.general ? 'c-low' : 'c-empty';
        const td = el('td', { class: `${cls}${T.cell && JSON.stringify(T.cell) === key ? ' c-sel' : ''}`, title: cell.except ? $t('ausgenommen') : $t('{0} allgemeine, {1} spezielle Bausteine (Minimum {2})', cell.general, cell.special, cell.min) },
          cell.except ? '—' : `${cell.general}/${cell.min}`, cell.special ? el('small', {}, ` +${cell.special}`) : '');
        if (!cell.except) td.addEventListener('click', () => { T.cell = T.cell && JSON.stringify(T.cell) === key ? null : cell.combo; T.sel = null; renderCenter(); renderInspector(); });
        tr.append(td);
      });
      table.append(tr);
    });
    m.append(table);
  }

  // --- Liste
  const all = t.pools[T.pool] || [];
  const dc = T.cell ? core.derived(t.config, T.cell) : null;
  const q = T.search.trim().toLowerCase();
  const list = all.filter(f => (!dc || core.partialMatch(f, dc))
    && (T.status === 'all' || (f.status || 'draft') === T.status)
    && (!q || f.text.toLowerCase().includes(q) || f.id.includes(q)));
  T.visible = list.map(f => f.id);
  const search = el('input', { type: 'search', placeholder: $t('Suchen …'), value: T.search });
  search.addEventListener('input', () => { T.search = search.value; clearTimeout(search.t); search.t = setTimeout(() => { renderCenter(); $('#tx-listbar input[type=search]')?.focus(); }, 250); });
  bar.append(
    el('b', {}, T.cell ? $t('Zelle: ') + Object.entries(T.cell).map(([d, v]) => valueLabel(d, v)).join(' · ') : $t('Alle Bausteine in „{0}“', t.config.pools[T.pool].name)),
    T.cell ? btn($t('alle zeigen'), () => { T.cell = null; renderCenter(); }, 'small') : '',
    el('span', { class: 'dim' }, `${list.length} von ${all.length}`),
    selectEl([['all', $t('alle')], ['draft', $t('nur Entwürfe')], ['approved', $t('nur geprüfte')]], T.status, v => { T.status = v; renderCenter(); }),
    search,
    btn($t('+ Baustein'), newFragment, 'primary small', $t('Neuer Baustein (N) – übernimmt die Bedingungen der gewählten Zelle')));
  for (const f of list) {
    const card = el('div', { class: 'card' + (f.id === T.sel ? ' sel' : '') + ((f.status || 'draft') === 'approved' ? ' approved' : '') },
      el('div', { class: 'card-head' }, el('code', {}, f.id), el('span', { class: 'badge ' + (f.status || 'draft') }, f.status === 'approved' ? $t('geprüft') : $t('Entwurf'))),
      el('div', { class: 'card-text' }, highlight(f.text)),
      el('div', { class: 'card-cond' }, condText(f)));
    card.addEventListener('click', () => { T.sel = f.id; renderCenter(); renderInspector(); });
    cards.append(card);
  }
  if (!list.length) cards.append(el('p', { class: 'dim' }, $t('Keine Bausteine. „+ Baustein“ legt einen an.')));
  cards.querySelector('.card.sel')?.scrollIntoView({ block: 'nearest' });
}

function highlight(text) {
  const frag = document.createDocumentFragment();
  let last = 0;
  for (const m of text.matchAll(/\{[^{}]+\}|\[|\]/g)) {
    frag.append(text.slice(last, m.index));
    frag.append(el('span', { class: m[0].length > 1 ? 'ph' : 'opt-br' }, m[0]));
    last = m.index + m[0].length;
  }
  frag.append(text.slice(last));
  return frag;
}

function condText(f) {
  const part = (c, pre) => Object.entries(c || {}).map(([d, vs]) => `${pre}${DIM_LABEL[d] || d}: ${vs.map(v => valueLabel(d, v)).join('/')}`);
  const s = [...part(f.when, ''), ...part(f.unless, $t('nicht '))];
  return s.length ? s.join(' · ') : $t('ohne Bedingung');
}

// ============================================================ Bausteine bearbeiten
const curFrag = () => (store.texts?.pools[T.pool] || []).find(f => f.id === T.sel) || null;

function newId(pool, when) {
  const dims = core.allDims(store.texts.config);
  const tokens = Object.keys(dims).filter(d => when[d]?.length).map(d => when[d][0]);
  const base = [pool, ...tokens].join('.');
  const ids = new Set(Object.values(store.texts.pools).flat().map(f => f.id));
  let n = 1;
  while (ids.has(`${base}.${String(n).padStart(2, '0')}`)) n++;
  return `${base}.${String(n).padStart(2, '0')}`;
}

function newFragment() {
  if (!store.texts) return;
  snap();
  const when = T.cell ? Object.fromEntries(Object.entries(T.cell).map(([d, v]) => [d, [v]])) : {};
  const f = { id: newId(T.pool, when), when, status: 'draft', text: '' };
  if (!Object.keys(when).length) delete f.when;
  (store.texts.pools[T.pool] = store.texts.pools[T.pool] || []).push(f);
  T.sel = f.id;
  changed(true);
  setTimeout(() => $('#tx-inspector textarea')?.focus(), 30);
}

function duplicateFragment() {
  const f = curFrag();
  if (!f) return;
  snap();
  const c = JSON.parse(JSON.stringify(f));
  c.id = newId(T.pool, c.when || {});
  c.status = 'draft';
  const list = store.texts.pools[T.pool];
  list.splice(list.indexOf(f) + 1, 0, c);
  T.sel = c.id;
  changed(true);
}

async function deleteFragment() {
  const f = curFrag();
  if (!f) return;
  snap();
  const list = store.texts.pools[T.pool];
  const i = list.indexOf(f);
  list.splice(i, 1);
  const vis = T.visible.filter(id => id !== f.id);
  T.sel = vis[Math.min(T.visible.indexOf(f.id), vis.length - 1)] || null;
  changed(true);
}

function setStatus(status, next = false) {
  const f = curFrag();
  if (!f) return;
  snap();
  f.status = status;
  if (next) {
    const i = T.visible.indexOf(f.id);
    const cand = T.visible.slice(i + 1).find(id => (store.texts.pools[T.pool].find(x => x.id === id)?.status || 'draft') === 'draft');
    if (cand) T.sel = cand;
  }
  changed(true);
}

function cycle(f, dim, v) {
  snap();
  f.when = f.when || {}; f.unless = f.unless || {};
  const inW = f.when[dim]?.includes(v), inU = f.unless[dim]?.includes(v);
  const drop = (o) => { o[dim] = o[dim].filter(x => x !== v); if (!o[dim].length) delete o[dim]; };
  if (!inW && !inU) (f.when[dim] = f.when[dim] || []).push(v);
  else if (inW) { drop(f.when); (f.unless[dim] = f.unless[dim] || []).push(v); }
  else drop(f.unless);
  if (!Object.keys(f.when).length) delete f.when;
  if (!Object.keys(f.unless).length) delete f.unless;
  changed(true);
}

function conditionChips(f, dims) {
  const all = core.allDims(store.texts.config);
  const box = el('div', { class: 'conds' });
  for (const d of dims) {
    if (!all[d]) continue;
    const chips = el('div', { class: 'chips' });
    for (const v of all[d]) {
      const st = f.when?.[d]?.includes(v) ? 'when' : f.unless?.[d]?.includes(v) ? 'unless' : '';
      chips.append(el('button', { type: 'button', class: 'cchip ' + st, title: $t('{0} – klicken: wenn → nicht → neutral', v), onclick: () => cycle(f, d, v) }, valueLabel(d, v)));
    }
    box.append(el('div', { class: 'cond-row' }, el('span', { class: 'lbl' }, DIM_LABEL[d] || d), chips));
  }
  return box;
}

function placeholderBar(ta, pool, f) {
  const allowed = core.allowedPlaceholders(pool, f, store.texts.config);
  const bar = el('div', { class: 'phbar' });
  if (allowed.keys.length) {
    if (!allowed.keys.includes(T.key)) T.key = allowed.keys.find(k => k !== 'I') || allowed.keys[0];
    const keySel = selectEl(allowed.keys.map(k => [k, `${k} – ${core.KEY_LABEL[k]}`]), T.key, v => { T.key = v; renderInspector(); });
    bar.append(keySel, ...core.WAY_FIELDS.map(fl => btn(core.WAY_FIELD_LABEL[fl], () => insertAt(ta, `{${T.key}.${fl}}`), 'tag', `{${T.key}.${fl}}`)));
  } else if (pool === 'frame') bar.append(el('span', { class: 'dim' }, $t('Erst eine Topologie wählen, dann gibt es Wege-Platzhalter.')));
  for (const x of allowed.extra) bar.append(btn(`{${x}}`, () => insertAt(ta, `{${x}}`), 'tag'));
  bar.append(btn('[ optional ]', () => insertAt(ta, '[', ']'), 'tag', $t('Markierten Text optional machen')),
    btn('{~a|b}', () => insertAt(ta, '{~', '|}'), 'tag', $t('Zufällige Alternative')));
  const comp = options(el('select', { class: 'tagsel' }), [['', $t('Gefährte …')], ...store.vocab.companions.map(c => [c.id, c.name])], '');
  comp.addEventListener('change', () => { if (comp.value) insertAt(ta, `{companion:${comp.value}}`); comp.value = ''; });
  bar.append(comp);
  return bar;
}

function renderInspector() {
  const box = $('#tx-inspector');
  box.replaceChildren();
  const t = store.texts;
  if (!t) return;
  if (libKind()) return libInspector(box, libKind(), libApi());
  if (T.view === 'ways') return renderWayInspector(box);
  if (T.view === 'dests') return renderDestInspector(box);
  const f = curFrag();
  const cfg = t.config.pools[T.pool];
  if (!f) {
    const allowed = core.allowedPlaceholders(T.pool, { when: { topology: t.config.local_dimensions.topology } }, t.config);
    box.append(el('h3', {}, cfg.name), el('p', {}, el('code', {}, T.pool)),
      el('p', {}, $t('Minimum je Kombination: {0} · Ziel: {1}', cfg.min, cfg.target)),
      T.pool === 'frame' ? hint($t('Platzhalter hängen von der Topologie ab (siehe PLATZHALTER.md).')) :
        hint(allowed.keys.length || allowed.extra.length ? $t('Erlaubte Platzhalter: ') + [...allowed.keys.map(k => `{${k}.…}`), ...allowed.extra.map(x => `{${x}}`)].join(' ') : $t('Keine Platzhalter.')),
      el('h4', {}, $t('Tastatur')),
      el('div', { class: 'keys' },
        el('div', {}, el('kbd', {}, 'N'), $t(' neuer Baustein (übernimmt die Zelle)')),
        el('div', {}, el('kbd', {}, 'G'), $t(' geprüft, weiter zum nächsten Entwurf')),
        el('div', {}, el('kbd', {}, 'E'), $t(' zurück auf Entwurf')),
        el('div', {}, el('kbd', {}, '↑'), el('kbd', {}, '↓'), $t(' vorheriger/nächster Baustein')),
        el('div', {}, el('kbd', {}, $t('Entf')), $t(' löschen · '), el('kbd', {}, $t('Strg+Z')), $t(' rückgängig · '), el('kbd', {}, $t('Strg+S')), ' speichern')));
    return;
  }
  const approved = f.status === 'approved';
  box.append(el('div', { class: $t('inshead t-text') },
    el('div', {}, el('code', {}, f.id)),
    el('div', {}, btn(approved ? $t('✓ geprüft') : $t('Entwurf'), () => setStatus(approved ? 'draft' : 'approved'), approved ? 'small ok' : 'small'),
      btn($t('Duplizieren'), duplicateFragment, 'small'), btn($t('Löschen'), deleteFragment, 'small danger'))));

  const ta = el('textarea', { rows: 5 });
  ta.value = f.text;
  const sample = el('div', { class: 'sample' });
  const issuesBox = el('div', { class: 'issues' });
  const updateLive = () => {
    const allowed = core.allowedPlaceholders(T.pool, f, t.config);
    sample.textContent = f.text ? core.smooth(core.render(f.text, core.sampleValues(allowed.keys))) : '';
    issuesBox.replaceChildren(...core.checkFragment(T.pool, f, t).map(([lvl, msg]) => el('div', { class: lvl }, msg)));
  };
  ta.addEventListener('focus', snap);
  ta.addEventListener('input', () => { f.text = ta.value; updateLive(); changed(false); });
  box.append(ta, placeholderBar(ta, T.pool, f), el('div', { class: 'lbl2' }, $t('Beispiel mit Musterwerten')), sample, issuesBox);
  updateLive();

  box.append(el('h4', {}, $t('Bedingungen')), hint($t('Klick: wenn (grün) → nicht (rot) → neutral. Mehrere Werte einer Achse = einer davon genügt.')));
  const dims = [...core.GLOBAL_DIMS, ...(core.POOL_LOCAL_DIMS[T.pool] || [])];
  for (const d of Object.keys({ ...f.when, ...f.unless })) if (!dims.includes(d)) dims.push(d);
  box.append(conditionChips(f, dims));

  if (core.ATMOSPHERE_POOLS.includes(T.pool)) {
    const cov = el('div', { class: 'chips' });
    for (const [c, label] of Object.entries(COVERS_LABEL)) {
      const on = f.covers?.includes(c);
      cov.append(el('button', { type: 'button', class: 'cchip ' + (on ? 'when' : ''), onclick: () => {
        snap();
        f.covers = on ? f.covers.filter(x => x !== c) : [...(f.covers || []), c];
        if (!f.covers.length) delete f.covers;
        changed(true);
      } }, label));
    }
    box.append(el('h4', {}, $t('Motive (covers)')), hint($t('Zwei Stimmungssätze mit demselben Motiv kommen nie zusammen vor.')), cov);
  }
  const w = el('input', { type: 'number', step: 0.1, min: 0, value: f.weight ?? 1 });
  w.classList.add('narrow');
  w.addEventListener('focus', snap);
  w.addEventListener('input', () => { const v = parseFloat(w.value); if (!isNaN(v) && v !== 1) f.weight = v; else delete f.weight; changed(false); });
  box.append(row($t('Gewicht'), w, el('span', { class: 'dim' }, $t('1 = normal, 2 = doppelt so häufig'))));
}

// ============================================================ Wegarten & Ziele
function variantConds(v) {
  return conditionChips(v, ['season', 'time_of_day', 'weather', 'snow_cover', 'biome_group']);
}

function decline(adj, noun, g, suffix) {
  const words = adj.trim() ? adj.trim().split(/\s+/) : [];
  const last = words.pop();
  const a = end => !last ? '' : [...words, last.endsWith('e') && end.startsWith('e') ? last + end.slice(1) : last + end].join(' ') + ' ';
  const tail = suffix.trim() ? ' ' + suffix.trim() : '';
  const f = s => s.replace(/\s+/g, ' ').trim();
  return {
    indef: f(`${g === 'f' ? 'eine' : 'ein'} ${a(g === 'm' ? 'er' : g === 'f' ? 'e' : 'es')}${noun}${tail}`),
    def: f(`${{ m: 'der', f: 'die', n: 'das' }[g]} ${a('e')}${noun}${tail}`),
    acc: f(`${{ m: 'den', f: 'die', n: 'das' }[g]} ${a(g === 'm' ? 'en' : 'e')}${noun}${tail}`),
    dat: f(`${{ m: 'dem', f: 'der', n: 'dem' }[g]} ${a('en')}${noun}${tail}`),
  };
}

function renderWayVariants(top, cards) {
  const wt = store.texts.way_types[T.wayType];
  if (!wt) { top.append(el('p', { class: 'dim' }, $t('Keine Wegart gewählt.'))); return; }
  // Formen-Helfer
  const adj = el('input', { type: 'text', placeholder: $t('Adjektiv(e), z. B. „tief eingeschnitten“') });
  const noun = el('input', { type: 'text', value: wt.name });
  const suffix = el('input', { type: 'text', placeholder: $t('Zusatz, z. B. „am Hang“') });
  const gender = options(el('select'), [['m', $t('männlich')], ['f', $t('weiblich')], ['n', $t('sächlich')]], wt.gender);
  const out = el('div', { class: 'forms-preview' });
  const upd = () => { const r = decline(adj.value, noun.value, gender.value, suffix.value); out.textContent = `${r.indef} / ${r.def} / ${r.acc} / ${r.dat}`; };
  [adj, noun, suffix].forEach(i => i.addEventListener('input', upd));
  gender.addEventListener('change', upd);
  upd();
  top.append(el('div', { class: 'group helper' }, el('b', {}, $t('Neue Variante aus Adjektiv')),
    el('div', { class: 'term' }, adj, noun, gender, suffix), out,
    btn($t('Variante hinzufügen'), () => {
      snap();
      const r = decline(adj.value, noun.value, gender.value, suffix.value);
      if (gender.value !== wt.gender) r.gender = gender.value;
      wt.variants.push(r);
      changed(true);
    }, 'primary small'),
    hint($t('Die Formen sind ein Vorschlag – unten lassen sie sich frei korrigieren.'))));
  wt.variants.forEach((v, i) => {
    const inputs = ['indef', 'def', 'acc', 'dat'].map(k => {
      const inp = el('input', { type: 'text', value: v[k] || '' });
      inp.addEventListener('focus', snap);
      inp.addEventListener('input', () => { v[k] = inp.value; changed(false); });
      return row({ indef: $t('ein … (Nom.)'), def: $t('der … (Nom.)'), acc: $t('den … (Akk.)'), dat: $t('dem … (Dat.)') }[k], inp);
    });
    const g = selectEl([['', $t('wie Wegart')], ['m', $t('männlich')], ['f', $t('weiblich')], ['n', $t('sächlich')]], v.gender || '', val => { snap(); if (val) v.gender = val; else delete v.gender; changed(true); });
    cards.append(el('div', { class: 'card open' },
      el('div', { class: 'card-head' }, el('b', {}, $t('Variante {0}', i + 1)), el('code', {}, `way_type.${T.wayType}.${String(i + 1).padStart(2, '0')}`),
        btn('✕', () => { snap(); wt.variants.splice(i, 1); changed(true); }, 'mini')),
      ...inputs, row($t('Genus (Relativ)'), g), el('div', { class: 'lbl2' }, $t('Bedingungen')), variantConds(v)));
  });
}

function renderDestVariants(top, cards) {
  const d = store.texts.destinations[T.dest];
  if (!d) { top.append(el('p', { class: 'dim' }, $t('Kein Ziel gewählt.'))); return; }
  top.append(el('div', { class: 'group helper' }, el('b', {}, $t('Ziel „{0}“', T.dest)),
    hint($t('Kurze Richtungsangaben ohne Komma, die hinter „führt“ passen: „hinab zu den Weiden“, „ins Unterholz“.')),
    btn($t('+ Variante'), () => { snap(); d.variants.push({ text: '' }); changed(true); }, 'primary small')));
  d.variants.forEach((v, i) => {
    const inp = el('input', { type: 'text', value: v.text });
    inp.addEventListener('focus', snap);
    inp.addEventListener('input', () => { v.text = inp.value; changed(false); });
    cards.append(el('div', { class: 'card open' },
      el('div', { class: 'card-head' }, el('b', {}, $t('Variante {0}', i + 1)), el('code', {}, `destination.${T.dest}.${String(i + 1).padStart(2, '0')}`),
        btn('✕', () => { snap(); d.variants.splice(i, 1); changed(true); }, 'mini')),
      row($t('Text'), inp), v.text.includes(',') ? el('div', { class: 'warn' }, $t('Kein Komma verwenden.')) : '',
      el('div', { class: 'lbl2' }, $t('Bedingungen')), variantConds(v)));
  });
}

function biomeChips(obj) {
  const box = el('div', { class: 'chips' });
  for (const b of store.texts.config.dimensions.biome) {
    const on = obj.biomes?.includes(b);
    box.append(el('button', { type: 'button', class: 'cchip ' + (on ? 'when' : ''), onclick: () => {
      snap(); obj.biomes = on ? obj.biomes.filter(x => x !== b) : [...(obj.biomes || []), b]; changed(true);
    } }, valueLabel('biome', b)));
  }
  return box;
}

function renderWayInspector(box) {
  const wt = store.texts.way_types[T.wayType];
  if (!wt) return;
  const name = el('input', { type: 'text', value: wt.name });
  name.addEventListener('focus', snap);
  name.addEventListener('input', () => { wt.name = name.value; changed(false); });
  box.append(el('h3', {}, $t('Wegart')), row('ID', el('code', {}, T.wayType)),
    row($t('Name'), name), hint($t('Kurzname für die zweite Erwähnung („der Karrenweg“).')),
    row($t('Genus'), selectEl([['m', $t('männlich')], ['f', $t('weiblich')], ['n', $t('sächlich')]], wt.gender, v => { snap(); wt.gender = v; changed(true); })),
    row($t('Belag'), selectEl(store.texts.config.local_dimensions.way_class.map(c => [c, valueLabel('way_class', c)]), wt.class, v => { snap(); wt.class = v; changed(true); })),
    el('div', { class: 'lbl2' }, $t('Typische Biome (nur für Zufallskreuzungen)')), biomeChips(wt),
    btn($t('Wegart löschen'), async () => {
      const used = usedIn('way_type', T.wayType);
      if (!(await confirmBox($t('Wegart löschen'), $t('„{0}“ ({1}) löschen?{2}', wt.name, T.wayType, used), $t('Löschen')))) return;
      snap(); delete store.texts.way_types[T.wayType];
      store.texts.config.local_dimensions.way_type = store.texts.config.local_dimensions.way_type.filter(x => x !== T.wayType);
      T.wayType = Object.keys(store.texts.way_types)[0] || null; changed(true);
    }, 'small danger'));
}

function renderDestInspector(box) {
  const d = store.texts.destinations[T.dest];
  if (!d) return;
  box.append(el('h3', {}, $t('Ziel')), row('ID', el('code', {}, T.dest)),
    el('div', { class: 'lbl2' }, $t('Typische Biome (nur für Zufallskreuzungen)')), biomeChips(d),
    btn($t('Ziel löschen'), async () => {
      const used = usedIn('destination', T.dest);
      if (!(await confirmBox($t('Ziel löschen'), $t('Ziel „{0}“ löschen?{1}', T.dest, used), $t('Löschen')))) return;
      snap(); delete store.texts.destinations[T.dest]; T.dest = Object.keys(store.texts.destinations)[0] || null; changed(true);
    }, 'small danger'));
}

function usedIn(field, id) {
  const n = (store.junctionFile?.junctions || []).concat(store.otherJunctions.map(o => o.junction))
    .filter(j => j.ways.some(w => w[field] === id)).length;
  return n ? $t(' Achtung: {0} Kreuzung(en) verwenden es.', n) : '';
}

async function newWayType() {
  const r = await modal($t('Neue Wegart'), [
    { key: 'id', label: $t('ID (englisch)'), placeholder: $t('z. B. goat_path') },
    { key: 'name', label: $t('Name'), placeholder: $t('z. B. Ziegenpfad') },
    { key: 'gender', label: $t('Genus'), options: [['m', $t('männlich')], ['f', $t('weiblich')], ['n', $t('sächlich')]], value: 'm' },
    { key: 'class', label: $t('Belag'), options: store.texts.config.local_dimensions.way_class.map(c => [c, valueLabel('way_class', c)]), value: 'earth' },
  ], $t('Anlegen'));
  if (!r) return;
  if (!/^[a-z][a-z0-9_]*$/.test(r.id) || store.texts.way_types[r.id]) return toast($t('ID ungültig oder schon vergeben (a–z, 0–9, _).'), 'err');
  snap();
  const f = decline('', r.name, r.gender, '');
  store.texts.way_types[r.id] = { name: r.name, gender: r.gender, class: r.class, biomes: [], variants: [f] };
  store.texts.config.local_dimensions.way_type.push(r.id);
  T.wayType = r.id;
  changed(true);
}

async function newDest() {
  const r = await modal($t('Neues Ziel'), [
    { key: 'id', label: $t('ID (englisch)'), placeholder: $t('z. B. mill') },
    { key: 'text', label: $t('Erste Variante'), placeholder: $t('z. B. hinab zur Mühle') },
  ], $t('Anlegen'));
  if (!r) return;
  if (!/^[a-z][a-z0-9_]*$/.test(r.id) || store.texts.destinations[r.id]) return toast($t('ID ungültig oder schon vergeben (a–z, 0–9, _).'), 'err');
  snap();
  store.texts.destinations[r.id] = { biomes: [], variants: [{ text: r.text }] };
  T.dest = r.id;
  changed(true);
}

// ============================================================ Feste Elemente (lib.js)
const libKind = () => ({ scenery: 'scenery', looks: 'sign_looks' })[T.view] || null;
function libApi() {
  return { snap, changed, render, renderCenter, renderInspector, conditionChips, newEntry, deleteEntry };
}

async function newEntry(kind) {
  const fields = [{ key: 'id', label: $t('ID (englisch)'), placeholder: kind === 'scenery' ? $t('z. B. crooked_house') : $t('z. B. wood_post_crooked') },
    { key: 'name', label: $t('Name'), placeholder: kind === 'scenery' ? $t('z. B. Krummes Haus') : $t('z. B. Schiefer Wegweiser') }];
  if (kind === 'sign_looks') fields.push({ key: 'material', label: $t('Material'), options: store.texts.config.local_dimensions.material.map(m => [m, valueLabel('material', m)]), value: 'wood' });
  const r = await modal($t('Neues {0}', LIB[kind].one), fields, $t('Anlegen'));
  if (!r) return;
  const coll = store.texts[kind] = store.texts[kind] || {};
  if (!/^[a-z][a-z0-9_]*$/.test(r.id) || coll[r.id]) return toast($t('ID ungültig oder schon vergeben (a–z, 0–9, _).'), 'err');
  snap();
  coll[r.id] = kind === 'scenery'
    ? { name: r.name, biomes: [], notes: '', variants: [{ text: '' }, { when: { time_of_day: ['night'] }, text: '' }] }
    : { name: r.name, material: r.material, variants: [{ text: '' }] };
  L.sel[kind] = r.id;
  L.variant = 0;
  changed(true);
}

async function deleteEntry(kind, id, users) {
  const extra = users ? $t(' Achtung: {0} Kreuzung(en) verwenden es.', users) : '';
  if (!(await confirmBox($t('Löschen'), $t('„{0}“ löschen?{1}', store.texts[kind][id].name || id, extra), $t('Löschen')))) return;
  snap();
  delete store.texts[kind][id];
  L.sel[kind] = null;
  changed(true);
}

// ============================================================ Vorschau → Baustein
export function openFragment(id, pool) {
  showWorkspace('texts');
  pickFromPreview(id, pool);
}

function pickFromPreview(id, pool) {
  if (pool === 'fixed' || pool === 'static') { showWorkspace('junctions'); return toast($t('Fester Text – im Reiter „Weggabelungen“ bearbeiten.')); }
  if (pool === 'scenery' || pool === 'sign_look') {
    const [, entry, nr] = id.split('.');
    const kind = pool === 'scenery' ? 'scenery' : 'sign_looks';
    T.view = pool === 'scenery' ? 'scenery' : 'looks';
    L.sel[kind] = entry;
    L.variant = parseInt(nr, 10) - 1;
    return render();
  }
  T.view = 'pools'; T.pool = pool; T.cell = null; T.status = 'all'; T.search = ''; T.sel = id;
  render();
}

// ============================================================ Bedienung
function bindToolbar() {
  $('#tx-file').onchange = e => openTexts(e.target.value);
  $('#tx-save').onclick = saveTexts;
  $('#tx-undo').onclick = () => undo(-1);
  $('#tx-redo').onclick = () => undo(1);
  document.querySelectorAll('#tx-views button').forEach(b => { b.onclick = () => { T.view = b.dataset.view; render(); }; });
}

function bindKeys() {
  document.addEventListener('keydown', e => {
    if (shell.active !== 'texts') return;
    const ctrl = e.ctrlKey || e.metaKey;
    if (ctrl && e.key.toLowerCase() === 's') { e.preventDefault(); saveTexts(); return; }
    if (shell.isTyping() || document.querySelector('#modal').open) return;
    const k = e.key.toLowerCase();
    if (ctrl && k === 'z' && !e.shiftKey) { e.preventDefault(); undo(-1); }
    else if (ctrl && (k === 'y' || (k === 'z' && e.shiftKey))) { e.preventDefault(); undo(1); }
    else if (T.view !== 'pools' || ctrl) return;
    else if (k === 'n') { e.preventDefault(); newFragment(); }
    else if (k === 'g') setStatus('approved', true);
    else if (k === 'e') setStatus('draft');
    else if (e.key === 'Delete') deleteFragment();
    else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      e.preventDefault();
      const i = T.visible.indexOf(T.sel);
      const j = Math.max(0, Math.min(T.visible.length - 1, i + (e.key === 'ArrowDown' ? 1 : -1)));
      if (T.visible[j]) { T.sel = T.visible[j]; renderCenter(); renderInspector(); }
    }
  });
}
