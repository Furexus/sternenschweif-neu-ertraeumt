// Gemeinsamer Zustand der beiden Weggabelungs-Arbeitsbereiche.
import { api } from './common.js';
import { dynamicLabels } from './ui.js';

export const store = {
  vocab: null,
  texts: null, textsName: null, textsDirty: false,
  junctionFile: null, junctionName: null,  // die im Reiter „Weggabelungen“ geöffnete Datei
  otherJunctions: [],                       // Kreuzungen aus allen übrigen .jnc-Dateien (nur lesen, für die Vorschau)
  listeners: new Set(),
};

export function notify(what) { for (const f of store.listeners) f(what); }

export function refreshLabels() {
  const v = store.vocab;
  if (v) {
    dynamicLabels.biome = Object.fromEntries(v.biome.map(b => [b.id, b.name]));
    dynamicLabels.companion = Object.fromEntries(v.companions.map(c => [c.id, c.name]));
  }
  if (store.texts) dynamicLabels.way_type = Object.fromEntries(Object.entries(store.texts.way_types).map(([id, t]) => [id, t.name + ' · ' + id]));
}

export async function loadVocab() {
  store.vocab = await api('GET', '/api/vocab');
  refreshLabels();
}

export async function loadOtherJunctions() {
  const files = await api('GET', '/api/files?kind=jnc');
  const list = [];
  for (const f of files) {
    if (f === store.junctionName) continue;
    try { list.push(...(await api('GET', '/api/file?name=' + f)).junctions.map(j => ({ file: f, junction: j }))); } catch { /* übergehen */ }
  }
  store.otherJunctions = list;
}

export function allJunctions() {
  const own = store.junctionFile ? store.junctionFile.junctions.map(j => ({ file: store.junctionName, junction: j })) : [];
  return [...own, ...store.otherJunctions.filter(o => o.file !== store.junctionName)];
}
