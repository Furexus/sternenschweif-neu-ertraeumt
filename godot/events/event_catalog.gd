class_name EventCatalog
extends RefCounted
## Alle Ereignisse der DSA-Editor-Dateien mit Bereich, Startorten und Auslöser (für die Debug-Konsole,
## `event`): Städte, Dungeons, feste Reiseereignisse (Abschnitte, Punkte) und Zufallsbegegnungen der
## Reise (Datei mit Kategorie `overland_random`) bzw. der Straßen (`local_random`).
##
## Startorte: die Ortsbedingungen am Anfang des Ereignisses (Straßenereignisse), sonst der Ort der Datei
## (`GameContent.file_places`), für die gemeinsamen Stadtereignisse die Städte aus ihrem Auslöser (`GameContent.event_places`).

## Ordner der Ereignisse und Gespräche: `GameContent.events_dir`, `dialog_dirs`

## Bereiche in der Reihenfolge der Auswahl
enum Area { ALL, CITIES, CITY_RANDOM, DUNGEONS, TRAVEL_SECTIONS, TRAVEL_POINTS, TRAVEL_RANDOM, TRAVEL_CAMP }
const AREA_NAMES := {Area.ALL: "Alle", Area.CITIES: "Städte (fest)", Area.CITY_RANDOM: "Städte (Zufall, Straße)",
	Area.DUNGEONS: "Dungeons", Area.TRAVEL_SECTIONS: "Reise: feste Ereignisse der Abschnitte",
	Area.TRAVEL_POINTS: "Reise: feste Ereignisse an Kreuzungen", Area.TRAVEL_RANDOM: "Reise: Zufallsbegegnungen",
	Area.TRAVEL_CAMP: "Reise: Lager (nachts, morgens)"}
## Orte des Katalogs, Städte, Ort je Datei, Orte gemeinsamer Ereignisse und Sonderkämpfe stehen in `GameContent`
## (`place_names`, `cities`, `file_places`, `event_places`, `special_fights`; G18.9)
## Kampf mit Gegnergruppen des Ereignisses statt fester Aufstellung (keine Kampfszene, G6.4)
const RANDOM_FIGHT := 171


## Ein Ereignis: Datei, Kennung, Titel, Bereich, Startorte, Auslöser des Originals (`where`, Zufallschance),
## Zahl der offenen und verdeckten Proben, Kämpfe (Nummern in FIGHT.LST)
class Entry:
	var path := ""
	var id := ""
	var title := ""
	var area := Area.ALL
	var places := PackedStringArray()
	var trigger := ""
	var open_checks := 0
	var hidden_checks := 0
	var fights := PackedInt32Array()

	## „O1 V2“: offene und verdeckte Proben (auch die verdeckte Probe des Auslösers)
	func checks_text() -> String:
		var parts := PackedStringArray()
		if open_checks > 0:
			parts.append("O%d" % open_checks)
		if hidden_checks > 0:
			parts.append("V%d" % hidden_checks)
		return " ".join(parts)

	## „77 orkangriff, 78 …“: Kampfnummer und Name der Kampfszene (`SceneRouter.fight_scene`)
	func fights_text(scene_names: Dictionary) -> String:
		return ", ".join(Array(fights).map(func(number: int) -> String:
			if number == RANDOM_FIGHT:
				return "171 Zufallskampf (Gegnergruppen)"
			if GameContent.active().special_fights.has(number):
				return "%d Sonderkampf %s" % [number, GameContent.active().special_fights[number]]
			return "%d %s" % [number, scene_names.get(number, "(keine Szene)")]))

	## „Kvirasim, Gashok“, alle sechs Städte als „alle Städte“
	func places_text() -> String:
		var content := GameContent.active()
		if places.size() == content.cities.size() and Array(content.cities).all(func(city: String) -> bool: return city in places):
			return "alle Städte"
		return ", ".join(Array(places).map(func(place: String) -> String: return content.place_names.get(place, place)))


## Kennung → Datei aller Ereignisse (`path_of`; schlank, ohne den Katalog durchzusehen) und der Katalog (`entries`),
## je einmal aufgebaut: Der Katalog sieht alle Knoten aller Ereignisse durch (etwa 0,3 s) – im Spielablauf nur über
## `path_of`, nie bei jedem Schritt
static var _paths := {}
static var _entries: Array[Entry] = []

## Alle Ereignis- und Gesprächsdateien (Pfad → EditorFile), einmal geladen und **festgehalten**: Godot gibt eine
## Ressource frei, sobald niemand sie hält, und liest sie beim nächsten `load()` neu ein (eine große .devt etwa
## 20–50 ms, alle zusammen rund 0,25 s). `Database` lädt sie beim Programmstart; danach ist jedes `load()` einer
## solchen Datei sofort da. Vorher hingen der erste Schritt (Uhr- und Merkerauslöser lasen alle Dateien) und das
## erste Gespräch in einem Gebäude.
const EXTENSIONS: PackedStringArray = ["devt", "evt", "dtlk", "tlk"]
static var _files := {}


## Alle Ereignis- und Gesprächsdateien (Pfad → EditorFile), beim ersten Aufruf geladen und festgehalten
static func files() -> Dictionary:
	if _files.is_empty():
		_files = _load_files()
	return _files


## Die Ereignisdateien (`GameContent.events_dir`) in Dateireihenfolge: Dateiname → EditorFile
static func event_files() -> Dictionary:
	var result := {}
	for path: String in files():
		if path.begins_with(GameContent.active().events_dir):
			result[path.get_file()] = files()[path]
	return result


## Nach einem Sprachwechsel (Settings.language_changed): die Gesprächsdateien neu laden, damit Gespräche mit
## eigenem Aufbau in der neuen Textsprache gelten (EditorFileLoader.language_dir)
static func reload_dialogs() -> void:
	if _files.is_empty():
		return
	for path: String in _files.keys():
		if path.get_extension() in ["dtlk", "tlk"]:
			var file: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
			if file is EditorFile:
				_files[path] = file


static func _load_files() -> Dictionary:
	var result := {}
	for dir: String in [GameContent.active().events_dir] + Array(GameContent.active().dialog_dirs):
		for file_name in ResFiles.list(dir):
			if file_name.get_extension() in EXTENSIONS:
				var file: Resource = ResourceLoader.load(dir + file_name)
				if file is EditorFile:
					result[dir + file_name] = file
	return result


## Die Ereignisdatei zu einer Kennung („strasse.S16“ oder nur „S16“), "" = keine
static func path_of(id: String) -> String:
	if _paths.is_empty():
		for file_name: String in event_files():
			for flow_id: String in (event_files()[file_name] as EditorFile).flows:
				_paths[flow_id.to_lower()] = GameContent.active().events_dir + file_name
				_paths[flow_id.to_lower().get_slice(".", 1)] = GameContent.active().events_dir + file_name
	return _paths.get(id.strip_edges().to_lower(), "")


## Alle Einträge, nach Datei und Reihenfolge darin (einmal aufgebaut; `refresh` baut neu)
static func entries(refresh := false) -> Array[Entry]:
	if not _entries.is_empty() and not refresh:
		return _entries
	var result: Array[Entry] = []
	var loaded := event_files()
	for file_name: String in loaded:
		if file_name.get_extension() != "devt":
			continue
		var file: EditorFile = loaded[file_name]
		var area := _area(file_name, file.category)
		for flow: EditorFlow in file.flows.values():
			var entry := Entry.new()
			entry.path = GameContent.active().events_dir + file_name
			entry.id = flow.id
			entry.title = _plain(flow.title)
			entry.area = area
			entry.places = start_places(flow)
			if entry.places.is_empty():
				entry.places = PackedStringArray(GameContent.active().event_places.get(flow.id, GameContent.active().file_places.get(file_name.get_basename(), [])))
			var start := flow.start()
			for node: Dictionary in flow.nodes.values():
				match node.get("type"):
					"check":
						entry.open_checks += 1
					"hidden_check":
						entry.hidden_checks += 1
					"combat":
						if not int(node.get("enemies", -1)) in entry.fights:
							entry.fights.append(int(node.get("enemies", -1)))
			if start.get("trigger") is Dictionary and start.trigger.get("hidden_check") is Dictionary:
				entry.hidden_checks += 1
			entry.trigger = _plain(str(start.get("where", "")))
			var trigger: Variant = start.get("trigger")
			if trigger is Dictionary and trigger.get("chance") != null and float(trigger.chance) > 0.0:
				entry.trigger = "%s %%, %s" % [trigger.chance, entry.trigger]
			result.append(entry)
	_entries = result
	return result


## Einträge eines Bereichs bzw. eines Startorts (`place`, leer = alle), dazu ein Suchtext (Kennung,
## Titel, Orte, Auslöser; leer = alle)
static func find(area: Area, search := "", place := "") -> Array[Entry]:
	var wanted := search.strip_edges().to_lower()
	var result: Array[Entry] = []
	for entry in entries():
		if area != Area.ALL and entry.area != area:
			continue
		if not place.is_empty() and not place in entry.places:
			continue
		if wanted.is_empty() or wanted in ("%s %s %s %s" % [entry.id, entry.title, entry.places_text(), entry.trigger]).to_lower():
			result.append(entry)
	return result


## Orte, an denen Ereignisse starten, mit ihrer Zahl, in der Reihenfolge von `GameContent.active().place_names`
static func places() -> Dictionary:
	var counts := {}
	for entry in entries():
		for place in entry.places:
			counts[place] = counts.get(place, 0) + 1
	var ordered := {}
	for place: String in GameContent.active().place_names:
		if counts.has(place):
			ordered[place] = counts[place]
	return ordered


## Kampfnummer → Name der Kampfszene (`combat/fights/dsa/fight_NNN_<name>.tscn`)
static func fight_scene_names() -> Dictionary:
	var names := {}
	var paths: Dictionary = Database.fight_scene_paths()
	for number: int in paths:
		names[number] = String(paths[number]).get_file().get_basename().substr(10)
	return names


## Ortsbedingungen der Startbedingungen (die `if`-Knoten gleich nach dem Start)
static func start_places(flow: EditorFlow) -> PackedStringArray:
	var found := PackedStringArray()
	var node_id: String = flow.start().get("next", {}).get("out", "")
	while flow.node(node_id).get("type") == "if":
		var node := flow.node(node_id)
		for condition: Dictionary in node.get("conditions", []):
			if condition.get("kind") == "location":
				for place: String in condition.get("values", []):
					if not place in found:
						found.append(place)
		node_id = node.get("next", {}).get("true", "")
	return found


## Eintrag mit genau dieser Kennung („strasse.S16“ oder nur „S16“), null = keiner
static func by_id(id: String) -> Entry:
	var wanted := id.strip_edges().to_lower()
	for entry in entries():
		var full := entry.id.to_lower()
		if full == wanted or full.get_slice(".", 1) == wanted:
			return entry
	return null


## Zeichen, die die Schrift des Originals nicht hat (sonst springt eine Ersatzschrift mit anderer
## Zeilenhöhe ein), und Zeilenumbrüche
static func _plain(text: String) -> String:
	for pair: Array in [["·", "-"], ["≤", "<="], ["≥", ">="], ["≠", "!="], ["→", "->"], ["–", "-"],
			["„", "\""], ["“", "\""], ["\n", " "]]:
		text = text.replace(pair[0], pair[1])
	return text


static func _area(file_name: String, category: String) -> Area:
	if category == "overland_random":
		return Area.TRAVEL_RANDOM
	if category == "camp_night":
		return Area.TRAVEL_CAMP
	if category == "local_random":
		return Area.CITY_RANDOM
	if file_name.begins_with("dungeon_"):
		return Area.DUNGEONS
	if file_name == "reise_abschnitte.devt" or file_name == "reise_eigene.devt":
		return Area.TRAVEL_SECTIONS
	if file_name.begins_with("reise_"):
		return Area.TRAVEL_POINTS
	return Area.CITIES
