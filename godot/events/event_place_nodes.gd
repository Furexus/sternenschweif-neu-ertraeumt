class_name EventPlaceNodes
extends RefCounted
## Orts- und Medienknoten des Ereignisläufers (G6.3): `travel_to` (Ortswechsel), `map_change`
## (dauerhafte Kartenänderung), `media` (Bild, Geräusch, Musik, Animation, Video, Effekte), `loot` (Beute) und
## `turn_back` (Umkehr auf der Reise, `TravelMode.turn_back`) und `enter_building` (Gebäude betreten: in der Stadt
## im `BuildingScreen` der Erkundung, sonst im Spielmodus „Gebäude“ `BuildingMode`).

const TEXT_LOOT := "Ihr findet:"
const TEXT_TAKE_ALL := "Alles nehmen"
const TEXT_NO_ROOM := "Dafür ist in keinem Rucksack mehr Platz."
## SPOIL 2: Frage nach der Stückzahl
const TEXT_HOW_MANY := 2
## Karten-Sonderziele des Ortswechsels kommen mit der Reise
const SOUND_FILE := "SOUND"
const MUSIC_FILE := "MUSIC"


## Videos der CD-Fassung (`tools/video_godot.py`)
const VIDEO_DIR := "res://assets/nlt/video/"
## Dauer der Drehung im Wirbel (128 Bilder des Originals, Vermutung ≈ 2 s)
const VIEW_SPIN_SECONDS := 2.0
## Geräusch des Wirbels (FX.DAT 0x95), vor und nach der Drehung
const VORTEX_SOUND := 0x95


func handlers() -> Dictionary:
	return {"travel_to": _travel_to, "map_change": _map_change, "media": _media, "loot": _loot,
		"turn_back": _turn_back, "enter_building": _enter_building, "face": _face, "godot_scene": _godot_scene, "rest": _rest}


## Rasten: `mode: sleep` = die Gruppe schläft `hours` Stunden mit der Schlafqualität `quality` (wie im Original,
## Dragans Unterkünfte LW19); `mode: camp` = Lager aufschlagen wie über das Stadt- bzw. Dungeonmenü (wie im Original,
## FK3 Schuppen), danach steht die Gruppe wieder auf ihrem Feld – das Ereignis endet dort. Ein Schlafbonus für die
## Lagernacht steht im Merker `camp_sleep_bonus` (vorher mit „Zähler“ setzen).
func _rest(runner: EventRunner, _id: String, node: Dictionary) -> String:
	if node.get("mode", "sleep") == "camp":
		var mode := EventLocation.exploration()
		var map := EventLocation.map()
		if mode == null or map == null:
			runner.note("Lager nur in Stadt oder Dungeon")
			return "out"
		mode.call(&"store_state")
		var kind := CampMode.Kind.TOWN if map.sky_place() != SkyState.Place.DUNGEON else CampMode.Kind.DUNGEON
		GameState.active().building = CampMode.KIND_BUILDINGS[kind]
		SceneRouter.change_mode(&"camp", {"kind": kind, "new": true})
		runner.finish(EventRunner.DONE)
		return ""
	var hours := EventFormula.evaluate(runner, node.get("hours", 8))
	World.clock.advance(maxi(hours, 0) * Clock.HOUR_SECONDS)
	var messages: Array[String] = []
	GameState.rules.rest.sleep_group(runner.available_heroes(), EventFormula.evaluate(runner, node.get("quality", 0)), 0,
		messages)
	for message in messages:
		await runner.ui.show_text("", message, {}, [], false)
	return "out"


## Eine eigene Godot-Szene (`scene`, .tscn) zeigen und warten, bis sie `finished(result)` meldet; das Ergebnis landet im
## Zähler `counter` (z. B. das Aufdeckspiel PT23: 1 gelöst, 0 aufgegeben). Prüfläufe übernehmen `ui.scene_result`.
func _godot_scene(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var path := str(node.get("scene", ""))
	var result: Variant = null
	if not path.ends_with(".tscn") or not ResourceLoader.exists(path):
		runner.note("Godot-Szene %s fehlt" % path)
	else:
		result = await runner.ui.run_scene(load(path))
	var counter := str(node.get("counter", ""))
	if not counter.is_empty():
		runner.set_counter(counter, int(result) if result != null else 0)
	return "out"


## Ortswechsel; `x`/`y` dürfen Formeln sein (`party_x`, ein Zähler)
func _travel_to(runner: EventRunner, _id: String, node: Dictionary) -> String:
	if not str(node.get("special", "")).is_empty():
		if not TravelPlaces.enter_special(TravelPlaces.SPECIAL_NAMES.get(node.special, -1)):
			runner.note("Sonderziel %s gibt es nicht" % node.special)
		return "out"
	var facing: int = node.get("dir") if node.get("dir") is int else -1
	# `who: ref`: die Gruppe des Helden (nach `split_off` eine eigene); ist sie nicht die aktive, nur ihre Lage
	var hero := runner.hero_of(node.get("ref")) if node.get("who") == "ref" else null
	if hero != null and hero.group >= 1 and hero.group - 1 != GameState.active_group:
		var group := GameState.groups[hero.group - 1]
		group.map = str(node.get("location", "")) if not str(node.get("location", "")).is_empty() else group.map
		group.field = Vector2i(EventFormula.evaluate(runner, node.get("x", 0)), EventFormula.evaluate(runner, node.get("y", 0)))
		group.facing = facing if facing >= 0 else group.facing
		return "out"
	EventLocation.travel(str(node.get("location", "")), Vector2i(EventFormula.evaluate(runner, node.get("x", 0)),
		EventFormula.evaluate(runner, node.get("y", 0))), facing)
	return "out"


## Blickrichtung (`mode`: set = `dir` 0–3, turn = um `dir` Vierteldrehungen, random = zufällig); im Ort dreht sich die
## 3D-Ansicht, sonst gilt die Richtung der Gruppe
func _face(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	var party := GameState.active()
	match node.get("mode", "set"):
		"turn":
			EventLocation.face(party.facing + int(node.get("dir", 0)))
		"random":
			EventLocation.face(GameState.rules.dice.about(I18n.t("Zufällige Blickrichtung")).roll(4) - 1)
		_:
			EventLocation.face(int(node.get("dir", 0)))
	return "out"


## Kachel setzen (`tile`, Kachelnummer der Karte), entfernen, Tür öffnen bzw. schließen, Feld begehbar
## bzw. gesperrt; dauerhaft im Ortszustand. `x`/`y` dürfen Bereiche sein („10-12“); `at: trigger` nimmt das Feld, das
## das Ereignis ausgelöst hat. `restore`: wieder wie in der Kartenszene; `toggle`: zwischen den Kacheln `value`
## („0x36/0x37“) wechseln; `from`: nur wenn die Kachel im Block `from` … `from`+3 liegt, und dann in derselben Drehung
## (neue Kachel = `value` + aktuelle − `from`)
func _map_change(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var location := str(node.get("location", ""))
	var party := GameState.active()
	var map_name := location if not location.is_empty() else party.map
	var map := EventLocation.map()
	var loaded := map != null and MapLoader.place_of(map.map) == MapLoader.place_of(map_name)
	var targets: Array[Vector2i] = []
	if node.get("at") == "trigger":
		targets.append(Vector2i(runner.counter("tmp_field_x"), runner.counter("tmp_field_y")))
	else:
		targets = EventGroups.fields("%s,%s" % [node.get("x", 0), node.get("y", 0)])
	for field in targets:
		await _change_field(runner, node, field, map if loaded else null, map.map if loaded else map_name)
	return "out"


func _change_field(runner: EventRunner, node: Dictionary, field: Vector2i, map: MapLoader, map_name: String) -> void:
	var state := GameState.location(map_name)
	var loaded := map != null
	match node.get("change", "tile"):
		"restore":
			if loaded:
				map.restore_tile(field)
			else:
				state.tiles.erase(field)
		"toggle":
			var pair := str(node.get("value", "")).split("/")
			var first := _tile_number(pair[0])
			var second := _tile_number(pair[1] if pair.size() > 1 else pair[0])
			var current: int = map.tile_at(field) if loaded else state.tiles.get(field, -1)
			_set_tile(map, state, field, second if current == first else first)
		"tile", "remove":
			var tile := _tile_number(str(node.get("value", "0")))
			if node.change == "remove":
				tile = -1
			elif node.get("from") != null:
				var base := _tile_number(str(node.from))
				var current: int = map.tile_at(field) if loaded else state.tiles.get(field, -1)
				if current < base or current > base + 3:
					return
				tile += current - base
			_set_tile(map, state, field, tile)
		"walkable", "blocked":
			state.walkable[field] = node.change == "walkable"
		"open", "close":
			var door := map.door_at(field) if loaded else null
			if door == null:
				runner.note("Tür auf %s: keine Tür in der geladenen Karte" % field)
			elif node.change == "open" and not door.is_open():
				door.state = Door.State.OPEN
				await map.open_door(door)
			elif node.change == "close":
				door.state = Door.State.LOCKED


static func _tile_number(value: String) -> int:
	value = value.strip_edges()
	return value.hex_to_int() if value.begins_with("0x") else value.to_int()


static func _set_tile(map: MapLoader, state: LocationState, field: Vector2i, tile: int) -> void:
	if map != null:
		map.change_tile(field, tile)
	else:
		state.tiles[field] = tile


## Bild (erscheint im nächsten Textfenster), Geräusch (Nummer in FX.DAT), Sprachprobe der CD-Fassung
## (SPEECH.DAT bzw. SPEECHCD.DAT), Musikstück; Animation: `.ACE` läuft im nächsten Textfenster im Kreis (wie
## im Original, `index` = Gruppe), `.BOB` steht als Gebäudebild über der 3D-Ansicht
## bis zum Ende des Ereignisses (wie die Abfuhr an der Haustür), mit `scene` bildfüllend mit den Texten darunter (`EventScene`); `cutscene`: Zwischensequenz mit eigenem Szenensystem
## (`CutscenePlayer`: Kvirasim, Gashok, Traum, Schwarzmagier); `view_spin`: die 3D-Ansicht dreht sich (Wirbel)
func _media(runner: EventRunner, _id: String, node: Dictionary) -> String:
	match node.get("kind", ""):
		"image":
			runner.pending_image = {"image": {"file": node.get("file", ""), "index": node.get("index", 0)}}
		"animation":
			var file := str(node.get("file", "")).to_upper()
			if file.ends_with(".BOB") and node.get("scene", false):
				await runner.ui.open_scene(file.get_basename())
				runner.on_finish.append(runner.ui.close_scene)
			elif file.ends_with(".BOB"):
				var screen := EventLocation.building_screen()
				if screen == null:
					runner.note("Animation %s: kein Gebäudebildschirm" % file)
				else:
					screen.show_picture(file.get_basename())
					runner.on_finish.append(screen.restore_picture)
					# `seconds`: so lange steht das Bild frei, bevor der nächste Text darüber kommt
					if node.get("seconds") and SceneRouter.slot != null:
						await Ui.hold(float(node.seconds))
			elif file.ends_with(".ACE"):
				runner.pending_image = {"image": {"file": file, "index": node.get("index", 0)}}
			else:
				runner.note("Animation %s: unbekanntes Format (nur BOB und ACE)" % file)
		"view_spin":
			await view_spin(float(node.get("seconds", VIEW_SPIN_SECONDS)))
		"sound":
			Audio.play_fx(int(node.get("index", 0)))
		"speech":
			var first := GameState.active().members[0] if GameState.active().has_members() else null
			var index := int(node.get("index", 0))
			if node.has("female_index") and first != null and first.uses_female_forms():
				index = int(node.female_index)   # die Stimme des ersten Helden (nach seinem Geschlecht)
			var voice := Audio.play_speech(index, node.get("file", "") == "SPEECHCD")
			if voice != null and node.get("wait", false) and not Settings.muted:
				await voice.finished
		"music":
			var track := MusicTrack.by_id(int(node.get("index", 0)))
			if track != null:
				Music.play(track)
		"video":
			# FLI-Video der CD-Fassung (tools/video_godot.py), dazu Sprachproben und Untertitel
			var subtitle := runner.text_of(node, "subtitle_ref", "subtitle", "subtitle_args") if node.has("subtitle_ref") \
				or node.has("subtitle") else ""
			# `cues`: Sätze zu festen Zeiten des Videos ({"at": Sekunden, "speech", "text_ref"/"text"}), immer mit Text
			var cues: Array = node.get("cues", []).map(func(cue: Dictionary) -> Dictionary:
				return {"at": float(cue.get("at", 0.0)), "speech": int(cue.get("speech", -1)), "text": runner.text_of(cue)})
			var video := VIDEO_DIR + str(node.get("file", "")).get_basename() + ".ogv"
			if SceneRouter.slot == null:
				pass
			elif not cues.is_empty() and not ResourceLoader.exists(video):
				for cue: Dictionary in cues:
					await runner.ui.show_text("", cue.text, {}, [], false)
			else:
				await Ui.video(video, node.get("speech", []), subtitle, cues)
		"cutscene":
			# Zwischensequenz mit eigenem Szenensystem (CutscenePlayer, tools/zwischensequenzen_godot.py): `file` = Sequenz,
			# `index` = Variante
			var sequence := str(node.get("file", ""))
			if not CutscenePlayer.exists(sequence):
				runner.note("Zwischensequenz %s fehlt (python tools/zwischensequenzen_godot.py)" % sequence)
			elif SceneRouter.slot != null:
				await Ui.cutscene(sequence, int(node.get("index", 0)))
		"fade_out", "fade_in":
			if SceneRouter.slot != null:
				await Ui.fade(node.kind == "fade_out", float(node.get("seconds", 0.6)))
		"hero_bar":
			if TravelMode.active != null:
				TravelMode.active.show_hero_bar()
		"field_animation":
			# 3D-Animation eines Feldes (Türflügel, Hebel …) einmal abspielen, ohne den Zustand zu ändern
			var map := EventLocation.map()
			var field := Vector2i(runner.counter("tmp_field_x"), runner.counter("tmp_field_y")) if node.get("at") == "trigger" \
				else Vector2i(int(node.get("x", 0)), int(node.get("y", 0)))
			var animation: ModelAnimation = map.animation_at(field) if map != null else null
			if animation != null and animation.is_inside_tree():
				await animation.play_once()
			else:
				runner.note("Feld %s hat keine 3D-Animation" % field)
		_:
			runner.note("Animation %s: unbekannte Art" % node.get("file"))
	return "out"


## Wirbel: die 3D-Ansicht dreht sich 128 Bilder lang (Vermutung: eine volle Drehung); die Blickrichtung
## setzt das Ereignis danach selbst
static func view_spin(seconds: float) -> void:
	var player := EventLocation.player()
	if player == null or not player.is_inside_tree() or seconds <= 0.0:
		return
	var start := player.rotation.y
	var tween := player.create_tween()
	tween.tween_property(player, "rotation:y", start - TAU, seconds)
	await tween.finished
	player.rotation.y = start


## Beute: was im Vorrat liegt, Gegenstand für Gegenstand oder alles nehmen. Liegt auf der geladenen Karte ein
## Behälter mit diesem Vorrat (`Stash.stock`), kommt der Inhalt von dort (im Inspector gepflegt, Rest im Ortszustand);
## sonst aus dem Knoten (`items`), dauerhafte Vorräte (`persistent`) behalten den Rest (`WorldState.stocks`).
## Ausgang „empty“, wenn nichts (mehr) da ist.
func _loot(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var map := EventLocation.map()
	var stash := map.stash_named(str(node.get("stock", ""))) if map != null else null
	if stash != null:
		return await take_stash(stash, runner.ui, runner.available_heroes())
	var stocks := GameState.world.stocks
	var key := StringName(str(node.get("stock", "")))
	if not stocks.has(key) or not node.get("persistent", false):
		stocks[key] = {"items": node.get("items", []).duplicate(true), "taken": false}
	var stock: Dictionary = stocks[key]
	if stock.items.is_empty():
		return "empty"
	while not stock.items.is_empty():
		var options: Array = stock.items.map(func(entry: Dictionary) -> Dictionary:
			var item := Database.item(int(entry.item))
			var name := item.item_name if item != null else str(entry.item)
			return {"text": "%d x %s" % [entry.count, name] if int(entry.count) > 1 else name})
		options.append({"text": I18n.t(TEXT_TAKE_ALL)})
		var chosen: int = await runner.ui.show_text("", I18n.t(TEXT_LOOT), {}, options, true)
		if chosen < 0:
			break
		var all := chosen == options.size() - 1
		var picked: Array = stock.items.duplicate() if all else [stock.items[chosen]]
		for entry: Dictionary in picked:
			var item := Stash.stock_item(entry)
			var count := int(entry.count)
			if not all:
				count = await how_many(runner.ui, item, count)
			if count <= 0:
				continue
			# Was nicht passt, bleibt im Haufen (Forum B-35); nur das Genommene geht ab
			var left := LeftItems.give_to(runner.available_heroes(), item, count) if item != null else 0
			entry.count = int(entry.count) - (count - left)
			if count > left:
				stock.taken = true
			if int(entry.count) <= 0:
				stock.items.erase(entry)
			if left > 0:
				await runner.ui.show_text("", I18n.t(TEXT_NO_ROOM), {}, [], false)
				return "out"
	return "out"


## Mehrere Stück eines Gegenstands: wie im Original SPOIL 2 mit der Frage nach der Stückzahl (0 bis
## alle; Abbruch = keins)
static func how_many(ui: EventUi, item: Item, count: int) -> int:
	if count <= 1:
		return count
	var question := NltTexts.format(NltTexts.text("SPOIL", TEXT_HOW_MANY), [count, item.item_name_plural]).replace("^", " ")
	var answer := await ui.ask_number(question, 0, count)
	return clampi(answer, 0, count) if answer != Ui.CANCELLED else 0


## Aus einem Behälter nehmen (Knoten `loot` bzw. Blick auf den Behälter): Gegenstand für Gegenstand oder alles;
## der Rest kommt als neue Liste zurück (die Einträge der Kartenszene bleiben unverändert). „empty“ = nichts da.
static func take_stash(stash: Stash, ui: EventUi, heroes: Array[Hero]) -> String:
	var contents: Array[ItemStack] = []
	for stack in stash.contents:
		if stack != null and stack.item != null and stack.count > 0:
			contents.append(ItemStack.of(stack.item, stack.count))
	if contents.is_empty():
		return "empty"
	while not contents.is_empty():
		var options: Array = contents.map(func(entry: ItemStack) -> Dictionary:
			return {"text": "%d x %s" % [entry.count, entry.item.item_name] if entry.count > 1 else entry.item.item_name})
		options.append({"text": I18n.t(TEXT_TAKE_ALL)})
		var chosen: int = await ui.show_text("", I18n.t(TEXT_LOOT), {}, options, true)
		if chosen < 0:
			break
		# typisiert füllen: ein Ternär mit Listenliteral ergäbe ein untypisiertes Array (Fehler beim Nehmen eines einzelnen
		# Stücks, gefunden vom Zufallslauf des Bots, G18.12)
		var picked: Array[ItemStack] = []
		if chosen == options.size() - 1:
			picked.assign(contents)
		else:
			picked.append(contents[chosen])
		var all := chosen == options.size() - 1
		for entry in picked:
			var count := entry.count
			if not all:
				count = await how_many(ui, entry.item, count)
			if count <= 0:
				continue
			# Was nicht passt, bleibt im Behälter (Forum B-35); nur das Genommene geht ab
			var left := LeftItems.give_to(heroes, entry.item, count)
			entry.count -= count - left
			if count > left:
				stash.taken = true
			if entry.count <= 0:
				contents.erase(entry)
			if left > 0:
				await ui.show_text("", I18n.t(TEXT_NO_ROOM), {}, [], false)
				stash.contents = contents
				return "out"
	stash.contents = contents
	return "out"


func _turn_back(runner: EventRunner, _id: String, _node: Dictionary) -> String:
	if TravelMode.active == null:
		runner.note("Umkehr gilt nur auf der Reise")
	else:
		TravelMode.active.turn_back()
	return "out"


## Gebäude betreten (`building`: Pfad einer Gebäude-Ressource, z. B. res://assets/nlt/data/buildings/inn/017 - ….tres
## oder eine eigene unter res://data/buildings/). In der Erkundung öffnet es der `BuildingScreen` und das Ereignis
## geht weiter, wenn die Gruppe wieder draußen ist; sonst wechselt das Spiel in den Modus „Gebäude“ und danach
## zurück (das Ereignis endet hier).
func _enter_building(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var data := building_data(str(node.get("building", "")))
	var type := BuildingScreen.type_of(data)
	if type == BuildingEntrance.Type.NONE:
		runner.note("Gebäude %s fehlt (tools/referenz_godot.py)" % node.get("building", ""))
		return "out"
	var screen := EventLocation.building_screen()
	# Nach dem Laden ist die Gruppe schon im Haus (`BuildingScreen.restored`): nur noch aufs Verlassen warten
	if screen != null and screen.visible and screen.restored:
		screen.restored = false
		await screen.left
		return "out"
	if screen != null:
		if await screen.enter(type, data) and screen.visible:
			await screen.left
	elif SceneRouter.slot != null:
		SceneRouter.change_mode(&"building", {"type": type, "data": data, "back": SceneRouter.current_mode})
	else:
		GameState.active().building = type
	return "out"


## Die Gebäude-Ressource unter `path`; fehlt die Datei (umbenannt), gilt ein Original-Gebäude über Art und Nummer
## (Ordner und die ersten drei Ziffern, z. B. „inn/017“, `Database.building`)
static func building_data(path: String) -> BuildingData:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		return load(path) as BuildingData
	var number := path.get_file().left(3)
	return Database.building(path.get_base_dir().get_file(), number.to_int()) if number.is_valid_int() else null
