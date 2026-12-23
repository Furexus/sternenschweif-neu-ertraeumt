import { $t } from './i18n.js';
// Regelwerke je Modus (DSA = Nachbau der Nordlandtrilogie, Mireth = eigenes Spiel).
// Der Kern (Graph, Knoten, Platzhalter) ist gleich; hier steht nur, was sich
// je Regelwerk unterscheidet. Siehe KONZEPT_DSA_MIRETH.md.

// Reisephasen eines Abschnitts: Anfang < 1/8, Mitte 1/3–2/3, Ende > 7/8; bei Byte 8 ≥ 50 nur 1/30, 29/30, Ende
export const TRAVEL_PHASES = [
  { id: 'start', name: $t('Anfang (< 1/8)') }, { id: 'middle', name: $t('Mitte (1/3 – 2/3)') }, { id: 'end', name: $t('Ende (> 7/8)') },
  { id: 'p1_30', name: 'bei 1/30' }, { id: 'p29_30', name: 'bei 29/30' }, { id: 'half', name: $t('halbe Strecke') },
];

const COMMON_EFFECTS = {
  money: $t('Geld'), ap: $t('Abenteuerpunkte'), hunger: $t('Hunger'), thirst: $t('Durst'),
  hours: $t('Zeit vergeht (Stunden)'), minutes: $t('Zeit vergeht (Minuten)'),
  value: $t('Heldenwert ändern (Eigenschaft, Talent, Höchstwert …)'),
  status_add: $t('Zustand hinzufügen'), status_remove: $t('Zustand entfernen'),
  item_destroy: $t('Gegenstand zerstören (Ausrüstungsplatz)'),
  dialog_anger: $t('Ärger eines Gesprächs'),
  engine: $t('Engine-Funktion (benannt)'),
};

export const RULES = {
  dsa: {
    id: 'dsa', label: 'DSA', format: 'nlt.events', version: 1, ext: 'devt', dir: 'godot/data/dsa/events',
    dialog: { format: 'nlt.dialogs', version: 1, ext: 'dtlk', dir: 'godot/data/dsa/dialogs' },
    modStep: 1,
    modHint: $t('W20 bzw. 3W20: positiv = erschwert, negativ = erleichtert.'),
    money: { unit: $t('Heller'), hint: $t('In Heller (1 Dukat = 10 Silber = 100 Heller).') },
    checkKinds: { attribute: $t('Eigenschaft'), skill: $t('Talent'), spell: $t('Zauber'), combat: $t('Kampfwert (AT/PA)'), negative: $t('Negative Eigenschaft') },
    statKinds: { attribute: $t('Eigenschaft'), skill: $t('Talent'), spell: $t('Zauber'), combat: $t('Kampfwert (AT/PA)'), negative: $t('Negative Eigenschaft'), value: $t('Heldenwert (LE, AP, Stufe …)') },
    switchDims: { time_of_day: $t('Tageszeit'), weather: $t('Wetterstufe'), season: $t('Jahreszeit'), landscape: $t('Landschaft'), month: $t('Monat'), travel_heading: $t('Marschrichtung') },
    worldConds: { time_of_day: $t('Tageszeit'), weather: $t('Wetterstufe'), season: $t('Jahreszeit'), landscape: $t('Landschaft'), month: $t('Monat'), location: $t('Ort (Karte)'), travel_heading: $t('Marschrichtung (Quadrant)') },
    ruleConds: { class: $t('Heldentyp in der Gruppe'), travel_phase: $t('Reisephase (Abschnitt)'), travel_from: $t('Reise: aus Richtung (Startkreuzung)'), god_favor: $t('Götterstimmung'), forced_march: $t('Reise: Eilmarsch an'), movement: $t('Letzter Schritt (vor/zurück)'), rule_option: $t('Regelvariante (Optionen)') },
    effectStats: { le: $t('Lebensenergie (LE)'), ae: $t('Astralenergie (AE)'), ...COMMON_EFFECTS, god_favor: $t('Götterstimmung'), weapon_break: $t('Bruchzähler der Waffen') },
    defaults: { perception: 51, stealth: 13, weaponTalent: 3, life: 'le' },
    textRefs: true,     // Texte dürfen auf Original-LTX verweisen (Urheberrecht, Arbeitsregel 2)
    junctions: false,
  },
  mireth: {
    id: 'mireth', label: 'Mireth', format: 'mireth.events', version: 2, ext: 'evt', dir: 'godot/data/events',
    dialog: { format: 'mireth.dialogs', version: 1, ext: 'tlk', dir: 'godot/data/dialogs' },
    modStep: 5,
    modHint: $t('W100 bzw. 3W100 in Schritten von 5: positiv = erschwert, negativ = erleichtert.'),
    money: { unit: $t('Pfennig'), hint: $t('In Pfennig.') },
    checkKinds: { attribute: $t('Eigenschaft'), skill: $t('Talent'), spell: $t('Zauber'), combat: $t('Kampfwert'), ocean_against: $t('Gegen die eigene Natur (OCEAN)') },
    statKinds: { attribute: $t('Eigenschaft'), skill: $t('Talent'), spell: $t('Zauber'), combat: $t('Kampfwert'), ocean: $t('OCEAN-Wert'), value: $t('Heldenwert (LE, AP, Stufe …)'), survival: $t('Überlebenswert (Hunger, Müdigkeit …)') },
    switchDims: { time_of_day: $t('Tageszeit'), weather: $t('Wetter'), temperature: $t('Temperatur'), season: $t('Jahreszeit'), wind: $t('Wind') },
    worldConds: { time_of_day: $t('Tageszeit'), weather: $t('Wetter'), temperature: $t('Temperatur'), season: $t('Jahreszeit'), wind: $t('Wind'), biome: $t('Biom'), snow_cover: $t('Schneedecke') },
    ruleConds: { measure: $t('Maß'), nutrition: $t('Ernährungszustand'), wetness: $t('Nässe'), trait: $t('Kniff'), quality: $t('Qualitätsstufe einer Probe'), class: $t('Klasse in der Gruppe'), people: $t('Volk in der Gruppe') },
    effectStats: {
      life: $t('Lebensenergie (LE)'), stamina: $t('Ausdauer'), astral: $t('Astralpunkte'), ...COMMON_EFFECTS,
      fatigue: $t('Müdigkeit'), grooming: $t('Verwahrlosung'), cold: $t('Kälte/Hitze'), measure: $t('Maß'), wetness: $t('Nässe setzen'),
      trait_add: $t('Kniff erhalten'), trait_remove: $t('Kniff verlieren'),
    },
    defaults: { perception: 'perception', stealth: 'stealth', weaponTalent: 'swords', life: 'life' },
    textRefs: false,
    junctions: true,
  },
};

export const MODE_BY_FORMAT = Object.fromEntries(Object.values(RULES).flatMap(r => [[r.format, r.id], [r.dialog.format, r.id]]));
export const MODE_BY_EXT = Object.fromEntries(Object.values(RULES).flatMap(r => [[r.ext, r.id], [r.dialog.ext, r.id]]));
export const DIALOG_EXTS = Object.values(RULES).map(r => r.dialog.ext);
// Gesprächsdatei? (Endung bzw. Formatkennung)
export const isDialogExt = ext => DIALOG_EXTS.includes(ext);
export const isDialogFile = file => /\.dialogs$/.test(file?.format || '');

// Wortlisten eines Modus in die Form bringen, die Schema, Inspector und Prüfung erwarten
export function buildV(voc, mode) {
  const R = RULES[mode];
  const items = [...voc.items, ...(voc.custom_items || []).map(i => ({ ...i, custom: true }))];
  const lists = { attribute: voc.attributes, skill: voc.skills, spell: voc.spells || [], combat: voc.combat || [], value: voc.values || [] };
  let world;
  if (mode === 'dsa') {
    lists.negative = voc.negative;
    world = { time_of_day: voc.time_of_day, weather: voc.weather, season: voc.season, landscape: voc.landscape, month: voc.month, location: voc.locations,
      travel_heading: [{ id: 'n', name: 'N/NO' }, { id: 's', name: 'S/SW' }, { id: 'e', name: 'O/SO' }, { id: 'w', name: 'W/NW' }] };
  } else {
    lists.ocean = voc.ocean;
    lists.ocean_against = voc.ocean;
    lists.survival = voc.survival;
    world = { time_of_day: voc.time_of_day, weather: voc.weather, temperature: voc.temperature, season: voc.season, wind: voc.wind, biome: voc.biome, wetness: voc.wetness };
  }
  return {
    mode, R, lists, world, items,
    itemById: new Map(items.map(i => [String(i.id), i])),
    skillCategories: voc.skill_categories, spellCategories: voc.spell_categories || [],
    itemTypes: voc.item_types, itemGroups: voc.item_groups || [],
    companions: voc.companions || [], statuses: voc.statuses || [],
    weaponTalents: mode === 'dsa' ? voc.skills.filter(s => s.category === 'combat') : (voc.weapon_talents || []),
    classes: voc.classes || [], peoples: voc.peoples || [], traits: voc.traits || [],
    measure: voc.measure || [], nutrition: voc.nutrition || [], gods: voc.gods || [],
    topics: [...(voc.topics || []), ...(voc.custom_topics || []).map(t => ({ ...t, custom: true }))],
  };
}

// Probenwert als ID in den richtigen Typ bringen (DSA-Talente sind Zahlen, Mireth-Talente Text)
export function listId(V, kind, raw) {
  const e = (V.lists[kind] || []).find(x => String(x.id) === String(raw));
  return e ? e.id : raw;
}
