class_name TravelPlaces
extends RefCounted
## Orte betreten und verlassen (G10.5, `docs/regeln/REISE.md` §3 und §7): Ankunft in einer Stadt bzw.
## im Sumpf (die Ankunftsdaten stehen an den Kreuzungen der Weltkarte), Wegweiser der Städte und
## Ausgänge der Dungeons zurück auf die Reise, Sonderziele nach Punktereignissen.
##
## Der Reisezustand des Originals `game_travel_location_state` ist der Merker `game_travel_location_state`: Punktereignisse
## setzen ihn auf ein Sonderziel (250–255) und beenden die Route (`route_ends_here`); danach führt
## `TravelMode` die Gruppe ans Ziel und setzt ihn auf 0 zurück.

const STATE_FLAG := &"game_travel_location_state"
## Reisezustand 1: Spielende (alle tot, Lagergefecht verloren, keiner mehr marschfähig)
const STATE_GAME_OVER := 1
## Reisezustand 4: die Gruppe ist in ein Gebäude eines Dorfs gegangen; zurück auf der Reise läuft das Punktereignis
## der Kreuzung erneut (Rückkehrtext, `TravelMode`)
const STATE_BUILDING := 4
## Reisezustand 6: ein Dorf verlassen, die Reise läuft weiter (danach 0)
const STATE_CONTINUE := 6
## Bis der Spielende-Bildschirm kommt (G13.2): eigener Hinweis, kein Originaltext
## FEATURE 28, Frage, ob die Gruppe die Stadt betritt: an Kreuzungen bis 20,
## außer Lowangen vor dem Orklager (7, 9) und dem besetzten Rorkvell (17, 18)
const TEXT_ENTER_TOWN := 28
const ASK_TOWN_LAST_ID := 20
const NO_TOWN_QUESTION: PackedInt32Array = [7, 9, 17, 18]
## Kreuzungen, die beim Ende der Route in eine Stadt führen (bis 20 und 103)
const TOWN_ARRIVAL_LAST_ID := 20
const TUNNEL_JUNCTION := 103
## Startkreuzung je Stadt und Wegweiser (`BuildingEntrance.building_number`; 0 = der einzige
## Wegweiser der Stadt); Tiefhusen 11 → 16 gibt es nur im Original-Ablauf
const SIGNPOSTS := {"KVIRASIM": {0: 1}, "GASHOK": {2: 2, 3: 3, 4: 4}, "FINSTER": {0: 5},
	"TIEFHUS": {7: 12, 8: 13, 9: 14, 10: 15, 11: 16}, "TJOLMAR": {12: 19, 13: 20}}
## Ausgänge der Dungeons, die im Ereignis mit Namen statt Kreuzung stehen (`exit_dungeon`)
const DUNGEON_EXITS := {"binge7": 106, "blut1": 171, "blut3": 170}
## Sonderziele: Karte, Feld, Blick, Merker := 1, Tagebuch (GLOBLTXT); die Gebäude 0x84
## (Gefängnis Gashok) und 0x11 (Ordensburg Lowangen) kommen mit ihren Ereignissen (G6.3)
const SPECIAL_TARGETS := {
	255: {"map": "GASHOK", "field": Vector2i(14, 11), "facing": 1},
	254: {"map": "BLUT2", "field": Vector2i(6, 23), "facing": 1,
		"flags": [&"blut2_was_imprisoned", &"blut2_imprisonment_running"]},
	253: {"map": "BLUT1", "field": Vector2i(30, 4), "facing": 1, "diary": 382},
	252: {"map": "BLUT3", "field": Vector2i(2, 16), "facing": 1, "diary": 382},
	251: {"map": "LOWANGEN", "field": Vector2i(29, 4), "facing": 2, "flags": [&"lowangen_returned_through_tunnel"]},
	250: {"map": "BINGE7", "field": Vector2i(1, 3), "facing": 1, "diary": 383},
}
## Name des Sonderziels der Ereignisknoten `travel_to` mit `special`
const SPECIAL_NAMES := {"arrest_gashok": 255}
## Merker des Sumpf-Punktereignisses (P44 …): gesetzt, sobald die Gruppe den Sumpf betritt
const SWAMP_FLAG := &"punkt_in_altsvellt_swamp"
const SWAMP_MAP := "NATURE"

## Ereignis-ID → Editor-Datei (einmal aus dem Ereigniskatalog gelesen)
static var _event_paths := {}


## Datei eines Ereignisses der Editor-Dateien („punkt.P22“), leer = unbekannt
static func event_path(event_id: String) -> String:
	if _event_paths.is_empty():
		for entry in EventCatalog.entries():
			_event_paths[entry.id] = entry.path
	return _event_paths.get(event_id, "")


## Fragt das Original beim Erreichen der Kreuzung, ob die Gruppe die Stadt betreten will?
static func asks_to_enter(junction: TravelJunction) -> bool:
	return junction != null and junction.leads_to_location() and junction.id <= ASK_TOWN_LAST_ID \
		and not junction.id in NO_TOWN_QUESTION


## Führt das Ende der Route an dieser Kreuzung in einen Ort (Stadt bis 20 und 103, Sumpf)?
static func arrival_at_end(junction: TravelJunction) -> bool:
	return junction != null and junction.leads_to_location() and (junction.id <= TOWN_ARRIVAL_LAST_ID
		or junction.id == TUNNEL_JUNCTION or junction.arrival_map == "NATURE")


## Die Gruppe betritt den Ort der Kreuzung (Stadttor bzw. Sumpfeingang); sie bleibt in der Reiselage an
## dieser Kreuzung, damit sie dort wieder aufbricht
static func enter_at(junction: TravelJunction) -> void:
	var party := GameState.active()
	if party.travel != null:
		party.travel.stop_at(junction.id)
		party.travel.plan = PackedInt32Array()
	enter_place(junction.arrival_map, junction.arrival_field, junction.arrival_facing)
	# Tagebuch „Wir sind heute in %s angekommen“ (GLOBLTXT 378; nur Städte, `DiarySystem`)
	EventBus.town_entered.emit(junction.arrival_map)


## In die Erkundung einer Karte wechseln (ohne Hauptszene, etwa im Prüflauf, nur die Lage der Gruppe)
static func enter_place(map: String, field: Vector2i, facing: int) -> void:
	GameState.world.set_flag(STATE_FLAG, 0)
	if SceneRouter.slot == null:
		var party := GameState.active()
		party.map = map
		party.field = field
		party.facing = facing
		return
	SceneRouter.change_mode(&"exploration", {"map": map, "field": field, "facing": facing})


## Sonderziel 250–255 (Reisezustand bzw. `special` eines `travel_to`): Ort betreten, Merker,
## Tagebuch; false = kein Sonderziel
static func enter_special(state: int) -> bool:
	if not SPECIAL_TARGETS.has(state):
		return false
	var target: Dictionary = SPECIAL_TARGETS[state]
	for flag: StringName in target.get("flags", []):
		GameState.world.set_flag(flag, 1)
	if target.has("diary"):
		GameState.world.add_diary(NltTexts.text("GLOBLTXT", target.diary))
	enter_place(target.map, target.field, target.facing)
	return true


## Spielende (Reisezustand 1): Merker setzen und melden; den Bildschirm zeigt `GameOver` (G13.2, Grund 1 wie
## bei toter Gruppe: Bild DEATH)
static func game_over() -> void:
	GameState.world.set_flag(STATE_FLAG, STATE_GAME_OVER)
	EventBus.game_over.emit(1)


## Ist das Spiel zu Ende (Reisezustand 1)?
static func is_game_over() -> bool:
	return GameState.world.flag(STATE_FLAG) == STATE_GAME_OVER


## Startkreuzung beim Verlassen der Stadt `map` über den Wegweiser `number` (−1 = unbekannt)
static func signpost_junction(map: String, number: int) -> int:
	var town: Dictionary = SIGNPOSTS.get(MapLoader.place_of(map), {})
	if town.has(number):
		return town[number]
	return town.values()[0] if not town.is_empty() else -1


## Ausgang eines Dungeons: Kreuzung als Zahl oder Name (`DUNGEON_EXITS`), −1 = unbekannt
static func dungeon_exit(argument: String) -> int:
	if argument.is_valid_int():
		return argument.to_int()
	return DUNGEON_EXITS.get(argument.to_lower(), -1)


## Auf die Reise an Kreuzung `junction` (Wegweiser, Dungeon-Ausgang, Tunnel)
static func leave_to(junction: int) -> void:
	GameState.world.set_flag(STATE_FLAG, 0)
	var party := GameState.active()
	party.building = 0
	if SceneRouter.slot == null:
		if party.travel == null:
			party.travel = TravelPosition.new()
		party.travel.stop_at(junction)
		party.map = TravelMode.MAP_NAME
		return
	SceneRouter.change_mode(&"travel", {"junction": junction})


## Der Wegweiser auf dem Feld der Gruppe oder davor: seine Nummer (0, wenn keiner da ist)
static func signpost_here() -> int:
	var map := EventLocation.map()
	var party := GameState.active()
	if map == null:
		return 0
	for field in [party.field, party.field + BuildingEntrance.DIRECTIONS[party.facing]]:
		var entrance := map.entrance_at(field)
		if entrance != null and entrance.building_type == BuildingEntrance.Type.SIGNPOST:
			return entrance.building_number
	return 0
