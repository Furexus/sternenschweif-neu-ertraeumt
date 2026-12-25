// Knotentypen, Ausgänge, Standardwerte und Kurzbeschreibungen.
// Schlüssel und IDs englisch, Anzeige deutsch. Was je Regelwerk (DSA/Mireth)
// verschieden ist, steht in rules.js und kommt über V.R herein.
import { $t } from './i18n.js';
import { displayText, refList, refLabel } from './ltx.js';
import { TRAVEL_PHASES } from './rules.js';

export const CATEGORIES = {
  static: $t('Festes Ereignis'),
  local_random: $t('3D-Zufallsereignis (Stadt/Dungeon)'),
  overland_random: $t('Überland-Zufallsereignis'),
  camp_night: $t('Lager-Nachtereignis (Wildnis)'),
  dialog: $t('Gespräch'),
};
// Kategorien, die eine Ereignisdatei haben kann (Gespräche haben eigene Dateien)
export const EVENT_CATEGORIES = Object.fromEntries(Object.entries(CATEGORIES).filter(([k]) => k !== 'dialog'));

export const PORT_LABEL = {
  out: $t('weiter'), crit: $t('kritischer Erfolg'), auto: $t('ohne Probe (Klasse)'), success: $t('geschafft'), fail: $t('nicht geschafft'),
  on_fail: $t('bei Fehlschlag (je Held)'), all_failed: $t('alle nicht geschafft'), cancelled: $t('abgebrochen'),
  true: $t('wahr'), false: $t('falsch'), accepted: $t('angenommen'), rejected: $t('abgelehnt'), bought: $t('gekauft'),
  won: $t('gewonnen'), driven_off: $t('Gegner vertrieben'), fled: $t('geflohen'), lost: $t('verloren'), none: $t('kein Kampf'), not_found: $t('nicht vorhanden'), else: $t('sonst'),
  each: $t('je Held'), hit: $t('Treffer (je Held)'), miss: $t('kein Treffer (je Held)'), all_hit: $t('alle getroffen'), all_miss: $t('niemand getroffen'), after: $t('danach'),
  succumb: $t('unterliegt'), resist: $t('widersteht'), none: $t('keiner passt'), empty: $t('leer'), timeout: $t('Zeit abgelaufen'), interrupt: $t('Spieler unterbricht'),
  correct: $t('richtig'), wrong: $t('falsch'), not_split: $t('nicht geteilt'), partial: $t('nicht alles untergebracht'),
  greeting: $t('Begrüßung'), topics: $t('Stichwörter'), answers: $t('Antworten'), farewell: $t('Abschied'), refuse: $t('redet nicht (Ärger ≥ Geduld)'),
  unknown: $t('unbekanntes Stichwort'),
};

// Zweige, die für jeden Helden einzeln laufen und danach automatisch zum Knoten zurückkehren
export const SUBFLOW_PORTS = ['on_fail', 'hit', 'miss'];

// Gespräche: Zweige, nach deren Ende das Gesprächsmenü (Stichwörter/Antworten) wieder erscheint
export const HUB_TYPES = ['topics', 'answers'];
export const hasHub = ev => !!(ev.nodes.start?.next?.topics || ev.nodes.start?.next?.answers);
export function menuPorts(n, ev) {
  if (n.type === 'topics') return [...n.entries.map(e => e.id), 'unknown'];
  if (n.type === 'answers') return n.options.map(o => o.id);
  if (n.type === 'dialog_start' && hasHub(ev)) return ['greeting'];
  return [];
}
// Allgemeine Antworten des Originals (DSA: XDIALOG.DAT-Listen je Thema bzw. Sonderlisten 100–102)
export const COMMON_LISTS = {
  true: $t('zutreffende Aussage (LIST, LIST_TRUE)'), false: $t('falsche Aussage, Vorurteil (LIST_FALSE)'),
  not_more: $t('„mehr weiß ich nicht“ (NOTMORE)'), ignorance: $t('„dazu weiß ich nichts“ (NULL)'), refuse: $t('„ich rede nicht mit Euch“ (Ärger)'),
};
export const TOPIC_VISIBLE = { always: $t('immer fragbar'), known: $t('nur, wenn die Gruppe das Stichwort kennt') };
export const SEQUENCE_AFTER = { repeat_last: $t('danach immer der letzte'), loop: $t('danach wieder von vorn') };

export const PORT_CLASS = {
  crit: 'p-gold', auto: 'p-good', success: 'p-good', fail: 'p-bad', all_failed: 'p-bad', on_fail: 'p-sub',
  true: 'p-good', false: 'p-bad', accepted: 'p-good', rejected: 'p-bad', won: 'p-good',
  lost: 'p-bad', fled: 'p-muted', cancelled: 'p-muted', not_found: 'p-bad', else: 'p-muted',
  each: 'p-sub', hit: 'p-sub', miss: 'p-sub', all_hit: 'p-gold', all_miss: 'p-bad', after: 'p-muted',
  succumb: 'p-bad', resist: 'p-good', none: 'p-muted', empty: 'p-muted', timeout: 'p-muted', interrupt: 'p-good', correct: 'p-good', wrong: 'p-bad', not_split: 'p-muted',
  greeting: 'p-sub', topics: 'p-gold', answers: 'p-gold', farewell: 'p-muted', refuse: 'p-bad', unknown: 'p-muted',
};

// Rückfall-Regel: Ist ein Ausgang nicht verbunden, gilt der hier genannte.
export const FALLBACK = { crit: 'success', auto: 'success', not_found: 'out', all_hit: 'after', all_miss: 'after', not_split: 'out', partial: 'out', bought: 'out', empty: 'out', unseen: 'fled', driven_off: 'won' };
export const FALLBACK_TEXT = {
  cancelled: $t('Godot: wiederholbar → Abbruch, einmalig → gescheitert'),
};

export const CHECK_MODES = {
  single: $t('ein Versuch, ein Held'),
  multiple: $t('mehrere Versuche, jeder Held nur einmal'),
  repeat: $t('mehrere Versuche, Helden dürfen wiederholen'),
};
// Pronomen: Platzhalter {hero:check_1:er} usw. – geschrieben in der männlichen Form, Godot setzt die passende ein
// gen = Genitiv des Namens („Alriks“, NltTexts.german_genitive)
export const PRONOUNS = ['er', 'ihn', 'ihm', 'sein', 'seine', 'seinen', 'seinem', 'seiner', 'seines', 'der', 'gen'];
export const PRONOUN_FEM = { er: 'sie', ihn: 'sie', ihm: 'ihr', sein: 'ihr', seine: 'ihre', seinen: 'ihren', seinem: 'ihrem', seiner: 'ihrer', seines: 'ihres', der: 'die', gen: 'gen' };
export const PERFORMERS = {
  all: $t('alle Helden'), best: $t('Held mit höchstem Wert'), worst: $t('Held mit niedrigstem Wert'),
  random_one: $t('ein zufälliger Held'), random_some: $t('mehrere zufällige Helden'), ref: $t('Held aus früherem Knoten'),
};
export const SUCCESS_RULES = { all: $t('alle müssen schaffen'), any: $t('mindestens einer schafft'), count: $t('nach Anzahl') };
export const COUNT_WHAT = { success: $t('Erfolge'), fail: $t('Fehlschläge') };
export const COMMON_CONDS = {
  stat: $t('Wert (Eigenschaft/Talent/…)'), flag: $t('Flag'), counter: $t('Zähler'), clock: $t('Uhrzeit'), companion: $t('Gefährte in der Gruppe'),
  status: $t('Zustand eines Helden'), item: $t('Item vorhanden'), equipped: $t('Ausgerüstete Waffe'), money: $t('Geld'), party_size: $t('Gruppengröße'),
  party_mark: $t('Merkmal der Gruppe'), engine: $t('Engine-Prüfung (benannt)'), topic: $t('Stichwort bekannt'), timer: $t('Zeitgeber läuft'), field: $t('Auslösendes Feld'),
  given_item: $t('Gegebener Gegenstand'), container: $t('Inhalt von Truhe/Vorrat'), check_result: $t('Ergebnis einer Probe'),
};
export const COMPANION_STATES = { present: 'dabei', available: $t('dabei und verfügbar'), alive: $t('dabei und lebt'), unavailable: $t('dabei, aber nicht verfügbar') };
export const FACE_MODES = { set: $t('auf Richtung setzen'), turn: $t('drehen um Vierteldrehungen'), random: $t('zufällig') };
export const REMOVE_TO = { destroy: $t('vernichten'), backpack: $t('in den Rucksack'), stock: $t('in einen Vorrat'), chest: $t('in eine Truhe') };
export const CHECK_RESULTS = { all_failed: $t('keiner hat geschafft'), any_failed: $t('mindestens einer nicht geschafft'), all_passed: $t('alle geschafft') };
export const conditionKinds = V => ({ ...V.R.worldConds, ...COMMON_CONDS, ...V.R.ruleConds });
export const WORLD_LIST_CONDS = ['time_of_day', 'weather', 'temperature', 'season', 'wind', 'biome', 'landscape', 'month', 'location', 'wetness', 'travel_heading'];
export const EQUIPPED_MODES = { talent: $t('Waffentalent'), item: $t('bestimmte Waffe'), group: $t('Waffengruppe') };
export const EQUIPPED_WHO = { any: $t('irgendein Held'), all: $t('alle Helden') };
export const STAT_WHO = { best: $t('bester Held'), worst: $t('schwächster Held'), any: $t('irgendein Held'), all: $t('alle Helden'), average: $t('Durchschnitt der Gruppe'), sum: $t('Summe der Gruppe'), ref: $t('Held aus Knoten'), refs: $t('Summe der Helden aus Knoten') };
export const STATUS_WHO = { any: $t('irgendein Held'), all: $t('alle Helden'), ref: $t('Held aus Knoten') };
export const EFFECT_TARGETS = {
  party: $t('alle Helden'), random_one: $t('ein zufälliger Held'), ref: $t('Held aus Knoten'),
  companion: $t('bestimmter Held (z. B. Kael)'), choose: $t('Spieler wählt Helden'),
};
export const REPEAT = { once: $t('einmalig (one-shot)'), always: $t('beliebig oft') };
export const LOCATIONS = { any: $t('Strecke und Weggabelung'), route: $t('nur auf Strecken'), junction: $t('nur an Weggabelungen') };
export const OPS = [['>=', '≥'], ['<=', '≤'], ['>', '>'], ['<', '<'], ['==', '='], ['!=', '≠']];
// Lage des Bilds im Textfenster (Feld image_position am Textknoten; fehlt = top_left wie im Original,
// docs/formate/EREIGNISFENSTER.md)
export const IMAGE_POSITIONS = [['top_left', $t('oben links, Text fließt rechts vorbei (wie DSA2)')],
  ['top_right', $t('oben rechts, Text fließt links vorbei')], ['top_center', $t('oben mittig, Text darunter')]];
// Ecke der 3D-Ansicht für das Würfelfenster bzw. den Hinweis „Verdeckte Probe“ (Feld dice_position an
// check/hidden_check; fehlt = top_left)
export const DICE_POSITIONS = [['top_left', $t('oben links')], ['top_right', $t('oben rechts')], ['bottom_left', $t('unten links')],
  ['bottom_right', $t('unten rechts')]];
export const MEDIA_KINDS = { image: $t('Bild'), animation: $t('Animation'), sound: $t('Geräusch'), speech: $t('Sprachprobe'), video: $t('Video abspielen'), music: $t('Musikstück'),
  fade_out: $t('Ausblenden (nach Schwarz)'), fade_in: $t('Einblenden'), field_animation: $t('3D-Animation eines Feldes'), hero_bar: $t('Heldenleiste zeigen (Reisekarte)'),
  view_spin: $t('Ansicht drehen (Wirbel)'), cutscene: $t('Zwischensequenz') };
// Zwischensequenzen mit eigenem Szenensystem (Godot: CutscenePlayer, Export tools/zwischensequenzen_godot.py); je Sequenz die
// Namen ihrer Varianten (Knotenfeld `index`)
export const CUTSCENES = {
  kvirasim_elsurion: [$t('Kvirasim: Elsurion in der Taverne (K1)'), [$t('Standard')]],
  kvirasim_alatzer: [$t('Kvirasim: der Alatzer in der Taverne (K1)'), [$t('Standard')]],
  gashok_lynch_mob: [$t('Gashok: Lynchmob in der Herberge (G17)'), [$t('ohne Dokument'), $t('mit Dokument')]],
  first_inn_dream: [$t('Traum der ersten Herbergsnacht (W4)'), [$t('Standard')]],
  black_mages: [$t('Schwarzmagier fordern den Salamanderstein (P41/P100)'), [$t('Forderung'), $t('Stein herausgegeben'), $t('verweigert')]],
};
export const PARTY_ACTIONS = { join: $t('NPC tritt bei'), leave: $t('NPC verlässt die Gruppe'), hero_leave: $t('Held verlässt die Gruppe (dauerhaft)'),
  hero_away: $t('Held verlässt die Gruppe vorübergehend'), hero_return: $t('Held kehrt zurück'), mark: $t('Merkmal der Gruppe setzen/löschen') };
export const SELECT_MODES = {
  best: $t('höchster Wert'), worst: $t('niedrigster Wert'), first: $t('erster verfügbarer Held (Gruppenreihenfolge)'),
  random: $t('zufälliger Held'), choose: $t('Spieler wählt'), ref: $t('Held aus früherem Knoten'), nth: $t('n-ter verfügbarer Held'), last: $t('letzter verfügbarer Held (ohne NPC)'),
  trigger: $t('auslösender Held (Zeitgeber je Held, z. B. stündlicher Krankheitsverlauf)'),
};
export const SEXES = { any: $t('egal'), m: $t('männlich'), f: $t('weiblich') };
export const OCEAN_DIRECTIONS = { high: $t('gegen einen hohen Wert (z. B. Geselliger soll schweigen)'), low: $t('gegen einen niedrigen Wert') };

const multi = n => n.performer === 'all' || n.performer === 'random_some';
const negative = n => n.check?.kind === 'negative';
// Automatischer Erfolg (auto_success): Ausgang „ohne Probe“; unverbunden gilt „geschafft“
const withAuto = (n, list) => n.auto_success && !negative(n) ? [...list, 'auto'] : list;
const checkPorts = (n, list) => withAuto(n, negative(n) ? list.filter(p => p !== 'crit').map(p => p === 'success' ? 'succumb' : p === 'fail' ? 'resist' : p) : list);

export const TYPES = {
  start:        { name: $t('Start'),            group: null,        ports: () => ['out'] },
  dialog_start: { name: $t('Gesprächsbeginn'),  group: null,        ports: () => ['greeting', 'topics', 'answers', 'farewell', 'refuse'] },
  topics:       { name: $t('Stichwörter'),      group: $t('Gespräch'),  dialogOnly: true, ports: n => [...n.entries.map(e => e.id), 'unknown'] },
  answers:      { name: $t('Antworten (Adventure)'), group: $t('Gespräch'), dialogOnly: true, ports: n => n.options.map(o => o.id) },
  common_answer: { name: $t('Allgemeine Antwort'), group: $t('Gespräch'), dialogOnly: true, ports: () => ['out'] },
  answer_toggle: { name: $t('Antwort freischalten/sperren'), group: $t('Gespräch'), dialogOnly: true, ports: () => ['out'] },
  speaker:      { name: $t('Sprecher wechseln'), group: $t('Gespräch'), dialogOnly: true, ports: () => ['out'] },
  learn_topic:  { name: $t('Stichwort lernen/vergessen'), group: $t('Gespräch'), ports: () => ['out'] },
  sequence:     { name: $t('Der Reihe nach'),   group: $t('Ablauf'),    ports: n => n.branches.map(b => b.id) },
  text:         { name: $t('Text'),             group: $t('Ablauf'),    ports: () => ['out'] },
  mc:           { name: $t('Auswahl (MC)'),     group: $t('Ablauf'),    ports: n => [...n.options.map(o => o.id), ...(n.cancelable ? ['cancelled'] : [])] },
  random:       { name: $t('Zufall'),           group: $t('Ablauf'),    ports: n => n.mode === 'each_hero' ? ['hit', 'miss', 'all_hit', 'all_miss', 'after'] : [...n.branches.map(b => b.id), 'else'], produces: n => n.mode === 'each_hero' ? 'hero' : null },
  jump:         { name: $t('Sprung'),           group: $t('Ablauf'),    ports: n => n.return ? ['out'] : [] },
  end:          { name: $t('Ende'),             group: $t('Ablauf'),    ports: () => [] },
  hidden_check: { name: $t('Verdeckte Probe'),  group: $t('Proben'),    ports: n => checkPorts(n, (multi(n) && n.success_rule !== 'any') ? ['success', 'fail'] : ['crit', 'success', 'fail']), produces: 'hero' },
  select_hero:  { name: $t('Held bestimmen'),   group: $t('Proben'),    ports: () => ['out', 'none'], produces: 'hero' },
  each_hero:    { name: $t('Für jeden Helden'), group: $t('Proben'),    ports: () => ['each', 'after'], produces: 'hero' },
  check:        { name: $t('Probe (Spieler wählt)'), group: $t('Proben'), ports: n => checkPorts(n, n.mode !== 'single' ? ['on_fail', 'crit', 'success', 'all_failed', 'cancelled'] : ['crit', 'success', 'fail', 'cancelled']), produces: 'hero' },
  if:           { name: $t('Bedingung'),        group: $t('Bedingungen'), ports: () => ['true', 'false'] },
  switch:       { name: $t('Verzweigung (Tageszeit/Wetter …)'), group: $t('Bedingungen'), ports: (n, V) => [...(V.world[n.dimension] || []).map(v => String(v.id)), 'else'] },
  has_item:     { name: $t('Item vorhanden?'),  group: $t('Items'),     ports: () => ['true', 'false'], produces: 'item' },
  receive_item: { name: $t('Item erhalten'),    group: $t('Items'),     ports: n => n.each || n.slot ? ['out'] : ['out', 'partial'] },
  item_effect:     { name: $t('Item benutzen'),    group: $t('Items'),     ports: () => ['out', 'not_found'], produces: 'hero' },
  identify_item: { name: $t('Item identifizieren'), group: $t('Items'),  ports: () => ['out', 'cancelled'] },
  item_handover:    { name: $t('Item geben'),       group: $t('Items'),     ports: () => ['accepted', 'rejected', 'cancelled'], produces: 'item' },
  remove_item:  { name: $t('Item entfernen'),   group: $t('Items'),     ports: () => ['out', 'not_found'] },
  loot:         { name: $t('Vorrat/Beute (Auswahl)'), group: $t('Items'), ports: () => ['out', 'empty'] },
  set_flag:     { name: $t('Flag setzen'),      group: $t('Welt'),      ports: () => ['out'] },
  counter:      { name: $t('Zähler'),           group: $t('Welt'),      ports: () => ['out'] },
  timer:        { name: $t('Zeitgeber'),        group: $t('Welt'),      ports: () => ['out'] },
  effect:       { name: $t('Auswirkung'),       group: $t('Welt'),      ports: () => ['out'],
                  // Engine cast_spell: der Zaubernde (A97)
                  produces: n => n.target === 'random_one' || (n.target === 'choose' && (n.choose_max ?? 1) <= 1)
                    || (n.stat === 'engine' && n.name === 'cast_spell') ? 'hero' : n.target === 'choose' ? 'heroes' : null },
  combat:       { name: $t('Kampf'),            group: $t('Welt'),      ports: n => String(n.enemies) === '171' ? ['won', 'driven_off', 'fled', 'lost', 'unseen', 'none'] : ['won', 'driven_off', 'fled', 'lost', 'unseen'] },
  shop:         { name: $t('Händler'),          group: $t('Welt'),      ports: () => ['out', 'bought'] },
  hero_screen:  { name: $t('Heldenansicht öffnen'), group: $t('Welt'), ports: () => ['out'] },
  godot_scene:  { name: $t('Godot-Szene'),      group: $t('Ablauf'),    ports: () => ['out'] },
  rest:         { name: $t('Rasten (Schlafen/Lager)'), group: $t('Welt'), ports: n => n.mode === 'camp' ? [] : ['out'] },
  enter_building: { name: $t('Gebäude betreten'), group: $t('Welt'),    ports: () => ['out'] },
  party:        { name: $t('Gruppe (NPC/Held)'), group: $t('Welt'),     ports: () => ['out'] },
  diary:        { name: $t('Tagebuch'),         group: $t('Welt'),      ports: () => ['out'] },
  dialog:       { name: $t('Gespräch'),         group: $t('Welt'),      ports: () => ['out'] },
  travel_to:    { name: $t('Ortswechsel'),      group: $t('Welt'),      ports: () => ['out'] },
  turn_back:    { name: $t('Umkehren (Reise)'), group: $t('Welt'),      ports: () => ['out'] },
  face:         { name: $t('Blickrichtung'),    group: $t('Welt'),      ports: () => ['out'] },
  split_group:  { name: $t('Gruppe teilen'),    group: $t('Welt'),      ports: () => ['out', 'not_split'] },
  join_groups:  { name: $t('Gruppen vereinen'), group: $t('Welt'),      ports: () => ['out'] },
  move_groups:  { name: $t('Gruppen versetzen'), group: $t('Welt'),     ports: () => ['out'] },
  map_change:   { name: $t('Karte ändern'),     group: $t('Welt'),      ports: () => ['out'] },
  media:        { name: $t('Medien/Effekte'),   group: $t('Ablauf'),    ports: () => ['out'] },
  wait:         { name: $t('Echtzeit warten'),  group: $t('Ablauf'),    ports: () => ['timeout', 'interrupt'] },
  input_number: { name: $t('Zahleneingabe'),    group: $t('Ablauf'),    ports: () => ['out', 'cancelled'] },
  input_text:   { name: $t('Texteingabe (Rätsel)'), group: $t('Ablauf'),  ports: () => ['correct', 'wrong', 'cancelled'] },
  comment:      { name: $t('Notiz'),            group: 'Editor',    ports: () => ['out'] },
};

export function portsOf(node, V) { return TYPES[node.type].ports(node, V); }

export function producesOf(node) {
  const p = TYPES[node.type].produces;
  return typeof p === 'function' ? p(node) : (p || null);
}

export function portLabel(node, port, V) {
  if (node.type === 'random' && node.mode !== 'each_hero') {
    if (port === 'else') return `sonst (${Math.max(0, 100 - node.branches.reduce((s, b) => s + (+b.percent || 0), 0))} %)`;
    const b = node.branches.find(x => x.id === port);
    return b ? `${b.percent} %` : port;
  }
  if (node.type === 'sequence') {
    const i = node.branches.findIndex(b => b.id === port);
    if (i < 0) return port;
    const last = i === node.branches.length - 1;
    return $t('{0}. Mal{1}{2}', i + 1, last ? (node.after_last === 'loop' ? $t(', dann von vorn') : $t(' und danach')) : '', node.branches[i].stay ? ' (bleibt)' : '');
  }
  if (node.type === 'topics' && port !== 'unknown') {
    const e = node.entries.find(x => x.id === port);
    return e ? topicName(V, e.topic) : port;
  }
  if (node.type === 'switch' && port !== 'else') {
    const v = (V.world[node.dimension] || []).find(x => String(x.id) === port);
    return v ? v.name : port;
  }
  return PORT_LABEL[port] || port;
}

const defaultQuery = () => ({ op: 'any', terms: [{ item: null, count: 1 }] });

export function defaultsFor(type, category, V) {
  const D = V.R.defaults;
  switch (type) {
    case 'start':
      if (category === 'static') return { repeat: 'once' };
      if (category === 'camp_night') return { repeat: 'once', camp_phase: 'night', routes: [], routes_not: [] };
      if (category === 'local_random') return { repeat: 'always', trigger: { chance: 5, hidden_check: null, fire_on: 'success' } };
      if (V.mode === 'dsa') return category === 'overland_random'
        ? { repeat: 'always', trigger: { chance: 0.5, hidden_check: null, fire_on: 'success' }, landscapes: [], routes: [], routes_not: [] }
        : { repeat: 'always', trigger: { chance: 5, hidden_check: null, fire_on: 'success' } };
      return { repeat: 'always', trigger: { chance: 5, hidden_check: null, fire_on: 'success' }, location: 'any',
               biome: [], biome_not: [], weather: [], temperature: [], wind: [], routes: [], routes_not: [] };
    case 'dialog_start': return V.mode === 'dsa' ? { name: '', portrait: { file: 'HEADS.NVF', index: 0 }, tolerance: null } : { name: '', portrait: '', tolerance: null };
    case 'topics': return { entries: allTopicEntries(V) };
    case 'answers': return { options: [{ id: 'a1', text: '', requires: null, unavailable: 'hide', once: false }] };
    case 'common_answer': return { list: 'true', topic: '' };
    case 'answer_toggle': return { option: '', value: true };
    case 'speaker': return V.mode === 'dsa' ? { name: '', portrait: { file: 'HEADS.NVF', index: 0 } } : { name: '', portrait: '' };
    case 'learn_topic': return { topic: V.topics[0]?.id ?? '', value: true };
    case 'sequence': return { branches: [{ id: 's1' }, { id: 's2' }], after_last: 'repeat_last' };
    case 'text': return { text: '' };
    case 'mc': return { options: [{ id: 'o1', text: '', requires: null, unavailable: 'hide' }, { id: 'o2', text: '', requires: null, unavailable: 'hide' }] };
    case 'random': return { mode: 'once', branches: [{ id: 'b1', percent: 50 }], percent: 5 };
    case 'jump': return { event: null };
    case 'hero_screen': return { ref: null, confirm: true, confirm_text: '' };
    case 'godot_scene': return { scene: '', counter: '' };
    case 'rest': return { mode: 'sleep', hours: 8, quality: 0 };
    case 'identify_item': return { mode: 'choose', ref: null };
    case 'end': return { result: 'done' };
    case 'hidden_check': return { check: { kind: 'skill', id: D.perception, modifier: 0 }, performer: 'best', select_by: null, success_rule: 'any' };
    case 'check': return { check: { kind: 'skill', id: D.stealth, modifier: 0 }, mode: 'single', max_heroes: 7, max_attempts: null };
    case 'select_hero': return { mode: 'first', by: null, exclude_ref: null, sex: 'any', classes: [], ref: null };
    case 'each_hero': return { exclude_ref: null, sex: 'any', classes: [] };
    case 'if': return { combine: 'and', conditions: [{ kind: 'time_of_day', values: [] }] };
    case 'switch': return { dimension: 'time_of_day' };
    case 'has_item': return { query: defaultQuery() };
    case 'receive_item': return { item: null, count: 1 };
    case 'item_handover': return { accept: null, consume: true };
    case 'remove_item': return { source: 'query', query: defaultQuery(), ref: null, count: 1 };
    case 'loot': return { stock: '', persistent: true, items: [{ item: null, count: 1 }] };
    case 'set_flag': return { flag: '', value: true };
    case 'counter': return { counter: '', op: 'add', value: 1 };
    case 'timer': return { timer: '', minutes: '120' };
    case 'item_effect': return { item: null };
    case 'face': return { mode: 'set', dir: 0 };
    case 'effect': return { target: 'party', ref: null, stat: D.life, amount: '-1', status: null };
    case 'combat': return { enemies: '', can_flee: true };
    case 'shop': return { shop: '' };
    case 'enter_building': return { building: '' };
    case 'party': return { action: 'join', npc: '' };
    case 'diary': return { action: 'add', entry_id: '', text: '' };
    case 'dialog': return { dialog: '', partner: '' };
    case 'travel_to': return { who: 'party', ref: null, location: '', x: 0, y: 0, dir: null, special: '' };
    case 'turn_back': return {};
    case 'split_group': return { who: 'ref', ref: null, with_guest: false, keep_able: false, move: false, location: '', x: 0, y: 0, dir: null };
    case 'join_groups': return { field: false, x: 0, y: 0 };
    case 'move_groups': return { which: 'others', from: '', x: 0, y: 0 };
    case 'map_change': return { location: '', x: 0, y: 0, change: 'tile', value: '' };
    case 'media': return { kind: 'image', file: '', index: 0 };
    case 'wait': return { seconds: 4.4 };
    case 'input_number': return { counter: '', min: '0', max: '' };
    case 'input_text': return { answers: [], match: 'exact', attempts: 1, max_length: 20 };
    case 'comment': return { text: '' };
  }
  throw new Error($t('Unbekannter Knotentyp ') + type);
}

// Name einer Person (Gesprächsbeginn, Sprecherwechsel): eigener Text oder Verweis auf den Originaltext (DSA, name_ref)
export const speakerName = n => refList(n.name_ref).length ? displayText({ text_ref: n.name_ref }) : (n.name || '');

// Stichwortliste: Eintrag je Stichwort. DSA: Fragemenü-Regel des Originals (topics.json „menu“) –
// Themen 0–41 sind immer fragbar, spätere erst, wenn freigeschaltet. Mireth: nur bekannte Stichwörter.
export function topicEntry(t, id, V) {
  return { id, topic: t.id, visible: V.mode === 'dsa' && t.menu !== 'unlock' ? 'always' : 'known', requires: null };
}
export function allTopicEntries(V, taken = []) {
  const used = new Set(taken.map(e => e.topic));
  let nr = Math.max(0, ...taken.map(e => parseInt(String(e.id).slice(1), 10) || 0));
  return V.topics.filter(t => !used.has(t.id)).map(t => topicEntry(t, 'k' + (++nr), V));
}
export const topicName = (V, id) => V.topics.find(t => t.id === id)?.name ?? (id ? `? (${id})` : '?');

export function defaultCondition(kind, V) {
  if (WORLD_LIST_CONDS.includes(kind)) return { kind, values: [] };
  switch (kind) {
    case 'snow_cover': return { kind, value: true };
    case 'stat': return { kind, stat: { kind: 'attribute', id: 'courage' }, who: 'best', op: '>=', value: V.mode === 'dsa' ? 12 : 60 };
    case 'flag': return { kind, flag: '', value: true };
    case 'counter': return { kind, counter: '', op: '>=', value: 1 };
    case 'clock': return { kind, from: '07:00', to: '19:00' };
    case 'travel_phase': return { kind, values: ['start'] };
    case 'travel_from': return { kind, values: [] };
    case 'god_favor': return { kind, god: V.gods[0]?.id ?? 1, op: '>=', value: 0 };
    case 'engine': return { kind, name: '', args: [], value: true };
    case 'companion': return { kind, companion: V.companions[0]?.id ?? '', state: 'present', value: true };
    case 'timer': return { kind, timer: '', value: true };
    case 'party_mark': return { kind, mark: '', value: true };
    case 'field': return { kind, fields: '' };
    case 'forced_march': return { kind, value: true };
    case 'rule_option': return { kind, option: '', value: true };
    case 'movement': return { kind, values: ['backward'] };
    case 'given_item': return { kind, ref: null, item: null, value: true };
    case 'container': return { kind, container: 'chest', id: '', items: [], op: 'all', value: true };
    case 'check_result': return { kind, ref: null, what: 'all_failed', value: true };
    case 'status': return { kind, status: V.statuses[0]?.id ?? '', who: 'any', ref: null, value: true };
    case 'item': return { kind, query: defaultQuery(), value: true };
    case 'equipped': return { kind, mode: 'talent', talent: V.R.defaults.weaponTalent, item: null, group: null, who: 'any', value: true };
    case 'money': case 'party_size': return { kind, op: '>=', value: 1 };
    case 'measure': return { kind, who: 'best', op: '>=', value: 61 };
    case 'nutrition': return { kind, who: 'worst', op: '>=', value: 3 };
    case 'trait': return { kind, trait: V.traits[0]?.id ?? '', value: true };
    case 'quality': return { kind, ref: null, op: '>=', value: 2 };
    case 'class': case 'people': return { kind, values: [], value: true };
    case 'topic': return { kind, topic: V.topics[0]?.id ?? '', value: true };
  }
  return { kind };
}

// Voraussetzung einer MC-Antwort: null oder { combine, conditions } (früher eine einzelne Bedingung)
export function normalizeRequires(r) {
  if (!r) return null;
  if (r.conditions) return r;
  return { combine: 'and', conditions: [r] };
}

// ------------------------------------------------------------ Beschreibungen

export const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

export function statName(stat, V) {
  if (!stat || stat.kind === '?') return '?';
  const list = V.lists[stat.kind] || [];
  const e = list.find(x => String(x.id) === String(stat.id));
  return e ? e.name : `? (${stat.kind} ${stat.id})`;
}

export const modText = m => (+m ? ` ${+m > 0 ? '+' : '−'}${Math.abs(+m)}` : '');

export function checkText(c, V) {
  if (!c) return '?';
  if (c.kind === '?') return '?';
  const dir = c.kind === 'ocean_against' ? $t(' (gegen {0} Wert)', c.direction === 'low' ? 'niedrigen' : 'hohen') : '';
  const mr = (c.add_mr ? ' + MR' : '') + (c.at_zero ? $t(' (knapp reicht)') : '') + (c.modifier_expr ? ` + (${c.modifier_expr})` : '');
  const oc = c.ocean_modifier ? $t(' · OCEAN: {0}', statName({ kind: 'ocean', id: c.ocean_modifier }, V)) : '';
  const only = c.require_groups?.length ? $t(' (nur mit {0})', c.require_groups.map(g => groupName(g, V)).join(' oder ')) : '';
  return `${statName(c, V)}${dir}${modText(c.modifier)}${mr}${oc}${only}`;
}

export const groupName = (g, V) => (V.itemGroups.find(x => x.id === g) || { name: g }).name;
export const listName = (list, id) => ((list || []).find(x => String(x.id) === String(id)) || { name: id ?? '?' }).name;

function listNames(values, list) {
  if (!values || !values.length) return '—';
  return values.map(v => listName(list, v)).join(', ');
}

export function itemName(id, V) {
  if (id === '?') return '?';
  const it = V.itemById.get(String(id));
  return it ? `${it.name} [${it.id}]` : (id == null ? $t('(kein Item)') : `? [${id}]`);
}

export function queryText(q, V) {
  if (!q || !q.terms || !q.terms.length) return $t('(leer)');
  const t = q.terms.map(term => {
    const n = (term.count > 1 || typeof term.count === 'string' ? `${term.count}× ` : '') + (term.magic === true ? $t('magisch: ') : term.magic === false ? $t('nicht magisch: ') : '');
    if (term.group) return $t('{0}Gruppe {1}', n, groupName(term.group, V));
    if (term.item == null && !term.type && term.magic != null) return $t('{0}irgendein Gegenstand', n).replace(': irgendein', ', irgendein');
    if (term.type) {
      const ty = V.itemTypes.find(x => x.id === term.type);
      const sub = term.subtype && ty ? (ty.subtypes.find(s => s.id === term.subtype) || { name: term.subtype }).name : null;
      return $t('{0}Typ {1}{2}', n, ty ? ty.name : term.type, sub ? ' / ' + sub : '');
    }
    return n + itemName(term.item, V);
  });
  return t.join(q.op === 'all' ? ' UND ' : ' ODER ');
}

export function requiresText(r, V) {
  const g = normalizeRequires(r);
  if (!g) return '';
  return g.conditions.map(c => conditionText(c, V)).join(g.combine === 'or' ? ' ODER ' : ' UND ');
}

// Filter von „Item entfernen“ (EventItems in Godot) als Text
export function filterText(f) {
  if (!f) return '?';
  const parts = [];
  if (f.magic === 'magic') parts.push($t('magisch')); else if (f.magic === 'nonmagic') parts.push($t('nicht magisch'));
  const KIND = { food: $t('Nahrung'), armour: $t('Rüstung'), weapon: $t('Waffe'), consumable: $t('Gift/Kraut/Trank'), other: $t('Übriges') };
  if (f.kinds?.length) parts.push(f.kinds.map(k => KIND[k] || k).join(', '));
  if (f.slots && f.slots !== 'all') parts.push({ body: $t('am Körper'), backpack: $t('im Rucksack'), hands: $t('in den Händen') }[f.slots]);
  if (f.keep_slots?.length) parts.push($t('außer ') + f.keep_slots.join(', '));
  if (f.keep_slots_female?.length) parts.push($t('Heldinnen auch außer ') + f.keep_slots_female.join(', '));
  if (f.except_items?.length) parts.push($t('nicht Item ') + f.except_items.join(', '));
  if (f.keep_first_weapon) parts.push($t('erste Waffe bleibt'));
  if (f.keep_personal) parts.push($t('Persönliches bleibt'));
  if (+f.chance_after_first > 0) parts.push($t('erstes Stück immer, weitere {0} %', f.chance_after_first));
  return parts.join(', ') || $t('alles');
}

export function conditionText(c, V) {
  if (!c) return '';
  const K = conditionKinds(V);
  if (c.kind === '?') return $t('? (nicht umgewandelt)');
  if (WORLD_LIST_CONDS.includes(c.kind)) return `${K[c.kind] || c.kind}: ${listNames(c.values, V.world[c.kind])}`;
  switch (c.kind) {
    case 'snow_cover': return c.value ? $t('Schneedecke liegt') : $t('keine Schneedecke');
    case 'stat': return `${statName(c.stat, V)} (${c.who === 'ref' ? $t('Held aus ') + (c.ref || '?') : c.who === 'refs' ? $t('Summe aus ') + (c.refs || []).join(' + ') : STAT_WHO[c.who]}) ${c.op} ${c.value}`;
    case 'flag': return $t('Flag „{0}“ {1}', c.flag, c.value ? $t('gesetzt') : $t('nicht gesetzt'));
    case 'counter': return $t('Zähler „{0}“ {1} {2}', c.counter, c.op, c.value);
    case 'clock': return $t('Uhrzeit {0} – {1}', c.from, c.to);
    case 'travel_phase': return $t('Reisephase: {0}', listNames(c.values, TRAVEL_PHASES));
    case 'travel_from': return $t('aus Richtung Kreuzung {0}', (c.values || []).join(', ') || '—');
    case 'god_favor': return $t('Götterstimmung {0} {1} {2}', listName(V.gods, c.god), c.op, c.value);
    case 'companion': {
      const who = c.companion === 'any' ? $t('ein Begleiter{0}', c.except?.length ? $t(' außer ') + c.except.map(x => listName(V.companions, x)).join(', ') : '') : listName(V.companions, c.companion);
      return `${c.value ? '' : 'NICHT: '}${who} ${COMPANION_STATES[c.state || 'present']}`;
    }
    case 'timer': return $t('Zeitgeber „{0}“ {1}', c.timer, c.value ? $t('läuft') : 'abgelaufen');
    case 'party_mark': return $t('Gruppe {0} das Merkmal „{1}“', c.value ? 'hat' : $t('hat nicht'), c.mark);
    case 'field': return $t('Auslösendes Feld: {0}', c.fields || '?');
    case 'forced_march': return c.value ? $t('Eilmarsch an') : $t('kein Eilmarsch');
    case 'rule_option': return $t('Regelvariante {0} {1}', esc(c.option || '?'), c.value ? $t('an (wie DSA2)') : 'aus');
    case 'movement': return $t('Schritt {0}', (c.values || []).map(v => v === 'backward' ? $t('rückwärts') : $t('vorwärts')).join(' oder '));
    case 'given_item': return $t('{0}Gegeben in {1}: {2}', c.value ? '' : 'NICHT: ', c.ref || '?', c.item != null ? itemName(c.item, V) : $t('Wert {0} {1} H', c.op || '>', c.price ?? 0));
    case 'container': return `${c.value ? '' : 'NICHT: '}${c.container === 'chest' ? 'Truhe' : 'Vorrat'} ${c.id || '?'}: ${(c.items || []).map(i => itemName(i, V)).join(', ')} ${c.op === 'any_missing' ? $t('– eines fehlt') : $t('– alle da')}`;
    case 'check_result': return $t('{0}Probe {1}: {2}', c.value ? '' : 'NICHT: ', c.ref || '?', CHECK_RESULTS[c.what] || c.what);
    case 'status': {
      const who = c.who === 'ref' ? $t('Held aus {0}', c.ref || '?') : STATUS_WHO[c.who];
      return `${who}: ${c.value ? '' : 'NICHT '}${listName(V.statuses, c.status)}`;
    }
    case 'item': return `${c.value ? '' : 'NICHT: '}${queryText(c.query, V)}${c.ref ? $t(' (bei Held aus {0})', c.ref) : ''}`;
    case 'engine': return $t('{0}Engine: {1}({2})', c.value ? '' : 'NICHT: ', c.name || '?', (c.args || []).join(', '));
    case 'equipped': {
      const what = c.mode === 'item' ? itemName(c.item, V)
        : c.mode === 'group' ? $t('Gruppe {0}', groupName(c.group, V))
        : $t('Talent {0}', listName(V.weaponTalents, c.talent));
      return $t('{0}{1} hat ausgerüstet: {2}', c.value ? '' : 'NICHT: ', EQUIPPED_WHO[c.who] || '', what);
    }
    case 'money': return $t('Geld {0} {1} {2}', c.op, c.value, V.R.money.unit);
    case 'party_size': return $t('Gruppengröße {0} {1}', c.op, c.value);
    case 'measure': return $t('Maß ({0}) {1} {2}', STAT_WHO[c.who], c.op, c.value);
    case 'nutrition': return $t('Ernährungsstufe ({0}) {1} {2}', STAT_WHO[c.who], c.op, c.value);
    case 'trait': return $t('{0}Kniff {1}', c.value ? '' : 'NICHT: ', listName(V.traits, c.trait));
    case 'quality': return $t('QS der Probe {0} {1} {2}', c.ref || '?', c.op, c.value);
    case 'class': return `${c.value ? '' : 'NICHT: '}${K.class}: ${listNames(c.values, V.classes)}`;
    case 'people': return `${c.value ? '' : 'NICHT: '}${K.people}: ${listNames(c.values, V.peoples)}`;
    case 'topic': return $t('Stichwort „{0}“ {1}', topicName(V, c.topic), c.value ? 'bekannt' : 'unbekannt');
  }
  return c.kind;
}

function autoSuccessText(node, V) {
  const a = node.auto_success;
  if (!a) return '';
  const wer = a.classes?.length ? listNames(a.classes, V.classes) : $t('alle');
  const mit = a.items?.length ? $t(' mit {0}', a.items.map(i => V.itemById?.get(String(i))?.name ?? i).join('/')) : '';
  return `<br><span class="dim">${$t('ohne Probe: {0}{1}', esc(wer), esc(mit))}${a.rule ? $t(' (aus mit {0})', esc(a.rule)) : ''}</span>`;
}

function hiddenCheckDisplay(node) {
  return node.display === 'failed_notice' ? $t('<br><span class="dim">Anzeige: nur Hinweis, wer nicht bestanden hat</span>') : '';
}

function hiddenCheckText(h, V) {
  const sel = h.select_by && (h.performer === 'best' || h.performer === 'worst') ? ` (nach ${statName(h.select_by, V)})` : '';
  const ex = h.exclude_ref ? $t(', nicht der aus {0}', esc(h.exclude_ref)) : '';
  let rule = '';
  if (h.performer === 'all' || h.performer === 'random_some') {
    rule = h.success_rule === 'count' ? $t(' · Erfolg, wenn {0} {1} {2}', COUNT_WHAT[h.count?.what] || '?', h.count?.op, esc(h.count?.value)) : ` · ${SUCCESS_RULES[h.success_rule]}`;
  }
  const who = h.performer === 'ref' ? $t('derselbe Held wie in <b>{0}</b>', esc(h.ref || '?')) : PERFORMERS[h.performer];
  return `${esc(checkText(h.check, V))} <span class="dim">[${V.R.checkKinds[h.check?.kind] || h.check?.kind || ''}]</span><br>${who}${sel}${ex}${rule}`;
}

// Hebt Platzhalter wie {hero:check_1} im Text hervor.
export function richText(t) {
  return esc(t).replace(/\{(hero|item|companion|heroes|count|value|calc|text|sex|plural):([^}:]+)(:[^}]*)?\}/g, '<span class="ph">{$1:$2$3}</span>')
    .replace(/%s|%d/g, '<span class="ph">$&</span>');
}

// Text eines Knotens/einer Antwort mit Herkunftshinweis bei Verweisen auf Originaltexte
export function textHtml(obj) {
  const refs = refList(obj?.text_ref);
  const t = displayText(obj);
  if (!t) return '<i class="dim">' + $t('(leer)') + '</i>';
  const args = obj.text_args?.length ? `<div class="dim">%s = ${esc(obj.text_args.join(', '))}</div>` : '';
  const title = obj.title_ref ? $t('<div class="dim">Titel: {0}</div>', esc(displayText({ text_ref: obj.title_ref }))) : '';
  return title + richText(t) + (refs.length ? `<div class="ref">📜 ${esc(refLabel(refs))}</div>` : '') + args;
}

export function summaryHtml(node, V, category, file) {
  switch (node.type) {
    case 'start': {
      const out = [`<b>${REPEAT[node.repeat] || ''}</b>`];
      if (node.trigger) {
        const t = [];
        if (node.trigger.chance != null && node.trigger.chance !== '') t.push(`${node.trigger.chance} %`);
        if (node.trigger.hidden_check) t.push($t('verdeckte Probe: {0} → auslösen bei {1}', hiddenCheckText(node.trigger.hidden_check, V), node.trigger.fire_on === 'failure' ? $t('Misslingen') : $t('Gelingen')));
        out.push($t('Auslöser: ') + (t.join(' · ') || '—'));
      }
      if (node.where) out.push($t('Ort: {0}', esc(node.where)));
      if (category === 'overland_random' && V.mode === 'mireth') {
        out.push($t('Ort: {0}', LOCATIONS[node.location]));
        if (node.biome?.length) out.push($t('nur Biome: {0}', esc(listNames(node.biome, V.world.biome))));
        if (node.biome_not?.length) out.push($t('nicht Biome: {0}', esc(listNames(node.biome_not, V.world.biome))));
        if (node.weather?.length) out.push($t('nur Wetter: {0}', esc(listNames(node.weather, V.world.weather))));
        if (node.temperature?.length) out.push($t('nur Temperatur: {0}', esc(listNames(node.temperature, V.world.temperature))));
        if (node.wind?.length) out.push($t('nur Wind: {0}', esc(listNames(node.wind, V.world.wind))));
        if (node.routes?.length) out.push($t('nur Strecken: {0}', esc(node.routes.join(', '))));
        if (node.routes_not?.length) out.push($t('nicht Strecken: {0}', esc(node.routes_not.join(', '))));
      }
      if (category === 'camp_night') {
        out.push(node.camp_phase === 'morning' ? $t('nach dem Aufwachen') : $t('nachts im Lager'));
        if (node.routes?.length) out.push($t('Lagerstrecken: {0}', esc(node.routes.join(', '))));
        if (node.routes_not?.length) out.push($t('nicht Strecken: {0}', esc(node.routes_not.join(', '))));
      }
      if (category === 'overland_random' && V.mode === 'dsa') {
        out.push(node.landscapes?.length ? $t('Landschaften: {0}', esc(listNames(node.landscapes, V.world.landscape))) : $t('alle Landschaften'));
        if (node.routes?.length) out.push($t('nur Strecken: {0}', esc(node.routes.join(', '))));
        if (node.routes_not?.length) out.push($t('nicht Strecken: {0}', esc(node.routes_not.join(', '))));
      }
      return out.join('<br>');
    }
    case 'speaker': case 'dialog_start': {
      const pic = node.portrait && typeof node.portrait === 'object' ? `${node.portrait.file} #${node.portrait.index}` : node.portrait;
      const name = speakerName(node);
      if (node.type === 'speaker') return (name ? `<b>${esc(name)}</b>` : $t('<span class="dim">Name bleibt</span>')) + (pic ? `<div class="dim">🖼 ${esc(pic)}</div>` : $t('<div class="dim">Porträt bleibt</div>'));
      return `<b>${esc(name || $t('(ohne Namen)'))}</b>` + (node.name_ref ? `<div class="ref">📜 ${esc(refLabel(node.name_ref))}</div>` : '') + (pic ? `<div class="dim">🖼 ${esc(pic)}</div>` : '') +
        (node.tolerance != null ? $t('<div class="dim">Geduld (TOLERANCE) {0}</div>', node.tolerance) : '') +
        (node.dsa ? `<div class="dim">${esc([node.dsa.tlk, node.dsa.number != null ? $t('Gespräch 0x') + node.dsa.number.toString(16) : '', node.dsa.callback ? $t('Rückruf ') + node.dsa.callback : ''].filter(Boolean).join(' · '))}</div>` : '') +
        (node.where ? `<div class="dim">${esc(node.where)}</div>` : '');
    }
    case 'topics': {
      const known = node.entries.filter(e => e.visible === 'known').length;
      return $t('{0} Stichwörter{1}', node.entries.length, known ? $t('<div class="dim">davon {0} erst, wenn bekannt</div>', known) : '');
    }
    case 'answers': return '';
    case 'common_answer': return `${esc(COMMON_LISTS[node.list] || node.list)}${node.topic ? $t('<div class="dim">Thema: {0}</div>', esc(topicName(V, node.topic))) : ''}`;
    case 'answer_toggle': return $t('Antwort <b>{0}</b> {1}', esc(node.option || '?'), node.value ? $t('freischalten') : $t('sperren'));
    case 'learn_topic': return `„${esc(topicName(V, node.topic))}“ ${node.value ? 'lernen' : $t('vergessen')}`;
    case 'sequence': return $t('beim 1., 2. … Mal ein anderer Zweig<br><span class="dim">{0}</span>', esc(SEQUENCE_AFTER[node.after_last] || ''));
    case 'text': return textHtml(node) + (node.image ? `<div class="dim">🖼 ${esc(typeof node.image === 'object' ? `${node.image.file} #${node.image.index}` : node.image)}</div>` : '');
    case 'diary': return (node.action === 'remove' ? $t('Eintrag <b>{0}</b> löschen', esc(node.entry_id || '?'))
      : textHtml(node) + (node.entry_id ? $t('<div class="dim">Kennung: {0}</div>', esc(node.entry_id)) : ''));
    case 'comment': return richText(node.text) || '<i class="dim">' + $t('(leer)') + '</i>';
    case 'hidden_check': return hiddenCheckText(node, V) + hiddenCheckDisplay(node) + autoSuccessText(node, V);
    case 'each_hero': {
      const f = heroFilterText(node, V);
      return $t('jeder verfügbare Held') + (f ? `<br>nur: ${esc(f)}` : '') + (node.exclude_ref ? $t('<br>nicht der aus {0}', esc(node.exclude_ref)) : '');
    }
    case 'select_hero': {
      const by = (node.mode === 'best' || node.mode === 'worst') ? (node.by_check ? $t(' beim Wurf von {0}', esc(node.by_check)) : ` in ${esc(statName(node.by, V))}`) : '';
      const f = heroFilterText(node, V);
      const tries = (node.tries || []).map((t, i) => `${i + 1}. ${esc(heroFilterText(t, V) || 'beliebig')}`).join('<br>');
      return `${node.mode === 'ref' ? $t('derselbe wie ') + esc(node.ref || '?') : node.mode === 'nth' ? `${node.index ?? '?'}. verfügbarer Held` : SELECT_MODES[node.mode]}${by}` +
        (f ? `<br>nur: ${esc(f)}` : '') + (tries ? $t('<br>der Reihe nach:<br>{0}', tries) : '') + (node.exclude_ref ? $t('<br>nicht der aus {0}', esc(node.exclude_ref)) : '');
    }
    case 'check': return `${esc(checkText(node.check, V))} <span class="dim">[${V.R.checkKinds[node.check?.kind] || node.check?.kind || ''}]</span><br>` +
      (node.mode === 'multiple' ? $t('mehrere Helden, jeder einmal (max. {0})', node.max_heroes)
        : node.mode === 'repeat' ? $t('mehrere Versuche, auch derselbe Held (max. {0})', node.max_attempts ?? 'unbegrenzt') : $t('ein Held')) +
      (node.modifier_step ? $t('<br>Zuschlag je Versuch {0}', modText(node.modifier_step)) : '') + autoSuccessText(node, V);
    case 'if': return (node.conditions || []).map(c => esc(conditionText(c, V))).join(`<br><b>${node.combine === 'or' ? 'ODER' : 'UND'}</b> `) || '—';
    case 'switch': return `nach ${V.R.switchDims[node.dimension] || node.dimension}`;
    case 'random': return node.mode === 'each_hero' ? $t('Für jeden Helden: {0} % Treffer', node.percent ?? 0) : $t('Zufallswurf');
    case 'has_item': return esc(queryText(node.query, V));
    case 'receive_item': return esc(`${node.count != 1 ? node.count + '× ' : ''}${itemName(node.item, V)}`) +
      (node.slot ? $t('<br>jeder angelegt auf {0}', esc(node.slot)) : node.each ? $t('<br>jeder Held') : '') + (node.sex && node.sex !== 'any' ? (node.sex === 'female' ? $t(' (Heldinnen)') : $t(' (Helden)')) : '');
    case 'item_effect': return $t('Erster Held mit {0} benutzt ihn', esc(itemName(node.item, V)));
    case 'timer': return $t('Zeitgeber „{0}“ := {1} Min.', esc(node.timer || '?'), esc(node.minutes));
    case 'face': return node.mode === 'random' ? $t('zufällige Blickrichtung') : node.mode === 'turn' ? $t('drehen um {0} × 90°', node.dir) : $t('Blick {0}', 'NOSW'[node.dir] ?? '?');
    case 'item_handover': return (node.accept ? 'akzeptiert: ' + esc(queryText(node.accept, V)) : $t('beliebiges Item')) + `<br>${node.consume ? $t('wird abgegeben') : $t('wird nur gezeigt')}` +
      (node.consume_rejected ? $t('<br>auch Abgelehntes ist weg') : '') + (node.hero_ref ? $t('<br>aus dem Gepäck von {0}', esc(node.hero_ref)) : '');
    case 'loot': return `${node.persistent ? 'Vorrat' : 'Beute'} „${esc(node.stock || '?')}“:<br>` +
      (node.items || []).map(i => esc(`${i.count}× ${itemName(i.item, V)}`)).join('<br>');
    case 'remove_item': return (node.source === 'ref' ? $t('Item aus <b>{0}</b>', esc(node.ref || '?')) : node.source === 'filter' ? $t('alles mit Filter: {0}', esc(filterText(node.filter)))
      : esc(queryText(node.query, V)) + (node.count === 'all' ? ' (alle)' : node.count > 1 ? ` (${node.count}×)` : '')) +
      (node.hero_ref ? $t('<br>bei Held aus {0}', esc(node.hero_ref)) : '') + (node.to && node.to !== 'destroy' ? `<br>→ ${REMOVE_TO[node.to]} ${esc(node.to_id || '')}` : '');
    case 'set_flag': return `„${esc(node.flag)}“ ${node.value === true ? $t('setzen') : node.value === false ? $t('löschen') : ':= ' + esc(node.value)}`;
    case 'counter': return `„${esc(node.counter)}“ ${node.op === 'set' ? ':=' : '+='} ${esc(node.value)}` + (node.hero_ref ? $t(' <span class="dim">(Werte von {0})</span>', esc(node.hero_ref)) : '') +
      (node.min != null || node.max != null ? $t('<br><span class="dim">Grenzen {0} … {1}</span>', node.min ?? '–', node.max ?? '–') : '');
    case 'effect': return effectText(node, V);
    case 'combat': return `${V.mode === 'dsa' ? $t('Kampf Nr.') : 'Gegner:'} ${esc(node.enemies || '?')}` +
      (node.enemy_count ? $t('<br>Gegnerzahl: {0}', esc(node.enemy_count)) : '') +
      (node.groups?.length ? '<br>' + node.groups.map(g => esc($t('{0} × Monster {1}', g.count, g.monster) + (g.band ? $t(' · Abstand {0}', g.band) : '') + (g.round ? $t(' · ab Runde {0}', g.round) : '') + (g.chance != null ? ` · ${g.chance} %` : '') + (g.roll ? $t(' (Wurf {0})', g.roll) : ''))).join('<br>') + (node.groups.some(g => g.chance != null) ? $t('<br><span class="dim">kommt keine Gruppe zustande: Ausgang „kein Kampf“</span>') : '') : '') + (node.ambush ? $t('<br>Überraschung') : '') + (node.fight_param ? $t('<br>Kampfparameter {0}', node.fight_param) : '') + (node.can_flee ? '' : $t('<br>keine Flucht möglich')) + (node.solo_ref ? $t('<br>nur Held aus {0} kämpft', esc(node.solo_ref)) : '');
    case 'shop': return node.shop === 'custom' ? $t('eigener Laden {0}: {1}, Schwelle {2}, +{3} % / +{4} %', esc(node.number ?? ''), esc(node.kind || 'general'), esc(node.threshold ?? 0), esc(node.markup ?? 0), esc(node.food_markup ?? 0)) : $t('Sortiment: {0}', esc(node.shop || '?'));
    case 'enter_building': return $t('Betritt {0}', esc(buildingLabel(node.building)));
    case 'party': return node.action === 'hero_leave' ? $t('Held aus {0} verlässt die Gruppe{1}', esc(node.ref || '?'), node.take_money ? $t(' (nimmt seinen Geldanteil mit)') : '')
      : node.action === 'hero_away' ? $t('Held aus {0} geht vorübergehend ({1})', esc(node.ref || '?'), esc(node.key || '?'))
      : node.action === 'hero_return' ? (node.key ? $t('{0} kehrt zurück', esc(node.key)) : $t('Alle Fortgegangenen kehren zurück'))
      : node.action === 'mark' ? $t('Gruppenmerkmal „{0}“ {1}', esc(node.key || '?'), node.value === false ? $t('löschen') : $t('setzen'))
      : `${node.npc === 'any' ? $t('Der Begleiter') + (node.except?.length ? ' (außer ' + node.except.map(x => listName(V.companions, x)).join(', ') + ')' : '') : esc(listName(V.companions, node.npc) || '?')} ${node.action === 'join' ? $t('tritt bei') : $t('verlässt die Gruppe')}`;
    case 'dialog': return $t('Gespräch {0}{1}', esc(node.dialog || '?'), node.partner ? ' mit ' + esc(node.partner) : '');
    case 'travel_to': {
      const who = node.who === 'ref' ? $t('Held aus {0} (als eigene Gruppe)', esc(node.ref || '?')) : $t('Gruppe');
      const where = node.special ? esc(node.special) : `${esc(listName(V.world.location, node.location) || '?')} (${node.x}, ${node.y})${node.dir != null ? $t(' Blick ') + 'NOSW'[node.dir] : ''}`;
      return `${who} → ${where}`;
    }
    case 'turn_back': return $t('Die Gruppe kehrt um.');
    case 'split_group': {
      const who = { ref: $t('Held aus {0}', esc(node.ref || '?')), unfit: $t('alle nicht verfügbaren Helden'), each: $t('jeder Held einzeln') }[node.who] || '?';
      const extra = [node.with_guest ? $t('mit dem Gast') : '', node.keep_able ? $t('nur, solange danach noch jemand handeln kann') : ''].filter(Boolean).join(', ');
      const where = node.move ? `<br>→ ${esc(node.location || $t('aktuelle Karte'))} (${node.x}, ${node.y})${node.dir != null ? $t(' Blick ') + 'NOSW'[node.dir] : ''}` : '';
      return $t('{0} als eigene Gruppe{1}{2}', who, extra ? ' (' + extra + ')' : '', where);
    }
    case 'join_groups': return $t('Gruppen am selben Ort vereinen{0}', node.field ? $t(' und die auf ({0}, {1})', node.x, node.y) : '');
    case 'move_groups': return $t('{0} auf {1} → ({2}, {3})', node.which === 'all' ? $t('Alle Gruppen') : $t('Andere Gruppen'), esc(node.from || '?'), node.x, node.y);
    case 'map_change': return `${esc(node.location || $t('aktuelle Karte'))} ${node.at === 'trigger' ? $t('(auslösendes Feld)') : `(${node.x}, ${node.y})`}: ${esc(node.change)} ${esc(node.value)}` +
      (node.from != null && node.from !== '' ? $t('<br><span class="dim">nur auf {0}–+3, gleiche Drehung</span>', esc(node.from)) : '');
    case 'wait': return $t('{0} s warten (Klick/Taste unterbricht)', node.seconds);
    case 'identify_item': return { choose: $t('Spieler wählt Held und Gegenstand'), ref: $t('Gegenstand aus {0}', esc(node.ref || '?')), hero: $t('alles von Held aus {0}', esc(node.ref || '?')), party: $t('alles aller Helden') }[node.mode] || '?';
    case 'rest': return node.mode === 'camp' ? $t('Lager aufschlagen (Ereignis endet)') : $t('{0} Std. schlafen, Qualität {1}', esc(node.hours), esc(node.quality ?? 0));
    case 'godot_scene': return `${esc(node.scene || '?')}${node.counter ? $t('<br><span class="dim">Ergebnis → {0}</span>', esc(node.counter)) : ''}`;
    case 'hero_screen': return $t('Heldenansicht{0}, warten bis zu{1}', node.ref ? ` von ${esc(node.ref)}` : '', node.confirm !== false ? $t(', dann Rückfrage') : '');
    case 'input_text': return textHtml(node) + $t('<div class="dim">richtig{0}: {1}{2}</div>', node.match === 'prefix' ? $t(' (beginnt mit)') : '', esc((node.answers || []).join(' | ') || '?'), node.attempts > 1 ? $t(' · {0} Versuche', node.attempts) : '');
    case 'input_number': return textHtml(node) + $t('<div class="dim">→ Zähler „{0}“ ({1} … {2})</div>', esc(node.counter || '?'), esc(node.min ?? '0'), esc(node.max || '∞'));
    case 'media':
      if (['fade_out', 'fade_in'].includes(node.kind)) return `${MEDIA_KINDS[node.kind]} (${node.seconds ?? 0.6} s)`;
      if (node.kind === 'hero_bar') return MEDIA_KINDS.hero_bar;
      if (node.kind === 'view_spin') return `${MEDIA_KINDS.view_spin}${node.seconds ? ` (${node.seconds} s)` : ''}`;
      if (node.kind === 'cutscene') {
        const c = CUTSCENES[node.file];
        return `${MEDIA_KINDS.cutscene}: ${esc(c ? c[0] : node.file || '?')}${c && c[1].length > 1 ? ' – ' + esc(c[1][node.index || 0] || '#' + node.index) : ''}`;
      }
      if (node.kind === 'field_animation') return `${MEDIA_KINDS.field_animation}: ${node.at === 'trigger' ? $t('auslösendes Feld') : `(${node.x}, ${node.y})`}`;
      return `${MEDIA_KINDS[node.kind] || node.kind}: ${esc(node.file || '?')}${node.kind === 'image' || node.kind === 'sound' || node.kind === 'speech' || (node.kind === 'animation' && node.index) ? ' #' + node.index : ''}` +
        (node.kind === 'video' && node.speech?.length ? $t('<br><span class="dim">Sprache {0}</span>', node.speech.join(', ')) : '');
    case 'end': return node.result === 'abort' ? $t('Abbruch (zählt nicht als erledigt)') : node.result === 'game_over' ? $t('<b>Spielende</b> (Gruppe tot)') : node.result === 'game_won' ? $t('<b>Spiel gewonnen</b>') : $t('erledigt');
    case 'jump': {
      const back = node.return ? $t('<br><span class="dim">und zurück</span>') : '';
      if (node.file) return $t('→ {0}<br><span class="dim">in {1}</span>{2}', esc(node.event || '?'), esc(node.file), back);
      const e = file?.events.find(x => x.id === node.event);
      return `→ ${esc(node.event || '?')}${e ? '<br>' + esc(e.title) : ''}${back}`;
    }
  }
  return '';
}

// Filter für „Held bestimmen“ (auch je Eintrag der Prioritätenliste tries)
export function heroFilterText(f, V) {
  const w = f.wielding ? $t('Waffe in der Hand: ') + [...(f.wielding.talents || []).map(t => listName(V.weaponTalents, t)), ...(f.wielding.items || []).map(i => itemName(i, V))].join(' / ') : '';
  const c = f.carrying ? (f.carrying.negate ? $t('trägt nicht ') : $t('trägt ')) + (f.carrying.items || []).map(i => itemName(i, V)).join(f.carrying.all ? ' + ' : ' / ') + (f.carrying.slot ? $t(' (Platz {0})', f.carrying.slot) : '') : '';
  const zs = id => listName(V.statuses, id);
  return [f.npc_only ? $t('nur NPC-Begleiter') : '', f.no_companions ? $t('keine NPC-Begleiter') : '', f.has_status ? $t('mit ') + zs(f.has_status) : '', f.lacks_status ? $t('ohne ') + zs(f.lacks_status) : '', f.exclude_companions?.length ? $t('nicht ') + listNames(f.exclude_companions, V.companions) : '', f.slot_empty ? $t('Platz {0} leer', f.slot_empty) : '', f.sex && f.sex !== 'any' ? SEXES[f.sex] : '', f.classes?.length ? listNames(f.classes, V.classes) : '', w, c].filter(Boolean).join(', ');
}

export function effectText(node, V) {
  const who = node.target === 'ref' ? $t('Held aus {0}', esc(node.ref || '?'))
    : node.target === 'companion' ? esc(listName(V.companions, node.companion))
    : node.target === 'choose' ? ((node.choose_max ?? 1) > 1 ? $t('Spieler wählt bis zu {0} Helden', node.choose_max) : $t('Spieler wählt einen Helden'))
    : EFFECT_TARGETS[node.target];
  const label = V.R.effectStats[node.stat] || `? (${node.stat})`;
  let what;
  if (node.stat?.startsWith('status')) what = `${label}: ${esc(listName(V.statuses, node.status))}${node.chance != null && node.chance !== '' ? ` (${node.chance} %)` : ''}`;
  else if (node.stat?.startsWith('trait')) what = `${label}: ${esc(listName(V.traits, node.trait))}`;
  else if (node.stat === 'value') what = `${esc(statName(node.value, V))} ${esc(node.amount)}${node.limit != null && node.limit !== '' ? ` (Grenze ${esc(node.limit)})` : ''}${node.duration_hours ? $t(' für {0} h', node.duration_hours) : ''}`;
  else if (node.stat === 'dialog_anger') what = `${label} ${esc(node.dialog || '?')}: ${esc(node.amount ?? '?')}`;
  else if (node.stat === 'weapon_break') what = $t('{0} {1} ({2} Waffen)', label, esc(node.amount ?? '?'), node.slots === 'body' ? 'getragene' : $t('alle'));
  else if (node.stat === 'item_destroy') what = `${label}: ${esc(node.slot ?? '?')}${node.chance ? ` (${node.chance} %)` : ''}`;
  else if (node.stat === 'engine') what = $t('Engine: {0}({1})', esc(node.name || '?'), esc((node.args || []).join(', ')));
  else if (node.stat === 'god_favor') what = `${label} ${node.god === 'birth' ? $t('Geburtsgott des Helden') : node.god === 'all' ? $t('aller Götter') : esc(listName(V.gods, node.god))} ${esc(node.amount)}`;
  else if (node.stat === 'wetness') what = `${label}: ${esc(listName(V.world.wetness, node.amount))}`;
  else what = `${label} ${esc(node.amount)}${node.stat === 'money' ? ' ' + V.R.money.unit : ''}${node.split ? ' (verteilt)' : ''}`;
  return node.stat === 'hours' || node.stat === 'minutes' ? what : `${who}: ${what}`;
}

// Gebäude betreten: „inn/017 - Wegrast“ aus res://…/buildings/inn/017 - Wegrast.tres
export const buildingLabel = path => {
  if (!path) return '?';
  const parts = path.replace(/\.tres$/, '').split('/');
  return parts.slice(-2).join('/');
};
