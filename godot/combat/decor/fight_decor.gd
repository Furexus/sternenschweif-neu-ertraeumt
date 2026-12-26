class_name FightDecor
extends RefCounted
## Eigene Dekoration der Kampffelder (Ergänzung A122, docs/formate/KAMPFSZENEN.md 6): Bäume, Felsen, Sträucher des
## Originals werden zum Teil gegen Varianten mit genau denselben Feldern getauscht, dazu kommen Zusätze (Fässer, Wagen,
## Säulen …), Wandschmuck und flache Zier. Mauern und Holzwände bekommen Stück für Stück andere Bilder mit denselben
## Feldern, der Boden Wasser, Sumpf und Wege (`FightGround`); im Winter liegt draußen Schnee. Grafiken: tools/dekoration_grafik.py.
##
## Die Regeln, damit jeder Kampf spielbar bleibt:
## - Ein Tausch belegt dieselben Felder und sperrt die Sicht wie das Original.
## - Ein Zusatz steht nur auf freien Feldern, mit Abstand zu allen Startplätzen, und zerschneidet das Brett nicht – weder
##   für Figuren auf einem Feld noch für große (2 × 2, 3 × 3).
## - Was die Sicht auf dahinter stehende Figuren nimmt, steht nur, wo dahinter kaum Platz ist.
##
## Feste Kämpfe tragen ihre Verteilung in der Szene (Ebenen `Decor` und `FlatDecor`, im Editor sichtbar); Zufallskämpfe
## (`FightScene.shuffle_decor`) würfeln sie beim Start neu.

const TILESET := "res://combat/decor/fight_decor.tres"
const DATA := "res://assets/eigen/fight/decor/decor.json"
## Themen je Kampfnummer und feste Plätze ("place"), von Hand änderbar; wirkt beim Bau der Szenen
const BOARDS := "res://combat/decor/board_themes.json"

const NATURE: PackedStringArray = ["forest", "steppe", "river_meadow", "mountain", "swamp"]
const OUTDOORS: PackedStringArray = ["forest", "steppe", "river_meadow", "mountain", "swamp", "town", "market", "road", "camp", "graveyard"]
## Landschaft der Reise (`TravelRoute.LANDSCAPE_IDS`) → Thema
const LANDSCAPES := {"steppe": "steppe", "forest": "forest", "river_meadow": "river_meadow", "swamp": "swamp",
	"mountains": "mountain", "mountain_valley": "mountain"}
## Karte (Anfang ihres Namens) → Themen
const MAPS := {"BINGE7": ["cave", "mine"], "BINGE": ["mine"], "BLUT3": ["prison", "castle"], "BLUT": ["castle"],
	"PHEX": ["temple", "crypt"], "FINAL": ["temple", "castle"], "FINSTER": ["mine"], "NATURE": ["swamp"]}

## Originalobjekte, die zusammen ein Ding bilden: Hauptstück → Klasse und übrige Stücke [Nummer, dx, dy]
const GROUPS := {
	86: ["tree", []], 73: ["large", [[72, -1, 0]]], 81: ["large", [[80, -1, 0]]], 83: ["large", [[82, -1, 0]]],
	85: ["large", [[84, -1, 0]]], 67: ["pair", [[66, -1, 0]]], 69: ["pair", [[68, -1, 0]]], 65: ["rock", []], 70: ["rock", []],
	71: ["rock", []], 74: ["shrub", []], 75: ["shrub", []], 76: ["shrub", []], 78: ["thicket", [[77, -1, 0], [79, 0, 1]]],
}
## So viele der Originalobjekte bleiben (Prozent)
const KEEP := {"tree": 25, "large": 45, "pair": 45, "rock": 50, "shrub": 40, "thicket": 35}
## So viele Arten je Klasse mischt ein Brett
const KINDS := {"tree": 3, "large": 3, "pair": 2, "rock": 2, "shrub": 4, "thicket": 2}
## Hohe Mauerstücke, deren Schauseite nach links unten bzw. rechts unten zeigt
const WALL_LEFT := [4, 5, 6]
const WALL_RIGHT := [1, 2, 3]
## Ebene je Klasse (sonst `Decor`)
const LAYERS := {"flat": "%FlatDecor", "masonry": "%Masonry"}
const WALL_SHARE := 22
## Abstand der Zusätze zu Startplätzen
const START_DISTANCE := 2
## Bereich des Bilds (320 × 200), in dem Neues steht, und Lage des Bretts darin (Feld (0, 0) = Fußpunkt (10, 116))
const SCREEN := Rect2(8, 24, 304, 170)
const BOARD_OFFSET := Vector2(0, 111)
## So viele begehbare Felder darf etwas Dichtes höchstens verdecken
const MAX_HIDDEN := 5
## Größe einer Figur auf dem Brett (Pixel), für die Verdeckung
const FIGURE_SIZE := Vector2(16, 36)

## Mauerstücke des Originals (FIGHTOBJ) → [Art, Stück der eigenen Wand ohne Lage]; Aufbau in tools/dekoration_waende.py
const MASONRY := {
	0: ["stone", "highS"], 1: ["stone", "highR"], 2: ["stone", "highR"], 3: ["stone", "highR"], 4: ["stone", "highL"],
	5: ["stone", "highL"], 6: ["stone", "highL"], 7: ["stone", "highE"], 8: ["stone", "highV"], 9: ["stone", "highA"],
	10: ["stone", "lowS"], 11: ["stone", "lowR"], 12: ["stone", "lowR"], 13: ["stone", "lowR"], 14: ["stone", "lowL"],
	15: ["stone", "lowL"], 16: ["stone", "lowL"], 17: ["stone", "lowE"], 18: ["stone", "lowV"], 19: ["stone", "lowA"],
	20: ["thin", "highR"], 21: ["thin", "highR"], 22: ["thin", "highR"], 23: ["thin", "highR"], 24: ["thin", "highL"],
	25: ["thin", "highL"], 26: ["thin", "highL"], 27: ["thin", "highL"], 28: ["thin", "highL"], 29: ["thin", "highL"],
	30: ["thin", "lowR"], 31: ["thin", "lowR"], 32: ["thin", "lowR"], 33: ["thin", "lowR"], 34: ["thin", "lowL"],
	35: ["thin", "lowL"], 36: ["thin", "lowL"], 37: ["thin", "lowL"], 38: ["thin", "lowL"], 39: ["thin", "lowL"],
}
## Türteile des Originals (nur im dynamischen Kampf 171) → Stück der eigenen Tür samt Lage
const DOORS := {
	108: "lowU0", 109: "lowU1", 110: "lowU2", 111: "lowU3", 112: "lowT0", 113: "lowT1", 114: "lowT2", 115: "lowT3",
	116: "highU0", 117: "highU1", 118: "highU2", 119: "highU3", 120: "highT0", 121: "highT1", 122: "highT2", 123: "highT3",
}
## Das Muster einer Wand läuft über so viele Felder
const WALL_PERIOD := 4
## So oft bleiben die Wände des Originals stehen (Prozent)
const KEEP_WALLS := {"stone": 25, "thin": 15}
## Platzhalter-Namen des Bodens in `decor_placements`: "~water" … (`FightGround.NAMES`), Felder unter "fields"
const GROUND := "~"

## Stand der Verteilung (`FightScene.decor_version`): Feste Bretter aus einer älteren Einrichtung der Originaldaten werden beim
## Kampfbeginn so neu verteilt, wie der heutige Bau der Szenen es täte. 2 = große Motive
const VERSION := 2

## Themen unter einem Dach
const INDOORS: Array[String] = ["house", "tavern", "prison", "office", "temple", "mine", "cave", "castle"]

static var _data: Dictionary = {}
static var _walls: Dictionary = {}
static var _classes: Dictionary = {}
static var _boards: Dictionary = {}
static var _tiles: Dictionary = {}   # Name → [Atlaskoordinate je Stück]


static func data() -> Dictionary:
	if _data.is_empty():
		var json := _json(DATA)
		_data = json.get("decor", {})
		_walls = json.get("walls", {})
	return _data


## Wandstile: Name → {title, kind (stone, thin), themes, weight, ornaments}
static func walls() -> Dictionary:
	data()
	return _walls


## Namen aller Dekorationen einer Klasse
static func of_class(group: String) -> Array:
	if _classes.is_empty():
		for decor_name: String in data():
			var key: String = _data[decor_name]["class"]
			if not _classes.has(key):
				_classes[key] = []
			(_classes[key] as Array).append(decor_name)
	return _classes.get(group, [])


## Eintrag eines Bretts: {"themes": […], "place": [[Name, x, y], …], "shuffle": bool}
static func board(number: int) -> Dictionary:
	if _boards.is_empty():
		_boards = _json(BOARDS)
	return _boards.get(str(number), {})


static func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


# --- Im Spiel ----------------------------------------------------------------------------------------------------------

## Dekoration beim Kampfbeginn: Schalter A122, Zufallskämpfe neu würfeln, gespeicherte Kämpfe wie gespeichert.
## `travel_landscape`: Landschaft der Reise (`TravelRoute.LANDSCAPE_IDS`) oder leer; `enabled`: Schalter A122 modern; `place`: feste
## Plätze eines Ereignisses ([[Name, x, y], …], Kampfknoten `decor_place`), der Rest des Bretts wird darum herum verteilt, bei festen Kämpfen immer gleich
static func setup(scene: FightScene, map_name: String, travel_landscape: String, enabled: bool,
		saved: Dictionary, place: Array = []) -> void:
	if not saved.is_empty():
		clear(scene)   # ältere Spielstände kennen keine Dekoration
		apply(scene, saved.get("decor", []))
		if saved.has("decor") and not scene.decor_placements.is_empty():
			_freeze(scene, is_winter(scene, themes_here(scene, map_name, travel_landscape)))
		return
	if not enabled:
		clear(scene)
		return
	var themes := themes_here(scene, map_name, travel_landscape)
	var winter := is_winter(scene, themes)
	var snow := winter and FightWeather.snowy_boards()
	var dry := Settings.rules.no_fight_water
	if scene.shuffle_decor or scene.has_meta(&"plan") or not place.is_empty():
		clear(scene)
		# Ereignisse mit festen Plätzen sind feste Kämpfe: jedes Mal dieselbe Verteilung
		var number := randi() if scene.shuffle_decor or scene.has_meta(&"plan") else hash([scene.fight_id, place])
		apply(scene, plan(scene, themes, number, place, snow, dry))
	elif not scene.decor_placements.is_empty() and (snow or dry and has_water(scene.decor_placements) or scene.decor_version < VERSION):
		# feste Bretter: mit Schnee, ohne Wasser (A129) bzw. aus älteren Spieldaten neu verteilt, immer gleich
		clear(scene)
		apply(scene, plan(scene, themes, scene.fight_id, board(scene.fight_id).get("place", []), snow, dry))
	_freeze(scene, winter)


## Liegt Wasser, Furt oder Sumpf in der Verteilung?
static func has_water(placements: Array) -> bool:
	return placements.any(func(entry: Dictionary) -> bool: return entry.name in ["~water", "~ford", "~swamp"])


## Winter in der Landschaft: Schnee (Schalter A123) und Eis auf dem Wasser
static func _freeze(scene: FightScene, winter: bool) -> void:
	var ground := scene.get_node("%Ground") as FightGround
	ground.fields = scene.board_fields()
	ground.snow = winter and FightWeather.snowy_boards()
	ground.frozen = winter


## Liegt draußen in der Landschaft Schnee?
static func is_winter(scene: FightScene, themes: PackedStringArray) -> bool:
	if FightWeather.forced_snow >= 0:
		return FightWeather.forced_snow == 1
	return _background(scene) == "landback" and Array(themes).any(func(theme: String) -> bool: return theme in NATURE) \
		and GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER


## Themen des Orts: Dungeonkarte, sonst Landschaft der Reise, sonst die der Szene
static func themes_here(scene: FightScene, map_name: String, travel_landscape := "") -> PackedStringArray:
	for prefix: String in MAPS:
		if map_name.begins_with(prefix):
			return PackedStringArray(MAPS[prefix])
	var themes := scene.decor_themes.duplicate()
	if _background(scene) == "landback":
		var landscape: String = LANDSCAPES.get(travel_landscape, "")
		if not landscape.is_empty():
			for theme in NATURE:
				if themes.has(theme):
					themes.remove_at(themes.find(theme))
			themes.append(landscape)
	return themes if not themes.is_empty() else default_themes(_background(scene))


static func default_themes(background: String) -> PackedStringArray:
	return {"cityback": PackedStringArray(["town"]), "dungback": PackedStringArray(["castle"]),
		"shipback": PackedStringArray(["ship"])}.get(background, PackedStringArray(["forest"]))


## Kampf unter freiem Himmel (`FightWeather`)?
static func is_outdoors(scene: FightScene, map_name: String, travel_landscape := "") -> bool:
	var themes := Array(themes_here(scene, map_name, travel_landscape))
	return themes.any(func(theme: String) -> bool: return theme in OUTDOORS or theme == "ship") \
		and not themes.any(func(theme: String) -> bool: return theme in INDOORS)


static func _background(scene: FightScene) -> String:
	return (scene.get_node("Background") as Sprite2D).texture.resource_path.get_file().get_basename()


# --- Setzen und Entfernen -----------------------------------------------------------------------------------------------

## Dekoration entfernen, das Brett des Originals wiederherstellen
static func clear(scene: FightScene) -> void:
	for layer_name: String in ["%Masonry", "%Decor", "%FlatDecor"]:
		var layer := scene.get_node_or_null(layer_name) as TileMapLayer
		if layer != null:
			layer.clear()
	var ground := scene.get_node_or_null("%Ground") as FightGround
	if ground != null:
		ground.clear()
	for entry: Dictionary in scene.decor_placements:
		for object: Array in entry.get("removed", []):
			scene.place_object(int(object[0]), Vector2i(int(object[1]), int(object[2])))
	scene.decor_placements = []


static func apply(scene: FightScene, placements: Array) -> void:
	var objects: TileMapLayer = scene.get_node("%Objects")
	var out: Array = []
	for entry: Dictionary in placements:
		if (entry.name as String).begins_with(GROUND):
			(scene.get_node("%Ground") as FightGround).add(scene, entry)
			out.append(entry)
			continue
		var decor: Dictionary = data().get(entry.name, {})
		if decor.is_empty():
			continue   # Grafik gibt es nicht mehr: das Original bleibt stehen
		for object: Array in entry.get("removed", []):
			objects.erase_cell(FightScene.to_cell(Vector2i(int(object[1]), int(object[2]))))
		draw(scene, entry)
		out.append(entry)
	scene.decor_placements = out


## Die Kacheln einer einzelnen Dekoration setzen bzw. (`erase`) entfernen, ohne `decor_placements` zu ändern
static func draw(scene: FightScene, entry: Dictionary, tiles_too := true) -> void:
	var decor: Dictionary = data()[entry.name]
	var layer: TileMapLayer = scene.get_node(LAYERS.get(decor["class"], "%Decor"))
	var tiles := _tiles_of(layer.tile_set, entry.name)
	for i in tiles.size():
		var cell: Array = decor.parts[i].cell
		var at := FightScene.to_cell(Vector2i(int(entry.x) + int(cell[0]), int(entry.y) + int(cell[1])))
		if tiles_too:
			layer.set_cell(at, 0, tiles[i])
		else:
			layer.erase_cell(at)


static func erase(scene: FightScene, entry: Dictionary) -> void:
	draw(scene, entry, false)


static func _tiles_of(tile_set: TileSet, decor_name: String) -> Array:
	if _tiles.is_empty():
		var source := tile_set.get_source(0) as TileSetAtlasSource
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var tile := source.get_tile_data(coords, 0)
			var key: String = tile.get_custom_data("decor")
			if not _tiles.has(key):
				_tiles[key] = []
			var parts: Array = _tiles[key]
			var part: int = tile.get_custom_data("part")
			while parts.size() <= part:
				parts.append(Vector2i.ZERO)
			parts[part] = coords
	return _tiles.get(decor_name, [])


# --- Verteilen ----------------------------------------------------------------------------------------------------------

## Was wohin kommt (Eingabe für `apply`); das Brett muss dabei im Original stehen. `fixed` = [[Name, x, y], …] zuerst; `dry`: ohne
## Wasser und Sumpf (A129)
static func plan(scene: FightScene, themes: PackedStringArray, seed_value: int, fixed: Array = [], winter := false, dry := false) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var planner := FightDecorPlanner.new(scene, themes, rng, winter)
	planner.dry = dry
	return planner.run(fixed)
