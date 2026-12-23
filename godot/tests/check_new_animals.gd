extends Node
## Prüfung der neuen Gegner (A121): Mammut (3 × 3 Felder), Spinnendämon (2 × 2), Morfu und Wildschwein (zwei Felder),
## Riesenamöbe, Achaz-Krieger, Rattenmeute, Gruftassel und Vampir (ein Feld), Haubenotter (zwei Felder, Giftbiss) – Startplatz, Laufen, Angriff, Hornsplitter der Morfu, Speicherstand, Flucht und Tod auf den
## Brettern der Ereignisse; dazu die Durchsichtigkeit großer Gegner (`FightCover`) und die Ereignisse mit beiden
## Stellungen des Schalters. Bilder nach screens/new_animals_*.png.
## Verbündete (A121, zwei Achaz gegen das Untier): Platz, Seite, Speicherstand, Sieg; Mammut als Verbündeter und feste Dekoration (A128).
## Fähigkeiten (A121): Geist, Sattwerden und „Geister bannen“ (Nachtalp), Ansturm (Warzennashorn), Gestank (Tatzelwurm);
## Zufallsbegegnungen mit neuen Gegnern: jede Aufstellung passt auf ihr Brett.
## Nur ein Teil: -- --abilities bzw. -- --random bzw. -- --monster=52 bzw. -- --allies bzw. -- --cover bzw. -- --events bzw. -- --stalled

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"
const Runner := preload("res://tests/check_event_runner.gd")
## Brett, Gegnerarten (wie in den Ereignissen), Seitenlänge, Zahl der Felder
const FIGHTS := {52: [153, [52], 3, 9], 76: [168, [76], 2, 4], 204: [156, [204, 204], 1, 2], 205: [5, [205, 205, 205], 1, 2],
	206: [166, [206, 206, 206], 1, 1], 200: [3, [200], 1, 1], 207: [156, [207, 207, 207], 1, 1], 208: [153, [208, 208], 1, 2],
	209: [153, [209, 209], 1, 1], 210: [166, [210, 210, 210], 1, 1], 211: [61, [211], 1, 1], 212: [61, [212], 3, 9],
	213: [153, [213], 2, 4], 214: [61, [214], 1, 1], 215: [5, [215], 1, 1]}

var errors := 0


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(11)
	Engine.time_scale = 6.0
	var parts := Array(OS.get_cmdline_user_args()).filter(func(part: String) -> bool:
		return part in ["--cover", "--events", "--stalled", "--allies", "--abilities", "--random"] or part.begins_with("--monster="))
	for monster: int in FIGHTS:
		if parts.is_empty() or "--monster=%d" % monster in parts:
			await _check_fight(monster)
	if parts.is_empty() or "--cover" in parts:
		await _check_cover()
	if parts.is_empty() or "--stalled" in parts:
		await _check_stalled()
	if parts.is_empty() or "--allies" in parts:
		await _check_allies()
		await _check_mammoth_ally(false)
		await _check_mammoth_ally(true)
		await _check_powder_wagon()
	if parts.is_empty() or "--abilities" in parts:
		await _check_abilities()
	if parts.is_empty() or "--random" in parts:
		await _check_random()
	if parts.is_empty() or "--events" in parts:
		await _check_events()
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _open(monster: int) -> FightScreen:
	GameState.new_game()
	GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(Database.fight_scene_path(FIGHTS[monster][0])), "replace_enemies": FIGHTS[monster][1],
		"fight_param": 2})
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	screen._finish(FightScreen.Result.VICTORY)
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


func _check_fight(monster: int) -> void:
	var kind := Database.enemy(monster)
	_expect(kind != null and kind.span == FIGHTS[monster][2] and kind.figure != null and kind.portrait != null
		and kind.resource_path.begins_with("res://combat/enemies/"), "Gegnerart %d" % monster)
	var screen := await _open(monster)
	var animals := screen._enemies_on_board()
	_expect(animals.size() == FIGHTS[monster][1].size(), "%d: Gegnerzahl %d" % [monster, animals.size()])
	var animal := animals[0]
	var title := animal.display_name()
	print(title)
	_expect(animal.occupied_fields().size() == FIGHTS[monster][3], title + ": Zahl der Felder")
	for one in animals:
		_check_standing(screen, one, title + ", Beginn")
	await _save("%d_start" % monster)
	var lives := _lives(screen)
	var hit := false
	var missiles := animal.missiles_left
	for i in 14 if kind.movement_points < 6 else 8:
		for one in animals:
			one.phases = 1
			one.bp = one.round_bp()
			await screen.ai.take_turn(one)
			_check_standing(screen, one, "%s, Zug %d" % [title, i], kind.two_cell)
		hit = hit or _lives(screen) < lives
		for slot in screen._hero_slots():   # die Helden halten durch
			if slot.hero.life < 12:
				slot.hero.life = slot.hero.max_life
		if i == 5:
			await _save("%d_attack" % monster)
	_expect(screen._hero_slots().any(func(slot: FightHeroSlot) -> bool: return FightAI._adjacent_field(animal, slot).x >= 0)
		or missiles > 0, title + ": erreicht die Helden")
	_expect(hit, title + ": schlägt zu")
	if kind.missiles > 0:
		_expect(animal.missiles_left < missiles and kind.natural_missiles and kind.figure.has_animation(&"shoot_se"),
			title + ": verschießt Hornsplitter")
	for slot in screen._hero_slots():
		slot.hero.dead = false
		slot.hero.unconscious = false
		slot.hero.life = slot.hero.max_life
	# Speicherstand
	screen.active_slot = screen._hero_slots()[0]
	screen.mode = FightScreen.Mode.MENU
	animal.life -= 5
	var cell := animal.cell
	var life := animal.life
	var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	animal.cell = cell + Vector2i(1, 0)
	animal.life = 1
	FightSave.apply(screen, state)
	_expect(animal.cell == cell and animal.life == life and animal.enemy.monster_id == monster, title + ": Speicherstand")
	if kind.flee_at_life > 0:
		animal.life = kind.flee_at_life - 1
		for i in 12:
			if animal.fled:
				break
			animal.phases = 1
			animal.bp = animal.round_bp()
			await screen.ai.take_turn(animal)
		_expect(animal.fled, title + ": flieht")
	elif monster in [52, 204]:   # die Bretter der anderen beiden sind ringsum zugemauert
		# Auch große Tiere kommen unter Horriphobus vom Brett
		animal.add_status(&"fleeing")
		for i in 20:
			if animal.fled:
				break
			animal.phases = 1
			animal.bp = animal.round_bp()
			await screen.ai.take_turn(animal)
		_expect(animal.fled, title + ": flieht unter Horriphobus")
	for one in animals:
		if one.fled:
			one.fled = false
			one.show()
			one.cell = cell
		await one.take_damage(999)
		_expect(not one.is_alive(), title + ": stirbt")
	await _save("%d_dead" % monster)
	await _close(screen)


# --- Durchsichtigkeit --------------------------------------------------------------------------------

func _check_cover() -> void:
	var screen := await _open(52)
	var mammoth := screen._enemies_on_board()[0]
	var slot := screen._hero_slots()[0]
	var walkable := screen.battlefield.walkable_fields()
	# Ein Held genau hinter dem Mammut
	var behind := mammoth.cell + Vector2i(0, 1)
	for field in walkable:
		var square := FightFigure.square(field + Vector2i(0, -1), 3)
		if square.all(func(part: Vector2i) -> bool: return part in walkable and screen._figure_at(part) in [null, mammoth]) \
				and screen._figure_at(field) == null and not field in square:
			mammoth.cell = field + Vector2i(0, -1)
			behind = field
			break
	slot.cell = behind + Vector2i(1, 0) if behind + Vector2i(1, 0) in walkable else behind
	await get_tree().create_timer(3.0).timeout
	_expect(is_equal_approx(mammoth.self_modulate.a, FightCover.ALPHA), "Mammut vor einem Helden ist halb durchsichtig (%s)" % mammoth.self_modulate.a)
	await _save("cover_on")
	# Im Zauberbild (Hülle) gilt die Durchsichtigkeit genauso; davor stehende Figuren zählen nicht
	var front := mammoth.cell + Vector2i(1, -3)
	slot.cell = front
	for other in screen._hero_slots():
		if other != slot:
			other.hide()
	await get_tree().create_timer(3.0).timeout
	_expect(is_equal_approx(mammoth.self_modulate.a, 1.0), "Mammut hinter einem Helden ist deckend (%s)" % mammoth.self_modulate.a)
	await _save("cover_off")
	await _close(screen)


func _lives(screen: FightScreen) -> int:
	return screen._hero_slots().reduce(func(sum: int, slot: FightHeroSlot) -> int: return sum + maxi(slot.hero.life, 0), 0)


## Nur begehbare Felder, auf denen sonst niemand steht
func _check_standing(screen: FightScreen, animal: FightEnemy, when: String, own_field_only := false) -> void:
	var walkable := screen.battlefield.walkable_fields()
	for field in ([animal.cell] as Array[Vector2i]) if own_field_only else animal.occupied_fields():
		_expect(field in walkable, "%s: %s ist nicht begehbar" % [when, field])
	for figure in screen.battlefield.figures_on_board():
		if figure != animal:
			for field in ([figure.cell] as Array[Vector2i]) if own_field_only else figure.occupied_fields():
				_expect(not (field == animal.cell if own_field_only else field in animal.occupied_fields()), "%s: überlappt %s" % [when, figure.display_name()])


# --- Verbündete --------------------------------------------------------------------------------------

func _check_allies() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(Database.fight_scene_path(156)), "replace_enemies": [114], "allies": [207, 207], "fight_param": 2})
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	var allies := _allies(screen)
	var foe: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e.enemy.monster_id == 114)[0]
	_expect(allies.size() == 2 and allies.all(func(e: FightEnemy) -> bool: return e.enemy.monster_id == 207),
		"Zwei Achaz kämpfen für die Helden (%d)" % allies.size())
	for ally in allies:
		_check_standing(screen, ally, "Verbündeter, Beginn")
	await _save("allies")
	var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	FightSave.apply(screen, state)
	_expect(_allies(screen).size() == 2, "Speicherstand: weiter zwei Verbündete")
	var lives := _lives(screen)
	var foe_life := foe.life
	for i in 14:
		for ally in allies:
			ally.phases = 1
			ally.bp = ally.round_bp()
			await screen.ai.take_turn(ally)
	_expect(foe.life < foe_life and _lives(screen) == lives, "Verbündete greifen das Untier an, nicht die Helden")
	await foe.take_damage(999)
	_expect(screen._check_end() and screen.mode == FightScreen.Mode.FINISHED, "Mit dem Untier endet der Kampf, die Verbündeten zählen nicht")
	while screen.last_rewards.is_empty() and get_tree() != null:
		await get_tree().process_frame
	_expect(screen.last_rewards.new_kinds == [114], "AP nur für das Untier (%s)" % [screen.last_rewards])
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


## Fremder Kampf mit Optionen bis zum ersten Heldenmenü
func _open_with(options: Dictionary) -> FightScreen:
	GameState.new_game()
	GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


## Das Mammut als Verbündeter, frei oder angekettet (A128): Platz für 3 × 3 Felder, Speicherstand, Verhalten, Gegenwehr auch ohne A114
func _check_mammoth_ally(chained: bool) -> void:
	var title := "Mammut angekettet" if chained else "Mammut frei"
	var orcs := [27, 27, 26, 26, 2, 2, 91]
	var screen := await _open_with({"fight": load(Database.fight_scene_path(77)), "replace_enemies": orcs, "allies": [52],
		"allies_chained": chained, "fight_param": 2})
	var mammoth := _allies(screen)[0]
	var place := mammoth.cell
	_check_standing(screen, mammoth, title)
	await _save("mammoth_chained" if chained else "mammoth_free")
	var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	FightSave.apply(screen, state)
	mammoth = _allies(screen)[0]
	_expect(mammoth.has_status(&"chained") == chained and mammoth.cell == place, title + ": Speicherstand")
	var orc: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e.enemy.monster_id == 91)[0]
	_expect((mammoth in screen.ai._candidates(orc, FightAI.Filter.HERO_SIDE)) != chained, title + ": Ziel für die Orks nur, wenn es frei ist")
	var lives := _lives(screen)
	for i in 6:
		mammoth.phases = 1
		mammoth.bp = mammoth.round_bp()
		await screen.ai.take_turn(mammoth)
	_expect((mammoth.cell == place) == chained and _lives(screen) == lives, title + ": %s, die Helden bleiben heil" % ("rührt sich nicht" if chained else "geht auf die Orks los"))
	Settings.rules.charmed_attack_without_consequence = true
	var hero := screen._hero_slots()[0]
	_expect(screen.provokes(hero, mammoth), title + ": schlägt zurück, auch wenn A114 aus ist")
	Settings.rules.charmed_attack_without_consequence = false
	await screen.provoke(mammoth)
	_expect(mammoth.fights_everyone() and hero in screen.ai._candidates(mammoth, FightAI.Filter.EVERYONE)
		and mammoth in screen.ai._candidates(orc, FightAI.Filter.HERO_SIDE), title + ": angegriffen kämpft es gegen alle")
	for enemy in screen._enemies_on_board():
		if enemy != mammoth:
			await enemy.take_damage(999)
	_expect(screen._check_end() == chained, title + ": ohne Orks %s" % ("ist der Kampf vorbei" if chained else "geht der Kampf gegen das Mammut weiter"))
	if not chained:
		await mammoth.take_damage(999)
		_expect(screen._check_end(), title + ": mit seinem Tod endet er")
	_expect(FightScreen.outcome.ally_fallen == int(not chained) and FightScreen.outcome.ally_provoked == int(chained),
		title + ": Ergebnis für das Ereignis %s" % [FightScreen.outcome])
	while screen.last_rewards.is_empty():
		await get_tree().process_frame
	_expect(not 52 in screen.last_rewards.new_kinds, title + ": keine AP für das Mammut")
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


## Feste Dekoration (A128): Planwagen und vier Pulverfässer auf dem Brett von Kampf 126, Explosion, Zähler
const POWDER_WAGON := [["covered_wagon_q", 17, 11], ["powder_keg", 11, 15], ["powder_keg", 19, 8], ["powder_keg", 13, 12], ["powder_keg", 10, 12]]

func _check_powder_wagon() -> void:
	var screen := await _open_with({"fight": load(Database.fight_scene_path(126)), "replace_enemies": [27, 27, 26, 26, 2, 2, 2, 91],
		"decor_place": POWDER_WAGON})
	var names := screen.battlefield.decor_placements.map(func(entry: Dictionary) -> String: return entry.name)
	_expect(names.has("covered_wagon_q") and screen.terrain.powder_fields().size() == 4,
		"Pulverwagen: Wagen und vier Fässer stehen (%s)" % [screen.terrain.powder_fields()])
	await _save("powder_wagon")
	for slot in screen._hero_slots():
		slot.hero.life = 500
	await screen.terrain.ignite(screen.terrain.powder_fields()[0])
	var left := screen.terrain.powder_fields().size()
	_expect(left < 4 and screen.terrain.explosions() == 4 - left, "Pulverwagen: %d Fässer heil, %d explodiert" % [left, screen.terrain.explosions()])
	screen._finish(FightScreen.Result.FLED)
	_expect(FightScreen.outcome.powder_left == left and FightScreen.outcome.powder_burst == 4 - left, "Pulverwagen: Zähler für das Ereignis")
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


func _allies(screen: FightScreen) -> Array[FightEnemy]:
	return screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e.has_status(&"ally"))


# --- Fähigkeiten -------------------------------------------------------------------------------------

func _check_abilities() -> void:
	var rules := GameState.rules.combat
	# Nachtalp: Hülle, gewöhnliche Waffen, Rüstung, Sattwerden, Speicherstand
	var screen := await _open(215)
	var ghost := screen._enemies_on_board()[0]
	var slot := screen._hero_slots()[0]
	_expect(FigureHull.of(ghost).get_shader_parameter(&"ghost") == 1.0, "Nachtalp: halb durchsichtig")
	slot.hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(1))
	_expect(slot.harmless_against(ghost), "Nachtalp: ein gewöhnliches Schwert richtet nichts aus")
	var outcome := CombatRules.Outcome.new()
	var step: CombatRules.Step = rules.resolve_damage(outcome, ghost, slot, false, CombatRules.Pane.FIRST, screen.combat_context())
	_expect(step.armour == 0 and step.drain >= 3, "Nachtalp: durch die Rüstung (%d), saugt %d" % [step.armour, step.drain])
	ghost.drained = 7
	var state: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	ghost.drained = 0
	FightSave.apply(screen, state)
	_expect(ghost.drained == 7, "Nachtalp: getrunkene LE im Speicherstand")
	await screen._sated(ghost)
	_expect(ghost.fled and not ghost.visible, "Nachtalp: satt, verschwindet")
	ghost.drained = ghost.enemy.sated_at
	await _save("nightmare_sated")
	screen.enemies_act = true
	_expect(screen._check_end(), "Nachtalp: der Kampf ist damit vorbei")
	while screen.last_rewards.is_empty() and get_tree() != null:
		await get_tree().process_frame
	_expect(int(screen.last_rewards.get("total", -1)) == 0, "Nachtalp: satt entkommen bringt keine AP (%s)" % [screen.last_rewards])
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	# Geister bannen
	screen = await _open(215)
	ghost = screen._enemies_on_board()[0]
	var spell: Spell = screen.magic.spells[CombatMagicDSA2.BANISH_SPIRITS]
	var mages := screen._hero_slots().filter(func(s: FightHeroSlot) -> bool: return s.hero.is_spellcaster())
	_expect(not mages.is_empty(), "Zauberkundiger in der Gruppe")
	var mage: FightHeroSlot = mages[0]
	for field in FightFigure.STEPS:
		if mage.cell + field in screen.battlefield.walkable_fields() and screen._figure_at(mage.cell + field) == null:
			ghost.cell = mage.cell + field
			break
	_expect(screen.magic.check_target(mage, spell, ghost, ghost.cell) == 0, "Geister bannen: Nachtalp daneben ist ein Ziel")
	_expect(screen.magic.check_target(mage, spell, slot if is_instance_valid(slot) else mage, mage.cell) != 0, "Geister bannen: kein Held als Ziel")
	Settings.rules.no_new_monsters = true
	_expect(not screen.magic.usable_in_fight(spell), "Geister bannen: mit dem Schalter nicht im Kampf")
	Settings.rules.no_new_monsters = false
	_expect(screen.magic.usable_in_fight(spell), "Geister bannen: modern im Kampf")
	await _save("nightmare_before")
	if OS.get_cmdline_user_args().has("--ghost-frames"):   # Bildfolge des Flackerns zum Ansehen
		for i in 8:
			await get_tree().create_timer(0.4 * Engine.time_scale).timeout
			await _save("ghost_%d" % i)
	mage.hero.spells[spell.spell_name] = 10
	mage.hero.astral_energy = 40
	GameState.rules.dice.forced.assign([1, 1, 1])
	_expect(await screen.ai._banish_ghosts(mage), "Computerheld: bannt den Geist")
	GameState.rules.dice.forced.clear()
	_expect(not ghost.is_alive() and mage.hero.astral_energy < 40, "Geister bannen: der Nachtalp vergeht (%d AE übrig)" % mage.hero.astral_energy)
	await _save("nightmare_banished")
	await _close(screen)
	# Warzennashorn: Ansturm nur mit Anlauf
	screen = await _open(213)
	var rhino := screen._enemies_on_board()[0]
	slot = screen._hero_slots()[0]
	for run: int in [0, 1, 3]:
		rhino.charge_steps = run
		outcome = CombatRules.Outcome.new()
		step = rules.resolve_damage(outcome, rhino, slot, true, CombatRules.Pane.FIRST, screen.combat_context())
		_expect(step.notice.contains(I18n.t(CombatDSA2.TEXT_CHARGE).get_slice("%s ", 1).left(8)) == (run >= 2), "Nashorn: %d Felder Anlauf (%s)" % [run, step.notice])
	await _close(screen)
	# Tatzelwurm: Gestank auf AT und PA
	screen = await _open(212)
	var worm := screen._enemies_on_board()[0]
	slot = screen._hero_slots()[0]
	var values := []
	for smell: int in [0, 2]:
		worm.enemy = worm.enemy.duplicate()
		worm.enemy.stench = smell
		worm.parried_round = -1
		slot.parried_round = -1
		var attack := rules.resolve_melee(slot, worm, screen.combat_context()).steps[0]
		slot.parried_round = -1
		values.append([attack.value, rules.resolve_melee(worm, slot, screen.combat_context()).steps[0].parry_value])
	_expect(values[0][0] - values[1][0] == 2 and values[0][1] - values[1][1] == 2, "Tatzelwurm: Gestank %s" % [values])
	await _close(screen)


# --- Zufallsbegegnungen ------------------------------------------------------------------------------

## Jede Aufstellung der neuen Zufallsbegegnungen (`reise_zufall.devt`) passt vollständig auf ihr Brett
func _check_random() -> void:
	var file: EditorFile = load("res://data/dsa/events/reise_zufall.devt")
	var fights := {}
	for flow: EditorFlow in file.flows.values():
		for node: Dictionary in flow.nodes.values():
			if node.get("replace_enemies"):
				var kinds: Array = node.replace_enemies.map(func(id: Variant) -> int: return int(id))
				fights["%s %s" % [node.enemies, kinds]] = [int(node.enemies), kinds]
	_expect(fights.size() >= 15, "Zufallsbegegnungen: %d Aufstellungen" % fights.size())
	for key: String in fights:
		GameState.new_game()
		GameState.fill_demo_group()
		var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
		screen.configure({"fight": load(Database.fight_scene_path(fights[key][0])), "replace_enemies": fights[key][1], "fight_param": 2})
		screen.enemies_act = false
		screen.notices_wait = false
		add_child(screen)
		while screen.mode != FightScreen.Mode.MENU:
			await get_tree().process_frame
		var enemies := screen._enemies_on_board()
		_expect(enemies.size() == fights[key][1].size(), "%s: %d Gegner" % [key, enemies.size()])
		for enemy in enemies:
			_check_standing(screen, enemy, key)
		await _close(screen)


# --- Patt im Computerkampf ---------------------------------------------------------------------------

## F98: Ein Wildschwein steht in der Nische (4, 21), ein Bewusstloser davor auf (4, 20). Früher rechnete „Kampf berechnen“
## endlos weiter; jetzt bekommt der Spieler die Helden zurück.
func _check_stalled() -> void:
	var screen := await _open(205)
	var boars := screen._enemies_on_board()
	for boar in boars.slice(1):
		boar.hide()
		boar.fled = true
	boars[0].cell = Vector2i(4, 21)
	boars[0].facing = 1
	screen.enemies_act = true
	var slots := screen._hero_slots()
	for slot in slots:
		slot.hero.astral_energy = 0
		for key: String in slot.hero.body.keys():
			slot.hero.set_slot(key, null)
	slots[0].cell = Vector2i(4, 20)
	slots[0].hero.life = 1
	slots[0].hero.unconscious = true
	if screen.active_slot == slots[0]:
		screen.active_slot = slots[1]
	screen.start_calculation(false)
	var start := Time.get_ticks_msec()
	await get_tree().process_frame
	while (screen.calculating or screen.mode != FightScreen.Mode.MENU) and Time.get_ticks_msec() - start < 30000:
		await get_tree().process_frame
	_expect(not screen.calculating and screen.mode == FightScreen.Mode.MENU and boars[0].is_alive()
		and I18n.t(FightScreen.TEXT_LOG_STALLED) in screen.log_lines, "Patt: Der Computerkampf gibt die Helden zurück (%s)" % screen.round_number)
	await _close(screen)


# --- Ereignisse --------------------------------------------------------------------------------------

func _check_events() -> void:
	const TRAVEL := "res://data/dsa/events/reise_eigene.devt"
	const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
	const KILLED := {"suempfe_monster_killed": 1}
	const SWAMP := "res://data/dsa/events/dungeon_suempfe.devt"
	const TEMPLE := "res://data/dsa/events/dungeon_namenloser2.devt"
	const MINE := "res://data/dsa/events/dungeon_binge7.devt"
	const HOLES := "res://data/dsa/events/dungeon_binge_gemein.devt"
	const CRYPT := "res://data/dsa/events/dungeon_phextempel.devt"
	# [Datei, Ereignis, Antworten, Würfe, Ausgang, Kampf ([] = keiner), Gegner, Text, Merker]
	var cases := [
		[TRAVEL, "eigen.Mammut", [0], 1, "won", [], [], "Er will nur wissen", "reise_mammoth_met"],
		[TRAVEL, "eigen.Mammut", [0], 20, "won", [153], [52], "geht in die Knie", "reise_mammoth_met"],
		[TRAVEL, "eigen.Mammut", [1], 20, "won", [], [], "sehr höflichen Bogen", "reise_mammoth_met"],
		[TRAVEL, "eigen.Mammut", [2], 20, "fled", [153], [52], "eher aus Prinzip", "reise_mammoth_met"],
		[TRAVEL, "eigen.Wildschweine", [0], 1, "won", [], [], "niest", "reise_wild_boars_met"],
		[TRAVEL, "eigen.Wildschweine", [0], 20, "driven_off", [5], [205, 205, 205], "sehr viele Eicheln", "reise_wild_boars_met"],
		[TRAVEL, "eigen.Wildschweine", [1], 20, "won", [5], [205, 205, 205], "gibt es Braten", "reise_wild_boars_met"],
		[TRAVEL, "eigen.Gargyl", [0], 1, "won", [], [], "ohne die Lippen zu bewegen", "reise_gargyle_met"],
		[TRAVEL, "eigen.Gargyl", [0], 20, "won", [61], [211], "ausgesprochen treuer Beamter", "reise_gargyle_met"],
		[TRAVEL, "eigen.Gargyl", [1], 20, "fled", [61], [211], "zwischen seinen Füßen", "reise_gargyle_met"],
		[TRAVEL, "eigen.Gargyl", [2], 20, "won", [], [], "ein kleines Stück weiter links", "reise_gargyle_met"],
		[TRAVEL, "eigen.Tatzelwurm", [0], 1, "won", [], [], "niemand holt Luft", "reise_tatzelwurm_met"],
		[TRAVEL, "eigen.Tatzelwurm", [0], 20, "driven_off", [61], [212], "in eine Felsspalte", "reise_tatzelwurm_met"],
		[TRAVEL, "eigen.Tatzelwurm", [1], 20, "won", [61], [212], "riecht er jetzt schlimmer", "reise_tatzelwurm_met"],
		[TRAVEL, "eigen.Tatzelwurm", [2], 20, "won", [], [], "gegen den Wind", "reise_tatzelwurm_met"],
		[TRAVEL, "eigen.Bergtroll", [0], 1, "won", [], [], "GERADE", "reise_mountain_troll_met"],
		[TRAVEL, "eigen.Bergtroll", [0], 20, "fled", [61], [214], "auf den Fuß des Trolls", "reise_mountain_troll_met"],
		[TRAVEL, "eigen.Bergtroll", [2], 20, "won", [61], [214], "Die Mauer hält", "reise_mountain_troll_met", {"reise_bridge_troll_done": 1}],
		[TRAVEL, "eigen.Bergtroll", [1], 20, "won", [], [], "VOR ALLEM DAS LETZTE", "reise_mountain_troll_met", {}, 45],
		[SECTIONS, "reise.A31", [0], 20, "won", [153], [213], "An Abwechslung schon", ""],
		[SECTIONS, "reise.A31", [2, 0], 20, "driven_off", [153], [213], "das Gebüsch nicht mehr", ""],
		[SWAMP, "suempfe.SU-Morfu", [], 1, "won", [156], [204, 204], "undichte Schläuche", "suempfe_morfus_defeated"],
		[SWAMP, "suempfe.SU-Morfu", [], 20, "fled", [156], [204, 204], "das Schmatzen", ""],
		[TEMPLE, "final2.FN2-Spinnendaemon", [], 1, "won", [165], [76, 39, 39], "Gewöhnlicher Stahl", "final2_spider_demon_defeated"],
		[TEMPLE, "final2.FN2-Spinnendaemon", [], 20, "fled", [165], [76, 39, 39], "es hat Zeit", ""],
		[MINE, "binge7.B7-10", [1, 1], 1, "won", [166], [206, 206, 206], "nicht verdauen konnten", "binge7_giant_amoebas_defeated"],
		[MINE, "binge7.B7-10", [1, 1], 1, "fled", [166], [206, 206, 206], "schwappt es enttäuscht", ""],
		[TRAVEL, "eigen.Haubenottern", [0], 1, "won", [], [], "finden ihn langweilig", "reise_hooded_vipers_met"],
		[TRAVEL, "eigen.Haubenottern", [0], 20, "won", [153], [208, 208], "Dann nochmal", "reise_hooded_vipers_met"],
		[TRAVEL, "eigen.Haubenottern", [1], 20, "driven_off", [153], [208, 208], "in eine Felsspalte", "reise_hooded_vipers_met"],
		[TRAVEL, "eigen.Haubenottern", [2], 20, "won", [], [], "Ihr schlagt einen Bogen", "reise_hooded_vipers_met"],
		[TRAVEL, "eigen.Haubenottern", [3], 1, "won", [], [], "wiegen sich mit", "reise_hooded_vipers_met", {}, 46],
		[TRAVEL, "eigen.Haubenottern", [3], 20, "fled", [153], [208, 208], "äußern sie Kritik", "reise_hooded_vipers_met", {}, 46],
		[CRYPT, "phextempel.PT17", [], 100, "won", [171], [], "haben ihre Ruhe wieder", "phextempel_crypt_lice_defeated"],
		[CRYPT, "phextempel.PT17", [], 100, "fled", [171], [], "Gruftasseln haben Zeit", ""],
		[HOLES, "binge.BA-2", [2], 3, "won", [171], [], "nach verbranntem Fell", "binge_rats_defeated", {}, 22],
		[SWAMP, "suempfe.SU-6", [], 1, "won", [171], [], "Doch tapfer", "suempfe_monster_killed", {"suempfe_lizard_village_visited": 1}],
		[SWAMP, "suempfe.SU-Schrein", [0], 1, "won", [], [], "ihr Wissen verschenkt", "suempfe_shrine_done", KILLED],
		[SWAMP, "suempfe.SU-Schrein", [0], 20, "won", [], [], "einen Topf Fisch", "", KILLED],
		[SWAMP, "suempfe.SU-Schrein", [1], 1, "won", [], [], "zehn Silbertaler", "suempfe_shrine_done", KILLED],
		[SWAMP, "suempfe.SU-Schrein", [2], 1, "won", [171], [], "aber nicht so", "suempfe_lizards_insulted", KILLED],
		[SWAMP, "suempfe.SU-Schrein", [3], 1, "won", [], [], "mit offenen Händen", "", KILLED],
		[SWAMP, "suempfe.SU-Schrein", [1], 1, "fled", [171], [], "keine Dummköpfe", "", {"suempfe_monster_killed": 1, "suempfe_lizards_insulted": 1}]]
	for case: Array in cases:
		for without: bool in [false, true]:
			Settings.rules.no_new_monsters = without
			GameState.new_game()
			GameState.fill_demo_group()
			GameState.active().money_heller = 5000
			for flag: String in (case[9] if case.size() > 9 else {}):
				GameState.world.set_flag(StringName(flag), case[9][flag])
			for hero in GameState.active().members:   # Instrumente und Fackeln nur, wo der Fall sie nennt
				for item: int in [37, 46, 95, 22, 65]:
					while hero.has_item(item):
						hero.set_slot(hero.slot_of(item), null)
			if case.size() > 10:
				GameState.active().members[0].set_slot("InventorySlot_0", Database.item(case[10]), 5)
			var ui := Runner.ScriptedUi.new()
			ui.answers = (case[2] as Array).duplicate()
			ui.fight_port = case[4]
			var forced: Array[int] = []
			for i in 40:
				forced.append(case[3])
			GameState.rules.dice.forced = forced
			var runner := EventRunner.new(load(case[0]), case[1])
			runner.ui = ui
			await runner.run()
			GameState.rules.dice.forced.clear()
			var all := "\n".join(ui.texts).replace("\n", " ")
			var title := "%s %s, Wurf %d, Ausgang %s" % [case[1], case[2], case[3], case[4]]
			if without:
				_expect((ui.fights.is_empty() or case[1] == "suempfe.SU-6" and not ui.fight_extra.has("allies")) and not all.contains(I18n.t(case[7])), title + ": DSA2 ohne neue Gegner")
				continue
			_expect(ui.fights == case[5], "%s: Kampf %s" % [title, ui.fights])
			_expect(ui.fight_extra.get("allies", []).size() == (2 if case[1] == "suempfe.SU-6" else 0), title + ": Verbündete")
			if not (case[6] as Array).is_empty():
				_expect(ui.fight_extra.get("replace_enemies", []).map(func(id: Variant) -> int: return int(id)) == case[6],
					"%s: Gegner %s" % [title, ui.fight_extra])
			_expect(all.contains(I18n.t(case[7])) or all.contains(case[7]), "%s: Text „%s“ fehlt: %s" % [title, case[7], all])
			if case[8] != "":
				_expect(GameState.world.flag(StringName(case[8])) == 1, "%s: Merker %s" % [title, case[8]])
				if case[0] not in [MINE, HOLES, CRYPT]:   # beim zweiten Mal geschieht nichts mehr
					ui.texts.clear()
					runner = EventRunner.new(load(case[0]), case[1])
					runner.ui = ui
					await runner.run()
					_expect(ui.texts.is_empty(), title + ": nur einmal")
	Settings.rules.no_new_monsters = false


func _expect(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		print("FEHLER: ", text)


func _save(image_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "new_animals_%s.png" % image_name))
