// Prüft ein Ereignis auf Fehler (rot) und Hinweise (gelb).
import { $t } from './i18n.js';
import { TYPES, portsOf, producesOf, normalizeRequires, PRONOUNS, SUBFLOW_PORTS, conditionKinds, WORLD_LIST_CONDS, HUB_TYPES, COMMON_LISTS, IMAGE_POSITIONS, DICE_POSITIONS, CUTSCENES } from './schema.js';
import { refList, displayText } from './ltx.js';

const DICE = /^([+-]|=)?\s*(\d+|\d*W\d+(\s*[+-]\s*\d+)?|\(?[a-z0-9_+\-*/(), ]+\)?)$/i;
const has = (list, id) => (list || []).some(x => String(x.id) === String(id));
const EXPR = /^[a-z0-9_+\-*/(), %&]+$/i;
const COUNT = /^(\d+|\d*W\d+(\s*[+-]\s*\d+)?)$/i;

export function validateEvent(ev, file, V) {
  const issues = [];
  const add = (node, level, msg) => issues.push({ node, level, msg });
  const nodes = ev.nodes;

  if (!nodes.start) add(null, 'error', $t('Start-Knoten fehlt.'));
  const dialog = file.category === 'dialog';
  if (nodes.start && (nodes.start.type === 'dialog_start') !== dialog) add('start', 'error', dialog ? $t('Gespräche beginnen mit „Gesprächsbeginn“.') : $t('„Gesprächsbeginn“ gibt es nur in Gesprächsdateien.'));
  const topicOk = id => V.topics.some(t => t.id === id);
  const hubs = Object.entries(nodes).filter(([, n]) => HUB_TYPES.includes(n.type));

  // Erreichbarkeit
  const reach = new Set();
  const stack = nodes.start ? ['start'] : [];
  while (stack.length) {
    const id = stack.pop();
    if (reach.has(id) || !nodes[id]) continue;
    reach.add(id);
    for (const t of Object.values(nodes[id].next || {})) if (t) stack.push(t);
  }

  // Knoten innerhalb eines Unterablaufs (je Held), der zum Knoten zurückkehrt
  const subtree = start => {
    const inner = new Set();
    const st = start ? [start] : [];
    while (st.length) { const x = st.pop(); if (inner.has(x) || !nodes[x]) continue; inner.add(x); for (const t of Object.values(nodes[x].next || {})) if (t) st.push(t); }
    return inner;
  };
  const checkSubflow = (id, port, label) => {
    const inner = subtree(nodes[id].next?.[port]);
    if (!inner.size) return;
    if (inner.has(id)) add(id, 'error', $t('Der Zweig „{0}“ führt zurück zu diesem Knoten (er kehrt ohnehin automatisch zurück).', label));
    for (const [oid, on] of Object.entries(nodes)) {
      if (inner.has(oid) || oid === id) continue;
      for (const t of Object.values(on.next || {})) if (t && inner.has(t)) add(id, 'error', $t('Der Zweig „{0}“ teilt Knoten mit dem Hauptablauf ({1} → {2}).', label, oid, t));
    }
    for (const x of inner) if (nodes[x].type === 'jump') add(x, 'warn', $t('Sprung innerhalb des Zweigs „{0}“ verlässt den Knoten {1}.', label, id));
  };
  // Für „für jeden Helden würfeln“: in welchen Knoten ist {hero:random_X} gültig?
  const perHero = {};
  for (const [id, n] of Object.entries(nodes)) if (n.type === 'random' && n.mode === 'each_hero')
    perHero[id] = new Set([...subtree(n.next?.hit), ...subtree(n.next?.miss)]);

  const checkStat = (id, stat, what, { forCheck = true } = {}) => {
    if (!stat) return add(id, 'error', $t('{0}: nicht gewählt.', what));
    if (stat.kind === '?') return add(id, 'error', $t('{0}: „?“ – nicht umgewandelt, bitte einen Wert wählen.', what));
    const kinds = forCheck ? V.R.checkKinds : V.R.statKinds;
    if (!kinds[stat.kind]) return add(id, 'error', $t('{0}: Art „{1}“ gibt es im {2}-Modus nicht.', what, stat.kind, V.R.label));
    const list = V.lists[stat.kind];
    const e = (list || []).find(x => String(x.id) === String(stat.id));
    if (!e) return add(id, 'error', $t('{0}: unbekannter Wert {1}/{2}.', what, stat.kind, stat.id));
    if (forCheck && stat.kind === 'skill' && e.category === 'combat')
      add(id, 'error', $t('{0}: Waffentalente gibt es nicht mehr als Probe – bitte „Kampfwert“ wählen.', what));
    if (forCheck && e.no_check) add(id, 'error', $t('{0}: auf {1} gibt es keine Probe.', what, e.name));
    if (stat.kind === 'ocean_against' && !['high', 'low'].includes(stat.direction)) add(id, 'error', $t('{0}: Richtung (hoch/niedrig) fehlt.', what));
    if (stat.ocean_modifier && !has(V.lists.ocean, stat.ocean_modifier)) add(id, 'error', $t('{0}: unbekannter OCEAN-Wert {1}.', what, stat.ocean_modifier));
    if (forCheck && V.R.modStep > 1 && (+stat.modifier || 0) % V.R.modStep) add(id, 'warn', $t('{0}: Modifikator {1} ist kein Vielfaches von {2}.', what, stat.modifier, V.R.modStep));
    if (stat.modifier_expr && !EXPR.test(stat.modifier_expr)) add(id, 'error', $t('{0}: Formel enthält ungültige Zeichen.', what));
    for (const g of stat.require_groups || []) if (!V.itemGroups.some(x => x.id === g)) add(id, 'error', $t('{0}: unbekannte Waffengruppe {1}.', what, g));
  };
  const checkQuery = (id, q, what) => {
    if (!q || !q.terms?.length) return add(id, 'error', $t('{0}: keine Bedingung.', what));
    for (const t of q.terms) {
      if (t.group) { if (!V.itemGroups.some(x => x.id === t.group)) add(id, 'error', $t('{0}: unbekannte Gruppe {1}.', what, t.group)); }
      else if (t.type) { if (!V.itemTypes.some(x => x.id === t.type)) add(id, 'error', $t('{0}: unbekannter Item-Typ {1}.', what, t.type)); }
      else if (t.item == null && t.magic != null) { /* Eigenschaft: jeder (nicht) magische Gegenstand */ }
      else if (t.item == null || !V.itemById.has(String(t.item))) add(id, 'error', $t('{0}: Item fehlt oder unbekannt{1}.', what, t.item === '?' ? $t(' („?“ – nicht umgewandelt)') : ''));
    }
  };
  const checkCondition = (id, c, what) => {
    if (!c) return;
    if (!conditionKinds(V)[c.kind]) return add(id, 'error', $t('{0}: Bedingung „{1}“ gibt es im {2}-Modus nicht{3}.', what, c.kind, V.R.label, c.kind === '?' ? $t(' (nicht umgewandelt)') : ''));
    if (WORLD_LIST_CONDS.includes(c.kind)) {
      if (!c.values?.length) add(id, 'error', $t('{0}: keine Werte gewählt.', what));
      for (const v of c.values || []) if (!has(V.world[c.kind], v)) add(id, 'error', $t('{0}: unbekannter Wert {1}.', what, v));
    }
    if (c.kind === 'biome' && file.category !== 'overland_random') add(id, 'warn', $t('{0}: Biom-Abfrage ist nur bei Überland-Ereignissen sinnvoll.', what));
    if (c.kind === 'stat') {
      checkStat(id, c.stat, what, { forCheck: false });
      if (c.who === 'ref') checkRef(id, c.ref, 'hero', what);
      if (c.who === 'refs') { if (!c.refs?.length) add(id, 'error', $t('{0}: keine Helden-Knoten.', what)); for (const r of c.refs || []) checkRef(id, r, 'hero', what); }
    }
    if (c.kind === 'timer' && !c.timer?.trim()) add(id, 'error', $t('{0}: Name des Zeitgebers fehlt.', what));
    if (c.kind === 'party_mark' && !c.mark?.trim()) add(id, 'error', $t('{0}: Name des Merkmals fehlt.', what));
    if (c.kind === 'field' && !/^\s*\d+(-\d+)?\s*,\s*\d+(-\d+)?\s*(;\s*\d+(-\d+)?\s*,\s*\d+(-\d+)?\s*)*$/.test(c.fields || '')) add(id, 'error', $t('{0}: Felder „x,y“, Bereiche „x,y1-y2“, getrennt mit „;“.', what));
    if (c.kind === 'rule_option' && !/^[a-z_0-9]+$/.test(c.option || '')) add(id, 'error', $t('{0}: Name des Schalters fehlt.', what));
    if (c.kind === 'movement' && !c.values?.length) add(id, 'error', $t('{0}: keine Richtung gewählt.', what));
    if (c.kind === 'given_item') {
      if (!c.ref || nodes[c.ref]?.type !== 'item_handover') add(id, 'error', $t('{0}: braucht einen Knoten „Item geben“ als Bezug.', what));
      if ('item' in c && (c.item == null || !V.itemById.has(String(c.item)))) add(id, 'error', $t('{0}: Gegenstand fehlt oder unbekannt.', what));
    }
    if (c.kind === 'container' && (!String(c.id ?? '').trim() || !c.items?.length)) add(id, 'error', $t('{0}: Behälter und Gegenstände angeben.', what));
    if (c.kind === 'check_result' && (!c.ref || !nodes[c.ref] || !['check', 'hidden_check'].includes(nodes[c.ref].type))) add(id, 'error', $t('{0}: braucht eine Probe als Bezug.', what));
    if (c.kind === 'counter' && !c.counter) add(id, 'error', $t('{0}: Zähler-Name fehlt.', what));
    if (c.kind === 'clock' && !(/^\d\d:\d\d$/.test(c.from) && /^\d\d:\d\d$/.test(c.to))) add(id, 'error', $t('{0}: Uhrzeit als HH:MM.', what));
    if ((c.kind === 'travel_phase' || c.kind === 'travel_from') && !c.values?.length) add(id, 'error', $t('{0}: keine Werte gewählt.', what));
    if (c.kind === 'god_favor' && !has(V.gods, c.god)) add(id, 'error', $t('{0}: Gott fehlt.', what));
    if (c.kind === 'engine' && !/^[a-z][a-z0-9_]*$/.test(c.name || '')) add(id, 'error', $t('{0}: Name der Engine-Prüfung fehlt (a-z, 0-9, _).', what));
    if (c.kind === 'item' && c.ref) checkRef(id, c.ref, 'hero', what);
    if (c.kind === 'companion' && c.companion !== 'any' && !has(V.companions, c.companion)) add(id, 'error', $t('{0}: unbekannter Gefährte {1}.', what, c.companion));
    if (c.kind === 'status') {
      if (!has(V.statuses, c.status)) add(id, 'error', $t('{0}: unbekannter Zustand {1}.', what, c.status));
      if (c.who === 'ref') checkRef(id, c.ref, 'hero', what);
    }
    if (c.kind === 'trait' && !has(V.traits, c.trait)) add(id, 'error', $t('{0}: unbekannter Kniff {1}.', what, c.trait));
    if (c.kind === 'quality') {
      if (!c.ref || !nodes[c.ref] || !['check', 'hidden_check'].includes(nodes[c.ref].type)) add(id, 'error', $t('{0}: QS braucht eine Probe als Bezug.', what));
      else if (!upstream(id).has(c.ref)) add(id, 'warn', $t('{0}: {1} liegt nicht vor diesem Knoten im Ablauf.', what, c.ref));
    }
    if ((c.kind === 'class' || c.kind === 'people') && !c.values?.length) add(id, 'error', $t('{0}: keine Werte gewählt.', what));
    if (c.kind === 'flag' && !c.flag) add(id, 'error', $t('{0}: Flag-Name fehlt.', what));
    if (c.kind === 'topic' && !topicOk(c.topic)) add(id, 'error', $t('{0}: unbekanntes Stichwort {1}{2}.', what, c.topic || '', c.topic === '?' ? $t(' („?“ – nicht umgewandelt)') : ''));
    if (c.kind === 'item') checkQuery(id, c.query, what);
    if (c.kind === 'equipped') {
      if (c.mode === 'item' && (c.item == null || !V.itemById.has(String(c.item)))) add(id, 'error', $t('{0}: Waffe fehlt oder unbekannt.', what));
      if (c.mode === 'group' && !V.itemGroups.some(g => g.id === c.group)) add(id, 'error', $t('{0}: Waffengruppe fehlt.', what));
      if (c.mode === 'talent' && !has(V.weaponTalents, c.talent)) add(id, 'error', $t('{0}: Waffentalent fehlt.', what));
    }
  };
  const upstream = target => {
    // alle Knoten, von denen aus target erreichbar ist
    const res = new Set();
    const rev = {};
    for (const [id, n] of Object.entries(nodes)) for (const t of Object.values(n.next || {})) if (t) (rev[t] = rev[t] || []).push(id);
    const st = [...(rev[target] || [])];
    while (st.length) { const x = st.pop(); if (res.has(x)) continue; res.add(x); st.push(...(rev[x] || [])); }
    return res;
  };
  const checkRef = (id, ref, kind, what) => {
    if (!ref) return add(id, 'error', $t('{0}: kein Knoten gewählt.', what));
    const n = nodes[ref];
    if (!n) return add(id, 'error', $t('{0}: Knoten {1} existiert nicht.', what, ref));
    if (producesOf(n) !== kind && !(kind === 'hero' && ['item', 'heroes'].includes(producesOf(n)))) add(id, 'error', $t('{0}: {1} liefert keinen {2}.', what, ref, kind === 'hero' ? $t('Helden') : $t('Gegenstand')));
    else if (perHero[ref]) {
      if (!perHero[ref].has(id)) add(id, 'error', $t('{0}: der Held aus {1} ist nur in dessen Zweigen „Treffer“/„kein Treffer“ bekannt – danach {heroes:{2}.hit} bzw. {heroes:{3}.miss} verwenden.', what, ref, ref, ref));
    }
    else if (!upstream(id).has(ref)) add(id, 'warn', $t('{0}: {1} liegt nicht vor diesem Knoten im Ablauf.', what, ref));
  };

  for (const [id, n] of Object.entries(nodes)) {
    if (!TYPES[n.type]) { add(id, 'error', $t('Unbekannter Typ {0}.', n.type)); continue; }
    if (TYPES[n.type].dialogOnly && !dialog) add(id, 'error', $t('„{0}“ gibt es nur in Gesprächsdateien.', TYPES[n.type].name));
    if (id !== 'start' && n.type !== 'comment' && !reach.has(id)) add(id, 'warn', $t('Nicht vom Start aus erreichbar.'));
    if (n.todo) add(id, 'warn', 'TODO' + (n.todo_note ? ': ' + n.todo_note : ''));
    if (n.unconverted) add(id, 'error', $t('Nicht umgewandelt') + (n.unconverted_notes?.length ? ': ' + n.unconverted_notes.join('; ') : '') + '.');
    // Originaltext-Verweise und ihre %s-Argumente
    for (const o of [n, ...(n.options || [])]) {
      const refs = refList(o.text_ref);
      if (refs.length && !V.R.textRefs) add(id, 'error', $t('Verweise auf Originaltexte (text_ref) gibt es nur im DSA-Modus.'));
      for (const r of refs) if (!r.file || !(r.index >= 0)) add(id, 'error', $t('Originaltext: Datei oder Nummer fehlt.'));
      const t = refs.length ? displayText(o) : '';
      const need = (t.match(/%s|%d/g) || []).length;
      if (refs.length && !t.includes('…') && need !== (o.text_args || []).length)
        add(id, 'warn', $t('Originaltext hat {0} Platzhalter (%s), angegeben sind {1}.', need, (o.text_args || []).length));
    }
    const ports = portsOf(n, V);
    for (const [p, t] of Object.entries(n.next || {})) {
      if (!ports.includes(p)) add(id, 'warn', $t('Verbindung über entfernten Ausgang „{0}“.', p));
      if (t && !nodes[t]) add(id, 'error', $t('Ausgang „{0}“ zeigt auf fehlenden Knoten {1}.', p, t));
    }
    // Platzhalter in Texten
    for (const txt of [n.text, n.label, ...(n.text_args || []), ...(n.options || []).flatMap(o => [o.text, o.unavailable_hint, ...(o.text_args || [])])]) {
      if (!txt) continue;
      for (const m of txt.matchAll(/\{(count|value):([a-z0-9_.]+)(?::[^}]*)?\}/g)) {
        if (m[1] === 'count' && (!nodes[m[2]] || nodes[m[2]].type !== 'receive_item')) add(id, 'error', $t('{0}: {1} ist kein „Item erhalten“-Knoten.', m[0], m[2]));
        if (m[1] === 'value' && (!nodes[m[2]] || nodes[m[2]].type !== 'effect')) add(id, 'error', $t('{0}: {1} ist kein „Auswirkung“-Knoten.', m[0], m[2]));
      }
      for (const m of txt.matchAll(/\{(sex|plural):([a-z0-9_]+):([^}]*)\}/g)) {
        if (m[1] === 'sex') checkRef(id, m[2], 'hero', $t('Platzhalter {0}', m[0]));
        else if (!nodes[m[2]] || nodes[m[2]].type !== 'receive_item') add(id, 'error', $t('{0}: {1} ist kein „Item erhalten“-Knoten.', m[0], m[2]));
        if (!m[3].includes('|')) add(id, 'error', $t('{0}: zwei Formen mit „|“ trennen.', m[0]));
      }
      for (const m of txt.matchAll(/\{(hero|item|companion|heroes):([a-z0-9_.]+)(?::([a-zäöü]+))?\}/g)) {
        const [ph, kind, ref, form] = m;
        if (form && (kind === 'item' || kind === 'heroes')) add(id, 'error', $t('{0}: Pronomen gibt es nur für Helden und Gefährten.', ph));
        else if (form && !PRONOUNS.includes(form.toLowerCase())) add(id, 'error', $t('{0}: unbekanntes Pronomen „{1}“ (erlaubt: {2}).', ph, form, PRONOUNS.join(', ')));
        if (kind === 'companion') { if (!V.companions.some(c => c.id === ref)) add(id, 'error', $t('Unbekannter Gefährte {0}.', ph)); }
        else if (kind === 'heroes') {
          const [rid, which] = ref.split('.');
          if (nodes[rid] && producesOf(nodes[rid]) === 'heroes') {
            if (which) add(id, 'error', $t('{0}: bei gewählten Helden ohne „.{1}“ schreiben: {heroes:{2}}.', ph, which, rid));
            else if (!upstream(id).has(rid)) add(id, 'warn', $t('{0}: {1} liegt nicht vor diesem Knoten im Ablauf.', ph, rid));
          }
          else if (nodes[rid]?.type === 'each_hero') { if (which) add(id, 'error', $t('{0}: „Für jeden Helden“ ohne „.{1}“ schreiben: {heroes:{2}}.', ph, which, rid)); }
          else if (!nodes[rid] || nodes[rid].type !== 'random' || nodes[rid].mode !== 'each_hero') add(id, 'error', $t('{0}: {1} liefert keine Heldenliste.', ph, rid));
          else if (!['hit', 'miss'].includes(which)) add(id, 'error', $t('{0}: nach dem Punkt „hit“ oder „miss“ angeben.', ph));
          else if (perHero[rid].has(id)) add(id, 'warn', $t('{0}: innerhalb der Zweige ist die Liste noch nicht vollständig.', ph));
          else if (!upstream(id).has(rid)) add(id, 'warn', $t('{0}: {1} liegt nicht vor diesem Knoten im Ablauf.', ph, rid));
        }
        else if (ref.includes('.')) add(id, 'error', $t('{0}: ungültiger Bezug.', ph));
        else if (kind === 'hero' && nodes[ref] && producesOf(nodes[ref]) === 'heroes') add(id, 'error', $t('{0}: {1} liefert mehrere Helden – {heroes:{2}} verwenden.', ph, ref, ref));
        else checkRef(id, ref, kind, $t('Platzhalter {0}', ph));
      }
    }

    switch (n.type) {
      case 'dialog_start':
        if (!n.name?.trim() && !refList(n.name_ref).length) add(id, 'warn', $t('Name der Person fehlt.'));
        if (n.tolerance != null && !(Number.isInteger(n.tolerance) && n.tolerance >= 0)) add(id, 'error', $t('Geduld: ganze Zahl ≥ 0 oder leer.'));
        for (const p of ['topics', 'answers']) {
          const t = n.next?.[p];
          if (t && nodes[t] && nodes[t].type !== p) add(id, 'error', $t('Ausgang „{0}“ muss auf einen Knoten „{1}“ zeigen.', p === 'topics' ? $t('Stichwörter') : $t('Antworten'), TYPES[p].name));
        }
        if (!['greeting', 'topics', 'answers', 'farewell'].some(p => n.next?.[p]) && !(n.tolerance === 0 && n.next?.refuse))
          add(id, 'warn', $t('Weder Begrüßung noch Stichwörter, Antworten oder Abschied verbunden – das Gespräch ist leer.'));
        if (n.tolerance === 0 && ['greeting', 'topics', 'answers'].some(p => n.next?.[p])) add(id, 'warn', $t('Geduld 0: die Person redet nie, nur „redet nicht“ läuft.'));
        break;
      case 'topics': case 'answers': {
        const from = Object.entries(nodes).flatMap(([oid, on]) => Object.entries(on.next || {}).filter(([, t]) => t === id).map(([p]) => [oid, p]));
        if (from.some(([oid, p]) => !(oid === 'start' && p === n.type))) add(id, 'error', $t('„{0}“ gehört an den Ausgang „{1}“ des Gesprächsbeginns (nicht in einen Zweig).', TYPES[n.type].name, n.type === 'topics' ? $t('Stichwörter') : $t('Antworten')));
        if (hubs.filter(([, h]) => h.type === n.type).length > 1) add(id, 'error', $t('Mehr als ein Knoten „{0}“ in diesem Gespräch.', TYPES[n.type].name));
        if (n.type === 'topics') {
          const seen = new Set();
          n.entries.forEach((e, i) => {
            if (!topicOk(e.topic)) add(id, 'error', $t('Stichwort {0}: unbekannt ({1}){2}.', i + 1, e.topic || $t('leer'), e.topic === '?' ? $t(' – nicht umgewandelt') : ''));
            if (seen.has(e.topic)) add(id, 'error', $t('Stichwort „{0}“ steht doppelt in der Liste.', e.topic));
            seen.add(e.topic);
            const req = normalizeRequires(e.requires);
            (req?.conditions || []).forEach((c, k) => checkCondition(id, c, $t('Stichwort {0}, Voraussetzung {1}', i + 1, k + 1)));
          });
          if (!n.entries.length && !n.next?.unknown) add(id, 'warn', $t('Keine Stichwörter – jede Frage bekommt die Antwort für unbekannte Stichwörter.'));
        } else {
          if (!n.options.length) add(id, 'error', $t('Keine Antworten.'));
          n.options.forEach((o, i) => {
            if (!o.text?.trim() && !refList(o.text_ref).length) add(id, 'error', $t('Antwort {0} ist leer.', i + 1));
            const req = normalizeRequires(o.requires);
            (req?.conditions || []).forEach((c, k) => checkCondition(id, c, $t('Antwort {0}, Voraussetzung {1}', i + 1, k + 1)));
            if (o.hidden && !Object.values(nodes).some(x => x.type === 'answer_toggle' && x.option === o.id && x.value)) add(id, 'warn', $t('Antwort {0} ist anfangs gesperrt, wird aber nirgends freigeschaltet.', i + 1));
          });
        }
        break;
      }
      case 'speaker':
        if (!n.name?.trim() && !refList(n.name_ref).length && n.portrait == null) add(id, 'warn', $t('Weder Name noch Porträt – der Knoten bewirkt nichts.'));
        break;
      case 'answer_toggle': {
        const ans = hubs.find(([, h]) => h.type === 'answers')?.[1];
        if (!ans) add(id, 'error', $t('Dieses Gespräch hat keine Antwortliste.'));
        else if (!ans.options.some(o => o.id === n.option)) add(id, 'error', $t('Antwort „{0}“ gibt es in der Antwortliste nicht.', n.option || ''));
        break;
      }
      case 'learn_topic': if (!topicOk(n.topic)) add(id, 'error', $t('Unbekanntes Stichwort {0}{1}.', n.topic || '', n.topic === '?' ? $t(' („?“ – nicht umgewandelt)') : '')); break;
      case 'common_answer':
        if (!COMMON_LISTS[n.list]) add(id, 'error', $t('Unbekannte Liste {0}.', n.list));
        if (n.topic && !topicOk(n.topic)) add(id, 'error', $t('Unbekanntes Stichwort {0}.', n.topic));
        break;
      case 'sequence':
        if (n.branches.length < 2) add(id, 'warn', $t('Nur ein Zweig – „Der Reihe nach“ ist dann überflüssig.'));
        break;
      case 'start':
        if (n.clock?.at != null && !/^\d{1,2}:\d{2}$/.test(n.clock.at)) add(id, 'error', $t('Zeitauslöser: Uhrzeit hh:mm.'));
        if (n.clock?.flag != null && !String(n.clock.flag).trim()) add(id, 'error', $t('Merkerauslöser: Merker fehlt.'));
        if (n.trigger) {
          const ch = n.trigger.chance;
          if ((ch == null || ch === '') && !n.trigger.hidden_check) add(id, 'error', $t('Auslöser: weder Chance noch verdeckte Probe.'));
          if (ch != null && ch !== '' && (ch < 0 || ch > 100)) add(id, 'error', $t('Auslöser: Chance muss zwischen 0 und 100 liegen.'));
          if (n.trigger.hidden_check) checkStat(id, n.trigger.hidden_check.check, $t('Auslöser-Probe'));
        }
        if (!n.next?.out) add(id, 'warn', $t('Start ist mit nichts verbunden.'));
        break;
      case 'check': case 'hidden_check':
        if (n.dice_position && !DICE_POSITIONS.some(([v]) => v === n.dice_position)) add(id, 'error', $t('Unbekannte Lage des Würfelfensters „{0}“.', n.dice_position));
        if (n.auto_success) {
          const a = n.auto_success;
          if (a.rule && !/^[a-z_0-9]+$/.test(a.rule)) add(id, 'error', $t('Automatischer Erfolg: ungültiger Schaltername „{0}“.', a.rule));
          if (!a.classes?.length && !a.items?.length) add(id, 'warn', $t('Automatischer Erfolg ohne Heldentyp und Gegenstand: jeder besteht ohne Würfeln.'));
        }
        break;
      case 'text': case 'diary':
        if (n.type === 'diary' && n.action === 'remove') {
          if (!n.entry_id?.trim()) add(id, 'error', $t('Löschen ohne Kennung.'));
          break;
        }
        if (n.type === 'diary' && n.action && !['add', 'remove'].includes(n.action)) add(id, 'error', $t('Unbekannte Aktion „{0}“.', n.action));
        if (!n.text?.trim() && !refList(n.text_ref).length) add(id, 'error', $t('Text ist leer.'));
        if (n.image_position && !IMAGE_POSITIONS.some(([v]) => v === n.image_position)) add(id, 'error', $t('Unbekannte Bildlage „{0}“.', n.image_position));
        if (n.image_position && !n.image) add(id, 'warn', $t('Bildlage ohne Bild.'));
        break;
      case 'mc':
        if (!n.options.length) add(id, 'error', $t('Keine Antwortmöglichkeiten.'));
        n.options.forEach((o, i) => {
          if (!o.text?.trim() && !refList(o.text_ref).length) add(id, 'error', $t('Antwort {0} ist leer.', i + 1));
          const req = normalizeRequires(o.requires);
          if (req && !req.conditions.length) add(id, 'error', $t('Antwort {0}: Voraussetzungs-Gruppe ist leer.', i + 1));
          (req?.conditions || []).forEach((c, k) => checkCondition(id, c, $t('Antwort {0}, Voraussetzung {1}', i + 1, k + 1)));
        });
        if (n.options.length && n.options.every(o => normalizeRequires(o.requires)?.conditions.length)) add(id, 'warn', $t('Alle Antworten haben Voraussetzungen – im Zweifel ist keine wählbar.'));
        break;
      case 'random': {
        if (n.mode === 'each_hero') {
          if (!(n.percent >= 0 && n.percent <= 100)) add(id, 'error', $t('Treffer-Chance muss zwischen 0 und 100 liegen.'));
          checkSubflow(id, 'hit', $t('Treffer'));
          checkSubflow(id, 'miss', $t('kein Treffer'));
          if (!n.next?.hit && !n.next?.miss) add(id, 'warn', $t('Weder „Treffer“ noch „kein Treffer“ verbunden – der Wurf bewirkt je Held nichts.'));
          break;
        }
        const sum = n.branches.reduce((s, b) => s + (+b.percent || 0), 0);
        if (sum > 100) add(id, 'error', $t('Summe der Prozente ist {0} (> 100).', sum));
        break;
      }
      case 'hidden_check':
        checkStat(id, n.check, $t('Probe'));
        if (n.select_by) checkStat(id, n.select_by, $t('Auswahl nach'));
        if (n.performer === 'ref') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        for (const r of [].concat(n.exclude_ref || [])) checkRef(id, r, 'hero', $t('Nicht derselbe wie'));
        if (n.success_rule === 'count' && !(n.count && /^(\d+|party\/2)$/.test(String(n.count.value).trim()))) add(id, 'error', $t('Anzahl: Zahl oder „party/2“ angeben.'));
        break;
      case 'each_hero':
      case 'select_hero':
        if ((n.mode === 'best' || n.mode === 'worst') && !n.by_check) checkStat(id, n.by, $t('Nach'), { forCheck: false });
        if (n.by_check && nodes[n.by_check]?.type !== 'hidden_check') add(id, 'error', $t('{0}: braucht eine Probe als Bezug.', $t('Nach dem Wurf bei')));
        if (n.mode === 'ref') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        if (n.mode === 'nth' && !(n.index >= 1 && n.index <= 7)) add(id, 'error', $t('Nummer des Helden: 1 bis 7.'));
        for (const r of [].concat(n.exclude_ref || [])) checkRef(id, r, 'hero', $t('Nicht derselbe wie'));
        for (const f of [n, ...(n.tries || [])]) {
          for (const t of f.wielding?.talents || []) if (!has(V.weaponTalents, t)) add(id, 'error', $t('Unbekanntes Waffentalent {0}.', t));
          for (const i of [...(f.wielding?.items || []), ...(f.carrying?.items || [])]) if (!V.itemById.has(String(i))) add(id, 'error', $t('Unbekannter Gegenstand {0}.', i));
          for (const c of f.classes || []) if (!has(V.classes, c)) add(id, 'error', $t('Unbekannter Heldentyp/Klasse {0}.', c));
          for (const c of f.exclude_companions || []) if (!has(V.companions, c)) add(id, 'error', $t('Unbekannter NPC {0}.', c));
        }
        break;
      case 'check': {
        checkStat(id, n.check, $t('Probe'));
        if (n.mode === 'multiple' && !(n.max_heroes >= 1 && n.max_heroes <= 7)) add(id, 'error', $t('Max. Helden muss zwischen 1 und 7 liegen.'));
        if (n.mode === 'repeat' && n.max_attempts != null && !(n.max_attempts >= 1)) add(id, 'error', $t('Max. Versuche muss mindestens 1 sein (oder unbegrenzt).'));
        // Der Fehlschlag-Zweig ist ein Unterablauf und darf nicht in den Hauptablauf führen.
        if (n.mode !== 'single') checkSubflow(id, 'on_fail', $t('bei Fehlschlag'));
        break;
      }
      case 'if':
        if (!n.conditions?.length) add(id, 'error', $t('Keine Bedingung.'));
        (n.conditions || []).forEach((c, i) => checkCondition(id, c, $t('Bedingung {0}', i + 1)));
        break;
      case 'has_item': checkQuery(id, n.query, $t('Abfrage')); break;
      case 'receive_item':
        if (n.item == null || !V.itemById.has(String(n.item))) add(id, 'error', $t('Item fehlt oder unbekannt.'));
        if (!COUNT.test(String(n.count).trim()) || String(n.count).trim() === '0') add(id, 'error', $t('Anzahl: Zahl ≥ 1 oder Würfel (z. B. 1W6).'));
        if (n.hero_ref) checkRef(id, n.hero_ref, 'hero', $t('Zuerst an'));
        break;
      case 'item_effect':
        if (n.item == null || !V.itemById.has(String(n.item))) add(id, 'error', $t('Item fehlt oder unbekannt.'));
        break;
      case 'timer':
        if (!n.timer?.trim()) add(id, 'error', $t('Name des Zeitgebers fehlt.'));
        if (!EXPR.test(String(n.minutes ?? '').trim())) add(id, 'error', $t('Minuten: Zahl oder Formel.'));
        break;
      case 'face':
        if (n.mode !== 'random' && !Number.isInteger(n.dir)) add(id, 'error', $t('Richtung fehlt.'));
        break;
      case 'item_handover':
        if (n.accept) checkQuery(id, n.accept, $t('Akzeptiert'));
        if (n.hero_ref) checkRef(id, n.hero_ref, 'hero', $t('Aus dem Gepäck von'));
        break;
      case 'remove_item':
        if (n.source === 'ref') checkRef(id, n.ref, 'item', $t('Item aus Knoten'));
        else if (n.source === 'filter') {
          if (!n.filter) add(id, 'error', $t('Filter fehlt.'));
          else if (n.filter.chance_after_first != null && !(+n.filter.chance_after_first >= 0 && +n.filter.chance_after_first <= 100)) add(id, 'error', $t('Chance für weitere Stücke: 0–100 %.'));
        }
        else checkQuery(id, n.query, $t('Abfrage'));
        if (n.hero_ref) checkRef(id, n.hero_ref, 'hero', $t('Nur bei Held aus'));
        if (n.source !== 'filter' && !(n.count === 'all' || +n.count >= 1 || (typeof n.count === 'string' && EXPR.test(n.count) && /[a-z]/i.test(n.count)))) add(id, 'error', $t('Anzahl: Zahl ≥ 1, „all“ oder Formel (z. B. hero_items(45) - 2).'));
        if ((n.to === 'stock' || n.to === 'chest') && !String(n.to_id ?? '').trim()) add(id, 'error', $t('Ziel: Vorrat-ID bzw. Truhennummer fehlt.'));
        break;
      case 'set_flag': if (!n.flag?.trim()) add(id, 'error', $t('Flag-Name fehlt.')); break;
      case 'loot':
        if (!n.stock?.trim()) add(id, 'error', $t('Vorrat-ID fehlt.'));
        if (!n.items?.length && !n.dynamic) add(id, 'error', $t('Vorrat ist leer (oder „wird im Spiel gefüllt“ ankreuzen).'));
        for (const t of n.items || []) if (t.item == null || !V.itemById.has(String(t.item))) add(id, 'error', $t('Gegenstand im Vorrat fehlt oder unbekannt.'));
        break;
      case 'effect':
        if (n.target === 'ref') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        if (n.target === 'companion' && !V.companions.some(c => c.id === n.companion)) add(id, 'error', $t('Held/Gefährte fehlt.'));
        if (n.target === 'choose' && !((n.choose_max ?? 1) >= 1 && (n.choose_max ?? 1) <= 7)) add(id, 'error', $t('Höchstzahl der Helden muss zwischen 1 und 7 liegen.'));
        if (!V.R.effectStats[n.stat]) add(id, 'error', $t('Auswirkung „{0}“ gibt es im {1}-Modus nicht.', n.stat, V.R.label));
        else if (n.stat.startsWith('status')) {
          if (!n.status) add(id, 'error', $t('Zustand fehlt.'));
          else if (!has(V.statuses, n.status)) add(id, 'error', $t('Unbekannter Zustand {0}.', n.status));
          if (n.chance != null && n.chance !== '' && (typeof n.chance === 'string' ? !EXPR.test(n.chance) : !(n.chance >= 0 && n.chance <= 100))) add(id, 'error', $t('Chance: 0–100 oder Formel (z. B. 40-strength).'));
        }
        else if (n.stat === 'god_favor' && n.god !== 'birth' && n.god !== 'all' && !has(V.gods, n.god)) add(id, 'error', $t('Gott fehlt.'));
        else if (n.stat === 'engine') { if (!/^[a-z][a-z0-9_]*$/.test(n.name || '')) add(id, 'error', $t('Name der Engine-Funktion fehlt (a-z, 0-9, _).')); }
        else if (n.stat.startsWith('trait')) { if (!has(V.traits, n.trait)) add(id, 'error', $t('Kniff fehlt oder unbekannt.')); }
        else if (n.stat === 'wetness') { if (!has(V.world.wetness, n.amount)) add(id, 'error', $t('Nässestufe fehlt.')); }
        else if (n.stat === 'dialog_anger') { if (!n.dialog?.trim()) add(id, 'error', $t('Gespräch fehlt.')); }
        else if (n.stat === 'weapon_break') { if (n.amount == null || n.amount === '') add(id, 'error', $t('Änderung des Bruchzählers fehlt.')); }
        else if (n.stat === 'item_destroy') { if (!n.slot) add(id, 'error', $t('Ausrüstungsplatz fehlt.')); }
        else {
          if (n.stat === 'value') checkStat(id, n.value, $t('Wert'), { forCheck: false });
          if (!DICE.test(String(n.amount).trim())) add(id, 'error', $t('Menge muss eine Zahl oder ein Würfelausdruck sein (z. B. -1W6+2, =15).'));
        }
        break;
      case 'counter':
        if (!n.counter?.trim()) add(id, 'error', $t('Zähler-Name fehlt.'));
        if (n.min != null && n.max != null && n.min > n.max) add(id, 'error', $t('Untergrenze größer als Obergrenze.'));
        if (typeof n.value === 'string' && !EXPR.test(n.value.trim())) add(id, 'error', $t('Zähler: Zahl oder Formel.'));
        if (n.hero_ref) checkRef(id, n.hero_ref, 'hero', $t('Heldenwerte von'));
        break;
      case 'enter_building':
        if (!n.building?.trim()) add(id, 'error', $t('Gebäude fehlt.'));
        else if (V.buildingPaths?.size && !V.buildingPaths.has(n.building)) add(id, 'warn', $t('Gebäude {0} gibt es (noch) nicht.', n.building));
        break;
      case 'dialog':
        if (!n.dialog?.trim()) add(id, 'error', $t('Gespräch fehlt.'));
        else if (V.dialogIds && n.dialog !== '?' && !V.dialogIds.has(n.dialog)) add(id, 'error', $t('Gespräch {0} gibt es nicht.', n.dialog));
        break;
      case 'media':
        if (!['fade_out', 'fade_in', 'hero_bar', 'field_animation', 'view_spin'].includes(n.kind) && !n.file?.trim()) add(id, 'error', $t('Datei fehlt.'));
        else if (n.kind === 'cutscene' && !CUTSCENES[n.file]) add(id, 'error', $t('Zwischensequenz {0} gibt es nicht.', n.file));
        else if (n.kind === 'animation' && V.mode === 'dsa' && !/\.(ACE|BOB)$/i.test(n.file)) add(id, 'warn', $t('Animation: Godot spielt nur .ACE (im Textfenster) und .BOB (Gebäudebild).'));
        break;
      case 'wait': if (!(n.seconds > 0)) add(id, 'error', $t('Wartezeit muss größer als 0 sein.')); break;
      case 'input_text': if (!n.answers?.length) add(id, 'error', $t('Keine richtige Antwort angegeben.')); break;
      case 'input_number':
        if (!n.counter?.trim()) add(id, 'error', $t('Zähler fehlt.'));
        for (const k of ['min', 'max']) if (n[k] != null && n[k] !== '' && !EXPR.test(String(n[k]))) add(id, 'error', $t('Bereich ({0}): Zahl oder Formel.', k));
        if (!n.text?.trim() && !refList(n.text_ref).length) add(id, 'warn', $t('Keine Frage angegeben.'));
        break;
      case 'split_group':
        if (n.who === 'ref') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        if (n.move && !([n.x, n.y].every(v => v >= 0 || (typeof v === 'string' && EXPR.test(v.trim()))))) add(id, 'error', $t('Zielfeld fehlt (Zahl oder Formel wie party_x).'));
        break;
      case 'join_groups':
        if (n.field && !(n.x >= 0 && n.y >= 0)) add(id, 'error', $t('Feld fehlt.'));
        break;
      case 'map_change': {
        const range = v => /^\s*\d+(\s*-\s*\d+)?\s*$/.test(String(v ?? ''));
        if (n.at !== 'trigger' && !(range(n.x) && range(n.y))) add(id, 'error', $t('Feld: Zahl oder Bereich wie 9-12.'));
        if (n.change === 'toggle' && !/^\s*(0x[0-9a-f]+|\d+)\s*\/\s*(0x[0-9a-f]+|\d+)\s*$/i.test(n.value || '')) add(id, 'error', $t('Wechseln: zwei Kacheln wie 0x36/0x37.'));
        break;
      }
      case 'move_groups':
        if (!/^\s*\d+(-\d+)?\s*,\s*\d+(-\d+)?\s*(;\s*\d+(-\d+)?\s*,\s*\d+(-\d+)?\s*)*$/.test(n.from || '')) add(id, 'error', $t('Von Feldern: „x,y“, Bereiche „x,y1-y2“, getrennt mit „;“.'));
        break;
      case 'travel_to':
        if (n.who === 'ref') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        if (!n.special && !([n.x, n.y].every(v => v >= 0 || (typeof v === 'string' && v.trim() && EXPR.test(v))))) add(id, 'error', $t('Feld fehlt (Zahl oder Formel).'));
        break;
      case 'combat':
        if (!n.enemies?.trim()) add(id, 'error', $t('Gegnergruppe fehlt.'));
        else if (String(n.enemies) === '171' && V.mode === 'dsa' && !n.groups?.length) add(id, 'error', $t('Dynamischer Kampf ohne Gegnergruppe.'));
        else if (String(n.enemies) === '171' && (n.groups?.length || 0) > 5) add(id, 'warn', $t('Mehr als 5 Gegnergruppen: das Original kennt höchstens 5.'));
        else if (V.fightNumbers?.size && !V.fightNumbers.has(String(n.enemies)) && String(n.enemies) !== '171')
          add(id, 'warn', $t('Kampf {0}: keine Kampfszene in Godot (godot/combat/fights/).', n.enemies));
        if (n.enemy_count && !EXPR.test(n.enemy_count)) add(id, 'error', $t('Gegnerzahl: ungültige Formel.'));
        for (const g of n.groups || []) if (g.chance != null && !(g.chance >= 1 && g.chance <= 100)) add(id, 'error', $t('Gegnergruppe: Chance 1–100 %.'));
        if (n.solo_ref) checkRef(id, n.solo_ref, 'hero', $t('Nur dieser Held'));
        for (const g of n.groups || []) if (!(Number.isInteger(g.monster) && (g.count >= 1 || (typeof g.count === 'string' && EXPR.test(g.count))))) add(id, 'error', $t('Gegnergruppe: Monster-Nr. und Anzahl (≥ 1 oder Formel) angeben.'));
        break;
      case 'shop': if (!n.shop?.trim()) add(id, 'error', $t('Sortiment fehlt.')); break;
      case 'party':
        if (n.action === 'hero_leave') checkRef(id, n.ref, 'hero', $t('Held aus Knoten'));
        else if (n.action === 'hero_away') { checkRef(id, n.ref, 'hero', $t('Held aus Knoten')); if (!n.key?.trim()) add(id, 'error', $t('Kennung fehlt (für die Rückkehr und {away:Kennung}).')); }
        else if (n.action === 'hero_return') { /* leere Kennung = alle */ }
        else if (n.action === 'mark') { if (!n.key?.trim()) add(id, 'error', $t('Merkmal fehlt.')); }
        else if (!n.npc?.trim()) add(id, 'error', $t('NPC fehlt.'));
        else if (n.npc === 'any' && n.action !== 'leave') add(id, 'error', $t('„der Begleiter, wer es auch ist“ gibt es nur beim Verlassen.'));
        else if (n.npc !== 'any' && V.companions.length && !has(V.companions, n.npc)) add(id, 'error', $t('Unbekannter NPC {0}.', n.npc));
        break;
      case 'identify_item': if (n.mode === 'ref') checkRef(id, n.ref, 'item', $t('Gegenstand aus Knoten')); else if (n.mode === 'hero') checkRef(id, n.ref, 'hero', $t('Held aus Knoten')); break;
      case 'godot_scene': if (!/^res:\/\/.+\.tscn$/.test(n.scene || '')) add(id, 'error', $t('Godot-Szene: Pfad res://….tscn fehlt (eine andere Datei kann zum Absturz führen).')); break;
      case 'jump':
        if (!n.event) add(id, 'error', $t('Kein Zielereignis gewählt.'));
        else if (n.file) { if (!/^[a-z0-9_]+\.(evt|devt)$/.test(n.file)) add(id, 'error', $t('Andere Datei: Dateiname mit Endung .evt/.devt.')); }
        else if (!file.events.some(e => e.id === n.event)) add(id, 'error', $t('Zielereignis {0} gibt es in dieser Datei nicht.', n.event));
        else if (n.event === ev.id) add(id, 'warn', $t('Sprung auf das eigene Ereignis (Schleife).'));
        break;
    }
  }
  return issues;
}
