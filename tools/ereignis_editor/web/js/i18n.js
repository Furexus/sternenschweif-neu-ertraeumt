// Sprache der Editor-Oberfläche (G17.6). Schlüssel ist der deutsche Text (wie gettext im Spiel): Deutsch braucht keine
// Datei, jede weitere Sprache eine Datei web/i18n/<code>.json {"deutscher Text": "Übersetzung"}. Prüfen und fehlende
// Texte nachtragen: python tools/ereignis_editor/i18n.py. Die Sprache gilt für die ganze Seite; der Umschalter in der
// Kopfzeile merkt sie im Browser und lädt neu. In Node (check_cli.mjs, convert_cli.mjs) bleibt es Deutsch.
export const LANGUAGES = { de: 'Deutsch', en: 'English' };

function storedLanguage() {
  try {
    const l = globalThis.localStorage?.getItem('editor_language');
    return l && LANGUAGES[l] ? l : 'de';
  } catch {
    return 'de';
  }
}

export const lang = storedLanguage();

let dict = {};
if (lang !== 'de' && typeof fetch === 'function') {
  try {
    const r = await fetch(`i18n/${lang}.json`);
    if (r.ok) dict = await r.json();
  } catch {
    dict = {};
  }
}

// Übersetzung von text; {0}, {1} … werden durch die weiteren Argumente ersetzt
export function $t(text, ...args) {
  const s = (Object.prototype.hasOwnProperty.call(dict, text) && dict[text]) || text;
  return args.length ? s.replace(/\{(\d+)\}/g, (m, i) => (i < args.length ? String(args[i]) : m)) : s;
}

export function setLanguage(code) {
  try {
    globalThis.localStorage?.setItem('editor_language', code);
  } catch {
    // ohne Speicher bleibt die Wahl nur für diese Seite
  }
  location.reload();
}

// Feste Texte der Seite (index.html): Textknoten und title/placeholder übersetzen, wenn es eine Übersetzung gibt
export function translateDocument(root = document.body) {
  if (lang === 'de') return;
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  for (let n = walker.nextNode(); n; n = walker.nextNode()) {
    const s = n.nodeValue.trim();
    if (s && Object.prototype.hasOwnProperty.call(dict, s)) n.nodeValue = n.nodeValue.replace(s, dict[s]);
  }
  for (const e of root.querySelectorAll('[title], [placeholder]')) {
    for (const a of ['title', 'placeholder']) {
      const v = e.getAttribute(a);
      if (v && Object.prototype.hasOwnProperty.call(dict, v)) e.setAttribute(a, dict[v]);
    }
  }
  document.documentElement.lang = lang;
}
