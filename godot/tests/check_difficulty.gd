extends Node
## Prüfung der Schwierigkeitsgrade (G13.1d, `Difficulty`, `docs/OPTIONALES.md` §2): Vorgaben, „Manuell“, Spielstand,
## Gegnerwerte im Kampf (LE, AT/PA, Schaden), zusätzliche Gegner (und wo keine kommen), Krankheiten, Hunger und Durst,
## Rast, Fallen, Kaufpreise, Editor im Startbildschirm und im Optionsmenü. „Mittel“ muss genau das Original sein.
## Ohne --headless zusätzlich Bilder nach screens/difficulty_*.png. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckDifficulty.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const FIGHTS := "res://combat/fights/dsa/"
## Kampf 0 (FST004): acht Orks und weitere – gewöhnlicher Kampf mit Gruppen
const GROUP_FIGHT := "fight_000_fst004.tscn"
## Kampf 170 (Troll, Tempel des Namenlosen): Bosskampf
const BOSS_FIGHT := 170

var _errors := 0
var _saved_difficulty: Difficulty


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_saved_difficulty = GameState.difficulty
	_check_presets()
	_check_save()
	_check_fight_values()
	_check_extra_enemies()
	_check_black_mage_waves()
	_check_diseases()
	_check_needs_and_rest()
	_check_traps_and_prices()
	await _check_editor()
	GameState.difficulty = _saved_difficulty
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _expect(ok: bool, text: String) -> void:
	print(("ok   " if ok else "FEHL ") + text)
	if not ok:
		_errors += 1


func _check_presets() -> void:
	var normal := Difficulty.of(Difficulty.Level.NORMAL)
	var easy := Difficulty.of(Difficulty.Level.EASY)
	var hard := Difficulty.of(Difficulty.Level.HARD)
	_expect([normal.enemy_life_percent, normal.enemy_attack_parry, normal.extra_enemies, normal.enemy_hit_bonus,
		normal.disease_percent, normal.needs_percent, normal.rest_bonus, normal.trap_damage_percent, normal.price_percent]
		== [100, 0, 0, 0, 100, 100, 0, 100, 100], "Mittel: alle Werte wie im Original")
	_expect([easy.enemy_life_percent, easy.enemy_attack_parry, easy.disease_percent, easy.extra_enemies]
		== [75, -2, 50, 0], "Leichter: Gegner 75 % LE, AT/PA −2, Krankheiten halb so oft, keine zusätzlichen Gegner")
	_expect([hard.enemy_life_percent, hard.extra_enemies, hard.enemy_attack_parry] == [120, 2, 1],
		"Schwerer: Gegner 120 % LE, bis zu 2 zusätzliche Gegner, AT/PA +1")
	var manual := Difficulty.of(Difficulty.Level.EASY)
	manual.set_value("enemy_life_percent", 500)
	_expect(manual.level == Difficulty.Level.MANUAL and manual.enemy_life_percent == 200 and manual.enemy_attack_parry == -2,
		"Ein Wert geändert: Manuell, Grenze 200 %, die übrigen Werte bleiben die von Leichter")
	manual.select(Difficulty.Level.MANUAL)
	_expect(manual.enemy_life_percent == 200, "Manuell wählen behält die Werte")
	_expect(Difficulty.scaled(17, 75) == 13 and Difficulty.scaled(17, 120) == 20, "Umrechnung gerundet (17 LE: 13 bzw. 20)")
	var dice := GameState.rules.dice
	dice.set_seed(3)
	var total := 0
	for i in 1000:
		total += Difficulty.scaled_random(2, 75, dice)
	_expect(total > 1400 and total < 1600, "Bruchteile zählen mit ihrer Wahrscheinlichkeit (2 × 75 %% über 1000 Stunden: %d)" % total)
	_expect(Difficulty.scaled_random(2, 100, dice) == 2, "100 %: unverändert")


func _check_save() -> void:
	GameState.difficulty = Difficulty.of(Difficulty.Level.HARD)
	GameState.difficulty.set_value("price_percent", 130)
	var data := SaveSerializer.capture_world("pruefung")
	var game: Dictionary = data.get("game", {})
	_expect(game.has("difficulty"), "Schwierigkeitsgrad steht im Spielstand")
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	SaveSerializer.apply(data)
	var loaded := GameState.difficulty
	_expect(loaded.level == Difficulty.Level.MANUAL and loaded.price_percent == 130 and loaded.extra_enemies == 2,
		"Spielstand geladen: Manuell mit den Werten von Schwerer und 130 % Kaufpreisen")
	game.erase("difficulty")
	SaveSerializer.apply(data)
	_expect(GameState.difficulty.level == Difficulty.Level.NORMAL, "Alter Spielstand ohne Schwierigkeitsgrad: Mittel")
	GameState.fill_demo_group()


## Ein Gegner der Kampfszene, ausgewürfelt und (bei `difficulty`) umgerechnet
func _enemy(difficulty: Difficulty) -> FightEnemy:
	var scene: FightScene = load(FIGHTS + GROUP_FIGHT).instantiate()
	add_child(scene)
	var enemy := scene.get_node("%Enemies").get_child(0) as FightEnemy
	GameState.rules.dice.set_seed(11)
	enemy.prepare()
	GameState.difficulty = difficulty
	enemy.apply_difficulty(difficulty)
	return enemy


func _check_fight_values() -> void:
	var normal := _enemy(Difficulty.of(Difficulty.Level.NORMAL))
	var values := [normal.max_life, normal.attack_value(), normal.parry_value()]
	var easy := _enemy(Difficulty.of(Difficulty.Level.EASY))
	_expect(easy.max_life == Difficulty.scaled(values[0], 75) and easy.attack_value() == values[1] - 2
		and easy.parry_value() == values[2] - 2, "Leichter: Ork mit 75 %% LE (%d statt %d), AT/PA −2" % [easy.max_life, values[0]])
	var hard := _enemy(Difficulty.of(Difficulty.Level.HARD))
	_expect(hard.max_life == Difficulty.scaled(values[0], 120) and hard.attack_value() == values[1] + 1,
		"Schwerer: Ork mit 120 %% LE (%d), AT +1" % hard.max_life)
	GameState.difficulty = Difficulty.of(Difficulty.Level.EASY)
	var roll := DiceRoll.new()
	roll.count = 1
	roll.sides = 6
	roll.modifier = 2
	_expect(easy.damage_bonus(roll) == 1, "Leichter: Schaden 1W6+2 wird 1W6+1")
	roll.modifier = 0
	_expect(easy.damage_bonus(roll) == 0, "Leichter: 1W6 bleibt 1W6 (ein Treffer macht mindestens 1)")
	roll.modifier = -3
	_expect(easy.damage_bonus(roll) == -3, "Leichter: ein schon kleinerer Zuschlag bleibt, wie er ist")
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	roll.modifier = -3
	_expect(easy.damage_bonus(roll) == -3, "Mittel: Zuschlag unverändert")
	var summoned := FightEnemy.new()
	summoned.enemy = normal.enemy
	summoned.prepare()
	GameState.difficulty = Difficulty.of(Difficulty.Level.EASY)
	_expect(summoned.attack_value() == normal.enemy.attack, "Beschworene Wesen und Schatten: ohne Schwierigkeitsgrad")
	summoned.free()
	for node in get_children():
		if node is FightScene:
			node.free()


## FightScreen ohne Baum: nur das Brett, damit die Gegner gesetzt werden können
func _screen(fight_file: String) -> FightScreen:
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.battlefield = load(FIGHTS + fight_file).instantiate()
	add_child(screen.battlefield)
	return screen


func _drop(screen: FightScreen) -> void:
	screen.battlefield.free()
	screen.free()


func _fight_file(fight_id: int) -> String:
	for file in DirAccess.get_files_at(FIGHTS):
		if file.begins_with("fight_%03d_" % fight_id) and file.ends_with(".tscn"):
			return file
	return ""


func _check_extra_enemies() -> void:
	GameState.difficulty = Difficulty.of(Difficulty.Level.HARD)
	GameState.rules.dice.set_seed(4)
	var screen := _screen(GROUP_FIGHT)
	var before := screen.battlefield.get_node("%Enemies").get_child_count()
	var kinds := {}
	for node in screen.battlefield.get_node("%Enemies").get_children():
		kinds[(node as FightEnemy).enemy.monster_id] = true
	_expect(screen.allows_extra_enemies(), "Kampf 0 (Orks): zusätzliche Gegner erlaubt")
	screen._add_extra_enemies()
	var enemies := screen.battlefield.get_node("%Enemies").get_children()
	var added := enemies.size() - before
	var fields := {}
	var ok := true
	for node in enemies:
		var enemy := node as FightEnemy
		for field in enemy.occupied_fields():
			ok = ok and not fields.has(field)
			fields[field] = true
	var extra := enemies[-1] as FightEnemy
	_expect(added >= 1 and added <= 2 and kinds.has(extra.enemy.monster_id) and ok,
		"Schwerer: %d zusätzliche Gegner einer Art aus dem Kampf, jeder auf einem eigenen Feld" % added)
	_expect(extra.enemy.ap_reward == (enemies[0] as FightEnemy).enemy.ap_reward or extra.enemy.ap_reward > 0,
		"Zusätzliche Gegner bringen AP wie ihre Art")
	_drop(screen)
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	screen = _screen(GROUP_FIGHT)
	screen._add_extra_enemies()
	_expect(screen.battlefield.get_node("%Enemies").get_child_count() == before, "Mittel: keine zusätzlichen Gegner")
	_drop(screen)
	var boss := _fight_file(BOSS_FIGHT)
	if boss.is_empty():
		_expect(false, "Kampfszene %d fehlt" % BOSS_FIGHT)
		return
	GameState.difficulty = Difficulty.of(Difficulty.Level.HARD)
	screen = _screen(boss)
	_expect(not screen.allows_extra_enemies(), "Bosskampf 170 (Troll): keine zusätzlichen Gegner")
	_drop(screen)


## A81 (O1): Wellen der Schwarzmagier in Kampf 41 – Original 10/4/3/3 in den Runden 0/3/6/8, modern je 5 alle 3 Runden
func _check_black_mage_waves() -> void:
	var file := _fight_file(FightScreen.WAVES_FIGHT)
	if file.is_empty():
		_expect(false, "Kampfszene %d fehlt" % FightScreen.WAVES_FIGHT)
		return
	var saved: bool = Settings.rules.black_mages_original_waves
	for original: bool in [true, false]:
		Settings.rules.black_mages_original_waves = original
		var screen := _screen(file)
		screen._spread_waves()
		var waves := {}
		var first_kinds := {}
		for node in screen.battlefield.get_node("%Enemies").get_children():
			var enemy := node as FightEnemy
			waves[enemy.appear_round] = waves.get(enemy.appear_round, 0) + 1
			if enemy.appear_round == 0:
				first_kinds[enemy.enemy.monster_id] = true
		var expected := {0: 10, 3: 4, 6: 3, 8: 3} if original else {0: 5, 3: 5, 6: 5, 9: 5}
		_expect(waves == expected, "A81 %s: Wellen %s" % ["Original" if original else "modern", waves])
		if not original:
			_expect(first_kinds.size() == 2, "A81 modern: erste Welle mit Kampfmagiern und Streunern")
		_drop(screen)
	Settings.rules.black_mages_original_waves = saved


func _check_diseases() -> void:
	var conditions := GameState.rules.conditions
	var hero := GameState.load_hero(HEROES + "TJALF.tres")
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	GameState.difficulty.set_value("disease_percent", 0)
	var ill := 0
	for i in 200:
		hero.diseases.clear()
		conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 50)
		ill += 1 if hero.diseases.has(Hero.Disease.NUMBSKULL) else 0
	_expect(ill == 0, "Krankheiten 0 %: nie angesteckt")
	GameState.difficulty.set_value("disease_percent", 300)
	ill = 0
	for i in 200:
		hero.diseases.clear()
		conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 40)
		ill += 1 if hero.diseases.has(Hero.Disease.NUMBSKULL) else 0
	_expect(ill == 200, "Krankheiten 300 %: 40 % werden 120 %, immer angesteckt")
	GameState.difficulty = Difficulty.of(Difficulty.Level.EASY)
	GameState.rules.dice.set_seed(9)
	ill = 0
	for i in 2000:
		hero.diseases.clear()
		conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 20)
		ill += 1 if hero.diseases.has(Hero.Disease.NUMBSKULL) else 0
	_expect(ill > 140 and ill < 260, "Leichter: 20 %% werden 10 %% (%d von 2000)" % ill)
	hero.diseases.clear()


func _check_needs_and_rest() -> void:
	var hero := GameState.load_hero(HEROES + "TJALF.tres")
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	var group: Array[Hero] = [hero]
	var sums := []
	for level: Difficulty.Level in [Difficulty.Level.EASY, Difficulty.Level.NORMAL, Difficulty.Level.HARD]:
		GameState.difficulty = Difficulty.of(level)
		GameState.rules.dice.set_seed(2)
		hero.hunger = 0
		hero.thirst = 0
		var messages: Array[String] = []
		for i in 20:
			GameState.rules.needs.hour(hero, group, NeedsRules.Situation.new(), messages)
		sums.append(hero.hunger + hero.thirst)
	_expect(sums[1] == 20 * (2 + 4), "Mittel: 20 Stunden, Hunger 2 und Durst 4 je Stunde (%d)" % sums[1])
	_expect(sums[0] < sums[1] and sums[1] < sums[2], "Leichter langsamer, Schwerer schneller hungrig und durstig (%s)" % str(sums))
	var healed := []
	for bonus in [0, 3]:
		GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
		GameState.difficulty.set_value("rest_bonus", bonus)
		hero.hunger = 0
		hero.thirst = 0
		hero.diseases.clear()
		hero.poisons.clear()
		hero.regeneration_block_seconds = 0
		hero.life = 1
		GameState.rules.dice.set_seed(6)
		var messages: Array[String] = []
		GameState.rules.rest.sleep(hero, 0, 0, messages)
		healed.append(hero.life - 1)
	_expect(healed[1] == healed[0] + 3, "Erholung +3: drei LE mehr je Schlaf (%s)" % str(healed))


func _check_traps_and_prices() -> void:
	var trap := Trap.new()
	trap.damage = "1W6"
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	_expect(trap._damage_formula() == "-(1W6)", "Falle Mittel: Schaden wie im Original")
	GameState.difficulty = Difficulty.of(Difficulty.Level.EASY)
	_expect(trap._damage_formula() == "-((1W6)*50/100)", "Falle Leichter: halber Schaden")
	trap.free()
	_expect(ChestLock._trap_damage(10) == 5, "Truhenfalle Leichter: 10 LE werden 5")
	var shop := ShopData.new()
	# ein Gegenstand, bei dem 10 % sichtbar werden
	var item: Item = null
	for index in 300:
		var candidate: Item = Database.item(index)
		if candidate != null and GameState.rules.trade.list_price(candidate) >= 50:
			item = candidate
			break
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	var normal := GameState.rules.trade.buy_price(item, shop)
	GameState.difficulty = Difficulty.of(Difficulty.Level.HARD)
	var hard := GameState.rules.trade.buy_price(item, shop)
	GameState.difficulty = Difficulty.of(Difficulty.Level.EASY)
	var easy := GameState.rules.trade.buy_price(item, shop)
	_expect(easy <= normal and normal <= hard and easy < hard, "Kaufpreise: Leichter %d, Mittel %d, Schwerer %d" % [easy, normal, hard])


func _check_editor() -> void:
	GameState.difficulty = Difficulty.of(Difficulty.Level.NORMAL)
	var setup: NewGameSetup = load("res://ui/new_game/NewGameSetup.tscn").instantiate()
	add_child(setup)
	await get_tree().process_frame
	var editor := setup.get_node("%Difficulty") as DifficultyEditor
	var grid := editor.get_child(1) as Control
	_expect(editor.difficulty.level == Difficulty.Level.NORMAL and not grid.visible,
		"Startbildschirm: Mittel vorgewählt, Schieber verborgen")
	editor.choose(Difficulty.Level.MANUAL)
	_expect(grid.visible, "Startbildschirm: Manuell zeigt die Schieber")
	editor.set_slider("enemy_life_percent", 150)
	var chosen: Difficulty = setup.result().get("difficulty")
	_expect(chosen != null and chosen.enemy_life_percent == 150 and chosen.level == Difficulty.Level.MANUAL
		and GameState.difficulty.enemy_life_percent == 100, "Startbildschirm: eigene Werte im Ergebnis, das Spiel bleibt unberührt")
	editor.choose(Difficulty.Level.HARD)
	_expect(not grid.visible and setup.result().difficulty.enemy_life_percent == 120, "Startbildschirm: Schwerer setzt alle Werte")
	editor.choose(Difficulty.Level.MANUAL)
	await _shot("difficulty_new_game")
	setup.queue_free()
	var menu: OptionsMenu = load("res://ui/menus/OptionsMenu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	menu.open()
	menu.show_page(OptionsMenu.DIFFICULTY_PAGE)
	var options_editor := menu.get_node("%DifficultyEditor") as DifficultyEditor
	_expect(options_editor.difficulty == GameState.difficulty and (options_editor.get_child(1) as Control).visible,
		"Optionen: Reiter Schwierigkeit bearbeitet den laufenden Grad, Schieber sichtbar")
	options_editor.choose(Difficulty.Level.EASY)
	_expect(GameState.difficulty.level == Difficulty.Level.EASY and GameState.difficulty.enemy_life_percent == 75,
		"Optionen: Leichter gilt sofort im Spiel")
	options_editor.set_slider("extra_enemies", 3)
	_expect(GameState.difficulty.level == Difficulty.Level.MANUAL and GameState.difficulty.extra_enemies == 3,
		"Optionen: ein Schieber macht daraus Manuell")
	await _shot("difficulty_options")
	menu.queue_free()


func _shot(file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../screens"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/%s.png" % file))
