// Eigenschaftsfenster rechts: Formulare für Ereignis und Knoten.
import { $t } from './i18n.js';
import {
  TYPES, CATEGORIES, PERFORMERS, SUCCESS_RULES, STAT_WHO, STATUS_WHO, COUNT_WHAT, OPS, WORLD_LIST_CONDS,
  EFFECT_TARGETS, REPEAT, LOCATIONS, portsOf, portLabel, producesOf, defaultCondition, itemName, conditionKinds,
  CHECK_MODES, PRONOUNS, PRONOUN_FEM, normalizeRequires, EQUIPPED_MODES, EQUIPPED_WHO, MEDIA_KINDS, IMAGE_POSITIONS, DICE_POSITIONS, PARTY_ACTIONS, OCEAN_DIRECTIONS,
  SELECT_MODES, SEXES, COMMON_LISTS, TOPIC_VISIBLE, SEQUENCE_AFTER, allTopicEntries, topicEntry, topicName,
  COMPANION_STATES, FACE_MODES, REMOVE_TO, CHECK_RESULTS, CUTSCENES,
} from './schema.js';
import { listId, TRAVEL_PHASES } from './rules.js';
import { refList, ltxText, ltxCount, displayText } from './ltx.js';
import { toast } from './common.js';

let A; // App-Schnittstelle (snapshot, changed, select, …)

// ------------------------------------------------------------ DOM-Helfer
function el(tag, attrs = {}, ...kids) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') e.className = v;
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v !== undefined && v !== null && v !== false) e.setAttribute(k, v === true ? '' : v);
  }
  for (const k of kids.flat()) if (k != null && k !== false) e.append(k.nodeType ? k : document.createTextNode(k));
  return e;
}
const row = (label, ...inputs) => el('label', { class: 'row' }, el('span', { class: 'lbl' }, label), ...inputs);
const hint = t => el('div', { class: 'hint' }, t);

function options(select, entries, value) {
  for (const [v, l] of entries) {
    const o = el('option', { value: v }, l);
    if (String(v) === String(value)) o.selected = true;
    select.append(o);
  }
  return select;
}

// Bindungen: vor der Änderung Undo-Schnappschuss, danach neu zeichnen
function textInput(obj, key, { rows = 0, placeholder = '', structural = false, onDone } = {}) {
  const e = rows ? el('textarea', { rows, placeholder }) : el('input', { type: 'text', placeholder });
  e.value = obj[key] ?? '';
  e.addEventListener('focus', () => A.snapshot());
  e.addEventListener('input', () => { obj[key] = e.value; A.changed({ structural }); });
  if (onDone) e.addEventListener('change', onDone);
  return e;
}
function intInput(obj, key, { min, max, allowEmpty = false, structural = false } = {}) {
  const e = el('input', { type: 'number', min, max, step: 1 });
  e.value = obj[key] ?? '';
  e.addEventListener('focus', () => A.snapshot());
  e.addEventListener('input', () => {
    obj[key] = e.value === '' ? (allowEmpty ? null : 0) : parseInt(e.value, 10);
    A.changed({ structural });
  });
  return e;
}
function selectInput(obj, key, entries, { structural = true, parse = v => v, onChange } = {}) {
  const e = options(el('select'), entries, obj[key]);
  e.addEventListener('change', () => { A.snapshot(); obj[key] = parse(e.value); onChange?.(); A.changed({ structural }); });
  return e;
}
function boolInput(obj, key, label, { structural = true } = {}) {
  const c = el('input', { type: 'checkbox' });
  c.checked = !!obj[key];
  c.addEventListener('change', () => { A.snapshot(); obj[key] = c.checked; A.changed({ structural }); });
  return el('label', { class: 'check' }, c, ' ', label);
}
function multiInput(obj, key, list) {
  const box = el('div', { class: 'chips' });
  obj[key] = obj[key] || [];
  for (const v of list) {
    const c = el('input', { type: 'checkbox' });
    c.checked = obj[key].includes(v.id);
    c.addEventListener('change', () => {
      A.snapshot();
      obj[key] = c.checked ? [...obj[key], v.id] : obj[key].filter(x => x !== v.id);
      A.changed({});
    });
    box.append(el('label', { class: 'chip' }, c, v.name));
  }
  return box;
}
function stringListInput(obj, key, placeholder, { numbers = false } = {}) {
  const e = el('input', { type: 'text', placeholder });
  e.value = (obj[key] || []).join(', ');
  e.addEventListener('focus', () => A.snapshot());
  e.addEventListener('input', () => {
    const v = e.value.split(',').map(s => s.trim()).filter(Boolean);
    obj[key] = numbers ? v.map(Number).filter(Number.isInteger) : v;
    A.changed({});
  });
  return e;
}
function heroFilterEditor(f, n, V, ev, id) {
  // Liste (vom Erzeuger, z. B. Bengram S18): nur anzeigen, die Auswahl kann nur einen Knoten
  f.append(row($t('Nicht derselbe wie'), Array.isArray(n.exclude_ref) ? el('span', {}, n.exclude_ref.join(', '))
    : refSelect(n, 'exclude_ref', 'hero', ev, id)));
  if (Object.values(ev?.nodes || {}).some(x => x.auto_success))
    f.append(row($t('Nicht ohne Probe bestanden bei'), refSelect(n, 'exclude_auto', 'hero', ev, id)),
      hint($t('Optional: nicht die Helden, die diese Probe ohne Würfeln bestanden haben (automatischer Erfolg, z. B. Hexenbesen).')));
  f.append(row($t('Geschlecht'), selectInput(n, 'sex', Object.entries(SEXES), { structural: false })));
  f.append(boolInput(n, 'npc_only', $t('nur NPC-Begleiter (keine eigenen Helden)'), { structural: true }));
  if (!n.npc_only) f.append(boolInput(n, 'no_companions', $t('keine NPC-Begleiter (nur eigene Helden)'), { structural: false }));
  if (n.npc_only) f.append(el('div', { class: 'lbl2' }, $t('außer diesen NPC')), multiInput(n, 'exclude_companions', V.companions));
  f.append(row($t('Platz leer'), textInput(n, 'slot_empty', { placeholder: $t('optional, z. B. legs (ohne Beinkleid)') })));
  const st = [['', $t('(egal)')], ...V.statuses.map(x => [x.id, x.name])];
  f.append(row($t('Mit Zustand'), selectInput(n, 'has_status', st, { parse: v => v || null, structural: false })),
    row($t('Ohne Zustand'), selectInput(n, 'lacks_status', st, { parse: v => v || null, structural: false })));
  if (V.classes.length) f.append(el('div', { class: 'lbl2' }, V.mode === 'dsa' ? $t('Nur Heldentypen (leer = alle)') : $t('Nur Klassen (leer = alle)')), multiInput(n, 'classes', V.classes));
  f.append(boolInputFn($t('nur Helden mit bestimmter Waffe in der Hand'), !!n.wielding, on => { if (on) n.wielding = { talents: [], items: [] }; else delete n.wielding; }));
  if (n.wielding) {
    f.append(el('div', { class: 'lbl2' }, $t('Waffentalent der Waffe in der Hand (ODER)')), multiInput(n.wielding, 'talents', V.weaponTalents));
    const it = el('input', { type: 'text', placeholder: $t('Item-IDs, mit Komma') });
    it.value = (n.wielding.items || []).join(', ');
    it.addEventListener('focus', () => A.snapshot());
    it.addEventListener('change', () => { n.wielding.items = it.value.split(',').map(x => x.trim()).filter(Boolean).map(x => V.itemById.get(x)?.id ?? x); A.changed({ structural: true }); });
    f.append(row($t('oder Gegenstände'), it));
  }
  f.append(boolInputFn($t('nur Helden, die einen Gegenstand tragen'), !!n.carrying, on => { if (on) n.carrying = { items: [], slot: null }; else delete n.carrying; }));
  if (n.carrying) {
    const ci = el('input', { type: 'text', placeholder: $t('Item-IDs, mit Komma (ODER)') });
    ci.value = (n.carrying.items || []).join(', ');
    ci.addEventListener('focus', () => A.snapshot());
    ci.addEventListener('change', () => { n.carrying.items = ci.value.split(',').map(x => x.trim()).filter(Boolean).map(x => V.itemById.get(x)?.id ?? x); A.changed({ structural: true }); });
    f.append(row($t('Gegenstände'), ci), row($t('an Platz'), textInput(n.carrying, 'slot', { placeholder: $t('leer = irgendwo, „body“ = am Körper, z. B. feet') })));
  f.append(boolInput(n.carrying, 'all', $t('alle genannten Gegenstände (statt einer davon)'), { structural: false }),
    boolInput(n.carrying, 'negate', $t('umgekehrt: nur Helden, die das NICHT tragen'), { structural: false }));
  }
}

const btn = (label, onclick, cls = '') => el('button', { type: 'button', class: cls, onclick }, label);

// Stichwort wählen (mit „+ neu“ für eigene Stichwörter); allowEmpty = Eintrag „—“ mit Bedeutung emptyLabel
function topicPicker(obj, key, V, { allowEmpty = false, emptyLabel = '—', exclude = [] } = {}) {
  const list = V.topics.filter(t => t.id === obj[key] || !exclude.includes(t.id));
  const entries = [...(allowEmpty ? [['', emptyLabel]] : []), ...(obj[key] && !V.topics.some(t => t.id === obj[key]) ? [[obj[key], `? (${obj[key]})`]] : []),
    ...list.map(t => [t.id, t.name + (V.mode === 'dsa' && t.nr != null ? ` (${t.nr})` : '') + (t.rule_option ? $t(' (nur mit Schalter)') : '')])];
  const s = selectInput(obj, key, entries, { structural: true });
  const add = btn('+ neu', async () => {
    const t = await A.createTopic();
    if (!t) return;
    A.snapshot();
    obj[key] = t.id;
    A.changed({ structural: true });
  }, 'mini');
  add.title = $t('Neues eigenes Stichwort anlegen (landet in vocab/{0}/topics_custom.json)', V.mode);
  return el('span', { class: 'itempick' }, s, add);
}

// Name und Porträt einer Person (Gesprächsbeginn, Sprecherwechsel). DSA: Name auch als Verweis auf den Originaltext (name_ref).
function personEditor(f, n, V, { optional = false } = {}) {
  if (V.R.textRefs) {
    f.append(boolInputFn($t('Name aus Originaltext (Verweis)'), !!n.name_ref, on => {
      if (on) { n.name_ref = [{ file: 'LOW48.TLK', index: 0 }]; delete n.name; } else { delete n.name_ref; n.name = ''; }
    }));
  }
  if (n.name_ref) {
    const r = refList(n.name_ref)[0];
    n.name_ref = [r];
    const fi = textInput(r, 'file', { placeholder: 'DATEI.TLK', structural: true });
    const ix = intInput(r, 'index', { min: 0, structural: true });
    ix.classList.add('narrow');
    f.append(row($t('Name'), fi, ix), el('div', { class: 'ltxprev' }, ltxText(r) ?? '…'));
  } else {
    f.append(row($t('Name'), textInput(n, 'name', { placeholder: optional ? $t('leer = Name bleibt') : $t('Name der Person, z. B. Niodara Egenbrand') })));
  }
  if (optional) f.append(boolInputFn($t('neues Porträt'), n.portrait != null, on => {
    if (on) n.portrait = V.mode === 'dsa' ? { file: 'HEADS.NVF', index: 0 } : ''; else delete n.portrait;
  }));
  if (n.portrait && typeof n.portrait === 'object') f.append(row($t('Porträt'), el('div', { class: 'pair' }, textInput(n.portrait, 'file', { placeholder: 'HEADS.NVF' }), intInput(n.portrait, 'index', { min: 0 }))));
  else if (n.portrait != null) f.append(row($t('Porträt'), textInput(n, 'portrait', { placeholder: $t('Bilddatei, z. B. portraits/schmiedin.png') })));
}

// Voraussetzung (Bedingungsgruppe) an einem Listeneintrag – wie bei MC-Antworten
function requiresEditor(g, o, V, file, label = $t('Voraussetzung')) {
  o.requires = normalizeRequires(o.requires);
  g.append(boolInputFn(label, !!o.requires, on => { o.requires = on ? { combine: 'and', conditions: [defaultCondition('flag', V)] } : null; }));
  if (!o.requires) return;
  const r = o.requires;
  if (r.conditions.length > 1) g.append(row($t('Verknüpfung'), selectInput(r, 'combine', [['and', $t('UND (alle)')], ['or', $t('ODER (eine)')]], { structural: false })));
  r.conditions.forEach((c, ci) => {
    const ce = conditionEditor(c, nc => { r.conditions[ci] = nc; }, V, file);
    if (r.conditions.length > 1) ce.prepend(el('div', { class: 'grouphead' }, el('b', {}, `${label} ${ci + 1}`),
      btn('✕', () => { A.snapshot(); r.conditions.splice(ci, 1); A.changed({ structural: true }); }, 'mini')));
    g.append(ce);
  });
  g.append(btn('+ ' + label, () => { A.snapshot(); r.conditions.push(defaultCondition('flag', V)); A.changed({ structural: true }); }, 'small'));
}

// ------------------------------------------------------------ Fachliche Editoren
function statSelect(obj, key, V, kinds = V.R.checkKinds, { forCheck = true } = {}) {
  const s = obj[key];
  const kindEntries = Object.entries(kinds);
  if (!kinds[s.kind]) kindEntries.unshift([s.kind, `? (${s.kind})`]);
  const kind = options(el('select'), kindEntries, s.kind);
  kind.addEventListener('change', () => {
    A.snapshot();
    obj[key] = { ...s, kind: kind.value, id: (V.lists[kind.value] || []).find(x => !(forCheck && x.no_check))?.id };
    delete obj[key].direction;
    if (kind.value === 'ocean_against') obj[key].direction = 'high';
    A.changed({ structural: true });
  });
  const id = el('select');
  const list = (V.lists[s.kind] || []).filter(x => !(s.kind === 'skill' && x.category === 'combat') && !(forCheck && x.no_check));
  if (!list.some(x => String(x.id) === String(s.id))) id.append(el('option', { value: '', selected: true }, $t('? (wählen)')));
  const cats = s.kind === 'skill' ? V.skillCategories.filter(c => c.id !== 'combat') : s.kind === 'spell' ? V.spellCategories : null;
  if (cats) {
    for (const c of cats) {
      const g = el('optgroup', { label: c.name });
      options(g, list.filter(x => x.category === c.id).map(x => [x.id, x.name]), s.id);
      id.append(g);
    }
  } else options(id, list.map(x => [x.id, x.name]), s.id);
  id.addEventListener('change', () => {
    A.snapshot();
    s.id = listId(V, s.kind, id.value);
    A.changed({});
  });
  return el('div', { class: 'pair' }, kind, id);
}

function checkEditor(holder, key, V) {
  const box = el('div', { class: 'group' });
  box.append(row($t('Probe'), statSelect(holder, key, V)));
  const c = holder[key];
  if (c.kind === 'ocean_against') box.append(row($t('Richtung'), selectInput(c, 'direction', Object.entries(OCEAN_DIRECTIONS), { structural: false })),
    hint($t('Handeln gegen die eigene Natur (Regelsystem 3.3): je ausgeprägter der Wert in dieser Richtung, desto schwerer.')));
  const mod = intInput(c, 'modifier');
  mod.step = V.R.modStep;
  box.append(row($t('Modifikator'), mod), hint(V.R.modHint));
  if (V.mode === 'dsa' && c.kind !== 'value') box.append(boolInput(c, 'add_mr', $t('Magieresistenz des Helden als Zuschlag (z. B. Gifte, Zauber)'), { structural: false }),
    boolInput(c, 'at_zero', $t('Auch ein um genau einen Punkt verfehlter Wurf gelingt (Regelvariante A10)'), { structural: false }));
  box.append(row($t('Zuschlag (Formel)'), textInput(c, 'modifier_expr', { placeholder: $t('optional, z. B. reise_a3_event_state*3+5') })),
    hint($t('Wird zum Modifikator addiert: Zahlen, Zählernamen, + − * / ( ), min(), max(), party_size.')));
  if (V.mode === 'mireth' && c.kind === 'skill') box.append(row($t('OCEAN-Einfluss'), selectInput(c, 'ocean_modifier',
    [['', '—'], ...V.lists.ocean.map(o => [o.id, o.name])], { parse: v => v || undefined, structural: false })),
    hint($t('Der OCEAN-Wert verändert die Probe (Regelsystem 3.1), z. B. Empfindsamkeit bei Selbstbeherrschung.')));
  if (c.kind === 'combat' && String(c.id).endsWith('_equipped')) {
    box.append(el('div', { class: 'lbl2' }, $t('Nur wenn die ausgerüstete Waffe dazugehört (ODER; leer = jede Waffe)')),
      multiInput(c, 'require_groups', V.itemGroups.filter(g => g.id !== 'ammunition')),
      hint($t('Beispiel „Seil durchtrennen“: nur „schneidend“ – mit einer Keule geht es dann nicht.')));
  }
  return box;
}

function hiddenCheckEditor(h, V, ev = null, selfId = null) {
  const box = el('div');
  box.append(checkEditor(h, 'check', V));
  const perf = Object.entries(PERFORMERS).filter(([k]) => k !== 'ref' || ev);
  box.append(row($t('Wer würfelt'), selectInput(h, 'performer', perf)));
  if (h.performer === 'ref') box.append(row($t('Held aus'), refSelect(h, 'ref', 'hero', ev, selfId)), hint($t('Derselbe Held, der dort gewürfelt hat bzw. betroffen war.')));
  if (h.performer === 'best' || h.performer === 'worst') {
    box.append(boolInputFn($t('Auswahl nach anderem Wert'), !!h.select_by, on => {
      h.select_by = on ? { kind: h.check.kind, id: h.check.id } : null;
    }));
    if (h.select_by) box.append(row($t('Auswahl nach'), statSelect(h, 'select_by', V)));
  }
  if ((h.performer === 'best' || h.performer === 'worst' || h.performer === 'random_one') && ev) {
    box.append(row($t('Nicht derselbe wie'), refSelect(h, 'exclude_ref', 'hero', ev, selfId)),
      hint($t('Optional: ist der gefundene Held derselbe wie dort, nimmt Godot den nächsten (im Original oft „der erste, sonst der zweite“).')));
  }
  if (h.performer === 'all' || h.performer === 'random_some') {
    box.append(row($t('Erfolg wenn'), selectInput(h, 'success_rule', Object.entries(SUCCESS_RULES), {
      onChange: () => { if (h.success_rule === 'count' && !h.count) h.count = { what: 'success', op: '>=', value: 1 }; },
    })));
    if (h.success_rule === 'count') {
      box.append(row($t('Anzahl'), el('div', { class: 'pair' }, selectInput(h.count, 'what', Object.entries(COUNT_WHAT), { structural: false }),
        selectInput(h.count, 'op', OPS, { structural: false }), textInput(h.count, 'value', { placeholder: $t('z. B. 2 oder party/2') }))),
      hint($t('Wert: Zahl oder „party/2“ (halbe Gruppe, abgerundet). {hero:…} ist der erste Held mit Erfolg.')));
    }
  }
  return box;
}

// Automatischer Erfolg einer Probe (auto_success): passende Helden würfeln nicht, ein Fenster nennt sie (DSA: die Hexe mit
// Hexenbesen fliegt über Gruben, Wasser und Eis, Schalter no_broom_flight)
function autoSuccessEditor(f, n, V, id) {
  f.append(boolInputFn($t('Automatischer Erfolg bei Heldentyp'), !!n.auto_success, on => {
    if (on) n.auto_success = { classes: [], items: [], rule: '' }; else { delete n.auto_success; delete n.auto_success_text; }
  }));
  if (!n.auto_success) return;
  const a = n.auto_success;
  if (V.classes.length) f.append(el('div', { class: 'lbl2' }, V.mode === 'dsa' ? $t('Heldentypen (leer = alle)') : $t('Klassen (leer = alle)')), multiInput(a, 'classes', V.classes));
  const ai = el('input', { type: 'text', placeholder: $t('Item-IDs, mit Komma (ODER); leer = keiner nötig') });
  ai.value = (a.items || []).join(', ');
  ai.addEventListener('focus', () => A.snapshot());
  ai.addEventListener('change', () => { a.items = ai.value.split(',').map(x => x.trim()).filter(Boolean).map(x => V.itemById.get(x)?.id ?? x); A.changed({}); });
  f.append(row($t('mit Gegenstand'), ai), hint($t('Der Held muss einen davon bei sich tragen (nicht zerbrochen).')));
  f.append(row($t('Regelvariante'), textInput(a, 'rule', { placeholder: $t('optional, z. B. no_broom_flight') })),
    hint($t('Steht dieser Schalter an (wie DSA2), gibt es keinen automatischen Erfolg.')));
  f.append(row($t('Text'), textInput(n, 'auto_success_text', { rows: 2, placeholder: $t('leer = „… gelingt das ohne Probe.“') })),
    hint($t('Fenster für jeden Helden, der ohne Würfeln besteht; {hero:{0}} = dieser Held. Würfelt niemand, geht es beim Ausgang „ohne Probe (Klasse)“ weiter (unverbunden: „geschafft“). Beim besten Helden geht ein passender vor.', id)));
}

function boolInputFn(label, value, set) {
  const c = el('input', { type: 'checkbox' });
  c.checked = value;
  c.addEventListener('change', () => { A.snapshot(); set(c.checked); A.changed({ structural: true }); });
  return el('label', { class: 'check' }, c, ' ', label);
}

function itemPicker(obj, key, V) {
  const e = el('input', { type: 'text', list: 'dl-items', placeholder: $t('Name oder Nummer tippen …') });
  e.value = obj[key] != null ? itemName(obj[key], V) : '';
  e.addEventListener('focus', () => { A.snapshot(); e.select(); });
  e.addEventListener('change', () => {
    const m = e.value.match(/\[([^\]]+)\]\s*$/) || e.value.match(/^\s*([a-z0-9_]+)\s*$/);
    let id = m && V.itemById.has(m[1]) ? V.itemById.get(m[1]).id : null;
    if (id == null) {
      const hit = V.items.find(x => x.name.toLowerCase() === e.value.trim().toLowerCase());
      if (hit) id = hit.id;
    }
    obj[key] = id;
    e.value = obj[key] != null ? itemName(obj[key], V) : '';
    A.changed({});
  });
  const add = btn('+ neu', async () => {
    const it = await A.createItem(e.value && !/\]$/.test(e.value) ? e.value.trim() : '');
    if (!it) return;
    A.snapshot();
    obj[key] = it.id;
    A.changed({ structural: true });
  }, 'mini', );
  add.title = $t('Neuen eigenen Gegenstand anlegen (landet in vocab/{0}/items_custom.json)', V.mode);
  return el('span', { class: 'itempick' }, e, add);
}

function queryEditor(q, V) {
  const box = el('div', { class: 'group' });
  box.append(row($t('Verknüpfung'), selectInput(q, 'op', [['any', $t('ODER (eines davon)')], ['all', $t('UND (alle)')]], { structural: false })));
  q.terms.forEach((t, i) => {
    const term = el('div', { class: 'term' });
    const isProp = t.item == null && !t.type && !t.group && t.magic != null;
    const mode = options(el('select'), [['item', $t('Item')], ['group', $t('Gruppe')], ['type', $t('Typ')], ['prop', $t('Eigenschaft')]],
      t.group ? 'group' : t.type ? 'type' : isProp ? 'prop' : 'item');
    mode.addEventListener('change', () => {
      A.snapshot();
      q.terms[i] = mode.value === 'type' ? { type: V.itemTypes[0].id, subtype: null, count: t.count || 1 }
        : mode.value === 'group' ? { group: V.itemGroups[0].id, count: t.count || 1 }
        : mode.value === 'prop' ? { magic: true, count: t.count || 1 } : { item: null, count: t.count || 1 };
      A.changed({ structural: true });
    });
    term.append(mode);
    if (t.group || t.type || isProp) {
      const magic = options(el('select'), [['', isProp ? $t('(wählen)') : $t('magisch egal')], ['true', $t('magisch')], ['false', $t('nicht magisch')]],
        t.magic === true ? 'true' : t.magic === false ? 'false' : '');
      magic.addEventListener('change', () => {
        A.snapshot();
        if (magic.value === '') delete t.magic; else t.magic = magic.value === 'true';
        A.changed({ structural: false });
      });
      term.append(magic);
    }
    if (isProp) {
      // nur die Eigenschaft: jeder (nicht) magische Gegenstand
    } else if (t.group) {
      term.append(selectInput(t, 'group', V.itemGroups.map(x => [x.id, x.name]), { structural: false }));
    } else if (t.type) {
      term.append(selectInput(t, 'type', V.itemTypes.map(x => [x.id, x.name]), { onChange: () => { t.subtype = null; } }));
      const ty = V.itemTypes.find(x => x.id === t.type);
      if (ty?.subtypes.length) term.append(selectInput(t, 'subtype', [['', $t('(alle)')], ...ty.subtypes.map(s => [s.id, s.name])], { parse: v => v || null }));
    } else term.append(itemPicker(t, 'item', V));
    const cnt = intInput(t, 'count', { min: 1 });
    cnt.classList.add('narrow');
    term.append(el('span', { class: 'dim' }, '×'), cnt);
    if (q.terms.length > 1) term.append(btn('✕', () => { A.snapshot(); q.terms.splice(i, 1); A.changed({ structural: true }); }, 'mini'));
    box.append(term);
  });
  box.append(btn($t('+ Bedingung'), () => { A.snapshot(); q.terms.push({ item: null, count: 1 }); A.changed({ structural: true }); }, 'small'));
  return box;
}

function conditionEditor(c, setC, V, file) {
  const box = el('div', { class: 'group' });
  const kinds = Object.entries(conditionKinds(V)).filter(([k]) => k !== 'biome' || file.category === 'overland_random');
  if (!kinds.some(([k]) => k === c.kind)) kinds.unshift([c.kind, `? (${c.kind})`]);
  const kind = options(el('select'), kinds, c.kind);
  kind.addEventListener('change', () => { A.snapshot(); setC(defaultCondition(kind.value, V)); A.changed({ structural: true }); });
  box.append(row($t('Art'), kind));
  const cmp = (key = 'value') => row($t('Vergleich'), el('div', { class: 'pair' }, selectInput(c, 'op', OPS, { structural: false }), intInput(c, key)));
  if (WORLD_LIST_CONDS.includes(c.kind)) {
    box.append(multiInput(c, 'values', V.world[c.kind] || []), hint($t('Wahr, wenn einer der Werte zutrifft.')));
    return box;
  }
  switch (c.kind) {
    case 'snow_cover':
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('Schnee liegt')], ['false', $t('kein Schnee')]], { parse: v => v === 'true' })));
      break;
    case 'stat':
      box.append(row($t('Wert'), statSelect(c, 'stat', V, V.R.statKinds, { forCheck: false })));
      box.append(row($t('Wessen'), selectInput(c, 'who', Object.entries(STAT_WHO))));
      if (c.who === 'ref') box.append(row($t('Held aus'), refSelect(c, 'ref', 'hero', A.currentEvent(), null)));
      if (c.who === 'refs') box.append(row($t('Helden aus'), stringListInput(c, 'refs', $t('Knoten mit Komma, z. B. select_hero_1, select_hero_2'))),
        hint($t('Summe der Werte dieser Helden, z. B. KK zweier Helden, die gemeinsam etwas heben. Der Vergleichswert darf eine Formel mit Würfeln sein.')));
      box.append(c.who === 'refs' ? row($t('Vergleich'), el('div', { class: 'pair' }, selectInput(c, 'op', OPS, { structural: false }), textInput(c, 'value', { placeholder: $t('Zahl oder Formel, z. B. 33-1W5') }))) : cmp());
      if (c.who === 'average') box.append(hint($t('Durchschnitt über alle Helden der Gruppe (abgerundet), z. B. „AP im Schnitt < 101“.')));
      break;
    case 'counter':
      box.append(row($t('Zähler'), textInput(c, 'counter', { placeholder: $t('Name des Zählers') })), cmp());
      break;
    case 'clock':
      box.append(row($t('Von'), textInput(c, 'from', { placeholder: 'HH:MM' })), row($t('Bis'), textInput(c, 'to', { placeholder: 'HH:MM' })),
        hint($t('Wahr, wenn von < Uhrzeit ≤ bis (über Mitternacht: von > bis).')));
      break;
    case 'travel_phase':
      box.append(multiInput(c, 'values', TRAVEL_PHASES), hint($t('Wo auf dem Reiseabschnitt das Ereignis gerade auslöst.')));
      break;
    case 'travel_from':
      box.append(row($t('Kreuzungen'), stringListInput(c, 'values', $t('Nummern, z. B. 1, 92'))), hint($t('Startkreuzung des laufenden Abschnitts (REISE.md).')));
      break;
    case 'god_favor':
      box.append(row($t('Gott'), selectInput(c, 'god', V.gods.map(g => [g.id, g.name]), { parse: v => +v, structural: false })), cmp());
      break;
    case 'engine':
      box.append(row($t('Name'), textInput(c, 'name', { placeholder: $t('z. B. clinking_items') })), row($t('Argumente'), stringListInput(c, 'args', $t('optional, mit Komma'))));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('wahr')], ['false', $t('falsch')]], { parse: v => v === 'true', structural: false })));
      box.append(hint($t('Für seltene Prüfungen des Spiels, die keinen eigenen Baustein haben. Die Namen stehen in README.md („Engine-Funktionen“).')));
      break;
    case 'status':
      box.append(row($t('Zustand'), selectInput(c, 'status', V.statuses.map(x => [x.id, x.name]), { structural: false })));
      box.append(row($t('Wer'), selectInput(c, 'who', Object.entries(STATUS_WHO))));
      if (c.who === 'ref') box.append(row($t('Held aus'), refSelect(c, 'ref', 'hero', A.currentEvent(), null)));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('hat ihn')], ['false', $t('hat ihn nicht')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'measure':
      box.append(row($t('Wessen'), selectInput(c, 'who', Object.entries(STAT_WHO), { structural: false })), cmp(),
        hint($t('Maß 0–100: ') + V.measure.map(m => `${m.name} ${m.min}–${m.max}`).join(', ')));
      break;
    case 'nutrition':
      box.append(row($t('Wessen'), selectInput(c, 'who', Object.entries(STAT_WHO), { structural: false })), cmp(),
        hint($t('Stufen: ') + V.nutrition.map(m => `${m.id} = ${m.name}`).join(', ')));
      break;
    case 'trait':
      box.append(row($t('Kniff'), selectInput(c, 'trait', V.traits.map(t => [t.id, t.name]), { structural: false })));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('irgendein Held hat ihn')], ['false', $t('niemand hat ihn')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'quality':
      box.append(row($t('Probe aus'), refSelect(c, 'ref', 'hero', A.currentEvent(), null)), cmp(),
        hint($t('Qualitätsstufe (QS) der gelungenen Probe in jenem Knoten; misslungen = QS 0.')));
      break;
    case 'class': case 'people':
      box.append(multiInput(c, 'values', c.kind === 'class' ? V.classes : V.peoples));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('mindestens einer in der Gruppe')], ['false', $t('keiner in der Gruppe')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'topic':
      box.append(row($t('Stichwort'), topicPicker(c, 'topic', V)));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('die Gruppe kennt es')], ['false', $t('die Gruppe kennt es nicht')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'flag':
      box.append(row($t('Flag'), flagInput(c, 'flag', file)));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('gesetzt')], ['false', $t('nicht gesetzt')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'companion':
      box.append(row($t('Gefährte'), selectInput(c, 'companion', [['any', $t('irgendein Begleiter')], ...(c.companion === 'any' || V.companions.some(x => x.id === c.companion) ? [] : [[c.companion, '? ' + c.companion]]), ...V.companions.map(x => [x.id, x.name])])));
      if (c.companion === 'any') box.append(row($t('außer'), stringListInput(c, 'except', $t('Kennungen mit Komma, z. B. agdan'))));
      box.append(row($t('Zustand'), selectInput(c, 'state', Object.entries(COMPANION_STATES), { structural: false })));
      box.append(row($t('Bedingung'), selectInput(c, 'value', [['true', $t('trifft zu')], ['false', $t('trifft nicht zu')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'party_mark':
      box.append(row($t('Merkmal'), textInput(c, 'mark', { placeholder: $t('z. B. poltergeist') })));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('gesetzt')], ['false', $t('nicht gesetzt')]], { parse: v => v === 'true', structural: false })));
      box.append(hint($t('Merkmal der aktiven Gruppe (Knoten „Gruppe“, Aktion „Merkmal“); es bleibt bei der Gruppe, auch wenn sie geteilt wird.')));
      break;
    case 'timer':
      box.append(row($t('Zeitgeber'), textInput(c, 'timer', { placeholder: $t('Name, z. B. bz2_patrol') })));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('läuft noch')], ['false', $t('abgelaufen (oder nie gesetzt)')]], { parse: v => v === 'true', structural: false })));
      box.append(hint($t('Zeitgeber setzt der Knoten „Zeitgeber“; sie laufen mit der Spielzeit ab und stehen im Spielstand.')));
      break;
    case 'field':
      box.append(row($t('Felder'), textInput(c, 'fields', { placeholder: 'z. B. 10,0; 10,3; 12,1-3' })),
        hint($t('Das Feld, das das Ereignis ausgelöst hat (Blick oder Feldwechsel), sonst das der Gruppe. Bereiche „x,y1-y2“ oder „x1-x2,y“.')));
      break;
    case 'forced_march':
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('Eilmarsch an')], ['false', $t('kein Eilmarsch')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'rule_option':
      box.append(row($t('Schalter'), textInput(c, 'option', { placeholder: $t('z. B. horseflies_hero_screen') })),
        row($t('Zustand'), selectInput(c, 'value', [['true', $t('an (wie DSA2)')], ['false', $t('aus (Regelwerk/modern)')]], { parse: v => v === 'true', structural: false })),
        hint($t('Name eines Schalters aus RuleOptions (godot/rules/rule_options.gd, Liste in docs/regeln/ABWEICHUNGEN_DSA2.md); der Spieler stellt ihn im Optionsmenü.')));
      break;
    case 'movement':
      box.append(multiInput(c, 'values', [{ id: 'forward', name: $t('vorwärts') }, { id: 'backward', name: $t('rückwärts') }]),
        hint($t('Wie die Gruppe zuletzt gegangen ist, z. B. rückwärts über eine Bolzenfalle.')));
      break;
    case 'given_item':
      box.append(row($t('Gegeben in'), refSelect(c, 'ref', 'item', A.currentEvent(), null)));
      box.append(row($t('Art'), options(el('select', { onchange: e => { A.snapshot(); if (e.target.value === 'item') { c.item = c.item ?? null; delete c.price; delete c.op; } else { delete c.item; c.op = '>'; c.price = 500; } A.changed({ structural: true }); } }),
        [['item', $t('ein bestimmter Gegenstand')], ['price', $t('Wert in Heller')]], 'item' in c ? 'item' : 'price')));
      if ('item' in c) box.append(row($t('Gegenstand'), itemPicker(c, 'item', V)));
      else box.append(row($t('Wert'), el('div', { class: 'pair' }, selectInput(c, 'op', OPS, { structural: false }), intInput(c, 'price'))), hint($t('Preis × Preiseinheit des Gegenstands.')));
      box.append(row($t('Bedingung'), selectInput(c, 'value', [['true', $t('trifft zu')], ['false', $t('trifft nicht zu')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'container':
      box.append(row($t('Behälter'), el('div', { class: 'pair' }, selectInput(c, 'container', [['chest', $t('Truhe (Nummer)')], ['stock', $t('Vorrat (ID)')]], { structural: false }), textInput(c, 'id', { placeholder: $t('z. B. 48 bzw. spoil_57') }))));
      box.append(row($t('Gegenstände'), stringListInput(c, 'items', $t('Nummern mit Komma, z. B. 350, 351'), { numbers: true })));
      box.append(row($t('Prüfung'), selectInput(c, 'op', [['all', $t('alle liegen darin')], ['any_missing', $t('mindestens einer fehlt')]], { structural: false })));
      box.append(row($t('Bedingung'), selectInput(c, 'value', [['true', $t('trifft zu')], ['false', $t('trifft nicht zu')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'check_result':
      box.append(row($t('Probe aus'), refSelect(c, 'ref', 'hero', A.currentEvent(), null)));
      box.append(row($t('Ergebnis'), selectInput(c, 'what', Object.entries(CHECK_RESULTS), { structural: false })));
      box.append(row($t('Bedingung'), selectInput(c, 'value', [['true', $t('trifft zu')], ['false', $t('trifft nicht zu')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'item':
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('vorhanden')], ['false', $t('nicht vorhanden')]], { parse: v => v === 'true', structural: false })));
      box.append(queryEditor(c.query, V));
      box.append(row($t('Nur bei Held aus'), refSelect(c, 'ref', 'hero', A.currentEvent(), null)));
      break;
    case 'equipped': {
      box.append(row($t('Wer'), selectInput(c, 'who', Object.entries(EQUIPPED_WHO), { structural: false })));
      box.append(row($t('Zustand'), selectInput(c, 'value', [['true', $t('ausgerüstet')], ['false', $t('nicht ausgerüstet')]], { parse: v => v === 'true', structural: false })));
      box.append(row($t('Art'), selectInput(c, 'mode', Object.entries(EQUIPPED_MODES))));
      if (c.mode === 'item') box.append(row($t('Waffe'), itemPicker(c, 'item', V)));
      else if (c.mode === 'group') box.append(row($t('Gruppe'), selectInput(c, 'group', [['', $t('(wählen)')], ...V.itemGroups.map(g => [g.id, g.name])], { parse: v => v || null, structural: false })));
      else box.append(row($t('Talent'), selectInput(c, 'talent', V.weaponTalents.map(s => [s.id, s.name]), { parse: v => V.weaponTalents.find(t => String(t.id) === v)?.id ?? v, structural: false })));
      box.append(hint($t('Wahr, wenn die gerade ausgerüstete Waffe passt (Godot prüft die Waffe in der Hand).')));
      break;
    }
    case 'money': case 'party_size':
      box.append(cmp());
      if (c.kind === 'money') box.append(hint(V.R.money.hint));
      break;
  }
  return box;
}

function flagInput(obj, key, file) {
  if (!obj[key]) obj[key] = A.flagPrefix();
  const e = textInput(obj, key, { placeholder: $t('z. B. random_ueberland_001_etwas_passiert') });
  e.setAttribute('list', 'dl-flags');
  const dl = document.getElementById('dl-flags');
  dl.replaceChildren(...A.eventFlags().map(f => el('option', { value: f })));
  const info = el('div', { class: 'flaginfo' });
  const upd = () => {
    const other = A.flagElsewhere(obj[key]);
    info.replaceChildren(...(other.length ? [el('span', { class: 'error' }, $t('In anderem Ereignis gefunden: ') + other.map(o => `${o.title} (${o.event})`).join(', '))] : []));
  };
  e.addEventListener('input', upd);
  upd();
  return el('div', { class: 'flagbox' }, e, info);
}

function refSelect(obj, key, kind, ev, selfId) {
  const entries = [['', $t('(wählen)')]];
  for (const [id, n] of Object.entries(ev.nodes)) {
    if (id === selfId) continue;
    const p = producesOf(n);
    if (p === kind || (kind === 'hero' && (p === 'item' || p === 'heroes'))) entries.push([id, `${id} – ${TYPES[n.type].name}`]);
  }
  return selectInput(obj, key, entries, { parse: v => v || null });
}

// {hero:random_X} gilt nur in den Zweigen „Treffer“/„kein Treffer“ des Würfelns je Held
function inPerHeroBranch(ev, rid, selfId) {
  const n = ev.nodes[rid];
  const seen = new Set();
  const st = [n.next.hit, n.next.miss].filter(Boolean);
  while (st.length) { const x = st.pop(); if (seen.has(x) || !ev.nodes[x]) continue; seen.add(x); st.push(...Object.values(ev.nodes[x].next).filter(Boolean)); }
  return seen.has(selfId);
}
const heroSources = (ev, selfId) => Object.entries(ev.nodes).filter(([k, n]) => k !== selfId && ['hero', 'item'].includes(producesOf(n))
  && !(n.type === 'random' && !inPerHeroBranch(ev, k, selfId)));

function placeholderBar(textarea, ev, selfId, V) {
  const bar = el('div', { class: 'phbar' });
  const insert = t => {
    const s = textarea.selectionStart ?? textarea.value.length;
    textarea.focus();
    textarea.setRangeText(t, s, textarea.selectionEnd ?? s, 'end');
    textarea.dispatchEvent(new Event('input'));
  };
  for (const [id, n] of heroSources(ev, selfId)) {
    bar.append(btn(`{hero:${id}}`, () => insert(`{hero:${id}}`), 'tag'));
    if (producesOf(n) === 'item') bar.append(btn(`{item:${id}}`, () => insert(`{item:${id}}`), 'tag'));
  }
  for (const [id, n] of Object.entries(ev.nodes)) {
    if (producesOf(n) === 'heroes') bar.append(btn(`{heroes:${id}}`, () => insert(`{heroes:${id}}`), 'tag'));
    if (n.type === 'random' && n.mode === 'each_hero' && !inPerHeroBranch(ev, id, selfId)) {
      bar.append(btn(`{heroes:${id}.hit}`, () => insert(`{heroes:${id}.hit}`), 'tag'), btn(`{heroes:${id}.miss}`, () => insert(`{heroes:${id}.miss}`), 'tag'));
    }
  }
  const comp = options(el('select', { class: 'tagsel' }), [['', $t('Gefährte einfügen …')], ...V.companions.map(c => [c.id, c.name])], '');
  comp.addEventListener('change', () => { if (comp.value) insert(`{companion:${comp.value}}`); comp.value = ''; });
  bar.append(comp);
  // Pronomen: {hero:check_1:er} → „er“/„sie“, {hero:check_1:seinem} → „seinem“/„ihrem“
  const who = [...heroSources(ev, selfId).map(([k]) => [`hero:${k}`, k]),
    ...V.companions.map(c => [`companion:${c.id}`, c.name])];
  const pr = options(el('select', { class: 'tagsel' }), [['', $t('Pronomen …')], ...who.flatMap(([w, l]) => PRONOUNS.map(f => [`{${w}:${f}}`, `${l}: ${f}/${PRONOUN_FEM[f]}`]))], '');
  pr.addEventListener('change', () => { if (pr.value) insert(pr.value); pr.value = ''; });
  bar.append(pr);
  return bar;
}

// Verweis(e) auf Originaltexte (DSA): Datei + Nummer, Text nur zur Anzeige
function textRefEditor(obj, V, ev, selfId) {
  const box = el('div', { class: 'group' });
  const refs = refList(obj.text_ref);
  box.append(boolInputFn($t('Originaltext (LTX-Verweis statt Wortlaut)'), refs.length > 0, on => {
    if (on) { obj.text_ref = [{ file: 'SECTION.LTX', index: 0 }]; delete obj.text; } else { delete obj.text_ref; delete obj.text_args; obj.text = ''; }
  }));
  if (!refs.length) return box;
  obj.text_ref = refs;
  refs.forEach((r, i) => {
    const f = textInput(r, 'file', { placeholder: 'DATEI.LTX' });
    f.addEventListener('change', () => { r.file = r.file.toUpperCase(); A.changed({ structural: true }); });
    const ix = intInput(r, 'index', { min: 0, structural: true });
    ix.classList.add('narrow');
    const cnt = ltxCount(r.file);
    box.append(row($t('Text {0}', i + 1), f, ix, cnt != null ? el('span', { class: 'dim' }, `/${cnt - 1}`) : '',
      refs.length > 1 ? btn('✕', () => { A.snapshot(); refs.splice(i, 1); A.changed({ structural: true }); }, 'mini') : ''));
    box.append(el('div', { class: 'ltxprev' }, ltxText(r) ?? '…'));
  });
  box.append(btn($t('+ Text anhängen'), () => { A.snapshot(); refs.push({ file: refs[refs.length - 1].file, index: refs[refs.length - 1].index + 1 }); A.changed({ structural: true }); }, 'small'));
  box.append(row('%s =', stringListInput(obj, 'text_args', $t('z. B. {hero:hidden_check_1}, {companion:antharon}'))),
    hint($t('Platzhalter für die %s im Originaltext, der Reihe nach, mit Komma getrennt.')));
  const srcs = heroSources(ev, selfId).map(([k]) => `{hero:${k}}`);
  if (srcs.length) box.append(el('div', { class: 'dim' }, $t('Verfügbar: ') + srcs.join(' ')));
  return box;
}

function imageEditor(n) {
  const box = el('div');
  const obj = typeof n.image === 'object' && n.image ? n.image : null;
  box.append(boolInputFn($t('Bild (Datei + Nummer)'), !!obj, on => {
    n.image = on ? { file: '', index: 0 } : undefined;
    if (!on) { delete n.image; delete n.image_position; }
  }));
  if (obj) {
    const refresh = () => { const img = box.querySelector('.evw-img'); if (img) img.src = imageUrl(obj); };
    const file = textInput(obj, 'file', { placeholder: $t('z. B. F_STREET.NVF'), onDone: refresh });
    const index = intInput(obj, 'index', { min: 0 });
    index.addEventListener('change', refresh);
    box.append(row($t('Bild'), el('div', { class: 'pair' }, file, index)));
  } else if (typeof n.image === 'string') box.append(row($t('Bild'), textInput(n, 'image', { placeholder: $t('optional, Dateiname') })));
  if (n.image) {
    n.image_position ||= 'top_left';
    box.append(row($t('Bildlage'), selectInput(n, 'image_position', IMAGE_POSITIONS, {
      onChange: () => { if (n.image_position === 'top_left') delete n.image_position; } })));
    if (n.image_position === 'top_left') delete n.image_position;
    if (obj) box.append(windowPreview(n, obj));
  }
  return box;
}

// Ecke des Würfelfensters (Vorgabe oben links, dann fehlt das Feld)
function dicePositionRow(n) {
  n.dice_position ||= 'top_left';
  const s = selectInput(n, 'dice_position', DICE_POSITIONS, { onChange: () => { if (n.dice_position === 'top_left') delete n.dice_position; } });
  if (n.dice_position === 'top_left') delete n.dice_position;
  return row($t('Würfelfenster'), s);
}

const imageUrl = img => `/api/image?mode=dsa&file=${encodeURIComponent(img.file || '')}&index=${img.index || 0}`;

// Vorschau des Textfensters nach den Regeln des Originals (Bild mit Rahmen, Text fließt am Bild vorbei
// und läuft darunter über die volle Breite; docs/formate/EREIGNISFENSTER.md). Breite wie im Spiel 224 px.
function windowPreview(n, img) {
  const pos = n.image_position || 'top_left';
  const pic = el('img', { class: $t('evw-img evw-') + pos, src: imageUrl(img), alt: `${img.file} #${img.index}` });
  pic.addEventListener('error', () => pic.replaceWith(el('div', { class: $t('evw-img evw-missing evw-') + pos },
    $t('Bild fehlt – python tools/ereignisbilder_godot.py'))));
  // Originaltexte: CR (vom Server als \n geliefert) bricht nur in der festen Fensterbreite des Originals um,
  // „@“ immer (wie NltTexts); eigene Texte brechen bei \n um
  let text = displayText(n) || $t('(kein Text)');
  if (refList(n.text_ref).length) text = text.replace(/[\r\n]/g, ' ');
  return el('div', { class: 'evw' }, pic, ...text.split(/[\n@]/).map(line => el('p', {}, line)));
}

function effectEditor(n, V) {
  const box = el('div');
  const stats = Object.entries(V.R.effectStats);
  if (!V.R.effectStats[n.stat]) stats.unshift([n.stat, `? (${n.stat})`]);
  box.append(row($t('Was'), selectInput(n, 'stat', stats, { onChange: () => {
    if (n.stat === 'value' && !n.value) n.value = { kind: 'attribute', id: V.lists.attribute[0].id };
    if (n.stat === 'wetness') n.amount = 'wet';
  } })));
  if (n.stat.startsWith('status')) {
    box.append(row($t('Zustand'), selectInput(n, 'status', [['', $t('(wählen)')], ...V.statuses.map(s => [s.id, s.name])], { parse: v => v || null, structural: false })));
    if (n.stat === 'status_add') box.append(row($t('Chance %'), textInput(n, 'chance', { placeholder: $t('leer = sicher; Zahl oder Formel, z. B. 40-strength') })), hint($t('Trifft jeden Betroffenen nur mit dieser Chance. Formel: Eigenschafts-IDs des Helden, Zahlen, + − * /.')));
  } else if (n.stat.startsWith('trait')) {
    box.append(row($t('Kniff'), selectInput(n, 'trait', [['', $t('(wählen)')], ...V.traits.map(t => [t.id, t.name])], { parse: v => v || null, structural: false })));
  } else if (n.stat === 'engine') {
    box.append(row($t('Name'), textInput(n, 'name', { placeholder: $t('z. B. refill_water') })), row($t('Argumente'), stringListInput(n, 'args', $t('optional, mit Komma'))),
      hint($t('Für seltene Spielabläufe ohne eigenen Baustein; Liste in README.md („Engine-Funktionen“).')));
  } else if (n.stat === 'wetness') {
    box.append(row($t('Nässe'), selectInput(n, 'amount', V.world.wetness.map(w => [w.id, w.name]), { structural: false })));
  } else if (n.stat === 'dialog_anger') {
    box.append(row($t('Gespräch'), textInput(n, 'dialog', { placeholder: $t('Gesprächs-ID, z. B. lowangen.LOW53') })),
      row($t('Menge'), textInput(n, 'amount', { placeholder: $t('=0 setzt zurück, +1 mehr Ärger') })),
      hint($t('Ärger, den die Person aus dem Gespräch nachträgt (ab der Geduld redet sie nicht mehr).')));
  } else if (n.stat === 'weapon_break') {
    box.append(row($t('Waffen'), selectInput(n, 'slots', [['all', $t('alle Waffen (auch im Rucksack)')], ['body', $t('nur getragene Waffen')]], { structural: false })),
      row($t('Änderung'), textInput(n, 'amount', { placeholder: $t('z. B. +1 oder -2') })),
      hint($t('Bruchzähler jeder Waffe der Betroffenen (Betrifft: Gruppe = alle Helden, Held aus Knoten = nur dieser). Je höher, desto eher bricht die Waffe im Kampf (gleiche AT- und PA-Würfe, ab 4: W12 + Zähler ≥ 16); über dem Bruchfaktor gilt sie als beschädigt. Grenzen 0 bis 20, unzerbrechliche Waffen bleiben.')));
  } else if (n.stat === 'item_destroy') {
    box.append(row($t('Platz'), textInput(n, 'slot', { placeholder: $t('z. B. left_hand, feet, oder Slotname') })));
    box.append(row($t('Chance %'), intInput(n, 'chance', { min: 0, max: 100, allowEmpty: true })));
    box.append(boolInput(n, 'keep_personal', $t('persönliche/besondere Gegenstände bleiben erhalten'), { structural: false }));
    box.append(boolInput(n, 'keep_quest', $t('questrelevante Gegenstände bleiben erhalten'), { structural: false }));
    box.append(row($t('Ausnahmen'), stringListInput(n, 'keep_items', $t('Item-Nummern, die nie verloren gehen, z. B. 255, 256'), { numbers: true })));
  } else {
    if (n.stat === 'value') {
      if (!n.value) n.value = { kind: 'attribute', id: V.lists.attribute[0].id };
      box.append(row($t('Wert'), statSelect(n, 'value', V, V.R.statKinds, { forCheck: false })));
    }
    box.append(row($t('Menge'), textInput(n, 'amount', { placeholder: $t('z. B. -1W6+2 oder 5') })),
      hint($t('Zahl, Würfel (W) oder Formel: „-1W6“ = Schaden, „+3“ = Heilung, „=15“ setzt auf genau 15, „-30*party_size“, „+(1W6+4)/2“. Im Text: {value:{0}} = tatsächliche Menge.', n.id || 'knoten')));
    if (n.stat === 'money') box.append(hint(V.R.money.hint));
    if ((n.stat === 'ap' || n.stat === 'money') && n.target === 'party') box.append(boolInput(n, 'split', $t('Gesamtmenge gleichmäßig auf die lebenden Helden verteilen'), { structural: false }));
    if (n.stat === 'god_favor') box.append(row($t('Gott'), selectInput(n, 'god', [['all', $t('alle Götter')], ['birth', $t('Geburtsgott des Helden (Betrifft)')], ...V.gods.map(g => [g.id, g.name])], { parse: v => (v === 'birth' || v === 'all') ? v : +v, structural: false })));
    if (n.stat === 'value' || ['le', 'life', 'ae', 'astral'].includes(n.stat)) {
      box.append(row($t('Grenze'), intInput(n, 'limit', { allowEmpty: true })), hint($t('Optional: nicht über (bei +) bzw. unter (bei −) diesen Wert, z. B. „höchstens 1 LE übrig“ oder „KL höchstens 17“.')));
    }
    if (n.stat === 'value') box.append(row($t('Dauer (Stunden)'), intInput(n, 'duration_hours', { min: 1, allowEmpty: true })), hint($t('Leer = dauerhaft.')));
    if (V.mode === 'dsa' && n.stat === 'ae') box.append(boolInput(n, 'spell_cost', $t('wie Zauberkosten (nur Zauberkundige; Magier mit Stab ab Stufe 4 zahlen 2 weniger)'), { structural: false }));
  }
  return box;
}

// ------------------------------------------------------------ Knotenformulare
function nodeForm(n, id, ctx) {
  const { V, file, ev } = ctx;
  const f = el('div');
  switch (n.type) {
    case 'speaker':
      personEditor(f, n, V, { optional: true });
      f.append(hint($t('Wechselt, wer spricht: Name und/oder Porträt gelten für die folgenden Texte (z. B. ein zweiter Gesprächspartner kommt dazu).')));
      break;
    case 'dialog_start': {
      if (n.portrait === undefined) n.portrait = V.mode === 'dsa' ? null : '';
      personEditor(f, n, V);
      if (n.portrait == null && V.mode === 'dsa') f.append(btn($t('+ Porträt'), () => { A.snapshot(); n.portrait = { file: 'HEADS.NVF', index: 0 }; A.changed({ structural: true }); }, 'small'));
      f.append(row($t('Geduld'), intInput(n, 'tolerance', { min: 0, allowEmpty: true })),
        hint($t('Leer = unbegrenzt. Godot führt je Person einen Ärger-Zähler (im Spielstand). Ist er beim Ansprechen ≥ Geduld, läuft „redet nicht“ statt des Gesprächs; der Abschied senkt ihn um 1. ') +
          $t('Im Gespräch: Zähler „dialog_anger“ (dieses Gesprächs), in Formeln auch „tolerance“.')));
      if (V.mode === 'dsa') f.append(row($t('Ort/Auslöser'), textInput(n, 'where', { placeholder: $t('nur Doku, z. B. Hesinde-Tempel (9,10)') })));
      if (n.dsa) f.append(el('div', { class: 'dim' }, $t('Original: {0}{1}{2}{3}', n.dsa.tlk || '', n.dsa.partner != null ? $t(' Partner ') + n.dsa.partner : '', n.dsa.number != null ? $t(' · Gesprächsnummer 0x') + n.dsa.number.toString(16) : '', n.dsa.callback ? $t(' · Rückruf ') + n.dsa.callback : '')));
      f.append(hint($t('Begrüßung läuft zuerst. Danach stehen Stichwörter (rechts im Gesprächsfenster) und Antworten (Adventure-Auswahl) zur Wahl; ') +
        $t('jeder Zweig kehrt an seinem Ende dorthin zurück. „Abschied“ läuft, wenn der Spieler das Gespräch beendet. Ohne Stichwörter und Antworten endet das Gespräch nach der Begrüßung (Dialogbaum). ') +
        $t('Ein Knoten „Ende“ beendet das Gespräch sofort.')));
      break;
    }
    case 'topics': {
      const used = n.entries.map(e => e.topic);
      const rest = V.topics.filter(t => !used.includes(t.id));
      f.append(el('div', { class: 'toolrow' },
        btn($t('+ alle verfügbaren ({0})', rest.length), () => { A.snapshot(); n.entries.push(...allTopicEntries(V, n.entries)); A.changed({ structural: true }); }, 'small'),
        btn($t('alle entfernen'), () => { A.snapshot(); for (const e of n.entries) delete n.next[e.id]; n.entries = []; A.changed({ structural: true }); }, 'small danger')));
      const pick = { topic: rest[0]?.id ?? '' };
      f.append(row($t('Stichwort'), topicPicker(pick, 'topic', V, { exclude: used }),
        btn('+', () => {
          if (!pick.topic || used.includes(pick.topic)) return;
          A.snapshot();
          const nr = Math.max(0, ...n.entries.map(e => parseInt(String(e.id).slice(1), 10) || 0)) + 1;
          n.entries.push(topicEntry(V.topics.find(t => t.id === pick.topic) || { id: pick.topic }, 'k' + nr, V));
          A.changed({ structural: true });
        }, 'mini')));
      f.append(hint($t('Jedes Stichwort hat einen eigenen Ausgang. Ohne Zweig (oder nicht in der Liste) antwortet die Person wie bei „unbekanntes Stichwort“; ist das nicht verbunden, nimmt Godot die allgemeine Antwort „dazu weiß ich nichts“. ') +
        (V.mode === 'dsa' ? $t('Im Original stehen die Themen 0–6 immer im Fragemenü, 7–41 wenn das Gespräch sie kennt, alle weiteren erst nach „Stichwort lernen“.') : $t('Fragen kann die Gruppe nur Stichwörter, die sie kennt (rechts im Gesprächsfenster), außer „immer fragbar“.'))));
      n.entries.forEach((e, i) => {
        const g = el('div', { class: 'group compact' });
        g.append(el('div', { class: 'grouphead' }, el('b', {}, `${i + 1}. ${topicName(V, e.topic)}`), el('code', {}, e.id),
          i > 0 ? btn('▲', () => { A.snapshot(); [n.entries[i - 1], n.entries[i]] = [n.entries[i], n.entries[i - 1]]; A.changed({ structural: true }); }, 'mini') : '',
          btn('−', () => { A.snapshot(); n.entries.splice(i, 1); delete n.next[e.id]; A.changed({ structural: true }); }, 'mini danger')));
        g.append(row($t('Fragbar'), selectInput(e, 'visible', Object.entries(TOPIC_VISIBLE), { structural: true })));
        requiresEditor(g, e, V, file);
        const own = V.topics.find(t => t.id === e.topic);
        if (own?.rule_option) g.append(hint($t('Nur mit dem Schalter „{0}“. Das Spiel bietet dieses Stichwort dann in jedem Gespräch an; ein Zweig hier ersetzt die allgemeine Antwort aus own_topics.json.', own.rule_label || own.rule_option)));
        f.append(g);
      });
      break;
    }
    case 'answers':
      f.append(hint($t('Adventure-Antworten: stehen zusammen mit den Stichwörtern zur Wahl, jeder Zweig kehrt danach hierher zurück. „nur einmal“ = verschwindet nach der Wahl; „gesperrt“ = erst nach „Antwort freischalten“.')));
      n.options.forEach((o, i) => {
        const g = el('div', { class: 'group' });
        g.append(el('div', { class: 'grouphead' }, el('b', {}, $t('Antwort {0}', i + 1)), el('code', {}, o.id),
          i > 0 ? btn('▲', () => { A.snapshot(); [n.options[i - 1], n.options[i]] = [n.options[i], n.options[i - 1]]; A.changed({ structural: true }); }, 'mini') : '',
          n.options.length > 1 ? btn('✕', () => { A.snapshot(); n.options.splice(i, 1); delete n.next[o.id]; A.changed({ structural: true }); }, 'mini') : ''));
        if (V.R.textRefs) g.append(textRefEditor(o, V, ev, id));
        if (!refList(o.text_ref).length) {
          const ta = textInput(o, 'text', { rows: 2 });
          g.append(ta, placeholderBar(ta, ev, id, V));
        }
        g.append(boolInput(o, 'once', $t('nur einmal wählbar (verschwindet danach)')), boolInput(o, 'hidden', $t('anfangs gesperrt (erst nach „Antwort freischalten“)')));
        requiresEditor(g, o, V, file);
        if (o.requires) {
          g.append(row($t('Sonst'), selectInput(o, 'unavailable', [['hide', $t('ausblenden')], ['disable', $t('ausgegraut zeigen')]])));
          if (o.unavailable === 'disable') g.append(row($t('Tooltip'), textInput(o, 'unavailable_hint', { placeholder: $t('z. B. Ihr kennt den Namen noch nicht.') })));
        }
        f.append(g);
      });
      f.append(btn($t('+ Antwort'), () => {
        A.snapshot();
        const nr = Math.max(0, ...n.options.map(o => parseInt(o.id.slice(1), 10) || 0)) + 1;
        n.options.push({ id: 'a' + nr, text: '', requires: null, unavailable: 'hide', once: false });
        A.changed({ structural: true });
      }, 'small'));
      break;
    case 'common_answer':
      f.append(row($t('Liste'), selectInput(n, 'list', Object.entries(COMMON_LISTS), { structural: false })));
      if (n.list === 'true' || n.list === 'false') f.append(row($t('Thema'), topicPicker(n, 'topic', V, { allowEmpty: true, emptyLabel: $t('(Stichwort dieses Zweigs)') })));
      f.append(hint(V.mode === 'dsa' ? $t('Godot wählt zufällig einen Text aus der Liste des Originals (XDIALOG.DAT: TALKS_nn.LTX bzw. STDTALKS.LTX, Sonderlisten 100–102).')
        : $t('Godot wählt zufällig einen Satz aus dem allgemeinen Antwortvorrat (je Stichwort bzw. Sonderliste).')));
      break;
    case 'answer_toggle': {
      const ans = Object.values(ev.nodes).find(x => x.type === 'answers');
      f.append(row($t('Antwort'), selectInput(n, 'option', [['', $t('(wählen)')], ...(ans?.options || []).map(o => [o.id, `${o.id} – ${(displayText(o) || $t('(leer)')).slice(0, 40)}`])])));
      f.append(row($t('Aktion'), selectInput(n, 'value', [['true', $t('freischalten')], ['false', $t('sperren')]], { parse: v => v === 'true', structural: false })));
      break;
    }
    case 'learn_topic':
      f.append(row($t('Stichwort'), topicPicker(n, 'topic', V)));
      f.append(row($t('Aktion'), selectInput(n, 'value', [['true', $t('lernen (erscheint im Gesprächsfenster)')], ['false', $t('vergessen')]], { parse: v => v === 'true', structural: false })));
      f.append(hint($t('Das Wissen gilt für die ganze Gruppe und alle Gespräche (Spielstand).')));
      break;
    case 'sequence':
      f.append(row($t('Nach dem letzten'), selectInput(n, 'after_last', Object.entries(SEQUENCE_AFTER), { structural: true })));
      n.branches.forEach((b, i) => {
        f.append(row($t('{0}. Mal', i + 1), el('code', {}, b.id), boolInput(b, 'stay', $t('rückt nicht weiter')),
          n.branches.length > 1 ? btn('✕', () => { A.snapshot(); n.branches.splice(i, 1); delete n.next[b.id]; A.changed({ structural: true }); }, 'mini') : ''));
      });
      f.append(btn($t('+ Zweig'), () => {
        A.snapshot();
        const nr = Math.max(0, ...n.branches.map(b => parseInt(b.id.slice(1), 10) || 0)) + 1;
        n.branches.push({ id: 's' + nr });
        A.changed({ structural: true });
      }, 'small'), hint($t('Godot merkt sich je Knoten (im Spielstand), wie oft er erreicht wurde. „rückt nicht weiter“: dieser Zweig wiederholt sich, bis anderswo weitergeschaltet wird (DSA: negative Aktion).')));
      break;
    case 'start': {
      f.append(row($t('Wiederholung'), selectInput(n, 'repeat', Object.entries(REPEAT))));
      if (n.trigger) {
        const t = n.trigger;
        f.append(el('h4', {}, $t('Auslöser')));
        const ch = el('input', { type: 'number', min: 0, max: 100, step: 0.1 });
        ch.value = t.chance ?? '';
        ch.addEventListener('focus', () => A.snapshot());
        ch.addEventListener('input', () => { t.chance = ch.value === '' ? null : parseFloat(ch.value); A.changed({}); });
        f.append(row($t('Chance %'), ch), hint($t('Leer lassen, wenn nur die verdeckte Probe auslöst. Kommazahlen erlaubt (z. B. 0,5 = W200).')));
        f.append(boolInputFn($t('Verdeckte Probe'), !!t.hidden_check, on => {
          t.hidden_check = on ? { check: { kind: 'skill', id: V.R.defaults.perception, modifier: 0 }, performer: 'best', select_by: null, success_rule: 'any' } : null;
        }));
        if (t.hidden_check) {
          f.append(hiddenCheckEditor(t.hidden_check, V));
          f.append(row($t('Auslösen bei'), selectInput(t, 'fire_on', [['success', $t('Gelingen')], ['failure', $t('Misslingen')]], { structural: false })));
        }
      }
      const clockKind = { v: n.clock?.at != null ? 'at' : n.clock?.every_minutes != null ? 'every' : n.clock?.flag != null ? 'flag' : '' };
      f.append(row($t('Zeit-/Merkerauslöser'), selectInput(clockKind, 'v', [['', $t('– (kein)')], ['at', $t('täglich um …')], ['every', $t('alle … Minuten')], ['flag', $t('wenn sich ein Merker ändert')]], {
        onChange: () => { if (!clockKind.v) delete n.clock; else n.clock = clockKind.v === 'at' ? { at: '08:00' } : clockKind.v === 'every' ? { every_minutes: 60 } : { flag: '', op: '==', value: 1 }; } })));
      if (n.clock?.at != null) f.append(row($t('Uhrzeit'), textInput(n.clock, 'at', { placeholder: $t('hh:mm, z. B. 08:00 (00:00 = Tageswechsel)') })));
      if (n.clock?.every_minutes != null) f.append(row($t('Minuten'), intInput(n.clock, 'every_minutes', { min: 1 })));
      if (n.clock?.flag != null) {
        f.append(row($t('Merker'), flagInput(n.clock, 'flag', file)),
          row($t('Bedingung'), el('div', { class: 'pair' }, selectInput(n.clock, 'op', ['==', '!=', '<', '<=', '>', '>='].map(o => [o, o]), { structural: false }),
            intInput(n.clock, 'value'))));
      }
      if (n.clock) {
        f.append(boolInput(n.clock, 'per_hero', $t('einmal je verfügbarem Helden (Auswahl „auslösender Held“)'), { structural: false }),
          boolInput(n.clock, 'outside', $t('erst, wenn die Gruppe draußen ist (in der Stadt- bzw. Dungeonansicht, nicht in einem Gebäude)'), { structural: false }));
        f.append(hint($t('Godot startet das Ereignis, sobald die Spielzeit diese Uhrzeit überschreitet, so viele Minuten vergangen sind (nach Schlafen oder Rasten so oft, wie Takte vergangen sind) bzw. der Merker sich so ändert – überall; Ort und Voraussetzungen prüft das Ereignis selbst mit Bedingungen.')));
      }
      if (V.mode === 'dsa') {
        f.append(row($t('Auslöser/Ort'), textInput(n, 'where', { placeholder: $t('nur Doku, z. B. Feldwechsel auf (4,16), Blick auf (14,11)') })),
          hint($t('Wo das Ereignis auslöst, legt Godot fest: in Städten und Dungeons eine EventTrigger-Ebene der Kartenszene, auf der Reise ein Marker der Weltkarte. Hier nur zur Orientierung.')));
      }
      if (file.category === 'overland_random' && V.mode === 'dsa') {
        f.append(el('h4', {}, $t('Strecken')));
        f.append(el('div', { class: 'lbl2' }, $t('Nur in diesen Landschaften (leer = alle)')), multiInput(n, 'landscapes', V.world.landscape));
        f.append(row($t('Nur Strecken'), stringListInput(n, 'routes', $t('Abschnittsnummern, mit Komma getrennt'))));
        f.append(row($t('Nie Strecken'), stringListInput(n, 'routes_not', $t('Abschnittsnummern, mit Komma getrennt'))),
          hint($t('Godot setzt das Ereignis als Marker auf jede passende Strecke mit Zufallsbegegnungen (SECTION Byte 8 = 0); „Nur Strecken“ leer = alle.')));
      }
      if (file.category === 'camp_night') {
        f.append(el('h4', {}, $t('Lager')));
        f.append(row($t('Wann'), selectInput(n, 'camp_phase', [['night', $t('nachts (Besucher)')], ['morning', $t('nach dem Aufwachen')]], { structural: false })));
        f.append(row($t('Lagerstrecken'), stringListInput(n, 'routes', $t('Abschnittsnummern, mit Komma getrennt'))));
        f.append(row($t('Nie Strecken'), stringListInput(n, 'routes_not', $t('Abschnittsnummern, mit Komma getrennt'))),
          hint($t('Nachts: Bei einem nächtlichen Vorfall ohne Lagergefecht nimmt Godot das erste noch nicht erlebte Ereignis, dessen Lagerstrecken den Abschnitt des Lagers enthalten (nur nachts; schläft nicht die ganze Gruppe, nur mit 70 %). Auf der Weltkarte steht es als Marker „L:“ an diesen Strecken. Nach dem Aufwachen laufen alle Ereignisse dieser Phase.')));
      }
      if (file.category === 'overland_random' && V.mode === 'mireth') {
        f.append(el('h4', {}, 'Wo'));
        f.append(row($t('Ort'), selectInput(n, 'location', Object.entries(LOCATIONS), { structural: false })));
        f.append(el('div', { class: 'lbl2' }, $t('Nur in diesen Biomen (leer = überall)')), multiInput(n, 'biome', V.world.biome));
        f.append(el('div', { class: 'lbl2' }, $t('Nie in diesen Biomen')), multiInput(n, 'biome_not', V.world.biome));
        f.append(el('div', { class: 'lbl2' }, $t('Nur bei diesem Wetter (leer = immer)')), multiInput(n, 'weather', V.world.weather));
        f.append(el('div', { class: 'lbl2' }, $t('Nur bei dieser Temperatur (leer = immer)')), multiInput(n, 'temperature', V.world.temperature));
        f.append(el('div', { class: 'lbl2' }, $t('Nur bei diesem Wind (leer = immer)')), multiInput(n, 'wind', V.world.wind));
        f.append(row($t('Nur Strecken'), stringListInput(n, 'routes', $t('IDs, mit Komma getrennt'))));
        f.append(row($t('Nie Strecken'), stringListInput(n, 'routes_not', $t('IDs, mit Komma getrennt'))));
      }
      break;
    }
    case 'text': case 'comment': case 'diary': {
      if (n.type === 'diary') {
        // Eintragen (Text, Kennung) oder einen früheren Eintrag über seine Kennung löschen
        f.append(row($t('Aktion'), selectInput(n, 'action', [['add', $t('Eintragen')], ['remove', $t('Eintrag löschen')]])));
        f.append(row($t('Kennung'), textInput(n, 'entry_id', { placeholder: n.action === 'remove' ? $t('Kennung des Eintrags') : $t('leer = {0}.{1}', ev?.id || $t('Ereignis'), id) })));
        f.append(hint(n.action === 'remove'
          ? $t('Löscht alle Einträge mit dieser Kennung aus dem Tagebuch (z. B. eine überholte Spur).')
          : $t('Das Datum kommt aus der Spielzeit, der Ort aus der Lage der Gruppe. Über die Kennung kann ein späteres Ereignis den Eintrag wieder löschen.')));
        if (n.action === 'remove') break;
      }
      if (n.type !== 'comment' && V.R.textRefs) f.append(textRefEditor(n, V, ev, id));
      if (!refList(n.text_ref).length) {
        const ta = textInput(n, 'text', { rows: 8 });
        f.append(ta);
        if (n.type !== 'comment') f.append(placeholderBar(ta, ev, id, V));
      }
      if (n.type === 'text') f.append(imageEditor(n));
      break;
    }
    case 'mc':
      f.append(boolInputFn($t('abbrechbar (ESC/Rechtsklick → Ausgang „abgebrochen“)'), !!n.cancelable, on => { if (on) n.cancelable = true; else { delete n.cancelable; delete n.next?.cancelled; } }),
        hint($t('Für Menüs, die sich wiederholen, bis der Spieler abbricht: die Antworten führen zurück zur Auswahl.')));
      n.options.forEach((o, i) => {
        const g = el('div', { class: 'group' });
        const head = el('div', { class: 'grouphead' }, el('b', {}, $t('Antwort {0}', i + 1)),
          i > 0 ? btn('▲', () => { A.snapshot(); [n.options[i - 1], n.options[i]] = [n.options[i], n.options[i - 1]]; A.changed({ structural: true }); }, 'mini') : '',
          i < n.options.length - 1 ? btn('▼', () => { A.snapshot(); [n.options[i + 1], n.options[i]] = [n.options[i], n.options[i + 1]]; A.changed({ structural: true }); }, 'mini') : '',
          n.options.length > 1 ? btn('✕', () => { A.snapshot(); n.options.splice(i, 1); delete n.next[o.id]; A.changed({ structural: true }); }, 'mini') : '');
        g.append(head);
        if (V.R.textRefs) g.append(textRefEditor(o, V, ev, id));
        if (!refList(o.text_ref).length) {
          const ta = textInput(o, 'text', { rows: 2 });
          g.append(ta, placeholderBar(ta, ev, id, V));
        }
        o.requires = normalizeRequires(o.requires);
        g.append(boolInputFn($t('Voraussetzung'), !!o.requires, on => { o.requires = on ? { combine: 'and', conditions: [defaultCondition('flag', V)] } : null; }));
        if (o.requires) {
          const r = o.requires;
          if (r.conditions.length > 1) g.append(row($t('Verknüpfung'), selectInput(r, 'combine', [['and', $t('UND (alle)')], ['or', $t('ODER (eine)')]], { structural: false })));
          r.conditions.forEach((c, ci) => {
            const ce = conditionEditor(c, nc => { r.conditions[ci] = nc; }, V, file);
            if (r.conditions.length > 1) ce.prepend(el('div', { class: 'grouphead' }, el('b', {}, $t('Voraussetzung {0}', ci + 1)),
              btn('✕', () => { A.snapshot(); r.conditions.splice(ci, 1); A.changed({ structural: true }); }, 'mini')));
            g.append(ce);
          });
          g.append(btn($t('+ Voraussetzung'), () => { A.snapshot(); r.conditions.push(defaultCondition('item', V)); A.changed({ structural: true }); }, 'small'));
          g.append(row($t('Sonst'), selectInput(o, 'unavailable', [['hide', $t('ausblenden')], ['disable', $t('ausgegraut zeigen')]])));
          if (o.unavailable === 'disable') g.append(row($t('Tooltip'), textInput(o, 'unavailable_hint', { placeholder: $t('z. B. Ihr benötigt zum Fällen des Baumes eine Axt.') })));
        }
        f.append(g);
      });
      f.append(btn($t('+ Antwort'), () => {
        A.snapshot();
        const nr = Math.max(0, ...n.options.map(o => parseInt(o.id.slice(1), 10) || 0)) + 1;
        n.options.push({ id: 'o' + nr, text: '', requires: null, unavailable: 'hide' });
        A.changed({ structural: true });
      }, 'small'));
      break;
    case 'random':
      n.mode = n.mode || 'once';
      f.append(row($t('Würfeln'), selectInput(n, 'mode', [['once', $t('einmal (Zweige nach Prozent)')], ['each_hero', $t('für jeden Helden einzeln')]], { onChange: () => {
        // Eine bestehende Verbindung als „danach“ bzw. „sonst“ übernehmen
        const keep = Object.values(n.next).find(Boolean);
        n.next = keep ? { [n.mode === 'each_hero' ? 'after' : 'else']: keep } : {};
      } })));
      if (n.mode === 'each_hero') {
        const pc = intInput(n, 'percent', { min: 0, max: 100 });
        pc.classList.add('narrow');
        f.append(row($t('Treffer-Chance'), pc, el('span', { class: 'dim' }, $t('% je Held'))),
          hint($t('„Treffer“/„kein Treffer“ laufen für jeden Helden einzeln und kehren danach zurück; {hero:') + id + $t('} ist dort der gerade gewürfelte Held. ') +
            $t('Danach: „niemand getroffen“ bzw. „alle getroffen“ (falls verbunden), sonst „danach“. Nach dem Wurf nennen {heroes:') + id + '.hit} / {heroes:' + id + $t('.miss} die Betroffenen.')));
        break;
      }
      n.branches.forEach((b, i) => {
        const p = intInput(b, 'percent', { min: 0, max: 100 });
        p.classList.add('narrow');
        f.append(row($t('Zweig {0}', i + 1), p, el('span', { class: 'dim' }, '%'),
          btn('✕', () => { A.snapshot(); n.branches.splice(i, 1); delete n.next[b.id]; A.changed({ structural: true }); }, 'mini')));
      });
      f.append(btn($t('+ Zweig'), () => {
        A.snapshot();
        const nr = Math.max(0, ...n.branches.map(b => parseInt(b.id.slice(1), 10) || 0)) + 1;
        n.branches.push({ id: 'b' + nr, percent: 10 });
        A.changed({ structural: true });
      }, 'small'), hint($t('Der Rest bis 100 % geht an „sonst“.')));
      break;
    case 'jump':
      f.append(row($t('Andere Datei'), textInput(n, 'file', { placeholder: $t('leer = diese Datei, sonst z. B. stadt_gemein.devt'), structural: true })));
      if (n.file) f.append(row($t('Ziel'), textInput(n, 'event', { placeholder: $t('Ereignis-ID in der anderen Datei') })));
      else f.append(row($t('Ziel'), selectInput(n, 'event', [['', $t('(wählen)')], ...file.events.map(e => [e.id, `${e.id} – ${e.title}`])], { parse: v => v || null })));
      f.append(boolInput(n, 'return', $t('Zum Ereignis zurückkehren')),
        hint($t('An: das Zielereignis läuft wie ein Unterprogramm und danach geht es hier über „weiter“ weiter (Zähler, Helden und tmp_-Werte teilen beide). Ein Ende „erledigt“ im Ziel kehrt zurück, Abbruch und Spielende beenden auch dieses Ereignis. Aus: Sprung ohne Rückkehr.')));
      break;
    case 'identify_item':
      f.append(row($t('Was'), selectInput(n, 'mode', [['choose', $t('Spieler wählt Held und Gegenstand')], ['ref', $t('Gegenstand aus Knoten (z. B. Item geben)')], ['hero', $t('alle Gegenstände eines Helden')], ['party', $t('alle Gegenstände aller Helden')]])));
      if (n.mode === 'ref') f.append(row($t('Gegenstand aus'), refSelect(n, 'ref', 'item', ev, id)));
      if (n.mode === 'hero') f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
      f.append(hint($t('Wie ein sicher gelungener Analüs: Magisches gilt danach als erkannt („(magisch)“ beim Anschauen). Im Text: {identify_result} = der Befund (bei mehreren eine Zeile je Gegenstand).')));
      break;
    case 'rest':
      f.append(row($t('Art'), selectInput(n, 'mode', [['sleep', $t('Schlafen (Zeit vergeht, Regeneration)')], ['camp', $t('Lager aufschlagen (Lagerbildschirm)')]])));
      if (n.mode !== 'camp') {
        f.append(row($t('Stunden'), textInput(n, 'hours', { placeholder: '8' })), row($t('Schlafqualität'), textInput(n, 'quality', { placeholder: '0' })),
          hint($t('Jeder verfügbare Held schläft wie in der Herberge: LE/AE je W6 + Qualität (wie im Original).')));
      } else {
        f.append(hint($t('Öffnet den Lagerbildschirm der Stadt bzw. des Dungeons; das Ereignis endet hier, danach steht die Gruppe wieder auf ihrem Feld. Ein Schlafbonus je Held für die Lagernacht kommt aus dem Zähler camp_sleep_bonus (vorher setzen).')));
      }
      break;
    case 'godot_scene': {
      f.append(row($t('Szene'), textInput(n, 'scene', { placeholder: 'res://locations/minigames/MemoryGame.tscn' })));
      const pick = el('input', { type: 'file', accept: '.tscn' });
      pick.addEventListener('change', () => {
        const name = pick.files[0]?.name || '';
        if (!name.endsWith('.tscn')) { toast($t('Bitte eine .tscn-Datei wählen – eine andere Datei kann im Spiel zum Absturz führen.'), 'warn'); return; }
        A.snapshot();
        n.scene = n.scene && n.scene.endsWith('/' + name) ? n.scene : 'res://' + name;
        A.changed({ structural: false });
        toast($t('Pfad bitte prüfen: der Browser kennt nur den Dateinamen, der Ordner unter res:// fehlt.'), 'warn');
      });
      f.append(row($t('Datei wählen'), pick));
      if (n.scene && !n.scene.endsWith('.tscn')) f.append(el('div', { class: 'warn' }, $t('Keine .tscn-Datei – das Spiel kann daran abstürzen. Bitte eine Szene (.tscn) wählen.')));
      f.append(row($t('Ergebnis in Zähler'), flagInput(n, 'counter', file)),
        hint($t('Die Szene meldet ihr Ende mit dem Signal finished(result); das Ergebnis (Zahl) landet in diesem Zähler, z. B. tmp_result. Das Ereignis wartet so lange.')));
      break;
    }
    case 'hero_screen':
      f.append(row($t('Held'), refSelect(n, 'ref', 'hero', ev, id)), hint($t('Leer = der erste verfügbare Held; in der Heldenansicht blättert der Spieler selbst weiter.')));
      f.append(boolInput(n, 'confirm', $t('danach fragen, ob alles erledigt ist'), { structural: false }));
      if (n.confirm !== false) f.append(row($t('Rückfrage'), textInput(n, 'confirm_text', { placeholder: $t('leer = „Habt Ihr alles erledigt? Danach geht es weiter.“') })),
        hint($t('Antworten „Ja, weiter“ und „Nein, zurück zur Heldenansicht“; bei Nein öffnet sich die Heldenansicht erneut.')));
      break;
    case 'end':
      f.append(row($t('Ergebnis'), selectInput(n, 'result', [['done', $t('erledigt')], ['abort', $t('Abbruch (einmaliges Ereignis bleibt offen)')], ['game_over', $t('Spielende (Gruppe tot)')], ['game_won', $t('Spiel gewonnen (nach dem Outro)')]])));
      break;
    case 'hidden_check':
      f.append(hiddenCheckEditor(n, V, ev, id));
      autoSuccessEditor(f, n, V, id);
      f.append(boolInput(n, 'secret', $t('geheim: auch bei offenen Proben kein Würfelfenster und kein Eintrag im Würfelprotokoll'), { structural: false }));
      f.append(dicePositionRow(n), hint($t('Verdeckt: nur Würfelgeräusch und „Verdeckte Probe“ in dieser Ecke; mit der Option „Verdeckte Proben offen würfeln“ das Würfelfenster (würfeln mehrere Helden, alle Fenster zugleich neben- und untereinander).')));
      f.append(row($t('Anzeige'), selectInput(n, 'display', [['dice', $t('Würfelfenster')], ['failed_notice', $t('nur Hinweis, wer nicht bestanden hat')]], { structural: false })),
        hint($t('„Nur Hinweis“: keine Würfelfenster; in der Ecke steht je Held, der nicht bestanden hat (bei schlechten Eigenschaften: erlegen ist), „… hat die …-Probe nicht bestanden.“ – haben alle bestanden, nichts. Für Proben beim Betreten eines Feldes (Wasser, Fallen).')));
      break;
    case 'each_hero':
      heroFilterEditor(f, n, V, ev, id);
      f.append(hint($t('Läuft den Zweig „je Held“ für jeden passenden verfügbaren Helden in Gruppenreihenfolge ab (Im Text: {hero:{0}}), danach „danach“. {heroes:{1}} = alle Helden, auf die der Filter passt (Aufzählung).', id, id)));
      break;
    case 'select_hero':
      f.append(row($t('Wer'), selectInput(n, 'mode', Object.entries(SELECT_MODES), { onChange: () => {
        if ((n.mode === 'best' || n.mode === 'worst') && !n.by) n.by = { kind: 'attribute', id: V.lists.attribute[0].id };
      } })));
      if (n.mode === 'best' || n.mode === 'worst') {
        if (n.by) f.append(row($t('Nach'), statSelect(n, 'by', V, V.R.statKinds, { forCheck: false })));
        f.append(row($t('Nach dem Wurf bei'), refSelect(n, 'by_check', 'hero', ev, id)), hint($t('Optional: verdeckte Probe, deren Würfe zählen (statt des Werts).')));
      }
      if (n.mode === 'ref') f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
      if (n.mode === 'nth') f.append(row($t('Nummer'), intInput(n, 'index', { min: 1, max: 7 })), hint($t('1 = erster, 2 = zweiter … verfügbarer Held in Gruppenreihenfolge.')));
      heroFilterEditor(f, n, V, ev, id);
      if (n.mode !== 'ref' && n.mode !== 'choose') f.append(boolInput(n, 'or_first', $t('passt keiner: erster verfügbarer Held (statt Ausgang „keiner passt“)'), { structural: false }));
      const tj = el('textarea', { rows: 4, placeholder: '[{"classes":[3]}, {"wielding":{"talents":[3]}}]' });
      tj.value = n.tries ? JSON.stringify(n.tries) : '';
      tj.addEventListener('focus', () => A.snapshot());
      tj.addEventListener('change', () => {
        try { const v = tj.value.trim() ? JSON.parse(tj.value) : null; if (v && !Array.isArray(v)) throw new Error($t('Liste erwartet')); if (v) n.tries = v; else delete n.tries; tj.classList.remove('bad'); A.changed({ structural: true }); }
        catch (err) { tj.classList.add('bad'); tj.title = err.message; }
      });
      f.append(el('div', { class: 'lbl2' }, $t('Der Reihe nach (optional, JSON): der erste Filter, der einen Helden findet, gilt; sonst der Hauptfilter oben')), tj);
      f.append(hint($t('Bestimmt einen verfügbaren (marschfähigen) Helden ohne Probe. Im Text: {hero:{0}}. „keiner passt“, wenn niemand die Bedingungen erfüllt.', id)));
      break;
    case 'check':
      f.append(checkEditor(n, 'check', V));
      autoSuccessEditor(f, n, V, id);
      f.append(dicePositionRow(n));
      f.append(row($t('Wer darf'), selectInput(n, 'mode', Object.entries(CHECK_MODES))));
      if (n.mode === 'multiple') f.append(row($t('Max. Helden'), intInput(n, 'max_heroes', { min: 1, max: 7 })));
      if (n.mode === 'repeat') {
        f.append(boolInputFn($t('unbegrenzt viele Versuche'), n.max_attempts == null, on => { n.max_attempts = on ? null : 3; }));
        if (n.max_attempts != null) f.append(row($t('Max. Versuche'), intInput(n, 'max_attempts', { min: 1, max: 99 })));
      }
      if (n.mode !== 'single') f.append(hint($t('„bei Fehlschlag“ läuft für jeden gescheiterten Versuch; danach geht es automatisch mit der Probe weiter.')));
      if (n.mode === 'repeat') f.append(row($t('Zuschlag je Versuch'), intInput(n, 'modifier_step', { allowEmpty: true })),
        hint($t('Optional: jeder weitere Versuch wird um so viel schwerer (z. B. +2: 4, 6, 8 …).')));
      break;
    case 'if':
      f.append(row($t('Verknüpfung'), selectInput(n, 'combine', [['and', $t('UND (alle)')], ['or', $t('ODER (eine)')]], { structural: false })));
      n.conditions.forEach((c, i) => {
        const g = conditionEditor(c, nc => { n.conditions[i] = nc; }, V, file);
        if (n.conditions.length > 1) g.prepend(el('div', { class: 'grouphead' }, el('b', {}, $t('Bedingung {0}', i + 1)),
          btn('✕', () => { A.snapshot(); n.conditions.splice(i, 1); A.changed({ structural: true }); }, 'mini')));
        f.append(g);
      });
      f.append(btn($t('+ Bedingung'), () => { A.snapshot(); n.conditions.push(defaultCondition('flag', V)); A.changed({ structural: true }); }, 'small'));
      break;
    case 'switch':
      f.append(row($t('Verzweigen nach'), selectInput(n, 'dimension', Object.entries(V.R.switchDims), { onChange: () => { n.next = {}; } })));
      f.append(hint($t('Beim Wechsel werden die Verbindungen gelöst.')));
      break;
    case 'has_item':
      f.append(queryEditor(n.query, V), hint($t('Merkt sich das gefundene Item und seinen Träger (für „Item entfernen“ und Platzhalter).')));
      break;
    case 'receive_item':
      f.append(row($t('Item'), itemPicker(n, 'item', V)), row($t('Anzahl'), textInput(n, 'count', { placeholder: $t('Zahl oder Würfel, z. B. 1W6') })),
        hint($t('Im Text: {count:') + id + $t('} = erhaltene Anzahl.')));
      f.append(row($t('Zuerst an'), refSelect(n, 'hero_ref', 'hero', ev, id)), hint($t('Leer = an die Gruppe (der erste Held mit Platz). Passt nicht alles: Ausgang „nicht alles untergebracht“.')));
      f.append(boolInput(n, 'each', $t('jeder verfügbare Held bekommt die Anzahl'), { structural: true }));
      if (V.mode === 'dsa') f.append(row($t('Anlegen auf'), textInput(n, 'slot', { placeholder: $t('optional, z. B. 13_FootSlot (dann jeder Held)') })));
      if (n.each || n.slot) f.append(row($t('Nur'), selectInput(n, 'sex', [['any', $t('alle')], ['male', $t('Helden')], ['female', $t('Heldinnen')]], { structural: false })));
      break;
    case 'item_effect':
      f.append(row($t('Item'), itemPicker(n, 'item', V)), hint($t('Der erste verfügbare Held mit dem Gegenstand benutzt ihn wie im Inventar. „nicht vorhanden“, wenn keiner ihn hat.')));
      break;
    case 'timer':
      f.append(row($t('Zeitgeber'), textInput(n, 'timer', { placeholder: $t('Name, z. B. bz2_patrol') })), row($t('Minuten'), textInput(n, 'minutes', { placeholder: $t('Zahl oder Formel; 0 löscht') })));
      f.append(hint($t('Läuft mit der Spielzeit ab; Abfrage mit „Bedingung → Zeitgeber läuft“.')));
      break;
    case 'face':
      f.append(row($t('Art'), selectInput(n, 'mode', Object.entries(FACE_MODES))));
      if (n.mode === 'set') f.append(row($t('Richtung'), selectInput(n, 'dir', [['0', $t('Norden')], ['1', $t('Osten')], ['2', $t('Süden')], ['3', $t('Westen')]], { parse: v => +v, structural: false })));
      if (n.mode === 'turn') f.append(row($t('Vierteldrehungen'), intInput(n, 'dir', { min: -3, max: 3 })), hint($t('1 = rechts, -1 = links, 2 = umdrehen.')));
      break;
    case 'item_handover':
      f.append(boolInputFn($t('Nur bestimmte Items annehmen'), !!n.accept, on => { n.accept = on ? { op: 'any', terms: [{ item: null, count: 1 }] } : null; }));
      if (n.accept) f.append(queryEditor(n.accept, V));
      f.append(boolInput(n, 'consume', $t('Item wird abgegeben (sonst nur vorgezeigt)'), { structural: false }));
      f.append(boolInput(n, 'consume_rejected', $t('auch ein nicht akzeptierter Gegenstand ist weg (z. B. weggeworfen)'), { structural: false }));
      f.append(row($t('Aus dem Gepäck von'), refSelect(n, 'hero_ref', 'hero', ev, id)), hint($t('Leer = der Spieler wählt Held und Gegenstand.')));
      break;
    case 'remove_item':
      f.append(row($t('Welches'), selectInput(n, 'source', [['query', $t('nach Abfrage')], ['ref', $t('Item aus früherem Knoten')], ['filter', $t('alles, was auf einen Filter passt')]], {
        onChange: () => { if (n.source === 'filter' && !n.filter) n.filter = { magic: 'any', kinds: [], slots: 'all', keep_slots: [], keep_slots_female: [], except_items: [] }; },
      })));
      if (n.source === 'ref') f.append(row($t('Knoten'), refSelect(n, 'ref', 'item', ev, id)));
      else if (n.source === 'filter') {
        const flt = n.filter;
        f.append(row($t('Magisch'), selectInput(flt, 'magic', [['any', $t('egal')], ['magic', $t('nur magische')], ['nonmagic', $t('nur nicht magische')]], { structural: false })));
        f.append(row($t('Arten'), multiInput(flt, 'kinds', [{ id: 'food', name: $t('Nahrung') }, { id: 'armour', name: $t('Rüstung') }, { id: 'weapon', name: $t('Waffe') }, { id: 'consumable', name: $t('Gift/Kraut/Trank') }, { id: 'other', name: $t('Übriges') }])));
        f.append(row($t('Plätze'), selectInput(flt, 'slots', [['all', $t('Körper und Rucksack')], ['body', $t('am Körper')], ['backpack', $t('im Rucksack')], ['hands', $t('in den Händen')]], { structural: false })));
        f.append(row($t('Bleiben'), stringListInput(flt, 'keep_slots', $t('Plätze mit Komma, z. B. 05_LegsSlot, 13_FootSlot'))));
        f.append(row($t('Heldinnen auch'), stringListInput(flt, 'keep_slots_female', $t('z. B. 09_TorsoSlot'))));
        f.append(row($t('Nie'), stringListInput(flt, 'except_items', $t('Gegenstandsnummern, z. B. 133, 140'), { numbers: true })));
        f.append(boolInput(flt, 'keep_first_weapon', $t('jeder behält seine erste Waffe (mit passender Munition)'), { structural: false }));
        f.append(boolInput(flt, 'keep_personal', $t('persönliche Gegenstände bleiben'), { structural: false }));
        f.append(row($t('Erstes immer, weitere mit %'), intInput(flt, 'chance_after_first', { min: 0, max: 100 })),
          hint($t('0 = alles Passende. Sonst geht das erste passende Stück der Gruppe immer, jedes weitere mit dieser Chance, je Platz ein Stück (Waffenabnahme der Garde).')));
        f.append(boolInput(n, 'all_heroes', $t('auch nicht verfügbare Helden (bewusstlos, tot)'), { structural: false }));
      } else f.append(queryEditor(n.query, V));
      if (n.source !== 'filter') f.append(row($t('Anzahl'), textInput(n, 'count', { placeholder: $t('Zahl oder „all“ (alle Exemplare)') })));
      f.append(row($t('Wohin'), el('div', { class: 'pair' }, selectInput(n, 'to', Object.entries(REMOVE_TO)), ...(n.to === 'stock' || n.to === 'chest' ? [textInput(n, 'to_id', { placeholder: n.to === 'chest' ? $t('Truhennummer') : $t('Vorrat-ID') })] : []))));
      f.append(row($t('Nur bei Held aus'), refSelect(n, 'hero_ref', 'hero', ev, id)), hint($t('Leer = bei irgendeinem Helden (der erste Fund).')));
      break;
    case 'loot':
      f.append(row($t('Vorrat-ID'), textInput(n, 'stock', { placeholder: $t('eindeutig, z. B. holzfaellerlager') })));
      f.append(boolInput(n, 'persistent', $t('dauerhaft (Genommenes fehlt beim nächsten Mal)'), { structural: false }),
        boolInput(n, 'dynamic', $t('wird im Spiel gefüllt (z. B. abgenommene Ausrüstung) – darf anfangs leer sein'), { structural: false }));
      n.items.forEach((t, i) => {
        const cnt = intInput(t, 'count', { min: 1 });
        cnt.classList.add('narrow');
        f.append(el('div', { class: 'term' }, itemPicker(t, 'item', V), el('span', { class: 'dim' }, '×'), cnt,
          btn('✕', () => { A.snapshot(); n.items.splice(i, 1); A.changed({ structural: true }); }, 'mini')));
      });
      f.append(btn($t('+ Gegenstand'), () => { A.snapshot(); n.items.push({ item: null, count: 1 }); A.changed({ structural: true }); }, 'small'));
      f.append(hint($t('Godot zeigt die Liste, der Spieler wählt Gegenstand und Anzahl (wie Truhen). „leer“, wenn nichts mehr da ist. Optionale Texte der Auswahl: ui_text_refs (DSA).')));
      break;
    case 'set_flag':
      f.append(row($t('Flag'), flagInput(n, 'flag', file)));
      f.append(row($t('Aktion'), selectInput(n, 'value', [['true', $t('setzen')], ['false', $t('löschen')]], { parse: v => v === 'true', structural: false })));
      break;
    case 'counter':
      f.append(row($t('Zähler'), textInput(n, 'counter', { placeholder: $t('Name, z. B. orc_raid_count') })));
      f.append(row($t('Aktion'), el('div', { class: 'pair' }, selectInput(n, 'op', [['add', $t('erhöhen um')], ['set', $t('setzen auf')]], { structural: false }),
        textInput(n, 'value', { placeholder: $t('Zahl oder Formel, z. B. 1W3') }))));
      f.append(row($t('Grenzen'), el('div', { class: 'pair' }, intInput(n, 'min', { allowEmpty: true }), intInput(n, 'max', { allowEmpty: true }))));
      f.append(row($t('Heldenwerte von'), refSelect(n, 'hero_ref', 'hero', ev, id)), hint($t('Optional: Heldenwerte in der Formel (le, rs, strength …) sind die dieses Helden.')));
      f.append(hint($t('Zähler sind ganze Zahlen im Spielstand (Start 0). Abfrage mit „Bedingung → Zähler“. Grenzen optional (z. B. höchstens 40).') +
        (V.mode === 'dsa' ? $t(' DSA: Namen wie Merker (Gebietspräfix + Bedeutung); reise_a<n>_event_state = Byte 8 von Reiseabschnitt n; Zuordnung zum Original-Spielstand in tools/daten/merker_namen.json.') : '')));
      break;
    case 'effect':
      f.append(row($t('Betrifft'), selectInput(n, 'target', Object.entries(EFFECT_TARGETS), {
        onChange: () => {
          if (n.target === 'companion' && !n.companion) n.companion = 'kael';
          if (n.target === 'choose' && n.choose_max == null) n.choose_max = 1;
        },
      })));
      if (n.target === 'ref') f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
      if (n.target === 'companion') f.append(row($t('Held'), selectInput(n, 'companion', V.companions.map(c => [c.id, c.name]))),
        hint($t('Fehlt der Held in der Gruppe, passiert nichts.')));
      if (n.target === 'choose') {
        const many = (n.choose_max ?? 1) > 1;
        f.append(row($t('Auswahl'), options(el('select', {
          onchange: e => { A.snapshot(); n.choose_max = e.target.value === 'one' ? 1 : Math.max(2, n.choose_max || 2); A.changed({ structural: true }); },
        }), [['one', $t('genau ein Held')], ['many', $t('mehrere Helden')]], many ? 'many' : 'one')));
        if (many) f.append(row($t('Höchstens'), intInput(n, 'choose_max', { min: 2, max: 7 }), el('span', { class: 'dim' }, $t('Helden'))));
        f.append(hint(many ? $t('Der Spieler wählt 1 bis {0} Helden. Im Text: {heroes:{1}}; spätere Auswirkungen mit „Held aus Knoten {2}“ treffen alle Gewählten.', n.choose_max, id, id)
          : $t('Der Spieler wählt einen Helden. Im Text danach: {hero:{0}}.', id)));
      }
      f.append(effectEditor(n, V));
      break;
    case 'combat': {
      const fights = A.fightList();
      if (fights.length) {
        const known = fights.some(x => String(x.nr) === String(n.enemies));
        const label = x => `${x.nr} – ${x.name}${x.special ? ' (Sonderkampf)' : ''}`;
        const entries = [['', $t('(wählen)')], ['171', $t('171 – dynamischer Kampf (Brett aus der Dungeonkarte, Gegnergruppen)')],
          ...(n.enemies && !known && String(n.enemies) !== '171' ? [[n.enemies, $t('{0} – keine Kampfszene in Godot', n.enemies)]] : []),
          ...fights.map(x => [String(x.nr), label(x)])];
        f.append(row($t('Kampfszene'), selectInput(n, 'enemies', entries)));
        const fight = fights.find(x => String(x.nr) === String(n.enemies));
        if (fight) {
          const lines = fight.enemies.length ? fight.enemies.map(g => `${g.count} × ${g.name}${g.late ? ' (Nachzügler)' : ''}`) : [$t('keine Gegner in der Szene')];
          f.append(el('div', { class: 'lbl2' }, $t('Gegner in der Szene')), el('div', { class: 'hint' }, lines.join(' · ')),
            hint($t('Szene {0} – in Godot bearbeitbar; die Liste liest der Editor beim Laden neu.', fight.path)));
        }
      } else {
        f.append(row(V.mode === 'dsa' ? $t('Kampf-Nr.') : $t('Gegnergruppe'), textInput(n, 'enemies', { placeholder: V.mode === 'dsa' ? $t('Nummer in FIGHT.LST (tools/daten/kampf_daten.json)') : $t('ID der Gegnergruppe') })),
          hint($t('Keine Kampfszenen gefunden (godot/combat/fights/, erzeugt von tools/kampf_godot.py).')));
      }
      const gj = el('textarea', { rows: 3, placeholder: '[{"monster": 93, "count": 4, "band": 0, "round": 0}]' });
      gj.value = n.groups?.length ? JSON.stringify(n.groups) : '';
      gj.addEventListener('focus', () => A.snapshot());
      gj.addEventListener('change', () => {
        try { const v = gj.value.trim() ? JSON.parse(gj.value) : null; if (v && !Array.isArray(v)) throw new Error($t('Liste erwartet')); if (v) n.groups = v; else delete n.groups; gj.classList.remove('bad'); A.changed({ structural: true }); }
        catch (err) { gj.classList.add('bad'); gj.title = err.message; }
      });
      // dynamischer Kampf (DSA 171): Gegnergruppen als Formular
      if (V.mode === 'dsa' && String(n.enemies) === '171') f.append(dynamicGroups(n));
      else if (V.mode !== 'dsa' || n.groups?.length)
        f.append(el('div', { class: 'lbl2' }, $t('Gegnergruppen (JSON): Monster-Nr., Anzahl, Abstandsband, Erscheinungsrunde, optional chance und roll')), gj);
      f.append(row($t('Gegnerzahl'), textInput(n, 'enemy_count', { placeholder: $t('optional: Formel, z. B. min(reise_a4_event_state*2-100, 12); leer = alle') })));
      f.append(boolInput(n, 'can_flee', $t('Flucht möglich'), { structural: false }));
      f.append(row($t('Nur dieser Held'), refSelect(n, 'solo_ref', 'hero', ev, id)), hint($t('Optional: nur der Held aus diesem Knoten kämpft, die übrigen stehen abseits (Zweikampf).')));
      if (V.mode === 'dsa') f.append(row($t('Initiative'), intInput(n, 'fight_param', { min: 0, max: 9, allowEmpty: true })),
        hint($t('Initiative der ersten Runde: 0/leer = wie die Kampfszene (meist Zufall), 1 = Gegner zuerst, 2 = Helden zuerst, 3 = dazu Gegner AT −2, 4 = Helden zuerst mit AT +2, 5 = Gegner AT +2.')),
        boolInput(n, 'tactics', $t('Die Gruppe sieht den Kampf kommen (Kriegskunst, Aufstellung)'), { structural: false }));
      else f.append(boolInput(n, 'ambush', $t('Überraschung (Gegner im Vorteil)'), { structural: false }));
      break;
    }
    case 'shop':
      f.append(row($t('Sortiment'), textInput(n, 'shop', { placeholder: $t('z. B. SHOP12, oder custom = eigener Laden'), structural: true })));
      if (n.shop === 'custom') {
        f.append(row($t('Art'), selectInput(n, 'kind', [['general', $t('gemischt')], ['weapons', $t('Waffen')], ['herbs', $t('Kräuter')]], { structural: false })),
          row($t('Sortimentsschwelle'), intInput(n, 'threshold', { min: 0 })), row($t('Aufschlag Waren %'), intInput(n, 'markup', { min: 0 })),
          row($t('Aufschlag Nahrung %'), intInput(n, 'food_markup', { min: 0 })), row($t('Nummer'), intInput(n, 'number', { min: 0 })),
          hint($t('Der Laden führt jeden Gegenstand seiner Art ab dieser Verfügbarkeit (wie SHOP.DAT). Die Nummer trennt Hausverbot und Händlerärger mehrerer eigener Läden.')));
      }
      f.append(hint($t('Ausgang „gekauft“: die Gruppe hat im Laden Geld ausgegeben (sonst „weiter“); {value:Knoten} = Ausgabe in Heller.')));
      break;
    case 'party':
      f.append(row($t('Aktion'), selectInput(n, 'action', Object.entries(PARTY_ACTIONS))));
      if (n.action === 'hero_leave') {
        f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
        f.append(boolInput(n, 'take_money', $t('nimmt seinen Anteil am Gruppengeld mit'), { structural: false }));
      } else if (n.action === 'hero_away') {
        f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)), row($t('Kennung'), textInput(n, 'key', { placeholder: $t('z. B. hostage_1') })),
          hint($t('Der Held wartet mit seinem Anteil am Gruppengeld im Heldenpool, bis ihn „Held kehrt zurück“ mit derselben Kennung holt. Im Text: {away:Kennung} = sein Name.')));
      } else if (n.action === 'mark') {
        f.append(row($t('Merkmal'), textInput(n, 'key', { placeholder: $t('z. B. poltergeist') })),
          row($t('Wirkung'), selectInput(n, 'value', [['true', $t('setzen')], ['false', $t('löschen')]], { parse: v => v === 'true', structural: false })),
          hint($t('Merkmal der aktiven Gruppe (im Original ein Feld des Gruppenblocks); abfragen mit der Bedingung „Merkmal der Gruppe“.')));
      } else if (n.action === 'hero_return') {
        f.append(row($t('Kennung'), textInput(n, 'key', { placeholder: $t('leer = alle Fortgegangenen') })),
          hint($t('Kommt in die aktive Gruppe, wenn dort Platz ist; sonst bleibt er fort. Die Kennung ist danach frei.')));
      } else if (V.companions.length) {
        f.append(row('NPC', selectInput(n, 'npc', [['', $t('(wählen)')], ...(n.action === 'leave' ? [['any', $t('der Begleiter, wer es auch ist')]] : []), ...V.companions.map(c => [c.id, c.name])])));
        if (n.npc === 'any') f.append(row($t('außer'), stringListInput(n, 'except', $t('Kennungen mit Komma, z. B. ingramosch'))));
      } else f.append(row('NPC', textInput(n, 'npc', { placeholder: $t('ID des NPC') })));
      break;
    case 'dialog': {
      const list = A.dialogList();
      const entries = [['', $t('(wählen)')], ...(n.dialog && !list.some(d => d.id === n.dialog) ? [[n.dialog, `? ${n.dialog}`]] : []),
        ...list.map(d => [d.id, `${d.id} – ${d.title}`])];
      f.append(row($t('Gespräch'), selectInput(n, 'dialog', entries)));
      f.append(row($t('Partner'), textInput(n, 'partner', { placeholder: $t('optional, nur Doku') })));
      f.append(hint($t('Startet ein Gespräch aus den Gesprächsdateien ({0}). Danach geht es mit „weiter“ im Ereignis weiter.', V.mode === 'dsa' ? '.dtlk' : '.tlk')));
      break;
    }
    case 'enter_building': {
      const list = A.buildingList();
      const kinds = { temple: $t('Tempel'), tavern: $t('Taverne'), inn: $t('Herberge'), shop: $t('Laden'), smith: $t('Schmiede'), healer: $t('Heiler'), brothel: $t('Bordell') };
      const entries = [['', $t('(wählen)')], ...(n.building && !list.some(b => b.path === n.building) ? [[n.building, `? ${n.building}`]] : []),
        ...list.map(b => [b.path, `${kinds[b.kind] || b.kind}: ${b.label.split('/').slice(1).join('/')}${b.own ? ' (eigenes)' : ''}`])];
      f.append(row($t('Gebäude'), selectInput(n, 'building', entries)));
      f.append(hint($t('Die Gruppe betritt das Gebäude (in der Stadt direkt, auf der Reise oder im Lager über den Spielmodus „Gebäude“); ') +
        $t('danach geht es im Ereignis weiter bzw. zurück auf die Reise. Die Liste sind alle Gebäude-Ressourcen: die des Originals ') +
        $t('(godot/assets/nlt/data/buildings/) und eigene in godot/data/buildings/ (in Godot: Neue Ressource → InnData, ShopData …). ') +
        $t('Sie wird bei jedem Laden und Speichern neu eingelesen.')));
      break;
    }
    case 'travel_to':
      f.append(row($t('Wer'), selectInput(n, 'who', [['party', $t('die ganze Gruppe')], ['ref', $t('ein Held (wird eigene Gruppe)')]])));
      if (n.who === 'ref') f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
      if (V.world.location) f.append(row($t('Ort'), selectInput(n, 'location', [['', $t('(aktuelle Karte)')], ...V.world.location.map(l => [l.id, l.name])], { structural: false })));
      else f.append(row($t('Ort'), textInput(n, 'location', { placeholder: $t('Karten-/Szenen-ID, leer = aktuelle') })));
      f.append(row($t('Feld'), el('div', { class: 'pair' }, textInput(n, 'x', { placeholder: 'x' }), textInput(n, 'y', { placeholder: 'y' }))),
        hint($t('Zahl oder Formel, z. B. party_x oder ein Zähler (das Feld, von dem die Gruppe kam).')));
      f.append(row($t('Blick'), selectInput(n, 'dir', [['', $t('unverändert')], ['0', $t('Norden')], ['1', $t('Osten')], ['2', $t('Süden')], ['3', $t('Westen')]], { parse: v => v === '' ? null : +v, structural: false })));
      f.append(row($t('Sonderziel'), textInput(n, 'special', { placeholder: $t('optional statt Ort/Feld, z. B. last_temple') })));
      break;
    case 'turn_back':
      f.append(hint($t('Die Gruppe dreht auf der Reise um und läuft zum letzten Ort zurück.')));
      break;
    case 'split_group':
      f.append(row($t('Wer'), selectInput(n, 'who', [['ref', $t('ein Held aus einem Knoten')], ['unfit', $t('alle nicht verfügbaren Helden (tot, bewusstlos, versteinert)')], ['each', $t('jeder Held einzeln (außer dem ersten)')]])));
      if (n.who === 'ref') f.append(row($t('Held aus'), refSelect(n, 'ref', 'hero', ev, id)));
      f.append(boolInput(n, 'with_guest', $t('der Gast (NPC) geht mit'), { structural: false }),
        boolInput(n, 'keep_able', $t('nur, solange danach in der Gruppe noch jemand handeln kann'), { structural: false }),
        boolInput(n, 'move', $t('die neue Gruppe versetzen nach …'), { structural: true }));
      if (n.move) {
        f.append(row($t('Ort'), textInput(n, 'location', { placeholder: $t('Karten-ID, leer = aktuelle Karte') })));
        f.append(row($t('Feld'), el('div', { class: 'pair' }, textInput(n, 'x', { placeholder: $t('x oder party_x') }), textInput(n, 'y', { placeholder: $t('y oder party_y') }))));
        f.append(row($t('Blick'), selectInput(n, 'dir', [['', $t('unverändert')], ['0', $t('Norden')], ['1', $t('Osten')], ['2', $t('Süden')], ['3', $t('Westen')]], { parse: v => v === '' ? null : +v, structural: false })));
      }
      f.append(hint($t('Die gewählten Helden bilden eine eigene Gruppe am Ort der Gruppe; die aktive Gruppe bleibt die bisherige. ') +
        $t('Nicht geteilt wird, wenn niemand in der alten Gruppe bliebe, schon sechs Gruppen bestehen oder (mit der Einschränkung) danach niemand mehr handeln könnte – dann „nicht geteilt“.')));
      break;
    case 'join_groups':
      f.append(boolInput(n, 'field', $t('auch die Gruppen auf einem bestimmten Feld (z. B. in einer Grube)'), { structural: true }));
      if (n.field) f.append(row($t('Feld'), el('div', { class: 'pair' }, intInput(n, 'x', { min: 0 }), intInput(n, 'y', { min: 0 }))));
      f.append(hint($t('Alle anderen Gruppen am selben Ort schließen sich der aktiven an; ihre Kasse kommt mit.')));
      break;
    case 'move_groups':
      f.append(row($t('Welche'), selectInput(n, 'which', [['others', $t('die anderen Gruppen')], ['all', $t('alle Gruppen (auch die aktive)')]])));
      f.append(row($t('Von Feldern'), textInput(n, 'from', { placeholder: 'z. B. 18,11-13; 12,5' })));
      f.append(row($t('Nach Feld'), el('div', { class: 'pair' }, intInput(n, 'x', { min: 0 }), intInput(n, 'y', { min: 0 }))));
      f.append(hint($t('Gruppen auf diesen Feldern der aktuellen Karte landen auf dem Zielfeld (Blick bleibt). Felder „x,y“, Bereiche „x,y1-y2“ oder „x1-x2,y“, getrennt mit „;“.')));
      break;
    case 'map_change':
      f.append(row($t('Karte'), textInput(n, 'location', { placeholder: $t('leer = aktuelle Karte') })));
      f.append(boolInputFn($t('das Feld, das das Ereignis ausgelöst hat'), n.at === 'trigger', on => { if (on) n.at = 'trigger'; else delete n.at; }));
      if (n.at !== 'trigger') f.append(row($t('Feld'), el('div', { class: 'pair' }, textInput(n, 'x', { placeholder: $t('x oder Bereich 9-12') }), textInput(n, 'y', { placeholder: $t('y oder Bereich 3-6') }))));
      f.append(row($t('Änderung'), selectInput(n, 'change', [['tile', $t('Kachel setzen')], ['toggle', $t('zwischen zwei Kacheln wechseln')], ['restore', $t('wie in der Kartenszene')], ['open', $t('öffnen (Tür/Gitter)')], ['close', $t('schließen')], ['remove', $t('Objekt entfernen')], ['walkable', $t('begehbar machen')], ['blocked', $t('sperren')]])));
      if (!['restore', 'open', 'close', 'remove', 'walkable', 'blocked'].includes(n.change)) f.append(row($t('Wert'), textInput(n, 'value', { placeholder: n.change === 'toggle' ? 'z. B. 0x36/0x37' : $t('z. B. Kachelindex 0x3c') })));
      if (n.change === 'tile') f.append(row($t('Nur auf Kacheln ab'), textInput(n, 'from', { placeholder: $t('optional, z. B. 0x36: nur 0x36–0x39, Drehung bleibt') })));
      f.append(hint($t('Ändert die Karte dauerhaft (wird im Spielstand gemerkt). Bereiche „9-12“ ändern jedes Feld darin.')));
      break;
    case 'wait': {
      const s = el('input', { type: 'number', min: 0, step: 0.1 });
      s.value = n.seconds ?? '';
      s.addEventListener('focus', () => A.snapshot());
      s.addEventListener('input', () => { n.seconds = parseFloat(s.value) || 0; A.changed({}); });
      f.append(row($t('Sekunden'), s), hint($t('Echtzeit: läuft die Zeit ab → „Zeit abgelaufen“; Mausklick oder Taste vorher → „Spieler unterbricht“ (z. B. ein Menü öffnen).')));
      break;
    }
    case 'input_text':
      if (V.R.textRefs) f.append(textRefEditor(n, V, ev, id));
      if (!refList(n.text_ref).length) f.append(textInput(n, 'text', { rows: 3, placeholder: $t('Frage') }));
      f.append(row($t('Richtige Antworten'), stringListInput(n, 'answers', $t('mit Komma, z. B. NACHT, NACHTS, BEI NACHT'))));
      f.append(row($t('Vergleich'), selectInput(n, 'match', [['exact', $t('Eingabe ist genau eine Antwort')], ['prefix', $t('Eingabe beginnt mit einer Antwort')]], { structural: false })));
      f.append(row($t('Versuche'), intInput(n, 'attempts', { min: 1, max: 9, allowEmpty: true })), hint($t('Leer = 1. Erst nach dem letzten falschen Versuch gilt der Ausgang „falsch“.')));
      f.append(row($t('Höchstlänge'), intInput(n, 'max_length', { min: 1, max: 80 })), hint($t('Groß-/Kleinschreibung wird nicht unterschieden.')));
      break;
    case 'input_number':
      if (V.R.textRefs) f.append(textRefEditor(n, V, ev, id));
      if (!refList(n.text_ref).length) f.append(textInput(n, 'text', { rows: 3, placeholder: $t('Frage, z. B. Wieviele Silberstücke …?') }));
      f.append(row($t('in Zähler'), textInput(n, 'counter', { placeholder: $t('z. B. tmp_spende') })));
      f.append(row($t('Bereich'), el('div', { class: 'pair' }, textInput(n, 'min', { placeholder: 'min' }), textInput(n, 'max', { placeholder: $t('max, z. B. money/10') }))));
      f.append(hint($t('Der Spieler gibt eine Zahl ein; sie landet im Zähler. Grenzen als Zahl oder Formel.')));
      break;
    case 'media':
      f.append(row($t('Art'), selectInput(n, 'kind', Object.entries(MEDIA_KINDS))));
      if (n.kind === 'fade_out' || n.kind === 'fade_in') {
        f.append(row($t('Dauer (s)'), textInput(n, 'seconds', { placeholder: '0.6' })),
          hint($t('Ausblenden: der Bildschirm wird schwarz und bleibt es, bis ein Einblenden folgt; Textfenster erscheinen darüber.')));
      } else if (n.kind === 'view_spin') {
        f.append(row($t('Dauer (s)'), textInput(n, 'seconds', { placeholder: '2' })),
          hint($t('Die 3D-Ansicht dreht sich einmal um sich selbst (Wirbel des Originals); Geräusch und Sprung sind eigene Knoten.')));
      } else if (n.kind === 'hero_bar') {
        f.append(hint($t('Zeigt auf der Reisekarte die Portraits der Gruppe, bis das Ereignis zu Ende ist (in der 3D-Ansicht sind sie ohnehin da).')));
      } else if (n.kind === 'cutscene') {
        f.append(row($t('Sequenz'), selectInput(n, 'file', Object.entries(CUTSCENES).map(([k, v]) => [k, v[0]]))));
        const varianten = CUTSCENES[n.file]?.[1] || [];
        if (varianten.length > 1) f.append(row($t('Variante'), selectInput(n, 'index', varianten.map((v, i) => [i, v]), { parse: v => Number(v) })));
        f.append(hint($t('Läuft bildschirmfüllend mit Rahmen, Untertiteln und Sprache; Klick springt weiter, Esc bricht ab. Export: python tools/zwischensequenzen_godot.py (nach tools/gebaeude_godot.py).')));
      } else if (n.kind === 'field_animation') {
        f.append(row($t('Feld'), selectInput(n, 'at', [['', $t('fest')], ['trigger', $t('das auslösende Feld')]], { parse: v => v || null })));
        if (n.at !== 'trigger') f.append(row('x', intInput(n, 'x', { min: 0 })), row('y', intInput(n, 'y', { min: 0 })));
        f.append(hint($t('Spielt die 3D-Animation des Modells auf dem Feld einmal ab (Türflügel, Hebel, Fallgitter); den Zustand ändert „Karte ändern“.')));
      } else {
        f.append(row($t('Datei'), textInput(n, 'file', { placeholder: V.mode === 'dsa' ? (n.kind === 'video' ? $t('z. B. GOLEM_1 (FLI der CD-Fassung)') : $t('z. B. F_STREET.NVF, FST001.ACE')) : $t('Datei') })));
        if (n.kind === 'image' || n.kind === 'sound' || n.kind === 'speech') f.append(row($t('Nummer'), intInput(n, 'index', { min: 0 })));
        if (n.kind === 'animation') {
          f.append(row($t('Gruppe'), intInput(n, 'index', { min: 0 })),
            hint(V.mode === 'dsa' ? $t('.ACE: läuft im nächsten Textfenster im Kreis (Gruppe der Datei, meist 0; Export python tools/ace_godot.py). .BOB: steht als Gebäudebild über der 3D-Ansicht, bis das Ereignis endet.') : $t('Animation im nächsten Textfenster.')));
          if (/\.BOB$/i.test(n.file || '')) {
            f.append(boolInput(n, 'scene', $t('bildfüllend: Texte und Antworten stehen unter dem Bild')));
            if (!n.scene) f.append(row($t('Sekunden frei'), intInput(n, 'seconds', { min: 0, allowEmpty: true })));
          }
        }
        if (n.kind === 'video') {
          f.append(row($t('Sprache'), stringListInput(n, 'speech', $t('Sprachproben (SPEECHCD), nacheinander, z. B. 1045, 1049'), { numbers: true })));
          if (n.cues?.length) f.append(hint($t('Sätze zu festen Zeiten: {0}', n.cues.map(c => c.at + ' s').join(', '))));
          f.append(row($t('Untertitel'), textInput(n, 'subtitle', { placeholder: $t('eigener Text (optional)') })),
            hint($t('Klick oder Taste bricht das Video ab. Die Videos erzeugt python tools/video_godot.py nach godot/assets/nlt/video/.')));
        }
      }
      break;
  }
  return f;
}

// Gegnergruppen des dynamischen Kampfs (Kampf 171): je Zeile Monster, Anzahl (Zahl oder Formel), Abstand zum nächsten
// Helden, Erscheinungsrunde, Chance (leer = immer) und Wurfkennung (gleiche Kennung = ein gemeinsamer W100)
const BANDS = [['0', $t('nah (3–6 Felder)')], ['1', $t('mittel (6–12)')], ['2', 'fern (13+)']];
function dynamicGroups(n) {
  n.groups = n.groups || [];
  const monsters = A.monsterList();
  const box = el('div', { class: 'groups' });
  box.append(el('div', { class: 'lbl2' }, $t('Dynamischer Kampf: Godot baut das Brett aus der Dungeonkarte um die Gruppe und stellt die Gegner nach ihrem Abstand auf (wie das Original, bis zu 5 Gruppen, höchstens 20 Gegner).')));
  n.groups.forEach((g, i) => {
    const monsterEntries = monsters.length ? monsters.map(m => [String(m.nr), `${m.nr} – ${m.name}`]) : [[String(g.monster), String(g.monster)]];
    if (!monsters.some(m => m.nr === g.monster)) monsterEntries.unshift([String(g.monster), `${g.monster} – ?`]);
    const chanceOn = { v: g.chance != null };
    const line = el('div', { class: 'group-row' },
      row($t('Gruppe {0}', i + 1), selectInput(g, 'monster', monsterEntries, { parse: v => parseInt(v, 10) })),
      row($t('Anzahl'), textInput(g, 'count', { placeholder: $t('Zahl oder Formel, z. B. 1W3+1') })),
      row($t('Abstand'), selectInput(g, 'band', BANDS, { parse: v => parseInt(v, 10) })),
      row($t('ab Runde'), intInput(g, 'round', { min: 0, max: 20 })),
      boolInput(chanceOn, 'v', $t('nur mit Chance'), { structural: false }),
      ...(g.chance != null ? [row($t('Chance %'), intInput(g, 'chance', { min: 1, max: 100 })), row($t('Wurf'), textInput(g, 'roll', { placeholder: $t('leer = eigener Wurf; gleiche Kennung = ein Wurf') }))] : []),
      btn($t('Gruppe entfernen'), () => { A.snapshot(); n.groups.splice(i, 1); A.changed({ structural: true }); }, 'small'));
    line.querySelector('input[type=checkbox]').addEventListener('change', e => {
      A.snapshot();
      if (e.target.checked) g.chance = 50; else { delete g.chance; delete g.roll; }
      A.changed({ structural: true });
    });
    box.append(line);
  });
  if (n.groups.length < 5) box.append(btn($t('+ Gruppe'), () => { A.snapshot(); n.groups.push({ monster: monsters[0]?.nr ?? 1, count: 1, band: 0, round: 0 }); A.changed({ structural: true }); }, 'small'));
  box.append(hint($t('Ausgang „kein Kampf“: keine Gruppe kam zustande (alle Chancen verfehlt).')));
  return box;
}

function portForm(n, id, ev, V) {
  const ports = portsOf(n, V);
  if (!ports.length) return null;
  const box = el('div', { class: 'ports' }, el('h4', {}, $t('Ausgänge')));
  const targets = [['', $t('— (Ende)')], ...Object.entries(ev.nodes).filter(([k]) => k !== 'start').map(([k, x]) => [k, `${k} – ${TYPES[x.type].name}`])];
  for (const p of ports) {
    let label = portLabel(n, p, V);
    if (n.type === 'mc' || n.type === 'answers') {
      const o = n.options.find(x => x.id === p);
      label = (displayText(o) || $t('(leer)')).slice(0, 40);
    }
    const s = options(el('select'), targets, n.next[p] || '');
    s.addEventListener('change', () => { A.snapshot(); if (s.value) n.next[p] = s.value; else delete n.next[p]; A.changed({ structural: true }); });
    box.append(row(label, s, btn('+', () => A.addNodeMenu(id, p), 'mini')));
  }
  return box;
}

// ------------------------------------------------------------ Einstieg
export function renderInspector(container, ctx) {
  A = ctx.app;
  const { V, file, ev, nodeId } = ctx;
  container.replaceChildren();
  if (!file) { container.append(el('p', { class: 'dim' }, $t('Keine Datei geladen.'))); return; }
  if (!ev) {
    container.append(el('h3', {}, $t('Datei')), el('p', {}, $t('Kategorie: {0}', CATEGORIES[file.category])),
      el('p', { class: 'dim' }, file.category === 'dialog' ? $t('Noch kein Gespräch – „+ Gespräch“ in der Leiste oben.') : $t('Noch kein Ereignis – „+ Ereignis“ in der Leiste oben.')));
    return;
  }
  const n = nodeId ? ev.nodes[nodeId] : null;
  if (!n) {
    container.append(el('h3', {}, file.category === 'dialog' ? $t('Gespräch') : $t('Ereignis')));
    container.append(row('ID', el('code', {}, ev.id)));
    container.append(row($t('Titel'), textInput(ev, 'title')));
    container.append(el('div', { class: 'lbl2' }, $t('Notizen (nur im Editor)')), textInput(ev, 'notes', { rows: 6 }));
    container.append(el('p', { class: 'dim' }, $t('{0} Knoten · Kategorie: {1}', Object.keys(ev.nodes).length, CATEGORIES[file.category])));
    container.append(hint($t('Knoten anklicken zum Bearbeiten. Rechtsklick auf freie Fläche: neuer Knoten. Von einem Ausgang (Punkt unten) auf einen Knoten ziehen: verbinden. Ins Leere ziehen: neuen Knoten anhängen. Rechtsklick auf Ausgang: Verbindung lösen.')));
    return;
  }
  const head = el('div', { class: $t('inshead t-') + n.type },
    el('div', {}, el('b', {}, TYPES[n.type].name), ' ', el('code', {}, nodeId)),
    nodeId !== 'start' ? el('div', {}, btn($t('Duplizieren'), () => A.duplicateNode(nodeId), 'small'), btn($t('Löschen'), () => A.deleteNode(nodeId), 'small danger')) : '');
  const todo = el('div', { class: 'todobox' }, boolInputFn($t('TODO – noch nicht fertig'), !!n.todo, on => { if (on) n.todo = true; else { delete n.todo; delete n.todo_note; } }));
  if (n.todo) todo.append(textInput(n, 'todo_note', { placeholder: $t('Was fehlt noch? (optional)') }));
  container.append(head);
  if (n.unconverted) {
    container.append(el('div', { class: 'unconvbox' }, el('b', {}, $t('Nicht vollständig umgewandelt')),
      ...(n.unconverted_notes || []).map(t => el('div', {}, '• ' + t)),
      n.foreign ? el('details', {}, el('summary', {}, $t('Originalwerte (bleiben für die Rückumwandlung erhalten)')), el('pre', {}, JSON.stringify(n.foreign, null, 1))) : '',
      btn($t('Erledigt – Markierung entfernen'), () => { A.snapshot(); delete n.unconverted; delete n.unconverted_notes; delete n.foreign; A.changed({ structural: true }); }, 'small')));
  }
  container.append(todo, nodeForm(n, nodeId, ctx));
  const pf = portForm(n, nodeId, ev, V);
  if (pf) container.append(pf);
  const issues = ctx.issues.filter(i => i.node === nodeId);
  if (issues.length) container.append(el('div', { class: 'issues' }, ...issues.map(i => el('div', { class: i.level }, i.msg))));
}
