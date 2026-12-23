// Ereignis-Editor: Zustand, Dateien, Zeichenfläche und Bedienung.
import { $t, lang } from './i18n.js';
import {
  CATEGORIES, EVENT_CATEGORIES, TYPES, PORT_CLASS, FALLBACK, FALLBACK_TEXT, PORT_LABEL,
  portsOf, portLabel, defaultsFor, summaryHtml, richText, conditionText, esc, textHtml,
  SUBFLOW_PORTS, normalizeRequires, requiresText, EFFECT_TARGETS, menuPorts, hasHub,
} from './schema.js';
import { applyColors, openColorDialog } from './colors.js';
import { layout } from './layout.js';
import { validateEvent } from './validate.js';
import { renderInspector } from './inspector.js';
import { api, toast, modal, confirmBox, shell } from './common.js';
import { RULES, MODE_BY_EXT, buildV, isDialogExt } from './rules.js';
import { convertFile, modeOf, reportText, isDialogData, fromDisk, toDisk } from './convert.js';
import { setLtxListener, displayText } from './ltx.js';

const NAME_RE = /^[a-z0-9_]+\.(evt|devt|tlk|dtlk)$/;
const EXT_RE = /\.(evt|devt|tlk|dtlk)$/;
const extOf = name => (name || '').split('.').pop();
const $ = s => document.querySelector(s);

const S = {
  mode: 'mireth', VV: {}, conv: null,
  V: null, file: null, fileName: null, eventId: null, sel: null, dirty: false,
  undo: [], redo: [], view: { x: 40, y: 40, k: 1 }, issues: [], pos: {}, dims: {},
  settings: {}, flagIndex: {}, dialogs: [], buildings: [], fights: [], monsters: [], showEnds: false, showAnc: false, showTodo: false,
  search: '', hits: [], hitIdx: -1, issueIdx: -1,
};
const pref = (k, v) => { try { if (v === undefined) return localStorage.getItem(k) === '1'; localStorage.setItem(k, v ? '1' : '0'); } catch { return false; } };

// ============================================================ Start
export async function initEvents() {
  await setMode('mireth');
  setLtxListener(() => render());
  S.settings = await api('GET', '/api/settings').catch(() => ({}));
  applyColors(S.settings.colors);
  S.showEnds = pref('ev.showEnds');
  S.showAnc = pref('ev.showAnc');
  S.showTodo = pref('ev.showTodo');
  bindToolbar();
  bindCanvas();
  bindKeys();
  shell.dirty.events = () => S.dirty;
  shell.onShow.events = () => { if (!Object.keys(S.pos).length) render({ fit: true }); else applyView(); };
  const files = await refreshFileList();
  if (files.length) await openFile(files[0]);
  else render();
}


// Gebäude-Ressourcen für „Gebäude betreten“ (bei jedem Laden und Speichern neu, damit neue Gebäude erscheinen)
async function loadBuildings() {
  S.buildings = await api('GET', '/api/buildings').catch(() => S.buildings);
  S.V.buildingPaths = new Set(S.buildings.map(b => b.path));
  // Kampfszenen aus Godot (Knoten „Kampf“): Nummer, Name, Gegner
  S.fights = await api('GET', '/api/fights').catch(() => S.fights);
  S.V.fightNumbers = new Set(S.fights.map(f => String(f.nr)));
  S.monsters = await api('GET', '/api/monsters').catch(() => S.monsters);
}

// Regelwerk wechseln: Wortlisten (einmal je Modus geladen), Flag-Verzeichnis, Kopfzeile
async function setMode(mode) {
  if (!S.VV[mode]) S.VV[mode] = buildV(await api('GET', '/api/vocab?mode=' + mode + '&lang=' + lang), mode);
  S.mode = mode;
  S.V = S.VV[mode];
  refreshItemList();
  S.flagIndex = await api('GET', '/api/flags?mode=' + mode).catch(() => ({}));
  S.dialogs = await api('GET', '/api/dialogs?mode=' + mode).catch(() => []);
  S.V.dialogIds = new Set(S.dialogs.map(d => d.id));
  await loadBuildings();
  const b = $('#mode-badge');
  if (b) { b.textContent = RULES[mode].label; b.className = $t('mode-badge mode-') + mode; b.title = $t('Regelwerk {0}: Dateien *.{1} in {2}', RULES[mode].label, RULES[mode].ext, RULES[mode].dir); }
}

function refreshItemList() {
  $('#dl-items').replaceChildren(...S.V.items.map(i => Object.assign(document.createElement('option'), { value: `${i.name} [${i.id}]` })));
}

// Neuer eigener Gegenstand (vocab/<modus>/items_custom.json); liefert das Item oder null
async function createItem(name = '') {
  const r = await modal($t('Neuer Gegenstand ({0})', RULES[S.mode].label), [
    { key: 'name', label: $t('Name'), value: name, placeholder: $t('z. B. Fernrohr') },
    ...(S.mode === 'mireth' ? [{ key: 'id', label: $t('ID (optional)'), placeholder: $t('leer = aus dem Namen, z. B. fernrohr') }] : []),
    { key: 'type', label: $t('Typ'), options: S.V.itemTypes.map(t => [t.id, t.name]), value: 'tool' },
    { key: 'group', label: $t('Gruppe (optional)'), options: [['', '—'], ...S.V.itemGroups.map(g => [g.id, g.name])], value: '' },
  ], $t('Anlegen'));
  if (!r || !r.name) return null;
  try {
    const it = await api('POST', '/api/items/custom?mode=' + S.mode, { name: r.name, id: r.id, type: r.type, groups: r.group ? [r.group] : [] });
    it.custom = true;
    S.V.items.push(it);
    S.V.itemById.set(String(it.id), it);
    refreshItemList();
    toast($t('Neuer Gegenstand: {0} [{1}]', it.name, it.id), 'ok');
    return it;
  } catch (e) { toast(e.message, 'err'); return null; }
}

// ============================================================ Dateien
async function refreshFileList() {
  const sel = $('#file-select');
  sel.replaceChildren(new Option($t('— Datei wählen —'), ''));
  const all = [];
  for (const r of [RULES.mireth, RULES.dsa]) {
    for (const [ext, dir, what] of [[r.ext, r.dir, $t('Ereignisse')], [r.dialog.ext, r.dialog.dir, $t('Gespräche')]]) {
      const files = await api('GET', '/api/files?kind=' + ext);
      const g = document.createElement('optgroup');
      g.label = `${r.label} – ${what} (${dir})`;
      g.append(...files.map(f => new Option(f, f)));
      if (files.length) sel.append(g);
      all.push(...files);
    }
  }
  if (S.fileName && !all.includes(S.fileName)) sel.append(new Option(S.fileName + ' (ungespeichert)', S.fileName));
  sel.value = S.fileName || '';
  return all;
}

async function conversionData() {
  if (!S.conv) S.conv = await api('GET', '/api/conversion');
  return S.conv;
}

async function discardOk() {
  return !S.dirty || confirmBox($t('Ungespeicherte Änderungen'), $t('Die aktuelle Datei hat ungespeicherte Änderungen. Verwerfen?'), $t('Verwerfen'));
}

// Start-Knoten je Kategorie (Gespräche beginnen mit „Gesprächsbeginn“)
const startNode = category => {
  const type = category === 'dialog' ? 'dialog_start' : 'start';
  return { type, ...defaultsFor(type, category, S.V), next: {} };
};

function checkFile(data) {
  if (!modeOf(data)) throw new Error($t('Keine Ereignis- oder Gesprächsdatei (Formatkennung fehlt).'));
  if (!CATEGORIES[data.category]) throw new Error($t('Unbekannte Kategorie „{0}“.', data.category));
  if (!Array.isArray(data.events)) throw new Error($t('Feld „{0}“ fehlt.', data.category === 'dialog' ? 'dialogs' : 'events'));
  let fixes = 0;
  for (const ev of data.events) {
    ev.next_ids = ev.next_ids || {};
    ev.nodes = ev.nodes || {};
    if (!ev.nodes.start) ev.nodes.start = startNode(data.category);
    for (const n of Object.values(ev.nodes)) {
      n.next = n.next || {};
      fixes += migrateNode(n, data.category);
    }
  }
  data._fixes = fixes;
  return data;
}

// Ältere Dateien an das aktuelle Format anpassen; liefert die Zahl der Änderungen
function migrateNode(n, category) {
  let fixes = 0;
  const combatOf = talent => (S.V.lists.combat.find(c => c.talent === talent && /^(at_|attack_)/.test(c.id)) || {}).id;
  const fixStat = st => {
    if (st?.kind !== 'skill') return;
    const sk = S.V.lists.skill.find(x => x.id === st.id);
    if (sk?.category === 'combat' && combatOf(st.id)) { st.kind = 'combat'; st.id = combatOf(st.id); fixes++; }
  };
  const fixConds = list => (list || []).forEach(c => { if (c.kind === 'stat') fixStat(c.stat); });
  fixStat(n.check); fixStat(n.select_by); fixStat(n.trigger?.hidden_check?.check); fixStat(n.trigger?.hidden_check?.select_by);
  fixConds(n.conditions);
  if (n.type === 'mc') for (const o of n.options) {
    if (o.requires && !o.requires.conditions) { o.requires = normalizeRequires(o.requires); fixes++; }
    fixConds(o.requires?.conditions);
  }
  if (n.type === 'random' && !n.mode) { n.mode = 'once'; n.percent = n.percent ?? 5; }
  if (n.type === 'check' && n.max_attempts === undefined) n.max_attempts = null;
  if (n.type === 'start' && category === 'overland_random' && !n.wind) n.wind = [];
  // Verbindungen über Ausgänge, die es nicht mehr gibt (z. B. „fail“ bei Proben mit mehreren Helden)
  const ports = portsOf(n, S.V);
  for (const p of Object.keys(n.next)) if (!ports.includes(p)) { delete n.next[p]; fixes++; }
  return fixes;
}

async function loadData(data, name) {
  let mode = modeOf(data);
  if (!mode) throw new Error($t('Keine Ereignisdatei (Formatkennung fehlt).'));
  let legacy = null;
  if (mode === 'legacy') {
    // alte Mischdatei (mireth.events v1): einmalig nach Mireth v2 heben
    legacy = convertFile(data, 'legacy', 'mireth', await conversionData());
    data = legacy.file;
    mode = 'mireth';
  }
  await setMode(mode);
  S.file = checkFile(fromDisk(data));
  if (legacy) setTimeout(() => {
    S.dirty = true; renderToolbar();
    toast($t('Altformat nach Mireth umgewandelt ({0} offene Knoten, violett) – bitte speichern.', legacy.report.length), 'warn');
  }, 60);
  const fixes = S.file._fixes;
  delete S.file._fixes;
  if (fixes) setTimeout(() => { S.dirty = true; renderToolbar(); toast($t('{0} Stelle(n) an das neue Format angepasst – bitte speichern.', fixes), 'warn'); }, 50);
  S.fileName = name;
  S.eventId = S.file.events[0]?.id || null;
  S.sel = null;
  S.undo = []; S.redo = [];
  S.dirty = false;
  render({ fit: true });
}

async function openFile(name) {
  if (!name || !(await discardOk())) { $('#file-select').value = S.fileName || ''; return; }
  try { await loadData(await api('GET', '/api/file?name=' + encodeURIComponent(name)), name); }
  catch (e) { toast(e.message, 'err'); }
  await refreshFileList();
}

const isDialog = () => S.file?.category === 'dialog';
const fileExt = () => isDialog() ? RULES[S.mode].dialog.ext : RULES[S.mode].ext;
const fileDir = () => isDialog() ? RULES[S.mode].dialog.dir : RULES[S.mode].dir;
const entryWord = (plural = false) => isDialog() ? (plural ? $t('Gespräche') : $t('Gespräch')) : (plural ? $t('Ereignisse') : $t('Ereignis'));

async function saveFile(asNew = false) {
  if (!S.file) return;
  let name = S.fileName;
  const ext = fileExt();
  if (asNew || !name || extOf(name) !== ext) {
    const base = (name || S.file.id_prefix).replace(EXT_RE, '');
    const r = await modal($t('Speichern unter'), [{ key: 'name', label: $t('Dateiname'), value: `${base}.${ext}`, placeholder: `z. B. ${isDialog() ? 'lowangen' : 'ueberlandreise_random'}.${ext}` }], $t('Speichern'));
    if (!r) return;
    name = r.name.toLowerCase().replace(EXT_RE, '') + '.' + ext;
    if (!NAME_RE.test(name)) return toast($t('Dateiname: nur a–z, 0–9 und _ (Endung .{0}).', ext), 'err');
    const existing = await api('GET', '/api/files?kind=' + ext);
    if (name !== S.fileName && existing.includes(name) && !(await confirmBox($t('Überschreiben?'), $t('{0} existiert bereits. Überschreiben?', name), $t('Überschreiben')))) return;
  }
  const issues = S.file.events.flatMap(ev => validateEvent(ev, S.file, S.V).filter(i => i.level === 'error'));
  try {
    await api('POST', '/api/file?name=' + encodeURIComponent(name), toDisk(S.file));
    S.flagIndex = await api('GET', '/api/flags?mode=' + S.mode).catch(() => S.flagIndex);
    S.dialogs = await api('GET', '/api/dialogs?mode=' + S.mode).catch(() => S.dialogs);
    S.V.dialogIds = new Set(S.dialogs.map(d => d.id));
    await loadBuildings();
    S.fileName = name;
    S.dirty = false;
    toast(issues.length ? $t('Gespeichert: {0} ({1} Fehler offen)', name, issues.length) : $t('Gespeichert: {0}', name), issues.length ? 'warn' : 'ok');
  } catch (e) { toast($t('Speichern fehlgeschlagen: ') + e.message, 'err'); }
  await refreshFileList();
  render();
}

async function newFile() {
  if (!(await discardOk())) return;
  const r = await modal($t('Neue Datei'), [
    { key: 'mode', label: $t('Regelwerk'), options: [['mireth', $t('Mireth (.evt / .tlk)')], ['dsa', $t('DSA / Nordlandtrilogie (.devt / .dtlk)')]], value: S.mode },
    { key: 'name', label: $t('Dateiname'), placeholder: $t('z. B. ueberlandreise_random oder lowangen') },
    { key: 'category', label: $t('Art'), options: [...Object.entries(EVENT_CATEGORIES), ['dialog', $t('Gespräche (Stichwörter und Antworten)')]], value: 'overland_random' },
  ], $t('Anlegen'));
  if (!r) return;
  const R = RULES[r.mode];
  const dlg = r.category === 'dialog';
  const ext = dlg ? R.dialog.ext : R.ext;
  const name = r.name.toLowerCase().replace(EXT_RE, '') + '.' + ext;
  if (!NAME_RE.test(name)) return toast($t('Dateiname: nur a–z, 0–9 und _ (Endung .{0}).', ext), 'err');
  if ((await api('GET', '/api/files?kind=' + ext)).includes(name)) return toast($t('{0} existiert bereits.', name), 'err');
  const prefix = name.replace(EXT_RE, '');
  await loadData(dlg ? { format: R.dialog.format, version: R.dialog.version, id_prefix: prefix, next_event_number: 1, dialogs: [] }
    : { format: R.format, version: R.version, category: r.category, id_prefix: prefix, next_event_number: 1, events: [] }, name);
  newEvent(true);
  S.dirty = true;
  await refreshFileList();
  render();
}

function openLocal() {
  const inp = document.createElement('input');
  inp.type = 'file';
  inp.accept = '.evt,.devt,.tlk,.dtlk';
  inp.onchange = async () => {
    const f = inp.files[0];
    if (!f || !(await discardOk())) return;
    try {
      const data = JSON.parse(await f.text());
      const name = NAME_RE.test(f.name) ? f.name : null;
      await loadData(data, name);
      S.dirty = true; // liegt noch nicht im Projektordner
      toast($t('Geladen: {0} – mit „Speichern“ in {1} ablegen.', f.name, fileDir()));
      await refreshFileList();
      render();
    } catch (e) { toast($t('Laden fehlgeschlagen: ') + e.message, 'err'); }
  };
  inp.click();
}

function download() {
  if (!S.file) return;
  const blob = new Blob([JSON.stringify(toDisk(S.file), null, 1)], { type: 'application/json' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = S.fileName || `${S.file.id_prefix}.${fileExt()}`;
  a.click();
  URL.revokeObjectURL(a.href);
}

// ============================================================ Ereignisse
const curEvent = () => S.file?.events.find(e => e.id === S.eventId) || null;

function newEvent(silent = false) {
  if (!S.file) return;
  if (!silent) snapshot();
  const nr = S.file.next_event_number++;
  const ev = {
    id: `${S.file.id_prefix}.${String(nr).padStart(3, '0')}`, title: isDialog() ? $t('Neues Gespräch') : $t('Neues Ereignis'), notes: '', next_ids: {},
    nodes: { start: startNode(S.file.category) },
  };
  S.file.events.push(ev);
  S.eventId = ev.id;
  S.sel = 'start';
  changed({ structural: true, fit: true });
}

async function deleteEvent() {
  const ev = curEvent();
  if (!ev) return;
  const jumps = S.file.events.filter(e => e !== ev && Object.values(e.nodes).some(n => n.type === 'jump' && n.event === ev.id));
  const extra = jumps.length ? $t(' Achtung: {0} andere(s) Ereignis(se) springen hierhin.', jumps.length) : '';
  if (!(await confirmBox($t('{0} löschen', entryWord()), $t('„{0}“ ({1}) wirklich löschen?{2}', ev.title, ev.id, extra), $t('Löschen')))) return;
  snapshot();
  const i = S.file.events.indexOf(ev);
  S.file.events.splice(i, 1);
  S.eventId = S.file.events[Math.min(i, S.file.events.length - 1)]?.id || null;
  S.sel = null;
  changed({ structural: true, fit: true });
}

// Ereignis in eine andere Datei desselben Regelwerks kopieren (neue ID dort, Flags auf Wunsch umbenannt)
async function copyEventTo() {
  const ev = curEvent();
  if (!ev) return;
  const ext = fileExt();
  const files = (await api('GET', '/api/files?kind=' + ext)).filter(f => f !== S.fileName);
  if (!files.length) return toast($t('Keine andere .{0}-Datei vorhanden – erst eine anlegen (für das andere Regelwerk: „Umwandeln …“).', ext), 'warn');
  const r = await modal(`${entryWord()} kopieren`, [
    { text: $t('„{0}“ ({1}) als neues Ereignis in eine andere Datei kopieren. Diese Datei bleibt unverändert.', ev.title, ev.id) },
    { key: 'target', label: $t('Zieldatei'), options: files.map(f => [f, f]), value: files[0] },
    { key: 'flags', label: $t('Flags'), options: [['rename', $t('Präfix an neue Nummer anpassen')], ['keep', $t('unverändert lassen')]], value: 'rename' },
  ], $t('Kopieren'));
  if (!r) return;
  let target;
  try { target = fromDisk(await api('GET', '/api/file?name=' + encodeURIComponent(r.target))); }
  catch (e) { return toast(e.message, 'err'); }
  const copy = JSON.parse(JSON.stringify(ev));
  const newId = `${target.id_prefix}.${String(target.next_event_number++).padStart(3, '0')}`;
  if (target.category !== S.file.category) {
    const ok = await confirmBox($t('Andere Kategorie'),
      $t('Die Zieldatei ist „{0}“, das Ereignis „{1}“. Der Start-Knoten wird angepasst; Angaben, die es dort nicht gibt (z. B. Biome), fallen weg. Trotzdem kopieren?', CATEGORIES[target.category], CATEGORIES[S.file.category]), $t('Kopieren'));
    if (!ok) return;
    const st = copy.nodes.start;
    const fresh = { type: 'start', ...defaultsFor('start', target.category, S.V) };
    for (const k of Object.keys(fresh)) if (k in st && k !== 'type') fresh[k] = st[k];
    copy.nodes.start = { ...fresh, next: st.next };
  }
  let renamed = 0;
  if (r.flags === 'rename') {
    const oldP = flagPrefixFor(S.file.category, ev.id), newP = flagPrefixFor(target.category, newId);
    const walk = o => {
      if (!o || typeof o !== 'object') return;
      if (typeof o.flag === 'string' && o.flag.startsWith(oldP)) { o.flag = newP + o.flag.slice(oldP.length); renamed++; }
      Object.values(o).forEach(walk);
    };
    walk(copy.nodes);
  }
  const jumps = Object.entries(copy.nodes).filter(([, n]) => n.type === 'jump' && n.event).map(([id]) => id);
  copy.id = newId;
  target.events.push(copy);
  try {
    await api('POST', '/api/file?name=' + encodeURIComponent(r.target), toDisk(target));
    S.flagIndex = await api('GET', '/api/flags?mode=' + S.mode).catch(() => S.flagIndex);
  } catch (e) { return toast($t('Kopieren fehlgeschlagen: ') + e.message, 'err'); }
  const extra = [renamed ? $t('{0} Flag-Stelle(n) umbenannt', renamed) : '', jumps.length ? $t('Sprünge prüfen: {0}', jumps.join(', ')) : ''].filter(Boolean).join(' · ');
  toast($t('Kopiert nach {0} als {1}{2}', r.target, newId, extra ? ' – ' + extra : ''), jumps.length ? 'warn' : 'ok');
}

// Ganze Datei ins andere Regelwerk umwandeln -> neue, ungespeicherte Datei; Bericht als Fehlerliste (violett)
async function convertCurrent() {
  if (!S.file) return;
  const to = S.mode === 'dsa' ? 'mireth' : 'dsa';
  const toExt = isDialog() ? RULES[to].dialog.ext : RULES[to].ext;
  const ok = await confirmBox($t('Umwandeln'), $t('Die Datei wird nach {0} umgewandelt und als neue Datei (*.{1}) geöffnet. ', RULES[to].label, toExt) +
    $t('Die aktuelle Datei bleibt unverändert. Nicht übersetzbare Stellen werden violett mit „?“ markiert; die Originalwerte bleiben für die Rückumwandlung erhalten.'), $t('Umwandeln'));
  if (!ok || !(await discardOk())) return;
  const { file, report } = convertFile(toDisk(S.file), S.mode, to, await conversionData());
  const name = (S.fileName || S.file.id_prefix).replace(EXT_RE, '') + '.' + toExt;
  await loadData(file, name);
  S.dirty = true;
  S.lastReport = report;
  await refreshFileList();
  render();
  console.info($t('Umwandlungsbericht:\n') + reportText(report));
  toast($t('Umgewandelt nach {0}: {1} offene Knoten (violett, siehe Fehlerliste).', RULES[to].label, report.length), report.length ? 'warn' : 'ok');
}

function duplicateEvent() {
  const ev = curEvent();
  if (!ev) return;
  snapshot();
  const copy = JSON.parse(JSON.stringify(ev));
  copy.id = `${S.file.id_prefix}.${String(S.file.next_event_number++).padStart(3, '0')}`;
  copy.title = ev.title + $t(' (Kopie)');
  S.file.events.push(copy);
  S.eventId = copy.id;
  S.sel = null;
  changed({ structural: true, fit: true });
}

// ============================================================ Knoten
function addNode(type, from, port) {
  const ev = curEvent();
  if (!ev) return null;
  snapshot();
  const nr = ev.next_ids[type] = (ev.next_ids[type] || 0) + 1;
  const id = `${type}_${nr}`;
  ev.nodes[id] = { type, ...defaultsFor(type, S.file.category, S.V), next: {} };
  // „Antwort freischalten“: die erste Antwort der Antwortliste vorschlagen
  if (type === 'answer_toggle') ev.nodes[id].option = Object.values(ev.nodes).find(n => n.type === 'answers')?.options[0]?.id || '';
  if (from && ev.nodes[from]) ev.nodes[from].next[port] = id;
  S.sel = id;
  changed({ structural: true });
  return id;
}

function insertNode(type, from, port, to) {
  const id = addNode(type, from, port);
  const ev = curEvent();
  const n = ev?.nodes[id];
  const first = n ? portsOf(n, S.V)[0] : null;
  if (first && to) { n.next[first] = to; changed({ structural: true }); }
}

async function deleteNode(id) {
  const ev = curEvent();
  if (!ev || id === 'start' || !ev.nodes[id]) return;
  snapshot();
  delete ev.nodes[id];
  for (const n of Object.values(ev.nodes)) for (const [p, t] of Object.entries(n.next)) if (t === id) delete n.next[p];
  if (S.sel === id) S.sel = null;
  changed({ structural: true });
}

function duplicateNode(id) {
  const ev = curEvent();
  const src = ev?.nodes[id];
  if (!src || id === 'start') return;
  snapshot();
  const nr = ev.next_ids[src.type] = (ev.next_ids[src.type] || 0) + 1;
  const nid = `${src.type}_${nr}`;
  ev.nodes[nid] = { ...JSON.parse(JSON.stringify(src)), next: {} };
  S.sel = nid;
  changed({ structural: true });
}

function connect(from, port, to) {
  const ev = curEvent();
  if (!ev || from === to || !ev.nodes[to] || to === 'start') return;
  snapshot();
  ev.nodes[from].next[port] = to;
  changed({ structural: true });
}

function disconnect(from, port) {
  const ev = curEvent();
  if (!ev?.nodes[from]?.next[port]) return;
  snapshot();
  delete ev.nodes[from].next[port];
  changed({ structural: true });
}

// Flags dieses Ereignisses (für die Autovervollständigung)
function eventFlags() {
  const flags = new Set();
  const walk = o => {
    if (!o || typeof o !== 'object') return;
    if (typeof o.flag === 'string' && o.flag) flags.add(o.flag);
    Object.values(o).forEach(walk);
  };
  walk(curEvent());
  flags.delete(flagPrefix());
  return [...flags].sort();
}

// Vorschlag für neue Flags: random_ueberland_<Nummer>_ usw.
function flagPrefixFor(category, eventId) {
  if (category === 'dialog') return `${eventId.replace(/\./g, '_')}_`;
  const pfx = { overland_random: 'random_ueberland', local_random: 'random_lokal', static: $t('fest'), camp_night: 'lager' }[category] || 'event';
  return `${pfx}_${eventId.split('.').pop()}_`;
}
function flagPrefix() {
  const ev = curEvent();
  return ev ? flagPrefixFor(S.file.category, ev.id) : '';
}

// Wo kommt ein Flag in anderen Ereignissen vor? (aus godot/data/events/flags.json)
function flagElsewhere(flag) {
  const e = S.flagIndex[flag];
  const cur = curEvent()?.id;
  if (!e || !flag) return [];
  const seen = new Map();
  for (const x of [...e.set_in, ...e.read_in]) if (x.event !== cur) seen.set(x.event, x);
  return [...seen.values()];
}

function knownFlags() {
  const flags = new Set();
  const walk = o => {
    if (!o || typeof o !== 'object') return;
    if (typeof o.flag === 'string' && o.flag) flags.add(o.flag);
    Object.values(o).forEach(walk);
  };
  walk(S.file);
  return [...flags].sort();
}

// ============================================================ Undo / Änderungen
function snapshot() {
  if (!S.file) return;
  const snap = JSON.stringify({ file: S.file, eventId: S.eventId, sel: S.sel });
  if (S.undo[S.undo.length - 1] === snap) return;
  S.undo.push(snap);
  if (S.undo.length > 300) S.undo.shift();
  S.redo = [];
}

function restore(from, to) {
  if (!from.length) return;
  to.push(JSON.stringify({ file: S.file, eventId: S.eventId, sel: S.sel }));
  const s = JSON.parse(from.pop());
  S.file = s.file; S.eventId = s.eventId; S.sel = s.sel;
  S.dirty = true;
  render();
}

let renderTimer = null;
function changed({ structural = false, fit = false } = {}) {
  S.dirty = true;
  if (structural || fit) { clearTimeout(renderTimer); render({ fit }); return; }
  // Tippen: nur Zeichenfläche neu, verzögert, Inspector behält den Fokus
  clearTimeout(renderTimer);
  renderTimer = setTimeout(() => render({ inspector: false }), 120);
}

// ============================================================ Zeichnen
function render({ fit = false, inspector = true } = {}) {
  const ev = curEvent();
  S.issues = ev ? validateEvent(ev, S.file, S.V) : [];
  renderToolbar();
  renderGraph(ev);
  renderIssues();
  if (inspector) renderInspector($('#inspector'), {
    app: API, V: S.V, file: S.file, ev, nodeId: S.sel, issues: S.issues,
  });
  if (fit) fitView();
}

function renderToolbar() {
  document.title = $t('{0}{1} – Mireth-Editor', S.dirty ? '● ' : '', S.fileName || $t('(neu)'));
  $('#btn-new-event').textContent = isDialog() ? $t('+ Gespräch') : $t('+ Ereignis');
  $('#event-select').title = isDialog() ? $t('Gespräch wählen') : $t('Ereignis wählen');
  $('#file-state').textContent = S.file ? `${CATEGORIES[S.file.category]}${S.dirty ? $t(' · ungespeichert') : ''}` : '';
  $('#file-state').classList.toggle('dirty', S.dirty);
  const sel = $('#event-select');
  sel.replaceChildren();
  if (S.file) for (const ev of S.file.events) {
    const errs = validateEvent(ev, S.file, S.V).filter(i => i.level === 'error').length;
    sel.append(new Option(`${errs ? '⚠ ' : ''}${ev.id} – ${ev.title}`, ev.id, false, ev.id === S.eventId));
  }
  const has = !!S.file;
  for (const b of ['#btn-save', '#btn-saveas', '#btn-download', '#btn-new-event', '#btn-convert']) $(b).disabled = !has;
  for (const b of ['#btn-del-event', '#btn-dup-event', '#btn-copy-event']) $(b).disabled = !curEvent();
  $('#btn-undo').disabled = !S.undo.length;
  $('#btn-redo').disabled = !S.redo.length;
}

// Knoten, an denen das Ereignis enden kann (Ende-Knoten oder unverbundene Ausgänge ohne Rückfall)
// Knoten in Zweigen, die je Held laufen und danach zurückkehren
function subflowNodes(ev) {
  const inSub = new Set();
  const walk = start => {
    const st = start ? [start] : [];
    while (st.length) { const x = st.pop(); if (inSub.has(x) || !ev.nodes[x]) continue; inSub.add(x); st.push(...Object.values(ev.nodes[x].next).filter(Boolean)); }
  };
  for (const n of Object.values(ev.nodes)) for (const p of SUBFLOW_PORTS) {
    if (p === 'on_fail' && n.type === 'check' && n.mode === 'single') continue;
    walk(n.next[p]);
  }
  return inSub;
}

// Gespräche: Knoten in Zweigen, nach denen das Gesprächsmenü wiederkommt (Stichwörter, Antworten, Begrüßung)
function menuNodes(ev) {
  const inMenu = new Set();
  for (const n of Object.values(ev.nodes)) for (const p of menuPorts(n, ev)) {
    const st = n.next[p] ? [n.next[p]] : [];
    while (st.length) { const x = st.pop(); if (inMenu.has(x) || !ev.nodes[x]) continue; inMenu.add(x); st.push(...Object.values(ev.nodes[x].next).filter(Boolean)); }
  }
  return inMenu;
}

function endingNodes(ev, inSub, inMenu) {
  const ends = new Set();
  for (const [id, n] of Object.entries(ev.nodes)) {
    if (n.type === 'end') { ends.add(id); continue; }
    if (inSub.has(id) || inMenu.has(id) || n.type === 'jump') continue;
    const menu = menuPorts(n, ev);
    for (const p of portsOf(n, S.V)) {
      if (SUBFLOW_PORTS.includes(p) || menu.includes(p)) continue;
      if (n.type === 'dialog_start' && (p === 'topics' || p === 'answers')) continue;
      if (!(n.next[p] || (FALLBACK[p] && n.next[FALLBACK[p]]))) { ends.add(id); break; }
    }
  }
  return ends;
}

// Alle Knoten, von denen aus der gewählte Knoten erreichbar ist
function ancestorsOf(ev, target) {
  const rev = {};
  for (const [id, n] of Object.entries(ev.nodes)) for (const t of Object.values(n.next)) if (t) (rev[t] = rev[t] || []).push(id);
  const res = new Set();
  const st = [...(rev[target] || [])];
  while (st.length) { const x = st.pop(); if (res.has(x) || x === target) continue; res.add(x); st.push(...(rev[x] || [])); }
  return res;
}

const isTodo = n => !!n.todo || (n.type === 'comment' && /\bTODO\b/i.test(n.text || ''));

// ============================================================ Suche
// Suchtext eines Knotens: ID, Typ, sichtbare Beschreibung und alle Textwerte
function nodeHaystack(id, n, file) {
  const strs = [id, TYPES[n.type]?.name || n.type];
  const walk = o => { if (typeof o === 'string') strs.push(o); else if (o && typeof o === 'object') Object.entries(o).forEach(([k, v]) => { if (k !== 'next') walk(v); }); };
  walk(n);
  const tmp = document.createElement('div');
  tmp.innerHTML = summaryHtml(n, S.V, file.category, file);
  strs.push(tmp.textContent);
  if (n.type === 'mc') for (const o of n.options) { strs.push(displayText(o)); if (o.requires) strs.push(requiresText(o.requires, S.V)); }
  if (n.todo) strs.push('TODO');
  return strs.join(' \n ').toLowerCase();
}

function runSearch() {
  S.hits = [];
  S.hitIdx = -1;
  const words = S.search.toLowerCase().split(/\s+/).filter(Boolean);
  if (words.length && S.file) {
    // aktuelles Ereignis zuerst, dann die übrigen der Datei
    const evs = [curEvent(), ...S.file.events.filter(e => e !== curEvent())].filter(Boolean);
    for (const ev of evs) for (const [id, n] of Object.entries(ev.nodes)) {
      const hay = nodeHaystack(id, n, S.file);
      if (words.every(w => hay.includes(w))) S.hits.push({ ev: ev.id, id });
    }
  }
  updateSearchCount();
}

function updateSearchCount() {
  const here = S.hits.filter(h => h.ev === S.eventId).length;
  const other = S.hits.length - here;
  $('#search-count').textContent = !S.search ? '' : !S.hits.length ? $t('nichts gefunden')
    : $t('{0}{1} Treffer{2}', S.hitIdx >= 0 ? S.hitIdx + 1 + '/' : '', S.hits.length, other ? $t(' ({0} in anderen Ereignissen)', other) : '');
}

function nextHit(step = 1) {
  if (!S.hits.length) return;
  S.hitIdx = (S.hitIdx + step + S.hits.length) % S.hits.length;
  const h = S.hits[S.hitIdx];
  if (h.ev !== S.eventId) { S.eventId = h.ev; }
  focusNode(h.id);
  updateSearchCount();
}

function nodeHtml(id, n, marks) {
  const V = S.V;
  const t = TYPES[n.type];
  const ports = portsOf(n, V);
  const ev = curEvent();
  const menu = menuPorts(n, ev);
  const portHtml = p => {
    const target = n.next[p];
    let sub = '';
    if (!target) sub = FALLBACK[p] ? `↳ ${PORT_LABEL[FALLBACK[p]]}` : FALLBACK_TEXT[p] ? $t('↳ Godot-Regel')
      : n.type === 'topics' ? (p === 'unknown' ? $t('↳ Godot: „weiß nichts“') : '↳ unbekannt')
      : n.type === 'dialog_start' && (p === 'topics' || p === 'answers') ? '—'
      : n.type === 'dialog_start' && p === 'refuse' ? $t('↳ Godot-Regel')
      : menu.includes(p) || marks.menu.has(id) ? $t('↳ Menü')
      : p === 'on_fail' || marks.sub.has(id) ? $t('↳ zurück') : (p === 'hit' || p === 'miss') ? $t('↳ nächster Held') : $t('↳ Ende');
    return `<div class="port ${PORT_CLASS[p] || ''}" data-port="${esc(p)}" title="${esc(FALLBACK_TEXT[p] || '')}">` +
      (n.type === 'mc' || n.type === 'answers' ? '' : `<span>${esc(portLabel(n, p, V))}</span>`) +
      (sub ? `<small>${esc(sub)}</small>` : '') + '<i class="dot"></i></div>';
  };
  let body;
  if (n.type === 'mc' || n.type === 'answers') {
    body = `<div class="opts">${n.options.map(o => `<div class="opt">${textHtml(o)}` +
      (o.requires ? $t('<div class="req">nur wenn: {0}{1}</div>', esc(requiresText(o.requires, V)), o.unavailable === 'disable' ? $t(' (sonst grau') + (o.unavailable_hint ? ': „' + esc(o.unavailable_hint) + '“' : '') + ')' : '') : '') +
      (o.once || o.hidden ? `<div class="req">${[o.once ? $t('nur einmal wählbar') : '', o.hidden ? $t('erst nach Freischalten') : ''].filter(Boolean).join(' · ')}</div>` : '') +
      portHtml(o.id) + '</div>').join('')}</div>`;
  } else if (n.type === 'topics') {
    // Stichwörter mit Zweig als normale Ausgänge, die übrigen kompakt darunter (ziehbar, antworten „unbekannt“)
    const open = n.entries.filter(e => !n.next[e.id]);
    const chip = e => `<div class="port chip-port${e.visible === 'known' ? ' known' : ''}" data-port="${esc(e.id)}" title="${esc(e.visible === 'known' ? $t('nur, wenn die Gruppe das Stichwort kennt') : $t('immer fragbar'))} – ohne Zweig: Antwort wie bei unbekanntem Stichwort"><span>${esc(portLabel(n, e.id, V))}</span><i class="dot"></i></div>`;
    body = `<div class="nb">${summaryHtml(n, V, S.file.category, S.file)}</div>` +
      `<div class="np">${n.entries.filter(e => n.next[e.id]).map(e => portHtml(e.id)).join('')}${portHtml('unknown')}</div>` +
      (open.length ? $t('<div class="np-more"><div class="dim">ohne Zweig (→ unbekannt):</div>{0}</div>', open.map(chip).join('')) : '');
  } else {
    body = `<div class="nb">${summaryHtml(n, V, S.file.category, S.file)}</div>` +
      (ports.length ? `<div class="np">${ports.map(portHtml).join('')}</div>` : '');
  }
  const lvl = S.issues.filter(i => i.node === id);
  // Mehrere Hervorhebungen gleichzeitig: schräge Streifen in allen Farben
  const mk = [[marks.ends, 'end'], [marks.anc, 'anc'], [marks.todo, 'todo']].filter(([set]) => set.has(id)).map(([, k]) => `var(--mark-${k})`);
  const style = !mk.length ? '' : mk.length === 1 ? $t('--mk: linear-gradient({0}, {1})', mk[0], mk[0])
    : $t('--mk: repeating-linear-gradient(135deg, {0})', mk.map((c, i) => $t('{0} {1}px {2}px', c, i * 14, (i + 1) * 14)).join(', '));
  const cls = ['node', 't-' + n.type, n.unconverted ? 'unconv' : '', id === S.sel ? 'sel' : '', lvl.some(i => i.level === 'error') ? 'err' : lvl.length ? 'warnb' : '',
    mk.length ? 'marked' : '', marks.hits.has(id) ? 'hit' : ''].join(' ');
  const todo = isTodo(n) ? `<span class="todo-badge" title="${esc(n.todo_note || 'TODO')}">TODO</span>` : '';
  return `<div class="${cls}" data-id="${esc(id)}" style="${style}"><div class="nh"><span>${esc(t.name)}${todo}</span><code>${esc(id)}</code></div>${body}</div>`;
}

function renderGraph(ev) {
  const world = $('#world');
  const svg = $('#edges');
  world.querySelectorAll('.node').forEach(e => e.remove());
  svg.replaceChildren(svg.querySelector('defs'));
  if (!ev) { S.pos = {}; return; }
  const ids = Object.keys(ev.nodes);
  const sub = subflowNodes(ev);
  const menu = menuNodes(ev);
  const marks = {
    sub, menu, ends: S.showEnds ? endingNodes(ev, sub, menu) : new Set(), anc: S.showAnc && S.sel ? ancestorsOf(ev, S.sel) : new Set(),
    todo: S.showTodo ? new Set(ids.filter(id => isTodo(ev.nodes[id]))) : new Set(),
    hits: new Set(S.hits.filter(h => h.ev === ev.id).map(h => h.id)),
  };
  world.insertAdjacentHTML('beforeend', ids.map(id => nodeHtml(id, ev.nodes[id], marks)).join(''));
  const els = {};
  world.querySelectorAll('.node').forEach(e => { els[e.dataset.id] = e; });
  const dims = {};
  for (const id of ids) {
    const e = els[id];
    const ports = {};
    e.querySelectorAll('.port').forEach(p => { ports[p.dataset.port] = p.offsetLeft + p.offsetWidth / 2; });
    dims[id] = { w: e.offsetWidth, h: e.offsetHeight, ports };
  }
  const edges = [];
  for (const id of ids) {
    const n = ev.nodes[id];
    for (const p of portsOf(n, S.V)) {
      const t = n.next[p];
      if (t && ev.nodes[t]) edges.push({ from: id, port: p, to: t });
    }
  }
  const { pos, back } = layout(ids, edges, dims, 'start');
  for (const id of ids) els[id].style.transform = $t('translate({0}px, {1}px)', pos[id].x, pos[id].y);
  S.pos = pos; S.dims = dims;

  const NS = 'http://www.w3.org/2000/svg';
  for (const e of edges) {
    const a = pos[e.from], da = dims[e.from], b = pos[e.to], db = dims[e.to];
    const sx = a.x + (da.ports[e.port] ?? da.w / 2), sy = a.y + da.h;
    const tx = b.x + db.w / 2, ty = b.y;
    let d, mx, my;
    const isBack = back.has(e.from + '|' + e.port) || ty <= sy;
    if (!isBack) {
      const dy = Math.max(30, (ty - sy) / 2);
      d = `M${sx},${sy} C${sx},${sy + dy} ${tx},${ty - dy} ${tx},${ty}`;
      mx = (sx + tx) / 2; my = (sy + ty) / 2;  // Mitte der symmetrischen Bézierkurve
    } else {
      const side = Math.max(a.x + da.w, b.x + db.w) + 60;
      d = `M${sx},${sy} C${sx},${sy + 80} ${side},${sy + 80} ${side},${(sy + ty) / 2} S${tx},${ty - 80} ${tx},${ty}`;
      mx = side; my = (sy + ty) / 2;
    }
    const hl = e.from === S.sel || e.to === S.sel;
    const g = document.createElementNS(NS, 'g');
    g.setAttribute('class', 'edge-g' + (hl ? ' hl' : ''));
    const hit = document.createElementNS(NS, 'path');
    hit.setAttribute('d', d);
    hit.setAttribute('class', 'edge-hit');
    const path = document.createElementNS(NS, 'path');
    path.setAttribute('d', d);
    path.setAttribute('class', 'edge ' + (PORT_CLASS[e.port] || '') + (isBack ? ' back' : '') + (hl ? ' hl' : ''));
    path.setAttribute('marker-end', 'url(#arrow)');
    const mid = document.createElementNS(NS, 'circle');
    mid.setAttribute('cx', mx); mid.setAttribute('cy', my); mid.setAttribute('r', 8);
    mid.setAttribute('class', 'mid');
    mid.dataset.from = e.from; mid.dataset.port = e.port; mid.dataset.to = e.to;
    const title = document.createElementNS(NS, 'title');
    title.textContent = $t('Knoten dazwischen einfügen');
    mid.append(title);
    g.append(hit, path, mid);
    svg.append(g);
  }
}

function renderIssues() {
  const box = $('#issues');
  const errs = S.issues.filter(i => i.level === 'error').length;
  const warns = S.issues.length - errs;
  $('#issue-count').textContent = S.issues.length ? $t('{0} Fehler, {1} Hinweise', errs, warns) : $t('keine Probleme');
  $('#issue-count').className = errs ? 'bad' : warns ? 'warn' : 'good';
  box.replaceChildren(...S.issues.map(i => {
    const d = document.createElement('div');
    d.className = 'issue ' + i.level;
    d.textContent = `${i.node ? i.node + ': ' : ''}${i.msg}`;
    if (i.node) d.onclick = () => focusNode(i.node);
    return d;
  }));
}

// Knoten wählen, heranzoomen, in die Mitte holen und kurz aufblinken lassen
function focusNode(id) {
  S.sel = id;
  render();
  if (!S.pos[id]) return;
  if (S.view.k < 0.75) S.view.k = 0.9;
  const p = S.pos[id], d = S.dims[id];
  const vp = $('#viewport').getBoundingClientRect();
  S.view.x = vp.width / 2 - (p.x + d.w / 2) * S.view.k;
  S.view.y = vp.height / 2 - (p.y + Math.min(d.h, vp.height / S.view.k / 2) / 2) * S.view.k;
  applyView();
  const e = document.querySelector(`#world .node[data-id="${CSS.escape(id)}"]`);
  if (e) { e.classList.remove('flash'); void e.offsetWidth; e.classList.add('flash'); }
}

// Klick auf die Fehlerzahl: nacheinander zu allen Fehlern (dann Hinweisen) springen
function nextIssue() {
  const list = [...S.issues.filter(i => i.level === 'error'), ...S.issues.filter(i => i.level !== 'error')].filter(i => i.node);
  if (!list.length) { $('#issues').classList.toggle('open'); return; }
  S.issueIdx = (S.issueIdx + 1) % list.length;
  $('#issues').classList.add('open');
  focusNode(list[S.issueIdx].node);
  const cur = list[S.issueIdx];
  const idx = S.issues.indexOf(cur);
  $('#issues').querySelectorAll('.issue').forEach((d, k) => d.classList.toggle('cur', k === idx));
  $('#issues').querySelector('.issue.cur')?.scrollIntoView({ block: 'nearest' });
}

// ============================================================ Ansicht
function applyView() {
  $('#world').style.transform = $t('translate({0}px, {1}px) scale({2})', S.view.x, S.view.y, S.view.k);
  $('#zoom').textContent = Math.round(S.view.k * 100) + ' %';
}

function bounds() {
  const ids = Object.keys(S.pos);
  if (!ids.length) return null;
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const id of ids) {
    const p = S.pos[id], d = S.dims[id];
    x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y); x1 = Math.max(x1, p.x + d.w); y1 = Math.max(y1, p.y + d.h);
  }
  return { x0, y0, x1, y1 };
}

function fitView() {
  const b = bounds();
  const vp = $('#viewport').getBoundingClientRect();
  if (!b) { S.view = { x: 40, y: 40, k: 1 }; return applyView(); }
  const k = Math.min(1, (vp.width - 80) / (b.x1 - b.x0), (vp.height - 80) / (b.y1 - b.y0));
  S.view.k = Math.max(0.05, k);
  S.view.x = (vp.width - (b.x1 - b.x0) * S.view.k) / 2 - b.x0 * S.view.k;
  S.view.y = 40 - b.y0 * S.view.k;
  applyView();
}

function centerOn(id) {
  const p = S.pos[id], d = S.dims[id];
  if (!p) return;
  const vp = $('#viewport').getBoundingClientRect();
  S.view.x = vp.width / 2 - (p.x + d.w / 2) * S.view.k;
  S.view.y = vp.height / 3 - p.y * S.view.k;
  applyView();
}

const toWorld = (cx, cy) => {
  const r = $('#viewport').getBoundingClientRect();
  return { x: (cx - r.left - S.view.x) / S.view.k, y: (cy - r.top - S.view.y) / S.view.k };
};

// ============================================================ Menü „Knoten hinzufügen“
function showAddMenu(cx, cy, onPick) {
  const m = $('#menu');
  const groups = {};
  for (const [type, t] of Object.entries(TYPES)) if (t.group && (!t.dialogOnly || isDialog())) (groups[t.group] = groups[t.group] || []).push([type, t.name]);
  m.innerHTML = Object.entries(groups).map(([g, list]) =>
    `<div class="mg">${esc(g)}</div>` + list.map(([type, name]) => `<div class="mi t-${type}" data-type="${type}">${esc(name)}</div>`).join('')).join('');
  openMenu(m, cx, cy, e => { const it = e.target.closest('.mi'); if (it) onPick(it.dataset.type); });
}

function showNodeMenu(cx, cy, id) {
  const m = $('#menu');
  m.innerHTML = $t('<div class="mi" data-a="dup">Duplizieren</div><div class="mi danger" data-a="del">Löschen</div>');
  openMenu(m, cx, cy, e => {
    const a = e.target.closest('.mi')?.dataset.a;
    if (a === 'dup') duplicateNode(id);
    if (a === 'del') deleteNode(id);
  });
}

function openMenu(m, cx, cy, onClick) {
  m.style.display = 'block';
  const r = m.getBoundingClientRect();
  m.style.left = Math.min(cx, innerWidth - r.width - 8) + 'px';
  m.style.top = Math.min(cy, innerHeight - r.height - 8) + 'px';
  m.onclick = e => { closeMenu(); onClick(e); };
}
function closeMenu() { $('#menu').style.display = 'none'; }

function addNodeMenu(from, port) {
  const b = $('#inspector').getBoundingClientRect();
  showAddMenu(b.left - 200, b.top + 60, type => addNode(type, from, port));
}

// ============================================================ Maus & Tastatur
function bindCanvas() {
  const vp = $('#viewport');
  let drag = null;

  vp.addEventListener('mousedown', e => {
    if (e.button !== 0) return;
    closeMenu();
    const mid = e.target.closest?.('.mid');
    if (mid) {
      e.preventDefault();
      e.stopPropagation();
      const { from, port, to } = mid.dataset;
      showAddMenu(e.clientX, e.clientY, type => insertNode(type, from, port, to));
      return;
    }
    const port = e.target.closest('.port');
    const nodeEl = e.target.closest('.node');
    if (port && nodeEl) {
      const from = nodeEl.dataset.id;
      const p = S.pos[from], d = S.dims[from];
      drag = { mode: 'link', from, port: port.dataset.port, sx: p.x + d.ports[port.dataset.port], sy: p.y + d.h };
      const tmp = document.createElementNS('http://www.w3.org/2000/svg', 'path');
      tmp.setAttribute('class', 'edge temp');
      $('#edges').append(tmp);
      drag.tmp = tmp;
      drag.mx = e.clientX; drag.my = e.clientY;
      e.preventDefault();
      requestAnimationFrame(autoScroll);
      return;
    }
    e.preventDefault();
    document.activeElement?.blur?.();
    drag = { mode: 'pan', cx: e.clientX, cy: e.clientY, vx: S.view.x, vy: S.view.y, moved: false, node: nodeEl?.dataset.id || null };
    vp.classList.add('panning');
  });

  window.addEventListener('mousemove', e => {
    if (!drag) return;
    if (drag.mode === 'pan') {
      const dx = e.clientX - drag.cx, dy = e.clientY - drag.cy;
      if (Math.abs(dx) + Math.abs(dy) > 4) drag.moved = true;
      S.view.x = drag.vx + dx; S.view.y = drag.vy + dy;
      applyView();
    } else {
      drag.mx = e.clientX; drag.my = e.clientY;
      drawTemp();
    }
  });

  const drawTemp = () => {
    const w = toWorld(drag.mx, drag.my);
    drag.tmp.setAttribute('d', `M${drag.sx},${drag.sy} C${drag.sx},${drag.sy + 60} ${w.x},${w.y - 60} ${w.x},${w.y}`);
  };
  // Beim Verbinden am Rand der Fläche mitscrollen
  const autoScroll = () => {
    if (!drag || drag.mode !== 'link') return;
    const r = vp.getBoundingClientRect(), m = 60;
    const push = (v, lo, hi) => v < lo + m ? (lo + m - v) : v > hi - m ? -(v - (hi - m)) : 0;
    const dx = push(drag.mx, r.left, r.right), dy = push(drag.my, r.top, r.bottom);
    if (dx || dy) { S.view.x += dx * 0.2; S.view.y += dy * 0.2; applyView(); drawTemp(); }
    requestAnimationFrame(autoScroll);
  };

  window.addEventListener('mouseup', e => {
    if (!drag) return;
    const d = drag;
    drag = null;
    vp.classList.remove('panning');
    if (d.mode === 'pan') {
      if (!d.moved && e.target.closest?.('#viewport')) { S.sel = d.node; render(); }
      return;
    }
    d.tmp.remove();
    const target = document.elementFromPoint(e.clientX, e.clientY)?.closest('.node');
    if (target && target.dataset.id !== d.from) connect(d.from, d.port, target.dataset.id);
    else if (!target && e.target.closest?.('#viewport')) showAddMenu(e.clientX, e.clientY, type => addNode(type, d.from, d.port));
  });

  vp.addEventListener('wheel', e => {
    e.preventDefault();
    const r = vp.getBoundingClientRect();
    const mx = e.clientX - r.left, my = e.clientY - r.top;
    const k = Math.min(3, Math.max(0.05, S.view.k * Math.exp(-e.deltaY * 0.0015)));
    S.view.x = mx - (mx - S.view.x) * (k / S.view.k);
    S.view.y = my - (my - S.view.y) * (k / S.view.k);
    S.view.k = k;
    applyView();
  }, { passive: false });

  vp.addEventListener('contextmenu', e => {
    e.preventDefault();
    if (!curEvent()) return;
    const port = e.target.closest('.port');
    const nodeEl = e.target.closest('.node');
    if (port && nodeEl) return disconnect(nodeEl.dataset.id, port.dataset.port);
    if (nodeEl) return nodeEl.dataset.id !== 'start' && showNodeMenu(e.clientX, e.clientY, nodeEl.dataset.id);
    showAddMenu(e.clientX, e.clientY, type => addNode(type));
  });
  vp.addEventListener('dblclick', e => { if (!e.target.closest('.node')) fitView(); });
  window.addEventListener('resize', applyView);
  document.addEventListener('mousedown', e => { if (!e.target.closest('#menu')) closeMenu(); });
}

function bindKeys() {
  document.addEventListener('keydown', e => {
    if (shell.active !== 'events') return;
    const typing = /INPUT|TEXTAREA|SELECT/.test(document.activeElement?.tagName);
    const ctrl = e.ctrlKey || e.metaKey;
    if (ctrl && e.key.toLowerCase() === 's') { e.preventDefault(); saveFile(); return; }
    if (ctrl && e.key.toLowerCase() === 'f') { e.preventDefault(); $('#node-search').focus(); $('#node-search').select(); return; }
    if (e.key === 'Escape') { closeMenu(); if (!typing) { S.sel = null; render(); } return; }
    if (typing) return;
    if (ctrl && e.key.toLowerCase() === 'z' && !e.shiftKey) { e.preventDefault(); restore(S.undo, S.redo); }
    else if (ctrl && (e.key.toLowerCase() === 'y' || (e.key.toLowerCase() === 'z' && e.shiftKey))) { e.preventDefault(); restore(S.redo, S.undo); }
    else if (e.key === 'Delete' && S.sel) deleteNode(S.sel);
    else if (e.key.toLowerCase() === 'f') fitView();
  });
}

function bindToolbar() {
  $('#file-select').onchange = e => openFile(e.target.value);
  $('#btn-new-file').onclick = newFile;
  $('#btn-open-local').onclick = openLocal;
  $('#btn-save').onclick = () => saveFile();
  $('#btn-saveas').onclick = () => saveFile(true);
  $('#btn-download').onclick = download;
  $('#event-select').onchange = e => { S.eventId = e.target.value; S.sel = null; render({ fit: true }); };
  $('#btn-new-event').onclick = () => newEvent();
  $('#btn-dup-event').onclick = duplicateEvent;
  $('#btn-copy-event').onclick = copyEventTo;
  $('#btn-del-event').onclick = deleteEvent;
  $('#btn-convert').onclick = convertCurrent;
  $('#btn-undo').onclick = () => restore(S.undo, S.redo);
  $('#btn-redo').onclick = () => restore(S.redo, S.undo);
  $('#btn-fit').onclick = fitView;
  $('#issue-count').onclick = nextIssue;
  $('#issue-toggle').onclick = () => $('#issues').classList.toggle('open');
  const si = $('#node-search');
  si.addEventListener('input', () => { S.search = si.value.trim(); runSearch(); render({ inspector: false }); });
  si.addEventListener('keydown', e => {
    if (e.key === 'Enter') { e.preventDefault(); nextHit(e.shiftKey ? -1 : 1); }
    if (e.key === 'Escape') { si.value = ''; S.search = ''; runSearch(); render({ inspector: false }); si.blur(); }
  });
  const toggles = [['#btn-ends', 'showEnds', 'ev.showEnds'], ['#btn-anc', 'showAnc', 'ev.showAnc'], ['#btn-todo', 'showTodo', 'ev.showTodo']];
  for (const [sel, key, store] of toggles) {
    $(sel).classList.toggle('active', S[key]);
    $(sel).onclick = () => { S[key] = !S[key]; pref(store, S[key]); $(sel).classList.toggle('active', S[key]); render({ inspector: false }); };
  }
  $('#btn-colors').onclick = () => openColorDialog(S.settings.colors, async colors => {
    S.settings.colors = colors;
    applyColors(colors);
    await api('POST', '/api/settings', S.settings).catch(e => toast(e.message, 'err'));
    toast($t('Farben gespeichert (tools/ereignis_editor/editor_settings.json).'), 'ok');
  });
}

// Neues eigenes Stichwort (vocab/<modus>/topics_custom.json); liefert das Stichwort oder null
async function createTopic(name = '') {
  const r = await modal($t('Neues Stichwort ({0})', RULES[S.mode].label), [
    { key: 'name', label: $t('Anzeige'), value: name, placeholder: $t('z. B. Silbermine') },
    { key: 'id', label: $t('ID (optional)'), placeholder: $t('leer = aus dem Namen, z. B. silbermine') },
  ], $t('Anlegen'));
  if (!r || !r.name) return null;
  try {
    const t = await api('POST', '/api/topics/custom?mode=' + S.mode, { name: r.name, id: r.id });
    t.custom = true;
    S.V.topics.push(t);
    toast($t('Neues Stichwort: {0} [{1}]', t.name, t.id), 'ok');
    return t;
  } catch (e) { toast(e.message, 'err'); return null; }
}

const API = { snapshot, changed, addNodeMenu, deleteNode, duplicateNode, knownFlags, eventFlags, flagPrefix, flagElsewhere, createItem, createTopic,
  dialogList: () => S.dialogs,
  buildingList: () => S.buildings,
  fightList: () => S.fights,
  monsterList: () => S.monsters,
  currentEvent: () => curEvent(),
  select: id => { S.sel = id; render(); } };

// Schnittstelle für die Übersicht (overview.js)
export const eventsApi = {
  state: () => ({ file: S.file, fileName: S.fileName, V: S.V }),
  async selectEvent(fileName, id) {
    if (fileName !== S.fileName) await openFile(fileName);
    if (S.file?.events.some(e => e.id === id)) { S.eventId = id; S.sel = null; render({ fit: true }); }
  },
};
// Start erfolgt über main.js
