import { $t } from './i18n.js';
// Logik der Weggabelungs-Texte im Browser: Bedingungen, Abdeckung, Prüfung, Geometrie.
// Maßgeblich bleibt tools/weggabelungen/gabelung.py; hier nur, was der Editor sofort braucht.

export const WAY_FIELDS = ['indef', 'def', 'acc', 'dat', 'short', 'short_acc', 'short_dat', 'pron', 'rel', 'dir', 'dest'];
export const WAY_FIELD_LABEL = {
  indef: $t('ein …'), def: $t('der …'), acc: $t('den …'), dat: $t('dem …'), short: $t('der Weg'), short_acc: $t('den Weg'), short_dat: $t('dem Weg'),
  pron: 'er/sie/es', rel: $t('der/die/das (Relativ)'), dir: $t('Richtung'), dest: $t('Ziel'),
};
export const TOPOLOGY_KEYS = {
  waypoint: ['I', 'W'], bend: ['I', 'W'], branch: ['I', 'S', 'B'], fork: ['I', 'L', 'R'],
  t_junction: ['I', 'L', 'R'], crossroads: ['I', 'L', 'S', 'R'], fan: ['I', 'L', 'M', 'R'],
};
export const KEY_LABEL = { I: $t('Ankunft'), W: $t('Weg'), S: $t('geradeaus'), B: $t('Abzweig'), L: $t('links'), M: $t('Mitte'), R: $t('rechts') };
export const GLOBAL_DIMS = ['season', 'time_of_day', 'weather', 'temperature', 'wind', 'snow_cover', 'biome', 'biome_group', 'climate', 'fringe'];
export const POOL_LOCAL_DIMS = {
  frame: ['topology'], way_state: ['way_class', 'way_type'], companion_remark: ['companion', 'topology', 'way_class'],
  sign_weather: ['material', 'condition', 'arms'],
  sign_arm: ['material', 'legibility'], sign_night: ['material'],
};
export const ATMOSPHERE_POOLS = ['sky', 'temperature', 'senses', 'wind', 'fringe'];
// Bedingungsachsen der festen Elemente (Landschaft, Schild-Aussehen)
export const LIB_DIMS = { scenery: ['season', 'time_of_day', 'weather', 'temperature', 'wind', 'snow_cover'], sign_looks: ['season', 'time_of_day', 'weather', 'temperature', 'wind', 'snow_cover', 'arms', 'condition'] };

const PLACEHOLDER = /\{([^{}~][^{}]*)\}/g;

// ------------------------------------------------------------ Bedingungen
const hit = (ctxVal, allowed) => Array.isArray(ctxVal) ? ctxVal.some(v => allowed.includes(v)) : allowed.includes(ctxVal);

export function matches(f, ctx) {
  for (const [d, a] of Object.entries(f.when || {})) if (!hit(ctx[d], a)) return false;
  for (const [d, a] of Object.entries(f.unless || {})) if (hit(ctx[d], a)) return false;
  return true;
}

// Teilabgleich für die Abdeckung: nur die Achsen der Kombination zählen
export function partialMatch(f, combo) {
  for (const [d, v] of Object.entries(combo)) {
    if (f.when?.[d] && !f.when[d].includes(v)) return false;
    if (f.unless?.[d] && f.unless[d].includes(v)) return false;
  }
  return true;
}

export function derived(config, combo) {
  const c = { ...combo };
  if (c.biome && config.biomes[c.biome]) {
    c.biome_group ??= config.biomes[c.biome].group;
    c.climate ??= config.biomes[c.biome].climate;
  }
  return c;
}

export function allDims(config) { return { ...config.dimensions, ...config.local_dimensions }; }

// Abdeckungsraster eines Pools: je Spezifikation Zeilen × Spalten mit Zählern
export function coverage(texts, pool) {
  const cfg = texts.config.pools[pool];
  const dims = allDims(texts.config);
  const list = texts.pools[pool] || [];
  return (cfg?.coverage || []).map(spec => {
    const axes = Object.keys(spec).map(d => ({ dim: d, values: spec[d] === '*' ? dims[d] : spec[d] }));
    const rows = axes[0].values, cols = axes[1] ? axes[1].values : [null];
    const cells = rows.map(r => cols.map(c => {
      const combo = { [axes[0].dim]: r };
      if (axes[1]) combo[axes[1].dim] = c;
      const except = (cfg.exceptions || []).some(ex => Object.entries(ex).every(([k, v]) => combo[k] === v));
      const dc = derived(texts.config, combo);
      let general = 0, special = 0;
      if (!except) for (const f of list) {
        if (!partialMatch(f, dc)) continue;
        if (Object.keys(f.when || {}).every(k => k in dc)) general++; else special++;
      }
      return { combo, except, general, special, min: cfg.min };
    }));
    return { axes, rows, cols, cells };
  });
}

export function gapCount(texts, pool) {
  return coverage(texts, pool).reduce((s, g) => s + g.cells.flat().reduce((t, c) => t + (c.except ? 0 : Math.max(0, c.min - c.general)), 0), 0);
}

// ------------------------------------------------------------ Vorlagen
export function allowedPlaceholders(pool, frag, config) {
  if (pool === 'frame') {
    const tops = frag.when?.topology || [];
    if (!tops.length) return { keys: [], extra: [] };
    const keys = TOPOLOGY_KEYS[tops[0]].filter(k => tops.every(t => TOPOLOGY_KEYS[t].includes(k)));
    return { keys, extra: [] };
  }
  const cfg = config.placeholders?.[pool] || [];
  return { keys: cfg.includes('W.*') ? ['W'] : [], extra: cfg.filter(x => !x.endsWith('.*')) };
}

export function checkTemplate(text, allowed) {
  const issues = [];
  if ((text.match(/\[/g) || []).length !== (text.match(/\]/g) || []).length ||
      (text.match(/\{/g) || []).length !== (text.match(/\}/g) || []).length) issues.push(['error', 'Klammern nicht ausgeglichen.']);
  for (const m of text.matchAll(PLACEHOLDER)) {
    const n = m[1];
    if (n.startsWith('companion:')) continue;
    if (allowed.extra.includes(n)) continue;
    const [k, f] = n.split('.');
    if (!(allowed.keys.includes(k) && WAY_FIELDS.includes(f))) issues.push(['error', `Platzhalter {${n}} ist hier nicht erlaubt.`]);
  }
  if (text.trim() && !/[.!?“:]$/.test(text.trim())) issues.push(['warn', 'Text endet nicht mit einem Satzzeichen.']);
  return issues;
}

export function checkFragment(pool, f, texts) {
  const issues = [];
  const dims = allDims(texts.config);
  if (!f.text?.trim()) issues.push(['error', 'Text ist leer.']);
  for (const kind of ['when', 'unless']) for (const [d, vals] of Object.entries(f[kind] || {})) {
    if (!dims[d]) { issues.push(['error', `Unbekannte Achse ${d}.`]); continue; }
    for (const v of vals) if (!dims[d].includes(v)) issues.push(['error', `Unbekannter Wert ${v} (${d}).`]);
    if (!vals.length) issues.push(['warn', `Leere Bedingung ${d}.`]);
  }
  if (pool === 'frame' && !f.when?.topology?.length) issues.push(['error', 'Rahmen braucht eine Topologie-Bedingung.']);
  issues.push(...checkTemplate(f.text || '', allowedPlaceholders(pool, f, texts.config)));
  return issues;
}

// Beispielwerte, um eine Vorlage ohne Server grob lesbar zu machen
const SAMPLE_WAYS = {
  I: ['ein ausgetretener Pfad', 'der ausgetretene Pfad', 'den ausgetretenen Pfad', 'dem ausgetretenen Pfad', 'Pfad', 'm', '', 'zurück'],
  W: ['ein ausgefahrener Karrenweg', 'der ausgefahrene Karrenweg', 'den ausgefahrenen Karrenweg', 'dem ausgefahrenen Karrenweg', 'Karrenweg', 'm', 'hinab zu den Weiden', 'nach links'],
  S: ['eine breite Viehtrift', 'die breite Viehtrift', 'die breite Viehtrift', 'der breiten Viehtrift', 'Viehtrift', 'f', 'eine Anhöhe hinauf', 'geradeaus'],
  B: ['ein schmaler Pfad', 'der schmale Pfad', 'den schmalen Pfad', 'dem schmalen Pfad', 'Pfad', 'm', 'ins Unterholz', 'halb rechts'],
  L: ['ein schmaler Pfad', 'der schmale Pfad', 'den schmalen Pfad', 'dem schmalen Pfad', 'Pfad', 'm', 'ins Unterholz', 'halb links'],
  M: ['ein Hohlweg', 'der Hohlweg', 'den Hohlweg', 'dem Hohlweg', 'Hohlweg', 'm', '', 'geradeaus'],
  R: ['ein ausgefahrener Karrenweg', 'der ausgefahrene Karrenweg', 'den ausgefahrenen Karrenweg', 'dem ausgefahrenen Karrenweg', 'Karrenweg', 'm', 'hinab zu den Weiden', 'nach rechts'],
};
const ART = { m: ['der', 'den', 'dem', 'er'], f: ['die', 'die', 'der', 'sie'], n: ['das', 'das', 'dem', 'es'] };

export function sampleValues(extraKeys = []) {
  const v = { count: 'zwei', 'arm.dir': 'nach links', text: 'Albaaue', language: 'eorischen Kaufmannslettern', companion: 'Die Fährtenleserin' };
  const set = (k, [indef, def, acc, dat, name, g, dest, dir]) => {
    const a = ART[g];
    Object.assign(v, { [`${k}.indef`]: indef, [`${k}.def`]: def, [`${k}.acc`]: acc, [`${k}.dat`]: dat,
      [`${k}.short`]: `${a[0]} ${name}`, [`${k}.short_acc`]: `${a[1]} ${name}`, [`${k}.short_dat`]: `${a[2]} ${name}`,
      [`${k}.pron`]: a[3], [`${k}.rel`]: a[0], [`${k}.dir`]: dir, [`${k}.dest`]: dest });
  };
  for (const [k, s] of Object.entries(SAMPLE_WAYS)) set(k, s);
  extraKeys.forEach((k, i) => set(k, Object.values(SAMPLE_WAYS)[(i + 1) % 7]));
  return v;
}

export function render(text, values) {
  text = text.replace(/\{~([^{}]*)\}/g, (_, a) => a.split('|')[0]);
  text = text.replace(/\[([^\[\]]*)\]/g, (_, inner) => [...inner.matchAll(PLACEHOLDER)].every(m => values[m[1]]) ? inner : '');
  return text.replace(PLACEHOLDER, (m, n) => values[n] ?? (n.startsWith('companion:') ? n.slice(10) : `⟨${n}?⟩`));
}

export function smooth(t) {
  const kurz = { von: 'vom', zu: 'zum', an: 'am', bei: 'beim' };
  t = t.replace(/\s+/g, ' ').trim().replace(/\s+([,.;:!?“])/g, '$1').replace(/,\s*,/g, ',');
  t = t.replace(/\b(von|zu|an|bei) dem\b/g, (_, p) => kurz[p]).replace(/\b(Von|Zu|An|Bei) dem\b/g, (_, p) => kurz[p.toLowerCase()].replace(/^./, c => c.toUpperCase()));
  return t.replace(/(^|[.!?]\s+)(„?)([a-zäöü])/g, (_, a, b, c) => a + b + c.toUpperCase());
}

// ------------------------------------------------------------ Geometrie
export const normAngle = d => { d = ((d + 180) % 360 + 360) % 360 - 180; return d === -180 ? 180 : d; };

export function relClass(d, th) {
  const a = Math.abs(d);
  if (a <= th.straight) return 'straight';
  const side = d > 0 ? 'right' : 'left';
  if (a <= th.half) return 'half_' + side;
  if (a <= th.full) return side;
  return 'sharp_' + side;
}
export const absClass = a => ['n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw'][Math.floor((((a % 360) + 360) % 360 + 22.5) / 45) % 8];

export function classify(junction, arrival, th) {
  const ways = junction.ways;
  const inc = ways.find(w => w.id === arrival);
  if (!inc) return null;
  const heading = (inc.angle + 180) % 360;
  const s = ways.filter(w => w.id !== arrival).map(w => ({ way: w, d: normAngle(w.angle - heading) })).sort((a, b) => a.d - b.d);
  const straight = s.filter(x => Math.abs(x.d) <= th.straight);
  let topology, assign;
  if (s.length === 1) { topology = straight.length ? 'waypoint' : 'bend'; assign = { W: s[0] }; }
  else if (s.length === 2) {
    if (straight.length === 1) { const g = straight[0]; assign = { S: g, B: s[0] === g ? s[1] : s[0] }; topology = 'branch'; }
    else if (s[0].d < -th.half && s[1].d > th.half) { topology = 't_junction'; assign = { L: s[0], R: s[1] }; }
    else { topology = 'fork'; assign = { L: s[0], R: s[1] }; }
  } else if (s.length === 3) {
    if (Math.abs(s[1].d) <= th.straight && s[0].d < -th.half && s[2].d > th.half) { topology = 'crossroads'; assign = { L: s[0], S: s[1], R: s[2] }; }
    else { topology = 'fan'; assign = { L: s[0], M: s[1], R: s[2] }; }
  } else return { topology: null, assign: {}, exits: s, error: s.length ? 'mehr als vier Wege' : 'keine Weiterwege' };
  return { topology, assign, exits: s };
}

// ------------------------------------------------------------ Feste Auswahl (wie gabelung.pick_fixed)
export function stableHash(str) {
  let h = 0x811c9dc5;
  for (const b of new TextEncoder().encode(str)) h = Math.imul(h ^ b, 0x01000193) >>> 0;
  return h >>> 0;
}

// Index der Variante, die im Kontext greift (speziellste; Gleichstand entscheidet der Schlüssel), sonst -1
export function pickFixed(variants, ctx, key) {
  const ok = variants.map((v, i) => [v, i]).filter(([v]) => matches(v, ctx));
  if (!ok.length) return -1;
  const n = v => Object.keys(v.when || {}).length;
  const best = Math.max(...ok.map(([v]) => n(v)));
  const top = ok.filter(([v]) => n(v) === best);
  return top[stableHash(key) % top.length][1];
}
