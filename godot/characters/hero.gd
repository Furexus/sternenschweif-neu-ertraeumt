@tool
extends Character
class_name Hero
## Ein Held oder spielbarer Nicht-Spieler-Charakter: alles, was zusaetzlich
## zu `character.gd` ein Charakterblatt braucht - Klasse, Talente, Zauber,
## negative Eigenschaften, Besitz und Beduerfnisse.
##
## Entspricht der `.CHR`-Struktur der Originaldaten (1754 Byte, siehe
## `docs/formate/CHR_GAM.md`), aber in aufgeraeumter Form: statt fester
## Byte-Offsets benannte Felder, statt paralleler Zahlenfelder
## Woerterbuecher mit Klarnamen. `tools/chr.py` erzeugt daraus `.tres`.

## Heldentypen in der Nummerierung der Original-Engine. 0 ist in den
## Originaldaten ein Platzhalter ("DUMMY"), der nie als Held vorkommt -
## dieselbe Reihenfolge benutzen `SKBVALS.DAT`, `BSKILLS.DAT` und die
## Gegenstands-Sperrlisten des Originals.
enum HeroClass {
	NONE, JESTER, HUNTER, WARRIOR, ROGUE, THORWALIAN, DWARF,
	WITCH, DRUID, MAGE, MEADOW_ELF, FIRN_ELF, WOOD_ELF
}

## Die zwoelf Zwoelfgoetter, Reihenfolge wie im Loesungsbuch. 0 = kein
## Schutzgott. Empirisch an den zwoelf vorgefertigten Helden bestaetigt:
## die Zuordnung passt durchgehend zur Klasse (Durin/Zwerg -> Ingerimm,
## Caldrin/Magier -> Hesinde, Yazinda/Streuner -> Phex, Arva/Kriegerin ->
## Rondra, Tamion/Druide -> Peraine, ...).
enum Deity {
	NONE, PRAIOS, RONDRA, EFFERD, TRAVIA, BORON, HESINDE, FIRUN, TSA,
	PHEX, PERAINE, INGERIMM, RAHJA
}

const DEITY_NAMES := {
	Deity.NONE: "keiner", Deity.PRAIOS: "Praios",
	Deity.RONDRA: "Rondra", Deity.EFFERD: "Efferd",
	Deity.TRAVIA: "Travia", Deity.BORON: "Boron",
	Deity.HESINDE: "Hesinde", Deity.FIRUN: "Firun",
	Deity.TSA: "Tsa", Deity.PHEX: "Phex",
	Deity.PERAINE: "Peraine", Deity.INGERIMM: "Ingerimm",
	Deity.RAHJA: "Rahja",
}

## Die sieben negativen Eigenschaften, Kuerzel wie im Loesungsbuch. Die
## Engine fuehrt sie luekenlos hinter den positiven weiter (`7=AG` bis
## `13=JZ` in `NEEDS.DAT`), hier eigene Dictionaries wie bei `eigenschaften`.
const NEGATIVE_ATTRIBUTES := ["AG", "HA", "RA", "GG", "TA", "NG", "JZ"]

const NEGATIVE_ATTRIBUTE_NAMES := {
	"AG": "Aberglaube",
	"HA": "Hoehenangst",
	"RA": "Raumangst",
	"GG": "Goldgier",
	"TA": "Totenangst",
	"NG": "Neugier",
	"JZ": "Jaehzorn",
}

## Die sieben Nahkampftalente - nur fuer sie fuehrt das Spiel eigene
## Attacke- und Paradewerte (siehe `attack_values`/`parry_values`). Schusswaffen und
## Wurfwaffen fehlen hier bewusst: Fernkampf kennt keine Parade, und auch
## keinen gesonderten Attackewert - dort zaehlt der rohe Talentwert.
enum WeaponType { UNARMED, BLUNT, PIERCING, SWORDS, AXES, SPEARS, TWO_HANDED }

## Namen wie in `skills.json`/`TALENTE.md` - Schluessel von `attack_values` und
## `parry_values`. Bewusst kein `WeaponType.keys()` (liefert GDScript-Enum-
## Bezeichner in GROSSBUCHSTABEN, nicht die Talentnamen).
const WEAPON_TYPE_NAMES: Array[String] = ["Waffenlos", "Hiebwaffen",
	"Stichwaffen", "Schwerter", "Aexte", "Speere", "Zweihaender"]

## Divers (G13.1, nicht im Original): zählt bei jeder Bedingung als Mann **und** als Frau (`is_male`, `is_female`);
## Texte und Ton folgen der gewählten Anrede (`voice_gender`, `uses_female_forms`, G13.1b)
enum Gender { MALE, FEMALE, DIVERSE }
## Werte wie im Original
enum AttackStyle { NORMAL, AGGRESSIVE, CAUTIOUS }

## Die sieben Krankheiten in der Nummerierung des Originals (`KRANKHEITEN.md` §1); Name:
## GLOBLTXT 43 + Nummer.
enum Disease { WOUND_FEVER = 1, NUMBSKULL, BLUE_COUGH, PARALYSIS, BATTLEFIELD_FEVER,
	FROSTBITE, RABIES }
## Die neun Gifte in der Nummerierung des Originals; Name:
## GLOBLTXT 391 + Nummer.
enum Poison { SHURIN = 1, ARAX, FEAR, SLEEP, GOLD_PASTE, TOADSTOOL, LOTUS, KUKRIS,
	BANEDUST }

@export_group("Herkunft")
@export var hero_class: HeroClass = HeroClass.NONE
@export var gender: Gender = Gender.MALE
## Anrede und Stimme eines diversen Helden (G13.1b, Nutzerentscheidung 14.11.2026): Texte (er/sie, seine/ihre …),
## Sprachausgabe, Schreie und die Kindgestalt folgen dieser Form, Bedingungen gelten trotzdem für beide
## (`is_male`, `is_female`). Bei Mann und Frau ohne Bedeutung.
@export var voice_gender: Gender = Gender.MALE
@export var deity: Deity = Deity.NONE
@export var height_cm: int = 0
@export var body_weight_ounces: int = 0
## Herkunft der Portraits (`PortraitCatalog`): „nlt:NNN“ (Bild des Originals) oder „custom:<Datei>“ (eigenes Bild im
## Ordner `portraits`); leer = die Texturen stehen direkt am Helden (vorgefertigte Helden aus `tools/chr.py`).
## `portrait_wounded_source` leer = das Standardbild zum normalen (dieselbe Nummer bzw. die `_bruised`-Datei).
@export var portrait_source := "":
	set(value):
		portrait_source = value
		if not value.is_empty() and not Engine.is_editor_hint():
			PortraitCatalog.apply(self)
@export var portrait_wounded_source := "":
	set(value):
		portrait_wounded_source = value
		if not portrait_source.is_empty() and not Engine.is_editor_hint():
			PortraitCatalog.apply(self)
## Erschaffung noch nicht abgeschlossen (G13.1): Zwischenstand der Charaktererschaffung (`HeroCreation`), sonst leer.
## So lassen sich halbfertige Helden als `.d2c` speichern und später weiter bearbeiten.
@export var creation: Dictionary = {}

@export_group("Fortschritt")
@export var adventure_points: int = 0:
	set(value):
		var gained := value > adventure_points
		adventure_points = value
		# `LevelUpSystem` prüft dann den Stufenaufstieg
		if gained:
			EventBus.adventure_points_gained.emit(self)
## Eigenes Geld in Hellern (10 Heller = 1 Silberstueck, 100 = 1 Dukat): das eines NPC und eines
## Helden ausserhalb einer Gruppe. Steht der Held in einer Gruppe, gehoert das Geld der Gruppenkasse
## (`Party.money_heller`); im Original traegt er davon nur eine Kopie. Was ein Held
## gerade hat, liefert `GameState.money_of`.
@export var money_heller: int = 0
## Noch nicht ausgegebene Steigerungsversuche.
@export var skill_increases: int = 0
## Offene Schritte eines Stufenaufstiegs (Inventar, 11.11.2026; `AdvancementRules.advance`): gute Eigenschaft +1,
## Versuch schlechte Eigenschaft −1, LE/AE-Gewinn – je erreichter Stufe einer
@export var open_attribute_raises: int = 0
@export var open_negative_lowers: int = 0
@export var open_life_astral: int = 0
## Steigerungsversuche, die in diesem Aufstieg noch zwischen Talenten und Zaubern umgewandelt werden dürfen
## (Hexe, Druide, Magier im Profi-Modus je Stufe bis zu 5)
@export var open_transfer: int = 0
## Zähler der Steigerungsversuche dieses Aufstiegs (Talent- bzw. Zaubername → Vector2i(Fehlversuche, Steigerungen))
@export var level_skill_counters: Dictionary[String, Vector2i] = {}
@export var level_spell_counters: Dictionary[String, Vector2i] = {}
## Aufstiege, die sich diese Zähler teilen: Wer mehrere Stufen erreicht, bevor er steigert, verteilt alle Versuche
## zusammen; die Grenze „Steigerungen je Stufe“ gilt dann so oft (Playtest PT6). 0 = noch kein Aufstieg
@export var level_counter_levels: int = 0
@export var spell_increases: int = 0

@export_group("Negative Eigenschaften")
## Schluessel wie `NEGATIVE_ATTRIBUTES`. Hohe Werte sind schlecht.
@export var negative_attributes: Dictionary[String, int] = {}
@export var negative_attribute_mods: Dictionary[String, int] = {}

@export_group("Faehigkeiten")
## Talentwerte, Schluessel sind die Namen aus
## `tools/daten/skills.json`. Fehlt ein Talent, gilt 0.
@export var skills: Dictionary[String, int] = {}
## Zauberwerte, Schluessel sind die Namen aus
## `tools/daten/spells.json`. Ein Zauber unter -5 kann nicht
## gesprochen werden.
@export var spells: Dictionary[String, int] = {}
## Magierschule (0 = keine), siehe `tools/daten/magieschulen.json`.
@export var magic_school: int = 0
## Hoechster gemeisterter Stabzauber des Magiers (0 = keiner).
@export var staff_spell: int = 0

@export_group("Kampfwerte")
## Attacke je Nahkampftalent, Schluessel siehe `WEAPON_TYPE_NAMES`.
## Enthaelt bereits den `attack_base` aus `character.gd` plus die vom
## Spieler verteilten Waffenboni - deshalb gespeichert statt berechnet.
@export var attack_values: Dictionary[String, int] = {}
## Parade je Nahkampftalent, gleiche Schluessel, aufbauend auf `parry_base`.
@export var parry_values: Dictionary[String, int] = {}
## Noch nicht auf AT oder PA verteilte Punkte je Nahkampftalent („Übrig“, Nutzerwunsch 17.12.2026): bei der eigenen
## Erschaffung alle positiven Talentpunkte, beim eigenen Steigern jeder neue Punkt (außer A43 legt ihn auf die AT).
## Sie zählen im Kampf nicht, bis sie verteilt sind (`CreationRules.shift_weapon_point`).
@export var open_weapon_points: Dictionary[String, int] = {}

## Punkte aus dem laufenden Stufenaufstieg, die schon verteilt sind und sich noch umlegen lassen (Nutzerwunsch 25.12.2026): Nahkampftalent →
## (auf AT, auf PA). Leer, sobald der Aufstieg erledigt und das Inventar geschlossen ist (`AdvancementRules.settle_weapon_points`).
@export var movable_weapon_points: Dictionary[String, Vector2i] = {}


## Summe der offenen AT/PA-Punkte aller Nahkampftalente
func open_weapon_total() -> int:
	var total := 0
	for type_name: String in open_weapon_points:
		total += open_weapon_points[type_name]
	return total

@export_group("Beduerfnisse")
@export_range(0, 100) var hunger: int = 0
@export_range(0, 100) var thirst: int = 0
## Gesaettigt (Zeitwirkung Typ 6 aus dem Firun-Wunder): Hunger und Durst wachsen halb so
## schnell, Hungern schadet nicht (`NeedsDSA2`)
@export var satiation: int = 0
## Letzte Meldung zu Hunger und Durst (`NeedsDSA2.Report`); auf Reisen kommt dieselbe
## nicht zweimal hintereinander
@export var needs_report: int = 0

@export_group("Gruppe")
## Nummer der Heldengruppe (1-6, 0 = keiner Gruppe zugeordnet). Siehe
## `game_state.gd`.
@export var group: int = 0
## Platz innerhalb der Gruppe (1-6, 0 = nicht aufgestellt). Bestimmt u. a.
## die Startposition im Kampf.
@export var group_position: int = 0
## 0 = regulaerer Held, sonst die ID eines Gast-NPCs.
@export var npc_id: int = 0
## Nur NPCs: Anteil an jeder Einnahme der Gruppe in Prozent; er geht in sein
## eigenes Geld. Alle acht NPCs der Originaldaten haben 1.
@export var income_share: int = 0
## Tage Haft im Kerker (0 = frei). Eine Gruppe mit Gefangenen lässt sich nur übernehmen,
## wenn man bis zur Freilassung wartet (`GroupChoices.switch`); gesetzt vom Kerker (`CityGuard.jail`), herunter
## zählt der Tageswechsel (`JailSystem`)
@export var jail_days: int = 0
## Hat bei dieser Rast schon den Stabzauber gewirkt (`MagicRules.magic_menu`): Er
## schläft die nächste Nacht nicht; danach ist es vorbei (Vermutung, wo das
## Original das Bit löscht, ist nicht gefunden)
@export var rest_spent := false
## Wachschichten dieser Nacht (0 bis 3, `Wachen einteilen`): je Schicht −2 auf den
## Schlafzuschlag, danach 0 (`RestRules.camp_bonus`)
@export_range(0, 3) var guard_shifts: int = 0
## Hat im Lager Vorräte gesucht: −1 auf den Schlafzuschlag
@export var camp_supplies_searched := false
## Hat im Lager Kräuter gesucht: −2 auf den Schlafzuschlag
@export var camp_herbs_searched := false
## Der Tempel (TEMPLE.DAT-Nummer), in dem der Held ausserhalb jeder Gruppe wartet
## (`GameState.hero_pool`); 0 = keiner
@export var temple: int = 0
## Startausrüstung erhalten (Original: Merker im Helden; `CreationRules.give_starting_gear`). Helden, die schon etwas
## tragen, bekommen nichts und gelten als ausgerüstet
@export var starting_gear := false
## Tage, bis der Held wieder einen Schatten hat (Ecliptifactus nach Regelwerk: stirbt der
## Schatten, ist er 7 Wochen fort, und der Spruch geht so lange nicht). Zaehlt bei jedem
## Tageswechsel herunter (`ConditionRules.daily`).
@export var days_without_shadow: int = 0
## Attackeart im Kampf ("Heldenoptionen" im Kampfmenue, KAMPF.md 11.1): Aggressiv
## gibt beim Angriff AT +2 und PA -2, Vorsichtig AT -2 und PA +2. Bleibt ueber den Kampf hinaus.
@export var attack_style: AttackStyle = AttackStyle.NORMAL
## Bewegungspunkte je Kampfrunde aus Last und KK (`update_movement_points`); gespeichert, weil
## der Kampf sie liest, und bei jeder Aenderung von Inventar oder KK neu berechnet. Die Last
## selbst wird nicht gespeichert, sondern aus den Gewichten berechnet (`carried_weight`).
@export var movement_points: int = 8

@export_group("Leiden")
## Laufende Krankheiten (Schluessel `Disease`), Verlauf siehe `Affliction` und
## `ConditionRules.daily`. Fehlt ein Schluessel, ist der Held davon gesund.
@export var diseases: Dictionary[int, Affliction] = {}
## Laufende Vergiftungen (Schluessel `Poison`), Verlauf alle 5 Minuten (`ConditionRules.poison_tick`).
## DSA2 unterscheidet neun Gifte, jedes mit eigenem Verlauf.
@export var poisons: Dictionary[int, Affliction] = {}
## Zeitlich begrenzte Wirkungen (Original: hoechstens 20 Plaetze).
@export var timed_effects: Array[TimedEffect] = []
## Temporaere Auf-/Abschlaege auf Talente (Atmonbluete), Schluessel wie `skills`.
@export var skill_mods: Dictionary[String, int] = {}
## Naechte mit besserem Schlaf: Tarnele 1, Schlaftrunk 3, Zauber Ruhe Koerper 10. Je
## Nacht LE +1W6 extra und doppelte AE (`RAST_UND_ZEIT.md` §1, Rast noch nicht im Port).
@export var restful_nights: int = 0
## Betrunken: Eigenschaften verschoben, bis 10 Uhr (`ConditionRules.get_drunk`).
@export var drunk: bool = false
## Gegen das Gift eines Dungeon-Ereignisses geschuetzt (gesetzt durch die
## Phiole).
@export var poison_protection: bool = false
## Sperre fuer den naechsten Heilversuch per Talent in Spielsekunden: 4 Stunden nach
## „Gift heilen“/„Krankheit heilen“, 24 Stunden nach „Wunden heilen“ (`HealingSkills`). Laeuft
## mit der Zeit ab (`ConditionRules.elapse_time`, im Original in 5-Minuten-Schritten).
@export var heal_block_seconds: int = 0
## Keine Regeneration im Schlaf, solange > 0: 24 Stunden nach
## misslungenem „Wunden heilen“, auch nach Stabzauber und Alchemie. Laeuft wie oben ab.
@export var regeneration_block_seconds: int = 0
## Zauberzustaende aus Zeitwirkungen (`TimedEffect.STATES`):
## je Typ, wie viele Wirkungen gerade laufen
@export var spell_states: Dictionary[int, int] = {}
## Sonderzustände aus Ereignissen (`EventStatus.SPECIAL`): rußig, Pelz an den Händen (1–5 brennend,
## 6 harmlos, 255 geheilt und immun), Spinnenschutz, geblendet, verängstigt
@export var event_states: Dictionary[StringName, int] = {}
## Bleibende Schäden durch Krankheiten (G21.1, A74, Forum B-55): Blaue Keuche „KK“ und „LE“ (Maximum), Frostschäden
## „GE“; ein Heiler gibt sie modern gegen Bezahlung zurück (`HealerRules.heal_lasting_damage`)
@export var disease_damage: Dictionary[String, int] = {}
## Bonus auf die Magieresistenz aus Gegenständen und Zeitwirkungen;
## `magic_resistance` ist der Grundwert aus Eigenschaften, Stufe und Klasse, den
## der Stufenaufstieg neu rechnet. Proben zählen beides (`total_magic_resistance`).
@export var magic_resistance_bonus: int = 0

@export_group("Ausruestung")
## Was am Koerper getragen wird, Schluessel siehe `BODY_SLOTS` (Namen aus
## dem Spielhandbuch, deckungsgleich mit den Knotennamen in
## `CharacterScreen.tscn`). Fehlt ein Schluessel, ist der Slot leer -
## `tools/chr.py` traegt nur die Slots ein, die sich an echten
## `START.GAM`-Helden verifizieren liessen, siehe
## `docs/formate/CHR_GAM.md` Abschnitt „Inventar".
@export var body: Dictionary[String, Item] = {}
## Anzahl je Koerperslot, gleiche Schluessel. Fast immer 1 (Ruestung und
## Waffen sind nicht stapelbar), aber z. B. ein Koecher zaehlt Pfeile.
@export var body_counts: Dictionary[String, int] = {}
## Rucksackinhalt, Schluessel "InventorySlot_0".."InventorySlot_15" (siehe
## `CharacterScreen.tscn`). Fehlt ein Schluessel, ist der Slot leer.
@export var backpack: Dictionary[String, Item] = {}
## Anzahl je Rucksackslot, gleiche Schluessel - bei stapelbaren
## Gegenstaenden (`Item.stackable`) die tatsaechliche Stueckzahl, sonst 1.
@export var backpack_counts: Dictionary[String, int] = {}

## Die 15 Koerper-Ausruestungsplaetze. Namen direkt aus dem Handbuch
## uebernommen (siehe `CharacterScreen.tscn`); die Reihenfolge hier ist
## nur die Aufzaehlreihenfolge, keine Aussage ueber die interne
## Slot-Nummerierung der Originaldaten (die weicht nachweislich ab, siehe
## `docs/formate/CHR_GAM.md`).
## Die beiden Handplaetze (dort gibt Ruestung nur als Schild RS/BE, Boni gelten nicht)
const HANDS: Array[String] = ["03_HandRSlot", "11_HandLSlot"]


## Die andere Hand zu `hand`, sonst ""
static func other_hand(hand: String) -> String:
	if hand in HANDS:
		return HANDS[1 - HANDS.find(hand)]
	return ""
## Ausruestungsboni ausserhalb der Haende (KAMPF.md 15.1): Helm CH -1, Silberschmuck TA -2, Totenkopfguertel TA -4,
## Armreif rot HA -3, Armreif gruen CH +2 (Original +5, aber ohne Fundort), Ring rot und Stirnreif blau MR +2. Den Kraftguertel (KK +5) fuehrt
## `update_power_belt` (A86), das Praios-Amulett (MU +1) `update_praios_amulet` (A97)
const EQUIPMENT_BONUSES := {196: {"CH": -1}, 215: {"TA": -2}, 182: {"TA": -4},
	323: {"HA": -3}, 324: {"CH": 2}, 165: {"MR": 2}, 217: {"MR": 2}}

## Koerperplaetze in Engine-Reihenfolge (Inventarplatz 0-14 im Original, `CHR_GAM.md` §5):
## Index = Engine-Platz, Wert = Platzname in Godot. Dieselbe Zuordnung benutzt `tools/chr.py`
## (`KOERPER_PLAETZE`); die Plaetze 1, 6, 7 und 9 sind dort als Vermutung markiert.
const ENGINE_BODY_SLOTS: Array[String] = [
	"00_HeadSlot", "01_UpperarmsSlot", "02_WristRSlot", "03_HandRSlot", "04_FingerRSlot",
	"05_LegsSlot", "06_ThighSlot", "14_BellySlot", "07_NeckSlot", "08_ShoulderSlot",
	"09_TorsoSlot", "10_WristLSlot", "11_HandLSlot", "12_FingerLSlot", "13_FootSlot",
]

## Kampffigur je Klasse (Index = HeroClass), dazu m_/w_ nach Geschlecht bzw. Anrede
const FIGURES: Array[String] = ["", "jester", "hunter", "warrior", "rogue", "thorwaler", "dwarf", "witch", "druid",
	"mage", "elf", "elf", "elf"]
const FIGURE_PATH := "res://assets/nlt/fight/iso_chars/%s/%s.tres"


## Die Kampffigur, die zu Klasse und Geschlecht gehört (null ohne Klasse oder ohne Kampfgrafiken)
func class_figure() -> IsoFigure:
	var kind: String = FIGURES[clampi(hero_class, 0, FIGURES.size() - 1)]
	if kind.is_empty():
		return null
	var figure_name := ("w_" if uses_female_forms() else "m_") + kind
	var path := FIGURE_PATH % [figure_name, figure_name]
	return load(path) as IsoFigure if ResourceLoader.exists(path) else null


## Rechte Hand: dort liegt die geführte Waffe
const RIGHT_HAND_SLOT := "03_HandRSlot"
## Ritualdolch des Druiden (A90 modern): Vulkanglasdolch, Zuschlag auf TP, AT und PA
const VOLCANIC_GLASS_DAGGER := 21
const DRUID_DAGGER_BONUS := 1
const BODY_SLOTS: Array[String] = [
	"00_HeadSlot", "01_UpperarmsSlot", "02_WristRSlot", "03_HandRSlot",
	"04_FingerRSlot", "05_LegsSlot", "06_ThighSlot", "07_NeckSlot",
	"08_ShoulderSlot", "09_TorsoSlot", "10_WristLSlot", "11_HandLSlot",
	"12_FingerLSlot", "13_FootSlot", "14_BellySlot",
]

## Die 16 Rucksackplaetze, Namen wie in `CharacterScreen.tscn`.
const BACKPACK_SLOTS: Array[String] = [
	"InventorySlot_0", "InventorySlot_1", "InventorySlot_2", "InventorySlot_3",
	"InventorySlot_4", "InventorySlot_5", "InventorySlot_6", "InventorySlot_7",
	"InventorySlot_8", "InventorySlot_9", "InventorySlot_10", "InventorySlot_11",
	"InventorySlot_12", "InventorySlot_13", "InventorySlot_14", "InventorySlot_15",
]


## Gegenstand auf einen Platz legen (Koerper oder Rucksack, am Namen erkannt); `null` leert ihn.
## Am Koerper wird der bisherige Gegenstand abgelegt und der neue angelegt
## (`docs/regeln/KAMPF.md` 15.1). Stueckzahlen ungleich 1 stehen in `*_counts`; wie im Original ist das
## bei nicht stapelbaren Gegenstaenden die Zahl der Anwendungen (auch 0, `ItemRules`).
##
## Alle Aenderungen am Inventar laufen hierueber (auch `remove_one`, `add_to_backpack`): danach
## stimmen die Bewegungspunkte wieder, und `EventBus.inventory_changed` meldet die Aenderung.
func set_slot(slot_name: String, item: Item, count := 1) -> void:
	var on_body := slot_name in BODY_SLOTS
	if on_body and power_belt_kk < 0:
		# Stand von vor A86 festhalten, bevor sich der Körper ändert (`update_power_belt`)
		power_belt_kk = POWER_BELT_KK if not power_belt_slot().is_empty() else 0
	var items: Dictionary = body if on_body else backpack
	var counts: Dictionary = body_counts if on_body else backpack_counts
	if on_body and items.get(slot_name) != null:
		_apply_equipment(slot_name, items[slot_name], -1)
	items.erase(slot_name)
	counts.erase(slot_name)
	if item != null:
		items[slot_name] = item
		if count != 1:
			counts[slot_name] = count
		if on_body:
			_apply_equipment(slot_name, item, 1)
	_inventory_changed()


## Gegenstand auf einem Platz (Koerper oder Rucksack), null = leer
func item_at(slot_name: String) -> Item:
	return (body if slot_name in BODY_SLOTS else backpack).get(slot_name)


## Stueckzahl auf einem Platz (1 bei einem einzelnen Gegenstand, 0 bei leerem Platz)
func count_at(slot_name: String) -> int:
	if item_at(slot_name) == null:
		return 0
	return (body_counts if slot_name in BODY_SLOTS else backpack_counts).get(slot_name, 1)


## Traegt der Held Gegenstand `item_index` (am Koerper oder im Rucksack)?
func has_item(item_index: int) -> bool:
	return not slot_of(item_index).is_empty()


## A92 modern (Forum E-15): trägt der Held einen der Gegenstände bei sich, deren Analüs eine Wirkung verspricht, die
## das Original nicht kennt (Feueramulett 162, Amulett (rot) 173, Speer 216, Zwergengoldschlüssel 280)?
func has_promised_item(item_index: int) -> bool:
	return not Settings.rules.analysis_items_without_effect and has_effect_of(item_index)


## Amulette und Ringe mit Dauerwirkung: Feueramulett, Amulett (blau), Amulett (rot), Travia-Amulett, Ring (grün),
## Asthenilring. A116 modern: Sie wirken nur angelegt
const WORN_JEWELLERY: Array[int] = [162, 163, 173, 175, 220, 286]


## Wirkt Gegenstand `item_index` gerade? Dazu genügt es, ihn bei sich zu haben; Schmuck (`WORN_JEWELLERY`) muss mit A116
## modern am Körper sitzen, nicht in den Händen
func has_effect_of(item_index: int) -> bool:
	return wears(item_index) if needs_wearing(item_index) else has_item(item_index)


static func needs_wearing(item_index: int) -> bool:
	return item_index in WORN_JEWELLERY and not Settings.rules.jewellery_works_in_pack


## Trägt der Held `item_index` am Körper (nicht in den Händen)?
func wears(item_index: int) -> bool:
	return BODY_SLOTS.any(func(slot_name: String) -> bool:
		var item := item_at(slot_name)
		return not slot_name in HANDS and item != null and item.item_index == item_index)


## Erster Platz mit Gegenstand `item_index` in der Reihenfolge des Originals (Koerper 0–14, dann
## Rucksack); "" = nicht dabei
func slot_of(item_index: int) -> String:
	for slot_name in ENGINE_BODY_SLOTS + BACKPACK_SLOTS:
		var item := item_at(slot_name)
		if item != null and item.item_index == item_index:
			return slot_name
	return ""


## Eine Einheit vom Platz nehmen (Stapel -1, sonst Platz leeren); liefert den Gegenstand
func remove_one(slot_name: String) -> Item:
	var item := item_at(slot_name)
	var count := count_at(slot_name)
	set_slot(slot_name, item if count > 1 else null, count - 1)
	return item


## Gegenstand in den ersten freien Rucksackplatz legen; false, wenn keiner frei ist
func add_to_backpack(item: Item, count := 1) -> bool:
	for slot_name in BACKPACK_SLOTS:
		if not backpack.has(slot_name):
			set_slot(slot_name, item, count)
			return true
	return false


func _inventory_changed() -> void:
	update_movement_points()
	update_crescent_amulet()
	update_power_belt()
	update_praios_amulet()
	update_star_bracelet()
	update_attribute_jewellery()
	if not Engine.is_editor_hint():
		EventBus.inventory_changed.emit(self)


## Was ein Gegenstand am Koerper bewirkt (`factor` 1 = anlegen, -1 = ablegen): Ruestung ausser
## in den Haenden (dort nur Schilde) gibt RS und BE; ausserhalb der Haende gelten die
## `EQUIPMENT_BONUSES`. Die Werte der Waffe in der rechten Hand liest der Kampf direkt aus der Waffe.
## Die Abnutzung einer Ruestung (`Armour.wear`, Inventarplatz +7) mindert den RS.
func _apply_equipment(slot_name: String, item: Item, factor: int) -> void:
	var in_hand := slot_name in HANDS
	var armour_item := item as Armour
	if armour_item != null and (not in_hand or armour_item.armour_type == Armour.ArmourType.SHIELD):
		armour += factor * (armour_item.protection - armour_item.wear)
		encumbrance += factor * armour_item.encumbrance
	if in_hand or not EQUIPMENT_BONUSES.has(item.item_index):
		return
	var bonuses: Dictionary = EQUIPMENT_BONUSES[item.item_index]
	for abbr: String in bonuses:
		var value: int = factor * bonuses[abbr]
		if abbr == "MR":
			magic_resistance_bonus += value
		elif abbr in ATTRIBUTES:
			attribute_mods[abbr] = attribute_mods.get(abbr, 0) + value
		else:
			negative_attribute_mods[abbr] = negative_attribute_mods.get(abbr, 0) + value


## Magieresistenz für Proben: Grundwert + Bonus
## Gegenstände, die schon beim Tragen wirken (beim Aufnehmen, Abgeben, Weitergeben; G20.1c, Forum
## B-54/B-07): je Stück am Körper oder im Rucksack, mehrere zählen zusammen – blaues Amulett MR +5, Sichel Pflanzenkunde
## +3, Kristallkugel Gefahrensinn +2 (das Amulett mit A116 modern nur angelegt). Das Original rechnet den Wert beim Geben und Nehmen ein und aus; der Port zählt nach.
const CARRIED_BONUSES := {163: ["MR", 5], 161: ["Pflanzenkunde", 3], 70: ["Gefahrensinn", 2]}


## Wie viele Stück von `item_index` trägt der Held (Körper und Rucksack)?
func carried_count(item_index: int) -> int:
	var count := 0
	for slot_name in ENGINE_BODY_SLOTS + BACKPACK_SLOTS:
		var item := item_at(slot_name)
		if item != null and item.item_index == item_index:
			count += count_at(slot_name) if item.stackable else 1
	return count


## Nutzen einfacher Gegenstände (A97, Nutzerentscheidung 22.12.2026): Trinkhorn (38) Zechen +2, einmal je Held; Wurfhaken (24)
## mit Seil (121 oder Magierstab ab Stufe 3) Klettern +3 für die ganze Gruppe
const DRINKING_HORN := 38
const DRINKING_HORN_BONUS := 2
const GRAPPLING_HOOK := 24
const ROPE := 121
const STAFF_ROPE := 3
const GRAPPLING_HOOK_BONUS := 3


## Hat die Gruppe des Helden Wurfhaken und Seil dabei?
func has_grappling_hook() -> bool:
	var companions := GameState.active_heroes()
	if self not in companions:
		companions = [self]
	return companions.any(func(hero: Hero) -> bool: return hero.has_item(GRAPPLING_HOOK)) \
		and companions.any(func(hero: Hero) -> bool: return hero.has_item(ROPE) or hero.staff_spell >= STAFF_ROPE)


func _tool_bonus(key: String) -> int:
	if Settings.rules.no_extra_probes:
		return 0
	match key:
		"Zechen":
			return DRINKING_HORN_BONUS if has_item(DRINKING_HORN) else 0
		"Klettern":
			return GRAPPLING_HOOK_BONUS if has_grappling_hook() else 0
	return 0


## Bonus der getragenen Gegenstände auf `key` ("MR" oder einen Talentnamen)
func carried_bonus(key: String) -> int:
	var total := _tool_bonus(key)
	for item_index: int in CARRIED_BONUSES:
		if CARRIED_BONUSES[item_index][0] == key:
			var count := int(wears(item_index)) if needs_wearing(item_index) else carried_count(item_index)
			total += count * int(CARRIED_BONUSES[item_index][1])
	return total


func total_magic_resistance() -> int:
	return magic_resistance + magic_resistance_bonus + carried_bonus("MR") + (1 if crescent_amulet_worn() else 0)


## Mondsichelamulett (282, A78 modern, Forum B-07): am Körper getragen MR +1; Hexen und Druiden dazu AE-Maximum +5
const CRESCENT_AMULET := 282
const CRESCENT_ASTRAL := 5
## Wie viel AE-Maximum das Mondsichelamulett gerade gibt (schon in `max_astral` enthalten; beim Ablegen abgezogen)
@export var crescent_astral: int = 0


## Trägt der Held das Mondsichelamulett am Körper (nicht in den Händen), und wirkt es (A78)?
func crescent_amulet_worn() -> bool:
	if Settings.rules.crescent_amulet_without_effect:
		return false
	for slot_name in BODY_SLOTS:
		var item := item_at(slot_name)
		if not slot_name in HANDS and item != null and item.item_index == CRESCENT_AMULET:
			return true
	return false


## AE-Maximum durch das Mondsichelamulett nachführen (beim Anlegen und Ablegen, nach einer Änderung der Regeln)
func update_crescent_amulet() -> void:
	var wanted := CRESCENT_ASTRAL if crescent_amulet_worn() and hero_class in [HeroClass.WITCH, HeroClass.DRUID] else 0
	if wanted == crescent_astral:
		return
	max_astral += wanted - crescent_astral
	astral_energy = mini(astral_energy, max_astral)
	crescent_astral = wanted


## Kraftgürtel (183, KAMPF.md 15.1): am Körper KK +5. A86 modern (Forum E-01, Nutzerentscheidung 12.12.2026): nur
## nach dem Aktivieren (Benutzen), dann bis zum Ende des nächsten Kampfs; fünfmal je Gürtel (`Item.activations_used`)
const POWER_BELT := 183
const POWER_BELT_KK := 5
const POWER_BELT_ACTIVATIONS := 5
## Wie viel KK der Kraftgürtel gerade gibt (schon in `attribute_mods` enthalten); −1 = Stand von vor A86: dort steckte
## der Bonus immer in `attribute_mods`, solange der Gürtel am Körper war
@export var power_belt_kk: int = -1
## A86 modern: aktiviert, wirkt bis zum Ende des nächsten Kampfs
@export var power_belt_active := false


## Der Körperplatz, auf dem der Held einen Kraftgürtel trägt (nicht in den Händen), sonst ""
func power_belt_slot() -> String:
	for slot_name in BODY_SLOTS:
		var item := item_at(slot_name)
		if not slot_name in HANDS and item != null and item.item_index == POWER_BELT:
			return slot_name
	return ""


## KK-Bonus des Kraftgürtels nachführen (Anlegen, Ablegen, Aktivieren, Kampfende, Änderung der Regeln)
func update_power_belt() -> void:
	var worn := not power_belt_slot().is_empty()
	if not worn:
		power_belt_active = false
	# −1 ohne Gürtel heißt 0 und bleibt stehen (Spielstand unverändert); mit Gürtel steckt der Bonus schon drin
	var applied := power_belt_kk if power_belt_kk >= 0 else (POWER_BELT_KK if worn else 0)
	var wanted := POWER_BELT_KK if worn and (Settings.rules.power_belt_permanent or power_belt_active) else 0
	if wanted == applied:
		if power_belt_kk >= 0 or worn:
			power_belt_kk = applied
		return
	attribute_mods["KK"] = attribute_mods.get("KK", 0) + wanted - applied
	power_belt_kk = wanted


## A97 (T-12, Nutzerentscheidung 18.12.2026): Das Praios-Amulett (94) gibt am Hals MU +1; wie viel davon gerade in
## `attribute_mods` steckt, steht in `praios_amulet_mu` (nachgeführt, damit ältere Stände und eine geänderte Regel stimmen)
const PRAIOS_AMULET := 94
const PRAIOS_AMULET_SLOT := "07_NeckSlot"
@export var praios_amulet_mu: int = 0


## MU-Bonus des Praios-Amuletts nachführen (Anlegen, Ablegen, Laden)
func update_praios_amulet() -> void:
	var worn := item_at(PRAIOS_AMULET_SLOT) != null and item_at(PRAIOS_AMULET_SLOT).item_index == PRAIOS_AMULET
	var wanted := 1 if worn and not Settings.rules.no_extra_probes else 0
	if wanted != praios_amulet_mu:
		attribute_mods["MU"] = attribute_mods.get("MU", 0) + wanted - praios_amulet_mu
		praios_amulet_mu = wanted


## A97 (Nutzerentscheidung 18.12.2026): Der Armreif des Sterndeuters (eigener Gegenstand 404) gibt an einem Handgelenk
## KL +1 (nur einmal, auch mit zwei Armreifen); nachgeführt wie das Praios-Amulett in `star_bracelet_kl`
const STAR_BRACELET := 404
const STAR_BRACELET_SLOTS: Array[String] = ["02_WristRSlot", "10_WristLSlot"]
@export var star_bracelet_kl: int = 0


## KL-Bonus des Armreifs des Sterndeuters nachführen (Anlegen, Ablegen, Laden)
func update_star_bracelet() -> void:
	var worn := STAR_BRACELET_SLOTS.any(func(slot: String) -> bool:
		return item_at(slot) != null and item_at(slot).item_index == STAR_BRACELET)
	var wanted := 1 if worn and not Settings.rules.no_extra_probes else 0
	if wanted != star_bracelet_kl:
		attribute_mods["KL"] = attribute_mods.get("KL", 0) + wanted - star_bracelet_kl
		star_bracelet_kl = wanted


## A97 (Nutzerentscheidung 22.12.2026): eigener magischer Schmuck, am Hals getragen eine Eigenschaft +1. Welche davon
## gerade in `attribute_mods` steckt, steht in `jewellery_attribute` (leer = keine)
const ATTRIBUTE_JEWELLERY: Dictionary[int, String] = {406: "GE", 407: "FF", 408: "IN", 409: "KK", 410: "KL"}
const ATTRIBUTE_JEWELLERY_SLOT := "07_NeckSlot"
@export var jewellery_attribute := ""


## Eigenschaftsbonus des magischen Schmucks nachführen (Anlegen, Ablegen, Laden)
func update_attribute_jewellery() -> void:
	var worn := item_at(ATTRIBUTE_JEWELLERY_SLOT)
	var wanted := "" if worn == null or Settings.rules.no_extra_probes else str(ATTRIBUTE_JEWELLERY.get(worn.item_index, ""))
	if wanted == jewellery_attribute:
		return
	if not jewellery_attribute.is_empty():
		attribute_mods[jewellery_attribute] = attribute_mods.get(jewellery_attribute, 0) - 1
	if not wanted.is_empty():
		attribute_mods[wanted] = attribute_mods.get(wanted, 0) + 1
	jewellery_attribute = wanted
	update_movement_points()


## Nach einem Kampf: ein aktivierter Kraftgürtel ist verbraucht (A86 modern)
func end_power_belt() -> void:
	if power_belt_active:
		power_belt_active = false
		update_power_belt()


func negative_attribute(abbr: String) -> int:
	return negative_attributes.get(abbr, 0) + negative_attribute_mods.get(abbr, 0)


func skill(skill_name: String) -> int:
	return skills.get(skill_name, 0) + skill_mods.get(skill_name, 0) + carried_bonus(skill_name)


## Erste aktive Krankheit (`Disease`), 0 = keine. Die Genesungsphase
## zaehlt nicht.
func active_disease() -> int:
	for disease in Disease.values():
		if diseases.has(disease) and diseases[disease].active():
			return disease
	return 0


## Erstes aktives Gift (`Poison`), 0 = keins.
func active_poison() -> int:
	for poison in Poison.values():
		if poisons.has(poison) and poisons[poison].active():
			return poison
	return 0


## „er“/„sie“ fuer die Texte des Originals
func pronoun() -> String:
	return "sie" if uses_female_forms() else "er"


## Orkbogen, Ork-Tuchruestung und Ork-Lederruestung darf der NPC Nummer 1 trotz Klasse tragen
const NPC_ORC_ITEMS := [317, 283, 285]


## Darf der Held den Gegenstand verwenden? Jede Klasse hat eine
## Liste verbotener Gegenstaende (`HeroClassData.forbidden_items`).
## Dolch und Sicheln, die Druiden modern führen dürfen (A100)
const DRUID_BLADES: Array[int] = [14, 99, 161]


func can_use_item(item: Item) -> bool:
	if npc_id == 1 and item.item_index in NPC_ORC_ITEMS:
		return true
	if hero_class == HeroClass.DRUID and item.item_index in DRUID_BLADES and not Settings.rules.druid_no_blades:
		return true
	var data := Database.hero_class(hero_class)
	if data == null:
		return true
	# Grundart: eigene Gegenstände teilen die Verbote ihres Vorbilds (z. B. Magische Streitaxt → Streitaxt)
	# (aus der Datenbank, falls eine gespeicherte Kopie das Feld noch nicht kennt)
	var base_index := item.base_item
	var known := Database.item(item.item_index)
	if base_index < 0 and known != null:
		base_index = known.base_item
	if base_index >= 0 and base_index != item.item_index:
		var base := Database.item(base_index)
		if base != null and not can_use_item(base):
			return false
	return item.item_index not in data.forbidden_items


## „ihm“/„ihr“ (Fall 3)
func dative_pronoun() -> String:
	return "ihr" if uses_female_forms() else "ihm"


## Verwandlungsbilder (child_male, child_female, dog), von `tools/chr.py` aus CHEADS2.NVF
const TRANSFORMATION_PORTRAITS := "res://assets/nlt/characters/portraits/%s.png"


## Angeschlagen aussehen (Portrait aus CHEADS2.NVF statt CHEADS.NVF): vergiftet, krank,
## hoechstens 9 LE oder unter einem Drittel der Hoechst-LE bei hoechstens 24 LE.
func looks_wounded() -> bool:
	@warning_ignore("integer_division")
	var low := life < max_life / 3 and life <= 24
	return active_poison() != 0 or active_disease() != 0 or life <= 9 or low


## Portrait nach Zustand: tot das Totenbild; in Kindgestalt (Harmlos) ein Junge bzw. ein
## Maedchen, in Hundegestalt (Adler, Wolf) ein Hund – fuer alle Helden dieselben Bilder aus CHEADS2.NVF
## (`TRANSFORMATION_PORTRAITS`, `tools/chr.py`); angeschlagen das zweite Bild, sonst das normale.
func current_portrait() -> Texture2D:
	if dead and portrait_dead != null:
		return portrait_dead
	var transformation := ""
	if has_spell_state(TimedEffect.Kind.CHILD_FORM):
		transformation = "child_female" if uses_female_forms() else "child_male"
	elif has_spell_state(TimedEffect.Kind.DOG_FORM):
		transformation = "dog"
	if not transformation.is_empty():
		var path := TRANSFORMATION_PORTRAITS % transformation
		if ResourceLoader.exists(path):
			return load(path)
	return portrait_texture(looks_wounded())


func spell_value(spell_name: String) -> int:
	return spells.get(spell_name, 0)


## Ein Zauber muss mindestens -5 betragen, um ueberhaupt gesprochen werden
## zu koennen (siehe `docs/charaktere/ZAUBER.md`).
func can_cast(spell_name: String) -> bool:
	return astral_energy > 0 and spell_value(spell_name) >= -5


## Laeuft ein Zauberzustand (`TimedEffect.Kind`, z. B. Licht von Flim Flam)?
func has_spell_state(kind: TimedEffect.Kind) -> bool:
	return spell_states.get(kind, 0) > 0


## Zauberkundig laut Klasse (`HeroClassData.spellcaster`; im Original Klasse >= 7)
## Gilt als Mann (divers: ja)
func is_male() -> bool:
	return gender != Gender.FEMALE


## Gilt als Frau (divers: ja)
func is_female() -> bool:
	return gender != Gender.MALE


## Weibliche Formen in Texten und Ton (Pronomen, Artikel, Stimme, Schreie, Kindgestalt): Frau, oder divers mit
## weiblicher Anrede (`voice_gender`). Nie für Bedingungen – dort `is_male`/`is_female`.
func uses_female_forms() -> bool:
	return gender == Gender.FEMALE or gender == Gender.DIVERSE and voice_gender == Gender.FEMALE


## Felder, die nicht in Spielstand und `.d2c` gehören: Texturen eigener Portraits (sie entstehen aus der Quelle neu,
## `SaveCodec` fragt das ab)
func transient_properties() -> PackedStringArray:
	var result := PackedStringArray()
	if PortraitCatalog.is_custom(portrait_source):
		result.append_array(["portrait", "portrait_large"])
	if PortraitCatalog.is_custom(portrait_wounded_source) or portrait_wounded_source.is_empty() \
			and PortraitCatalog.is_custom(portrait_source):
		result.append_array(["portrait_wounded", "portrait_wounded_large"])
	return result


func is_spellcaster() -> bool:
	return Database.hero_class(hero_class).spellcaster


## Anzeigename der Klasse, mit der zum Geschlecht passenden Endung.
## Klassenname in der Form der Anrede („Kriegerin“ auch für eine diverse Heldin mit weiblicher Anrede)
func class_title() -> String:
	return Database.hero_class(hero_class).display_name(Gender.FEMALE if uses_female_forms() else Gender.MALE)


## Vermoegen in Dukaten/Silberstuecken/Hellern, wie im Original angezeigt
## (10 Heller = 1 Silberstueck, 100 Heller = 1 Dukat).
## Gespeichert ist die Attacke auf `attack_base` (Regelwerk-Formel). Rechnet die Regelvariante
## wie DSA2 mit der Parade-Formel (`RuleOptions.attack_base_from_parry_formula`), wird die
## Differenz der beiden Grundwerte verschoben, die Verteilung des Spielers bleibt.
func attack(weapon_type: WeaponType) -> int:
	var value: int = attack_values.get(WEAPON_TYPE_NAMES[weapon_type], 0)
	if Settings.rules.attack_base_from_parry_formula:
		value += parry_base - attack_base
	return value


func parry(weapon_type: WeaponType) -> int:
	return parry_values.get(WEAPON_TYPE_NAMES[weapon_type], 0)


## Aendert sich ein Basiswert (etwa weil GE gesteigert wurde), verschiebt
## die Engine alle gespeicherten Waffenwerte um dieselbe Differenz - die
## vom Spieler gewaehlte Verteilung bleibt so erhalten. Attacke haengt nur
## an `attack_base`, Parade nur an `parry_base`.
func update_attack_base() -> int:
	var difference := super()
	if difference != 0:
		for type_name in WEAPON_TYPE_NAMES:
			attack_values[type_name] = attack_values.get(type_name, 0) + difference
	return difference


func update_parry_base() -> int:
	var difference := super()
	if difference != 0:
		for type_name in WEAPON_TYPE_NAMES:
			parry_values[type_name] = parry_values.get(type_name, 0) + difference
	return difference


## Traegt einen Waffentalentwert auf Attacke und Parade auf. Positive
## Werte duerfen frei verteilt werden, negative **muessen** abgezogen
## werden - die Summe der beiden Anteile ergibt immer den Talentwert.
## Gibt false zurueck, wenn die Aufteilung nicht zum Talentwert passt.
func distribute_weapon_bonus(weapon_type: WeaponType, to_attack: int, to_parry: int,
		skill_value: int) -> bool:
	if to_attack + to_parry != skill_value:
		push_warning("Held %s: Verteilung %d/%d passt nicht zum Talentwert %d"
			% [character_name, to_attack, to_parry, skill_value])
		return false
	var type_name := WEAPON_TYPE_NAMES[weapon_type]
	attack_values[type_name] = attack_base + to_attack
	parry_values[type_name] = parry_base + to_parry
	return true


## Getragenes Gewicht in Unzen: alle Gegenstaende am Koerper und im
## Rucksack, stapelbare mal Stueckzahl (siehe
## `docs/regeln/TRAGLAST_BEWEGUNG.md`).
func carried_weight() -> int:
	var total := 0
	for pair in [[body, body_counts], [backpack, backpack_counts]]:
		var items: Dictionary = pair[0]
		var count: Dictionary = pair[1]
		for slot in items:
			var item: Item = items[slot]
			if item != null:
				total += item.weight_ounces * (count.get(slot, 1) if item.stackable else 1)
	return total


## Die Nahkampfwaffe in der rechten Hand, wie der Kampf sie führt (`FightHeroSlot.weapon`): eine heile Waffe mit
## Nahkampftalent; sonst null (waffenlos)
func ready_weapon() -> Weapon:
	var item: Item = body.get(RIGHT_HAND_SLOT)
	# Wie im Original: eine Waffe, nicht zerbrochen, und kein Schuss- oder Wurfwaffen-Talent (7/8) – der
	# Speer (Speere, Talent 5) zählt im Nahkampf als Waffe, obwohl er auch geworfen werden kann (G15.2, R27)
	if item is Weapon and item.weapon_skill not in [Weapon.WeaponSkill.NONE, Weapon.WeaponSkill.FIREARMS,
				Weapon.WeaponSkill.THROWN] and not item.broken:
		return item
	return null


## Waffentalent der geführten Waffe (waffenlos ohne)
func ready_weapon_type() -> WeaponType:
	var w := ready_weapon()
	return (w.weapon_skill as int) as WeaponType if w != null else WeaponType.UNARMED


## AT mit der geführten Waffe vor der Attackeart: Talent-AT + Waffen-AT − BE/2, mindestens 0 (`FightHeroSlot`)
func ready_attack() -> int:
	var w := ready_weapon()
	@warning_ignore("integer_division")
	return maxi(0, attack(ready_weapon_type()) + (w.attack_mod if w else 0) + druid_dagger_bonus() - encumbrance / 2)


## A90 modern (Forum E-09): Führt ein Druide den Vulkanglasdolch (21) in der rechten Hand, ist er sein Ritualdolch –
## magisch, TP +1, AT +1, PA +1. Liefert den Zuschlag (0 = nicht).
func druid_dagger_bonus() -> int:
	if Settings.rules.druid_original or hero_class != HeroClass.DRUID:
		return 0
	var dagger := body.get(RIGHT_HAND_SLOT) as Weapon
	return DRUID_DAGGER_BONUS if dagger != null and dagger.item_index == VOLCANIC_GLASS_DAGGER and not dagger.broken else 0


## PA mit der geführten Waffe vor der Attackeart: Talent-PA + Waffen-PA − BE/2, bei ungerader BE noch −1
func ready_parry() -> int:
	var w := ready_weapon()
	@warning_ignore("integer_division")
	return maxi(0, parry(ready_weapon_type()) + (w.parry_mod if w else 0) + druid_dagger_bonus() - encumbrance / 2
		- encumbrance % 2)


## Ausdauer wie im Charakterbildschirm des Originals: aktuelle LE + aktuelle KK
func stamina() -> int:
	return life + attribute("KK")


## `movement_points` neu berechnen (`Ruleset.carrying`); nach jeder Aenderung am Inventar
## (`set_slot`) und an der KK (`ConditionRules.change_attribute`) und beim Laden
## (`GameState.load_hero`). Die Hast (+4, Axxeleratus) rechnet der Kampf dazu (`FightHeroSlot.round_bp`).
func update_movement_points() -> void:
	movement_points = GameState.rules.carrying.movement_points(self)


## „ihn“/„sie“ (Fall 2)
func accusative_pronoun() -> String:
	return "sie" if uses_female_forms() else "ihn"


## „seine“/„ihre“ (Fall 1)
func possessive_pronoun() -> String:
	return "ihre" if uses_female_forms() else "seine"
