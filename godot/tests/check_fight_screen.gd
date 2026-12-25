extends Node
## Kampfbildschirm zum Ausprobieren: lädt FightScreen mit einem DSA-Kampf und der Demo-Gruppe.
##
## Nur mit dem Argument `-- --check` läuft zusätzlich ein Prüflauf, danach endet das Programm
## (Exitcode 1 bei Fehlern). Ohne Auswahl nur die Grundprüfung (jeder Held hat eine Kampffigur,
## Wegsuche, Bild fight_screen.png); weitere Gruppen gezielt wählen, nur die gerade nötigen:
##
##     --check=move,melee     einzelne Gruppen (Namen siehe GROUPS)
##     --check=all            alles in einem Kampf (dauert lange; die Gruppen stören sich dabei,
##                            für alle Gruppen besser den Testläufer tests/RunTests.tscn nehmen)
##
## Die Bilder landen in screens/ (Namen an den einzelnen Prüfungen). Braucht echtes Rendering
## (OHNE --headless starten):
##
##     Godot --path godot res://tests/CheckFightScreen.tscn -- --check=spells
##
## Mit `--record=<Name>` schreibt der Lauf jeden Wurf und den Endzustand nach `user://fight_records/<Name>/`
## (`FightRecord`, G18.5): Grundlage für das Herauslösen der Kampfregeln (`tools/kampf_aufzeichnung.py`).

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const FIGHT := "res://combat/fights/dsa/fight_077_fst193.tscn"
const SCREENS := "res://../screens/"

var errors := 0


## Prüfgruppen in fester Reihenfolge; jede kommt mit dem Zustand aus, den der Kampf beim Start hat
const SKELETON := 6
const GROUPS: Array[StringName] = [&"move", &"melee", &"ranged", &"fumbles", &"spells", &"damage",
		&"flight", &"victory", &"rules", &"ai", &"ai_heroes", &"ai_kinds", &"ai_improved",
		&"calculate", &"eclipse", &"menu", &"items", &"popups", &"use", &"equipment", &"hud", &"caught_out", &"tactics"]


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllen HUD und Kampf die Gruppe nicht mehr selbst
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.fight = load(FIGHT)
	var groups := _chosen_groups()
	var record: FightRecord = null
	if not groups.is_empty():
		# Prüflauf: fester Zufall, Gegner handeln nur in der Gruppe „ai“
		GameState.rules.dice.set_seed(1)
		screen.enemies_act = false
		if not _record_label().is_empty():
			record = FightRecord.new()
			record.start()
	if &"caught_out" in groups:
		# A97 (T-07): durchschaute Gegner (`fight_param` 3); nur allein sinnvoll, der Kampf startet so
		screen.configure({"fight": screen.fight, "fight_param": 3})
		for hero in GameState.active_heroes():
			hero.skills[FightDeployment.SKILL] = -50   # Kriegskunst misslingt (die Werte der Gegner würfeln vorher)
	if &"tactics" in groups:
		# A97 (S-06): Kriegskunst und Aufstellung; nur allein sinnvoll, der Kampf wartet auf den Spieler
		screen.configure({"fight": screen.fight, "tactics": true})
		screen.deployment_waits = true
		GameState.active_heroes()[0].skills[FightDeployment.SKILL] = 15
		GameState.rules.dice.forced.assign([1, 1, 1])
	add_child(screen)
	if &"tactics" in groups:
		await _check_tactics(screen)
	if groups.is_empty():
		return
	for node in screen.battlefield.get_node("%Heroes").get_children():
		var slot := node as FightHeroSlot
		if slot.hero != null and slot.hero.figure == null:
			_fail("%s hat keine Kampffigur" % slot.hero.character_name)
	_check_pathfinder()
	await _save("fight_screen.png")

	if &"move" in groups:
		await _check_hover(screen)
		await _check_move(screen)
	if &"melee" in groups:
		await _check_melee(screen)
		await _check_targeting(screen)
		await _check_debug_rolls(screen)
		_check_end_turn(screen)
	if &"ranged" in groups:
		_check_line_of_sight(screen)
		await _check_ranged(screen)
		await _check_enemy_ranged(screen)
	if &"fumbles" in groups:
		await _check_fumbles_and_criticals(screen)
	if &"spells" in groups:
		await _check_spells(screen)
		await _check_control_spells(screen)
		await _check_support_spells(screen)
		await _check_summons_and_monster_spells(screen)
		await _check_spell_costs(screen)
	if &"damage" in groups:
		await _check_hero_damage(screen)
		_check_late_arrival(screen)
	if &"flight" in groups:
		await _check_flight(screen)
	if &"victory" in groups:
		await _check_victory(screen)
	if &"rules" in groups:
		await _check_rule_options(screen)
	if &"ai" in groups:
		await _check_ai(screen)
	if &"ai_heroes" in groups:
		await _check_ai_heroes(screen)
	if &"ai_kinds" in groups:
		await _check_ai_kinds(screen)
	if &"ai_improved" in groups:
		await _check_ai_improved(screen)
	if &"calculate" in groups:
		await _check_calculate(screen)
	if &"eclipse" in groups:
		await _check_eclipse(screen)
	if &"menu" in groups:
		await _check_menu(screen)
	if &"items" in groups:
		await _check_items(screen)
	if &"popups" in groups:
		await _check_popups(screen)
	if &"use" in groups:
		await _check_use(screen)
	if &"equipment" in groups:
		_check_equipment(screen)
	if &"hud" in groups:
		await _check_hud(screen)
	if &"caught_out" in groups:
		_check_caught_out(screen)
	if record != null:
		var label := "_".join(groups.map(func(group: StringName) -> String: return String(group)))
		print("Aufzeichnung: %s (%d Würfe)" % [record.save(_record_label(), label, screen), record.rolls.size()])
	print("Prüfung beendet, %d Fehler." % errors)
	get_tree().quit(1 if errors else 0)


## Name der Aufzeichnung aus `--record=<Name>`, "" ohne
func _record_label() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--record="):
			return arg.trim_prefix("--record=")
	return ""


## Gewählte Prüfgruppen aus `--check[=a,b]`; leer ohne `--check`. `[&"basic"]` = nur Grundprüfung
func _chosen_groups() -> Array[StringName]:
	var chosen: Array[StringName] = []
	for arg in OS.get_cmdline_user_args():
		if arg == "--check":
			chosen.append(&"basic")
		elif arg.begins_with("--check="):
			chosen.append(&"basic")
			for group in arg.trim_prefix("--check=").split(",", false):
				if group == "all":
					chosen.append_array(GROUPS)
				elif StringName(group) in GROUPS:
					chosen.append(StringName(group))
				else:
					push_error("Unbekannte Prüfgruppe: %s" % group)
	return chosen


## Maus über „Angriff“: Bild fight_screen_hover.png
func _check_hover(screen: FightScreen) -> void:
	var option: Control = screen.get_node("%ActionMenu/Margin/Lines/Attack")
	# Dieselbe Benachrichtigung, die die Engine beim Überfahren schickt (ein simuliertes
	# Mausereignis kommt ohne echten Mauszeiger im Fenster nicht an)
	option.notification(Control.NOTIFICATION_MOUSE_ENTER)
	await _save("fight_screen_hover.png")
	option.notification(Control.NOTIFICATION_MOUSE_EXIT)


## „Runde beenden“ beendet die Phase; danach ist ein anderer Held am Zug (oder derselbe in der
## nächsten Runde)
func _check_end_turn(screen: FightScreen) -> void:
	var first := screen.active_slot
	var round_before := screen.round_number
	screen.end_turn()
	if screen.mode != FightScreen.Mode.MENU or first.phases != 0 and screen.round_number == round_before:
		_fail("Runde beenden: kein neuer Zug")
	elif screen.active_slot == first and screen.round_number == round_before:
		_fail("Runde beenden: derselbe Held noch einmal am Zug")


## Wegsuche auf freiem Brett: (0, 0) → (3, 3) ist 6 Felder lang mit genau einem Richtungswechsel
func _check_pathfinder() -> void:
	var walkable: Array[Vector2i] = []
	for x in 6:
		for y in 6:
			walkable.append(Vector2i(x, y))
	var path := FightPathfinder.new(walkable, [], Vector2i.ZERO).path_to(Vector2i(3, 3))
	var fields: Array[Vector2i] = [Vector2i.ZERO]
	fields.append_array(path)
	var turns := 0
	for i in range(2, fields.size()):
		turns += int(fields[i] - fields[i - 1] != fields[i - 1] - fields[i - 2])
	if path.size() != 6 or turns != 1:
		_fail("Wegsuche: %s (%d Wechsel)" % [path, turns])


## Bewegen: Ziel 3 Felder hinter der Reichweite, dann laufen
func _check_move(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var bp := screen.bp_left
	screen._start_move()
	var target := Vector2i(-1, -1)
	for field in screen.battlefield.walkable_fields():
		if screen._pathfinder.path_to(field).size() == bp + 3:
			target = field
			break
	if target.x < 0:
		_fail("kein Ziel %d Felder entfernt gefunden" % (bp + 3))
		return
	screen._show_path(target)
	var path := screen._path.duplicate()
	await _save("fight_screen_path.png")
	await screen._walk()
	if slot.cell != path[bp - 1]:
		_fail("Held steht auf %s statt %s" % [slot.cell, path[bp - 1]])
	# F100: ohne BP kein Menü (auch kein „Sichern“), der Zug endet von selbst und der nächste Held ist dran
	if screen.bp_left != 0 or screen._menu.visible:
		_fail("nach dem Laufen noch %d BP, Menü %s" % [screen.bp_left, "offen" if screen._menu.visible else "zu"])
	for i in 300:
		if screen._menu.visible:
			break
		await get_tree().process_frame
	if not screen._menu.visible or screen.bp_left <= 0 or slot.bp != 0 or slot.last_action == FightHeroSlot.Action.GUARD:
		_fail("Zug endet bei 0 BP nicht von selbst (Menü %s, %d BP)" % [screen._menu.visible, screen.bp_left])
	await _save("fight_screen_walked.png")


## Nahkampf: Held neben einen Gegner setzen, angreifen lassen, dann greift der Gegner an.
## Bildfolgen nach screens/fight_melee_hero_NN.png und fight_melee_enemy_NN.png.
func _check_melee(screen: FightScreen) -> void:
	GameState.rules.dice.set_seed(20261007)
	var hero := screen.active_slot
	var walkable := screen.battlefield.walkable_fields()
	var occupied: Array[Vector2i] = []
	for figure in screen.battlefield.figures_on_board():
		occupied.append_array(figure.occupied_fields())
	var enemy: FightEnemy = null
	for node in screen.battlefield.get_node("%Enemies").get_children():
		for step in FightFigure.STEPS:
			var field: Vector2i = node.cell + step
			if enemy == null and field in walkable and not field in occupied:
				enemy = node
				hero.cell = field
	if enemy == null:
		_fail("kein Gegner mit freiem Nachbarfeld")
		return
	if screen._enemy_at(enemy.cell) != enemy:
		_fail("Gegner auf dem Nachbarfeld wird nicht gefunden")
	await _record(screen.melee.bind(hero, enemy, enemy.cell), "fight_melee_hero")
	if enemy.life > enemy.max_life:
		_fail("Gegner-LE %d über dem Höchstwert %d" % [enemy.life, enemy.max_life])
	var life_before := hero.hero.life
	if enemy.is_alive():
		await _record(screen.melee.bind(enemy, hero, hero.cell), "fight_melee_enemy")
	if hero.hero.life > life_before:
		_fail("Held hat LE gewonnen")
	if screen.get_node("%FirstDice").visible or screen.get_node("%SecondDice").visible:
		_fail("Würfelfenster nach dem Kampf noch sichtbar")


## Zielwahl: Klick auf einen entfernten Gegner setzt rote Hinweisfelder und kehrt ins Menü
## zurück; die nächste Handlung löscht sie; Klick auf ein leeres Feld kehrt ins Menü zurück
func _check_targeting(screen: FightScreen) -> void:
	var far: FightEnemy = null
	for enemy in screen._enemies_on_board():
		var adjacent := false
		for field in enemy.occupied_fields():
			adjacent = adjacent or (field - screen.active_slot.cell) in FightFigure.STEPS
		if not adjacent:
			far = enemy
	if far == null:
		_fail("kein entfernter Gegner für die Zielwahl")
		return
	var layer: TileMapLayer = screen.battlefield.get_node("%Path")
	screen._start_attack()
	await screen._click_target(far.cell)
	var red := layer.get_used_cells().filter(func(c: Vector2i) -> bool:
		return layer.get_cell_atlas_coords(c) == screen._attack_from_tile)
	if red.is_empty() or screen.mode != FightScreen.Mode.MENU:
		_fail("entfernter Gegner: %d rote Felder, Modus %d" % [red.size(), screen.mode])
	await _save("fight_screen_attack_from.png")
	screen._start_attack()
	if not layer.get_used_cells().filter(func(c: Vector2i) -> bool:
			return layer.get_cell_atlas_coords(c) == screen._attack_from_tile).is_empty():
		_fail("rote Felder nach erneuter Handlungswahl nicht gelöscht")
	await screen._click_target(Vector2i(-5, -5))
	if screen.mode != FightScreen.Mode.MENU:
		_fail("Klick ins Leere kehrt nicht ins Menü zurück")


## Debug-Würfe mit mehreren Würfeln (Bildfolgen screens/fight_roll_<n>w6_NN.png)
func _check_debug_rolls(screen: FightScreen) -> void:
	for expression in ["2W6", "5W6+4", "9W6"]:
		var count := int(expression.split("W")[0])
		await _record(screen._show_debug_roll.bind(count, 6, 4 if "+" in expression else 0),
				"fight_roll_%s" % expression.to_lower().replace("+", "p"))


## Sichtlinie: Bresenham-Linie und Sperre durch ein undurchsichtiges Objekt
func _check_line_of_sight(screen: FightScreen) -> void:
	var line := FightScene.line_fields(Vector2i(0, 0), Vector2i(4, 2))
	if line != [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 2)]:
		_fail("Bresenham-Linie falsch: %s" % [line])
	var objects := screen.battlefield.object_fields()
	for field in objects:
		if objects[field]:
			continue
		# Ein undurchsichtiges Objekt zwischen zwei Nachbarfeldern auf derselben Zeile sperrt
		if not screen.battlefield.line_of_sight(field - Vector2i(1, 0), field + Vector2i(1, 0)):
			return
		_fail("undurchsichtiges Objekt auf %s sperrt die Sichtlinie nicht" % field)
		return


## Fernkampf: Held mit Kurzbogen und 3 Pfeilen schießt auf einen Gegner mit freier Sichtlinie;
## ein Pfeil weniger. Ein Ziel direkt daneben ist zu nah (kein BP-Abzug).
## Bildfolge screens/fight_ranged_NN.png
func _check_ranged(screen: FightScreen) -> void:
	var slot := screen.active_slot
	slot.hero.body[FightHeroSlot.RIGHT_HAND] = load("res://assets/nlt/items/009 - Kurzbogen.tres")
	slot.hero.body[FightHeroSlot.LEFT_HAND] = load("res://assets/nlt/items/010 - Pfeil.tres")
	slot.hero.body_counts[FightHeroSlot.LEFT_HAND] = 3
	if not slot.has_ammo():
		_fail("Kurzbogen mit Pfeilen hat keine Munition")
	var target: FightEnemy = null
	for enemy in screen._enemies_on_board():
		var delta := (enemy.cell - slot.cell).abs()
		if target == null and delta.x + delta.y >= 2 and delta != Vector2i.ONE \
				and screen.battlefield.line_of_sight(slot.cell, enemy.cell):
			target = enemy
	if target == null:
		_fail("kein Gegner mit freier Sichtlinie")
		return
	screen.bp_left = 12
	screen._start_attack()
	# Zielen mit der Fernwaffe zeigt eine Linie aus blauen Feldern zum Ziel
	screen._show_target(target.cell)
	await _save("fight_ranged_line.png")
	var missiles: Array[String] = []
	var board: Node = screen.battlefield.get_node("%Board")
	var watch := func(node: Node) -> void:
		if node is AnimatedSprite2D:
			missiles.append(String((node as AnimatedSprite2D).animation))
	board.child_entered_tree.connect(watch)
	await _record(screen._click_target.bind(target.cell), "fight_ranged")
	board.child_entered_tree.disconnect(watch)
	if not missiles.any(func(animation: String) -> bool: return animation in ["id204", "id205", "id206", "id207"]):
		_fail("kein fliegender Pfeil (%s)" % ", ".join(missiles))
	if slot.hero.body_counts.get(FightHeroSlot.LEFT_HAND, 0) != 2:
		_fail("Pfeil nicht verbraucht (%s übrig)" % slot.hero.body_counts.get(FightHeroSlot.LEFT_HAND))
	# Der Schuss beendet die Phase; die übrigen BP stehen am Heldenplatz
	if slot.bp != 12 - FightScreen.ATTACK_BP or screen.active_slot == slot:
		_fail("Fernkampf kostet nicht 3 BP oder beendet die Phase nicht (%d BP)" % slot.bp)
	screen._start_turn(slot)
	for enemy in screen._enemies_on_board():
		if (enemy.cell - slot.cell) in FightFigure.STEPS:
			var bp := screen.bp_left
			screen._start_attack()
			await screen._click_target(enemy.cell)
			if screen.bp_left != bp:
				_fail("zu nahes Ziel kostet trotzdem BP")
			break
	await _check_reload(screen, slot)
	slot.hero.body.erase(FightHeroSlot.RIGHT_HAND)
	slot.hero.body.erase(FightHeroSlot.LEFT_HAND)
	slot.hero.body_counts.erase(FightHeroSlot.LEFT_HAND)


## Gegner schießt auf einen Helden (Schuss, Ausweichen, Schaden). Bildfolge fight_enemy_shot_NN.png
func _check_enemy_ranged(screen: FightScreen) -> void:
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	enemy.missiles_left = 1
	var slot := screen.active_slot
	var life := slot.hero.life
	await _record(screen.enemy_ranged_attack.bind(enemy, slot), "fight_enemy_shot")
	if enemy.missiles_left != 0 or slot.hero.life > life:
		_fail("Gegner-Schuss: %d Schüsse übrig, LE %d → %d" % [enemy.missiles_left, life, slot.hero.life])


## Patzer, kritischer Treffer und Waffenbruch mit vorgegebenen Würfen (`Dice.forced`).
## Bildfolgen fight_critical_NN.png, fight_fumble_NN.png
func _check_fumbles_and_criticals(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var sword: Weapon = load("res://assets/nlt/items/001 - Schwert.tres")
	var enemy: FightEnemy = null
	for candidate in screen._enemies_on_board():
		for step in FightFigure.STEPS:
			var field: Vector2i = candidate.cell + step
			if enemy == null and field in screen.battlefield.walkable_fields() \
					and screen.battlefield.figures_on_board().all(func(f: FightFigure) -> bool:
						return not field in f.occupied_fields()):
				enemy = candidate
				slot.cell = field
	if enemy == null:
		_fail("kein Gegner für die Patzerprüfung")
		return
	enemy.life = 999
	slot.hero.life = slot.hero.max_life

	# Kritischer Treffer: Runde 10 (Schwelle < 7), AT-Wurf 1, Parade misslingt (19)
	slot.hero.body[FightHeroSlot.RIGHT_HAND] = sword
	screen.round_number = 10
	GameState.rules.dice.forced.assign([1, 19])
	await _record(screen.melee.bind(slot, enemy, enemy.cell), "fight_critical")
	if enemy.life >= 999:
		_fail("kritischer Treffer ohne Schaden")

	# Angriffspatzer: 20, Bestätigung 20, Folge 2 → die Waffe des Helden zerbricht (eigenes Exemplar)
	GameState.rules.dice.forced.assign([20, 1, 20, 2])
	await _record(screen.melee.bind(slot, enemy, enemy.cell), "fight_fumble")
	var own: Weapon = slot.hero.body.get(FightHeroSlot.RIGHT_HAND)
	if own == sword or not own.broken or sword.broken:
		_fail("Patzer 2: Waffe nicht (nur beim Helden) zerbrochen")
	if slot.weapon() != null:
		_fail("zerbrochene Waffe zählt noch als Waffe")

	# Waffenbruch bei gleichen Würfen: Bruchzähler 15, AT 1 = PA 1, W12 1 → 16 → bricht
	slot.hero.body[FightHeroSlot.RIGHT_HAND] = sword
	slot.own_weapon().break_counter = 15
	screen.round_number = 1
	GameState.rules.dice.forced.assign([1, 1, 1])
	await screen.melee(slot, enemy, enemy.cell)
	if not slot.hero.body[FightHeroSlot.RIGHT_HAND].broken:
		_fail("Waffenbruch bei gleichen Würfen fehlt")
	# unter 4 steigt der Zähler nur
	slot.hero.body[FightHeroSlot.RIGHT_HAND] = sword
	slot.own_weapon().break_counter = 2
	# Der Gegner wurde in dieser Runde schon angegriffen: ein zweiter Angriff bekommt +2 und keine Parade
	if enemy.parried_round != screen.round_number:
		_fail("Gegner: Angriff dieser Runde nicht vermerkt")
	var expected := slot.attack_value() + 2 + (CombatDSA2.HERO_ATTACK_BONUS if Settings.rules.hero_attack_bonus else 0)
	GameState.rules.dice.forced.assign([1, 1])
	var second := GameState.rules.combat.resolve_melee(slot, enemy, screen.combat_context())
	if second.steps[0].parries or second.steps[0].value != expected:
		_fail("Zweiter Angriff der Runde: pariert %s, AT %d" % [second.steps[0].parries, second.steps[0].value])
	enemy.parried_round = -1
	GameState.rules.dice.forced.assign([1, 1, 12])
	await screen.melee(slot, enemy, enemy.cell)
	var counted: Weapon = slot.hero.body[FightHeroSlot.RIGHT_HAND]
	if counted.broken or counted.break_counter != 3:
		_fail("Bruchzähler unter 4: %d, zerbrochen %s" % [counted.break_counter, counted.broken])

	# Paradepatzer des Helden gegen einen Gegnerangriff: AT 1, PA 20, Bestätigung 20, Folge 10 →
	# Selbstverletzung W6 (6)
	slot.parried_round = -1
	var life := slot.hero.life
	GameState.rules.dice.forced.assign([1, 20, 20, 10, 6])
	await screen.melee(enemy, slot, slot.cell)
	if slot.hero.life >= life:
		_fail("Paradepatzer ohne Selbstverletzung (LE %d → %d)" % [life, slot.hero.life])
	if slot.parried_round != screen.round_number:
		_fail("Parade dieser Runde nicht vermerkt")
	slot.hero.body.erase(FightHeroSlot.RIGHT_HAND)
	GameState.rules.dice.forced.clear()


## Zauber mit Caldrin (Magier): Spruchliste, Fulminictus (Stern, Magie-Treffer, AE = Schaden),
## Blitz, Plumbumbarum, Ignifaxius (Würfelzahl wählen), Eisenrost als Berührungszauber zu weit weg.
## Bildfolgen fight_spell_list.png, fight_fulminictus_NN.png, fight_ignifaxius_NN.png
func _check_spells(screen: FightScreen) -> void:
	var caster: FightHeroSlot = null
	for slot in screen._hero_slots():
		if slot.hero.character_name == "Caldrin":
			caster = slot
	if caster == null or not caster.is_capable():
		_fail("Caldrin fehlt oder kann nicht handeln")
		return
	caster.hero.astral_energy = caster.hero.max_astral
	screen._start_turn(caster)
	var names := screen.magic.castable(caster).map(func(spell: Spell) -> String: return spell.spell_name)
	for expected in ["Blitz", "Eisenrost", "Fulminictus", "Ignifaxius", "Plumbumbarum"]:
		if not expected in names:
			_fail("%s fehlt in der Spruchliste (%s)" % [expected, names])
	# Tooltip eines Spruchs: die konkrete Probe mit den Werten des Zaubernden (PT29)
	for spell in screen.magic.castable(caster):
		var tip := screen._spell_tooltip(caster, spell)
		var trio := "/".join(spell.trio)
		var shows := trio in tip and "Probe" in tip
		if spell.spell_name == "Ignifaxius" and not (shows and str(caster.attribute(spell.trio[0])) in tip):
			_fail("Tooltip des Ignifaxius ohne konkrete Probe: %s" % tip)
		if spell.number in FightScreen.NO_PROBE_SPELLS and not screen.magic.probed_lightning(spell) and shows:
			_fail("Tooltip von %s zeigt eine Probe, die es nicht gibt: %s" % [spell.spell_name, tip])
		if spell.spell_name == "Ignifaxius":
			print("Tooltip Ignifaxius: %s" % tip.replace("\n", " | "))
	# Ohne AE sind alle Zaubergruppen gesperrt, mit „Zu wenig Astralenergie!“ im Tooltip (PT30)
	caster.hero.astral_energy = 0
	var empty_run := func() -> void: await screen._start_spell()
	empty_run.call()
	await get_tree().process_frame
	await get_tree().process_frame
	for child in screen.get_children():
		if child is PopupList and child.visible:
			var options: Array = (child.get_node("%Entries") as Node).get_children()
			var all_locked := not options.is_empty() and options.all(func(option: PopupOption) -> bool:
				return option.disabled and not option.tooltip_text.is_empty()) and options.any(
				func(option: PopupOption) -> bool: return NltTexts.text("FIGHT", 58) in option.tooltip_text)
			if not all_locked:
				_fail("Zaubergruppen ohne AE nicht gesperrt")
			await _save("fight_spell_groups_locked.png")
			child.chosen.emit(-1)
	await get_tree().process_frame
	caster.hero.astral_energy = caster.hero.max_astral
	screen._start_turn(caster)
	# Playtest 20.12.2026: alle Zauberfelder, nicht im Kampf wirkende gesperrt mit Grund; Spalte Reichweite; zu niedriger
	# ZfW gesperrt mit Grund und Beschreibung
	var plumb_value: int = caster.hero.spells.get("Plumbumbarum", 0)
	caster.hero.spells["Plumbumbarum"] = -9
	var list_run := func() -> void: await screen._start_spell()
	list_run.call()
	await get_tree().process_frame
	await get_tree().process_frame
	await _save("fight_spell_list.png")
	var groups_ok := false
	var fight_group := -1
	for child in screen.get_children():
		if child is PopupList and child.visible:
			var options: Array = (child.get_node("%Entries") as Node).get_children()
			var locked := options.filter(func(option: PopupOption) -> bool: return option.disabled)
			groups_ok = not locked.is_empty() and locked.all(func(option: PopupOption) -> bool:
				return not option.tooltip_text.is_empty()) and locked.size() < options.size()
			for i in options.size():
				if (options[i] as PopupOption).own_text == SkillListPage.school_title("Kampf"):
					fight_group = i
			print("  | Zauberfelder: %d, gesperrt %d (%s)" % [options.size(), locked.size(),
				" / ".join(locked.map(func(option: PopupOption) -> String: return option.tooltip_text.replace("\n", " ")))])
			child.chosen.emit(fight_group)
	await get_tree().process_frame
	await get_tree().process_frame
	await _save("fight_spell_list_fight.png")
	var columns_ok := false
	var low_ok := false
	for child in screen.get_children():
		if child is PopupList and child.visible:
			var options: Array = (child.get_node("%Entries") as Node).get_children()
			var head := options[0] as PopupOption
			var by_name := {}
			for option: PopupOption in options.slice(1):
				by_name[option.own_text] = option
			columns_ok = head.columns.size() == 3 and head.columns[0] == "Reichweite" \
				and by_name.has("Fulminictus") and (by_name["Fulminictus"] as PopupOption).columns[0] == "fern" \
				and by_name.has("Eisenrost") and (by_name["Eisenrost"] as PopupOption).columns[0] == "nah"
			var plumb: PopupOption = by_name.get("Plumbumbarum")
			low_ok = plumb != null and plumb.disabled and "ZfW -9" in plumb.tooltip_text.replace("−", "-") \
				and plumb.tooltip_text.count("\n") >= 1
			print("  | Kampfzauber: Spalten %s, Plumbumbarum gesperrt: %s" % [head.columns,
				plumb.tooltip_text.replace("\n", " | ") if plumb != null else "fehlt"])
			child.chosen.emit(-1)
	await get_tree().process_frame
	for child in screen.get_children():
		if child is PopupList and child.visible:
			child.chosen.emit(-1)
	await get_tree().process_frame
	caster.hero.spells["Plumbumbarum"] = plumb_value
	if not groups_ok or fight_group < 0 or not columns_ok or not low_ok:
		_fail("Zaubermenü: Felder %s, Kampffeld %d, Spalte Reichweite %s, zu niedriger ZfW %s" % [groups_ok, fight_group,
			columns_ok, low_ok])

	var target: FightEnemy = null
	for enemy in screen._enemies_on_board():
		var delta := (enemy.cell - caster.cell).abs()
		if target == null and delta.x + delta.y > 1 and screen.battlefield.line_of_sight(caster.cell, enemy.cell):
			target = enemy
	if target == null:
		_fail("kein Zauberziel mit Sichtlinie")
		return
	target.life = 60

	# Fulminictus: Probe 1/1/1 gelingt; der Schaden kostet genau so viele AE
	var ae := caster.astral()
	screen._spell = screen.magic.spells[52]
	GameState.rules.dice.forced.assign([1, 1, 1])
	await _record(screen._cast.bind(target, target.cell), "fight_fulminictus")
	var damage := 60 - target.life
	if damage <= 0 or ae - caster.astral() != damage:
		_fail("Fulminictus: Schaden %d, AE %d → %d" % [damage, ae, caster.astral()])

	# Blitz: DSA2 ohne Probe, geblendet (A101 an)
	var lightning_rule: bool = Settings.rules.lightning_no_probe
	Settings.rules.lightning_no_probe = true
	screen._spell = screen.magic.spells[49]
	GameState.rules.dice.forced.assign([20, 20, 20])
	await screen._cast(target, target.cell)
	if not target.has_status(&"blinded"):
		_fail("Blitz blendet nicht")
	GameState.rules.dice.forced.clear()
	# A101 modern: Zauberprobe KL/IN/GE – misslungen (zwei Zwanzigen) halbe AE, nicht geblendet; gelungen geblendet
	Settings.rules.lightning_no_probe = false
	target.remove_status(&"blinded")
	caster.hero.astral_energy = maxi(caster.hero.astral_energy, 20)
	ae = caster.astral()
	# direkt über die Zauberregeln, damit der Zug des Zaubernden nicht verbraucht wird
	GameState.rules.dice.forced.assign([20, 20, 20])
	await screen.magic.cast(caster, screen.magic.spells[49], target, target.cell)
	var failed_ok := not target.has_status(&"blinded") and ae - caster.astral() == 2
	GameState.rules.dice.forced.assign([1, 1, 1])
	await screen.magic.cast(caster, screen.magic.spells[49], target, target.cell)
	var probed_ok := target.has_status(&"blinded")
	if not failed_ok or not probed_ok:
		_fail("Blitz mit Probe (A101): misslungen %s (AE %d → %d), gelungen %s" % [failed_ok, ae, caster.astral(), probed_ok])
	Settings.rules.lightning_no_probe = lightning_rule

	# Plumbumbarum: AT −3 dauerhaft
	target.remove_status(&"blinded")
	var attack := target.attack_value()
	screen._spell = screen.magic.spells[54]
	GameState.rules.dice.forced.assign([1, 1, 1])
	await screen._cast(target, target.cell)
	if target.attack_value() != maxi(0, attack - 3):
		_fail("Plumbumbarum: AT %d → %d" % [attack, target.attack_value()])

	# Ignifaxius: 1W6 wählen, Probe gelingt. Die Phase davor kann geendet haben, also Caldrin wieder am Zug
	caster.hero.astral_energy = caster.hero.max_astral
	screen._start_turn(caster)
	var life := target.life
	screen._spell = screen.magic.spells[53]
	GameState.rules.dice.forced.assign([1, 1, 1])
	var done := [false]
	var run := func() -> void:
		await screen._cast(target, target.cell)
		done[0] = true
	run.call()
	await get_tree().process_frame
	for child in screen.get_children():
		if child is PopupSplit:
			await _save("fight_ignifaxius_choice.png")
			child.answered.emit(1)
	while not done[0]:
		await get_tree().process_frame
	if target.life >= life:
		_fail("Ignifaxius ohne Schaden")

	# Eisenrost ist ein Berührungszauber: ein entferntes Ziel ist zu weit weg
	if screen.magic.check_target(caster, screen.magic.spells[51], target, target.cell) != FightScreen.FIGHT_TOO_FAR:
		_fail("Eisenrost auf Entfernung nicht abgelehnt")
	# … und zeigt die Felder rot, von denen aus er ginge (PT31)
	if target.is_alive():
		screen._spell = screen.magic.spells[51]
		screen.mode = FightScreen.Mode.SPELL_TARGET
		screen._click_spell_target(target.cell)
		await get_tree().process_frame
		var marked := (screen.battlefield.get_node("%Path") as TileMapLayer).get_used_cells().size()
		if marked == 0:
			_fail("Eisenrost außer Reichweite ohne rote Zielfelder")
		await _save("fight_spell_too_far.png")
		screen._clear_path()
	GameState.rules.dice.forced.clear()


## Beherrschungs- und Statuszauber direkt über CombatMagic.cast (Probe vorgegeben).
## Bilder fight_salander.png, fight_properties.png
func _check_control_spells(screen: FightScreen) -> void:
	var caster := screen.active_slot
	var magic: CombatMagicDSA2 = screen.magic
	var enemies := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return not magic._is_skeleton(e) and not e.enemy.is_animal)
	if enemies.size() < 4:
		_fail("zu wenige Gegner für die Statuszauber")
		return
	caster.hero.max_astral = 200
	caster.hero.astral_energy = 200
	# Hohe ZfW, damit die vorgegebene Probe sicher gelingt (MR des Ziels zählt mit)
	var known := caster.hero.spells.duplicate()
	for number in [7, 11, 16, 40, 72, 73]:
		caster.hero.spells[magic.spells[number].spell_name] = 30
	var cast := func(number: int, target: FightFigure) -> void:
		GameState.rules.dice.forced.assign([1, 1, 1])
		await magic.cast(caster, magic.spells[number], target, target.cell)

	await cast.call(16, enemies[0])
	if not enemies[0].has_status(&"asleep") or enemies[0].parry_value() != 0 or enemies[0].is_capable():
		_fail("Somnigravis: schläft nicht")
	await cast.call(72, enemies[1])
	if not enemies[1].has_status(&"petrified") or enemies[1].attack_value() != 0:
		_fail("Paralü: nicht versteinert")
	await cast.call(73, enemies[2])
	if not enemies[2].has_status(&"fly_agaric") or enemies[2].animation != &"fly_agaric":
		_fail("Salander: kein Fliegenpilz (%s)" % enemies[2].animation)
	await _save("fight_salander.png")
	var ae := caster.astral()
	await cast.call(11, enemies[3])
	if caster.astral() != ae:
		_fail("Herr der Tiere auf ein Nicht-Tier kostet AE")
	await cast.call(40, enemies[3])
	await _save("fight_properties.png")
	for enemy in screen._enemies_on_board():
		if enemy.enemy.is_animal:
			await cast.call(7, enemy)
			if enemy.has_status(&"pacified"):
				_fail("Bannbaladin wirkt auf ein Tier")
			break
	GameState.rules.dice.forced.clear()
	caster.hero.spells = known
	for enemy in [enemies[0], enemies[1], enemies[2]]:
		enemy.statuses.clear()
		enemy.update_figure()


## Stärkungs- und Heilzauber: Balsam (Zahl wählen), Armatrutz, Duplicatus, Hexenknoten, Dunkelheit,
## Gardianum gegen einen Fulminictus eines Gegners
func _check_support_spells(screen: FightScreen) -> void:
	var caster := screen.active_slot
	var magic: CombatMagicDSA2 = screen.magic
	caster.hero.max_astral = 300
	caster.hero.astral_energy = 300
	var known := caster.hero.spells.duplicate()
	for number in [3, 33, 46, 48, 62, 80]:
		caster.hero.spells[magic.spells[number].spell_name] = 30
	# Zahl am Schieberegler wählen
	var cast_choosing := func(number: int, target: FightFigure, field: Vector2i, amount: int) -> void:
		GameState.rules.dice.forced.assign([1, 1, 1])
		await _cast_amount(screen, caster, magic.spells[number], target, field, amount)

	# Balsam: 3 LE heilen (Kosten 7)
	caster.hero.life = caster.hero.max_life - 10
	var life := caster.hero.life
	var ae := caster.astral()
	await cast_choosing.call(33, caster, caster.cell, 3)
	if caster.hero.life != life + 3 or ae - caster.astral() != 7:
		_fail("Balsam: LE %d → %d, AE %d → %d" % [life, caster.hero.life, ae, caster.astral()])
	# Armatrutz: RS +2
	var armour := caster.armour_value()
	await cast_choosing.call(62, null, caster.cell, 2)
	if caster.armour_value() != armour + 2:
		_fail("Armatrutz: RS %d → %d" % [armour, caster.armour_value()])
	# A69: ein zweiter Armatrutz ersetzt modern den ersten (RS +3 statt +2 +3); DSA2 zählt beide
	var stacks: bool = Settings.rules.armatrutz_stacks
	caster.hero.astral_energy = maxi(caster.hero.astral_energy, 20)
	Settings.rules.armatrutz_stacks = false
	await cast_choosing.call(62, null, caster.cell, 3)
	if caster.armour_value() != armour + 3:
		_fail("Armatrutz modern ersetzt nicht: RS %d statt %d" % [caster.armour_value(), armour + 3])
	Settings.rules.armatrutz_stacks = true
	await cast_choosing.call(62, null, caster.cell, 1)
	if caster.armour_value() != armour + 4:
		_fail("Armatrutz DSA2 zählt nicht zusammen: RS %d statt %d" % [caster.armour_value(), armour + 4])
	Settings.rules.armatrutz_stacks = stacks
	caster.remove_modifiers(CombatMagicDSA2.ARMATRUTZ)
	caster.add_modifier(&"rs", 2, -1, CombatMagicDSA2.ARMATRUTZ)
	# Duplicatus: Gegner-AT gegen den Helden halbiert (im Nahkampf; hier nur der Zustand)
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[46], caster, caster.cell)
	if not caster.has_status(&"duplicatus"):
		_fail("Duplicatus fehlt")
	# Hexenknoten auf ein freies Nachbarfeld
	var free_field := Vector2i(-1, -1)
	for step in FightFigure.STEPS:
		var field: Vector2i = caster.cell + step
		if free_field.x < 0 and field in screen.battlefield.walkable_fields() and screen._figure_at(field) == null:
			free_field = field
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[48], null, free_field)
	if free_field.x < 0 or free_field in screen.battlefield.walkable_fields():
		_fail("Hexenknoten sperrt das Feld nicht (%s)" % free_field)
	await _save("fight_witch_knot.png")
	# Dunkelheit: AT −4 für alle
	var enemy: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return e.statuses.is_empty())[0]
	var attack := enemy.attack_value()
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[80], null, caster.cell)
	if enemy.attack_value() != maxi(0, attack - 4):
		_fail("Dunkelheit: AT %d → %d" % [attack, enemy.attack_value()])
	# Gardianum (10 AE, Schild 10 + Stufe) fängt einen Fulminictus eines Gegners ab
	await cast_choosing.call(3, null, caster.cell, 10)
	var shield := caster.gardianum
	if shield != 10 + caster.level():
		_fail("Gardianum-Schild %d statt %d" % [shield, 10 + caster.level()])
	enemy.astral_energy = 50
	life = caster.hero.life
	GameState.rules.dice.forced.assign([1, 1, 1, 1, 1, 1])
	await magic.cast(enemy, magic.spells[52], caster, caster.cell)
	if caster.gardianum >= shield or caster.hero.life != life:
		_fail("Gardianum: Schild %d → %d, LE %d → %d" % [shield, caster.gardianum, life, caster.hero.life])
	# A97 (Z-23): Magischer Raub gegen einen zauberkundigen Gegner, Hexenknoten auf einen Gegner, Beute beim Lesen
	var extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	if not magic.usable_in_fight(magic.spells[CombatMagicDSA2.MAGIC_ROBBERY]):
		_fail("Magischer Raub ist im Kampf nicht wirkbar")
	enemy.astral_energy = 30
	caster.hero.astral_energy = 10
	GameState.rules.dice.forced.assign([1, 1, 1, 6, 6, 6])
	await magic.cast(caster, magic.spells[CombatMagicDSA2.MAGIC_ROBBERY], enemy, enemy.cell)
	if enemy.astral_energy != 12 or caster.hero.astral_energy < 10 + 18 - 6:
		_fail("Magischer Raub: Gegner-AE %d (12), Helden-AE %d (≥ 22)" % [enemy.astral_energy, caster.hero.astral_energy])
	if magic.check_target(caster, magic.spells[CombatMagicDSA2.MAGIC_ROBBERY], caster, caster.cell) == 0:
		_fail("Magischer Raub: der eigene Held ist kein Ziel")
	caster.hero.astral_energy = 20
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[48], enemy, enemy.cell)
	if not enemy.has_status(CombatMagicDSA2.KNOTTED) or enemy.takes_phases():
		_fail("Hexenknoten auf einem Gegner: hält ihn nicht fest")
	enemy.tick_round()
	enemy.tick_round()
	if enemy.has_status(CombatMagicDSA2.KNOTTED):
		_fail("Hexenknoten: nach der nächsten Runde nicht vorbei")
	if magic.loot_text().is_empty():
		_fail("Eigenschaften: kein Beutetext")
	Settings.rules.no_extra_probes = extra
	# A99 (Z-03): Hagelschlag – nur Hexen; jeder auf 3 × 3 Feldern um das Zielfeld 1W6+4
	var hail: Spell = magic.spells[Hailstorm.NUMBER]
	if hail.school != Hailstorm.SCHOOL or hail.target != Spell.Target.FIELD:
		_fail("Hagelschlag: Spruch 71 nicht ersetzt")
	var hero_class := caster.hero.hero_class
	var lives := {}
	for slot in screen._hero_slots():
		lives[slot] = slot.hero.life
	caster.hero.spells[hail.spell_name] = 10
	caster.hero.hero_class = Hero.HeroClass.MAGE
	if hail in magic.castable(caster):
		_fail("Hagelschlag: auch ohne Hexe wirkbar")
	caster.hero.hero_class = Hero.HeroClass.WITCH
	if not hail in magic.castable(caster):
		_fail("Hagelschlag: eine Hexe kann ihn nicht sprechen")
	enemy.life = 50
	caster.hero.astral_energy = 20
	GameState.rules.dice.forced.assign([1, 1, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3])
	await magic.cast(caster, hail, null, enemy.cell)
	if enemy.life != 50 - 3 - Hailstorm.DAMAGE_BONUS or caster.hero.astral_energy != 20 - Hailstorm.COST:
		_fail("Hagelschlag: Gegner-LE %d (43), AE %d (12)" % [enemy.life, caster.hero.astral_energy])
	caster.hero.hero_class = hero_class
	for slot: FightHeroSlot in lives:
		slot.hero.life = lives[slot]
	# A98 (Z-12): Exposami – Runde der Helden nur für Fernkampf und Zauber, Anzeige der Gegnerwellen
	World.timers.start_timer(ExposamiSense.TIMER, 1000)
	if not screen.ambush_round_allowed():
		_fail("Exposami: keine Runde der Helden")
	var round_before := screen.round_number
	var phases := {}
	for figure: FightFigure in screen.battlefield.get_node("%Heroes").get_children() \
			+ screen.battlefield.get_node("%Enemies").get_children():
		phases[figure] = figure.phases
	screen._start_round(FightScreen.AMBUSH_ROUND)
	if screen._enemies_on_board().any(func(e: FightEnemy) -> bool: return e.phases > 0) \
			or not screen._heroes_side:
		_fail("Exposami-Runde: Gegner handeln")
	screen.bp_left = 10
	screen._show_menu()
	if not screen._move_option.disabled or not (screen.get_node("%ActionMenu/Margin/Lines/Items") as PopupOption).disabled:
		_fail("Exposami-Runde: Bewegen bzw. Gegenstände nicht gesperrt")
	screen.round_number = round_before
	for figure: FightFigure in phases:
		figure.phases = phases[figure]
	screen._show_menu()
	var later := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e != enemy)
	if not later.is_empty():
		(later[0] as FightEnemy).appear_round = 2
		screen.update_wave_info()
		if screen.pending_waves() != 1 or screen._wave_info == null or not screen._wave_info.visible:
			_fail("Exposami: Gegnerwelle nicht angezeigt")
		(later[0] as FightEnemy).appear_round = 0
	World.timers.start_timer(ExposamiSense.TIMER, 0)
	screen.update_wave_info()
	if screen._wave_info != null and screen._wave_info.visible:
		_fail("Exposami: Wellenanzeige bleibt ohne Zauber")
	GameState.rules.dice.forced.clear()
	caster.hero.spells = known
	# Dunkelheit ist ein Zeitzustand des Zaubernden (R19): wieder entfernen
	for effect in caster.hero.timed_effects.duplicate():
		if effect.kind == TimedEffect.Kind.DARKNESS:
			caster.hero.timed_effects.erase(effect)
	caster.hero.spell_states.erase(TimedEffect.Kind.DARKNESS)
	if PartyLight.level(GameState.active().members) == PartyLight.DARKNESS:
		_fail("Dunkelheit nicht wieder entfernt")


## Beschwörungen (Elementare, Heptagon, Skelettarius) und Monstersprüche (Böser Blick mit und ohne
## Kristallkugel, Blitz). Bild fight_summons.png
func _check_summons_and_monster_spells(screen: FightScreen) -> void:
	var caster := screen.active_slot
	var magic: CombatMagicDSA2 = screen.magic
	caster.hero.max_astral = 300
	caster.hero.astral_energy = 300
	var known := caster.hero.spells.duplicate()
	for number in [21, 23, 24]:
		caster.hero.spells[magic.spells[number].spell_name] = 30
	var free_fields := screen.battlefield.walkable_fields().filter(func(f: Vector2i) -> bool:
		return screen._figure_at(f) == null)
	var allies_before := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return e.has_status(&"ally")).size()

	# Elementare: verbündeter Feuergeist
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[24], null, free_fields[0])
	# Heptagon: beide Proben gelingen → verbündeter Zant
	GameState.rules.dice.forced.assign([1, 1, 1, 1, 1, 1])
	await magic.cast(caster, magic.spells[21], null, free_fields[5])
	var allies := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e.has_status(&"ally"))
	if allies.size() != allies_before + 2:
		_fail("Beschwörungen: %d statt %d Verbündete" % [allies.size(), allies_before + 2])
	# A118/A119: Große Verwirrung –4 (DSA2: –2), Skelettarius 7 AE (DSA2: 15)
	var puzzled: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return not e.has_status(&"ally") and not magic._immune(e))[0]
	for original: bool in [false, true]:
		Settings.rules.confusion_minus_two = original
		Settings.rules.skelettarius_fifteen_ae = original
		puzzled.remove_modifiers(StatusVisuals.CONFUSION)   # der neue Zauber löst den alten ab (A115)
		var before := Vector2i(puzzled.modifier(&"at"), puzzled.modifier(&"pa"))
		magic._great_confusion({"target": puzzled})
		var change := Vector2i(puzzled.modifier(&"at"), puzzled.modifier(&"pa")) - before
		if change != (Vector2i(-2, -2) if original else Vector2i(-4, -4)):
			_fail("Große Verwirrung: AT/PA %s" % change)
		if magic.spells[23].cost() != (15 if original else 7):
			_fail("Skelettarius: %d AE" % magic.spells[23].cost())
	Settings.rules.confusion_minus_two = false
	Settings.rules.skelettarius_fifteen_ae = false
	# Skelettarius auf eine Leiche: Zombie
	var victim: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return not e.has_status(&"ally"))[0]
	victim.take_damage(victim.life)
	await get_tree().create_timer(1.0).timeout
	if magic.check_target(caster, magic.spells[23], screen._figure_at(victim.cell), victim.cell) != 0:
		_fail("Skelettarius: Leiche ist kein gültiges Ziel")
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(caster, magic.spells[23], screen._figure_at(victim.cell), victim.cell)
	var zombies := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return e.enemy.monster_id == CombatMagicDSA2.ZOMBIE and e.has_status(&"ally"))
	if zombies.is_empty():
		_fail("Skelettarius: kein Zombie")
	# Heptagon misslungen, W6 = 6 („Erzdämon“): mit A31 aus erscheint ein feindlicher Erzdämon, mit A31 an nicht
	var archdemon_setting := Settings.rules.archdemon_no_creature
	for no_creature in [true, false]:
		Settings.rules.archdemon_no_creature = no_creature
		var before := screen._enemies_on_board().size()
		GameState.rules.dice.forced.assign([20, 20, 20, 6])
		await magic.cast(caster, magic.spells[21], null, free_fields[6])
		var demons := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
			return e.display_name() == I18n.t(Archdemon.NAME))
		if no_creature and screen._enemies_on_board().size() != before:
			_fail("A31 an: Erzdämon darf nicht erscheinen")
		if not no_creature and (demons.size() != 1 or demons[0].has_status(&"ally") or demons[0].max_life != 100
				or demons[0].occupied_fields().size() != 4):
			_fail("A31 aus: kein feindlicher Erzdämon mit 100 LE auf 2 x 2 Feldern")
	Settings.rules.archdemon_no_creature = archdemon_setting
	await _save("fight_summons.png")

	# Monster-Böser-Blick auf einen Helden: verhext, nicht mehr steuerbar; mit Kristallkugel geschützt
	var foe: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return not e.has_status(&"ally") and not e.has_status(&"bewitched"))[0]
	foe.astral_energy = 100
	var hero_slot: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.is_controllable() and slot != caster)[0]
	hero_slot.hero.backpack["InventorySlot_15"] = Database.item(CombatMagicDSA2.CRYSTAL_BALL)
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(foe, magic.monster_spells[3], hero_slot, hero_slot.cell)
	if hero_slot.has_status(&"bewitched"):
		_fail("Kristallkugel schützt nicht vor Böser Blick")
	hero_slot.hero.backpack.erase("InventorySlot_15")
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(foe, magic.monster_spells[3], hero_slot, hero_slot.cell)
	if not hero_slot.has_status(&"bewitched") or hero_slot.is_controllable():
		_fail("Monster-Böser-Blick: Held nicht verhext")
	hero_slot.remove_status(&"bewitched")
	# Monster-Blitz (mit Probe): geblendet
	GameState.rules.dice.forced.assign([1, 1, 1])
	await magic.cast(foe, magic.monster_spells[7], hero_slot, hero_slot.cell)
	if not hero_slot.has_status(&"blinded"):
		_fail("Monster-Blitz blendet nicht")
	hero_slot.remove_status(&"blinded")
	# Spiegelamulett (F58, Forum B-06): angelegt wirft es den Monster-Ignifaxius auf den Zaubernden zurück
	var neck := "07_NeckSlot"
	var worn := hero_slot.hero.item_at(neck)
	hero_slot.hero.set_slot(neck, Database.item(CombatMagicDSA2.MIRROR_AMULET))
	foe.life = 999
	foe.max_life = 999
	var hero_life := hero_slot.hero.life
	GameState.rules.dice.forced.assign([1, 1, 1, 6, 6, 6, 6, 6, 6])
	await magic.cast(foe, magic.monster_spells[10], hero_slot, hero_slot.cell)
	if hero_slot.hero.life != hero_life or foe.life >= 999:
		_fail("Spiegelamulett: Ignifaxius nicht zurückgeworfen (Held LE %d → %d, Gegner %d)"
			% [hero_life, hero_slot.hero.life, foe.life])
	hero_slot.hero.set_slot(neck, worn)
	GameState.rules.dice.forced.clear()
	caster.hero.spells = known


## Kosten und Ablehnung wie im Original (F157–F163): immune Ziele, Böser Blick, Steigern, Duplicatus, Feuerbann, Verwandlung
## beenden, Radau, Beschwörungen, Balsam, Armatrutz und Monstersprüche. Direkt an den Wirkungen, ohne Würfelfenster
func _check_spell_costs(screen: FightScreen) -> void:
	var caster := screen.active_slot
	var magic: CombatMagicDSA2 = screen.magic
	var hero := caster.hero
	var forced: Array = GameState.rules.dice.forced
	var foe := screen.spawn_enemy(46, Vector2i(14, 12), false)
	foe.level()   # Magier
	hero.max_astral = 300
	var context := func(number: int, target: FightFigure, monster := false) -> Dictionary:
		return {"caster": foe if monster else caster, "spell": magic.monster_spells[number] if monster else magic.spells[number],
			"target": target, "field": target.cell if target != null else caster.cell, "auto": false}
	var expect := func(name: String, result: int, wanted: int, failed_cost := 0) -> void:
		if result != wanted or magic.context_failed_cost != failed_cost:
			_fail("%s: %d (%d AE) statt %d (%d AE)" % [name, result, magic.context_failed_cost, wanted, failed_cost])
		magic.context_failed_cost = 0
		forced.clear()

	# F157: Skelette lassen den Spruch misslingen, Tiere lehnt er ab, magische Wesen beim Horriphobus
	var skeleton := screen.spawn_enemy(SKELETON, Vector2i(14, 10), false)
	if magic._is_skeleton(skeleton):
		for number: int in [6, 7, 8, 10, 12, 16, 17]:
			expect.call("Skelett, Spruch %d" % number, await magic._handlers[number].call(context.call(number, skeleton)), magic.FAILED)
	else:
		_fail("Gegner %d gilt nicht als Skelett" % SKELETON)
	var kind: bool = foe.enemy.is_animal
	foe.enemy = foe.enemy.duplicate()
	foe.enemy.is_animal = true
	for number: int in [7, 9]:
		expect.call("Tier, Spruch %d" % number, magic._handlers[number].call(context.call(number, foe)), magic.ABORTED)
	foe.enemy.is_animal = kind

	# F158: der Böse Blick legt die Attacken auf 2 fest, auch beim zweiten Mal
	foe.enemy.attacks_per_round = 1
	var known := hero.spells.duplicate()
	hero.spells[magic.spells[8].spell_name] = 30
	hero.astral_energy = 100
	for again in 2:
		forced.assign([1, 1, 1])
		expect.call("Böser Blick", await magic._evil_eye(context.call(8, foe)), magic.SUCCESS)
		if foe.round_phases() != 2:
			_fail("Böser Blick: %d Attacken" % foe.round_phases())
	foe.statuses.clear()
	foe.modifiers.clear()

	# F159, F160: steigern stapelt nicht; Duplicatus zweimal, Feuerbann einmal
	var other: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool: return slot != caster)[0]
	other.hero.attribute_mods.erase("GE")
	for again in 2:
		expect.call("GE steigern", magic._raise(context.call(66, other), "GE"), magic.SUCCESS)
	if other.modifier(&"GE") != 2:
		_fail("GE steigern stapelt: +%d" % other.modifier(&"GE"))
	other.modifiers.clear()
	other.statuses.clear()
	for wanted: int in [magic.SUCCESS, magic.SUCCESS, magic.ABORTED]:
		expect.call("Duplicatus", magic._duplicatus(context.call(46, other)), wanted)
	other.statuses.clear()
	caster.remove_status(&"fire_ward")
	for wanted: int in [magic.SUCCESS, magic.ABORTED]:
		expect.call("Feuerbann", magic._fire_ward(context.call(64, caster)), wanted)
	caster.remove_status(&"fire_ward")

	# F161: Verwandlung beenden – W10·5 AE; reichen sie nicht, sind alle fort und der Held bleibt Stein
	other.add_status(&"petrified")
	hero.astral_energy = 20
	forced.assign([5])
	expect.call("Verwandlung beenden mit 20 AE", magic._end_transformation(context.call(5, other)), magic.FAILED, 20)
	if not other.has_status(&"petrified"):
		_fail("Verwandlung beenden wirkt trotz zu weniger AE")
	forced.assign([4])
	expect.call("Verwandlung beenden", magic._end_transformation(context.call(5, other)), 20)
	expect.call("nichts zu beenden", magic._end_transformation(context.call(5, other)), magic.ABORTED)

	# F162: Radau ohne Besen, Beschwörung mit zu wenig AE, Balsam und Armatrutz mit wenigen AE
	var broom := {}
	for slot: String in hero.backpack.keys():
		if hero.backpack[slot] != null and hero.backpack[slot].item_index == CombatMagicDSA2.WITCH_BROOM:
			broom[slot] = hero.backpack[slot]
			hero.backpack.erase(slot)
	expect.call("Radau ohne Besen", await magic._racket(context.call(55, foe)), magic.FAILED)
	hero.backpack.merge(broom)
	hero.astral_energy = 12
	for number: int in [18, 21, 24]:
		expect.call("Spruch %d mit 12 AE" % number, await magic._handlers[number].call(context.call(number, null)), magic.FAILED, 13)
	hero.spells[magic.spells[33].spell_name] = 30
	hero.spells[magic.spells[62].spell_name] = 30
	hero.astral_energy = 4
	hero.life = hero.max_life - 10
	forced.assign([1, 1, 1])
	await _cast_amount(screen, caster, magic.spells[33], caster, caster.cell, 1)
	if hero.life != hero.max_life - 6 or hero.astral_energy != 0:
		_fail("Balsam mit 4 AE: LE −%d, %d AE" % [hero.max_life - hero.life, hero.astral_energy])
	caster.remove_modifiers(CombatMagicDSA2.ARMATRUTZ)
	hero.astral_energy = 5
	forced.assign([1, 1, 1])
	await _cast_amount(screen, caster, magic.spells[62], null, caster.cell, 3)
	if caster.modifier(&"rs") < 3 or hero.astral_energy != 0:
		_fail("Armatrutz 3 mit 5 AE: RS +%d, %d AE" % [caster.modifier(&"rs"), hero.astral_energy])
	caster.remove_modifiers(CombatMagicDSA2.ARMATRUTZ)

	# F163: Monstersprüche – zwei Halbierungen vor der Deckelung, Eisenrost ohne Waffe, Verwandlung beenden, Balsam
	foe.astral_energy = 10
	hero.life = hero.max_life
	caster.gardianum = 0
	caster.add_status(&"fire_ward")
	forced.assign([])
	var fire: Dictionary = context.call(10, caster, true)
	for i in maxi(1, foe.level()):
		forced.append(6)
	var cost: int = await magic._monster_ignifaxius(fire)
	var full := 6 * maxi(1, foe.level())
	if cost != clampi(full >> (2 if magic._has_item(caster, CombatMagicDSA2.PROTECTION_RINGS) else 1), 1, 10):
		_fail("Monster-Ignifaxius gegen Feuerbann: %d von %d" % [cost, full])
	magic.context_failed_cost = 0
	forced.clear()
	caster.remove_status(&"fire_ward")
	var weapon: Variant = other.hero.body.get(FightHeroSlot.RIGHT_HAND)
	other.hero.body.erase(FightHeroSlot.RIGHT_HAND)
	expect.call("Monster-Eisenrost ohne Waffe", magic._iron_rust(context.call(8, other, true)), 2)
	if weapon != null:
		other.hero.body[FightHeroSlot.RIGHT_HAND] = weapon
	expect.call("Monster: nichts zu beenden", magic._monster_end_transformation(context.call(1, skeleton, true)), 2)
	skeleton.add_status(&"petrified")
	forced.assign([3])
	expect.call("Monster: zu wenig AE", magic._monster_end_transformation(context.call(1, skeleton, true)), 10)
	forced.assign([2])
	expect.call("Monster: Verwandlung beenden", magic._monster_end_transformation(context.call(1, skeleton, true)), 10)
	if skeleton.has_status(&"petrified"):
		_fail("Monster: Verwandlung nicht beendet")
	expect.call("Monster-Balsam auf Unverletzte", magic._monster_balsam(context.call(6, skeleton, true)), magic.ABORTED)
	skeleton.life = skeleton.max_life - 8
	expect.call("Monster-Balsam", magic._monster_balsam(context.call(6, skeleton, true)), 7)
	if skeleton.life != skeleton.max_life - 1:
		_fail("Monster-Balsam heilt nicht 7 LE")
	hero.spells = known
	hero.astral_energy = 300


## Regelvarianten (RuleOptions, ABWEICHUNGEN_DSA2.md): Voreinstellungen, AT-Grundwert (A3),
## Wurfdolch (A5), zwei Einsen bei 3W20 (A4). Stellt die Schalter danach wieder her.
## A97 (S-06): Kriegskunst gelungen – Gegner AT −1, die Helden zuerst, zwei Helden tauschen ihre Plätze, dann beginnt der Kampf
func _check_tactics(screen: FightScreen) -> void:
	await get_tree().process_frame
	var enemies := screen.battlefield.get_node("%Enemies").get_children()
	if screen.mode != FightScreen.Mode.DEPLOY:
		_fail("Kriegskunst: der Kampf wartet nicht auf die Aufstellung")
		return
	if not enemies.all(func(node: Node) -> bool: return (node as FightFigure).modifier(&"at") == FightDeployment.ENEMY_ATTACK) \
			or screen.battlefield.initiative != FightScene.Initiative.HEROES:
		_fail("Kriegskunst: AT −1 und Helden zuerst erwartet")
	var slots := screen._hero_slots()
	var cells := [slots[0].cell, slots[1].cell]
	await _save("fight_tactics.png")
	screen.deployment.click(cells[0])
	await _save("fight_tactics_picked.png")
	screen.deployment.click(cells[1])
	if [slots[1].cell, slots[0].cell] != cells:
		_fail("Kriegskunst: Plätze nicht getauscht")
	# Versetzen: ein erlaubtes freies Feld wird genommen, eines außerhalb der Reichweite nicht (Talentwert 15: 5 Felder)
	var deployment := screen.deployment
	var taken := slots.map(func(slot: FightHeroSlot) -> Vector2i: return slot.cell)
	var allowed_fields := deployment._zone.keys().filter(func(field: Vector2i) -> bool: return not field in taken)
	var outside := screen.battlefield.walkable_fields().filter(func(field: Vector2i) -> bool: return not deployment._zone.has(field))
	if deployment.reach() != 5 or allowed_fields.is_empty() or outside.is_empty():
		_fail("Kriegskunst: Reichweite %d, %d freie Felder, %d außerhalb" % [deployment.reach(), allowed_fields.size(), outside.size()])
	else:
		deployment.click(slots[0].cell)
		deployment.click(outside[0])
		if slots[0].cell != cells[1]:
			_fail("Kriegskunst: Held außerhalb der Reichweite aufgestellt")
		deployment.click(slots[0].cell)
		deployment.click(allowed_fields[-1])
		if slots[0].cell != allowed_fields[-1]:
			_fail("Kriegskunst: Held nicht auf das freie Feld gestellt")
	screen.deployment._start.pressed.emit()
	for i in 3:
		await get_tree().process_frame
	if screen.mode != FightScreen.Mode.MENU or screen.active_slot == null or not screen.get_node("%ActionMenu/Margin/Lines/Move").visible:
		_fail("Kriegskunst: nach der Aufstellung ist ein Held am Zug (Modus %d)" % screen.mode)
	await _save("fight_tactics_started.png")
	print("ok     Kriegskunst: Aufstellung, Plätze getauscht, Kampf beginnt")


## A97 (T-07): `fight_param` 3 – die Helden beginnen, die Gegner haben in der ersten Runde AT −2
func _check_caught_out(screen: FightScreen) -> void:
	var enemies := screen.battlefield.get_node("%Enemies").get_children()
	if screen.initiative_override != FightScene.Initiative.HEROES or enemies.is_empty() \
			or not enemies.all(func(node: Node) -> bool: return (node as FightFigure).modifier(&"at") == FightScreen.CAUGHT_OUT_ATTACK):
		_fail("fight_param 3: Helden zuerst und AT −2 für alle Gegner erwartet (%d, %s)" % [screen.initiative_override, enemies.map(func(node: Node) -> int: return (node as FightFigure).modifier(&"at"))])
	for node in enemies:
		(node as FightFigure).tick_round()
	if not enemies.all(func(node: Node) -> bool: return (node as FightFigure).modifier(&"at") == 0):
		_fail("fight_param 3: AT −2 gilt nur in der ersten Runde")
	print("ok     fight_param 3: Helden zuerst, Gegner in Runde 1 AT −2")


func _check_rule_options(screen: FightScreen) -> void:
	if RuleOptions.dsa2().preset() != RuleOptions.Preset.DSA2 \
				or RuleOptions.rulebook().preset() != RuleOptions.Preset.RULEBOOK:
		_fail("Regelvarianten: Voreinstellungen falsch erkannt")
	var saved := Settings.rules
	Settings.rules = RuleOptions.rulebook()
	var slot := screen.active_slot
	var hero := slot.hero
	var rulebook_attack := hero.attack(Hero.WeaponType.SWORDS)
	Settings.rules.attack_base_from_parry_formula = true
	var dsa2_attack := hero.attack(Hero.WeaponType.SWORDS)
	if dsa2_attack - rulebook_attack != hero.parry_base - hero.attack_base:
		_fail("A3: AT %d (DSA2) statt %d" % [dsa2_attack, rulebook_attack + hero.parry_base - hero.attack_base])

	var right_hand: Item = hero.body.get(FightHeroSlot.RIGHT_HAND)
	hero.body[FightHeroSlot.RIGHT_HAND] = Database.item(CombatDSA2.THROWING_DAGGER)
	Settings.rules.throwing_dagger_plus_nine = true
	var dsa2_bonus := slot.range_bonus(4)
	Settings.rules.throwing_dagger_plus_nine = false
	if dsa2_bonus != 9 or slot.range_bonus(4) != -99 or slot.range_bonus(0) != 1:
		_fail("A5: Wurfdolch-Zuschlag %d / %d / %d" % [dsa2_bonus, slot.range_bonus(4), slot.range_bonus(0)])
	hero.body[FightHeroSlot.RIGHT_HAND] = right_hand

	# Zwei Einsen und eine 20 bei einer unschaffbaren Probe (Zuschlag 99)
	var context := {caster = slot, spell = screen.magic.spells[13], target = null}
	for dsa2 in [true, false]:
		Settings.rules.no_double_one_success = dsa2
		GameState.rules.dice.forced.assign([1, 1, 20])
		if await (screen.magic as CombatMagicDSA2).probe(context, 99) == dsa2:
			_fail("A4: zwei Einsen %s" % ("gelingen bei DSA2" if dsa2 else "misslingen nach Regelwerk"))
	GameState.rules.dice.forced.clear()
	Settings.rules = saved


## Gegner-KI (KAMPF.md 13): ein Nahkämpfer läuft heran und schlägt zu, ein Schütze schießt, ein
## Magier zaubert, ein Fliehender verlässt das Brett, ein verhexter Held greift die eigene Gruppe
## an; zuletzt die Zugfolge mit handelnden Gegnern bis zum nächsten Helden.
## Bilder fight_ai_melee.png, fight_ai_turns.png
func _check_ai(screen: FightScreen) -> void:
	var ai := screen.ai
	var enemies := screen._enemies_on_board()
	var warrior: FightEnemy = enemies[0]
	warrior.bp = 40
	# Anzeige während eines Gegnerzugs: MONPICS-Bild, Name, LE/AE des Gegners, kein Menü
	screen._menu.hide()
	screen._show_actor(warrior)
	await _save("fight_enemy_actor.png")
	await ai.take_turn(warrior)
	if ai._melee_target_field(warrior).x < 0 or warrior.bp > 40 - FightScreen.ATTACK_BP:
		_fail("KI: Nahkämpfer steht bei %s mit %d BP, kein Angriff" % [warrior.cell, warrior.bp])
	await _save("fight_ai_melee.png")

	var robber := screen.spawn_enemy(68, Vector2i(12, 12), false)
	robber.bp = 8
	var visible := ai._find_target(robber, _opponents(ai, robber), 0)
	var start := robber.cell
	await ai.take_turn(robber)
	if visible != null and robber.missiles_left == robber.enemy.missiles:
		_fail("KI: Schütze schießt nicht auf %s" % visible.display_name())
	elif visible == null and robber.cell == start:
		_fail("KI: Schütze ohne Ziel läuft nicht zum Schussfeld")

	var mage := screen.spawn_enemy(46, Vector2i(14, 12), false)
	mage.astral_energy = 100
	visible = ai._find_target(mage, _opponents(ai, mage), 0)
	# Die Spruchwahl ist zufällig (Ziel erst nach der Wahl geprüft): bis zu fünf Züge
	for attempt in 5:
		mage.bp = 8
		GameState.rules.dice.forced.assign([1, 1, 1])
		await ai.take_turn(mage)
		GameState.rules.dice.forced.clear()
		if mage.astral_energy != 100:
			break
	if visible != null and mage.astral_energy == 100:
		_fail("KI: Magier zaubert nicht")

	var coward: FightEnemy = enemies[1]
	coward.add_status(&"fleeing")
	coward.bp = 80
	await ai.take_turn(coward)
	if not coward.fled or coward.visible:
		_fail("KI: Fliehender hat das Brett nicht verlassen (%s)" % coward.cell)

	var traitor: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.is_capable())[0]
	traitor.add_status(&"bewitched")
	traitor.bp = 20
	await ai.take_turn(traitor)
	if traitor.bp == 20:
		_fail("KI: verhexter Held handelt nicht")
	traitor.remove_status(&"bewitched")

	# Zugfolge: Gegner handeln, bis wieder ein Held des Spielers am Zug ist (höchstens 90 s)
	for enemy in screen._enemies_on_board():
		if enemy != warrior and enemy != robber:
			enemy.take_damage(enemy.life)
	screen.enemies_act = true
	var round_before := screen.round_number
	screen.end_turn()
	var waited := 0.0
	while screen.mode != FightScreen.Mode.MENU and screen.mode != FightScreen.Mode.FINISHED and waited < 90.0:
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	if screen.mode != FightScreen.Mode.MENU and screen.mode != FightScreen.Mode.FINISHED:
		_fail("KI: Zugfolge kommt nicht zum nächsten Helden zurück (Runde %d)" % screen.round_number)
	print("KI: Zugfolge von Runde %d bis Runde %d, %.1f s" % [round_before, screen.round_number, waited])
	await _save("fight_ai_turns.png")
	screen.enemies_act = false


func _opponents(ai: FightAI, figure: FightFigure) -> Array[FightFigure]:
	return ai._candidates(figure, FightAI._opponent_filter(figure))


## Helden-KI (KAMPF.md 13.3): Computerkampf eines Nahkämpfers, Fernkampf mit Pfeilen,
## Waffenwechsel ohne Pfeile, Zauber eines Magiers (Fulminictus aus der Ferne, Horriphobus mit
## Hinlaufen), Gegner-Berührungszauber mit Hinlaufen (Paralü), NPC 8 flieht.
## Bild fight_ai_heroes.png
func _check_ai_heroes(screen: FightScreen) -> void:
	var ai := screen.ai
	var slots := screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool: return slot.is_capable())
	var fighter: FightHeroSlot = slots[0]
	fighter.auto_fight = true
	if fighter.is_controllable():
		_fail("KI: Held im Computerkampf ist noch steuerbar")
	fighter.bp = 30
	await ai.take_turn(fighter)
	if ai._melee_target_hero(fighter) == null or fighter.bp > 30 - FightScreen.ATTACK_BP:
		_fail("KI: Held im Computerkampf greift nicht an (%s, %d BP)" % [fighter.cell, fighter.bp])
	fighter.auto_fight = false

	var archer: FightHeroSlot = slots[1]
	var right: Item = archer.hero.body.get(FightHeroSlot.RIGHT_HAND)
	archer.hero.body[FightHeroSlot.RIGHT_HAND] = load("res://assets/nlt/items/009 - Kurzbogen.tres")
	archer.hero.body[FightHeroSlot.LEFT_HAND] = load("res://assets/nlt/items/010 - Pfeil.tres")
	archer.hero.body_counts[FightHeroSlot.LEFT_HAND] = 3
	archer.bp = 8
	var visible := ai._find_target(archer, _opponents(ai, archer), 0)
	print("KI: Bogenschütze %s sieht %s" % [archer.cell, visible.display_name() if visible else "niemanden"])
	await ai.take_turn(archer)
	if visible != null and archer.hero.body_counts.get(FightHeroSlot.LEFT_HAND, 1) == 3 \
			and archer.hero.body.has(FightHeroSlot.LEFT_HAND):
		_fail("KI: Held mit Bogen schießt nicht")
	# Ohne Pfeile: Waffenwechsel auf das Schwert im Rucksack
	archer.hero.body.erase(FightHeroSlot.LEFT_HAND)
	archer.hero.body_counts.erase(FightHeroSlot.LEFT_HAND)
	archer.hero.backpack["InventorySlot_15"] = Database.item(1)
	archer.bp = 8
	await ai.take_turn(archer)
	var weapon: Item = archer.hero.body.get(FightHeroSlot.RIGHT_HAND)
	if weapon == null or weapon.item_index != 1:
		_fail("KI: kein Waffenwechsel ohne Pfeile (rechte Hand: %s)" % weapon)
	archer.hero.body[FightHeroSlot.RIGHT_HAND] = right
	archer.hero.backpack.erase("InventorySlot_15")

	var mage: FightHeroSlot = slots.filter(func(slot: FightHeroSlot) -> bool:
		return slot.hero.is_spellcaster())[0]
	mage.hero.max_astral = 200
	mage.hero.astral_energy = 200
	var known := mage.hero.spells.duplicate()
	mage.hero.spells[screen.magic.spells[52].spell_name] = 20
	mage.hero.spells[screen.magic.spells[12].spell_name] = 20
	mage.bp = 12
	GameState.rules.dice.forced.assign([1, 1, 1])
	var cast := await ai._choose_and_cast(mage, [screen.magic.spells[52]], ai._hero_filter, ai._hero_valid)
	if not cast or mage.hero.astral_energy == 200:
		_fail("KI: Magier spricht keinen Fulminictus")
	# Horriphobus (Berührung) auf einen entfernten Gegner: erst hinlaufen, dann zaubern
	mage.bp = 30
	var start := mage.cell
	GameState.rules.dice.forced.assign([1, 1, 1])
	cast = await ai._choose_and_cast(mage, [screen.magic.spells[12]], ai._hero_filter, ai._hero_valid)
	GameState.rules.dice.forced.clear()
	if not cast or mage.cell == start:
		_fail("KI: Horriphobus ohne Hinlaufen (gezaubert %s, Feld %s)" % [cast, mage.cell])
	mage.hero.spells = known
	await _save("fight_ai_heroes.png")

	# Gegner-Paralü (Berührung): der Magier läuft zum Helden und zaubert
	var enemy_mage := screen.spawn_enemy(46, Vector2i(14, 12), false)
	enemy_mage.astral_energy = 100
	enemy_mage.bp = 40
	start = enemy_mage.cell
	GameState.rules.dice.forced.assign([1, 1, 1])
	cast = await ai._choose_and_cast(enemy_mage, [screen.magic.monster_spells[14]], ai._monster_filter,
			ai._monster_valid)
	GameState.rules.dice.forced.clear()
	if not cast or enemy_mage.cell == start or enemy_mage.astral_energy == 100:
		_fail("KI: Gegner-Paralü ohne Hinlaufen (gezaubert %s, Feld %s)" % [cast, enemy_mage.cell])

	# NPC 8 flieht immer
	var npc: FightHeroSlot = slots[-1]
	npc.hero.npc_id = 8
	npc.bp = 60
	await ai.take_turn(npc)
	if not npc.fled:
		_fail("KI: NPC 8 flieht nicht")
	npc.hero.npc_id = 0


## „Kampf berechnen“ (KAMPF.md 9.4): Menüeintrag 65, der Kampf läuft im Zeitraffer unter FI_CALC zu Ende, danach
## normales Tempo und keine Überlagerung mehr
func _check_calculate(screen: FightScreen) -> void:
	screen.enemies_act = true
	# Abbruch: jede Taste beendet das Berechnen sofort, die Helden kommen zurück in die Hand des Spielers
	var ended: Array = []
	var on_end := func(value: int) -> void: ended.append(value)
	screen.finished.connect(on_end)
	# Über das Menü: „Kampf berechnen“ fragt, was die Helden dürfen; der Schalter „Zaubern“ gilt für alle (PT43)
	var original_ai := Settings.rules.original_ai
	Settings.rules.original_ai = false
	var menu_run := func() -> void: await screen._start_auto_fight()
	menu_run.call()
	await get_tree().process_frame
	for child in screen.get_children():
		if child is PopupList and child.visible:
			child.chosen.emit(2)
	await get_tree().process_frame
	var asked := false
	for child in screen.get_children():
		if child is PopupToggles and not child.is_queued_for_deletion():
			var magic := (child as PopupToggles).toggle_of("magic")
			asked = magic != null
			await _save("fight_permissions.png")
			if magic != null:
				magic.button_pressed = false
			(child as PopupToggles).answered.emit(true)
	Settings.rules.original_ai = original_ai
	await get_tree().process_frame
	var casters := screen._hero_slots().any(func(slot: FightHeroSlot) -> bool: return slot.hero.is_spellcaster())
	if asked != casters or not screen.calculating \
			or screen._hero_slots().any(func(slot: FightHeroSlot) -> bool: return slot.auto_magic):
		_fail("Kampf berechnen: Zauberfrage fehlt oder Nein wirkt nicht (gefragt %s, Magiekundige %s)" % [asked, casters])
	if screen._calc_bars.size() != screen._hero_slots().size():
		_fail("Kampf berechnen: Leiste mit %d statt %d Helden" % [screen._calc_bars.size(), screen._hero_slots().size()])
	await _save("fight_computed.png")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space)
	await get_tree().process_frame
	await get_tree().process_frame
	if screen.calculating or screen._calc_layer != null or Engine.time_scale != 1.0:
		_fail("Kampf berechnen: Taste bricht nicht ab")
	var waited := get_tree().create_timer(60.0, true, false, true)
	while not screen._menu.visible and waited.time_left > 0.0 and ended.is_empty():
		await get_tree().process_frame
	screen.finished.disconnect(on_end)
	if not ended.is_empty():
		print("Kampf berechnen: Kampf endete vor der nächsten Heldenphase, Abbruch nicht prüfbar")
		return
	if not screen._menu.visible \
			or screen._hero_slots().any(func(slot: FightHeroSlot) -> bool: return slot.auto_fight):
		_fail("Kampf berechnen: nach dem Abbruch kein Menü bzw. Helden noch im Computerkampf")
	await _save("fight_computed_aborted.png")
	var released := space.duplicate() as InputEventKey
	released.pressed = false
	Input.parse_input_event(released)
	var started := Time.get_ticks_msec()
	screen.start_calculation()
	await get_tree().process_frame
	if not screen.calculating or screen._calc_layer == null or Engine.time_scale <= 1.0:
		_fail("Kampf berechnen: kein Zeitraffer/keine Überlagerung")
	var result: Array = []
	screen.finished.connect(func(value: int) -> void: result.append(value), CONNECT_ONE_SHOT)
	var timeout := get_tree().create_timer(90.0, true, false, true)
	# Nach einem Sieg wartet das Beutefenster auf den Spieler: Der Kampf ist trotzdem zu Ende
	while result.is_empty() and screen.mode != FightScreen.Mode.FINISHED and timeout.time_left > 0.0:
		await get_tree().process_frame
	print("Kampf berechnen: Ergebnis %s nach %.1f s (Runde %d)" % [result, (Time.get_ticks_msec() - started) / 1000.0,
			screen.round_number])
	if result.is_empty() and screen.mode != FightScreen.Mode.FINISHED:
		_fail("Kampf berechnen: kein Ende nach 90 s")
	# Schlussbild FI_DEAD1/2 auf demselben Hintergrund, im normalen Tempo
	if screen._calc_end == null or screen._calc_end._frames.is_empty() or Engine.time_scale != 1.0:
		_fail("Kampf berechnen: kein Schlussbild")
	await get_tree().create_timer(1.5).timeout
	await _save("fight_computed_end.png")
	var end_wait := get_tree().create_timer(10.0, true, false, true)
	while screen.calculating and end_wait.time_left > 0.0:
		await get_tree().process_frame
	if screen.calculating or Engine.time_scale != 1.0 or screen._calc_layer != null:
		_fail("Kampf berechnen: Zeitraffer/Überlagerung bleibt nach dem Ende")


## Kampfarten 3–5 (KAMPF.md 9.1): Phasen des ersten Gegners, verängstigte Gegner, Zweikampf
func _check_ai_kinds(screen: FightScreen) -> void:
	var first := screen._first_enemy()
	var other: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e != first)[0]
	screen.fight_kind = FightScene.Kind.FIRST_ENEMY_IDLE
	screen._start_round(screen.round_number + 1)
	if first.phases != 0 or other.phases == 0:
		_fail("Kampfart 3: erster Gegner %d, anderer %d Phasen" % [first.phases, other.phases])
	screen.fight_kind = FightScene.Kind.DUEL
	screen._start_round(screen.round_number + 1)
	if first.phases == 0 or other.phases != 0:
		_fail("Kampfart 5: erster Gegner %d, anderer %d Phasen" % [first.phases, other.phases])
	var hero := screen.duel_hero()
	var targets := _opponents(screen.ai, first)
	if targets.size() != 1 or targets[0] != hero:
		_fail("Kampfart 5: Gegner darf %d Ziele angreifen statt nur %s" % [targets.size(), hero.name])
	if not screen.get_node("%ActionMenu/Margin/Lines/AutoFight").disabled:
		screen._show_menu()
	if not screen.get_node("%ActionMenu/Margin/Lines/AutoFight").disabled:
		_fail("Kampfart 5: Computerkampf nicht gesperrt")
	screen._check_duel_target(other)
	if screen.fight_kind != FightScene.Kind.NORMAL:
		_fail("Kampfart 5: Angriff auf einen anderen Gegner beendet den Zweikampf nicht")
	screen.fight_kind = FightScene.Kind.NORMAL
	screen._start_round(screen.round_number + 1)
	# Kampfart 2 (Markthalle): fällt ein Gegner, fliehen die übrigen
	screen.fight_kind = FightScene.Kind.ONE_FALLS_ALL_FLEE
	var victim := screen._enemies_on_board()[0]
	var rest: Array = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool: return e != victim)
	var life_before := victim.life
	victim.life = 0
	screen._check_end()
	if rest.is_empty() or not rest.all(func(e: FightEnemy) -> bool: return e.has_status(&"fleeing")):
		_fail("Kampfart 2: nach dem Fall eines Gegners fliehen nicht alle übrigen")
	victim.life = life_before
	for e: FightEnemy in rest:
		e.remove_status(&"fleeing")
	screen._all_flee = false
	# Kampfart 6 (Tempel des Namenlosen): Bannbaladin auf ein Skelett beendet den Kampf
	screen.fight_kind = FightScene.Kind.SKELETON_PEACE
	var skeleton := screen.spawn_enemy(93, Vector2i(14, 12), false)
	if not skeleton.is_skeleton():
		_fail("Kampfart 6: Monster 93 ist kein Skelett")
	await (screen.magic as CombatMagicDSA2)._bannbaladin({"target": skeleton})
	if not screen.skeleton_peace:
		_fail("Kampfart 6: Bannbaladin auf das Skelett beendet den Kampf nicht")
	screen.skeleton_peace = false
	skeleton.life = 0
	skeleton.hide()
	screen.fight_kind = FightScene.Kind.NORMAL


## Verbesserte KI (RuleOptions.original_ai = false): Sprüche auf die eigene Seite, ungültige Ziele
## vorher aussortiert, Schütze weicht zurück
func _check_ai_improved(screen: FightScreen) -> void:
	var ai := screen.ai
	var healer := screen.spawn_enemy(46, Vector2i(14, 12), false)
	var balsam: Spell = screen.magic.monster_spells[6]
	var saved_ai := Settings.rules.original_ai
	Settings.rules.original_ai = true
	if ai._monster_filter(healer, balsam) >= 0:
		_fail("KI original: Balsam auf die eigene Seite ist brauchbar")
	Settings.rules.original_ai = false
	if ai._monster_filter(healer, balsam) != FightAI.Filter.ENEMIES:
		_fail("Verbesserte KI: Balsam nicht auf die eigene Seite")
	var wounded: FightEnemy = screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return e != healer)[0]
	wounded.life = 1
	healer.astral_energy = 100
	healer.bp = 40
	GameState.rules.dice.forced.assign([1, 1, 1])
	var cast := await ai._choose_and_cast(healer, [balsam], ai._monster_filter, ai._monster_valid)
	GameState.rules.dice.forced.clear()
	if not cast or wounded.life <= 1:
		_fail("Verbesserte KI: Balsam heilt den Verwundeten nicht (LE %d)" % wounded.life)

	# Schütze mit einem Helden daneben weicht zurück und schießt
	var robber := screen.spawn_enemy(68, Vector2i(12, 12), false)
	var hero: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.is_capable())[0]
	for step in FightFigure.STEPS:
		var field: Vector2i = hero.cell + step
		if field in screen.battlefield.walkable_fields() and screen._figure_at(field) == null:
			robber.cell = field
			break
	robber.bp = 8
	await ai.take_turn(robber)
	if robber.missiles_left == robber.enemy.missiles:
		_fail("Verbesserte KI: Schütze weicht nicht zurück und schießt nicht (Feld %s)" % robber.cell)
	Settings.rules.original_ai = saved_ai


## Ecliptifactus (ABWEICHUNGEN_DSA2.md A7). DSA2: Zähler sinkt je Phase, Meldung SPELLS 88 lässt
## sich füllen. Regelwerk: Konzentration, Schatten erhebt sich (schwarz, LE des Helden), kämpft,
## fällt (Held verliert die AE); gestörte Konzentration. Bild fight_shadow.png
func _check_eclipse(screen: FightScreen) -> void:
	var magic: CombatMagicDSA2 = screen.magic
	var mage: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.hero.is_spellcaster() and slot.is_capable())[0]
	var spell: Spell = magic.spells[50]
	mage.hero.spells[spell.spell_name] = 20

	# DSA2: n + 1, sinkt zu Beginn jeder Phase
	mage.eclipse_left = 2
	mage.add_status(&"ecliptifactus")
	await screen._hero_phase(mage)
	if not mage.has_status(&"ecliptifactus") or mage.eclipse_left != 1:
		_fail("Ecliptifactus DSA2: Zähler %d nach einer Phase" % mage.eclipse_left)
	await screen._hero_phase(mage)
	if mage.has_status(&"ecliptifactus"):
		_fail("Ecliptifactus DSA2: Wirkung endet nicht")
	var text := NltTexts.text("SPELLS", CombatMagicDSA2.SPELLS_ECLIPTIFACTUS) % [Character.genitive("Yazinda"), "sie", 3]
	print("Ecliptifactus DSA2: ", text)

	# Regelwerk: 3 Runden für 11 AE
	Settings.rules.ecliptifactus_double_damage = false
	mage.hero.max_astral = 100
	mage.hero.astral_energy = 100
	GameState.rules.dice.forced.assign([1, 1, 1])
	await _cast_amount(screen, mage, spell, mage, mage.cell, 3)
	if not mage.has_status(&"concentrating") or mage.hero.astral_energy != 89:
		_fail("Ecliptifactus Regelwerk: keine Konzentration (AE %d)" % mage.hero.astral_energy)
	mage.take_damage(1)
	var life := mage.hero.life
	GameState.rules.dice.forced.assign([1, 1, 1])
	await screen._hero_phase(mage)
	GameState.rules.dice.forced.clear()
	var shadow := mage.shadow
	if shadow == null or shadow.life != life or shadow.self_modulate != Color.BLACK \
			or mage.hero.astral_energy != 89 or shadow.shadow_rounds != 3:
		_fail("Ecliptifactus Regelwerk: kein Schatten (LE %s statt %d, AE %d)" % [
				shadow.life if shadow else -1, life, mage.hero.astral_energy])
		return
	await _save("fight_shadow.png")
	shadow.bp = 30
	await screen.ai.take_turn(shadow)
	if shadow.bp > 30 - FightScreen.ATTACK_BP:
		_fail("Ecliptifactus Regelwerk: Schatten kämpft nicht (%s, %d BP)" % [shadow.cell, shadow.bp])
	await shadow.take_damage(shadow.life)
	if mage.hero.astral_energy != 0 or mage.hero.max_astral != 98 or mage.hero.days_without_shadow != 49 \
			or shadow.visible:
		_fail("Ecliptifactus Regelwerk: gefallener Schatten ohne Folgen (AE %d/%d, %d Tage)" % [
				mage.hero.astral_energy, mage.hero.max_astral, mage.hero.days_without_shadow])

	# Die bezahlten Runden sind um: der Schatten vergeht ohne Strafe
	mage.hero.max_astral = 100
	mage.hero.astral_energy = 50
	mage.shadow_rounds = 2
	shadow = screen.raise_shadow(mage)
	screen._count_shadows()
	if mage.shadow != shadow or shadow.fled:
		_fail("Ecliptifactus Regelwerk: Schatten vergeht zu früh")
	screen._count_shadows()
	if mage.shadow != null or shadow.visible or mage.hero.astral_energy != 50 or mage.hero.max_astral != 100:
		_fail("Ecliptifactus Regelwerk: Schatten bleibt nach den bezahlten Runden oder kostet AE")

	# Gestörte Konzentration: Selbstbeherrschung misslingt, die halben AE (11 / 2 = 5) sind verloren
	mage.hero.days_without_shadow = 0
	mage.hero.max_astral = 100
	mage.hero.astral_energy = 100
	GameState.rules.dice.forced.assign([1, 1, 1])
	await _cast_amount(screen, mage, spell, mage, mage.cell, 3)
	mage.take_damage(1)
	GameState.rules.dice.forced.assign([20, 20, 20])
	await screen._hero_phase(mage)
	GameState.rules.dice.forced.clear()
	if mage.shadow != null or mage.hero.astral_energy != 95:
		_fail("Ecliptifactus Regelwerk: Störung ohne Folgen (AE %d)" % mage.hero.astral_energy)
	Settings.rules.ecliptifactus_double_damage = true


## Menüpunkte aus G11.4 (KAMPF.md 9): Waffe wechseln, Sichern (DSA2 und korrigiert), Alte Optionen
## (Abwarten → Sichern, Nahkampf wiederholen, totes Ziel), Attackeart, Werte prüfen.
## Bild fight_values.png
func _check_menu(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var hero := slot.hero
	# Waffe wechseln: Schwert aus dem Rucksack in die rechte Hand, 2 BP
	var right: Item = hero.body.get(FightHeroSlot.RIGHT_HAND)
	hero.backpack["InventorySlot_15"] = Database.item(1)
	screen.bp_left = 8
	var choices := slot.weapon_choices()
	var sword_index := choices.find("InventorySlot_15")
	screen._switch_weapon()
	await _answer_popup(screen, sword_index)
	var weapon: Item = hero.body.get(FightHeroSlot.RIGHT_HAND)
	if weapon == null or weapon.item_index != 1 or screen.bp_left != 6:
		_fail("Waffe wechseln: rechte Hand %s, %d BP" % [weapon, screen.bp_left])
	hero.body[FightHeroSlot.RIGHT_HAND] = right
	hero.backpack.erase("InventorySlot_15")

	# Attackeart Aggressiv: AT +2, PA −2
	var at := slot.attack_value()
	var pa := slot.parry_value()
	hero.attack_style = Hero.AttackStyle.AGGRESSIVE
	slot.apply_attack_style()
	if slot.attack_value() != at + 2 or slot.parry_value() != maxi(0, pa - 2):
		_fail("Attackeart: AT %d→%d, PA %d→%d" % [at, slot.attack_value(), pa, slot.parry_value()])
	hero.attack_style = Hero.AttackStyle.NORMAL
	slot.apply_attack_style()

	# Werte prüfen
	var text := screen._values_text(slot)
	if not hero.character_name in text:
		_fail("Werte prüfen: Text ohne Namen")
	screen._hero_options()
	await _answer_popup(screen, 0)
	await get_tree().process_frame
	await _save("fight_values.png")
	await _answer_popup(screen, -1)

	# Sichern: DSA2 → Abwarten; korrigiert → Sichern
	screen._start_turn(slot)
	screen._guard()
	if slot.last_action != FightHeroSlot.Action.WAIT:
		_fail("Sichern DSA2: Handlung %d statt Abwarten" % slot.last_action)
	Settings.rules.guard_without_effect = false
	screen._start_turn(slot)
	screen._guard()
	if slot.last_action != FightHeroSlot.Action.GUARD:
		_fail("Sichern korrigiert: Handlung %d statt Sichern" % slot.last_action)
	Settings.rules.guard_without_effect = true
	# Alte Optionen nach Abwarten: echtes Sichern
	slot.last_action = FightHeroSlot.Action.WAIT
	screen._start_turn(slot)
	screen._old_options()
	if slot.last_action != FightHeroSlot.Action.GUARD:
		_fail("Alte Optionen nach Abwarten: Handlung %d statt Sichern" % slot.last_action)

	# Alte Optionen nach Nahkampf: noch einmal auf dasselbe Ziel; totes Ziel → Abwarten
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	for step in FightFigure.STEPS:
		var field: Vector2i = enemy.cell + step
		if field in screen.battlefield.walkable_fields() and screen._figure_at(field) == null:
			slot.cell = field
			break
	slot.last_action = FightHeroSlot.Action.MELEE
	slot.last_target = enemy
	slot.bp = 8
	# Ein anderer Held behält eine Phase, sonst beendet der Angriff die Runde und die neue setzt die BP zurück (so nach
	# vorigen Gruppen wie ai_heroes, die alle Phasen verbraucht haben)
	for other in screen._hero_slots():
		if other != slot and other.is_capable():
			other.phases = maxi(other.phases, 1)
			break
	screen._start_turn(slot)
	await screen._old_options()
	if slot.bp != 8 - FightScreen.ATTACK_BP:
		_fail("Alte Optionen: Nahkampf nicht wiederholt (%d BP)" % slot.bp)
	enemy.take_damage(enemy.life)
	await get_tree().create_timer(1.0).timeout
	slot.last_action = FightHeroSlot.Action.MELEE
	screen._start_turn(slot)
	await screen._old_options()
	if slot.last_action != FightHeroSlot.Action.WAIT or screen.mode != FightScreen.Mode.MENU:
		_fail("Alte Optionen: totes Ziel nicht erkannt")


## Gegenstände im Kampf (KAMPF_UI.md 9b): Inventar ohne Heldenwahl, in die linke Hand nehmen mit
## Rückfrage (Nein ändert nichts, Ja kostet 2 BP und schließt), Tausch braucht 5 BP, Wegwerfen im
## Inventar kostet nichts, „Ggst. wegwerfen“ aus dem Menü 1 BP. Bilder fight_inventory*.png
func _check_items(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var hero := slot.hero
	var sword: Item = Database.item(1)
	hero.backpack["InventorySlot_15"] = sword
	hero.body.erase(FightHeroSlot.LEFT_HAND)
	screen.bp_left = 8
	screen._change_items()
	await get_tree().process_frame
	var inventory := screen._inventory
	if not inventory.visible or not inventory.in_fight or inventory._arrow_left.visible:
		_fail("Inventar im Kampf: nicht offen oder mit Heldenwahl")
	var from := {"kind": "backpack", "slot": "InventorySlot_15"}
	var to := {"kind": "body", "slot": FightHeroSlot.LEFT_HAND}
	# Nein: nichts ändert sich
	inventory._carry_pick_up(from)
	inventory._carry_place(to)
	await get_tree().process_frame
	await _save("fight_inventory_question.png")
	await _answer_question(Ui, false)
	if hero.body.has(FightHeroSlot.LEFT_HAND) or not inventory.visible:
		_fail("Inventar im Kampf: Nein hat etwas verändert")
	# Ja: in die linke Hand, 2 BP, Inventar zu
	inventory._carry_pick_up(from)
	inventory._carry_place(to)
	await _answer_question(Ui, true)
	await get_tree().process_frame
	if hero.body.get(FightHeroSlot.LEFT_HAND) != sword or inventory.visible or screen.bp_left != 6:
		_fail("Inventar im Kampf: Ja (linke Hand %s, offen %s, %d BP)" % [
				hero.body.get(FightHeroSlot.LEFT_HAND), inventory.visible, screen.bp_left])
	# Tausch mit zu wenig BP: Hinweis, nichts ändert sich
	hero.backpack["InventorySlot_15"] = Database.item(14)
	screen.bp_left = 4
	screen._change_items()
	await get_tree().process_frame
	inventory._carry_pick_up(from)
	inventory._carry_place(to)
	await get_tree().process_frame
	await _save("fight_inventory_hint.png")
	await _answer_popup_in(Ui, -1)
	if hero.body.get(FightHeroSlot.LEFT_HAND) != sword:
		_fail("Inventar im Kampf: Tausch trotz zu wenig BP")
	# Wegwerfen im Inventar kostet 1 BP, das Inventar bleibt offen
	await inventory._discard(to)
	if hero.body.has(FightHeroSlot.LEFT_HAND) or inventory.fight_bp != 3 or not inventory.visible:
		_fail("Inventar im Kampf: Wegwerfen (%d BP)" % inventory.fight_bp)
	inventory.close()
	await get_tree().process_frame
	# Ablegen vom Körper in den Rucksack: 3 BP
	hero.body[FightHeroSlot.LEFT_HAND] = sword
	hero.backpack.erase("InventorySlot_14")
	screen.bp_left = 8
	screen._change_items()
	await get_tree().process_frame
	inventory._carry_pick_up(to)
	inventory._carry_place({"kind": "backpack", "slot": "InventorySlot_14"})
	await _answer_question(Ui, true)
	await get_tree().process_frame
	if hero.backpack.get("InventorySlot_14") != sword or screen.bp_left != 5:
		_fail("Inventar im Kampf: Ablegen in den Rucksack (%d BP)" % screen.bp_left)


## Popup-Fenster: Zaubermenü (Felder, dann Sprüche mit ZfW/AE), Gegenstände, Attackeart und Werte
## prüfen (Tjalf mit Wurfdolch) wachsen mit dem Inhalt und bleiben im Bildschirm; Werte prüfen
## schließt per Rechtsklick und per Esc. Bilder fight_popup_*.png
## Aufbau nach dem Umbau vom 12.12.2026 (KAMPF_UI.md 1): Würfelblöcke der Gegner links, der Helden rechts, mit Name
## und Handlung auf dem Brett; Kampfprotokoll; Zielportrait links vor dem Menü ohne Überlappung; Meldung im
## Popup-Fenster über dem Kampfbild; ein Klick auf die Würfel kürzt Wurf und Wartezeit ab.
func _check_hud(screen: FightScreen) -> void:
	var hero := screen.active_slot
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	var first: DiceWindow = screen.get_node("%FirstDice")
	var second: DiceWindow = screen.get_node("%SecondDice")
	first.open(FightScreen.TEXT_ATTACK, false, enemy.display_name())
	second.open(FightScreen.TEXT_PARRY, true, hero.display_name())
	await get_tree().process_frame
	await get_tree().process_frame
	var first_block: Control = screen.get_node("%FirstBlock")
	var second_block: Control = screen.get_node("%SecondBlock")
	if first_block.get_parent() != screen.get_node("%LeftSlot") or second_block.get_parent() != screen.get_node("%RightSlot"):
		_fail("Würfelblöcke: Gegner links, Helden rechts erwartet")
	if not first_block.visible or not second_block.visible:
		_fail("Würfelblöcke: beide sichtbar erwartet")
	if (first_block.get_node("Plank/Lines/Who") as Label).text != enemy.display_name() \
			or (first_block.get_node("Plank/Lines/What") as Label).text != FightScreen.TEXT_ATTACK:
		_fail("Brett: Name und Handlung erwartet")
	for block: Control in [first_block, second_block]:
		if not _inside_screen(block):
			_fail("Würfelblock ragt aus dem Bildschirm")
	await _save("fight_hud_blocks.png")
	# Klick auf die Würfel: der Wurf (sonst 5 s) endet sofort
	first.roll_duration_ms = 5000
	var start := Time.get_ticks_msec()
	var clicker := func() -> void:
		await get_tree().create_timer(0.2).timeout
		_click_at(first.get_global_rect().get_center())
	clicker.call()
	await first.roll(20, [7])
	var took := Time.get_ticks_msec() - start
	first.roll_duration_ms = 700
	if took > 1500:
		_fail("Klick auf die Würfel kürzt den Wurf nicht ab (%d ms)" % took)
	start = Time.get_ticks_msec()
	clicker = func() -> void:
		await get_tree().create_timer(0.2).timeout
		_click_at(second.get_global_rect().get_center())
	clicker.call()
	await screen._hold(5000)
	if Time.get_ticks_msec() - start > 1500:
		_fail("Klick auf die Würfel kürzt die Wartezeit nicht ab")
	screen._close_windows()
	await get_tree().process_frame
	await get_tree().process_frame
	if first_block.visible or second_block.visible:
		_fail("Würfelblöcke bleiben nach dem Schließen stehen")
	# Protokoll
	screen.log_line("Prüfzeile")
	if screen.log_lines.is_empty() or screen.log_lines[-1] != "Prüfzeile":
		_fail("Kampfprotokoll: Zeile fehlt")
	# Zielportrait links vor dem Menü
	screen._start_turn(hero)
	screen._show_target_figure(enemy)
	await get_tree().process_frame
	await get_tree().process_frame
	var target: Control = screen.get_node("%TargetPanel")
	var menu: Control = screen.get_node("%ActionMenu")
	if not target.visible or target.get_global_rect().end.x >= menu.get_global_rect().position.x:
		_fail("Zielportrait überlappt das Menü oder fehlt (%s / %s)" % [target.get_global_rect(), menu.get_global_rect()])
	await _save("fight_hud_target.png")
	# Meldung im Popup-Fenster über dem Kampfbild
	screen._notice("Eine längere Meldung, die im Popup-Fenster umbrechen muss, weil sie breiter ist als erlaubt.")
	await get_tree().process_frame
	await get_tree().process_frame
	var notice: Control = screen.get_node("%Notice")
	if not notice.visible or not screen.get_node("%BoardArea").get_global_rect().encloses(notice.get_global_rect()):
		_fail("Meldung nicht im Fenster über dem Kampfbild")
	await _save("fight_hud_notice.png")
	# Im Spiel bleibt sie stehen, bis man sie anklickt; mehrere kommen nacheinander
	screen.notices_wait = true
	screen._notice("Erste Meldung")
	screen._notice("Zweite Meldung")
	await get_tree().create_timer(screen.notice_ms / 1000.0 + 0.8).timeout
	if not notice.visible or notice.modulate.a < 1.0:
		_fail("Meldung verschwindet ohne Klick")
	_click_at(notice.get_global_rect().get_center())
	await get_tree().process_frame
	if not notice.visible or not "Zweite" in str(screen.get_node("%Notice").get_child(0).text):
		_fail("nach dem Klick kommt die zweite Meldung nicht")
	_click_at(notice.get_global_rect().get_center())
	await get_tree().process_frame
	if notice.visible or screen._notice_open:
		_fail("Klick schließt die Meldung nicht")
	screen.notices_wait = false
	screen._show_menu()


## Linksklick an eine Bildschirmstelle (wie die Maus)
func _click_at(point: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		click.global_position = point
		get_viewport().push_input(click, true)


func _check_popups(screen: FightScreen) -> void:
	var mage: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.hero.is_spellcaster())[0]
	mage.hero.astral_energy = mage.hero.max_astral
	screen._start_turn(mage)
	screen._start_spell()
	var list := await _wait_for_popup(screen)
	await _save("fight_popup_schools.png")
	var kampf := -1
	for i in list.get_node("%Entries").get_child_count():
		if (list.get_node("%Entries").get_child(i) as PopupOption).text == "Kampf":
			kampf = i
	await _answer_popup(screen, kampf)
	var spells := await _wait_for_popup(screen)
	await _save("fight_popup_spells.png")
	# Über einem Spruch erscheint nach kurzer Zeit sein Tooltip (Zeile 0 ist die Kopfzeile). Godot
	# verwaltet das Tooltip-Fenster intern; geprüft wird es am Bild.
	await _hover(spells.get_node("%Entries").get_child(1))
	await _save("fight_popup_tooltip.png")
	if spells == null or not _inside_screen(spells):
		_fail("Zaubermenü: Spruchliste fehlt oder ragt aus dem Bildschirm")
	# Rechtsklick: zurück zu den Feldern, noch einmal: zurück ins Menü
	await _answer_popup(screen, -1)
	await _answer_popup(screen, -1)

	screen._start_turn(mage)
	screen._items_menu()
	await _wait_for_popup(screen)
	await _save("fight_popup_items.png")
	await _answer_popup(screen, -1)

	screen._hero_options()
	await _answer_popup(screen, 1)
	var style := await _wait_for_popup(screen)
	await _save("fight_popup_attack_style.png")
	# Einträge ohne Tooltip-Text zeigen keinen Tooltip (Bild)
	await _hover(style.get_node("%Entries").get_child(0))
	await _save("fight_popup_no_tooltip.png")
	if style == null or not _inside_screen(style):
		_fail("Attackeart: Fenster ragt aus dem Bildschirm")
	await _answer_popup(screen, -1)

	# Scrollbalken des Originals (POPUP.NVF): eine absichtlich niedrige Liste
	var long_list: PopupList = FightScreen.POPUP_LIST.instantiate()
	long_list.max_height = 100
	screen.add_child(long_list)
	long_list.position = Vector2(400, 40)
	var many := range(15).map(func(i: int) -> Dictionary: return {"text": "Eintrag %d" % (i + 1)})
	long_list.choose("Scrollbalken", many)
	await _wait_for_popup(screen)
	await _save("fight_popup_scroll.png")
	await _answer_popup(screen, -1)
	long_list.queue_free()

	# Werte prüfen mit Wurfdolch; schließen per Rechtsklick bzw. Esc
	var tjalf: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.hero.character_name.to_lower().begins_with("tjalf"))[0]
	tjalf.hero.body[FightHeroSlot.RIGHT_HAND] = Database.item(CombatDSA2.THROWING_DAGGER)
	var text := screen._values_text(tjalf)
	if "Bloße Hand" in text:
		_fail("Werte prüfen: Wurfdolch als Bloße Hand angezeigt")
	screen._start_turn(tjalf)
	for close_event in [_right_click(), _escape()]:
		screen._hero_options()
		await _answer_popup(screen, 0)
		await _wait_for_popup(screen)
		await _save("fight_popup_values.png")
		Input.parse_input_event(close_event)
		await get_tree().process_frame
		await get_tree().process_frame
		if _open_popup(screen) != null or screen.mode != FightScreen.Mode.MENU:
			_fail("Werte prüfen schließt nicht mit %s" % close_event)
			return


## Maus über `control` stellen und die Tooltip-Verzögerung abwarten
func _hover(control: Control) -> void:
	var motion := InputEventMouseMotion.new()
	# Ereignisse kommen in Fensterkoordinaten an; das Raster ist hochskaliert
	motion.position = get_viewport().get_screen_transform() * control.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await get_tree().create_timer(1.2).timeout


## Sichtbare Auswahlliste des Kampfbildschirms (oder null)
func _open_popup(screen: FightScreen) -> PopupList:
	for child in screen.get_children():
		if child is PopupList and child.visible and not child.is_queued_for_deletion():
			return child
	return null


func _inside_screen(control: Control) -> bool:
	return Rect2(Vector2.ZERO, Vector2(640, 360)).encloses(control.get_rect())


func _right_click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	return event


func _escape() -> InputEventAction:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	return event


## Gegenstand benutzen (KAMPF.md 15.3, ItemRules.use): Heiltrank, Waffengift mit Treffer, Hylailer Feuer
## auf einen Gegner, nicht benutzbarer Gegenstand, Zaubertrank außerhalb des Kampfs.
## Bild fight_use_throw.png
func _check_use(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var hero := slot.hero
	# Heiltrank: +10 LE, verbraucht, 3 BP, Phase vorbei
	hero.life = hero.max_life - 15
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(145)
	hero.body_counts.erase(FightHeroSlot.LEFT_HAND)
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if hero.life != hero.max_life - 5 or hero.body.has(FightHeroSlot.LEFT_HAND) \
			or slot.bp != 5 or screen.active_slot == slot:
		_fail("Heiltrank: LE %d/%d, %d BP" % [hero.life, hero.max_life, slot.bp])

	# Waffengift (Shurinknolle) auf das Schwert: „Was soll ich damit tun?“ → Benutzen; eine einzelne
	# Waffe bekommt 5 Dosen, die Glasflasche bleibt in der Hand; dann ein Treffer mit Zusatzschaden
	hero.body[FightHeroSlot.RIGHT_HAND] = Database.item(1)
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(55)
	slot.bp = 8
	screen._start_turn(slot)
	screen._use_item()
	await _answer_popup_in(Ui, 1)
	while screen.mode == FightScreen.Mode.BUSY:
		await get_tree().process_frame
	var sword := hero.body.get(FightHeroSlot.RIGHT_HAND) as Weapon
	var bottle := hero.body.get(FightHeroSlot.LEFT_HAND) as Item
	if sword == null or sword.poison_type != 1 or sword.poison_doses != 5 \
			or bottle == null or bottle.item_index != ConsumeDSA2.GLASS_BOTTLE:
		_fail("Waffengift: Typ %s, Dosen %s" % [sword.poison_type if sword else -1, sword.poison_doses if sword else -1])
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	enemy.life = 200
	var extra := screen._weapon_poison(slot, enemy, 5)
	if extra < 1 or extra > 6 or sword.poison_doses != 4:
		_fail("Waffengift beim Treffer: +%d, %d Dosen übrig" % [extra, sword.poison_doses])
	# A83 (Forum B-49): Araxgift lähmt; modern zusätzlich W6 Schaden, DSA2 kein Schaden
	var saved_arax := Settings.rules.arax_paralysis_only
	sword.poison_type = 2
	sword.poison_doses = 5
	Settings.rules.arax_paralysis_only = false
	extra = screen._weapon_poison(slot, enemy, 5)
	if extra < 1 or extra > 6 or sword.poison_doses != 4:
		_fail("A83 modern: Araxgift +%d, %d Dosen" % [extra, sword.poison_doses])
	Settings.rules.arax_paralysis_only = true
	extra = screen._weapon_poison(slot, enemy, 5)
	if extra != 0 or sword.poison_doses != 3:
		_fail("A83 DSA2: Araxgift ohne Schaden, +%d" % extra)
	Settings.rules.arax_paralysis_only = saved_arax
	sword.poison_type = 0
	sword.poison_doses = 0

	# Hylailer Feuer: Ziel mit Sichtlinie, W(10..25) Schaden ohne RS
	var target: FightEnemy = null
	for candidate in screen._enemies_on_board():
		if target == null and screen.battlefield.line_of_sight(slot.cell, candidate.cell):
			target = candidate
	if target == null:
		_fail("Hylailer Feuer: kein Ziel mit Sichtlinie")
		return
	target.life = 200
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(239)
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if screen.mode != FightScreen.Mode.ITEM_TARGET:
		_fail("Hylailer Feuer: kein Zielmodus")
	screen._show_target(target.cell)
	await _save("fight_use_throw.png")
	await screen._click_item_target(target.cell)
	if target.life > 190 or target.life < 175 or hero.body.has(FightHeroSlot.LEFT_HAND):
		_fail("Hylailer Feuer: LE des Ziels %d" % target.life)

	# Netz (KAMPF.md 15.3): außerhalb der Kampfart 3 kein Ziel; in Kampfart 3 auf ein Ziel, FIGHT 87 mit drei Antworten
	target.life = 200
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(FightScreen.NET)
	hero.body_counts[FightHeroSlot.LEFT_HAND] = 1
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if screen.mode == FightScreen.Mode.ITEM_TARGET:
		_fail("Netz außerhalb der Kampfart 3: Zielmodus")
		screen._show_menu()
	var kind := screen.fight_kind
	screen.fight_kind = FightScene.Kind.FIRST_ENEMY_IDLE
	var old_dialogs := Ui.dialogs
	for answer in 3:
		var net_dialogs := NetDialogs.new()
		net_dialogs.answer = answer
		Ui.dialogs = net_dialogs
		target.fled = false
		target.show()
		screen.skeleton_peace = false
		hero.body[FightHeroSlot.LEFT_HAND] = Database.item(FightScreen.NET)
		hero.body_counts[FightHeroSlot.LEFT_HAND] = 1
		slot.bp = 8
		screen._start_turn(slot)
		await screen._use_item()
		if screen.mode != FightScreen.Mode.ITEM_TARGET:
			_fail("Netz in Kampfart 3: kein Zielmodus")
			break
		await screen._click_item_target(target.cell)
		var caught := GameState.active_heroes().any(func(h: Hero) -> bool: return h.has_item(FightScreen.SWAMP_RAT))
		var net_back := hero.has_item(FightScreen.NET)
		var problem := ""
		if net_dialogs.title != NltTexts.text("FIGHT", FightScreen.FIGHT_NET_CAUGHT) or net_dialogs.options.size() != 3:
			problem = "Frage %s" % net_dialogs.title.left(30)
		elif hero.body.has(FightHeroSlot.LEFT_HAND):
			problem = "Netz noch in der Hand"
		match answer:
			0:
				if not target.fled or not caught or net_back:
					problem = "mitnehmen: geflohen %s, Rantze %s, Netz %s" % [target.fled, caught, net_back]
			1:
				if not target.fled or not net_back:
					problem = "totschlagen: geflohen %s, Netz %s" % [target.fled, net_back]
			2:
				if target.fled or not net_back or not screen.skeleton_peace:
					problem = "laufenlassen: geflohen %s, Netz %s, Kampfende %s" % [target.fled, net_back,
						screen.skeleton_peace]
		if problem != "":
			_fail("Netz, Antwort %d: %s)" % [answer + 1, problem])
		for h in GameState.active_heroes():
			for key: String in Hero.BACKPACK_SLOTS:
				if h.item_at(key) != null and h.item_at(key).item_index in [FightScreen.NET, FightScreen.SWAMP_RAT]:
					h.set_slot(key, null)
	Ui.dialogs = old_dialogs
	screen.fight_kind = kind
	screen.skeleton_peace = false
	target.fled = false
	target.show()

	# Nicht benutzbar (Schwert in der linken Hand): Meldung, keine BP
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(1)
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if screen.bp_left != 8 or screen.mode != FightScreen.Mode.MENU:
		_fail("Nicht benutzbar: %d BP" % screen.bp_left)
	hero.body.erase(FightHeroSlot.LEFT_HAND)

	# Zaubergegenstände (G2.8): ohne Probe und AE, je eine Anwendung. Ring (silber): Ziel wie ein
	# Wurfgegenstand, Ignifaxius mit (Stufe + 1) + 20 Schaden
	var astral := hero.astral_energy
	target.life = 200
	target.modifiers.clear()
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(251)
	hero.body_counts[FightHeroSlot.LEFT_HAND] = 3
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if screen.mode != FightScreen.Mode.ITEM_TARGET:
		_fail("Ring (silber): kein Zielmodus")
	await screen._click_item_target(target.cell)
	var expected := 200 - (hero.level + 21) * (2 if (screen.magic as CombatMagicDSA2)._is_mummy(target) else 1)
	@warning_ignore("integer_division")
	if target.life != expected or hero.count_at(FightHeroSlot.LEFT_HAND) != 2 or hero.astral_energy != astral \
			or target.modifier(&"at") != -(hero.level + 1) / 2:
		_fail("Ring (silber): LE des Ziels %d statt %d, %d Anwendungen" % [target.life, expected,
				hero.count_at(FightHeroSlot.LEFT_HAND)])
	# Stirnreif: Armatrutz RS +5 für 50 Runden
	var armour := slot.armour_value()
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(171)
	hero.body_counts[FightHeroSlot.LEFT_HAND] = 3
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if slot.armour_value() != armour + 5 or hero.count_at(FightHeroSlot.LEFT_HAND) != 2:
		_fail("Stirnreif: RS %d statt %d" % [slot.armour_value(), armour + 5])
	# Stirnband: die Nachzügler (hier keine mehr: FIGHT 67)
	hero.body[FightHeroSlot.LEFT_HAND] = Database.item(265)
	hero.body_counts[FightHeroSlot.LEFT_HAND] = 10
	slot.bp = 8
	screen._start_turn(slot)
	await screen._use_item()
	if hero.count_at(FightHeroSlot.LEFT_HAND) != 9 or screen.magic.arrivals_text().is_empty():
		_fail("Stirnband: %d Anwendungen" % hero.count_at(FightHeroSlot.LEFT_HAND))
	hero.body.erase(FightHeroSlot.LEFT_HAND)
	hero.body_counts.erase(FightHeroSlot.LEFT_HAND)

	# Zaubertrank außerhalb des Kampfs (Rucksack)
	var mage: Hero = screen._hero_slots().filter(func(s: FightHeroSlot) -> bool:
		return s.hero.is_spellcaster())[0].hero
	mage.astral_energy = mage.max_astral - 20
	mage.backpack["InventorySlot_15"] = Database.item(154)
	var text := GameState.rules.items.consume(mage, "InventorySlot_15")
	print("Zaubertrank: ", text)
	if mage.astral_energy != mage.max_astral - 10 or mage.backpack.has("InventorySlot_15"):
		_fail("Zaubertrank: AE %d/%d" % [mage.astral_energy, mage.max_astral])


## Ja/Nein im offenen Fragefenster unter `parent` beantworten
func _answer_question(parent: Node, yes: bool) -> void:
	await get_tree().process_frame
	for child in parent.get_children():
		if child is PopupQuestion and child.visible:
			child.answered.emit(yes)
			break
	await get_tree().process_frame


func _answer_popup_in(parent: Node, index: int) -> void:
	var list := await _wait_for_popup(parent)
	if list != null:
		list.chosen.emit(index)
	await get_tree().process_frame


## Zauber sprechen und am Schieberegler `amount` wählen
func _cast_amount(screen: FightScreen, caster: FightFigure, spell: Spell, target: FightFigure, field: Vector2i, amount: int) -> void:
	var done := [false]
	var run := func() -> void:
		await screen.magic.cast(caster, spell, target, field)
		done[0] = true
	run.call()
	while not done[0]:
		await get_tree().process_frame
		for child in screen.get_children():
			if child is PopupSplit and child.visible:
				child.answered.emit(amount)


## Wartet (höchstens 2 s), bis unter `parent` eine Auswahlliste auf eine Auswahl wartet
func _wait_for_popup(parent: Node) -> PopupList:
	for i in 120:
		await get_tree().process_frame
		for child in parent.get_children():
			if child is PopupList and child.waiting:
				return child
	return null


## PT58: „Einige nehmen / verteilen“ im Beutemenü öffnet das Inventar mit den Beuteplätzen; Schließen mit Rest fragt,
## Ja lässt die Beute zurück und beendet das Beutemenü
func _check_loot_distribution(screen: FightScreen, heroes: Array[Hero]) -> void:
	var done := [false]
	var run := func() -> void:
		await screen._take_loot([14, 14], 0, heroes)
		done[0] = true
	run.call()
	var list := await _wait_for_popup(screen)
	if list == null:
		_fail("Verteilen: kein Beutemenü")
		return
	list.chosen.emit(2)   # 2 x Dolch, Alles nehmen, Einige nehmen / verteilen
	for i in 30:
		await get_tree().process_frame
	var inventory := screen._inventory
	var opened := inventory != null and inventory.visible and inventory._loot.visible \
		and inventory._loot.entries.size() == 2
	await _save("fight_loot_inventory.png")
	if inventory != null:
		inventory.close()
	var answered := false
	for i in 60:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupQuestion and not child.is_queued_for_deletion() and not answered:
				(child as PopupQuestion).answered.emit(true)
				answered = true
	for i in 60:
		if done[0]:
			break
		await get_tree().process_frame
	print("Beute verteilen: Inventar %s, Rückfrage %s, Ende %s" % [opened, answered, done[0]])
	if not (opened and answered and done[0]):
		_fail("Verteilen: Inventar %s, Rückfrage %s, Ende %s" % [opened, answered, done[0]])


## Antwort in der offenen Auswahlliste geben (−1 = schließen)
func _answer_popup(screen: FightScreen, index: int) -> void:
	var list := await _wait_for_popup(screen)
	if list != null:
		list.chosen.emit(index)
	await get_tree().process_frame


## Ausrüstung (KAMPF.md 15.1, 11.3, 11.5): Kettenhemd anlegen/ablegen (RS/BE), Kraftgürtel am
## Gürtel (KK +5) und in der Hand (nichts), Sonderwaffen gegen ein Skelett, Kukris, Immunität gegen
## nichtmagische Waffen, Kettenhemd und Totenkopfgürtel gegen Untote
func _check_equipment(screen: FightScreen) -> void:
	var slot := screen.active_slot
	var hero := slot.hero
	var rs := hero.armour
	var be := hero.encumbrance
	var mail := Database.item(CombatDSA2.CHAIN_MAIL) as Armour
	var old_torso: Item = hero.body.get(CombatDSA2.TORSO)
	var old_protection := (old_torso as Armour).protection if old_torso is Armour else 0
	hero.set_slot(CombatDSA2.TORSO, mail)
	if hero.armour != rs - old_protection + mail.protection or mail.protection <= 0:
		_fail("Kettenhemd anlegen: RS %d → %d" % [rs, hero.armour])
	# Dauerwirkung wie im Original; modern wirkt der Gürtel erst, wenn man ihn benutzt
	var belt_rule: bool = Settings.rules.power_belt_permanent
	Settings.rules.power_belt_permanent = true
	var kk := hero.attribute("KK")
	var belt := Database.item(183)
	hero.set_slot("14_BellySlot", belt)
	hero.set_slot(FightHeroSlot.LEFT_HAND, belt)
	if hero.attribute("KK") != kk + 5:
		_fail("Kraftgürtel: KK %d → %d" % [kk, hero.attribute("KK")])
	hero.set_slot("14_BellySlot", null)
	hero.set_slot(FightHeroSlot.LEFT_HAND, null)
	if hero.attribute("KK") != kk:
		_fail("Kraftgürtel ablegen: KK %d" % hero.attribute("KK"))
	Settings.rules.power_belt_permanent = belt_rule

	# Ein Gegner als Skelett: Säbel +1, Silberstreitkolben +4, Kukris W(20..99) und danach ein Dolch
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	enemy.enemy = enemy.enemy.duplicate()
	enemy.enemy.figure = enemy.enemy.figure.duplicate()
	enemy.enemy.figure.ace_name = "SKELETT"
	for pair in [[CombatDSA2.SABRE, 1], [CombatDSA2.SILVER_MACE, 4]]:
		var weapon := Database.item(pair[0]) as Weapon
		hero.set_slot(FightHeroSlot.RIGHT_HAND, weapon)
		var plain: int = slot.damage_roll().bonus
		var against: int = slot.damage_roll(enemy).bonus
		if against != plain + pair[1]:
			_fail("%s gegen Skelett: %+d statt %+d" % [weapon.item_name, against - plain, pair[1]])
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(193))
	var kukris := slot.damage_roll(enemy)
	slot.after_weapon_damage(enemy)
	var now: Item = hero.body.get(FightHeroSlot.RIGHT_HAND)
	if kukris.dice != 0 or kukris.bonus < 20 or now == null or now.item_index != 14:
		_fail("Kukris: %s, danach %s" % [kukris, now.item_name if now else "nichts"])

	# Kettenhemd −3, Totenkopfgürtel 0 gegen Untote
	var torso: Item = hero.body.get(CombatDSA2.TORSO)
	if GameState.rules.combat.hero_protection(enemy, slot, 10, false) != 7 or torso.item_index != CombatDSA2.CHAIN_MAIL:
		_fail("Kettenhemd gegen Skelett: %d" % GameState.rules.combat.hero_protection(enemy, slot, 10, false))
	hero.set_slot("InventorySlot_15", Database.item(CombatDSA2.SKULL_BELT))
	if GameState.rules.combat.hero_protection(enemy, slot, 10, false) > maxi(0, enemy.modifier(&"damage")):
		_fail("Totenkopfgürtel gegen Skelett")
	hero.set_slot("InventorySlot_15", null)
	# Boron-Wunder „Schutz vor Untoten“ halbiert zuletzt: (10 − 3) / 2
	World.timers.start_timer(TempleDSA2.UNDEAD_PROTECTION, Clock.ticks(3 * Clock.DAY_SECONDS))
	var boron: int = GameState.rules.combat.hero_protection(enemy, slot, 10, false)
	World.timers.start_timer(TempleDSA2.UNDEAD_PROTECTION, 0)
	if boron != 3 or GameState.rules.combat.hero_protection(enemy, slot, 10, false) != 7:
		_fail("Schutz vor Untoten gegen Skelett: %d statt 3" % boron)

	# Immunität: gewöhnliches Schwert nutzlos, eine magische Waffe nicht
	enemy.enemy.immune_to_mundane_weapons = true
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(1))
	var sword_harmless := slot.harmless_against(enemy)
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(CombatDSA2.DRAGON_SLAYER))
	if not sword_harmless or slot.harmless_against(enemy):
		_fail("Immunität: Schwert %s, Drachentöter %s" % [sword_harmless, slot.harmless_against(enemy)])
	enemy.enemy.immune_to_mundane_weapons = false

	hero.set_slot(CombatDSA2.TORSO, old_torso)
	if hero.armour != rs or hero.encumbrance != be:
		_fail("Rüstung zurück: RS %d/%d, BE %d/%d" % [hero.armour, rs, hero.encumbrance, be])



## Heldenschaden: von über 4 auf unter 5 LE → bewusstlos (liegt), dann LE ≤ 0 → tot (Leiche)
func _check_hero_damage(screen: FightScreen) -> void:
	var slot: FightHeroSlot = screen._hero_slots()[-1]
	slot.hero.life = 8
	await slot.take_damage(5)
	if not slot.hero.unconscious or slot.is_capable() or slot.animation != IsoFigure.animation_for("lying", slot.facing):
		_fail("nicht bewusstlos bei 3 LE (Animation %s)" % slot.animation)
	await _save("fight_hero_unconscious.png")
	await slot.take_damage(10)
	if not slot.hero.dead or slot.is_alive() or slot.animation != &"corpse":
		_fail("nicht tot bei LE ≤ 0 (Animation %s)" % slot.animation)
	if slot in screen.battlefield.figures_on_board():
		_fail("toter Held belegt noch sein Feld")


## Nachzügler: Ein Gegner mit Erscheinungsrunde 1 erscheint mit der nächsten Runde auf einem freien Feld
func _check_late_arrival(screen: FightScreen) -> void:
	var enemy: FightEnemy = screen._enemies_on_board()[0]
	var blocker: FightHeroSlot = screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.is_capable())[0]
	enemy.appear_round = 1
	enemy.hide()
	enemy.cell = blocker.cell
	screen._start_round(screen.round_number + 1)
	if not enemy.visible or enemy.appear_round != 0 or enemy.cell == blocker.cell:
		_fail("Nachzügler nicht erschienen oder auf belegtem Feld (%s)" % enemy.cell)


## Flucht: Weg über den Brettrand, Frage mit Ja beantworten, der Held verlässt das Brett
func _check_flight(screen: FightScreen) -> void:
	var slot := screen.active_slot
	slot.hero.skills["Schwimmen"] = 60   # ein Bach auf dem Weg (A122) hält ihn nicht auf
	var board := screen.battlefield.board_fields()
	# Ereignis mit „keine Flucht“ (can_flee): der Weg endet am Brettrand, keine Frage, der Held bleibt
	screen.can_flee = false
	screen.bp_left = 20
	screen._start_move()
	var blocked_exit := _flight_exit(screen)
	if blocked_exit.x >= 0:
		screen._show_path(blocked_exit)
		await screen._walk()
		if slot.fled or not slot.cell in board or screen.get_children().any(func(c: Node) -> bool: return c is PopupQuestion):
			_fail("keine Flucht: Held hat das Brett verlassen oder wurde gefragt")
	screen.can_flee = true
	screen.bp_left = 20
	screen._start_move()
	var exit := _flight_exit(screen)
	if exit.x < 0:
		_fail("kein Fluchtweg gefunden")
		return
	screen._show_path(exit)
	var done := [false]
	var run := func() -> void:
		await screen._walk()
		done[0] = true
	run.call()
	await get_tree().process_frame
	var popup: PopupQuestion = null
	for child in screen.get_children():
		if child is PopupQuestion:
			popup = child
	if popup == null:
		_fail("keine Fluchtfrage")
		return
	await _save("fight_flee_question.png")
	popup.answered.emit(true)
	while not done[0]:
		await get_tree().process_frame
	if not slot.fled or slot.visible or slot.is_capable():
		_fail("Held ist nicht geflohen")


## Ein Feld außerhalb des Bretts, das der aktive Held mit seinen BP erreicht (−1, −1 = keins)
func _flight_exit(screen: FightScreen) -> Vector2i:
	var board := screen.battlefield.board_fields()
	for field in screen.battlefield.walkable_fields():
		for step in FightFigure.STEPS:
			var outside: Vector2i = field + step
			if not outside in board and screen._pathfinder.path_out_to(outside).size() in range(1, 20):
				return outside
	return Vector2i(-1, -1)


## Sieg: alle Gegner fallen → Beutemenü (alles nehmen), Geld, AP (KAMPF.md 16.2/16.3), Signal finished(VICTORY),
## Banner „Sieg!“; danach AP bei schon besiegten Arten (ein Zehntel) und verhexten Gegnern (1)
func _check_victory(screen: FightScreen) -> void:
	var results: Array = []
	screen.finished.connect(func(result: FightScreen.Result) -> void: results.append(result))
	var world := GameState.world
	world.defeated_monsters.clear()
	var diary_before := world.diary.size()
	var money_before := GameState.active().money_heller
	var heroes: Array[Hero] = []
	for slot in screen._hero_slots():
		heroes.append(slot.hero)
	var ap_before: Array = heroes.map(func(hero: Hero) -> int: return hero.adventure_points)
	var enemies := screen._enemies_on_board()
	var expected := 0
	for enemy in enemies:
		expected += enemy.enemy.ap_reward
		enemy.take_damage(enemy.life)
	await get_tree().create_timer(1.0).timeout
	screen._after_action()
	var list := await _wait_for_popup(screen)
	if list == null:
		_fail("Sieg: kein Beutemenü")
	else:
		await _save("fight_spoils.png")
		# Fight 77: zwei Zeilen (8 × Item 80, 8 × Item 1), dann „Alles nehmen“. Erst ein einzelnes Stück (die erste
		# Zeile; früher schlug die Zuweisung an das getypte Array fehl, das Stück kam nie an), dann der Rest
		list.chosen.emit(0)
		var rest := await _wait_for_popup(screen)
		if rest == null:
			_fail("Beute: nach dem ersten Stück kein Menü mehr für den Rest")
		else:
			rest.chosen.emit(1)
	for i in 600:
		if not results.is_empty():
			break
		await get_tree().process_frame
	if results != [FightScreen.Result.VICTORY] or screen.mode != FightScreen.Mode.FINISHED:
		_fail("kein Sieg gemeldet (%s)" % [results])
	var rewards := screen.last_rewards
	var share := ceili(expected / float(heroes.size()))
	print("Sieg: %d AP (Soll %d), je Held %d, Geld +%d H, Tagebuch +%d" % [rewards.get("total", 0), expected,
			rewards.get("share", 0), GameState.active().money_heller - money_before, world.diary.size() - diary_before])
	if rewards.get("total", 0) != expected or rewards.get("share", 0) != share:
		_fail("Sieg: AP %s statt %d (je Held %d)" % [rewards, expected, share])
	for i in heroes.size():
		if heroes[i].adventure_points != ap_before[i] + share:
			_fail("Sieg: %s hat nicht %d AP bekommen" % [heroes[i].character_name, share])
	if GameState.active().money_heller - money_before != screen.battlefield.money or screen.battlefield.money == 0:
		_fail("Sieg: Geld nicht in der Kasse")
	if world.diary.size() - diary_before != 2:
		_fail("Sieg: Tagebuch (Geld und Kampf) fehlt")
	if not enemies.all(func(enemy: FightEnemy) -> bool: return world.defeated_monsters.has(enemy.enemy.monster_id)):
		_fail("Sieg: Monsterarten nicht als besiegt vermerkt")
	if not heroes.any(func(hero: Hero) -> bool: return hero.has_item(80)):
		_fail("Sieg: Beute (Item 80) fehlt im Gepäck")
	await _save("fight_victory.png")
	# Zweiter Sieg über dieselben Arten: ein Zehntel (mindestens 1), verhexte Gegner 1
	var again := 0
	for enemy in enemies:
		again += maxi(floori(enemy.enemy.ap_reward / 10.0), 1)
	enemies[0].add_status(&"bewitched")
	again += 1 - maxi(floori(enemies[0].enemy.ap_reward / 10.0), 1)
	var second := await screen.split_ap(enemies, heroes, 0)
	enemies[0].remove_status(&"bewitched")
	if second.total != again or not second.new_kinds.is_empty():
		_fail("Sieg: zweiter Sieg %s statt %d AP" % [second, again])
	await _check_loot_distribution(screen, heroes)
	# A95 (Forum B-31): in einem Verfolgerkampf bringen bekannte Arten modern ein Viertel, im Original ein Zehntel
	var rules := Settings.rules
	var saved := [rules.pursuers_five_fights, rules.fled_enemies_no_ap]
	for original: bool in [true, false]:
		rules.pursuers_five_fights = original
		var pursuer_ap := 0
		for enemy in enemies:
			pursuer_ap += maxi(floori(enemy.enemy.ap_reward / (10.0 if original else 4.0)), 1)
		var pursuers := await screen.split_ap(enemies, heroes, TravelDSA2.PURSUER_FIGHTS[1])
		if pursuers.total != pursuer_ap:
			_fail("A95 %s: Verfolgerkampf %d statt %d AP" % ["Original" if original else "modern", pursuers.total, pursuer_ap])
	# A96 (Forum B-67): ein entkommener Gegner bringt modern 75 %, im Original nichts
	var escaped: Array[FightEnemy] = [enemies[0]]
	var standing: Array[FightEnemy] = []
	for enemy in enemies:
		if enemy != enemies[0]:
			standing.append(enemy)
	for original: bool in [true, false]:
		rules.fled_enemies_no_ap = original
		var expected_ap := 0
		for enemy in standing:
			expected_ap += maxi(floori(enemy.enemy.ap_reward / 10.0), 1)
		if not original:
			expected_ap += maxi(roundi(maxi(floori(enemies[0].enemy.ap_reward / 10.0), 1) * 0.75), 1)
		var fled := await screen.split_ap(standing, heroes, 0, escaped)
		if fled.total != expected_ap:
			_fail("A96 %s: %d statt %d AP mit entkommenem Gegner" % ["Original" if original else "modern", fled.total, expected_ap])
	rules.pursuers_five_fights = saved[0]
	rules.fled_enemies_no_ap = saved[1]


## Führt die Kampfhandlung `action` aus und speichert dabei etwa alle 0,25 s ein Bild
## (screens/<prefix>_NN.png), bis sie fertig ist
func _record(action: Callable, prefix: String) -> void:
	var done := [false]
	var run := func() -> void:
		await action.call()
		done[0] = true
	run.call()
	var i := 0
	while not done[0]:
		await get_tree().create_timer(0.25).timeout
		await _save("%s_%02d.png" % [prefix, i])
		i += 1


func _fail(message: String) -> void:
	push_error(message)
	errors += 1


func _save(file: String) -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(SCREENS + file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("Kampfbildschirm: %s (%s)" % [path, error_string(err)])


## Netz-Prüfung: beantwortet die Frage nach dem Fang mit `answer` und merkt sich die erste Frage mit ihren Antworten
## (danach beim Laufenlassen das Beutefenster des Kampfendes)
class NetDialogs extends Dialogs:
	var answer := 0
	var title := ""
	var options: Array = []

	func message(_text: String, _timeout := 0.0) -> void:
		pass

	func choose(question: String, choices: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		if title.is_empty():
			title = question
			options = choices
		return answer


## PT51: leere linke Hand, Pfeile im Rucksack – Frage mit 2 BP (Ja lädt nach), zu wenig BP nur Meldung; der Computer
## lädt selbst nach. Bild fight_reload.png
func _check_reload(screen: FightScreen, slot: FightHeroSlot) -> void:
	var arrow: Item = load("res://assets/nlt/items/010 - Pfeil.tres")
	slot.hero.body.erase(FightHeroSlot.LEFT_HAND)
	slot.hero.body_counts.erase(FightHeroSlot.LEFT_HAND)
	slot.hero.add_to_backpack(arrow, 5)
	screen._start_turn(slot)
	screen.bp_left = 1
	await screen._start_attack()
	var notice_ok := not slot.has_ammo() and screen.bp_left == 1
	await _save("fight_reload_no_bp.png")
	screen.bp_left = 8
	var run := func() -> void: await screen._start_attack()
	run.call()
	for i in 4:
		await get_tree().process_frame
	var question: PopupQuestion = null
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			question = child
	var asked := question != null   # nach der Antwort ist das Fenster freigegeben (gilt dann als null)
	if asked:
		await _save("fight_reload.png")
		question.answered.emit(true)
	await get_tree().process_frame
	if not asked or not notice_ok or not slot.has_ammo() or screen.bp_left != 8 - FightScreen.RELOAD_BP:
		_fail("Nachladen: Frage %s, Meldung bei 1 BP %s, Munition %s, BP %d" % [asked, notice_ok,
			slot.has_ammo(), screen.bp_left])
	screen._clear_path()
	screen._show_menu()
	# Computer: lädt selbst nach, sobald er 2 BP hat
	slot.hero.body.erase(FightHeroSlot.LEFT_HAND)
	slot.hero.body_counts.erase(FightHeroSlot.LEFT_HAND)
	slot.hero.add_to_backpack(arrow, 5)
	slot.bp = FightScreen.RELOAD_BP
	await screen.ai._hero_turn(slot)
	if not slot.has_ammo():
		_fail("Computerkampf: Pfeile nicht nachgeladen")
