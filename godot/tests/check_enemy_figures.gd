extends Node
## Neue Kampffiguren in bestehenden Kämpfen (A133, `EnemyFigures`): Tabelle, alle Kampfszenen, Schalter, Angriffe mit Waffe,
## Zauber und Schuss, Speichern, ausgetauschte Gegner, Ausnahmen aus dem Editor. Bilder screens/enemy_figures_*.png.
##   Godot_console --path godot res://tests/CheckEnemyFigures.tscn     (-- --shots=32,53 nur Bilder dieser Kämpfe)

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"
const COPY := "user://test_modern_figures.json"
const SHOTS := [169, 96, 41, 128, 94, 151, 157, 167, 32]

var errors := 0
var _kept: Array[Resource] = []   # sonst lädt jede Szene ihre Figuren neu


func _ready() -> void:
	Settings.persist = false
	Settings.rules.old_enemy_figures = false
	Settings.rules.no_new_decorations = true
	GameState.rules.dice.set_seed(5)
	Engine.time_scale = 6.0
	var shots := SHOTS
	for part in OS.get_cmdline_user_args():
		if part.begins_with("--shots="):
			shots = Array(part.get_slice("=", 1).split(",")).map(func(text: String) -> int: return text.to_int())
	if "--no-shots" in OS.get_cmdline_user_args():
		shots = []
	if shots == SHOTS or shots.is_empty():
		_check_sheets()
		_check_table()
		_check_scenes()
		_check_record()
		await _check_actions()
	for number: int in shots:
		for old: bool in [true, false]:
			Settings.rules.old_enemy_figures = old
			var screen := await _open({"fight": load(Database.fight_scene_path(number)), "fight_param": 2})
			for enemy: FightEnemy in screen.battlefield.get_node("%Enemies").get_children():
				var wanted := enemy.enemy.figure if old else enemy.modern_figure
				_expect(enemy.sprite_frames == wanted, "Kampf %d: %s zeigt die richtige Figur" % [number, enemy.name])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(SCREENS + "enemy_figures_%03d_%s.png" % [number, "dsa2" if old else "modern"])
			await _close(screen)
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


## Jede Figur der Tabelle gibt es, und sie kann, was die Gegnerart im Kampf tut
func _check_table() -> void:
	for key: String in EnemyFigures.table().types:
		var kind := Database.enemy(key.to_int())
		var names: Array = EnemyFigures.choices(key.to_int())
		_expect(kind != null and not names.is_empty(), "Gegnerart %s der Tabelle" % key)
		for figure_name: String in names:
			if figure_name.is_empty():
				continue
			var figure := EnemyFigures.load_figure(figure_name)
			_kept.append(figure)
			var enemy := FightEnemy.new()
			enemy.enemy = kind
			enemy.modern_figure = figure
			var needed: Array = ["stand", "step", "die", "corpse", "magic_hit", "petrified", enemy.attack_animation(), enemy.parry_animation()]
			if kind.missiles > 0:
				needed.append("shoot")
			if kind.spell_type >= 0 and kind.spell_type < 255:
				needed.append("cast")
			for animation: String in needed:
				_expect(["", "_sw", "_ne", "_se", "_nw"].any(func(tail: String) -> bool: return figure.has_animation(animation + tail))
					or animation == enemy.parry_animation() and not kind.armed, "%s (%s): Animation %s" % [kind.display_name, figure_name, animation])
			enemy.free()


## Eigene Figuren liegen als ein Sammelbild im Speicher, und die Verdeckungsprüfung liest daraus dasselbe wie aus dem Einzelbild
func _check_sheets() -> void:
	for figure_name: String in ["m_dwarf_2", "w_elf_3", "gargyle", "mammoth"]:
		var figure := EnemyFigures.load_figure(figure_name)
		var atlases := {}
		for animation in figure.get_animation_names():
			for i in figure.get_frame_count(animation):
				atlases[(figure.get_frame_texture(animation, i) as AtlasTexture).atlas] = true
		_expect(atlases.size() == 1, "%s: ein Bild statt %d" % [figure_name, atlases.size()])
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/eigen/fight/iso_chars/%s/%s.json" % [figure_name, figure_name]))
		var single: Image = (load("res://assets/eigen/fight/" + data.animations.stand.sw.frames[0].file) as Texture2D).get_image()
		var part := FightCover._image(figure.get_frame_texture(&"stand_sw", 0))
		_expect(part.get_size() == single.get_size() and part.get_data() == single.get_data(), figure_name + ": Bild aus dem Sammelbild")


## Alle Kampfszenen bringen beide Figuren mit; benannte Personen haben das richtige Geschlecht
func _check_scenes() -> void:
	var changed := 0
	var total := 0
	for number in range(1, 171):
		var path := Database.fight_scene_path(number)
		if path.is_empty():
			continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		for enemy: FightEnemy in scene.get_node("%Enemies").get_children():
			total += 1
			_kept.append(enemy.enemy)
			_expect(enemy.dsa2_figure == enemy.enemy.figure and enemy.modern_figure != null, "Kampf %d: %s hat beide Figuren" % [number, enemy.name])
			changed += int(enemy.modern_figure != enemy.dsa2_figure)
		scene.free()
	print("%d von %d Gegnern der Kampfszenen mit neuer Figur" % [changed, total])
	_expect(changed > 100, "Kampfszenen mit neuen Figuren")
	for case: Array in [[169, 0, "w_witch_3"], [151, 0, "w_elf_3"], [165, 0, "m_rogue_3"], [167, 0, "noble"], [32, 0, "m_warrior_3"]]:
		var scene: Node = (load(Database.fight_scene_path(case[0])) as PackedScene).instantiate()
		var enemy: FightEnemy = scene.get_node("%Enemies").get_child(case[1])
		_expect(EnemyFigures.name_of(enemy.modern_figure) == case[2], "Kampf %d: %s" % [case[0], case[2]])
		scene.free()


## Speichern im Editor: ohne Änderung bleibt die Tabelle, eine Änderung wird zur Ausnahme und wirkt beim nächsten Bau
func _check_record() -> void:
	var path := Database.fight_scene_path(53)
	var scene: Node = (load(path) as PackedScene).instantiate()
	var enemies := scene.get_node("%Enemies").get_children()
	DirAccess.remove_absolute(COPY)
	EnemyFigures.record(enemies, path, COPY)
	_expect(not FileAccess.file_exists(COPY), "Speichern ohne Änderung schreibt nichts")
	var enemy := enemies[1] as FightEnemy
	enemy.modern_figure = EnemyFigures.load_figure("w_jester_3")
	EnemyFigures.record(enemies, path, COPY)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COPY))
	_expect(saved.fights.get("53", {}).size() == 1 and saved.fights["53"].values()[0] == {"modern": "w_jester_3"}, "eine Änderung wird zur Ausnahme")
	_expect(saved.types == JSON.parse_string(FileAccess.get_file_as_string(EnemyFigures.TABLE)).types, "der Rest der Tabelle bleibt")
	enemy.modern_figure = null
	EnemyFigures.assign(enemies, 53)
	_expect(EnemyFigures.name_of(enemy.modern_figure) == "w_jester_3", "die Ausnahme wirkt beim Bau")
	DirAccess.remove_absolute(COPY)
	EnemyFigures._table = {}
	scene.free()


func _check_actions() -> void:
	# Szene aus älteren Spieldaten, ohne die beiden Felder
	var old_scene := (load(Database.fight_scene_path(169)) as PackedScene).instantiate() as FightScene
	for enemy: FightEnemy in old_scene.get_node("%Enemies").get_children():
		enemy.modern_figure = null
		enemy.dsa2_figure = null
	EnemyFigures.assign_missing(old_scene.get_node("%Enemies").get_children(), old_scene.fight_id)
	_expect(EnemyFigures.name_of((old_scene.get_node("%Enemies").get_child(0) as FightEnemy).modern_figure) == "w_witch_3",
		"ältere Kampfszene bekommt die Figuren nachgetragen")
	old_scene.free()
	var screen := await _open({"fight": load(Database.fight_scene_path(169)), "fight_param": 2})
	var witch := screen.battlefield.get_node("%Enemies").get_child(0) as FightEnemy
	_expect(witch.attack_animation() == "attack_blunt", "die Hexe schlägt mit dem Stock zu")
	await witch.perform("cast", screen.action_fps)
	_expect(witch.sprite_frames == EnemyFigures.load_figure("w_witch_3"), "nach dem Zauber dieselbe Figur")
	var other := EnemyFigures.load_figure("m_witch_3")
	witch.modern_figure = other
	var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	witch.modern_figure = null
	FightSave.apply(screen, state)
	_expect(witch.modern_figure == other, "der Spielstand merkt sich die Figur")
	(state.enemies[0] as Dictionary).erase("figure")
	FightSave.apply(screen, state)
	_expect(witch.modern_figure == other, "ältere Spielstände ohne Figur laden")
	Settings.rules.old_enemy_figures = true
	witch.update_figure()
	_expect(witch.sprite_frames == witch.enemy.figure and witch.attack_animation() == "attack", "Schalter auf DSA2: Figur und Angriff des Originals")
	Settings.rules.old_enemy_figures = false
	await _close(screen)
	screen = await _open({"fight": load(Database.fight_scene_path(61)), "replace_enemies": [112], "fight_param": 2})
	var elf := screen.battlefield.get_node("%Enemies").get_child(0) as FightEnemy
	_expect(elf.dsa2_figure == elf.enemy.figure and elf.modern_figure != null, "ausgetauschter Gegner")
	await _close(screen)
	# Trägt ein Held dieselbe Figur, weicht der Gegner aus
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.active_heroes()[0].figure = EnemyFigures.load_figure("m_dwarf_2")
	screen = await _open({"fight": load(Database.fight_scene_path(61)), "replace_enemies": [64], "fight_param": 2}, false)
	var dwarf := screen.battlefield.get_node("%Enemies").get_child(0) as FightEnemy
	_expect(EnemyFigures.name_of(dwarf.modern_figure) != "m_dwarf_2", "nie dieselbe Figur wie ein Held")
	await _close(screen)


func _open(options: Dictionary, fresh := true) -> FightScreen:
	if fresh:
		GameState.new_game()
		GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	screen.deployment_waits = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


func _expect(ok: bool, text: String) -> void:
	if not ok:
		errors += 1
		print("FEHLER: ", text)
