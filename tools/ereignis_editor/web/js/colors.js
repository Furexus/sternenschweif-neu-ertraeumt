// Einstellbare Editor-Farben (gespeichert in tools/ereignis_editor/editor_settings.json)
import { $t } from './i18n.js';
import { esc } from './common.js';

const $ = s => document.querySelector(s);

export const DEFAULT_COLORS = {
  'mark-end': ['#e0454566', $t('Hervorhebung: Ereignis-Enden')],
  'mark-anc': ['#f2c83a80', $t('Hervorhebung: Vorgänger des gewählten Knotens')],
  'mark-todo': ['#3a9ee080', $t('Hervorhebung: TODO-Knoten')],
  'mark-hit': ['#ff8c00', $t('Suchtreffer (Rahmen)')],
  sel: ['#2f7fd6', $t('Auswahl')],
  good: ['#3f8a4c', $t('Ausgang: Erfolg')],
  bad: ['#b8483e', $t('Ausgang: Misserfolg / Fehler')],
  gold: ['#b88a1c', $t('Ausgang: kritisch / Warnung')],
  sub: ['#8a5bb0', $t('Ausgang: je Held (kehrt zurück)')],
  muted: ['#8d897f', $t('Ausgang: neutral')],
  'c-start': ['#454139', $t('Knoten: Start')],
  'c-flow': ['#3d6b8f', $t('Knoten: Text / Auswahl / Zufall')],
  'c-end': ['#5b5f75', $t('Knoten: Ende / Sprung')],
  'c-check': ['#8a5bb0', $t('Knoten: Proben')],
  'c-cond': ['#b4762a', $t('Knoten: Bedingungen')],
  'c-item': ['#3f8a6c', $t('Knoten: Gegenstände')],
  'c-action': ['#a2503f', $t('Knoten: Wirkungen')],
  'c-comment': ['#9b9784', $t('Knoten: Notiz')],
};

export function applyColors(colors = {}) {
  const root = document.documentElement.style;
  for (const [k, [def]] of Object.entries(DEFAULT_COLORS)) root.setProperty('--' + k, colors[k] || def);
}

// #rrggbb[aa] → Farbe + Deckkraft für die Eingabefelder
const split = c => ({ rgb: c.slice(0, 7), alpha: c.length === 9 ? Math.round(parseInt(c.slice(7), 16) / 2.55) : 100 });
const join = (rgb, alpha) => alpha >= 100 ? rgb : rgb + Math.round(alpha * 2.55).toString(16).padStart(2, '0');

export function openColorDialog(colors = {}, onSave) {
  const d = $('#modal');
  const form = document.createElement('form');
  form.method = 'dialog';
  form.className = 'colorform';
  const rows = Object.entries(DEFAULT_COLORS).map(([k, [def, label]]) => {
    const { rgb, alpha } = split(colors[k] || def);
    return `<label class="row"><span class="lbl">${esc(label)}</span>
      <input type="color" data-k="${k}" value="${rgb}">
      <input type="range" data-a="${k}" min="10" max="100" value="${alpha}" title="Deckkraft">
      <button type="button" data-reset="${k}" title="Standard">↺</button></label>`;
  }).join('');
  form.innerHTML = $t('<h3>Farben</h3>{0}\n    <div class="modalbar"><button type="button" data-all>Alles zurücksetzen</button><span style="flex:1"></span>\n    <button value="cancel" formnovalidate>Abbrechen</button><button value="ok" class="primary">Speichern</button></div>', rows);
  const read = () => {
    const out = {};
    for (const k of Object.keys(DEFAULT_COLORS)) {
      out[k] = join(form.querySelector(`[data-k="${k}"]`).value, +form.querySelector(`[data-a="${k}"]`).value);
    }
    return out;
  };
  const setRow = (k, c) => {
    const { rgb, alpha } = split(c);
    form.querySelector(`[data-k="${k}"]`).value = rgb;
    form.querySelector(`[data-a="${k}"]`).value = alpha;
  };
  form.oninput = () => applyColors(read());  // Vorschau
  form.onclick = e => {
    const r = e.target.dataset.reset;
    if (r) setRow(r, DEFAULT_COLORS[r][0]);
    if (e.target.hasAttribute('data-all')) for (const [k, [def]] of Object.entries(DEFAULT_COLORS)) setRow(k, def);
    if (r || e.target.hasAttribute('data-all')) applyColors(read());
  };
  form.onsubmit = e => {
    const ok = e.submitter?.value === 'ok';
    const val = read();
    d.close();
    if (ok) onSave(val); else applyColors(colors);
  };
  d.oncancel = () => applyColors(colors);
  d.replaceChildren(form);
  d.showModal();
}
