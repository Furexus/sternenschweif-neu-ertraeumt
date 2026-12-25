class_name WorldState
extends RefCounted
## Weltzustand des Spielstands (`docs/GODOT_FAHRPLAN.md` 3.1, G1.4/G1.5), gehalten von
## `GameState.world`: Merker der Ereignisse, Götterstimmung, Gesprächszustand, Tagebuch. Die
## Spieluhr führt das Autoload `World` (`World.clock`), das Wetter steht hier (G2.4). Zeitgeber des
## Originals (Block RUNV des Spielstands) sind hier Zähler unter den Merkern (`lowangen_lodging_22_free_today` …).
## Gespeichert wird, was `@export` ist (`SaveCodec`).
##
## Merker sind `int`: Ja/Nein-Merker 0/1, Zähler beliebig. 0 heißt „nicht gesetzt“ und steht nicht
## im Dictionary, so bleibt der Spielstand klein. Die Namen stehen im Merkerkatalog
## (`Database.flags()`, `FlagCatalog`); ein unbekannter Name gibt eine Warnung (Tippfehler).

## Ein Merker hat einen neuen Wert
signal flag_changed(flag_name: StringName, value: int)
## Ein Tagebucheintrag ist dazugekommen oder weggefallen (`DiaryScreen` blättert neu)
signal diary_changed()

## So viele Götter kennt das Original (Praios … Rahja, Swafnir, Ifirn)
const GOD_COUNT := 14

## Gesetzte Merker: Name → Wert ≠ 0
@export var flags: Dictionary[StringName, int] = {}
## Götterstimmung: wie wohlgesonnen jeder Gott der Gruppe ist (Original: 14 Doppelwörter,
## `docs/regeln/ORTE_UND_EREIGNISSE.md`; im Startspielstand alle 0). Index =
## Gottesnummer 1-14 (`GameState.god_name`), Index 0 bleibt frei. Spenden, Opfer und Ereignisse
## ändern sie, Tempelwunder fragen sie ab (`GEBAEUDE.md`).
@export var god_favour: Array[int] = []
## Tempelwunder, die es nur einmal im Spiel gibt und die schon gewährt wurden (Hesindes Astralkraft, A88 modern)
@export var granted_miracles: Dictionary[StringName, bool] = {}
## Gesprächsthemen, die die Gruppe kennt (Ereigniseditor `learn_topic`, Original Block XDIA)
@export var known_topics: Dictionary[StringName, bool] = {}
## Ärger je Gespräch (Gesprächs-ID → Zähler `dialog_anger`, Original Block XDIA)
@export var dialog_anger: Dictionary[StringName, int] = {}
## Abklingzähler der Tavernengäste (Gesprächs-ID → Stunden; wie im Original W5 + 5 nach
## einem Gespräch, stündlich herunter, `TalkSystem`); solange er läuft, sitzt der Gast nicht am Tisch
@export var talk_cooldowns: Dictionary[StringName, int] = {}
## Zeitauslöser „alle n Minuten“: letzte Auslösung je Ereignis (`EventClockSystem`, `Clock.now`)
@export var clock_events: Dictionary[StringName, int] = {}
## Helden, die die Gruppe vorübergehend verlassen haben (Knoten Gruppe „hero_away“): Kennung → Name. Sie warten im Heldenpool am
## Platz `GameState.AWAY_PLACE`; wie im Original (Geiseln der Ordensburg) findet die Rückkehr sie über den Namen
@export var away_heroes: Dictionary[StringName, String] = {}
## Zurückgelassene questrelevante Gegenstände (Forum B-35, `LeftItems`): Ort („Karte:x,y“ bzw. „OVERLAND:Kreuzung“) →
## Liste aus {"item": Nummer, "count": Stück}
@export var left_items: Dictionary[String, Array] = {}
## Tagebuch (Original `DIARY.DAT`): je Eintrag Datum, Ort und Text (`TAGEBUCH.md`, `add_diary`); die
## Anzeige ist `DiaryScreen`, Kopf und Suche in `Diary` (G6.7)
@export var diary: Array[Dictionary] = []
## Würfelprotokoll (A117 modern, `RollLog`): Einträge wie im Tagebuch, höchstens `RollLog.MAX_ENTRIES`
@export var roll_log: Array[Dictionary] = []
## Gegnerarten, deren Werte ein Eigenschaften-Zauber verraten hat (A97, `EnemyNotes`): Monsternummer → Werte
@export var enemy_notes: Dictionary[int, Dictionary] = {}
## Das Spiel hat begonnen: Der erste Tempelbesuch hat den Rückblick ins Tagebuch
## geschrieben; erst danach schreiben Tempel und Gegenstände Einträge (`TAGEBUCH.md` 2)
@export var game_started := false
## Stehen die vorgefertigten Helden schon bereit, in der Gruppe oder im Tempel (`GameState.fill_temple_pool`)? Nur einmal je
## Spiel, damit gelöschte Helden nicht wiederkommen
@export var start_heroes_placed := false
## Nur im laufenden Spiel, nicht im Spielstand (G18.4, statt statischer Variablen): Seit dem letzten Kerker noch nicht auf eine freie
## Gruppe umgeschaltet (`CityGuard.after_event`). Ein neues Spiel bzw. Laden leert es (`clear`).
var jail_switch_pending := false
## Gegenstände, die die Gruppe schon einmal bekommen hat (Original `I_ENTRY.DAT`, fürs Tagebuch)
@export var received_items: Dictionary[int, bool] = {}
## Monsterarten, die die Gruppe schon besiegt hat (Original Block MONS, je Monsternummer): beim
## ersten Sieg volle AP, danach ein Zehntel (`KAMPF.md`, G11.8)
@export var defeated_monsters: Dictionary[int, bool] = {}
## Endkampf gegen den Drachen (Sonderkampf 0x493, KAMPF.md 16.5): verloren oder geflohen (danach entfällt die
## Eingangssequenz) und Arkandor hat die Gruppe verschont
@export var dragon_lost := false
@export var dragon_spared := false
## Zeitgeber in Ticks (`World.timers`, Original Block RUNV): Name → verbleibende Ticks
@export var timers: Dictionary[StringName, int] = {}
## Wetter (`World.weather`): interner Index 0–9 (−1 = noch nicht angelegt) und Wetterstufe 0–4
@export var weather_index := -1
@export var weather_level := 0
## Handel (`Ruleset.trade`): Läden, die heute nach einem Patzer beim Feilschen nicht mehr handeln
## (SHOP.DAT-Nummer), und je Markt die Tagesschwelle und ob der Verkäufer am
## Stand eine Frau ist; fehlt ein Markt, gilt sein Grundwert
@export var banned_shops: Dictionary[int, bool] = {}
@export var market_thresholds: Dictionary[int, int] = {}
@export var market_female_sellers: Dictionary[Vector2i, bool] = {}
## Handel: gekaufte (+) bzw. verkaufte (−) Stück je Gegenstand seit der letzten Preisänderung
## und die geänderten Grundpreise. Im Original nur im Speicher (nach dem Laden weg); der Port speichert sie.
@export var traded_items: Dictionary[int, int] = {}
@export var item_prices: Dictionary[int, int] = {}
## Tempel (TEMPLE.DAT-Nummer), die die Gruppe nie mehr hineinlassen (Rückruf
## `ban_from_temple` der Gespräche im Peraine-Tempel Kvirasim und im Phex-Tempel Lowangen)
@export var banned_temples: Dictionary[int, bool] = {}
## Gebuchtes Herbergszimmer (`Ruleset.inn`): Zimmerart (`lowangen_inn_room_rented`, `InnRules.Room`), übrige Tage,
## Karte der Stadt und Herberge, bezahlter Preis
@export var inn_lodging := 0
@export var inn_days := 0
@export var inn_map := ""
@export var inn_index := 0
@export var inn_paid := 0
## Herbergen, die die Gruppe hinauswerfen, und die belagerten Herbergen von
## Lowangen, die heute Betten haben
@export var banned_inns: Dictionary[int, bool] = {}
## Tavernen mit Hausverbot (Zechpreller, Runde nicht gezahlt, zu oft den Platz
## gewechselt)
@export var banned_taverns: Dictionary[int, bool] = {}
@export var inn_beds: Dictionary[int, bool] = {}
## Bordelle mit Hausverbot, weil die Gruppe nicht zahlen konnte
@export var banned_brothels: Dictionary[int, bool] = {}
## Schmieden mit Hausverbot nach einem Patzer beim Feilschen und was jede gerade
## repariert: Schmiede → {"item": Gegenstandsnummer, "since": `Clock.now`}
@export var banned_smiths: Dictionary[int, bool] = {}
@export var smith_repairs: Dictionary[int, Dictionary] = {}
## Das Stück selbst in der Werkstatt (F59: der Port gibt dasselbe Stück repariert zurück, nicht ein neues); fehlt es
## (Spielstand von vorher), gilt das Stück nach Nummer aus `smith_repairs`
@export var smith_items: Dictionary[int, Item] = {}
## Die drei Lagerhäuser: Nummer → Bestand und Zustand (`Ruleset.depot`)
@export var depots: Dictionary[int, DepotStock] = {}
## Ereignisläufer (G6.2): wie oft jeder Knoten „Der Reihe nach“ erreicht wurde („Ereignis/Knoten“ →
## Zahl) und die einmaligen Ereignisse, die schon liefen (Start `repeat: once`)
@export var sequence_counts: Dictionary[StringName, int] = {}
## Beute der Ereignisse (Knoten `loot`, Original SPOIL.DAT): Vorrat → {"items": [{"item", "count"}], "taken": bool}
@export var stocks: Dictionary[StringName, Dictionary] = {}
@export var finished_events: Dictionary[StringName, bool] = {}
## Wegenetz der Reise (`WorldMap`): im Spiel bekannt gewordene Abschnitte (SECTION Byte 9) und je
## Kreuzung die bekannten Richtungen (POINT Byte 1, Bitmaske); was zu Spielbeginn bekannt ist, steht
## in der Weltkarte
@export var travel_known_sections: Dictionary[int, bool] = {}
@export var travel_known_directions: Dictionary[int, int] = {}
## Orte der Weltkarte, an deren Kreuzung die Gruppe schon stand (Name des `TravelPlace`-Knotens); nur sie tragen
## auf der Karte ihren Namen (Forum D-07, Nutzerentscheidung 12.12.2026)
@export var travel_visited_places: Dictionary[String, bool] = {}
## Unterwegs (G10.6): Abstand der Verfolger, Zahl ihrer Angriffe (höchstens 5)
## und der Spieltag des letzten Mittagshalts (Wetterkrankheiten einmal am Tag)
@export var travel_pursuers := 0
@export var travel_pursuer_fights := 0
@export var travel_noon_day := -1
## Lager (G10.7): eine Nacht, die ein Lagergefecht unterbrochen hat – {"wake": `Clock.now` beim
## Aufwachen, "entered": Zahleneingabe der Nacht}; leer = keine
@export var camp_pending_night: Dictionary = {}
## A97 (CL-1): ein Claudibus hat das Dungeon-Lager für diese Nacht versiegelt; das Verlassen des Lagers löst das Siegel
@export var camp_sealed := false
## Lagerplan, der über die Lager hinweg bleibt (`CampMode`): "guards" (Namen je Schicht), "supplies" (Name),
## "herbs" ([Name, Stunden]); im Original nicht im Spielstand, der Port speichert sie mit
@export var camp_plan: Dictionary = {}


func _init() -> void:
	clear()


## Zähler, die im Original nicht mit 0 beginnen (G13.1a): Startwerte des Originals.
## Alle übrigen Merker beginnen dort mit 0 (geprüft 14.11.2026).
const START_COUNTERS := {
	&"binge2_altar_coins_heller": 3530,      # `binge2_altar_coins_heller` (32 Bit), Münzen in der Altarmulde
	&"binge7_treasure_coins_heller": 500000, # `binge7_treasure_coins_heller` (32 Bit), Schatztruhe
	&"suempfe_rantzen_remaining": 20,        # `suempfe_rantzen_remaining`, beim Spielbeginn gesetzt
}


## Startwerte der Abschnittszähler (SECTION Byte 8, `reise_a<n>_event_state`): Auslöser des Abschnittsereignisses, den
## die Ereignisse im Spiel ändern (`REISE.md` §2). Erzeugt von `tools/dsa_ereignisse/erzeuge.py`.
const SECTION_STATES_PATH := "res://data/dsa/travel_section_states.json"

static var _section_states: Dictionary = {}


## Name des Zählers für SECTION Byte 8 von Abschnitt `section`
static func section_state_name(section: int) -> StringName:
	return StringName("reise_a%d_event_state" % section)


## Startwerte aller Abschnittszähler ≠ 0 (Name → Wert), einmal aus der Datei gelesen
static func section_start_states() -> Dictionary:
	if _section_states.is_empty():
		var text := FileAccess.get_file_as_string(SECTION_STATES_PATH)
		var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
		if data is Dictionary:
			for key: String in data.get("states", {}):
				_section_states[StringName(key)] = int(data.states[key])
		else:
			push_warning("WorldState: %s fehlt" % SECTION_STATES_PATH)
	return _section_states


## Alles auf den Anfang eines neuen Spiels (Verbindungen an `flag_changed` bleiben)
func clear() -> void:
	flags.clear()
	flags.merge(START_COUNTERS)
	flags.merge(section_start_states())
	known_topics.clear()
	dialog_anger.clear()
	talk_cooldowns.clear()
	clock_events.clear()
	away_heroes.clear()
	left_items.clear()
	diary.clear()
	roll_log.clear()
	enemy_notes.clear()
	game_started = false
	start_heroes_placed = false
	jail_switch_pending = false
	received_items.clear()
	defeated_monsters.clear()
	dragon_lost = false
	dragon_spared = false
	timers.clear()
	weather_index = -1
	weather_level = 0
	banned_shops.clear()
	market_thresholds.clear()
	market_female_sellers.clear()
	traded_items.clear()
	item_prices.clear()
	banned_temples.clear()
	inn_lodging = 0
	inn_days = 0
	inn_map = ""
	inn_index = 0
	inn_paid = 0
	banned_inns.clear()
	banned_taverns.clear()
	inn_beds.clear()
	banned_brothels.clear()
	banned_smiths.clear()
	smith_repairs.clear()
	smith_items.clear()
	depots.clear()
	sequence_counts.clear()
	stocks.clear()
	finished_events.clear()
	travel_known_sections.clear()
	travel_known_directions.clear()
	travel_visited_places.clear()
	travel_pursuers = 0
	travel_pursuer_fights = 0
	travel_noon_day = -1
	camp_pending_night.clear()
	camp_sealed = false
	camp_plan.clear()
	god_favour.clear()
	god_favour.resize(GOD_COUNT + 1)
	granted_miracles.clear()


## Gunst eines Gottes ändern (Götterstimmung, 1–`GOD_COUNT`)
func change_favour(god: int, amount: int) -> void:
	if god < 1 or god >= god_favour.size() or amount == 0:
		return
	god_favour[god] += amount
	EventBus.favour_changed.emit(god, amount, god_favour[god])


## Tagebucheintrag (Art 0 Spiel, Art 1 eigener Eintrag `own`): Datum und Uhrzeit aus der
## Spielzeit, Karte und Stadt der Gruppe (`Diary.current_town`), Text, Kennung `entry_id` (zum Löschen per Ereignis,
## "" = keine). Leere Texte schreibt er nicht. Meldet `diary_changed`.
func add_diary(text: String, entry_id := "", own := false) -> Dictionary:
	if text.strip_edges().is_empty():
		return {}
	var entry := diary_stamp()
	entry.merge({"text": text, "id": entry_id, "own": own})
	diary.append(entry)
	diary_changed.emit()
	return entry


## Datum, Uhrzeit, Karte und Stadt für einen neuen Eintrag
func diary_stamp() -> Dictionary:
	var clock: Clock = World.clock
	return {"day": clock.day, "month": clock.month, "year": clock.year, "time": clock.now(),
		"place": GameState.active().map, "town": Diary.current_town()}


## Eigener Eintrag des Spielers (Tagebuch „Schreiben“); bekommt eine eigene Kennung „own.<n>“
func add_own_diary(text: String) -> Dictionary:
	var number := 1
	for entry: Dictionary in diary:
		var id := str(entry.get("id", ""))
		if id.begins_with("own."):
			number = maxi(number, id.trim_prefix("own.").to_int() + 1)
	return add_diary(text, "own.%d" % number, true)


## Alle Einträge mit dieser Kennung löschen (Ereignisknoten Tagebuch „löschen“, eigener Eintrag im Tagebuch);
## liefert, wie viele es waren
func remove_diary(entry_id: String) -> int:
	if entry_id.is_empty():
		return 0
	var before := diary.size()
	diary.assign(diary.filter(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) != entry_id))
	if diary.size() != before:
		diary_changed.emit()
	return before - diary.size()


## Wert des Merkers, 0 = nicht gesetzt
func flag(flag_name: StringName) -> int:
	return flags.get(flag_name, 0)


func is_set(flag_name: StringName) -> bool:
	return flags.has(flag_name)


## Merker setzen (Ja/Nein: 1 bzw. 0, Zähler: beliebig)
func set_flag(flag_name: StringName, value := 1) -> void:
	if not Database.flags().has(flag_name):
		push_warning("WorldState: Merker '%s' steht nicht im Katalog" % flag_name)
	if value == flag(flag_name):
		return
	if value == 0:
		flags.erase(flag_name)
	else:
		flags[flag_name] = value
	flag_changed.emit(flag_name, value)


## Zähler um `amount` ändern; liefert den neuen Wert
func add_to_flag(flag_name: StringName, amount: int) -> int:
	set_flag(flag_name, flag(flag_name) + amount)
	return flag(flag_name)
