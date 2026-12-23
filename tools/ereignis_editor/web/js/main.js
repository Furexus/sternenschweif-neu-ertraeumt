// Einstieg: Reiter aufbauen und alle Arbeitsbereiche starten.
import { $t, lang, LANGUAGES, setLanguage, translateDocument } from './i18n.js';
import { shell, showWorkspace, esc } from './common.js';
import { initEvents, eventsApi } from './app.js';
import { initOverview } from './overview.js';
import { loadVocab } from './store.js';
import { initTexts } from './texts.js';
import { initJunctions } from './junctions.js';

// Sprachwahl rechts in der Reiterleiste (G17.6): Oberfläche Deutsch/Englisch, gemerkt im Browser
function languageSwitch() {
  const sel = document.createElement('select');
  sel.id = 'language-select';
  sel.title = $t('Sprache der Oberfläche');
  for (const [code, name] of Object.entries(LANGUAGES)) sel.add(new Option(name, code, false, code === lang));
  sel.onchange = () => {
    if (Object.values(shell.dirty).some(f => f()) && !confirm($t('Ungespeicherte Änderungen gehen beim Sprachwechsel verloren. Trotzdem wechseln?'))) {
      sel.value = lang;
      return;
    }
    shell.leaving = true;
    setLanguage(sel.value);
  };
  document.getElementById('tabs').append(sel);
}

async function main() {
  translateDocument();
  languageSwitch();
  document.querySelectorAll('#tabs button').forEach(b => { b.onclick = () => showWorkspace(b.dataset.ws); });
  window.addEventListener('beforeunload', e => {
    if (!shell.leaving && Object.values(shell.dirty).some(f => f())) { e.preventDefault(); e.returnValue = ''; }
  });
  await initEvents();
  initOverview(eventsApi);
  await loadVocab();
  await initTexts();
  await initJunctions();
  const start = location.hash.slice(1);
  if (['events', 'texts', 'junctions'].includes(start)) showWorkspace(start);
}

main().catch(e => { document.body.insertAdjacentHTML('afterbegin', $t('<div class="fatal">Start fehlgeschlagen: {0}</div>', esc(e.message))); console.error(e); });
