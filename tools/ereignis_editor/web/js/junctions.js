// Reiter „Weggabelungen“: Kreuzungen mit Wegwinkeln, Schildern und festen Haupttexten.
import { $t } from './i18n.js';
import { api, toast, confirmBox, modal, shell, History } from './common.js';
import { el, row, hint, btn, options, selectEl, insertAt, valueLabel, REL_LABEL, ABS_LABEL } from './ui.js';
import { store, notify, loadOtherJunctions } from './store.js';
import * as core from './textcore.js';
import { createPreview } from './preview.js';
import { openFragment } from './texts.js';

const $ = s => document.querySelector(s);
const NAME_RE = /^[a-z0-9_]+\.jnc$/;
const J = { sel: null, selWay: null, arrival: null, dirty: false, key: 'I' };
const hist = new History(() => ({ file: store.junctionFile, sel: J.sel }), d => { store.junctionFile = d.file; J.sel = d.sel; });
let preview;
const cur = () => store.junctionFile?.junctions.find(j => j.id === J.sel) || null;
const th = () => store.texts?.config.directions.thresholds || { straight: 25, half: 65, full: 125 };

// ============================================================ Start & Dateien
export async function initJunctions() {
  bindToolbar();
  bindKeys();
  shell.dirty.junctions = () => J.dirty;
  shell.onShow.junctions = () => { render(); preview.refresh(); };
  preview = createPreview($('#jn-preview'), {
    fixed: () => cur() && J.arrival ? { junction: cur(), arrival: J.arrival } : null,
    onPick: (id, pool) => pool === 'fixed' ? toast($t('Fester Haupttext – rechts im Eigenschaftsfenster.')) : openFragment(id, pool),
  });
  store.listeners.add(what => { if (what === 'texts' && shell.active === 'junctions') render(); });
  const files = await refreshFileList();
  if (files.length) await openFile(files[0], true);
  else await loadOtherJunctions();
}

async function refreshFileList() {
  const files = await api('GET', '/api/files?kind=jnc');
  const sel = $('#jn-file');
  sel.replaceChildren(new Option($t('— Datei wählen —'), ''), ...files.map(f => new Option(f, f)));
  if (store.junctionName && !files.includes(store.junctionName)) sel.append(new Option(store.junctionName + ' (neu)', store.junctionName));
  sel.value = store.junctionName || '';
  return files;
}

async function discardOk() {
  return !J.dirty || confirmBox($t('Ungespeicherte Änderungen'), $t('Die Kreuzungsdatei hat ungespeicherte Änderungen. Verwerfen?'), $t('Verwerfen'));
}

function loadData(data, name) {
  if (data.format !== 'mireth.junctions') throw new Error($t('Keine Kreuzungsdatei (Formatkennung „mireth.junctions“ fehlt).'));
  for (const j of data.junctions) { j.fixed_text = j.fixed_text || {}; j.sign = j.sign || null; j.scenery = j.scenery || []; j.static_text = j.static_text || ''; }
  store.junctionFile = data;
  store.junctionName = name;
  J.dirty = false;
  hist.clear();
  selectJunction(data.junctions[0]?.id || null);
}

async function openFile(name, silent = false) {
  if (!name || (!silent && !(await discardOk()))) { $('#jn-file').value = store.junctionName || ''; return; }
  try { loadData(await api('GET', '/api/file?name=' + encodeURIComponent(name)), name); }
  catch (e) { toast(e.message, 'err'); }
  await loadOtherJunctions();
  await refreshFileList();
  notify('junctions');
  render();
  preview.refresh();
}

async function saveFile(asNew = false) {
  if (!store.junctionFile) return;
  let name = store.junctionName;
  if (asNew || !name) {
    const r = await modal($t('Speichern unter'), [{ key: 'name', label: $t('Dateiname'), value: name || store.junctionFile.id_prefix + '.jnc' }], $t('Speichern'));
    if (!r) return;
    name = r.name.toLowerCase().endsWith('.jnc') ? r.name.toLowerCase() : r.name.toLowerCase() + '.jnc';
    if (!NAME_RE.test(name)) return toast($t('Dateiname: nur a–z, 0–9 und _ (Endung .jnc).'), 'err');
  }
  try {
    await api('POST', '/api/file?name=' + encodeURIComponent(name), store.junctionFile);
    store.junctionName = name;
    J.dirty = false;
    toast($t('Gespeichert: ') + name, 'ok');
  } catch (e) { toast($t('Speichern fehlgeschlagen: ') + e.message, 'err'); }
  await refreshFileList();
  renderToolbar();
}

async function newFile() {
  if (!(await discardOk())) return;
  const r = await modal($t('Neue Kreuzungsdatei'), [{ key: 'name', label: $t('Dateiname'), placeholder: $t('z. B. pfadrun_ost.jnc') }], $t('Anlegen'));
  if (!r) return;
  let name = r.name.toLowerCase();
  if (!name.endsWith('.jnc')) name += '.jnc';
  if (!NAME_RE.test(name)) return toast($t('Dateiname: nur a–z, 0–9 und _ (Endung .jnc).'), 'err');
  if ((await api('GET', '/api/files?kind=jnc')).includes(name)) return toast($t('{0} existiert bereits.', name), 'err');
  loadData({ format: 'mireth.junctions', version: 1, id_prefix: name.slice(0, -4), next_number: 1, junctions: [] }, name);
  newJunction();
  J.dirty = true;
  await refreshFileList();
  render();
}

// ============================================================ Änderungen
const snap = () => hist.snapshot();
let timer = null;
function changed(structural = true) {
  J.dirty = true;
  notify('junctions');
  if (structural) { render(); preview.refresh(); return; }
  clearTimeout(timer);
  timer = setTimeout(() => { renderToolbar(); renderList(); renderCompass(); renderTopology(); preview.refresh(); }, 150);
}
function undo(dir) {
  if (!(dir < 0 ? hist.back() : hist.forward())) return;
  J.dirty = true;
  if (!cur()) selectJunction(store.junctionFile.junctions[0]?.id || null);
  render();
  preview.refresh();
}

function selectJunction(id) {
  J.sel = id;
  const j = cur();
  J.arrival = j?.ways[0]?.id || null;
  J.selWay = null;
}

// ============================================================ Kreuzungen & Wege
function defaultWayType(biome) {
  const t = store.texts?.way_types || {};
  return Object.entries(t).find(([, v]) => v.biomes?.includes(biome))?.[0] || Object.keys(t)[0] || 'path';
}

function newJunction() {
  const f = store.junctionFile;
  if (!f) return;
  snap();
  const id = `${f.id_prefix}.${String(f.next_number++).padStart(3, '0')}`;
  const wt = defaultWayType('forest');
  f.junctions.push({
    id, name: $t('Neue Kreuzung'), biome: 'forest', fringe: 'none', notes: '',
    ways: [{ id: 'w1', angle: 180, way_type: wt, destination: null }, { id: 'w2', angle: 330, way_type: wt, destination: null }, { id: 'w3', angle: 30, way_type: wt, destination: null }],
    scenery: [], static_text: '', sign: null, fixed_text: {},
  });
  selectJunction(id);
  changed();
}

function duplicateJunction() {
  const j = cur(), f = store.junctionFile;
  if (!j) return;
  snap();
  const c = JSON.parse(JSON.stringify(j));
  c.id = `${f.id_prefix}.${String(f.next_number++).padStart(3, '0')}`;
  c.name += $t(' (Kopie)');
  f.junctions.splice(f.junctions.indexOf(j) + 1, 0, c);
  selectJunction(c.id);
  changed();
}

async function deleteJunction() {
  const j = cur();
  if (!j || !(await confirmBox($t('Kreuzung löschen'), $t('„{0}“ ({1}) wirklich löschen?', j.name, j.id), $t('Löschen')))) return;
  snap();
  const list = store.junctionFile.junctions;
  const i = list.indexOf(j);
  list.splice(i, 1);
  selectJunction(list[Math.min(i, list.length - 1)]?.id || null);
  changed();
}

function addWay(angle = null) {
  const j = cur();
  if (!j || j.ways.length >= 4) return toast($t('Höchstens vier Wege je Kreuzung.'), 'warn');
  snap();
  if (angle == null) {  // Mitte der größten Lücke
    const a = j.ways.map(w => w.angle).sort((x, y) => x - y);
    let best = 0, gap = -1;
    a.forEach((x, i) => { const n = i + 1 < a.length ? a[i + 1] : a[0] + 360; if (n - x > gap) { gap = n - x; best = x + gap / 2; } });
    angle = Math.round((a.length ? best : 0) % 360 / 5) * 5;
  }
  const nr = Math.max(0, ...j.ways.map(w => parseInt(w.id.slice(1), 10) || 0)) + 1;
  j.ways.push({ id: 'w' + nr, angle, way_type: defaultWayType(j.biome), destination: null });
  J.selWay = 'w' + nr;
  changed();
}

function deleteWay(id) {
  const j = cur();
  if (!j) return;
  snap();
  j.ways = j.ways.filter(w => w.id !== id);
  if (j.sign) j.sign.arms = j.sign.arms.filter(a => a.way !== id);
  delete j.fixed_text[id];
  if (J.arrival === id) J.arrival = j.ways[0]?.id || null;
  if (J.selWay === id) J.selWay = null;
  changed();
}

// ============================================================ Prüfung
function checkJunction(j) {
  const issues = [];
  const t = store.texts;
  if (j.ways.length < 2 || j.ways.length > 4) issues.push(['error', $t('2 bis 4 Wege nötig (jetzt {0}).', j.ways.length)]);
  for (const w of j.ways) {
    if (t && !t.way_types[w.way_type]) issues.push(['error', $t('{0}: unbekannte Wegart {1}.', w.id, w.way_type)]);
    if (t && w.destination && !t.destinations[w.destination]) issues.push(['error', $t('{0}: unbekanntes Ziel {1}.', w.id, w.destination)]);
  }
  const angles = j.ways.map(w => w.angle);
  if (new Set(angles).size !== angles.length) issues.push(['warn', $t('Zwei Wege haben denselben Winkel.')]);
  for (const arm of j.sign?.arms || []) {
    if (!j.ways.some(w => w.id === arm.way)) issues.push(['error', $t('Schildarm zeigt auf fehlenden Weg {0}.', arm.way)]);
    if (['legible', 'fragment', 'symbol'].includes(arm.legibility) && !arm.text?.trim()) issues.push(['error', $t('Schildarm {0}: Text fehlt.', arm.way)]);
    if (arm.legibility === 'foreign' && !arm.language?.trim()) issues.push(['error', $t('Schildarm {0}: Sprache fehlt.', arm.way)]);
  }
  if (j.sign && !j.sign.arms.length) issues.push(['warn', $t('Schild ohne Arme.')]);
  if (j.sign && t && !t.sign_looks?.[j.sign.look]) issues.push(['error', $t('Schild: kein gültiges Aussehen gewählt.')]);
  for (const sid of j.scenery || []) if (t && !t.scenery?.[sid]) issues.push(['error', $t('Unbekanntes Landschaftselement {0}.', sid)]);
  if ((j.static_text || '').includes('{')) issues.push(['warn', $t('Der Text „immer“ wird wörtlich ausgegeben – Platzhalter wirken dort nicht.')]);
  for (const [arr, txt] of Object.entries(j.fixed_text || {})) {
    if (!txt) continue;
    const keys = ['I', ...j.ways.map(w => w.id)];
    issues.push(...core.checkTemplate(txt, { keys, extra: [] }).map(([l, m]) => [l, $t('Fester Text ({0}): {1}', arr, m)]));
  }
  return issues;
}

// ============================================================ Zeichnen
function render() { renderToolbar(); renderList(); renderCompass(); renderTopology(); renderInspector(); }

function renderToolbar() {
  $('#jn-state').textContent = store.junctionFile ? $t('{0} Kreuzungen{1}', store.junctionFile.junctions.length, J.dirty ? $t(' · ● ungespeichert') : '') : '';
  $('#jn-state').classList.toggle('dirty', J.dirty);
  $('#jn-undo').disabled = !hist.undo.length;
  $('#jn-redo').disabled = !hist.redo.length;
  for (const b of ['#jn-new', '#jn-save', '#jn-saveas']) $(b).disabled = !store.junctionFile;
  for (const b of ['#jn-dup', '#jn-del']) $(b).disabled = !cur();
}

function renderList() {
  const box = $('#jn-list');
  box.replaceChildren();
  for (const j of store.junctionFile?.junctions || []) {
    const errs = checkJunction(j).filter(i => i[0] === 'error').length;
    box.append(el('div', { class: 'pool' + (j.id === J.sel ? ' sel' : ''), onclick: () => { selectJunction(j.id); render(); preview.refresh(); } },
      el('div', { class: 'pool-head' }, el('b', {}, (errs ? '⚠ ' : '') + j.name), el('code', {}, j.id)),
      el('div', { class: 'pool-foot' }, $t('{0} · {1} Wege{2}{3}', valueLabel('biome', j.biome), j.ways.length, j.sign ? $t(' · Schild') : '', Object.values(j.fixed_text || {}).some(Boolean) ? $t(' · fester Text') : ''))));
  }
  if (store.junctionFile && !store.junctionFile.junctions.length) box.append(el('p', { class: 'dim' }, $t('Noch keine Kreuzung.')));
}

const NS = 'http://www.w3.org/2000/svg';
const sv = (tag, attrs = {}, text) => {
  const e = document.createElementNS(NS, tag);
  for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
  if (text != null) e.textContent = text;
  return e;
};
const pt = (a, r) => [Math.sin(a * Math.PI / 180) * r, -Math.cos(a * Math.PI / 180) * r];
let drag = null;

function renderCompass() {
  const box = $('#jn-compass');
  const j = cur();
  box.replaceChildren();
  if (!j) { box.append(el('p', { class: 'dim' }, store.junctionFile ? $t('Keine Kreuzung gewählt – „+ Kreuzung“ legt eine an.') : $t('Keine Datei geladen.'))); return; }
  const R = 150;
  const svg = sv('svg', { viewBox: '-260 -235 520 470', class: 'compass' });
  svg.append(sv('circle', { r: R, class: 'ring' }), sv('circle', { r: 4, class: 'hub' }));
  ['N', 'NO', 'O', 'SO', 'S', 'SW', 'W', 'NW'].forEach((l, i) => {
    const [x1, y1] = pt(i * 45, R - 8), [x2, y2] = pt(i * 45, R + 8), [lx, ly] = pt(i * 45, R + 24);
    svg.append(sv('line', { x1, y1, x2, y2, class: 'tick' }), sv('text', { x: lx, y: ly + 4, class: 'cardinal' }, l));
  });
  const info = core.classify(j, J.arrival, th());
  for (const w of j.ways) {
    const [x, y] = pt(w.angle, R);
    const isArr = w.id === J.arrival;
    const g = sv('g', { class: 'spoke' + (isArr ? ' arrival' : '') + (w.id === J.selWay ? ' sel' : '') });
    g.append(sv('line', { x1: 0, y1: 0, x2: x, y2: y }));
    if (isArr) {  // Pfeil zur Mitte: hier kommt die Gruppe an
      const [ax, ay] = pt(w.angle, R * 0.45), [b1x, b1y] = pt(w.angle - 8, R * 0.6), [b2x, b2y] = pt(w.angle + 8, R * 0.6);
      g.append(sv('polygon', { points: `${ax},${ay} ${b1x},${b1y} ${b2x},${b2y}`, class: 'arrow' }));
    }
    const h = sv('circle', { cx: x, cy: y, r: 12, class: 'handle' });
    h.dataset.way = w.id;
    g.append(h);
    const [tx, ty] = pt(w.angle, R + 50);
    const exit = info?.exits?.find(e => e.way === w);
    const rel = isArr ? $t('Ankunft') : exit ? REL_LABEL[core.relClass(exit.d, th())] : '';
    const label = sv('text', { x: tx, y: ty - 6, class: 'wlabel' }, `${w.id} · ${valueLabel('way_type', w.way_type).split(' · ')[0]}`);
    const sub = sv('text', { x: tx, y: ty + 9, class: 'wsub' }, `${Math.round(w.angle)}° ${ABS_LABEL[core.absClass(w.angle)]}${rel ? ' · ' + rel : ''}`);
    g.append(label, sub);
    svg.append(g);
  }
  svg.addEventListener('pointerdown', e => {
    const h = e.target.closest?.('.handle');
    if (!h) return;
    e.preventDefault();
    snap();
    drag = { way: h.dataset.way, moved: false, svg };
    J.selWay = h.dataset.way;
  });
  svg.addEventListener('dblclick', e => {
    if (e.target.closest?.('.handle')) { J.arrival = e.target.closest('.handle').dataset.way; render(); preview.refresh(); return; }
    const p = svgPoint(svg, e);
    addWay(Math.round(((Math.atan2(p.x, -p.y) * 180 / Math.PI) + 360) % 360 / 5) * 5);
  });
  box.append(svg, hint($t('Griff ziehen = Winkel (5°-Raster, mit Umschalt frei) · Doppelklick auf Griff = Ankunftsweg · Doppelklick auf freie Fläche = neuer Weg')));
}

function svgPoint(svg, e) {
  const p = svg.createSVGPoint();
  p.x = e.clientX; p.y = e.clientY;
  return p.matrixTransform(svg.getScreenCTM().inverse());
}

function renderTopology() {
  const box = $('#jn-topo');
  box.replaceChildren();
  const j = cur();
  if (!j) return;
  const arrivals = el('div', { class: 'arrivals' }, el('b', {}, $t('Ankunft über: ')));
  for (const w of j.ways) {
    const info = core.classify(j, w.id, th());
    arrivals.append(btn(`${w.id} → ${info?.topology ? valueLabel('topology', info.topology) : info?.error || '?'}`,
      () => { J.arrival = w.id; render(); preview.refresh(); }, w.id === J.arrival ? 'small active' : 'small'));
  }
  box.append(arrivals);
  const info = core.classify(j, J.arrival, th());
  if (info?.topology) {
    const keyOf = way => Object.entries(info.assign).find(([, x]) => x.way === way)?.[0];
    box.append(el('table', { class: 'topo' },
      el('tr', {}, el('th', {}, $t('Weg')), el('th', {}, $t('Kürzel')), el('th', {}, $t('relativ')), el('th', {}, $t('absolut')), el('th', {}, $t('Wegart')), el('th', {}, $t('Ziel'))),
      ...info.exits.map(x => el('tr', {}, el('td', {}, x.way.id), el('td', {}, keyOf(x.way) || ''), el('td', {}, REL_LABEL[core.relClass(x.d, th())] + ` (${x.d > 0 ? '+' : ''}${Math.round(x.d)}°)`),
        el('td', {}, ABS_LABEL[core.absClass(x.way.angle)]), el('td', {}, valueLabel('way_type', x.way.way_type).split(' · ')[0]), el('td', {}, x.way.destination || '—')))));
  }
}

// ============================================================ Eigenschaftsfenster
function textInp(obj, key, { rows = 0, placeholder = '', structural = false } = {}) {
  const e = rows ? el('textarea', { rows, placeholder }) : el('input', { type: 'text', placeholder });
  e.value = obj[key] ?? '';
  e.addEventListener('focus', snap);
  e.addEventListener('input', () => { obj[key] = e.value; changed(structural); });
  return e;
}
const sel = (entries, value, set) => selectEl(entries, value ?? '', v => { snap(); set(v); changed(); });

function renderInspector() {
  const box = $('#jn-inspector');
  box.replaceChildren();
  const j = cur();
  if (!j) return;
  const t = store.texts;
  const dims = t?.config.dimensions;
  box.append(el('h3', {}, $t('Kreuzung')), row('ID', el('code', {}, j.id)),
    row($t('Name'), textInp(j, 'name')),
    row($t('Biom'), sel((dims?.biome || []).map(b => [b, valueLabel('biome', b)]), j.biome, v => { j.biome = v; })),
    row($t('Saum'), sel((dims?.fringe || []).map(b => [b, valueLabel('fringe', b)]), j.fringe, v => { j.fringe = v; })),
    el('div', { class: 'lbl2' }, $t('Notizen (nur im Editor)')), textInp(j, 'notes', { rows: 2 }));

  // Feste Landschaft
  box.append(el('h4', {}, $t('Landschaft (fest)')), hint($t('Diese Elemente sieht man an der Kreuzung immer; ihre Variante hängt von Tageszeit, Wetter, Temperatur und Schnee ab.')));
  const scen = t?.scenery || {};
  j.scenery.forEach((sid, i) => {
    const e = scen[sid];
    box.append(el('div', { class: 'scen-row' }, el('span', {}, e ? `${e.name} ` : `⚠ ${sid} `, el('code', {}, sid)),
      i > 0 ? btn('▲', () => { snap(); [j.scenery[i - 1], j.scenery[i]] = [j.scenery[i], j.scenery[i - 1]]; changed(); }, 'mini') : '',
      btn('✕', () => { snap(); j.scenery.splice(i, 1); changed(); }, 'mini')));
  });
  const fits = Object.entries(scen).filter(([id, e]) => !j.scenery.includes(id) && e.biomes?.includes(j.biome));
  const others = Object.entries(scen).filter(([id, e]) => !j.scenery.includes(id) && !e.biomes?.includes(j.biome));
  const add = el('select');
  add.append(new Option($t('+ Element hinzufügen …'), ''));
  const grp = (label, list) => { const g = el('optgroup', { label }); list.forEach(([id, e]) => g.append(new Option(`${e.name} (${id})`, id))); add.append(g); };
  if (fits.length) grp($t('passend zu {0}', valueLabel('biome', j.biome)), fits);
  if (others.length) grp($t('andere'), others);
  add.addEventListener('change', () => { if (!add.value) return; snap(); j.scenery.push(add.value); changed(); });
  box.append(add);
  box.append(el('div', { class: 'lbl2' }, $t('Fester Text (immer, bei jeder Ankunft wortgleich)')), textInp(j, 'static_text', { rows: 3, placeholder: $t('z. B. Hier soll vor Jahren ein Händlerzug überfallen worden sein …') }));

  // Wege
  box.append(el('h4', {}, $t('Wege')));
  const typeOpts = Object.entries(t?.way_types || {}).map(([id, w]) => [id, `${w.name} (${id})`]);
  const destOpts = [['', $t('— kein Ziel —')], ...Object.entries(t?.destinations || {}).map(([id, d]) => [id, `${id}: ${d.variants[0]?.text || ''}`])];
  for (const w of j.ways) {
    const ang = el('input', { type: 'number', min: 0, max: 359, step: 1, value: w.angle });
    ang.classList.add('narrow');
    ang.addEventListener('focus', snap);
    ang.addEventListener('input', () => { const v = parseInt(ang.value, 10); if (!isNaN(v)) { w.angle = ((v % 360) + 360) % 360; changed(false); } });
    box.append(el('div', { class: 'group' + (w.id === J.selWay ? ' selgroup' : '') },
      el('div', { class: 'grouphead' }, el('b', {}, w.id + (w.id === J.arrival ? $t(' (Ankunft)') : '')),
        btn($t('als Ankunft'), () => { J.arrival = w.id; render(); preview.refresh(); }, 'mini'),
        btn('✕', () => deleteWay(w.id), 'mini')),
      row($t('Winkel'), ang, el('span', { class: 'dim' }, $t('° (0 = Norden)'))),
      row($t('Wegart'), sel(typeOpts, w.way_type, v => { w.way_type = v; })),
      row($t('Ziel'), sel(destOpts, w.destination, v => { w.destination = v || null; }))));
  }
  if (j.ways.length < 4) box.append(btn($t('+ Weg'), () => addWay(), 'small'));

  // Schild
  box.append(el('h4', {}, $t('Schild')));
  const hasSign = el('input', { type: 'checkbox' });
  hasSign.checked = !!j.sign;
  hasSign.addEventListener('change', () => {
    snap();
    const first = Object.keys(t?.sign_looks || {})[0] || null;
    j.sign = hasSign.checked ? { look: first, material: t?.sign_looks?.[first]?.material || 'wood', condition: 'weathered', arms: [] } : null;
    changed();
  });
  box.append(el('label', { class: 'check' }, hasSign, $t(' Diese Kreuzung hat ein Schild/Wegzeichen')));
  if (j.sign) {
    const s = j.sign;
    const ld = t?.config.local_dimensions || {};
    const looks = Object.entries(t?.sign_looks || {}).map(([id, l]) => [id, `${l.name} (${valueLabel('material', l.material)})`]);
    box.append(row($t('Aussehen'), sel([['', $t('(wählen)')], ...looks], s.look, v => { s.look = v || null; s.material = t.sign_looks[v]?.material || s.material; })),
      hint($t('Das Aussehen ist fest (Varianten im Reiter „Weggabelungs-Texte“ → Schilder). Wetter auf dem Schild wechselt.')),
      row($t('Zustand'), sel((ld.condition || []).map(m => [m, valueLabel('condition', m)]), s.condition, v => { s.condition = v; })));
    s.arms.forEach((a, i) => {
      const g = el('div', { class: 'group' },
        el('div', { class: 'grouphead' }, el('b', {}, $t('Arm {0}', i + 1)), btn('✕', () => { snap(); s.arms.splice(i, 1); changed(); }, 'mini')),
        row($t('zeigt auf'), sel(j.ways.map(w => [w.id, w.id]), a.way, v => { a.way = v; })),
        row($t('Lesbarkeit'), sel((ld.legibility || []).map(m => [m, valueLabel('legibility', m)]), a.legibility, v => { a.legibility = v; })));
      if (a.legibility !== 'illegible') g.append(row(a.legibility === 'symbol' ? $t('Beschreibung') : $t('Text'), textInp(a, 'text', { placeholder: a.legibility === 'symbol' ? $t('z. B. ein Kreis mit einem Strich hindurch') : $t('z. B. Albaaue · 3 Tagesmärsche') })));
      if (a.legibility === 'foreign') g.append(row($t('Sprache (Dativ)'), textInp(a, 'language', { placeholder: $t('z. B. al\'qorischer Zierschrift') })),
        row($t('Übersetzung'), textInp(a, 'translation', { placeholder: $t('nach gelungener Probe') })));
      g.append(row('eigentlich', sel([['', '— stimmt —'], ...j.ways.map(w => [w.id, $t('verdreht, gemeint ist {0}', w.id)])], a.intended || '', v => { if (v) a.intended = v; else delete a.intended; })));
      box.append(g);
    });
    box.append(btn($t('+ Arm'), () => {
      snap();
      const free = j.ways.find(w => w.id !== J.arrival && !s.arms.some(a => a.way === w.id)) || j.ways[0];
      s.arms.push({ way: free.id, legibility: 'legible', text: '', language: '', translation: '' });
      changed();
    }, 'small'));
  }

  // Feste Haupttexte je Ankunftsweg
  box.append(el('h4', {}, $t('Fester Haupttext')), hint($t('Ersetzt den generierten Rahmensatz – nur bei Ankunft über den gewählten Weg. Stimmung, Wegzustand und Schild bleiben dynamisch.')));
  for (const w of j.ways) {
    const on = j.fixed_text[w.id] != null;
    const cb = el('input', { type: 'checkbox' });
    cb.checked = on;
    cb.addEventListener('change', () => { snap(); if (cb.checked) j.fixed_text[w.id] = ''; else delete j.fixed_text[w.id]; changed(); });
    box.append(el('label', { class: 'check' }, cb, $t(' bei Ankunft über {0}', w.id)));
    if (on) {
      const ta = textInp(j.fixed_text, w.id, { rows: 4 });
      const keys = ['I', ...j.ways.filter(x => x.id !== w.id).map(x => x.id)];
      if (!keys.includes(J.key)) J.key = keys[1] || 'I';
      const bar = el('div', { class: 'phbar' }, selectEl(keys.map(k => [k, k === 'I' ? $t('I – Ankunft') : k]), J.key, v => { J.key = v; renderInspector(); }),
        ...core.WAY_FIELDS.map(f => btn(core.WAY_FIELD_LABEL[f], () => insertAt(ta, `{${J.key}.${f}}`), 'tag', `{${J.key}.${f}}`)),
        btn('[ optional ]', () => insertAt(ta, '[', ']'), 'tag'));
      box.append(ta, bar);
    }
  }
  const issues = checkJunction(j);
  if (issues.length) box.append(el('div', { class: 'issues' }, ...issues.map(([l, m]) => el('div', { class: l }, m))));
}

// ============================================================ Bedienung
function bindToolbar() {
  $('#jn-file').onchange = e => openFile(e.target.value);
  $('#jn-newfile').onclick = newFile;
  $('#jn-save').onclick = () => saveFile();
  $('#jn-saveas').onclick = () => saveFile(true);
  $('#jn-new').onclick = newJunction;
  $('#jn-dup').onclick = duplicateJunction;
  $('#jn-del').onclick = deleteJunction;
  $('#jn-undo').onclick = () => undo(-1);
  $('#jn-redo').onclick = () => undo(1);

  window.addEventListener('pointermove', e => {
    if (!drag) return;
    const j = cur();
    const w = j?.ways.find(x => x.id === drag.way);
    if (!w) return;
    const p = svgPoint(drag.svg, e);
    let a = ((Math.atan2(p.x, -p.y) * 180 / Math.PI) + 360) % 360;
    a = e.shiftKey ? Math.round(a) : Math.round(a / 5) * 5 % 360;
    if (a !== w.angle) { w.angle = a; drag.moved = true; J.dirty = true; renderCompass(); renderTopology(); drag.svg = $('#jn-compass svg'); }
  });
  window.addEventListener('pointerup', () => {
    if (!drag) return;
    const moved = drag.moved;
    drag = null;
    if (moved) changed(); else render();
  });
}

function bindKeys() {
  document.addEventListener('keydown', e => {
    if (shell.active !== 'junctions') return;
    const ctrl = e.ctrlKey || e.metaKey;
    if (ctrl && e.key.toLowerCase() === 's') { e.preventDefault(); saveFile(); return; }
    if (shell.isTyping() || document.querySelector('#modal').open) return;
    const k = e.key.toLowerCase();
    if (ctrl && k === 'z' && !e.shiftKey) { e.preventDefault(); undo(-1); }
    else if (ctrl && (k === 'y' || (k === 'z' && e.shiftKey))) { e.preventDefault(); undo(1); }
    else if (e.key === 'Delete' && J.selWay) deleteWay(J.selWay);
  });
}
