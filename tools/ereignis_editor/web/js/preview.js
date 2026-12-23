// Live-Vorschau der Weggabelungs-Texte (erzeugt vom Python-Generator über den Server).
import { $t } from './i18n.js';
import { api, esc } from './common.js';
import { el, btn, options, DIM_LABEL, valueLabel } from './ui.js';
import { store, allJunctions } from './store.js';

const PRESET_DIMS = ['biome', 'fringe', 'season', 'time_of_day', 'weather', 'temperature', 'wind', 'snow_cover'];

export function createPreview(container, { fixed = null, onPick = () => {} } = {}) {
  const P = {
    preset: Object.fromEntries(PRESET_DIMS.map(d => [d, ''])), companions: [],
    directions: 'relative', light: false, translation: false, count: 1,
    junctionKey: '', arrival: '', seed: Math.floor(Math.random() * 1e9), busy: false, open: true,
  };
  const out = el('div', { class: 'pv-out' });
  const controls = el('div', { class: 'pv-controls' });
  const head = el('div', { class: 'pv-head' },
    el('b', {}, $t('Vorschau')),
    btn($t('Neu würfeln'), () => { P.seed = Math.floor(Math.random() * 1e9); run(); }, 'primary small'),
    btn('×5', () => { P.count = P.count === 5 ? 1 : 5; run(); }, 'small', $t('Fünf Texte statt einem')),
    btn('ein-/ausklappen', () => { P.open = !P.open; container.classList.toggle('collapsed', !P.open); }, 'small'));
  container.replaceChildren(head, controls, out);

  function sel(label, entries, value, set) {
    const s = options(el('select'), entries, value);
    s.addEventListener('change', () => { set(s.value); buildControls(); run(); });
    return el('label', { class: 'pv-field' }, el('span', {}, label), s);
  }

  function buildControls() {
    const t = store.texts;
    if (!t) { controls.replaceChildren(el('i', {}, $t('Keine Textdatei geladen.'))); return; }
    const dims = { ...t.config.dimensions };
    const fields = [];
    if (!fixed) {
      const js = allJunctions();
      fields.push(sel($t('Kreuzung'), [['', $t('Zufallskreuzung')], ...js.map(({ file, junction }) => [`${file}|${junction.id}`, `${junction.name} (${junction.id})`])],
        P.junctionKey, v => { P.junctionKey = v; P.arrival = ''; }));
      const j = currentJunction();
      if (j) fields.push(sel($t('Ankunft über'), [['', $t('zufällig')], ...j.ways.map(w => [w.id, w.id])], P.arrival, v => { P.arrival = v; }));
    }
    for (const d of PRESET_DIMS) {
      fields.push(sel(DIM_LABEL[d], [['', d === 'biome' && (fixed || P.junctionKey) ? $t('wie Kreuzung') : $t('zufällig')], ...dims[d].map(v => [v, valueLabel(d, v)])],
        P.preset[d], v => { P.preset[d] = v; }));
    }
    fields.push(sel($t('Richtungen'), [['relative', 'links/rechts'], ['absolute', $t('Himmelsrichtungen')], ['mixed', $t('gemischt')]], P.directions, v => { P.directions = v; }));
    const chk = (label, key) => {
      const c = el('input', { type: 'checkbox' });
      c.checked = P[key];
      c.addEventListener('change', () => { P[key] = c.checked; run(); });
      return el('label', { class: 'pv-check' }, c, label);
    };
    fields.push(chk($t('Licht'), 'light'), chk($t('Übersetzungen'), 'translation'));
    const comp = el('div', { class: 'pv-comp' }, el('span', {}, $t('Gefährten:')));
    for (const c of store.vocab.companions) {
      const cb = el('input', { type: 'checkbox' });
      cb.checked = P.companions.includes(c.id);
      cb.addEventListener('change', () => { P.companions = cb.checked ? [...P.companions, c.id] : P.companions.filter(x => x !== c.id); run(); });
      comp.append(el('label', { class: 'pv-check' }, cb, c.name));
    }
    controls.replaceChildren(...fields, comp);
  }

  function currentJunction() {
    if (fixed) return fixed()?.junction || null;
    if (!P.junctionKey) return null;
    const [file, id] = P.junctionKey.split('|');
    return allJunctions().find(x => x.file === file && x.junction.id === id)?.junction || null;
  }

  async function run() {
    if (!store.texts || !P.open) return;
    const f = fixed ? fixed() : null;
    if (fixed && !f) { out.replaceChildren(el('i', { class: 'dim' }, $t('Keine Kreuzung gewählt.'))); return; }
    const junction = f ? f.junction : currentJunction();
    const preset = Object.fromEntries(Object.entries(P.preset).filter(([, v]) => v));
    if (P.companions.length) preset.companion = P.companions;
    try {
      const res = await api('POST', '/api/junction/preview', {
        texts: store.texts, junction, arrival: f ? f.arrival : (P.arrival || null), preset,
        directions: P.directions, light: P.light, show_translation: P.translation, seed: P.seed, count: P.count,
      });
      out.replaceChildren(...res.map(renderResult));
    } catch (e) {
      out.replaceChildren(el('div', { class: 'pv-error' }, e.message));
    }
  }

  function renderResult(r) {
    const c = r.context;
    const ctxLine = [valueLabel('biome', c.biome), c.fringe !== 'none' ? valueLabel('fringe', c.fringe) : null, valueLabel('season', c.season),
      valueLabel('time_of_day', c.time_of_day), valueLabel('weather', c.weather), valueLabel('temperature', c.temperature), $t('Wind ') + valueLabel('wind', c.wind),
      valueLabel('snow_cover', c.snow_cover), c.companion.length ? $t('mit ') + c.companion.map(x => valueLabel('companion', x)).join(', ') : null]
      .filter(Boolean).join(' · ');
    const box = el('div', { class: 'pv-result' },
      el('div', { class: 'pv-meta' }, $t('{0} · Ankunft über {1} · {2} · {3}', r.junction_name, r.arrival, valueLabel('topology', r.topology), ctxLine)));
    for (const par of r.paragraphs) {
      if (!par.length) continue;
      const p = el('p');
      for (const s of par) {
        const span = el('span', { class: 'ps ps-' + s.pool, title: $t('{0} ({1}) – klicken zum Bearbeiten', s.id, s.pool) }, s.text);
        span.addEventListener('click', () => onPick(s.id, s.pool));
        p.append(span, ' ');
      }
      box.append(p);
    }
    box.append(el('ul', { class: 'pv-options' }, ...r.options.map(o => el('li', {}, '→ ' + o.label))));
    return box;
  }

  let timer = null;
  return {
    refresh() { buildControls(); clearTimeout(timer); timer = setTimeout(run, 350); },
    run, buildControls,
  };
}
