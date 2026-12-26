extends Node
## Headless-Prüfung der Türen: Feldobjekte aus der Kartenszene (BINGE3), geschlossene Tür sperrt,
## Öffnen setzt die offene Kachel (Flügel oben, begehbar), und die Regeln von `DoorLock` –
## Schlüssel, Gewalt, Schloss knacken, Foramen, Claudibus, Falle, „nur per Auslöser“, genervter
## Ausruf nach zehn Versuchen; dazu die Truhen als Feldobjekte (Blick auf Truhe 36 öffnet sie). Die Fenster
## beantwortet ein Double statt `Ui`; Gelingen und
## Misslingen erzwingen sehr hohe bzw. niedrige Werte. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckDoors.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const SURE := 60
const HOPELESS := -60

var _errors := 0
var _dialogs := ScriptedDialogs.new()


## Beantwortet die Fenster ohne Bildschirm und merkt sich die Texte; `choices` sind die Antworten
## der Auswahllisten der Reihe nach (danach 0)
class ScriptedDialogs extends Dialogs:
	var texts: Array[String] = []
	var choices: Array[int] = []

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func choose(title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		return choices.pop_front() if not choices.is_empty() else 0

	func number(_question: String, _minimum: int, maximum: int) -> int:
		return maximum


func _ready() -> void:
	GameState.rules.dice.set_seed(3)
	if not FileAccess.file_exists(HEROES + "TJALF.tres") or not ResourceLoader.exists(MapLoader.layout_path("BINGE3")):
		print("Keine Helden bzw. Kartenszenen exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	Ui.dialogs = _dialogs
	Ui.dialogs = _dialogs
	await _check_map()
	await _check_rules()
	await _check_trigger()
	Ui.dialogs = Dialogs.new()
	Ui.dialogs = Dialogs.new()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_map() -> void:
	print("Karte")
	var map := MapLoader.new()
	map.map = "BINGE3"
	add_child(map)
	var door := map.door_at(Vector2i(4, 1))
	_expect(door != null and door.door_number == 119 and door.lock_type == 2, "Tür 119 auf (4,1), Schlosstyp 2")
	_expect(map.door_at(Vector2i(11, 1)) != null and map.door_at(Vector2i(11, 1)).keys.is_empty(),
			"Tür 143: Schlüssel 1000 ist ungültig, also keiner")
	_expect(not map.walkable(4, 1), "geschlossene Tür sperrt ihr Feld")
	var changed: Array[Vector2i] = []
	map.cell_changed.connect(func(field: Vector2i) -> void: changed.append(field))
	door.state = Door.State.UNLOCKED
	var animation := map.animation_at(door.cell)
	_expect(animation != null and not animation.is_playing(), "Tür hat eine Bildfolge (G3.6) und steht still")
	var frames: Array[Mesh] = ModelAnimation.frames_of(map.export_dir, "K3DOOR")
	var started := Time.get_ticks_msec()
	await map.open_door(door)
	_expect(frames.size() == 16 and Time.get_ticks_msec() - started >= 600,
		"Tür geht sichtbar auf: 16 Bilder, %d ms" % (Time.get_ticks_msec() - started))
	_expect(map.walkable(4, 1) and changed == [Vector2i(4, 1)], "offene Tür ist begehbar, Feld gemeldet")
	var model := ""
	for node in map.get_children():
		if node.get_meta("field", Vector2i(-1, -1)) == Vector2i(4, 1) and not node.name.begins_with("boden"):
			model = node.name
	_expect(model.begins_with("K3DOOR_OPEN"), "offene Kachel zeigt den Flügel oben (%s)" % model)
	map.free()


func _check_rules() -> void:
	print("Regeln")
	var warrior := _hero("TJALF")
	var mage := _hero("CALDRIN")
	var party: Array[Hero] = [warrior, mage]

	var door := _door(2)
	door.keys = [Database.item(211)]
	warrior.add_to_backpack(Database.item(211))
	var opened := await _try(door, party, [])
	_expect(opened and door.state == Door.State.UNLOCKED and _dialogs.texts.is_empty(),
			"Schlüssel öffnet ohne Text und ohne Menü")
	warrior.set_slot(Hero.BACKPACK_SLOTS[0], null)

	warrior.attributes["KK"] = 30
	door = _door(2)
	opened = await _try(door, party, [0])
	_expect(opened and door.state == Door.State.BROKEN and door.attempts == 1, "Gewalt: KK ≥ halbe Schwelle → eingeschlagen")

	warrior.attributes["KK"] = 1
	door = _door(12)
	opened = await _try(door, party, [0])
	_expect(not opened and _shown(13), "Gewalt misslingt: DOOR 13")

	door = _door(2)
	opened = await _try(door, party, [1])
	_expect(not opened and _shown(9) and door.attempts == 0, "ohne Dietriche: DOOR 9, kein Versuch")

	mage.add_to_backpack(Database.item(DoorLock.LOCKPICKS))
	mage.skills[DoorLock.LOCKPICKING] = SURE
	opened = await _try(door, party, [1])
	_expect(opened and door.state == Door.State.UNLOCKED, "Schloss knacken mit Dietrichen gelingt")

	mage.astral_energy = 40
	mage.max_astral = 40
	mage.spells[DoorLock.FORAMEN] = SURE
	door = _door(4)
	opened = await _try(door, party, [2, 0])
	_expect(opened and mage.astral_energy == 34, "Foramen gelingt, −6 AE")

	mage.spells[DoorLock.FORAMEN] = HOPELESS
	door = _door(4)
	opened = await _try(door, party, [2, 0])
	_expect(not opened and mage.astral_energy == 31 and _shown(11), "Foramen misslingt: −3 AE, DOOR 11")

	mage.spells[DoorLock.CLAUDIBUS] = SURE
	door = _door(4)
	opened = await _try(door, party, [3, 0])
	_expect(not opened and door.state == Door.State.SEALED and door.attempts == 0 and _shown(20),
			"Claudibus versiegelt die Tür (DOOR 20), kein Versuch")

	# A97 (Z-20): in den Blutzinnen sinkt der Alarm um eine Stufe, im Phex-Tempel bleibt der Poltergeist zurück
	var saved_extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var world := GameState.world
	var map_before := GameState.active().map
	GameState.active().map = "BLUT1"
	world.set_flag(&"blut1_full_alarm", 1)
	world.set_flag(&"blut1_alarm_counter", 80)
	await _try(_door(4), party, [3, 0])
	_expect(world.flag(&"blut1_full_alarm") == 0 and world.flag(&"blut1_alarm_counter") == 0,
			"Claudibus auf der Flucht: Vollalarm vorbei")
	world.set_flag(&"blut1_alarm_counter", 70)
	await _try(_door(4), party, [3, 0])
	_expect(world.flag(&"blut1_alarm_counter") == 20, "Claudibus ohne Vollalarm: Lärmzähler −50")
	GameState.active().map = "PHEXTEMP"
	world.set_flag(&"phextempel_poltergeist_state", 1)
	GameState.active().marks[MagicDSA2.POLTERGEIST_MARK] = true
	await _try(_door(4), party, [3, 0])
	_expect(world.flag(&"phextempel_poltergeist_state") == 2 and not GameState.active().marks.has(MagicDSA2.POLTERGEIST_MARK),
			"Claudibus im Phex-Tempel: der Poltergeist kann nicht folgen")
	world.set_flag(&"phextempel_poltergeist_state", 0)
	GameState.active().map = map_before
	Settings.rules.no_extra_probes = saved_extra

	door = _door(12)
	door.trapped = true
	var life_before := mage.life
	opened = await _try(door, party, [0])
	_expect(not opened and _shown(19) and mage.life < life_before, "Falle: DOOR 19, jeder Held verletzt")

	# F155: in den Blutzinnen entschärft der Mechanismus die Falle der Tür
	door = _door(12)
	door.trapped = true
	door.trap_disarmed_flag = &"blut3_door_trap_0_disarmed"
	world.set_flag(door.trap_disarmed_flag, 1)
	life_before = mage.life
	opened = await _try(door, party, [0])
	_expect(not opened and _shown(21) and not _shown(19) and mage.life == life_before, "entschärfte Falle: DOOR 21, niemand verletzt")
	world.set_flag(door.trap_disarmed_flag, 0)

	door = _door(0)
	door.trigger_only = true
	opened = await _try(door, party, [0])
	_expect(not opened and _shown(21) and door.attempts == 0, "nur per Auslöser: DOOR 21, kein Menü")

	door = _door(12)
	door.attempts = 11
	await _try(door, party, [-1])
	_expect(_dialogs.texts[0].begins_with(NltTexts.text("DOOR", 0).split("%")[0]),
			"nach zehn Versuchen zuerst der genervte Ausruf (DOOR 0)")
	door.queue_free()

	# F174: ebenso an der Truhe, mit Namen statt „%s“
	var chest := Chest.new()
	chest.attempts = ChestLock.ANNOYED_AFTER + 1
	chest.special = 1
	_dialogs.texts.clear()
	await ChestLock._unlock(chest, party[0], party)
	_expect(_dialogs.texts[0].contains(party[0].character_name) and not _dialogs.texts[0].contains("%"),
			"Truhe nach zehn Versuchen: „%s“" % _dialogs.texts[0])
	chest.free()


## Wie im Original: Anschauen löst nichts aus, erst der Schritt in die Tür (der nicht ausgeführt wird)
func _check_trigger() -> void:
	print("Im Spiel")
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	SceneRouter.change_mode(&"exploration", {"map": "BINGE3", "field": Vector2i(3, 1), "facing": 0})
	await _frames(3)
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	_dialogs.texts.clear()
	_dialogs.choices = [-1]
	player._turn(1)
	await _frames(20)
	_expect(player.facing == 1 and _dialogs.texts.is_empty(), "zur Tür drehen: kein Menü")
	player._move(1)
	await get_tree().create_timer(player.bump_duration).timeout   # Menü am weitesten Punkt des Rückpralls
	await _frames(3)
	_expect(not _dialogs.texts.is_empty() and _dialogs.texts[0] == NltTexts.text("DOOR", DoorLock.TEXT_WHAT)
			and player.field == Vector2i(3, 1), "Schritt in die Tür: Menü, die Gruppe bleibt stehen")
	await _check_chest_look()
	main.queue_free()


## Truhe 36 (3,10) in BINGE3: hindrehen öffnet sie (verschlossen → „Was wollt Ihr tun?“, hier abgebrochen)
func _check_chest_look() -> void:
	var map: MapLoader = SceneRouter.current.get_node("Screen/View3D/Map")
	var chest := map.chest_at(Vector2i(3, 10))
	_expect(chest != null and chest.chest_number == 36 and map.chest_numbered(36) == chest, "Truhe 36 auf (3,10)")
	if chest == null:
		return
	var start := Vector2i(-1, -1)
	var facing := 0
	for direction in 4:
		var field := chest.cell - Player.DIRECTION_VECTOR[direction]
		if map.walkable(field.x, field.y):
			start = field
			facing = direction
			break
	SceneRouter.change_mode(&"exploration", {"map": "BINGE3", "field": start, "facing": (facing + 2) % 4})
	await _frames(5)
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	_dialogs.texts.clear()
	_dialogs.choices = [-1]
	for i in 2:
		player.command(&"ui_right")
		await get_tree().create_timer(player.turn_duration + 0.2).timeout
	_expect(player.facing == facing and not _dialogs.texts.is_empty()
			and _dialogs.texts[0] == NltTexts.text("CHEST", ChestLock.TEXT_WHAT),
		"Blick von %s auf die Truhe: „%s“" % [start, _dialogs.texts[0] if not _dialogs.texts.is_empty() else ""])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _try(door: Door, party: Array[Hero], choices: Array[int]) -> bool:
	_dialogs.texts.clear()
	_dialogs.choices = choices
	return await DoorLock.try_open(door, party)


func _door(lock_type: int) -> Door:
	var door := Door.new()
	door.lock_type = lock_type
	return door


func _hero(file: String) -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	for slot_name in Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	hero.negative_attributes["JZ"] = 0
	return hero


## Wurde seit dem letzten Versuch der DOOR-Text `index` gezeigt (mit eingesetzten Werten)?
func _shown(index: int) -> bool:
	var start := NltTexts.text("DOOR", index).split("%")[0]
	for text in _dialogs.texts:
		if text.begins_with(start):
			return true
	print("  | gezeigt: ", _dialogs.texts)
	return false


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
