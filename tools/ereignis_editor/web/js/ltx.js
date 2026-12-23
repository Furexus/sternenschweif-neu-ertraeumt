// Originaltexte (LTX) für text_ref {file, index} – nur im DSA-Modus, nur lesend aus extracted/.
// Die Ereignisdatei enthält nie den Wortlaut (Arbeitsregel 2), der Editor zeigt ihn nur an.
import { $t, lang } from './i18n.js';
import { api } from './common.js';

const files = new Map();   // Datei -> Array der Texte | 'loading' | 'error'
let onLoaded = () => {};

export function setLtxListener(f) { onLoaded = f; }

// text_ref darf ein Verweis oder eine Liste von Verweisen sein (Texte werden hintereinandergehängt)
export const refList = r => !r ? [] : Array.isArray(r) ? r : [r];

export function ltxText(ref) {
  if (!ref?.file) return null;
  const f = ref.file.toUpperCase();
  const st = files.get(f);
  if (Array.isArray(st)) return st[ref.index] ?? $t('‹{0} #{1} fehlt›', f, ref.index);
  if (st === 'error') return $t('‹{0} nicht lesbar – extracted/ fehlt?›', f);
  if (!st) {
    files.set(f, 'loading');
    api('GET', '/api/ltx?file=' + encodeURIComponent(f) + '&lang=' + lang)
      .then(d => { files.set(f, d.texts); onLoaded(); })
      .catch(() => { files.set(f, 'error'); onLoaded(); });
  }
  return null;
}

// Texte vorab setzen (Prüfwerkzeug unter Node, ohne Server)
export function setLtxTexts(file, texts) { files.set(file.toUpperCase(), texts); }

export function ltxCount(file) {
  const st = files.get((file || '').toUpperCase());
  return Array.isArray(st) ? st.length : null;
}

// Anzeigetext eines Knotens bzw. einer Antwort: eigener Text oder aufgelöste Verweise
export function displayText(obj) {
  const refs = refList(obj?.text_ref);
  if (!refs.length) return obj?.text || '';
  return refs.map(r => ltxText(r) ?? '…').join('');
}

export const refLabel = r => refList(r).map(x => `${x.file} #${x.index}`).join(' + ');
