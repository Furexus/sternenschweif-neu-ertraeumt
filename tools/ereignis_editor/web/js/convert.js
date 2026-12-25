import { $t } from './i18n.js';
// Umwandlung von Ereignisdateien zwischen den Regelwerken (KONZEPT_DSA_MIRETH.md 3).
//   dsa    -> mireth   (nlt.events -> mireth.events v2)
//   mireth -> dsa
//   legacy -> mireth   (Mischdateien mireth.events v1: DSA-Werte mit Mireth-Welt und OCEAN)
// Was sich nicht übersetzen lässt, wird „?“; der Knoten bekommt unconverted: true,
// eine Begründung (unconverted_notes) und den Originalwert unter foreign[<Modus>],
// damit die Rückumwandlung ihn wiederherstellen kann.
// Reines JS ohne DOM – auch von tools/ereignis_editor/convert_cli.mjs (Node) benutzt.

export const TARGET = {
  dsa: { format: 'nlt.events', version: 1, ext: 'devt', dialog: { format: 'nlt.dialogs', version: 1, ext: 'dtlk' } },
  mireth: { format: 'mireth.events', version: 2, ext: 'evt', dialog: { format: 'mireth.dialogs', version: 1, ext: 'tlk' } },
};

// Gesprächsdateien: auf der Platte Liste „dialogs“, im Editor wie Ereignisse (category 'dialog', Liste „events“)
export const isDialogData = file => /\.dialogs$/.test(file?.format || '');
export function fromDisk(data) {
  if (!isDialogData(data) || Array.isArray(data.events)) return data;
  const out = { ...data, category: 'dialog', events: data.dialogs || [] };
  delete out.dialogs;
  return out;
}
export function toDisk(file) {
  if (file.category !== 'dialog') return file;
  const { events, category, ...rest } = file;
  return { ...rest, dialogs: events };
}
// Einträge einer Datei (Ereignisse oder Gespräche), egal ob Platten- oder Editorform
export const entriesOf = file => file.events || file.dialogs || [];

const clone = o => JSON.parse(JSON.stringify(o));
const WORLD_LIST = ['time_of_day', 'weather', 'temperature', 'season', 'wind', 'biome', 'landscape', 'month', 'location', 'wetness'];
const MIRETH_ONLY_CONDS = ['temperature', 'wind', 'biome', 'snow_cover', 'measure', 'nutrition', 'wetness', 'trait', 'quality', 'people'];
const DSA_ONLY_CONDS = ['landscape', 'month', 'location', 'travel_phase', 'travel_from', 'god_favor', 'travel_heading'];
// Engine-Funktionen/-Prüfungen gelten nur im jeweiligen Regelwerk
const MIRETH_ONLY_EFFECTS = ['stamina', 'fatigue', 'grooming', 'cold', 'measure', 'wetness', 'trait_add', 'trait_remove'];

function invert(obj) {
  const out = {};
  for (const [k, v] of Object.entries(obj || {})) if (v != null && !Array.isArray(v)) (out[v] = out[v] || []).push(k);
  return out;
}

// Zuordnungen für eine Richtung vorbereiten
function tables(C, from, to) {
  const M = C.map;
  const T = { from, to, M, src: C[from === 'legacy' ? 'dsa' : from], dst: C[to] };
  if (to === 'mireth') {
    T.attr = M.attributes;
    T.skill = M.skills;
    T.combat = M.combat;
    T.value = M.values;
    T.item = M.items;
    T.status = from === 'legacy' ? M.legacy.statuses : M.statuses;
    T.companion = from === 'legacy' ? null : M.companions;   // Altdateien haben schon Mireth-Gefährten
    T.world = from === 'legacy' ? null : M.world;
    T.effect = { le: 'life', ae: 'astral' };
    // Zielwerte, auf die mehrere DSA-Werte fallen: dort merkt sich die Umwandlung das Original (Rückweg eindeutig)
    const multi = m => { const c = {}; for (const v of Object.values(m || {})) if (v != null) c[String(v)] = (c[String(v)] || 0) + 1; return new Set(Object.keys(c).filter(k => c[k] > 1)); };
    T.ambBack = { attribute: multi(M.attributes), skill: multi(M.skills), combat: multi(M.combat), value: multi(M.values), item: multi(M.items),
      world: Object.fromEntries(Object.entries(M.world || {}).map(([d, m]) => [d, multi(m)])) };
  } else {
    const one = (inv, rev = {}) => Object.fromEntries(Object.entries(inv).map(([k, v]) => [k, k in rev ? null : v.length === 1 ? v[0] : null]));
    const amb = inv => Object.fromEntries(Object.entries(inv).filter(([, v]) => v.length > 1));
    T.attr = { ...one(invert(M.attributes)), ...M.attributes_reverse };
    const skInv = invert(M.skills);
    T.skill = Object.fromEntries(Object.entries(skInv).map(([k, v]) => [k, v.length === 1 ? +v[0] : null]));
    T.skillAmb = Object.fromEntries(Object.entries(skInv).filter(([, v]) => v.length > 1));
    T.combat = one(invert(M.combat));
    T.value = one(invert(M.values));
    T.item = Object.fromEntries(Object.entries(invert(M.items)).map(([k, v]) => [k, v.length === 1 ? +v[0] : null]));
    T.itemAmb = amb(invert(M.items));
    T.status = one(invert(M.statuses));
    T.companion = one(invert(M.companions));
    T.world = Object.fromEntries(Object.entries(M.world).map(([dim, m]) => [dim === 'landscape' ? 'biome' : dim, one(invert(m))]));
    T.effect = { life: 'le', astral: 'ae' };
  }
  return T;
}

// ------------------------------------------------------------ Knoten
function convertNode(n, T, notes) {
  const { from, to } = T;
  const fmode = from === 'legacy' ? 'legacy' : from;
  const mark = msg => { if (!notes.includes(msg)) notes.push(msg); };
  const keep = (key, val) => { n.foreign = n.foreign || {}; n.foreign[key] = { ...(n.foreign[key] || {}), [fmode]: val }; };
  const restore = key => n.foreign?.[key]?.[to];
  const drop = key => { if (n.foreign?.[key]) { delete n.foreign[key][to]; if (!Object.keys(n.foreign[key]).length) delete n.foreign[key]; } };
  const factor = T.M.modifier_factor || 5;

  // Probe bzw. Wert {kind, id, …}; forCheck = als Probe (sonst Bedingung/Auswirkung)
  const stat = (s, where) => {
    if (!s) return s;
    if (s.foreign?.[to] && s.foreign.via != null && s.foreign.via === s.id) return clone(s.foreign[to]);   // unverändert seit der Umwandlung
    if (s.kind === '?') {
      if (s.foreign?.[to]) return clone(s.foreign[to]);
      mark($t('{0}: weiterhin „?“', where));
      return s;
    }
    const out = clone(s);
    delete out.foreign;
    // Modifikator
    if (out.modifier != null) {
      if (to === 'mireth') out.modifier = (+out.modifier || 0) * factor;
      else {
        const m = (+out.modifier || 0) / factor;
        if (!Number.isInteger(m)) mark($t('{0}: Modifikator {1} ÷ {2} gerundet', where, out.modifier, factor));
        out.modifier = Math.round(m);
      }
    }
    const q = (reason, hint) => { mark(`${where}: ${reason}${hint ? $t(' – Vorschlag: ') + hint : ''}`); return { kind: '?', id: null, modifier: out.modifier ?? 0, foreign: { ...(s.foreign || {}), [fmode]: clone(s) } }; };
    const mp = table => {
      const k = String(s.id);
      if (!(k in table)) return undefined;
      return table[k];
    };
    switch (s.kind) {
      case 'attribute': {
        const v = mp(T.attr);
        if (v == null) return q($t('Eigenschaft {0} hat kein Gegenstück', s.id), s.id === 'constitution' ? $t('strength (KK), nur nach Rückfrage') : null);
        out.id = v;
        break;
      }
      case 'skill': {
        const v = mp(T.skill);
        if (v == null) {
          const amb = T.skillAmb?.[s.id];
          return q($t('Talent {0} hat kein eindeutiges Gegenstück', s.id), amb ? amb.join(' oder ') : T.M.skills_note?.[s.id]);
        }
        if (to === 'mireth' && T.M.skills_note?.[s.id]) mark(`${where}: ${T.M.skills_note[s.id]}`);
        out.id = v;
        break;
      }
      case 'combat': {
        const v = mp(T.combat);
        if (v == null) return q($t('Kampfwert {0} hat kein Gegenstück', s.id));
        out.id = v;
        break;
      }
      case 'spell': break;   // Mireth nutzt vorerst die DSA-Zauber
      case 'value': {
        const v = mp(T.value);
        if (v == null) return q($t('Heldenwert {0} hat kein Gegenstück', s.id));
        out.id = v;
        break;
      }
      case 'negative':
        return q($t('negative Eigenschaft {0} gibt es in Mireth nicht', s.id), T.M.negative_hint?.[s.id]);
      case 'ocean':
        if (from === 'legacy') break;   // OCEAN der Mischdateien ist schon Mireth
        return q($t('OCEAN-Wert {0} gibt es in DSA nicht', s.id));
      case 'ocean_against':
        return q($t('„gegen die eigene Natur“ gibt es in DSA nicht'), $t('negative Eigenschaft'));
      case 'survival':
        if (to === 'dsa' && ['hunger', 'thirst'].includes(s.id)) { out.kind = 'value'; break; }
        if (to === 'dsa') return q($t('Überlebenswert {0} gibt es in DSA nicht', s.id));
        break;
      default:
        return q($t('Art {0} unbekannt', s.kind));
    }
    if (to === 'dsa' && out.ocean_modifier) { keep('ocean_modifier', out.ocean_modifier); mark($t('{0}: OCEAN-Einfluss entfällt', where)); delete out.ocean_modifier; }
    if (to === 'mireth' && out.add_mr) { keep('add_mr', true); mark($t('{0}: Zuschlag Magieresistenz entfällt (Mireth hat keine MR)', where)); delete out.add_mr; }
    if (to === 'dsa' && restore('add_mr') && s.kind !== '?') out.add_mr = true;
    if (to === 'mireth' && out.at_zero) { keep('at_zero', true); delete out.at_zero; }
    if (to === 'dsa' && restore('at_zero') && s.kind !== '?') out.at_zero = true;
    if (to === 'mireth' && restore('ocean_modifier')) out.ocean_modifier = restore('ocean_modifier');
    if (to === 'mireth' && T.ambBack?.[s.kind]?.has(String(out.id))) out.foreign = { [fmode]: clone(s), via: out.id };
    return out;
  };

  // Gegenstand (ID)
  const item = (id, where) => {
    if (id == null) return id;
    if (id === '?') { mark($t('{0}: Gegenstand weiterhin „?“', where)); return id; }
    if (from === 'legacy') {
      const leg = T.M.legacy.custom_items?.[String(id)];
      if (leg) return leg;
    }
    const v = T.item[String(id)];
    if (v == null) {
      const name = (T.src.items || []).concat(T.src.custom_items || []).find(x => String(x.id) === String(id))?.name;
      mark($t('{0}: Gegenstand {1}[{2}] hat kein Gegenstück{3}', where, name ? name + ' ' : '', id, T.itemAmb?.[id] ? ' (mehrdeutig: ' + T.itemAmb[id].join(', ') + ')' : ''));
      return '?';
    }
    return v;
  };
  const itemField = (obj, key, where) => {
    const fi = obj.foreign_item;
    if (fi?.[to] != null && (obj[key] === '?' || (fi.via != null && fi.via === obj[key]))) { obj[key] = fi[to]; delete obj.foreign_item; return; }
    const orig = obj[key];
    const v = item(orig, where);
    if (v === '?' && orig !== '?') obj.foreign_item = { ...(obj.foreign_item || {}), [fmode]: orig };
    else if (to === 'mireth' && T.ambBack?.item.has(String(v))) obj.foreign_item = { [fmode]: orig, via: v };
    obj[key] = v;
  };
  // Gruppen und Typen gibt es je Regelwerk in eigener Liste
  const inDst = (list, id) => (T.dst[list] || []).some(x => x.id === id);
  const termTable = to === 'mireth' ? (T.M.item_terms || {})
    : Object.fromEntries(Object.entries(T.M.item_terms || {}).filter(([, v]) => v).map(([k, v]) => [v, k]));
  const groupOrType = (t, key, list, where) => {
    if (t[key] === '?' && t.foreign_item?.[to]) { Object.assign(t, t.foreign_item[to]); delete t.foreign_item; return; }
    const full = key === 'group' ? `group:${t.group}` : `type:${t.type}${t.subtype ? '/' + t.subtype : ''}`;
    const bare = key === 'group' ? full : `type:${t.type}`;
    const hit = full in termTable ? termTable[full] : bare in termTable ? termTable[bare] : undefined;
    if (hit) {
      const [k2, rest] = hit.split(':');
      const [v, sub] = rest.split('/');
      const old = { group: t.group, type: t.type, subtype: t.subtype };
      delete t.group; delete t.type; delete t.subtype;
      t[k2] = v;
      if (k2 === 'type') t.subtype = sub || (full === bare ? old.subtype ?? null : null);
      return;
    }
    if (hit === undefined && inDst(list, t[key])) {
      if (key === 'type' && t.subtype && !(T.dst.item_types.find(x => x.id === t.type)?.subtypes || []).some(x => x.id === t.subtype)) {
        mark($t('{0}: Untertyp {1} gibt es im Zielformat nicht (entfernt)', where, t.subtype));
        t.subtype = null;
      }
      return;
    }
    mark($t('{0}: {1} {2} gibt es im Zielformat nicht', where, key === 'group' ? $t('Gruppe') : $t('Typ'), t[key]));
    t.foreign_item = { ...(t.foreign_item || {}), [fmode]: { [key]: t[key], ...(key === 'type' ? { subtype: t.subtype ?? null } : {}) } };
    t[key] = '?';
  };
  const query = (q, where) => {
    for (const t of q?.terms || []) {
      if (t.group) groupOrType(t, 'group', 'item_groups', where);
      else if (t.type) groupOrType(t, 'type', 'item_types', where);
      else itemField(t, 'item', where);
    }
  };

  // Einfaches Feld über eine Tabelle; null = kein Gegenstück
  const scalar = (obj, key, table, where, label) => {
    if (table == null || obj[key] == null || obj[key] === '') return;
    if (obj[key] === '?') {
      const r = restore(key);
      if (r != null) { obj[key] = r; drop(key); } else mark($t('{0}: {1} weiterhin „?“', where, label));
      return;
    }
    const v = table[String(obj[key])];
    if (v == null) { keep(key, obj[key]); mark($t('{0}: {1} {2} hat kein Gegenstück', where, label, obj[key])); obj[key] = '?'; return; }
    obj[key] = v;
  };

  // Bedingung
  const cond = (c, where) => {
    if (!c) return c;
    if (c.kind === '?') {
      if (c.foreign?.[to]) return clone(c.foreign[to]);
      mark($t('{0}: weiterhin „?“', where));
      return c;
    }
    if (c.foreign?.[to] && c.foreign.via != null && c.foreign.via === JSON.stringify([c.kind, c.values])) return clone(c.foreign[to]);
    const q = reason => { mark(`${where}: ${reason}`); return { kind: '?', foreign: { ...(c.foreign || {}), [fmode]: clone(c) } }; };
    const out = clone(c);
    delete out.foreign;
    if (to === 'dsa' && MIRETH_ONLY_CONDS.includes(c.kind) && c.kind !== 'biome') return q($t('Bedingung „{0}“ gibt es in DSA nicht', c.kind));
    if (to === 'mireth' && DSA_ONLY_CONDS.includes(c.kind) && c.kind !== 'landscape') return q($t('Bedingung „{0}“ gibt es in Mireth nicht', c.kind));
    if (WORLD_LIST.includes(c.kind) && T.world) {
      let dim = c.kind, table = T.world[dim];
      if (to === 'mireth' && dim === 'landscape') { out.kind = 'biome'; table = T.world.landscape; }
      if (to === 'dsa' && dim === 'biome') { out.kind = 'landscape'; table = T.world.biome; }
      if (!table) return q($t('Bedingung „{0}“ hat kein Gegenstück', c.kind));
      const vals = [];
      let mehrdeutig = false;
      for (const v of c.values || []) {
        const m = table[v];
        if (m == null) return q($t('{0} = {1} hat kein Gegenstück', c.kind, v));
        if (to === 'mireth' && T.ambBack?.world[dim]?.has(String(m))) mehrdeutig = true;
        if (!vals.includes(m)) vals.push(m);
      }
      out.values = vals;
      if (mehrdeutig || vals.length < (c.values || []).length) out.foreign = { [fmode]: clone(c), via: JSON.stringify([out.kind, vals]) };
      return out;
    }
    switch (c.kind) {
      case 'stat': out.stat = stat(c.stat, where); if (out.stat?.kind === '?') return q($t('Wert nicht übersetzbar')); break;
      case 'item': query(out.query, where); break;
      case 'equipped':
        if (c.mode === 'item') itemField(out, 'item', where);
        if (c.mode === 'group' && out.group) groupOrType(out, 'group', 'item_groups', where);
        if (c.mode === 'talent') {
          // DSA-Kampftalent (Index 0-8) <-> Mireth-Waffentalent
          const map = to === 'mireth'
            ? { 0: 'unarmed', 1: 'blunt', 2: 'daggers', 3: 'swords', 4: 'axes', 5: 'polearms', 6: 'two_handed', 7: 'bows', 8: 'thrown' }
            : { unarmed: 0, blunt: 1, daggers: 2, swords: 3, axes: 4, polearms: 5, two_handed: 6, bows: 7, crossbows: 7, thrown: 8 };
          out.talent = map[c.talent] ?? '?';
          if (out.talent === '?') return q($t('Waffentalent {0} hat kein Gegenstück', c.talent));
        }
        break;
      case 'companion':
        if (T.companion) { const v = T.companion[c.companion]; if (v == null) return q($t('Gefährte {0} hat kein Gegenstück', c.companion)); out.companion = v; }
        break;
      case 'status': {
        const v = T.status[c.status];
        if (v == null) return q($t('Zustand {0} hat kein Gegenstück', c.status));
        out.status = v;
        break;
      }
      case 'money': if (T.M.money_factor !== 1) out.value = Math.round(c.value * (to === 'mireth' ? T.M.money_factor : 1 / T.M.money_factor)); break;
      case 'class': return q($t('Heldentypen/Klassen sind je Regelwerk verschieden'));
      case 'topic': if (!topicKnown(c.topic)) return q($t('Stichwort {0} gibt es im Zielformat nicht', c.topic)); break;
      case 'engine': if (from !== 'legacy') return q($t('Engine-Prüfung „{0}“ gilt nur im Ursprungsformat', c.name)); break;
      default: break;
    }
    return out;
  };

  // Stichwort (Gesprächsthema): Kennungen gelten je Regelwerk; ohne Gegenstück „?“, Original in foreign_topic
  function topicKnown(id) { return [...(T.dst.topics || []), ...(T.dst.custom_topics || [])].some(t => t.id === id); }
  const topicField = (obj, key, where) => {
    const ft = obj.foreign_topic;
    if (obj[key] === '?' && ft?.[to]) { obj[key] = ft[to]; delete obj.foreign_topic; return; }
    if (!obj[key] || obj[key] === '?' || topicKnown(obj[key])) { if (obj[key] === '?') mark($t('{0}: Stichwort weiterhin „?“', where)); return; }
    mark($t('{0}: Stichwort „{1}“ gibt es im Zielformat nicht (anlegen oder wählen)', where, obj[key]));
    obj.foreign_topic = { ...(ft || {}), [fmode]: obj[key] };
    obj[key] = '?';
  };

  // --- Knotenarten
  const checks = [['check', $t('Probe')], ['select_by', $t('Auswahl nach')]];
  for (const [k, label] of checks) {
    if (n[k] && (n.type === 'hidden_check' || n.type === 'check')) {
      const wasNeg = n[k].kind === 'negative';
      n[k] = stat(n[k], label);
      if (k === 'check') {
        const isNeg = n.check.kind === 'negative';
        if (wasNeg && !isNeg && n.next) { if (n.next.succumb) n.next.success = n.next.succumb; if (n.next.resist) n.next.fail = n.next.resist; delete n.next.succumb; delete n.next.resist; }
        if (!wasNeg && isNeg && n.next) { if (n.next.success) n.next.succumb = n.next.success; if (n.next.fail) n.next.resist = n.next.fail; delete n.next.success; delete n.next.fail; delete n.next.crit; }
      }
    }
  }
  if (n.type === 'check' && n.modifier_step) n.modifier_step = to === 'mireth' ? n.modifier_step * factor : Math.round(n.modifier_step / factor);
  if (n.type === 'select_hero' || n.type === 'each_hero') {
    if (n.carrying?.items?.length) {
      const r = restore('carrying');
      if (r && JSON.stringify(n.foreign.carrying.via) === JSON.stringify(n.carrying.items)) { n.carrying = r; drop('carrying'); delete n.foreign?.carrying?.via; if (n.foreign?.carrying && !Object.keys(n.foreign.carrying).length) delete n.foreign.carrying; }
      else {
        const m = n.carrying.items.map(i => item(i, $t('Held bestimmen: trägt')));
        if (m.includes('?') || (to === 'mireth' && m.some(i => T.ambBack?.item.has(String(i))))) { keep('carrying', clone(n.carrying)); n.foreign.carrying.via = m; }
        n.carrying = { ...n.carrying, items: m };
      }
    }
    if (n.by) n.by = stat(n.by, $t('Held bestimmen'));
    if (n.classes?.length) { keep('classes', n.classes); mark($t('Held bestimmen: Heldentypen/Klassen sind je Regelwerk verschieden')); n.classes = []; }
    else if (restore('classes')) { n.classes = restore('classes'); drop('classes'); }
    if (n.wielding) { keep('wielding', n.wielding); mark($t('Held bestimmen: Waffe in der Hand bitte neu wählen')); delete n.wielding; }
    else if (restore('wielding')) { n.wielding = restore('wielding'); drop('wielding'); }
  }
  if (n.trigger?.hidden_check) {
    n.trigger.hidden_check.check = stat(n.trigger.hidden_check.check, $t('Auslöser-Probe'));
    if (n.trigger.hidden_check.select_by) n.trigger.hidden_check.select_by = stat(n.trigger.hidden_check.select_by, $t('Auslöser: Auswahl nach'));
  }
  if (n.type === 'if') n.conditions = (n.conditions || []).map((c, i) => cond(c, $t('Bedingung {0}', i + 1)));
  if (n.type === 'mc' || n.type === 'answers') n.options.forEach((o, i) => {
    if (o.requires) {
      const r = o.requires.conditions ? o.requires : { combine: 'and', conditions: [o.requires] };
      r.conditions = r.conditions.map((c, k) => cond(c, $t('Antwort {0}, Voraussetzung {1}', i + 1, k + 1)));
      o.requires = r;
    }
    textField(o, `Antwort ${i + 1}`);
  });
  function textField(o, where) {
    if (to === 'mireth' && o.text_ref) {
      keep(where === 'Text' ? 'text_ref' : `text_ref:${where}`, { text_ref: o.text_ref, text_args: o.text_args });
      mark($t('{0}: Originaltext ({1}) muss neu geschrieben werden', where, [].concat(o.text_ref).map(r => `${r.file} #${r.index}`).join(' + ')));
      delete o.text_ref; delete o.text_args;
      o.text = o.text || '';
    } else if (to === 'dsa' && !o.text_ref) {
      const r = restore(where === 'Text' ? 'text_ref' : `text_ref:${where}`);
      if (r && !o.text) { o.text_ref = r.text_ref; if (r.text_args) o.text_args = r.text_args; delete o.text; drop(where === 'Text' ? 'text_ref' : `text_ref:${where}`); }
    }
  }
  if (n.type === 'text' || n.type === 'diary' || n.type === 'input_number' || n.type === 'input_text') textField(n, 'Text');
  if (n.type === 'topics') n.entries.forEach((e, i) => {
    topicField(e, 'topic', $t('Stichwort {0}', i + 1));
    if (e.requires) e.requires.conditions = e.requires.conditions.map((c, k) => cond(c, $t('Stichwort {0}, Voraussetzung {1}', i + 1, k + 1)));
  });
  if (n.type === 'learn_topic' || n.type === 'common_answer') topicField(n, 'topic', $t('Stichwort'));
  if ((n.type === 'dialog_start' || n.type === 'speaker') && n.portrait && typeof n.portrait === 'object' && to === 'mireth') {
    keep('portrait', n.portrait); mark($t('Porträt aus den Originaldaten: neues Bild nötig')); n.portrait = '';
  }
  if ((n.type === 'dialog_start' || n.type === 'speaker') && to === 'dsa' && !n.portrait && restore('portrait')) { n.portrait = restore('portrait'); drop('portrait'); }
  if (n.name_ref && to === 'mireth') { keep('name_ref', n.name_ref); mark($t('Name aus den Originaldaten: neu schreiben')); delete n.name_ref; n.name = n.name || ''; }
  if (to === 'dsa' && !n.name && restore('name_ref')) { n.name_ref = restore('name_ref'); delete n.name; drop('name_ref'); }
  if (n.type === 'combat' && n.groups && from !== 'legacy') { keep('groups', n.groups); mark($t('Kampf: Monstergruppen gelten nur im Ursprungsformat')); delete n.groups; }
  if (n.type === 'text' && n.image && typeof n.image === 'object' && to === 'mireth') { keep('image', n.image); mark($t('Bild aus den Originaldaten: neues Bild nötig')); delete n.image; }
  if (n.title_ref && to === 'mireth') { keep('title_ref', n.title_ref); mark($t('Fenstertitel aus den Originaldaten: neu schreiben')); delete n.title_ref; }

  if (n.type === 'switch') {
    const dim = n.dimension;
    let table = T.world?.[dim];
    let newDim = dim;
    if (to === 'mireth' && ['landscape', 'month', 'travel_heading'].includes(dim)) { newDim = null; }
    if (to === 'dsa' && ['temperature', 'wind', 'biome'].includes(dim)) { newDim = null; }
    if (!T.world) table = null;
    if (newDim === null) {
      keep('switch', { dimension: dim, next: n.next });
      mark($t('Verzweigung nach „{0}“ gibt es im Zielformat nicht – Ausgänge gelöst', dim));
      n.dimension = 'time_of_day';
      n.next = {};
    } else if (table) {
      const next = {};
      for (const [p, t] of Object.entries(n.next || {})) {
        if (p === 'else') { next.else = t; continue; }
        const m = table[p];
        if (m == null) { mark($t('Verzweigung: {0} = {1} hat kein Gegenstück (Ausgang gelöst)', dim, p)); keep('switch', { dimension: dim, next: n.next }); continue; }
        if (next[m] && next[m] !== t) { mark($t('Verzweigung: mehrere Werte fallen auf {0} zusammen', m)); keep('switch', { dimension: dim, next: n.next }); continue; }
        next[m] = t;
      }
      n.dimension = newDim;
      n.next = next;
    }
  }
  if (n.type === 'receive_item') itemField(n, 'item', $t('Item'));
  if (n.type === 'loot') (n.items || []).forEach((t, i) => itemField(t, 'item', $t('Vorrat {0}', i + 1)));
  if (n.type === 'effect' && n.keep_items?.length) {
    const m = n.keep_items.map(i => item(i, $t('Gegenstandsverlust, Ausnahme')));
    if (m.includes('?')) { keep('keep_items', n.keep_items); delete n.keep_items; } else n.keep_items = m;
  }
  if (n.ui_text_refs && to === 'mireth') { keep('ui_text_refs', n.ui_text_refs); delete n.ui_text_refs; }
  if (n.type === 'has_item' || n.type === 'remove_item') query(n.query, $t('Abfrage'));
  if (n.type === 'item_handover' && n.accept) query(n.accept, $t('Akzeptiert'));
  if (n.type === 'select_hero' || n.type === 'each_hero') for (const k of ['has_status', 'lacks_status']) scalar(n, k, T.status, $t('Held bestimmen'), $t('Zustand'));

  if (n.type === 'effect') {
    const effTable = Object.fromEntries(Object.keys(to === 'mireth' ? T.M.effect_stats : invert(T.M.effect_stats)).map(k => [k, k]));
    Object.assign(effTable, T.effect);
    if (to === 'dsa') for (const k of MIRETH_ONLY_EFFECTS) effTable[k] = null;
    scalar(n, 'stat', effTable, $t('Auswirkung'), $t('Art'));
    if (n.stat?.startsWith('status')) scalar(n, 'status', T.status, $t('Auswirkung'), $t('Zustand'));
    if (n.stat === 'value' && n.value) {
      n.value = stat(n.value, $t('Auswirkung'));
      if (n.value?.kind === '?') { mark($t('Auswirkung: Wert nicht übersetzbar')); }
    }
    if (n.target === 'companion') scalar(n, 'companion', T.companion, $t('Auswirkung'), $t('Held'));
    if (n.stat === 'money' && T.M.money_factor !== 1 && /^[+-]?\d+$/.test(String(n.amount))) n.amount = String(Math.round(+n.amount * (to === 'mireth' ? T.M.money_factor : 1 / T.M.money_factor)));
  }
  if (n.type === 'party' && !['hero_leave', 'hero_away', 'hero_return', 'mark'].includes(n.action)) scalar(n, 'npc', T.companion, $t('Gruppe'), 'NPC');

  // Ortsgebundenes und Medien: Kennungen gelten nur im jeweiligen Regelwerk
  if (from !== 'legacy') {
    const modeSpecific = [['combat', 'enemies', $t('Kampf')], ['shop', 'shop', $t('Händler')], ['dialog', 'dialog', $t('Gespräch')],
      ['media', 'file', $t('Medien')], ['travel_to', 'location', $t('Ortswechsel')], ['map_change', 'location', $t('Kartenänderung')]];
    for (const [type, key, label] of modeSpecific) {
      if (n.type !== type || !n[key]) continue;
      if (n[key] === '?') { const r = restore(key); if (r != null) { n[key] = r; drop(key); } else mark($t('{0}: weiterhin „?“', label)); continue; }
      keep(key, n[key]);
      mark($t('{0}: „{1}“ gilt nur im {2}-Format', label, n[key], from === 'dsa' ? 'DSA' : 'Mireth'));
      n[key] = '?';
    }
  }

  // Aufbewahrte Felder des Zielformats zurückholen, damit die Rundreise nichts verliert
  for (const key of ['image', 'title_ref', 'groups', 'keep_items', 'ui_text_refs']) {
    const r = restore(key);
    if (r != null && n[key] == null) { n[key] = r; drop(key); }
  }
  const sw = n.type === 'switch' ? restore('switch') : null;
  if (sw) { n.dimension = sw.dimension; n.next = sw.next; drop('switch'); }
  if (n.foreign && !Object.keys(n.foreign).length) delete n.foreign;
}

// Start-Knoten an die Zielform anpassen (Überland-Ortsangaben nur in Mireth)
function convertStart(n, category, T, notes) {
  if (category !== 'overland_random') return;
  const keys = ['location', 'biome', 'biome_not', 'weather', 'temperature', 'wind', 'routes', 'routes_not'];
  if (T.to === 'mireth' && T.from !== 'legacy') {
    const old = n.foreign?.start_where?.mireth;
    Object.assign(n, old || { location: 'any', biome: [], biome_not: [], weather: [], temperature: [], wind: [], routes: [], routes_not: [] });
    if (n.foreign?.start_where) { delete n.foreign.start_where.mireth; if (!Object.keys(n.foreign.start_where).length) delete n.foreign.start_where; }
  } else if (T.to === 'dsa') {
    const saved = Object.fromEntries(keys.filter(k => k in n).map(k => [k, n[k]]));
    const used = keys.some(k => Array.isArray(n[k]) ? n[k].length : n[k] && n[k] !== 'any');
    if (used) {
      notes.push($t('Start: Ortsbedingungen (Biom, Wetter, Strecken) legt in DSA Godot fest – aufbewahrt'));
      n.foreign = n.foreign || {};
      n.foreign.start_where = { mireth: saved };
    }
    for (const k of keys) delete n[k];
  }
}

// ------------------------------------------------------------ Datei
export function convertFile(file, from, to, C) {
  if (from === to) throw new Error($t('Quelle und Ziel sind gleich.'));
  if (to === 'legacy' || (from === 'legacy' && to !== 'mireth')) throw new Error($t('Altformat lässt sich nur nach Mireth umwandeln.'));
  const T = tables(C, from, to);
  const out = clone(file);
  const tg = isDialogData(file) ? TARGET[to].dialog : TARGET[to];
  out.format = tg.format;
  out.version = tg.version;
  const report = [];
  for (const ev of entriesOf(out)) {
    for (const [id, n] of Object.entries(ev.nodes || {})) {
      const notes = [];
      if (n.type === 'start') convertStart(n, out.category, T, notes);
      convertNode(n, T, notes);
      // Hinweis „weiterhin ?“ zählt nur, wenn wirklich noch etwas offen ist
      const open = JSON.stringify(n).includes('"?"');
      if (n.foreign && !Object.keys(n.foreign).length) delete n.foreign;
      if (notes.length || open) {
        n.unconverted = true;
        n.unconverted_notes = notes.length ? notes : [$t('„?“ im Knoten')];
        report.push({ event: ev.id, title: ev.title, node: id, type: n.type, notes: n.unconverted_notes });
      } else {
        delete n.unconverted;
        delete n.unconverted_notes;
      }
    }
  }
  return { file: out, report };
}

// Formatkennung -> Modus ('legacy' für alte Mischdateien)
export function modeOf(file) {
  if (file?.format === 'nlt.events' || file?.format === 'nlt.dialogs') return 'dsa';
  if (file?.format === 'mireth.dialogs') return 'mireth';
  if (file?.format === 'mireth.events') return (file.version || 1) >= 2 ? 'mireth' : 'legacy';
  return null;
}

export function reportText(report) {
  if (!report.length) return $t('Alles umgewandelt, keine offenen Stellen.');
  return report.map(r => `${r.event} / ${r.node} (${r.type}): ${r.notes.join('; ')}`).join('\n');
}
