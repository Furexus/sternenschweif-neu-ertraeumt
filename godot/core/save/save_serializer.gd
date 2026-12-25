class_name SaveSerializer
extends RefCounted
## Spielstände als JSON-Dateien schreiben, lesen, auflisten, löschen (G1.5,
## `docs/regeln/SPEICHERN_LADEN.md` §6). Die Umwandlung der Objekte übernimmt `SaveCodec`.
##
## Inhalt einer Datei (Gegenstück im Original-Spielstand in Klammern):
##
## | Schlüssel | Inhalt |
## |---|---|
## | `info` | Name, Speicherzeit, Spieldatum, Ort, Gruppe (`DESC`) – fürs Ladefenster |
## | `game` | `GameState`: sechs Gruppen mit Helden, Ort, Feld, Blick (`CHAR`, `PART`), aktive Gruppe (GLOB), Gast-NPC (7. `CHAR`), Heldenpool der Tempel (`CHARS2.DAT`), Spielmodus (PLAY), Schwierigkeitsgrad (im Original keiner), Ortszustände (`AMAPWTCH.DAT`, Feldobjekte) |
## | `world` | `WorldState`: Merker (GLOB, RUNV, PLAY, LOCS), Götterstimmung, Gesprächsthemen und Ärger (`XDIA`), Tagebuch (`DIARY.DAT`), erhaltene Gegenstände (`I_ENTRY.DAT`), besiegte Monsterarten (MONS) |
## | `clock` | `World.clock`: Uhrzeit und Datum (`TIME`) |
## | `dice` | `GameState.rules.dice`: Seed und Zustand des Zufallsgenerators (im Original nicht gespeichert) |
## | `clock_waiting` | fällige Zeit- und Merkerereignisse, die noch warten (`EventClockSystem.waiting_data`) |
##
## Ordner: `user://saves` (mit `use_custom_user_dir` unter Windows `%APPDATA%\Sternenschweif\saves`).
## Liegt neben dem ausgelieferten Spiel ein Ordner `saves`, wird dort gespeichert (portabel, z. B. vom
## USB-Stick). Aus diesen Dateien wird nie eine Ressource geladen (`SaveCodec`).

const FORMAT := "sternenschweif.save"
## Stand des Dateiformats. Ändert sich der Aufbau, steigt die Nummer und `_migrate` hebt ältere
## Dateien Schritt für Schritt an.
const VERSION := 2
const EXTENSION := ".json"
const USER_DIR := "user://saves"
const PORTABLE_DIR := "saves"
## Felder von `GameState`, die im Spielstand stehen
const GAME_FIELDS: PackedStringArray = ["groups", "active_group", "guest", "hero_pool", "game_mode", "difficulty",
	"locations"]

## Anderer Ordner (Prüfungen)
static var directory_override := ""


## Ordner der Spielstände (wird bei Bedarf angelegt)
static func directory() -> String:
	var path := directory_override
	if path.is_empty():
		path = USER_DIR
		var portable := OS.get_executable_path().get_base_dir().path_join(PORTABLE_DIR)
		if not OS.has_feature("editor") and DirAccess.dir_exists_absolute(portable):
			path = portable
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Alle Spielstände, neueste zuerst: je Eintrag `file` (Dateiname) und die Felder von `info`
## (`name`, `saved_at`, `date`, `location`, `heroes`); unlesbare Dateien mit `broken = true`
static func list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for file in DirAccess.get_files_at(directory()):
		if not file.ends_with(EXTENSION):
			continue
		var data := _read(file)
		var info: Dictionary = data.get("info", {}) if data.get("format") == FORMAT else {}
		var entry := {"file": file, "name": file.get_basename(), "saved_at": "", "broken": info.is_empty()}
		entry.merge(info, true)
		result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved_at > b.saved_at)
	return result


## Dateiname zum Spielstandnamen `save_name`
static func file_for(save_name: String) -> String:
	var base := save_name.strip_edges().validate_filename()
	return (base if not base.is_empty() else "Spielstand") + EXTENSION


## Den laufenden Spielstand unter `save_name` sichern (überschreibt einen gleichnamigen)
static func save(save_name: String) -> Error:
	var data := capture(save_name)
	if data.is_empty():
		return ERR_UNAVAILABLE   # gerade nicht speicherbar (Kampf ohne Heldenzug, Ereignis ohne Speicherpunkt)
	var path := directory().path_join(file_for(save_name))
	# erst vollständig schreiben, dann umbenennen: ein Absturz beim Schreiben zerstört keinen Stand
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(temporary, path)


## Spielstand `file` laden und in die Welt zurückkehren (Erkundung am Ort der aktiven Gruppe)
static func load_game(file: String) -> Error:
	var data := _read(file)
	if data.get("format") != FORMAT:
		return ERR_FILE_UNRECOGNIZED
	if int(data.get("version", 0)) > VERSION:
		return ERR_FILE_UNRECOGNIZED   # aus einer neueren Fassung des Spiels
	data = _migrate(data)
	if StringName(data.get("ruleset", "")) != GameState.rules.id:
		return ERR_INVALID_DATA   # ein anderes Regelwerk (S3)
	apply(data)
	# Würfel „wechselnd“ (Optionen, Seite „Spiel“): nach dem Laden fallen andere Würfe als beim ersten Mal
	if Settings.dice_seed_mode == Settings.DiceSeed.CHANGING:
		GameState.rules.dice.new_seed()
	# Was vor dem Laden lief, ist vorbei: Ereignisse, Gespräche, offene Fenster (sie hielten sonst die Eingabe fest)
	InputManager.event_lock = 0
	(load("res://events/event_runner.gd") as Script).call("forget_active")
	(load("res://locations/buildings/building_screen.gd") as Script).call("forget_current")
	Ui.close_windows()
	Music.clear_stack()
	if data.get("fight") is Dictionary and not (data.fight as Dictionary).is_empty() and SceneRouter.slot != null:
		SceneRouter.resume_saved_fight(data.fight)
		return OK
	var building: Dictionary = data.get("building", {}) if data.get("building") is Dictionary else {}
	enter_world(building)
	# Im Gebäude der Stadt bzw. während eines Ereignisses: nach dem Aufbau des Modus das Haus wieder betreten, den Knoten
	# neu anlaufen lassen
	var event: Dictionary = data.get("event", {}) if data.get("event") is Dictionary else {}
	if SceneRouter.slot != null and (not event.is_empty() or (not building.is_empty() and building.get("mode") != "building")):
		_resume_after_load.call_deferred(building, event, data.get("event_outer", []), data.get("mode_state", {}))
	return OK


## Nach dem Laden: das Gebäude der Erkundung wieder betreten (im Modus „Gebäude“ tut es der Modus selbst), dann den
## gespeicherten Knoten neu anlaufen lassen, danach die äußeren Läufer (Ereignis, das das Gespräch begann) an ihrem
## Ausgang; was ein Gebäude nach einem Lauf tut (`EventRunner.after`), danach
static func _resume_after_load(building: Dictionary, continuation: Dictionary, outer: Array, mode_state := {}) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i in 3:
		await tree.process_frame
	if mode_state is Dictionary and not (mode_state as Dictionary).is_empty() and SceneRouter.current != null 			and SceneRouter.current.has_method("restore"):
		SceneRouter.current.call("restore", mode_state)
	if not building.is_empty() and building.get("mode") != "building":
		var location: Script = load("res://events/event_location.gd")
		var screen: Object = location.call("building_screen")
		if screen != null:
			await screen.call("enter", int(building.get("type", 0)), _building_data(building),
				int(building.get("number", 0)), building.get("service", {}))
	if continuation.is_empty():
		return
	var runner_script: Script = load("res://events/event_runner.gd")
	var result: String = await runner_script.call("resume", continuation, "")
	await _after_resumed()
	for entry: Dictionary in outer:
		if result == "game_over":
			return
		result = await runner_script.call("resume", entry.get("continuation", {}), str(entry.get("port", "out")))
		await _after_resumed()


## Was das Gebäude nach dem zuletzt fortgesetzten Lauf tut (`EventRunner.after`)
static func _after_resumed() -> void:
	var runner: Object = (load("res://events/event_runner.gd") as Script).call("resumed_runner")
	if runner == null or (runner.get("after") as Dictionary).is_empty():
		return
	var tag: Dictionary = runner.get("after")
	# Reise und Lager: der Modus selbst; sonst das Gebäude
	if str(tag.get("kind", "")).begins_with("travel") or str(tag.get("kind", "")).begins_with("camp"):
		if SceneRouter.current != null and SceneRouter.current.has_method("after_resumed"):
			await SceneRouter.current.call("after_resumed", tag, runner)
		return
	var screen: Object = (load("res://locations/buildings/building_screen.gd") as Script).call("current_screen")
	if screen != null:
		await screen.call("after_resumed", tag, runner)


## Datensatz eines gespeicherten Gebäudes (Pfad der Ressource; Lagerhaus ohne)
static func _building_data(building: Dictionary) -> Resource:
	var path := str(building.get("data", ""))
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null


static func delete(file: String) -> Error:
	return DirAccess.remove_absolute(directory().path_join(file))


## Der laufende Spielstand als Dictionary (Inhalt der Datei). Läuft ein Ereignis (außerhalb des Kampfs), der Stand vom
## Beginn seines aktuellen Knotens mit der Stelle im Ereignis (`EventRunner.save_point`, `event`); leer = nicht speicherbar
static func capture(save_name := "") -> Dictionary:
	if InputManager.event_running() and SceneRouter.current_mode != &"fight":
		var point: Dictionary = (load("res://events/event_runner.gd") as Script).call("save_point")
		if point.is_empty():
			return {}
		var data: Dictionary = (point.state as Dictionary).duplicate(true)
		data.info = _info(save_name)
		data["event"] = point.continuation
		data["event_outer"] = point.get("outer", [])
		return data
	return capture_world(save_name)


## Der Stand von Welt, Helden, Uhr und Würfeln (ohne Ereignis); auch der Speicherpunkt eines Ereignisknotens
static func capture_world(save_name := "") -> Dictionary:
	if SceneRouter.current != null and SceneRouter.current.has_method("store_state"):
		SceneRouter.current.store_state()
	# Im Kampf (29.11.2026): der ganze Kampf mit (`FightSave`); geht das gerade nicht, wird nicht gespeichert
	var fight := {}
	if SceneRouter.current_mode == &"fight":
		fight = (load("res://combat/fight_save.gd") as Script).call("capture", SceneRouter.current)
		if fight.is_empty():
			return {}
	return {
		"fight": fight,
		# Im Gebäude (29.11.2026): Art, Datensatz, Besuch des Dienstes (`BuildingScreen.save_state`)
		"building": (load("res://locations/buildings/building_screen.gd") as Script).call("current_state"),
		# Reise und Lager (29.11.2026): was der Modus während eines Ereignisses nur bei sich hält (Lage, vorgemerkte Wege)
		"mode_state": SceneRouter.current.call("save_state") if SceneRouter.current != null 			and SceneRouter.current_mode in [&"travel", &"camp"] and SceneRouter.current.has_method("save_state") else {},
		"format": FORMAT,
		"version": VERSION,
		"ruleset": String(GameState.rules.id),
		"info": _info(save_name),
		"game": SaveCodec.encode_object(GameState, GAME_FIELDS),
		"world": SaveCodec.encode_object(GameState.world),
		"clock": SaveCodec.encode_object(World.clock, Clock.SAVED),
		"dice": GameState.rules.dice.to_save(),
		# Fällige Ereignisse, die noch warten (z. B. „nur draußen“, F152)
		"clock_waiting": World.event_clock.waiting_data(),
	}


## Gegenstück zu `capture`: alles Bisherige verwerfen und den Stand aus `data` einsetzen
static func apply(data: Dictionary) -> void:
	GameState.new_game()
	World.clock.reset()
	SaveCodec.decode_into(GameState, data.get("game", {}), GAME_FIELDS)
	SaveCodec.decode_into(GameState.world, data.get("world", {}))
	SaveCodec.decode_into(World.clock, data.get("clock", {}), Clock.SAVED)
	GameState.rules.dice.from_save(data.get("dice", {}))
	# A86 (Kraftgürtel), A97 (Praios-Amulett): ältere Stände und eine geänderte Regel nachführen
	for hero in GameState.all_heroes():
		hero.update_power_belt()
		hero.update_praios_amulet()
		hero.update_star_bracelet()
		hero.update_attribute_jewellery()
	World.event_clock.restore_waiting(data.get("clock_waiting"))
	GameState.groups_changed.emit()
	GameState.active_group_changed.emit(GameState.active_group)


## In die Erkundung am Ort der aktiven Gruppe wechseln (nach dem Laden); im Modus „Gebäude“ gespeichert (Haus eines
## Dorfs an der Reise): wieder dorthin mit dem Besuch `building`
static func enter_world(building := {}) -> void:
	if SceneRouter.slot == null:
		return
	if building.get("mode") == "building":
		SceneRouter.change_mode(&"building", {"type": int(building.get("type", 0)),
			"data": _building_data(building), "back": StringName(str(building.get("back", "travel"))),
			"restore": building.get("service", {})})
		return
	var party := GameState.active()
	if party.map == TravelMode.MAP_NAME:
		SceneRouter.change_mode(&"camp" if party.building == CampMode.CAMP_BUILDING else &"travel")
		return
	if CampMode.is_camp(party):
		SceneRouter.change_mode(&"camp", {"kind": CampMode.kind_of(party)})
		return
	var options := {}
	if not party.map.is_empty():
		options = {"map": party.map, "field": party.field, "facing": party.facing}
	SceneRouter.change_mode(&"exploration", options)


static func _info(save_name: String) -> Dictionary:
	var party := GameState.active()
	var clock: Clock = World.clock
	return {
		"name": save_name,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"date": GameState.rules.calendar.short_date_text(clock),
		"location": party.map,
		"heroes": party.members.map(func(hero: Hero) -> String: return hero.character_name),
	}


## Ältere Dateien auf `VERSION` heben. Stände vor der Regelwerk-Kennung (G18.9) sind alle DSA2. Version 1 kannte die
## Startwerte der Abschnittszähler (SECTION Byte 8, 27.11.2026) nicht: fehlende kommen dazu (ein schon auf 0 gesetzter
## Zähler fehlt ebenfalls – ein einmaliges Abschnittsereignis kann dann noch einmal kommen)
static func _migrate(data: Dictionary) -> Dictionary:
	if not data.has("ruleset"):
		data.ruleset = "dsa2"
	if int(data.get("version", 0)) < 2:
		var world: Dictionary = data.get("world", {})
		var flags: Dictionary = world.get("flags", {})
		for key: StringName in WorldState.section_start_states():
			if not flags.has(String(key)):
				flags[String(key)] = WorldState.section_start_states()[key]
		world.flags = flags
		data.world = world
		data.version = 2
	return data


static func _read(file: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(directory().path_join(file))
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	return data if data is Dictionary else {}
