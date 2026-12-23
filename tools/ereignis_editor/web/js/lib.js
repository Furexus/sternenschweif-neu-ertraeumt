// Feste Elemente einer Kreuzung: Landschaftselemente (scenery) und Schild-Aussehen (sign_looks).
// Jedes Element hat Varianten; welche greift, hängt nur von Tageszeit, Wetter usw. ab – nicht vom Zufall.
import { $t } from './i18n.js';
import { el, row, hint, btn, selectEl, DIM_LABEL, valueLabel } from './ui.js';
import { store } from './store.js';
import * as core from './textcore.js';

export const LIB = {
  scenery: { title: $t('Landschaftselemente'), one: $t('Landschaftselement'), add: $t('+ Element'), prefix: 'scenery' },
  sign_looks: { title: $t('Schild-Aussehen'), one: $t('Schild-Aussehen'), add: $t('+ Aussehen'), prefix: 'sign_look' },
};

export const L = {
  sel: { scenery: null, sign_looks: null },
  variant: null,
  probe: { weather: 'sun', temperature: 'mild', snow_cover: 'no', wind: 'calm', arms: 'many', condition: 'weathered' },
};

const lib = kind => store.texts[kind] || (store.texts[kind] = {});
export const current = kind => lib(kind)[L.sel[kind]] || null;

function entryIssues(kind, e) {
  const out = [];
  if (!e.variants.length) out.push($t('keine Varianten'));
  else if (!e.variants.some(v => !Object.keys(v.when || {}).length)) out.push($t('keine Standardvariante'));
  if (kind === 'scenery' && !e.variants.some(v => v.when?.time_of_day?.includes('night'))) out.push($t('keine Nachtvariante'));
  return out;
}

export function usedBy(kind, id) {
  const js = [...(store.junctionFile?.junctions || []), ...store.otherJunctions.map(o => o.junction)];
  return js.filter(j => kind === 'scenery' ? (j.scenery || []).includes(id) : j.sign?.look === id);
}

// ------------------------------------------------------------ Liste links
export function libLeft(box, kind, api) {
  const entries = Object.entries(lib(kind)).sort((a, b) => (a[1].name || a[0]).localeCompare(b[1].name || b[0]));
  if (!L.sel[kind] || !lib(kind)[L.sel[kind]]) L.sel[kind] = entries[0]?.[0] || null;
  for (const [id, e] of entries) {
    const iss = entryIssues(kind, e);
    const sub = kind === 'scenery' ? (e.biomes || []).map(b => valueLabel('biome', b)).join(', ') : valueLabel('material', e.material);
    box.append(el('div', { class: 'pool' + (id === L.sel[kind] ? ' sel' : ''), onclick: () => { L.sel[kind] = id; L.variant = null; api.render(); } },
      el('div', { class: 'pool-head' }, el('b', {}, e.name || id), el('code', {}, id)),
      el('div', { class: 'pool-foot' }, $t('{0} Var. · {1}', e.variants.length, sub || '—'), iss.length ? el('span', { class: 'gap', title: iss.join(', ') }, '⚠ ' + iss[0]) : '')));
  }
  box.append(btn(LIB[kind].add, () => api.newEntry(kind), 'small'));
}

// ------------------------------------------------------------ Mitte: welche Variante greift + Varianten
export function libCenter(top, cards, kind, api) {
  const e = current(kind);
  if (!e) { top.append(el('p', { class: 'dim' }, $t('Kein {0} gewählt.', LIB[kind].one))); return; }
  const id = L.sel[kind];
  const dims = store.texts.config.dimensions;
  const probeDims = kind === 'scenery' ? ['weather', 'temperature', 'wind', 'snow_cover'] : ['weather', 'temperature', 'wind', 'snow_cover', 'arms', 'condition'];
  const allD = core.allDims(store.texts.config);
  const probe = el('div', { class: 'probe' }, el('b', {}, $t('Welche Variante greift?')),
    ...probeDims.map(d => el('label', { class: 'pv-field' }, el('span', {}, DIM_LABEL[d]),
      selectEl(allD[d].map(v => [v, valueLabel(d, v)]), L.probe[d], v => { L.probe[d] = v; api.renderCenter(); }))));
  const table = el('table', { class: 'matrix' });
  table.append(el('tr', {}, el('th', {}, $t('Tageszeit \\ Jahreszeit')), ...dims.season.map(s => el('th', {}, valueLabel('season', s)))));
  for (const tod of dims.time_of_day) {
    const tr = el('tr', {}, el('th', {}, valueLabel('time_of_day', tod)));
    for (const s of dims.season) {
      const biome = e.biomes?.[0] || 'forest';
      const ctx = core.derived(store.texts.config, { ...L.probe, time_of_day: tod, season: s, biome, material: e.material });
      const ok = e.variants.map((v, i) => [v, i]).filter(([v]) => core.matches(v, ctx));
      const n = v => Object.keys(v.when || {}).length;
      const best = ok.length ? Math.max(...ok.map(([v]) => n(v))) : 0;
      const tied = ok.filter(([v]) => n(v) === best).map(([, i]) => i);
      const td = el('td', { class: tied.length ? $t('v-cell v{0}', tied[0] % 8) : 'c-empty', title: tied.length > 1 ? $t('Gleichstand – je Kreuzung fest, aber verschieden') : '' },
        tied.length ? tied.map(i => 'V' + (i + 1)).join('·') : '—');
      if (tied.length) td.addEventListener('click', () => { L.variant = tied[0]; api.renderCenter(); api.renderInspector(); });
      tr.append(td);
    }
    table.append(tr);
  }
  top.append(probe, table,
    hint($t('„—“ = für diesen Fall gibt es keinen Satz. Mehrere Nummern = Gleichstand; dann legt die Kreuzung fest, welche gilt (bleibt dort immer gleich).')),
    btn($t('+ Variante'), () => { api.snap(); e.variants.push({ text: '' }); L.variant = e.variants.length - 1; api.changed(true); }, 'primary small'));

  const cdims = core.LIB_DIMS[kind];
  e.variants.forEach((v, i) => {
    const ta = el('textarea', { rows: 3 });
    ta.value = v.text;
    ta.addEventListener('focus', () => { api.snap(); L.variant = i; });
    ta.addEventListener('input', () => { v.text = ta.value; api.changed(false); });
    const move = d => { api.snap(); const j = i + d; [e.variants[i], e.variants[j]] = [e.variants[j], e.variants[i]]; L.variant = j; api.changed(true); };
    const card = el('div', { class: 'card open' + (i === L.variant ? ' sel' : '') + $t(' vbar v{0}', i % 8) },
      el('div', { class: 'card-head' }, el('b', {}, $t('Variante {0}', i + 1)), el('code', {}, `${LIB[kind].prefix}.${id}.${String(i + 1).padStart(2, '0')}`),
        el('span', {}, i > 0 ? btn('▲', () => move(-1), 'mini') : '', i < e.variants.length - 1 ? btn('▼', () => move(1), 'mini') : '',
          btn('✕', () => { api.snap(); e.variants.splice(i, 1); L.variant = null; api.changed(true); }, 'mini'))),
      ta, kind === 'sign_looks' ? hint($t('Platzhalter {count} = Zahlwort der Arme („zwei“).')) : '',
      api.conditionChips(v, cdims));
    cards.append(card);
  });
  cards.querySelector('.card.sel')?.scrollIntoView({ block: 'nearest' });
}

// ------------------------------------------------------------ Eigenschaften rechts
export function libInspector(box, kind, api) {
  const e = current(kind);
  if (!e) return;
  const id = L.sel[kind];
  const inp = (key, rows = 0) => {
    const x = rows ? el('textarea', { rows }) : el('input', { type: 'text' });
    x.value = e[key] || '';
    x.addEventListener('focus', api.snap);
    x.addEventListener('input', () => { e[key] = x.value; api.changed(false); });
    return x;
  };
  box.append(el('h3', {}, LIB[kind].one), row('ID', el('code', {}, id)), row($t('Name'), inp('name')));
  if (kind === 'scenery') {
    const chips = el('div', { class: 'chips' });
    for (const b of store.texts.config.dimensions.biome) {
      const on = e.biomes?.includes(b);
      chips.append(el('button', { type: 'button', class: 'cchip ' + (on ? 'when' : ''), onclick: () => {
        api.snap(); e.biomes = on ? e.biomes.filter(x => x !== b) : [...(e.biomes || []), b]; api.changed(true);
      } }, valueLabel('biome', b)));
    }
    box.append(el('div', { class: 'lbl2' }, $t('Passt in diese Biome (Vorschlagsliste im Kreuzungs-Editor)')), chips);
  } else {
    box.append(row($t('Material'), selectEl(store.texts.config.local_dimensions.material.map(m => [m, valueLabel('material', m)]), e.material,
      v => { api.snap(); e.material = v; api.changed(true); })));
  }
  box.append(el('div', { class: 'lbl2' }, $t('Notizen')), inp('notes', 3));
  const users = usedBy(kind, id);
  box.append(el('h4', {}, $t('Verwendet an')), users.length ? el('div', {}, ...users.map(j => el('div', { class: 'dim' }, `${j.name} (${j.id})`))) : el('p', { class: 'dim' }, $t('noch keiner Kreuzung')));
  const iss = entryIssues(kind, e);
  if (iss.length) box.append(el('div', { class: 'issues' }, ...iss.map(m => el('div', { class: 'warn' }, m))));
  box.append(hint(kind === 'scenery'
    ? $t('Regel: eine Standardvariante ohne Bedingung und eine Nachtvariante. Tagesbilder mit „nicht Nacht“ markieren, sonst konkurrieren sie nachts mit der Nachtvariante.')
    : $t('Das Aussehen ist fest; Wetter auf dem Schild (Regen, Schnee) kommt zusätzlich aus dem Pool „Schild: Wetter & Licht“.')),
  btn($t('{0} löschen', LIB[kind].one), () => api.deleteEntry(kind, id, users.length), 'small danger'));
}
