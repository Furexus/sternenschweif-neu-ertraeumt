// Übersicht über Ereignisse: Verteilung (Biom, Ort, Wetter …), Proben je Wert, Erwähnungen der Gefährten.
import { $t } from './i18n.js';
import { api } from './common.js';
import { el, btn, selectEl } from './ui.js';
import { CATEGORIES, normalizeRequires } from './schema.js';

const $ = s => document.querySelector(s);
const O = { open: false, scope: 'file', onlyUsed: false, cache: null };
let E; // Schnittstelle zu app.js: state(), selectEvent(fileName, id)

export function initOverview(eventsApi) {
  E = eventsApi;
  $('#btn-overview').onclick = () => toggle(!O.open);
}

function toggle(open) {
  O.open = open;
  $('#btn-overview').classList.toggle('active', open);
  $('#ev-overview').classList.toggle('hidden', !open);
  $('#viewport').classList.toggle('hidden', open);
  $('#inspector').classList.toggle('hidden', open);
  if (open) { O.cache = null; render(); }
}

async function collect() {
  const { file, fileName } = E.state();
  if (O.scope === 'file') return file ? [{ name: fileName || $t('(neu)'), data: file }] : [];
  if (!O.cache) {
    const names = await api('GET', '/api/files?kind=' + E.state().V.R.ext);
    O.cache = [];
    for (const n of names) {
      if (n === fileName) continue;
      try { O.cache.push({ name: n, data: await api('GET', '/api/file?name=' + n) }); } catch { /* übergehen */ }
    }
  }
  return [...(file ? [{ name: fileName || $t('(neu)'), data: file }] : []), ...O.cache];
}

// ------------------------------------------------------------ Auswertung
function analyse(files, V) {
  const events = [];
  for (const f of files) for (const ev of f.data.events) events.push({ file: f.name, category: f.data.category, ev });
  const A = { events, biome: {}, location: {}, weather: {}, temperature: {}, season: {}, time_of_day: {}, landscape: {}, month: {}, repeat: {}, category: {},
              stats: {}, companions: {}, heroRefs: 0, textNodes: 0 };
  const hit = (map, key, ref) => { (map[key] = map[key] || { n: 0, refs: new Set(), chance: 0 }).n++; map[key].refs.add(ref); return map[key]; };
  const statHit = (stat, col, ref) => {
    if (!stat) return;
    const k = `${stat.kind}|${stat.id}`;
    const s = A.stats[k] = A.stats[k] || { kind: stat.kind, id: stat.id, hidden: 0, check: 0, cond: 0, refs: new Set() };
    s[col]++; s.refs.add(ref);
  };
  const compHit = (id, col, ref) => {
    const c = A.companions[id] = A.companions[id] || { text: 0, cond: 0, party: 0, refs: new Set() };
    c[col]++; c.refs.add(ref);
  };
  const condUse = (c, ref) => {
    if (!c) return;
    if (['time_of_day', 'weather', 'temperature', 'season', 'landscape'].includes(c.kind)) for (const v of c.values || []) hit(A[c.kind], v, ref).cond = true;
    if (c.kind === 'stat') statHit(c.stat, 'cond', ref);
    if (c.kind === 'companion') compHit(c.companion, 'cond', ref);
  };
  for (const { file, category, ev } of events) {
    const ref = `${file}|${ev.id}`;
    hit(A.category, category, ref);
    const st = ev.nodes.start || {};
    hit(A.repeat, st.repeat || 'once', ref);
    const chance = st.trigger?.chance ?? 0;
    if (category === 'overland_random' && V.mode === 'mireth') {
      const allowed = (list, not, all) => all.filter(x => (!list?.length || list.includes(x)) && !(not || []).includes(x));
      for (const b of allowed(st.biome, st.biome_not, V.world.biome.map(x => x.id))) hit(A.biome, b, ref).chance += +chance || 0;
      hit(A.location, st.location || 'any', ref);
      for (const w of allowed(st.weather, [], V.world.weather.map(x => x.id))) hit(A.weather, w, ref);
      for (const t of allowed(st.temperature, [], V.world.temperature.map(x => x.id))) hit(A.temperature, t, ref);
    }
    if (st.trigger?.hidden_check) statHit(st.trigger.hidden_check.check, 'hidden', ref);
    for (const n of Object.values(ev.nodes)) {
      if (n.type === 'hidden_check') { statHit(n.check, 'hidden', ref); if (n.select_by) statHit(n.select_by, 'cond', ref); }
      if (n.type === 'check') statHit(n.check, 'check', ref);
      if (n.type === 'if') (n.conditions || []).forEach(c => condUse(c, ref));
      if (n.type === 'switch') for (const v of V.world[n.dimension] || []) hit(A[n.dimension] || {}, v.id, ref);
      if (n.type === 'mc') (n.options || []).forEach(o => (normalizeRequires(o.requires)?.conditions || []).forEach(c => condUse(c, ref)));
      if (n.type === 'party' && n.npc) compHit(n.npc, 'party', ref);
      const texts = [n.text, ...(n.options || []).map(o => o.text)].filter(Boolean);
      if (n.type === 'text') A.textNodes++;
      for (const t of texts) {
        for (const m of t.matchAll(/\{companion:([a-z0-9_]+)(?::[a-zäöü]+)?\}/g)) compHit(m[1], 'text', ref);
        A.heroRefs += (t.match(/\{hero(es)?:[a-z0-9_.]+(:[a-zäöü]+)?\}/g) || []).length;
      }
    }
  }
  return A;
}

// ------------------------------------------------------------ Darstellung
async function render() {
  const box = $('#ev-overview');
  const { V } = E.state();
  box.replaceChildren(el('p', { class: 'dim' }, $t('Werte werden gesammelt …')));
  const files = await collect();
  const A = analyse(files, V);
  const refsTitle = refs => [...refs].map(r => r.split('|')[1]).join(', ');
  const jump = refs => {
    const first = [...refs][0];
    if (!first) return;
    const [f, id] = first.split('|');
    E.selectEvent(f, id).then(() => toggle(false));
  };

  const head = el('div', { class: 'ov-head' },
    el('b', {}, $t('Übersicht')),
    selectEl([['file', $t('diese Datei')], ['all', $t('alle Ereignisdateien')]], O.scope, v => { O.scope = v; render(); }),
    el('span', { class: 'dim' }, $t('{0} Ereignisse in {1} Datei(en) · {2} Textknoten', A.events.length, files.length, A.textNodes)),
    btn($t('schließen'), () => toggle(false), 'small'));

  // Balkentabelle: Werte mit Anzahl (und optional summierter Chance)
  const bars = (title, map, list, { chance = false, note = '' } = {}) => {
    const max = Math.max(1, ...list.map(x => map[x.id]?.n || 0));
    return el('div', { class: 'ov-card' }, el('h4', {}, title), note ? el('div', { class: 'hint' }, note) : '',
      el('table', { class: 'ov-bars' }, ...list.map(x => {
        const h = map[x.id];
        const n = h?.n || 0;
        const tr = el('tr', { class: n ? '' : 'zero', title: h ? refsTitle(h.refs) : '' },
          el('td', {}, x.name), el('td', { class: 'num' }, n),
          el('td', { class: 'barcell' }, el('i', { style: `width:${100 * n / max}%` })),
          chance ? el('td', { class: 'num dim' }, h ? `Σ ${h.chance} %` : '') : '');
        if (h) tr.addEventListener('click', () => jump(h.refs));
        return tr;
      })));
  };
  const named = obj => Object.entries(obj).map(([id, name]) => ({ id, name }));

  const dist = el('div', { class: 'ov-grid' },
    bars($t('Kategorie'), A.category, named(CATEGORIES)),
    bars($t('Wiederholung'), A.repeat, [{ id: 'once', name: $t('einmalig') }, { id: 'always', name: $t('beliebig oft') }]),
    V.world.biome ? bars($t('Biom (Überland)'), A.biome, V.world.biome, { chance: true, note: $t('Ereignisse, die dort auslösen können; Σ = Summe der Auslösechancen.') }) : null,
    V.mode === 'mireth' ? bars($t('Ort (Überland)'), A.location, [{ id: 'any', name: $t('Strecke + Gabelung') }, { id: 'route', name: $t('nur Strecke') }, { id: 'junction', name: $t('nur Weggabelung') }]) : null,
    bars($t('Wetter'), A.weather, V.world.weather, { note: $t('Startbedingung (Überland) und Abfragen in Bedingungen/Verzweigungen.') }),
    V.world.temperature ? bars($t('Temperatur'), A.temperature, V.world.temperature, { note: $t('Startbedingung (Überland) und Abfragen.') }) : null,
    V.world.landscape ? bars($t('Landschaft (Abfragen)'), A.landscape, V.world.landscape) : null,
    bars($t('Tageszeit (Abfragen)'), A.time_of_day, V.world.time_of_day),
    bars($t('Jahreszeit (Abfragen)'), A.season, V.world.season));

  // Proben & Voraussetzungen
  const statTable = el('div', { class: $t('ov-card wide') }, el('h4', {}, $t('Proben & Voraussetzungen')),
    el('label', { class: 'check' }, (() => { const c = el('input', { type: 'checkbox' }); c.checked = O.onlyUsed; c.onchange = () => { O.onlyUsed = c.checked; render(); }; return c; })(), $t(' nur benutzte Werte')),
    el('div', { class: 'hint' }, $t('verdeckt = verdeckte Probe (auch Auslöser) · Probe = Spieler wählt · Bedingung = Wert-Abfrage in Bedingungen, Antwort-Voraussetzungen und „Auswahl nach“. Zeile anklicken springt zum ersten Ereignis.')));
  for (const [kind, label] of Object.entries(V.R.statKinds).filter(([k]) => V.lists[k] && k !== 'ocean_against')) {
    const list = V.lists[kind].map(x => ({ x, s: A.stats[`${kind}|${x.id}`] }))
      .map(({ x, s }) => ({ x, s, total: s ? s.hidden + s.check + s.cond : 0 }))
      .filter(r => !O.onlyUsed || r.total)
      .sort((a, b) => b.total - a.total || a.x.name.localeCompare(b.x.name));
    const used = list.filter(r => r.total).length;
    const tbl = el('table', { class: 'ov-stats' },
      el('tr', {}, el('th', {}, `${label} (${used}/${V.lists[kind].length} benutzt)`), el('th', {}, $t('verdeckt')), el('th', {}, $t('Probe')), el('th', {}, $t('Bedingung')), el('th', {}, $t('gesamt'))));
    for (const { x, s, total } of list) {
      const tr = el('tr', { class: total ? '' : 'zero', title: s ? refsTitle(s.refs) : $t('nirgends verwendet') },
        el('td', {}, x.name), el('td', { class: 'num' }, s?.hidden || ''), el('td', { class: 'num' }, s?.check || ''),
        el('td', { class: 'num' }, s?.cond || ''), el('td', { class: 'num' }, total || '–'));
      if (s) tr.addEventListener('click', () => jump(s.refs));
      tbl.append(tr);
    }
    statTable.append(el('details', { open: kind !== 'spell' }, el('summary', {}, $t('{0}: {1} von {2} benutzt', label, used, V.lists[kind].length)), tbl));
  }

  // Gefährten
  const comp = el('table', { class: 'ov-stats' },
    el('tr', {}, el('th', {}, $t('Gefährte')), el('th', {}, $t('im Text')), el('th', {}, $t('als Bedingung')), el('th', {}, $t('Gruppe (NPC)')), el('th', {}, $t('gesamt'))));
  for (const c of V.companions) {
    const h = A.companions[c.id];
    const total = h ? h.text + h.cond + h.party : 0;
    const tr = el('tr', { class: total ? '' : 'zero', title: h ? refsTitle(h.refs) : '' },
      el('td', {}, c.name), el('td', { class: 'num' }, h?.text || ''), el('td', { class: 'num' }, h?.cond || ''),
      el('td', { class: 'num' }, h?.party || ''), el('td', { class: 'num' }, total || '–'));
    if (h) tr.addEventListener('click', () => jump(h.refs));
    comp.append(tr);
  }
  const heroes = el('div', { class: 'ov-card' }, el('h4', {}, $t('Helden in Ereignissen')), comp,
    el('p', { class: 'dim' }, $t('Zusätzlich {0} Erwähnungen eines würfelnden/betroffenen Helden über {hero:…}.', A.heroRefs)));

  box.replaceChildren(head, el('h3', {}, $t('Verteilung')), dist, el('div', { class: 'ov-grid' }, statTable, heroes));
}
