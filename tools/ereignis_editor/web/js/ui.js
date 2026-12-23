import { $t } from './i18n.js';
// Kleine DOM-Helfer und deutsche Anzeigenamen für die Weggabelungs-Arbeitsbereiche.

export function el(tag, attrs = {}, ...kids) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === 'class') e.className = v;
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v !== undefined && v !== null && v !== false) e.setAttribute(k, v === true ? '' : v);
  }
  for (const k of kids.flat()) if (k != null && k !== false) e.append(k.nodeType ? k : document.createTextNode(k));
  return e;
}
export const row = (label, ...inputs) => el('label', { class: 'row' }, el('span', { class: 'lbl' }, label), ...inputs);
export const hint = t => el('div', { class: 'hint' }, t);
export const btn = (label, onclick, cls = '', title) => el('button', { type: 'button', class: cls, onclick, title }, label);
export function options(select, entries, value) {
  for (const [v, l] of entries) {
    const o = el('option', { value: v }, l);
    if (String(v) === String(value ?? '')) o.selected = true;
    select.append(o);
  }
  return select;
}
export function selectEl(entries, value, onChange) {
  const s = options(el('select'), entries, value);
  s.addEventListener('change', () => onChange(s.value));
  return s;
}

// Fügt Text an der Cursorposition eines Textfelds ein (oder umschließt die Auswahl).
export function insertAt(ta, before, after = '') {
  const s = ta.selectionStart ?? ta.value.length, e = ta.selectionEnd ?? s;
  const sel = ta.value.slice(s, e);
  ta.focus();
  ta.setRangeText(before + sel + after, s, e, after ? 'select' : 'end');
  ta.dispatchEvent(new Event('input'));
}

export const DIM_LABEL = {
  season: $t('Jahreszeit'), time_of_day: $t('Tageszeit'), weather: $t('Wetter'), temperature: $t('Temperatur'), wind: $t('Wind'), snow_cover: $t('Schneedecke'),
  biome: $t('Biom'), biome_group: $t('Biomgruppe'), climate: $t('Klima'), fringe: $t('Saum'), topology: $t('Topologie'),
  way_class: $t('Wegbelag'), way_type: $t('Wegart'), material: $t('Material'), condition: $t('Zustand'), arms: $t('Arme'),
  legibility: $t('Lesbarkeit'), companion: $t('Gefährte'),
};

const VALUE_LABEL = {
  season: { spring: $t('Frühling'), summer: $t('Sommer'), autumn: $t('Herbst'), winter: $t('Winter') },
  time_of_day: { night: $t('Nacht'), morning: $t('Morgen'), noon: $t('Mittag'), afternoon: $t('Nachmittag'), evening: $t('Abend') },
  weather: { sun: $t('Sonne/klar'), overcast: $t('bewölkt'), rain: $t('Regen'), sleet: $t('Schneeregen'), snow: $t('Schnee'), fog: $t('Nebel') },
  wind: { calm: 'still', light: $t('leicht'), strong: $t('stark') },
  temperature: { scorching: $t('extreme Hitze'), hot: $t('heiß'), mild: $t('angenehm'), cool: $t('etwas kühl'), cold: $t('kalt'), freezing: $t('winterlich') },
  snow_cover: { yes: $t('Schnee liegt'), no: $t('kein Schnee') },
  biome_group: { wooded: $t('bewaldet'), open: $t('offen'), mountain: $t('Gebirge'), desert: $t('Wüste'), wet: $t('nass'), cold: $t('kalt') },
  climate: { temperate: $t('gemäßigt'), steppe: $t('Steppe'), mountain: $t('Gebirge'), desert: $t('Wüste'), ice: $t('Eis') },
  fringe: { none: $t('keiner'), mycelium: 'Myzelum', bone_forest: 'Knochenwald', still_fields: $t('Stille Felder'), breathing_mountains: $t('Atmende Berge') },
  topology: { waypoint: $t('Wegpunkt'), bend: $t('Biegung'), branch: $t('Abzweig'), fork: $t('Gabel'), t_junction: $t('T-Kreuzung'), crossroads: $t('Kreuzung'), fan: $t('Fächer') },
  way_class: { earth: $t('Erde'), paving: $t('Pflaster'), sand: $t('Sand'), snow_ice: $t('Schnee/Eis'), wood: $t('Bohlen'), rock: $t('Fels') },
  material: { wood: $t('Holz'), stone: $t('Stein'), metal: $t('Metall'), cloth: $t('Stofffetzen'), bone_wood: 'Knochenholz', tree: $t('Baumrinde'), cairn: $t('Steinmann') },
  condition: { new: $t('neu'), weathered: $t('verwittert'), damaged: $t('beschädigt'), fallen: $t('umgestürzt') },
  arms: { one: $t('ein Arm'), many: $t('mehrere Arme') },
  legibility: { legible: $t('lesbar'), fragment: $t('Bruchstück'), illegible: $t('unlesbar'), foreign: $t('fremde Schrift'), symbol: $t('Zeichen') },
};

export const COVERS_LABEL = { sky: $t('Himmel'), precipitation: $t('Niederschlag'), wind: $t('Wind'), smell: $t('Geruch'), sound: $t('Geräusch'), landscape: $t('Landschaft'), fringe: $t('Saum'), heat: $t('Hitze'), temperature: $t('Temperatur') };
export const REL_LABEL = { straight: $t('geradeaus'), half_left: $t('halb links'), left: $t('links'), sharp_left: $t('scharf links'), half_right: $t('halb rechts'), right: $t('rechts'), sharp_right: $t('scharf rechts') };
export const ABS_LABEL = { n: 'N', ne: 'NO', e: 'O', se: 'SO', s: 'S', sw: 'SW', w: 'W', nw: 'NW' };
export const POOL_ORDER = ['sky', 'temperature', 'senses', 'wind', 'fringe', 'frame', 'way_state', 'companion_remark', 'sign_weather', 'sign_arm', 'sign_night'];

// Dynamische Namen (Biome, Gefährten, Wegarten) setzt der Store beim Laden.
export const dynamicLabels = { biome: {}, companion: {}, way_type: {} };

export function valueLabel(dim, v) {
  return (VALUE_LABEL[dim] || dynamicLabels[dim] || {})[v] ?? v;
}
