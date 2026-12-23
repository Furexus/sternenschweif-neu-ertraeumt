extends Node
## Prüfung des Spielstands (G1.5): Ein veränderter Stand (Helden mit Zeitwirkung, Krankheit und
## eigenem Gegenstandsexemplar, Gruppen, Gast, Merker, Gespräche, Uhr, Ortszustand mit Tür und
## Automap) wird gesichert, gelesen und muss danach genau wieder so dastehen. Dazu Liste, Löschen,
## Schutz gegen fremde Ressourcen und das Esc-Menü (mit Rendering Bild nach
## `screens/game_menu*.png`). Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckSave.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const TEST_DIR := "user://test_saves"
const SCREENSHOT := "res://../screens/game_menu%s.png"

var _errors := 0


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	SaveSerializer.directory_override = TEST_DIR
	_clean()
	_check_round_trip()
	_check_complete_state()
	_check_npcs()
	_check_files()
	_check_safety()
	await _check_door_and_automap()
	await _check_menu()
	_clean()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_round_trip() -> void:
	print("Rundlauf")
	_build_state()
	var before := SaveSerializer.capture("Test")
	var text := JSON.stringify(before, "\t")
	GameState.new_game()
	World.clock.reset()
	SaveSerializer.apply(JSON.parse_string(text))
	var after := SaveSerializer.capture("Test")
	after.info.saved_at = before.info.saved_at
	_expect(JSON.stringify(after) == JSON.stringify(before), "gesichert = geladen (gesamter Stand)")
	if JSON.stringify(after) != JSON.stringify(before):
		_print_difference(before, after)
	# Nach dem Laden fallen dieselben Würfe wie nach dem Speichern
	var dice := GameState.rules.dice
	var rolls_after_save: Array[int] = []
	for i in 8:
		rolls_after_save.append(dice.roll(20))
	SaveSerializer.apply(JSON.parse_string(text))
	var rolls_after_load: Array[int] = []
	for i in 8:
		rolls_after_load.append(dice.roll(20))
	_expect(rolls_after_load == rolls_after_save and before.dice.state is String,
			"Würfelzustand im Spielstand: nach dem Laden dieselben Würfe")

	var tjalf := GameState.hero_by_name("Tjalf")
	_expect(tjalf != null and tjalf.life == tjalf.max_life - 7 and tjalf.skills["Schwimmen"] == 9,
			"Held: LE und Talent")
	_expect(typeof(tjalf.life) == TYPE_INT and tjalf.skills.is_typed(), "Zahlen bleiben int, Dictionaries typisiert")
	var dagger := tjalf.item_at(Hero.BACKPACK_SLOTS[0])
	_expect(dagger != null and dagger.resource_path.is_empty() and dagger.weight_ounces == 1
			and dagger.item_name == Database.item(dagger.item_index).item_name,
			"eigenes Gegenstandsexemplar: nur die Abweichung gespeichert, Rest aus der Vorlage")
	var bow := GameState.hero_by_name("Melina").item_at("03_HandRSlot")
	_expect(bow != null and bow == Database.item(bow.item_index), "unveränderter Gegenstand: dieselbe Ressource")
	_expect(tjalf.timed_effects.size() == 1 and tjalf.timed_effects[0].seconds_left == 600
			and tjalf.diseases.has(3) and tjalf.diseases[3].counter == 4, "Zeitwirkung und Krankheit")
	_expect(tjalf.portrait != null and tjalf.portrait.resource_path.begins_with("res://"), "Portrait als Pfad")
	_expect(GameState.active_group == 1 and GameState.groups[1].members.size() == 1
			and GameState.groups[0].field == Vector2i(4, 5) and GameState.groups[0].facing == 2,
			"Gruppen: aktive Gruppe, Mitglieder, Feld und Blick")
	_expect(GameState.guest != null and GameState.guest.character_name == "Gast"
			and GameState.hero_pool.size() == 1, "Gast und Heldenpool")
	var world := GameState.world
	_expect(world.flag(&"binge3_air_counter") == 5 and world.god_favour[9] == 40
			and world.known_topics.has(&"kuslik") and world.dialog_anger[&"gashok.test"] == 2
			and world.defeated_monsters.has(12) and world.diary.size() == 1, "Weltzustand")
	_expect(World.clock.day == 17 and World.clock.month == 12 and World.clock.time_seconds == 3600 * 17
			and World.clock.weekday == 2, "Uhr: 15. Rahja 8:00 + 2 Tage 9 Stunden = Wassertag, 17. Rahja 17:00")
	_expect(GameState.location("BINGE3").revealed.has(Vector2i(2, 7))
			and GameState.location("BINGE3").objects["Door_119"].state == Door.State.BROKEN,
			"Ortszustand: aufgedeckte Felder, Feldobjekte")


## Vollständigkeit (G9.1): möglichst jeder Zustand des Spiels belegt – alle Merker des Katalogs (auch die der
## Ereignisse), Gifte, Krankheiten, Zeitwirkungen, Sonderzustände, Gegenstände mit Bruch, Bruchfaktor, Gift, Abnutzung,
## Stapeln und Ladungen, Tagebuch mit eigenen Einträgen, Handel, Lager, Herberge, Lagerhaus, Reise, Orte. Verglichen
## wird ein Abzug **aller** Skriptvariablen (nicht nur der exportierten) vor dem Speichern und nach dem Laden.
func _check_complete_state() -> void:
	print("Vollständigkeit")
	_build_state()
	var world := GameState.world
	var flag_names := Database.flags().entries().map(func(entry: FlagCatalog.Entry) -> StringName: return entry.name)
	for i in flag_names.size():
		# direkt, nicht über set_flag: Merkerauslöser sollen hier keine Ereignisse starten
		world.flags[flag_names[i]] = 1 + i % 7
	world.add_diary("Ein Eintrag mit Kennung.", "test.spur")
	world.add_own_diary("Ein eigener Eintrag.")
	world.received_items[166] = true
	world.timers[&"test_timer"] = 90
	world.talk_cooldowns[&"tavern.guest"] = 6
	world.clock_events[&"gemein.Stundentakt"] = 1234
	world.away_heroes[&"geisel"] = "Melina"
	world.banned_shops[3] = true
	world.market_thresholds[1] = 9
	world.market_female_sellers[Vector2i(1, 2)] = true
	world.traded_items[14] = -7
	world.item_prices[14] = 55
	world.banned_temples[2] = true
	world.inn_lodging = 2
	world.inn_days = 3
	world.inn_map = "GASHOK"
	world.inn_index = 4
	world.inn_paid = 120
	world.inn_beds[1] = true
	world.smith_repairs[5] = {"item": 14, "ready": 777}
	var depot := DepotStock.new()
	depot.item_ids.assign([14, 45])
	depot.counts.assign([1, 12])
	depot.paid_until = 999
	world.depots[1] = depot
	world.sequence_counts[&"test.1.sequence_1"] = 2
	world.stocks[&"stock_test"] = {"14": 3}
	world.finished_events[&"stadt.K1"] = true
	world.travel_known_sections[12] = true
	world.travel_known_directions[12] = 1
	world.travel_pursuers = 2
	world.camp_plan = {"guards": ["Tjalf", "", "Melina"], "supplies": "Tjalf", "herbs": ["Melina", 3]}
	world.camp_pending_night = {"wake": 4321, "entered": 2}
	world.weather_index = 4
	world.weather_level = 2
	world.game_started = true

	var tjalf := GameState.hero_by_name("Tjalf")
	var poison := Affliction.new()
	poison.counter = 3
	poison.taken_kk = 2
	tjalf.poisons[5] = poison
	tjalf.diseases[3].diagnosed = true
	tjalf.event_states[&"sooty"] = 1
	tjalf.spell_states[4] = 2
	tjalf.drunk = true
	tjalf.heal_block_seconds = 3600
	var sword: Weapon = null
	for index in Database.item_count():
		if Database.item(index) is Weapon and not Database.item(index).stackable:
			sword = Database.item(index).duplicate()
			break
	sword.broken = true
	sword.break_counter = 7
	sword.break_factor = 3
	sword.poison_type = 2
	sword.poison_doses = 1
	tjalf.set_slot("03_HandRSlot", sword)
	for index in Database.item_count():
		var candidate := Database.item(index) as Armour
		if candidate != null and candidate.armour_type != Armour.ArmourType.SHIELD:
			var worn := candidate.duplicate() as Armour
			worn.wear = 2
			worn.magic_known = true
			tjalf.set_slot(Hero.BACKPACK_SLOTS[1], worn)
			break
	tjalf.set_slot(Hero.BACKPACK_SLOTS[2], Database.item(45), 25)
	var torch := Database.item(65).duplicate() as Item
	torch.burn_quarters = 5
	torch.attached.assign([1, 2])
	tjalf.set_slot(Hero.BACKPACK_SLOTS[3], torch)
	var party := GameState.groups[0]
	party.money_heller = 4321
	party.travel = TravelPosition.new()
	party.travel.junction = 5
	party.travel.section = 12
	party.travel.progress = 400
	party.travel.plan = PackedInt32Array([5, 6, 7])
	var location := GameState.location("KVIRASIM")
	location.tiles[Vector2i(3, 4)] = 17
	location.walkable[Vector2i(3, 4)] = false
	location.objects["Chest_1"] = {"opened": true}

	# Sicherheitsnetz: ein geteilter Gegenstand, den Code versehentlich verändert hat, geht nicht verloren
	var shared := Database.item(14)
	var shared_weight := shared.weight_ounces
	shared.weight_ounces = shared_weight + 3
	GameState.hero_by_name("Melina").set_slot(Hero.BACKPACK_SLOTS[4], shared)

	var before_dump := _dump_game()
	var text := JSON.stringify(SaveSerializer.capture("Voll"))
	shared.weight_ounces = shared_weight   # nach einem Neustart wäre der Cache wieder unverändert
	GameState.new_game()
	World.clock.reset()
	SaveSerializer.apply(JSON.parse_string(text))
	var after_dump := _dump_game()
	var differences: Array[String] = []
	_compare(before_dump, after_dump, "", differences)
	_expect(differences.is_empty(), "alle Skriptvariablen nach dem Laden gleich (%d Merker, %d Unterschiede)"
		% [flag_names.size(), differences.size()])
	for line in differences.slice(0, 20):
		print("  | ", line)
	var melina_item := GameState.hero_by_name("Melina").item_at(Hero.BACKPACK_SLOTS[4])
	_expect(melina_item != null and melina_item.weight_ounces == shared_weight + 3 and melina_item.resource_path.is_empty()
		and Database.item(14).weight_ounces == shared_weight, "verändertes geteiltes Exemplar als eigenes gespeichert")
	var loaded_sword := GameState.hero_by_name("Tjalf").item_at("03_HandRSlot") as Weapon
	_expect(loaded_sword != null and loaded_sword.broken and loaded_sword.break_counter == 7 and loaded_sword.break_factor == 3
		and loaded_sword.poison_doses == 1, "Waffe: Bruch, Bruchzähler, Bruchfaktor, Gift")
	_expect(GameState.hero_by_name("Tjalf").count_at(Hero.BACKPACK_SLOTS[2]) == 25
		and GameState.world.diary.any(func(e: Dictionary) -> bool: return e.get("own", false)),
		"Stapel und eigene Tagebucheinträge")


## NPCs: jede Aufnahmestelle gefunden (Debug-Befehl `npc`), jeder der acht landet auf dem Gast-Platz der aktiven Gruppe
## und steht nach Speichern und Laden wieder dort (mit Werten und Inventar)
func _check_npcs() -> void:
	print("NPCs")
	var sources := DebugCommands.npc_sources()
	var found := Array(EventHeroes.COMPANIONS.slice(1)).filter(func(npc: String) -> bool: return sources.has(npc))
	_expect(found.size() == 7 and not sources.has("agdan"),
		"Aufnahmestellen in Ereignissen/Gesprächen für 7 NPCs, Agdan über das Heidekraut (%s)" % [found])
	if not ResourceLoader.exists(GameContent.active().npc_dir + "THURAZZ.tres"):
		print("  NPCs nicht exportiert (tools/chr.py) - übersprungen")
		return
	for npc_id in range(1, GameContent.active().npc_files.size()):
		_build_state()
		var npc := GameState.join_npc(npc_id)
		var before := SaveCodec.encode_object(GameState.guest) if npc != null else {}
		var text := JSON.stringify(SaveSerializer.capture("NPC"))
		GameState.new_game()
		World.clock.reset()
		SaveSerializer.apply(JSON.parse_string(text))
		var guest := GameState.guest
		_expect(npc != null and guest != null and guest.npc_id == npc_id and guest.character_name == npc.character_name
			and guest.group == GameState.active_group + 1 and SaveCodec.encode_object(guest) == before
			and GameState.active_heroes().has(guest),
			"NPC %d %s: Gast-Platz, nach dem Laden gleich" % [npc_id, npc.character_name if npc != null else "?"])
	# A45 (Forum B-54): MR aus der Datei (DSA2) oder nach der Formel (modern); Korima −7 bzw. −4
	var mr_setting := Settings.rules.npc_mr_from_file
	for from_file: bool in [true, false]:
		Settings.rules.npc_mr_from_file = from_file
		for npc_id in range(1, GameContent.active().npc_files.size()):
			var npc := GameState.join_npc(npc_id)
			if npc != null and npc.character_name.begins_with("Korima"):
				_expect(npc.magic_resistance == (-7 if from_file else -4),
					"A45 %s: Korima MR %d" % ["DSA2" if from_file else "modern", npc.magic_resistance])
	Settings.rules.npc_mr_from_file = mr_setting
	GameState.leave_npc()


## Abzug des ganzen Spielzustands: alle Skriptvariablen der GameState-Felder, des Weltzustands und der Uhr
func _dump_game() -> Dictionary:
	var result := {}
	for field in SaveSerializer.GAME_FIELDS:
		result[field] = _dump(GameState.get(field), 0)
	result["world"] = _dump(GameState.world, 0)
	var clock := {}
	for field in Clock.SAVED:
		clock[field] = World.clock.get(field)
	result["clock"] = clock
	return result


func _dump(value: Variant, depth: int) -> Variant:
	if depth > 12:
		return "…"
	if value is Array:
		return value.map(func(v: Variant) -> Variant: return _dump(v, depth + 1))
	if value is PackedInt32Array or value is PackedStringArray:
		return Array(value)
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[str(key)] = _dump(value[key], depth + 1)
		return result
	if value is Object:
		var object := value as Object
		if object == null:
			return null
		if object.get_script() == null:
			return (object as Resource).resource_path if object is Resource else str(object)
		var result := {"@class": (object.get_script() as Script).get_global_name()}
		for property in object.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not String(property.name).begins_with("_"):
				result[property.name] = _dump(object.get(property.name), depth + 1)
		return result
	return value


func _compare(a: Variant, b: Variant, path: String, out: Array[String]) -> void:
	if a is Dictionary and b is Dictionary:
		for key: Variant in a:
			if not b.has(key):
				out.append("%s/%s fehlt" % [path, key])
			else:
				_compare(a[key], b[key], "%s/%s" % [path, key], out)
		for key: Variant in b:
			if not a.has(key):
				out.append("%s/%s neu" % [path, key])
		return
	if a is Array and b is Array:
		if a.size() != b.size():
			out.append("%s: %d statt %d Einträge" % [path, b.size(), a.size()])
			return
		for i in a.size():
			_compare(a[i], b[i], "%s[%d]" % [path, i], out)
		return
	if typeof(a) != typeof(b) or a != b:
		out.append("%s: %s → %s" % [path, str(a).left(60), str(b).left(60)])


func _build_state() -> void:
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	# zuerst die Zeit: die Systeme der Welt rechnen beim Vorstellen Zeitwirkungen und Krankheiten ab
	World.clock.advance(2 * Clock.DAY_SECONDS + 9 * 3600)
	var tjalf := GameState.hero_by_name("Tjalf")
	tjalf.life = tjalf.max_life - 7
	tjalf.skills["Schwimmen"] = 9
	var dagger := Database.item(14).duplicate() as Item
	dagger.weight_ounces = 1
	tjalf.set_slot(Hero.BACKPACK_SLOTS[0], dagger)
	var effect := TimedEffect.new()
	effect.key = "MU"
	effect.value = 2
	effect.seconds_left = 600
	tjalf.timed_effects.append(effect)
	var disease := Affliction.new()
	disease.counter = 4
	tjalf.diseases[3] = disease
	var second := GameState.load_hero(HEROES + "CALDRIN.tres")
	GameState.add_hero(GameState.hero_by_name("Caldrin"), 1)
	GameState.guest = GameState.load_hero(HEROES + "DURIN.tres")
	GameState.guest.character_name = "Gast"
	GameState.hero_pool.append(second)
	GameState.groups[0].map = "BINGE3"
	GameState.groups[0].field = Vector2i(4, 5)
	GameState.groups[0].facing = 2
	GameState.active_group = 1
	var world := GameState.world
	world.set_flag(&"binge3_air_counter", 5)
	world.god_favour[9] = 40
	world.known_topics[&"kuslik"] = true
	world.dialog_anger[&"gashok.test"] = 2
	world.defeated_monsters[12] = true
	world.diary.append({"day": 3, "text": "Testeintrag"})
	var location := GameState.location("BINGE3")
	location.revealed[Vector2i(2, 7)] = true
	location.objects["Door_119"] = {"state": Door.State.BROKEN, "attempts": 2}


func _check_files() -> void:
	print("Dateien")
	_expect(SaveSerializer.save("Vor dem Drachen") == OK, "speichern")
	_expect(SaveSerializer.file_for("a/b:c") == "a_b_c.json", "ungültige Zeichen im Dateinamen ersetzt")
	var saves := SaveSerializer.list()
	_expect(saves.size() == 1 and saves[0].name == "Vor dem Drachen" and saves[0].heroes.size() == 1,
			"Liste mit Name und Gruppe")
	GameState.new_game()
	_expect(SaveSerializer.load_game(saves[0].file) == OK and GameState.hero_by_name("Tjalf") != null,
			"laden")
	# Zufall der Würfel (Optionen, Seite „Spiel“): mit dem Spielstand fallen nach dem Laden dieselben Würfe, wechselnd andere
	var seed_mode := Settings.dice_seed_mode
	Settings.dice_seed_mode = Settings.DiceSeed.WITH_SAVE
	var rolls: Array[PackedInt32Array] = []
	for mode: Settings.DiceSeed in [Settings.DiceSeed.WITH_SAVE, Settings.DiceSeed.WITH_SAVE, Settings.DiceSeed.CHANGING]:
		Settings.dice_seed_mode = mode
		SaveSerializer.load_game(saves[0].file)
		var row := PackedInt32Array()
		for i in 8:
			row.append(GameState.rules.dice.roll(1000))
		rolls.append(row)
	Settings.dice_seed_mode = seed_mode
	_expect(rolls[0] == rolls[1], "Würfel mit dem Spielstand: nach dem Laden dieselben Würfe")
	_expect(rolls[2] != rolls[0], "Würfel wechselnd: nach dem Laden andere Würfe")
	var broken := FileAccess.open(SaveSerializer.directory().path_join("kaputt.json"), FileAccess.WRITE)
	broken.store_string("{kein json")
	broken.close()
	_expect(SaveSerializer.list().size() == 2 and SaveSerializer.load_game("kaputt.json") != OK,
			"kaputte Datei: gelistet, lädt nicht")
	_expect(SaveSerializer.delete("kaputt.json") == OK and SaveSerializer.list().size() == 1, "löschen")
	_check_versions(saves[0].file)


## Versionierung (G9.5): Stände einer neueren Fassung lehnt das Spiel ab; ältere Stände ohne die später dazugekommenen
## Felder (hier: Handelszähler, Preise, Lagerplan vom 07.11.2026, Tagebuch-Kennungen) laden mit den Voreinstellungen;
## ein Stand ohne Versionsangabe gilt als Version 0 und geht durch `_migrate`.
func _check_versions(file: String) -> void:
	var path := SaveSerializer.directory().path_join(file)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var newer := data.duplicate(true)
	newer.version = SaveSerializer.VERSION + 1
	_write_save("neuer.json", newer)
	_expect(SaveSerializer.load_game("neuer.json") == ERR_FILE_UNRECOGNIZED, "Stand einer neueren Fassung: abgelehnt")
	var older := data.duplicate(true)
	older.erase("version")
	for key in ["traded_items", "item_prices", "camp_plan"]:
		(older.world as Dictionary).erase(key)
	for entry: Dictionary in older.world.get("diary", []):
		entry.erase("id")
		entry.erase("own")
	GameState.world.traded_items[14] = 3
	_write_save("alt.json", older)
	_expect(SaveSerializer.load_game("alt.json") == OK and GameState.world.traded_items.is_empty()
		and GameState.world.camp_plan.is_empty() and GameState.hero_by_name("Tjalf") != null,
		"älterer Stand ohne neue Felder und ohne Version: lädt mit Voreinstellungen")
	var foreign := data.duplicate(true)
	foreign.ruleset = "other"
	_write_save("fremd.json", foreign)
	_expect(data.get("ruleset") == "dsa2" and SaveSerializer.load_game("fremd.json") == ERR_INVALID_DATA,
		"Regelwerk-Kennung im Stand (%s); ein Stand eines anderen Regelwerks wird abgelehnt" % data.get("ruleset"))
	SaveSerializer.delete("neuer.json")
	SaveSerializer.delete("alt.json")
	SaveSerializer.delete("fremd.json")


func _write_save(file: String, data: Dictionary) -> void:
	var handle := FileAccess.open(SaveSerializer.directory().path_join(file), FileAccess.WRITE)
	handle.store_string(JSON.stringify(data))
	handle.close()


func _check_safety() -> void:
	print("Sicherheit")
	var hero := Hero.new()
	SaveCodec.decode_into(hero, {"portrait": "user://boese.tres", "figure": "res://icon.svg"})
	_expect(hero.portrait == null and hero.figure == null, "nur Ressourcen aus res:// vom passenden Typ")
	var party := Party.new()
	SaveCodec.decode_into(party, {"members": [{"class": "Item"}, {"class": "GameMenu"}]})
	_expect(party.members.is_empty() or party.members.all(func(member: Hero) -> bool: return member == null),
			"eingebettete Klassen nur, wenn sie zum Feld passen")


## Tür und Automap schreiben in den Ortszustand, und der Zustand kommt beim nächsten Laden der Karte zurück
func _check_door_and_automap() -> void:
	print("Ort")
	GameState.new_game()
	GameState.location("BINGE3").objects.clear()
	var map := MapLoader.new()
	map.map = "BINGE3"
	add_child(map)
	var door := map.door_at(Vector2i(4, 1))
	door.state = Door.State.BROKEN
	door.attempts = 3
	map.store_fields()
	map.queue_free()
	await get_tree().process_frame
	var data := JSON.stringify(SaveSerializer.capture())
	SaveSerializer.apply(JSON.parse_string(data))
	map = MapLoader.new()
	map.map = "BINGE3"
	add_child(map)
	door = map.door_at(Vector2i(4, 1))
	_expect(door.state == Door.State.BROKEN and door.attempts == 3 and map.walkable(4, 1),
			"Tür bleibt eingeschlagen und begehbar")
	map.queue_free()


func _check_menu() -> void:
	print("Menü")
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	var menu: GameMenu = main.get_node("GameMenu")
	_expect(not menu.visible, "Menü zu")
	_press(KEY_ESCAPE)
	await _frames(2)
	_expect(menu.visible and InputManager.is_active(InputManager.Context.POPUP), "Esc öffnet das Menü")
	await _shot("")
	menu.show_slots(true)
	await _frames(2)
	await _shot("_save")
	menu.close()
	await _frames(2)
	_expect(not menu.visible and InputManager.is_active(InputManager.Context.EXPLORATION), "Menü wieder zu")
	# Im Spiel: F5 sichert, die Gruppe geht weiter, F9 lädt - sie steht wieder am alten Feld
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	var saved_field := player.field
	_press(KEY_F5)
	await _frames(2)
	await _close_message()
	_expect(FileAccess.file_exists(SaveSerializer.directory().path_join(SaveSerializer.file_for(GameMenu.QUICK_SAVE))),
			"F5 sichert schnell")
	player._turn(1)
	await _frames(15)
	player._move(1)
	await _frames(20)
	_expect(GameState.active().field != saved_field or GameState.active().facing != 0,
			"die Gruppe hat sich bewegt (%s, Blick %d)" % [GameState.active().field, GameState.active().facing])
	_press(KEY_F9)
	await _frames(5)
	player = SceneRouter.current.get_node("Screen/View3D/Player")
	_expect(player.field == saved_field and GameState.active().field == saved_field,
			"F9 lädt: Gruppe wieder auf %s (steht auf %s)" % [saved_field, player.field])
	await _check_travel()
	main.queue_free()
	await _frames(2)


## Auf der Reise (G10.4): F5 sichert die Lage mitten im Abschnitt, F9 lädt zurück in den Reisemodus
func _check_travel() -> void:
	if not ResourceLoader.exists(TravelMode.WORLD_MAP):
		return
	var mode: TravelMode = SceneRouter.change_mode(&"travel", {"junction": 1})
	await _frames(3)
	mode.controller.teleport_to_route(mode.world_map.route(0), 0.5)
	mode.controller.hold(&"test")
	var saved := [GameState.active().travel.section, GameState.active().travel.progress]
	_press(KEY_F5)
	await _frames(2)
	await _close_message()
	mode.controller.teleport_to_junction(92)
	_press(KEY_F9)
	await _frames(5)
	var here := GameState.active().travel
	# Nach dem Laden läuft die Gruppe weiter; ein Takt bringt höchstens ein paar hundert Wegeinheiten
	_expect(SceneRouter.current_mode == &"travel" and here.section == saved[0] and absi(here.progress - saved[1]) < 1000,
			"Reise: F9 lädt die Lage im Abschnitt (%s, gesichert %s, Modus %s)" % [[here.section, here.progress], saved,
			SceneRouter.current_mode])


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate()
	release.pressed = false
	Input.parse_input_event(release)


## Den Hinweis „Schnellgespeichert.“ wegklicken
func _close_message() -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = Vector2(320, 180)
		Input.parse_input_event(click)
		await _frames(2)


func _shot(suffix: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENSHOT % suffix))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _clean() -> void:
	for file in DirAccess.get_files_at(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR.path_join(file))


func _print_difference(before: Dictionary, after: Dictionary) -> void:
	for key: String in before:
		if JSON.stringify(before[key]) != JSON.stringify(after.get(key)):
			print("  | Unterschied in '%s'" % key)
			var a := JSON.stringify(before[key])
			var b := JSON.stringify(after.get(key))
			var at := 0
			while at < mini(a.length(), b.length()) and a[at] == b[at]:
				at += 1
			print("  | vorher:  …", a.substr(maxi(at - 200, 0), 400))
			print("  | nachher: …", b.substr(maxi(at - 200, 0), 400))


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
