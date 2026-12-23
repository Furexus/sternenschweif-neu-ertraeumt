#!/usr/bin/env node
// Prüft Ereignis- und Gesprächsdateien (.evt/.devt/.tlk/.dtlk) mit derselben Prüfung wie der Editor
// (web/js/validate.js) und meldet Fehler und Hinweise. Originaltexte (text_ref)
// werden aus extracted/STAR/LTX bzw. extracted/STAR/TLK gelesen, damit auch die %s-Platzhalter geprüft werden.
//
//   node tools/ereignis_editor/check_cli.mjs DATEI... [--nur-fehler]
// Exitcode 1, wenn Fehler gefunden wurden.
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join, dirname, basename } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HIER = dirname(fileURLToPath(import.meta.url));
const WURZEL = join(HIER, '..', '..');
const imp = f => import(pathToFileURL(join(HIER, 'web', 'js', f)).href);
const { buildV } = await imp('rules.js');
const { validateEvent } = await imp('validate.js');
const { setLtxTexts, refList } = await imp('ltx.js');
const { modeOf, fromDisk } = await imp('convert.js');

const CP437 = 'ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥₧ƒáíóúñÑªº¿⌐¬½¼¡«»░▒▓│┤╡╢╖╕╣║╗╝╜╛┐└┴┬├─┼╞╟╚╔╩╦╠═╬╧╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀αßΓπΣσµτΦΘΩδ∞φε∩≡±≥≤⌠⌡÷≈°∙·√ⁿ²■\u00a0';
const cp437 = buf => Array.from(buf, b => b < 128 ? String.fromCharCode(b) : CP437[b - 128]).join('');
function ltx(file) {
  if (file.endsWith('.TLK')) return tlk(file);
  const p = join(WURZEL, 'extracted', 'STAR', 'LTX', file);
  if (!existsSync(p)) return null;
  const parts = cp437(readFileSync(p)).split('\0');
  if (parts.at(-1) === '') parts.pop();
  return parts.map(t => t.replace(/\r\n?/g, '\n'));
}
// TLK: Gesprächsskript (n-te Antwortzeichenkette) oder Dialogbaum (Textblock) – wie tools/tlk_skript.py
function tlk(file) {
  const p = join(WURZEL, 'extracted', 'STAR', 'TLK', file);
  if (!existsSync(p)) return null;
  const b = readFileSync(p);
  let end = b.length;
  while (end && (b[end - 1] === 0 || b[end - 1] === 0x1a)) end--;
  const raw = b.subarray(0, end);
  if (!raw.includes(0) && raw.includes(Buffer.from('TOPIC'))) {
    const out = [];
    let last = null;
    for (let line of cp437(raw).replace(/\r\n?/g, '\n').split('\n')) {
      line = line.trim();
      if (!line || line.startsWith('#')) continue;
      let code = '';
      for (const part of line.split(/("[^"]*")/)) { if (part.startsWith('"')) code += part; else if (part.includes('#')) { code += part.split('#')[0]; break; } else code += part; }
      code = code.trim();
      if (/^(PIC|TOLERANCE|NAME|TOPIC|END)\b/.test(code)) { last = null; continue; }
      const m = code.match(/^(-?\d+)\s+(-?\d+)\s+(.*)$/);
      if (m) { const c = m[3].trim(); if (c.startsWith('"')) { out.push(c.replace(/^"|"$/g, '')); last = out.length - 1; } else last = null; continue; }
      if (code.startsWith('"') && last != null) out[last] += ' ' + code.replace(/^"|"$/g, '');
    }
    return out;
  }
  let pos = 2;
  const n = b.readUInt16LE(0);
  const counts = [];
  pos += 12 * n;
  for (let i = 0; i < n; i++) { const c = b.readUInt16LE(pos); counts.push(c); pos += 2 + 8 * c; }
  const size = b.readUInt16LE(pos), cnt = b.readUInt16LE(pos + 2);
  pos += 4;
  return cp437(b.subarray(pos, pos + size)).split('\0').slice(0, cnt - 1).map(t => t.replace(/\r\n?/g, '\n'));
}
// Alle Gesprächskennungen eines Modus (für den Knoten „Gespräch“)
function dialogIds(mode) {
  const d = join(WURZEL, 'godot', 'data', ...(mode === 'dsa' ? ['dsa', 'dialogs'] : ['dialogs']));
  const ext = mode === 'dsa' ? '.dtlk' : '.tlk';
  if (!existsSync(d)) return new Set();
  return new Set(readdirSync(d).filter(f => f.endsWith(ext)).flatMap(f => lade(join(d, f)).dialogs.map(x => x.id)));
}
const lade = p => JSON.parse(readFileSync(p, 'utf8'));
function vocab(mode) {
  const d = join(HIER, 'vocab', mode), out = {};
  for (const f of readdirSync(d).filter(f => f.endsWith('.json')).sort())
    for (const [k, v] of Object.entries(lade(join(d, f)))) if (!k.startsWith('_')) out[k] = v;
  return out;
}

const args = process.argv.slice(2);
const nurFehler = args.includes('--nur-fehler');
const VV = {};
let fehler = 0, hinweise = 0;
for (const pfad of args.filter(a => !a.startsWith('--'))) {
  const file = fromDisk(lade(pfad));
  const mode = modeOf(file);
  if (mode !== 'dsa' && mode !== 'mireth') { console.log(`${pfad}: Format ${file.format} v${file.version} – erst umwandeln`); continue; }
  const V = VV[mode] ||= { ...buildV(vocab(mode), mode), dialogIds: dialogIds(mode) };
  const needed = new Set();
  const walk = o => { if (o && typeof o === 'object') { for (const r of refList(o.text_ref)) needed.add(r.file.toUpperCase()); Object.values(o).forEach(walk); } };
  walk(file.events);
  for (const f of needed) { const t = ltx(f); if (t) setLtxTexts(f, t); else console.log(`  (LTX ${f} nicht gefunden)`); }
  let n = 0;
  for (const ev of file.events) {
    for (const i of validateEvent(ev, file, V)) {
      if (i.level === 'error') fehler++; else hinweise++;
      if (nurFehler && i.level !== 'error') continue;
      if (!n++) console.log(`== ${basename(pfad)}`);
      console.log(`  ${i.level === 'error' ? 'FEHLER' : 'Hinweis'} ${ev.id}${i.node ? ' / ' + i.node : ''}: ${i.msg}`);
    }
  }
  if (!n) console.log(`== ${basename(pfad)}: ${file.events.length} ${file.category === 'dialog' ? 'Gespräche' : 'Ereignisse'}, ohne Befund`);
}
console.log(`${fehler} Fehler, ${hinweise} Hinweise`);
process.exit(fehler ? 1 : 0);
