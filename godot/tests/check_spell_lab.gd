extends Node
## Prüfung des Zauberlabors (`tools/SpellLab.tscn`): Zauber gelingen ohne AE, der Gegner lebt; die Gardianum-Kuppel (A2)
## fängt Zauber ab und hält eine Spielrunde; aufgebrachte Wesen (A114); Beherrschungszauber lösen einander ab (A115) und
## sich mit der Zeit; Beschwörungen stehen auf dem Zielfeld und kämpfen; Transversalis; die beiden Helden zum Üben. Mit
## echtem Rendering Bilder nach screens/spell_lab_*.png.

const SCREENS := "res://../screens/"
const FULMINICTUS := 9

var errors := 0


func _ready() -> void:
	Settings.persist = false
	Engine.time_scale = 3.0
	if "--weather" in OS.get_cmdline_user_args():
		await _check_weather_menu()
		return
	Settings.rules.gardianum = RuleOptions.Gardianum.MODERN
	Settings.rules.charmed_attack_without_consequence = false
	GameState.rules.dice.set_seed(1)
	var lab: Node = load("res://tools/SpellLab.tscn").instantiate()
	add_child(lab)
	var screen: FightScreen = lab.screen
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	await _save("start")
	lab.set_process(false)   # füllt sonst LE und AE laufend auf
	var slot: FightHeroSlot = lab.caster()
	var enemy: FightEnemy = lab.target()
	var magic := screen.magic
	_expect(magic.menu_spells(slot).filter(func(spell: Spell) -> bool:
		return magic.block_reason(slot, spell) == CombatMagic.Block.OK).size() >= 50, "alle Kampfzauber sind frei")
	# Zauber kosten nichts und gelingen
	var ae := slot.astral()
	await magic.cast(slot, magic.spells[52], enemy, enemy.cell)
	_expect(slot.astral() == ae and enemy.life < lab.enemy_life and enemy.is_alive(), "Fulminictus trifft und kostet nichts")
	# Kuppel: fängt Schadenszauber von außen (Abstand 8) wie von innen (Abstand 5) ab, auch Krähenruf
	slot.gardianum = 200
	enemy.cell = slot.cell + Vector2i(0, 8)
	await get_tree().create_timer(1.0).timeout
	await _save("dome")
	var life := slot.hero.life
	for distance in [8, 5]:
		enemy.cell = slot.cell + Vector2i(0, distance)
		var shield := slot.gardianum
		magic.cast(enemy, magic.monster_spells[FULMINICTUS], slot, slot.cell)
		while slot.gardianum == shield and screen.is_inside_tree() and Time.get_ticks_msec() < 60000:
			await get_tree().process_frame
		await _save("dome_%d" % distance)
		while screen.get_node("%FirstDice").visible:
			await get_tree().process_frame
		_expect(slot.gardianum < shield and slot.hero.life == life, "Kuppel fängt Fulminictus aus Abstand %d ab" % distance)
	life = enemy.life
	await magic.cast(slot, magic.spells[22], enemy, enemy.cell)
	_expect(enemy.life == life, "auch ein Gegner in der Kuppel ist geschützt (Krähenruf)")
	var grid := screen.battlefield.get_node("%Board").get_node_or_null("DomeGrid") as TileMapLayer
	var walkable := screen.battlefield.walkable_fields()
	_expect(grid != null and not grid.get_used_cells().is_empty() and grid.get_used_cells().all(func(tile: Vector2i) -> bool:
		return FightScene.to_field(tile) in walkable and MagicDome.covers(slot.cell, FightScene.to_field(tile))),
		"blaues Gitter nur auf begehbaren Feldern in der Kuppel")
	life = slot.hero.life
	# auch ein Gegner in der Kuppel ist geschützt, wenn der Zauber von außen kommt
	enemy.cell = slot.cell + Vector2i(0, 5)
	_expect(MagicDome.covers(slot.cell, enemy.cell) and MagicDome.covers(slot.cell, slot.cell + Vector2i(6, 0))
		and not MagicDome.covers(slot.cell, slot.cell + Vector2i(5, 4)), "Radius der Kuppel: 6 Felder")
	slot.gardianum = 0
	await get_tree().process_frame
	_expect(slot.get_node_or_null(MagicDome.NODE_NAME) == null, "Kuppel verlischt mit dem Schild")
	# „Global“: der Schild schützt ohne Rücksicht auf die Entfernung; „DSA2“: gar nicht
	enemy.cell = slot.cell + Vector2i(0, 5)
	for mode: RuleOptions.Gardianum in [RuleOptions.Gardianum.GLOBAL, RuleOptions.Gardianum.ORIGINAL]:
		Settings.rules.gardianum = mode
		slot.gardianum = 200
		life = slot.hero.life
		await magic.cast(enemy, magic.monster_spells[FULMINICTUS], slot, slot.cell)
		_expect((slot.hero.life == life) == (mode == RuleOptions.Gardianum.GLOBAL), "Gardianum Stufe %d" % mode)
		slot.hero.life = slot.hero.max_life
	slot.gardianum = 0
	Settings.rules.gardianum = RuleOptions.Gardianum.MODERN
	await _check_patients(lab, screen)
	await _check_states(lab, screen)
	await _check_teleport(lab, screen)
	await _check_summons(lab, screen)
	await _check_provoked(lab, screen)
	print("Zauberlabor: %d Fehler." % errors)
	get_tree().quit(1 if errors else 0)


## Die Helden zum Üben: Verwandlung beenden am versteinerten, Balsam und Klarum Purum am verwundeten; beide ohne Phasen
func _check_patients(lab: Node, screen: FightScreen) -> void:
	var slot: FightHeroSlot = lab.caster()
	var magic := screen.magic
	var wounded: FightHeroSlot = lab.patients()[0]
	var stone: FightHeroSlot = lab.patients()[1]
	_expect(stone.has_status(&"petrified") and wounded.phases == 0 and stone.phases == 0, "versteinerter und verwundeter Held stehen da")
	_expect(magic.check_target(slot, magic.spells[5], stone, stone.cell) == 0, "der versteinerte ist ein Ziel")
	await magic.cast(slot, magic.spells[5], stone, stone.cell)
	_expect(not stone.has_status(&"petrified"), "Verwandlung beenden löst den Stein")
	var life := wounded.hero.life
	slot.hero.astral_energy = 60
	await _cast_amount(screen, slot, 33, wounded, 8)
	_expect(wounded.hero.life == life + 8, "Balsam heilt 8 LE am Schieberegler (%d → %d)" % [life, wounded.hero.life])
	await magic.cast(slot, magic.spells[35], wounded, wounded.cell)
	_expect(not wounded.hero.poisons.values().any(func(poison: Affliction) -> bool: return poison.active()), "Klarum Purum")
	lab.hurt_patients()
	_expect(stone.has_status(&"petrified") and wounded.hero.life == lab.PATIENT_LIFE and not wounded.hero.poisons.is_empty(),
		"Helden wieder verletzt")
	# Gardianum: Konto = AE + Stufe, hält 50 Kampfrunden
	await _cast_amount(screen, slot, 3, slot, 1)
	_expect(slot.gardianum == 1 + slot.level(), "Gardianum mit 1 AE: Konto %d" % slot.gardianum)
	for i in 49:
		slot.tick_round()
	_expect(slot.gardianum > 0, "hält 49 Runden")
	slot.tick_round()
	_expect(slot.gardianum == 0, "endet nach 50 Runden")


## Beherrschungszauber: der letzte zählt; Fesseln lösen sich mit der Zeit; Held in Fesseln
func _check_states(lab: Node, screen: FightScreen) -> void:
	var slot: FightHeroSlot = lab.caster()
	var enemy: FightEnemy = lab.target()
	var magic := screen.magic
	enemy.cell = slot.cell + Vector2i(0, 3)
	var saved := Settings.rules.control_spells_stack
	Settings.rules.control_spells_stack = false
	for pair: Array in [[7, &"pacified"], [8, &"bewitched"], [12, &"fleeing"], [17, &"dancing"], [6, &"banned"]]:
		await magic.cast(slot, magic.spells[pair[0]], enemy, enemy.cell)
		var active := CombatMagicDSA2.CONTROL.filter(func(status: StringName) -> bool: return enemy.has_status(status))
		_expect(active == [pair[1]], "nur der letzte Beherrschungszauber zählt: %s" % [active])
	Settings.rules.control_spells_stack = true
	await magic.cast(slot, magic.spells[17], enemy, enemy.cell)
	_expect(enemy.has_status(&"banned") and enemy.has_status(&"dancing"), "DSA2: Fessel und Tanz nebeneinander")
	Settings.rules.control_spells_stack = saved
	enemy.statuses.clear()
	await _save("bound_free")
	# Fessel: in Runde 1 löst sie sich mit 6 % je Phase, ab Runde 45 mit 50 %
	var round_before := screen.round_number
	for wanted: Array in [[1, 6], [100, 50]]:
		screen.round_number = wanted[0]
		var free := 0
		for i in 2000:
			enemy.add_status(&"banned")
			if magic.release_states(enemy):
				free += 1
			enemy.statuses.clear()
		_expect(absf(free / 20.0 - wanted[1]) < 3.5, "Fessel in Runde %d: löst sich in %.1f %% der Phasen (%d %%)" % [wanted[0], free / 20.0, wanted[1]])
	screen.round_number = round_before
	slot.add_status(&"banned")
	GameState.rules.dice.forced.assign([20])
	_expect(not magic.break_bonds(slot) and slot.has_status(&"banned"), "Held bleibt gefesselt")
	GameState.rules.dice.forced.assign([1])
	_expect(magic.break_bonds(slot) and not slot.has_status(&"banned"), "Held reißt sich los")
	slot.hero.timed_effects.clear()


## Transversalis: freies Feld, besetztes Feld, Feld hinter dem Rand (Flucht)
func _check_teleport(lab: Node, screen: FightScreen) -> void:
	var slot: FightHeroSlot = lab.caster()
	var enemy: FightEnemy = lab.target()
	var magic := screen.magic
	var spell: Spell = magic.spells[CombatMagicDSA2.TRANSVERSALIS]
	Settings.rules.no_extra_probes = true
	_expect(not magic.usable_in_fight(spell), "DSA2: kein Transversalis im Kampf")
	Settings.rules.no_extra_probes = false
	_expect(magic.usable_in_fight(spell) and magic.cost_text(spell) == "(10)", "Transversalis im Kampf für 10 AE")
	var walkable := screen.battlefield.walkable_fields()
	var home := slot.cell
	var free: Vector2i = walkable.filter(func(field: Vector2i) -> bool:
		return screen._figure_at(field) == null and FightFigure.STEPS.all(func(step: Vector2i) -> bool: return field + step != home))[-1]
	_expect(magic.check_target(slot, spell, null, free) == 0 and magic.check_target(slot, spell, enemy, enemy.cell) != 0,
		"Ziel: freies Feld ja, besetztes nein")
	_expect("teleportieren" in magic.confirm_text(slot, spell, free), "Rückfrage: " + magic.confirm_text(slot, spell, free))
	slot.add_status(&"banned")
	magic.cast(slot, spell, null, free)
	await get_tree().create_timer(0.8).timeout
	await _save("teleport")
	while slot.cell != free or float(FigureHull.of(slot).get_shader_parameter(&"dissolve")) > 0.0:
		await get_tree().process_frame
	_expect(slot.cell == free and not slot.has_status(&"banned"), "steht auf dem neuen Feld, Fessel ab")
	slot.cell = home
	var outside := Vector2i(-99, -99)
	var board := screen.battlefield.board_fields()
	for field in walkable:
		for step in FightFigure.STEPS:
			if not field + step in board:
				outside = field + step
	screen.can_flee = false
	_expect(magic.check_target(slot, spell, null, outside) != 0, "ohne Flucht kein Feld hinter dem Rand")
	screen.can_flee = true
	_expect(magic.check_target(slot, spell, null, outside) == 0 and "fliehen" in magic.confirm_text(slot, spell, outside),
		"Rückfrage: " + magic.confirm_text(slot, spell, outside))
	await magic.cast(slot, spell, null, outside)
	_expect(slot.fled and not slot.visible, "aus dem Kampf entkommen")
	slot.fled = false
	slot.visible = true
	slot.cell = home


## Beschworene stehen genau auf dem gewählten Feld; der Elementar greift, vom Computer geführt, den Gegner an
func _check_summons(lab: Node, screen: FightScreen) -> void:
	var slot: FightHeroSlot = lab.caster()
	var enemy: FightEnemy = lab.target()
	var magic := screen.magic
	var node := screen.battlefield.get_node("%Enemies")
	enemy.cell = slot.cell + Vector2i(0, 5)
	for number: int in [18, 21, 24]:
		var field := slot.cell + Vector2i(0, 2)
		var count := node.get_child_count()
		await magic.cast(slot, magic.spells[number], null, field)
		var summoned := node.get_child(node.get_child_count() - 1) as FightEnemy
		_expect(node.get_child_count() > count and summoned.cell == field, "Zauber %d: %s steht auf %s (gewählt %s)" % [number,
			summoned.display_name(), summoned.cell, field])
		if number == 24:
			_expect(summoned.fights_for_heroes(), "der Elementar kämpft für die Helden")
			enemy.life = 500
			var hit := false
			for i in 12:
				summoned.bp = summoned.round_bp()
				await screen.ai.take_turn(summoned)
				if enemy.life < 500:
					hit = true
					break
			_expect(hit, "der Elementar greift den Gegner an (LE %d)" % enemy.life)
			_expect(lab.patients()[0].hero.life == lab.PATIENT_LIFE, "und keinen Helden")
		summoned.free()
		await get_tree().process_frame


func _cast_amount(screen: FightScreen, slot: FightHeroSlot, number: int, target: FightFigure, amount: int) -> void:
	var done := [false]
	var run := func() -> void:
		await screen.magic.cast(slot, screen.magic.spells[number], target, target.cell)
		done[0] = true
	run.call()
	var shot := false
	while not done[0]:
		await get_tree().process_frame
		for child in screen.get_children():
			if child is PopupSplit and child.visible:
				if not shot:
					shot = true
					await get_tree().process_frame
					await _save("amount_%d" % number)
				child.answered.emit(amount)


## A114: ein verhexter, ein besänftigter und ein beschworener Gegner wenden sich nach einem Angriff gegen alle
func _check_provoked(lab: Node, screen: FightScreen) -> void:
	var slot: FightHeroSlot = lab.caster()
	var enemy: FightEnemy = lab.target()
	enemy.cell = slot.cell + Vector2i(0, 1)
	var ally := screen.spawn_enemy(16, slot.cell + Vector2i(1, 0), true)
	_expect(ally.fights_for_heroes() and ally in screen.ai._candidates(enemy, screen.ai._opponent_filter(enemy)),
		"beschworener Zombie ist ein Ziel des Gegners")
	ally.max_life = 500
	ally.life = 500
	await screen.melee(slot, ally, ally.cell)
	_expect(ally.fights_everyone() and not ally.fights_for_heroes() and ally.has_status(&"summoned"), "Zombie ist aufgebracht")
	await _save("provoked")
	var targets := screen.ai._candidates(ally, screen.ai._opponent_filter(ally))
	_expect(slot in targets and enemy in targets and not ally in targets, "aufgebrachter Zombie greift Helden und Gegner an")
	_expect(ally in screen.ai._candidates(enemy, screen.ai._opponent_filter(enemy)), "der Gegner wehrt sich gegen ihn")
	# erneut bezaubern
	enemy.add_status(&"provoked")
	await screen.magic.cast(slot, screen.magic.spells[8], enemy, enemy.cell)
	_expect(enemy.fights_for_heroes() and not enemy.fights_everyone(), "Böser Blick zähmt ein aufgebrachtes Wesen")
	await screen.melee(slot, enemy, enemy.cell)
	_expect(enemy.fights_everyone(), "verhexter Gegner ist nach dem Angriff aufgebracht")
	await screen.magic.cast(slot, screen.magic.spells[7], enemy, enemy.cell)
	_expect(enemy.has_status(&"pacified") and not enemy.fights_everyone(), "Bannbaladin besänftigt ihn wieder")
	Settings.rules.charmed_attack_without_consequence = true
	await screen.melee(slot, enemy, enemy.cell)
	_expect(enemy.has_status(&"pacified"), "DSA2: der Besänftigte bleibt friedlich")
	Settings.rules.charmed_attack_without_consequence = false


func _expect(ok: bool, text: String) -> void:
	print("  %s: %s" % ["ok" if ok else "FEHLER", text])
	if not ok:
		errors += 1


func _save(shot: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "spell_lab_%s.png" % shot))


## Zweites Menü „Wetter“ (-- --weather): Umschalten, Wetter ohne Neustart, Schnee und Wasser mit Neustart, Einbruch ins Eis
func _check_weather_menu() -> void:
	var lab_script: GDScript = load("res://tools/spell_lab.gd")
	lab_script.set("menu", 1)
	lab_script.set("water", 2)
	for snowy: bool in [false, true]:
		lab_script.set("snow", snowy)
		var lab: Node = load("res://tools/SpellLab.tscn").instantiate()
		add_child(lab)
		var screen: FightScreen = lab.screen
		while screen.mode != FightScreen.Mode.MENU:
			await get_tree().process_frame
		_expect(lab.get_node("%Weather").visible and not lab.get_node("%Gardianum").visible, "nur die Knöpfe des Wetters")
		var ground := screen.battlefield.get_node("%Ground") as FightGround
		_expect(ground.snow == snowy and ground.frozen == snowy and not ground.kinds.is_empty(), "Teich, Schnee %s" % snowy)
		for kind: FightWeather.Kind in FightWeather.Kind.values():
			lab.show_weather(kind)
			await get_tree().create_timer(2.0).timeout
			await _save("weather_%d%d" % [int(snowy), kind])
		if snowy:
			await lab.break_ice()
			_expect(screen.terrain.soaked.size() == 1, "eingebrochen")
			await _save("weather_ice")
		lab.queue_free()
		await get_tree().process_frame
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))
