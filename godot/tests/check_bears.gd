extends Node
## Prüfung der Bären (A120, `tools/baer_grafik.py`, Gegnerarten 201–203): Startplatz auf 2 × 2 Feldern, Laufen, Angriff,
## Speicherstand, Flucht (`driven_off`) und Tod auf den Brettern der Ereignisse; dazu die Ausgänge der Ereignisse auf den
## Abschnitten 66 und 198 mit beiden Stellungen des Schalters. Bilder nach screens/bears_*.png.

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"
const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
const Runner := preload("res://tests/check_event_runner.gd")
## Brett und Gegnerart wie in den Ereignissen
const FIGHTS := [[61, 201], [61, 202], [63, 203]]

var errors := 0


func _ready() -> void:
	Settings.persist = false
	Settings.rules.animal_fights_as_text = false
	GameState.rules.dice.set_seed(7)
	Engine.time_scale = 6.0
	var parts := Array(OS.get_cmdline_user_args())   # nur ein Teil: -- --monster=202 bzw. -- --events
	for fight: Array in FIGHTS:
		if not "--events" in parts and (not parts.any(func(part: String) -> bool: return part.begins_with("--monster="))
				or "--monster=%d" % fight[1] in parts):
			await _check_fight(fight[0], fight[1])
	if not parts.any(func(part: String) -> bool: return part.begins_with("--monster=")):
		await _check_events()
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _check_fight(number: int, monster: int) -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	var kind := Database.enemy(monster)
	_expect(kind != null and kind.span == 2 and kind.figure != null and kind.portrait != null, "Gegnerart %d" % monster)
	for flees: bool in [true, false]:
		var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
		screen.configure({"fight": load(Database.fight_scene_path(number)), "replace_enemies": [monster], "fight_param": 2})
		screen.enemies_act = false
		screen.notices_wait = false
		add_child(screen)
		while screen.mode != FightScreen.Mode.MENU:
			await get_tree().process_frame
		var bears := screen._enemies_on_board()
		_expect(bears.size() == 1 and bears[0].is_wide(), "Kampf %d: genau ein Bär" % number)
		var bear := bears[0]
		var title := "%s (Kampf %d)" % [bear.display_name(), number]
		print(title, ", Flucht" if flees else ", Tod")
		_check_standing(screen, bear, title + ", Beginn")
		if flees:
			await _save("%d_start" % monster)
			var lives := _lives(screen)
			for i in 8:
				bear.phases = 1
				bear.bp = bear.round_bp()
				await screen.ai.take_turn(bear)
				_check_standing(screen, bear, "%s, Zug %d" % [title, i])
				if i == 4:
					await _save("%d_attack" % monster)
			_expect(screen._hero_slots().any(func(slot: FightHeroSlot) -> bool: return FightAI._adjacent_field(bear, slot).x >= 0),
				title + ": erreicht die Helden")
			_expect(_lives(screen) < lives, title + ": schlägt zu")
			for slot in screen._hero_slots():
				slot.hero.dead = false
				slot.hero.unconscious = false
				slot.hero.life = slot.hero.max_life
			# Speicherstand: Art, Feld und LE bleiben, und er wird nicht zum Erzdämon
			screen.active_slot = screen._hero_slots()[0]
			screen.mode = FightScreen.Mode.MENU
			bear.life -= 9
			var cell := bear.cell
			var life := bear.life
			var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
			bear.cell = Vector2i(cell.x + 1, cell.y)
			bear.life = 1
			FightSave.apply(screen, state)
			_expect(bear.cell == cell and bear.life == life and bear.enemy.monster_id == monster
				and not (state.enemies[0] as Dictionary).get("archdemon", true), title + ": Speicherstand")
			# Schwer verletzt läuft er davon; die rasende Bärin nie
			bear.life = maxi(1, kind.flee_at_life)
			for i in 12:
				if bear.fled:
					break
				bear.phases = 1
				bear.bp = bear.round_bp()
				await screen.ai.take_turn(bear)
			_expect(bear.fled == (kind.flee_at_life > 0), title + (": flieht" if kind.flee_at_life > 0 else ": flieht nie"))
		if not bear.fled:
			bear.take_damage(999)
			_expect(not bear.is_alive(), title + ": stirbt")
			await get_tree().create_timer(1.0).timeout
			await _save("%d_dead" % monster)
		screen.notices_wait = false
		print("  Kampfende")
		screen._finish(FightScreen.Result.VICTORY)
		_expect(FightScreen.driven_off == bear.fled, title + ": Ausgang „vertrieben“ nur nach der Flucht")
		await get_tree().process_frame
		remove_child(screen)
		screen.queue_free()
		await get_tree().process_frame


func _lives(screen: FightScreen) -> int:
	return screen._hero_slots().reduce(func(sum: int, slot: FightHeroSlot) -> int: return sum + maxi(slot.hero.life, 0), 0)


## Vier begehbare Felder, auf denen sonst niemand steht
func _check_standing(screen: FightScreen, bear: FightEnemy, when: String) -> void:
	var walkable := screen.battlefield.walkable_fields()
	for field in bear.occupied_fields():
		_expect(field in walkable, "%s: %s ist nicht begehbar" % [when, field])
	for figure in screen.battlefield.figures_on_board():
		if figure != bear:
			for field in figure.occupied_fields():
				_expect(not field in bear.occupied_fields(), "%s: überlappt %s" % [when, figure.display_name()])


# --- Ereignisse --------------------------------------------------------------------------------------

func _check_events() -> void:
	# [Ereignis, Antworten, Junges getötet, Ausgang, Kampf, Gegner, Text]
	var cases := [
		["reise.A198", [0], false, "driven_off", 63, 203, "beleidigten Blick"],
		["reise.A198", [0], false, "won", 63, 203, "umgestürzten Baum"],
		["reise.A198", [0], false, "fled", 63, 203, "sehr zufrieden"],
		["reise.A66", [1], false, "driven_off", 61, 201, "ängstliche Schreien"],
		["reise.A66", [1], false, "won", 61, 201, "fiept es leise"],
		["reise.A66", [1], false, "fled", 61, 201, "Weiter folgt sie Euch nicht"],
		["reise.A66", [1, 1], true, "won", 61, 202, "niederstrecken"],
		["reise.A69", [0, 1], false, "driven_off", 61, 201, "ängstliche Schreien"]]
	for case: Array in cases:
		for as_text: bool in [false, true]:
			Settings.rules.animal_fights_as_text = as_text
			GameState.new_game()
			GameState.fill_demo_group()
			var world := GameState.world
			world.set_flag(&"reise_a66_event_state", 1)
			world.set_flag(&"reise_bear_cub_killed", 1 if case[2] else 0)
			var before := _party_life()
			var ui := Runner.ScriptedUi.new()
			ui.answers = (case[1] as Array).duplicate()
			ui.fight_port = case[3]
			var runner := EventRunner.new(load(SECTIONS), case[0])
			runner.ui = ui
			await runner.run()
			var all := "\n".join(ui.texts).replace("\n", " ")
			var title := "%s %s, Ausgang %s" % [case[0], case[1], case[3]]
			if as_text:
				_expect(ui.fights.is_empty() and _party_life() < before, title + ": DSA2 ohne Kampf, mit Schaden")
				continue
			_expect(ui.fights == [case[4]] and ui.fight_extra.get("replace_enemies", []).map(func(id: Variant) -> int: return int(id)) == [case[5]],
				"%s: Kampf %s %s" % [title, ui.fights, ui.fight_extra])
			_expect(all.contains(I18n.t(case[6])) or all.contains(case[6]), "%s: Text „%s“ fehlt: %s" % [title, case[6], all])
	Settings.rules.animal_fights_as_text = false


func _party_life() -> int:
	return GameState.active_heroes().reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)


func _expect(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		print("FEHLER: ", text)


func _save(image_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "bears_%s.png" % image_name))
