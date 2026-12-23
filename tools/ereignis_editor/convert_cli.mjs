#!/usr/bin/env node
// Wandelt Ereignis- und Gesprächsdateien zwischen DSA (.devt/.dtlk) und Mireth (.evt/.tlk) um bzw. hebt
// alte Mischdateien (mireth.events v1) auf Mireth v2 – mit derselben Logik wie
// der Editor (web/js/convert.js). Schreibt einen Bericht der offenen Stellen.
//
//   node tools/ereignis_editor/convert_cli.mjs DATEI... [--to mireth|dsa] [--out ORDNER]
//        [--in-place] [--report BERICHT.md] [--dry-run]
//
// --in-place überschreibt die Quelldatei (nur bei gleicher Endung, Sicherung in _backup/).
import { readFileSync, writeFileSync, readdirSync, mkdirSync, copyFileSync } from 'node:fs';
import { join, dirname, basename, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HIER = dirname(fileURLToPath(import.meta.url));
const { convertFile, modeOf, TARGET, reportText, isDialogData, entriesOf } = await import(pathToFileURL(join(HIER, 'web', 'js', 'convert.js')).href);

const lade = p => JSON.parse(readFileSync(p, 'utf8'));
function vocab(mode) {
  const d = join(HIER, 'vocab', mode), out = {};
  for (const f of readdirSync(d).filter(f => f.endsWith('.json')).sort())
    for (const [k, v] of Object.entries(lade(join(d, f)))) if (!k.startsWith('_')) out[k] = v;
  return out;
}

const args = process.argv.slice(2);
const opt = (name, def = null) => { const i = args.indexOf(name); if (i < 0) return def; const v = args[i + 1]; args.splice(i, 2); return v; };
const flag = name => { const i = args.indexOf(name); if (i < 0) return false; args.splice(i, 1); return true; };
let to = opt('--to');
const outDir = opt('--out');
const reportPath = opt('--report');
const inPlace = flag('--in-place');
const dry = flag('--dry-run');
if (!args.length) { console.error('Aufruf: convert_cli.mjs DATEI... [--to mireth|dsa] [--out ORDNER] [--in-place] [--report BERICHT.md] [--dry-run]'); process.exit(2); }

const C = { dsa: vocab('dsa'), mireth: vocab('mireth'), map: lade(join(HIER, 'vocab', 'konvertierung.json')) };
const md = ['# Umwandlungsbericht', '', `Erzeugt von convert_cli.mjs am ${new Date().toISOString().slice(0, 10)}.`, ''];
let offen = 0;
for (const pfad of args) {
  const file = lade(pfad);
  const from = modeOf(file);
  if (!from) { console.error(`${pfad}: keine Ereignisdatei`); process.exitCode = 1; continue; }
  const ziel = to || (from === 'dsa' ? 'mireth' : 'mireth');
  if (from === ziel) { console.log(`${pfad}: schon ${ziel}, übersprungen`); continue; }
  const { file: out, report } = convertFile(file, from, ziel, C);
  const tg = isDialogData(file) ? TARGET[ziel].dialog : TARGET[ziel];
  const name = basename(pfad).replace(/\.(evt|devt|tlk|dtlk)$/, '') + '.' + tg.ext;
  let dest = join(outDir || dirname(pfad), name);
  if (inPlace) {
    if (!pfad.endsWith('.' + tg.ext)) { console.error(`${pfad}: --in-place nur bei gleicher Endung`); process.exitCode = 1; continue; }
    dest = pfad;
  } else if (!outDir && !dry && resolve(dest) === resolve(pfad)) {
    console.error(`${pfad}: Ziel wäre die Quelldatei – --in-place oder --out angeben`); process.exitCode = 1; continue;
  }
  offen += report.length;
  console.log(`${pfad} (${from}) -> ${dest} (${ziel}): ${entriesOf(out).length} ${isDialogData(out) ? 'Gespräche' : 'Ereignisse'}, ${report.length} offene Knoten`);
  md.push(`## ${basename(pfad)} → ${name} (${from} → ${ziel})`, '', report.length ? '| Ereignis | Knoten | offen |\n|---|---|---|\n' +
    report.map(r => `| ${r.event} ${r.title || ''} | ${r.node} (${r.type}) | ${r.notes.join('; ').replace(/\|/g, '/')} |`).join('\n') : 'Alles umgewandelt.', '');
  if (dry) { console.log(reportText(report)); continue; }
  if (inPlace) {
    const bak = join(HIER, '_backup');
    mkdirSync(bak, { recursive: true });
    copyFileSync(pfad, join(bak, basename(pfad).replace(/(\.\w+)$/, `_vor_umwandlung_${Date.now()}$1`)));
  }
  mkdirSync(dirname(dest), { recursive: true });
  writeFileSync(dest, JSON.stringify(out, null, 1) + '\n', 'utf8');
}
if (reportPath && !dry) writeFileSync(reportPath, md.join('\n') + '\n', 'utf8');
console.log(`offene Knoten insgesamt: ${offen}`);
