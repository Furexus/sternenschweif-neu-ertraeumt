extends Node
## Sonderkämpfe 0x493 und 0x495 (KAMPF.md 16.5): die Wortwahl des Feuerelementars (`FireDemonQuiz`), der Ablauf
## der Szene (`FireDemon`) mit vorgegebenen Antworten – Sieg, Niederlage –; der Drache (`Dragon`, `DragonEnemy`):
## Brett, Ziel über den Leib, Sicht, Halswege, Feuerpläne, Eingangssequenz, Angriffe, Gnade mit AP und Tagebuch,
## Niederlage (NPC geht, Eingang entfällt). Bilder nach screens/special_*.png.
##
## Braucht echtes Rendering (Bilder), Exitcode 1 bei Fehlern.

const NEEDS_RENDERING := true

const FIRE_DEMON := "res://combat/fights/dsa/fight_1173_fireghst.tscn"
const DRAGON := "res://combat/fights/dsa/fight_1171_dragon.tscn"
const SCREENS := "res://../screens/"

var errors := 0


func _ready() -> void:
	GameState.rules.dice.set_seed(1)
	_check_quiz()
	_check_dragon_tables()
	if ResourceLoader.exists(DRAGON):
		await _check_dragon()
	else:
		print("       Keine Szene des Drachen (tools/BuildFightAssets.tscn) - übersprungen")
	if not ResourceLoader.exists(FIRE_DEMON):
		print("       Keine Szene des Sonderkampfs (tools/BuildFightAssets.tscn) - Ablauf übersprungen")
		_finish()
		return
	await _check_fire_demon(["Hilfe", "schutz", "Leben"], true)
	await _check_fire_demon(["Tod", "Hilfe", "Schutz"], false)
	await _check_fire_demon(["Hilfe", "Hilfe", "Hallo"], false)
	_finish()


func _check_quiz() -> void:
	var quiz := FireDemonQuiz.new()
	_expect(quiz.answer("LEBEN") and quiz.answer(" hilfe "), "milde Worte zählen, Groß- und Kleinschreibung gleich")
	_expect(not quiz.answer("Leben"), "dasselbe Wort zählt nur einmal")
	_expect(quiz.passed(), "zwei milde Worte genügen")
	_expect(not quiz.answer("Tod") and not quiz.passed(), "ein Wort der Gewalt verdirbt es")
	_expect(not quiz.answer("Tod") and quiz.violence_used.size() == 1, "auch ein Wort der Gewalt zählt nur einmal")
	var other := FireDemonQuiz.new()
	_expect(not other.answer("Katzenfutter") and other.mercy_used.is_empty() and other.violence_used.is_empty(),
			"unbekannte Worte zählen nicht")
	_expect(not other.passed(), "ohne milde Worte kein Sieg")
	_expect(other.answer("Erbarmen") and not other.passed(), "ein mildes Wort genügt nicht")


func _check_dragon_tables() -> void:
	# Halswege: nur Stellungen mit Bild, Ziel erreicht
	for path: Array in [[4, 0x3B], [0x3B, 4], [0x2D, 0x13], [0x4C, 26], [26, 0x4C], [5, 0x41]]:
		var steps := Dragon.neck_path(path[0], path[1])
		_expect(steps[-1] == path[1], "Halsweg %s endet am Ziel" % [path])
		_expect(steps.all(func(p: int) -> bool: return not p in Dragon.NO_POSE), "Halsweg %s ohne Lücken: %s" % [path, steps])
		_expect(steps.size() <= 13, "Halsweg %s höchstens 13 Schritte (%d)" % [path, steps.size()])
	_expect(Dragon.head_group(0x3B) == 11 and Dragon.head_group(26) == 9 and Dragon.head_group(77) == 13,
			"Kopfgruppe nach der Spalte der Halsstellung")
	var straight := Dragon.fire_plan(Vector2i(7, 3))
	_expect(straight.pose == 0xF and straight.beam == 99 and straight.fields.size() == 8 \
			and Vector2i(7, 0) in straight.fields and Vector2i(7, 7) in straight.fields, "Feueratem gerade (Spalte 7)")
	var diagonal := Dragon.fire_plan(Vector2i(12, 5))
	_expect(diagonal.pose == 0x2A and diagonal.beam == 100 and diagonal.fields == [Vector2i(10, 7), Vector2i(11, 6),
			Vector2i(12, 5), Vector2i(13, 4), Vector2i(14, 3), Vector2i(15, 2), Vector2i(16, 1)], "Feueratem schräg (x + y = 17)")
	var row := Dragon.fire_plan(Vector2i(15, 10))
	_expect(row.pose == 0x15 and row.beam == 101 and row.fields.size() == 11, "Feueratem Reihe y = 10")
	_expect(not Dragon.fire_plan(Vector2i(11, 11)).has("beam"), "Feueratem (11,11): nur das Ziel")
	_expect(Dragon.ZONE_FIRE.all(func(f: Vector2i) -> bool: return Dragon.fire_plan(f).has("pose")),
			"jedes Feuerfeld hat einen Plan")
	_expect(Dragon.ZONE_SWEEP.all(func(f: Vector2i) -> bool: return Dragon.SWEEP_TARGETS.has(f)),
			"jedes Feld der Kopfstoß-Zone hat Ziele")


func _check_dragon() -> void:
	var world := GameState.world
	world.dragon_lost = false
	world.dragon_spared = false
	world.defeated_monsters.erase(51)
	GameState.fill_demo_group()
	var npc := GameState.join_npc(2)
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	add_child(screen)
	screen.battlefield = (load(DRAGON) as PackedScene).instantiate()
	screen.get_node("%Battlefield").add_child(screen.battlefield)
	FightPalette.apply(screen.battlefield, "FINAL3")
	screen._place_heroes()
	var field := screen.battlefield
	_expect(field.special == FightScene.Special.DRAGON, "die Szene trägt den Sonderkampf 0x493")
	_expect(field.music != null and field.music.resource_path.get_file().begins_with("008"), "Musik DRAGON")
	var enemies := field.get_node("%Enemies").get_children()
	_expect(enemies.size() == 1 and enemies[0] is DragonEnemy, "ein Gegner: Arkandor als DragonEnemy")
	var arkandor := enemies[0] as DragonEnemy
	arkandor.prepare()
	_expect(arkandor.life >= Dragon.MIN_LIFE, "Arkandor hat mindestens 500 LE (%d)" % arkandor.life)
	_expect(arkandor.cell == Vector2i(4, 14) and arkandor.body_fields.size() == 100, "Leib: 100 Felder um (4,14)")
	_expect(screen._figure_at(Vector2i(8, 9)) == arkandor and screen._figure_at(Vector2i(0, 23)) == arkandor,
			"jedes Feld des Leibs ist der Drache")
	_expect(not Vector2i(5, 14) in field.walkable_fields() and not Vector2i(10, 0) in field.walkable_fields(),
			"Leib und 0xCD-Felder sind nicht begehbar")
	_expect(field.line_of_sight(Vector2i(9, 9), Vector2i(1, 17)), "der Leib sperrt keine Sicht")
	_expect(not field.line_of_sight(Vector2i(0, 8), Vector2i(0, 13)), "0xCC-Felder sperren die Sicht")
	var slots := screen._hero_slots()
	_expect(slots.size() == 7 and slots[6].cell == Vector2i(9, 11), "sieben Heldenplätze, NPC auf (9,11)")

	var dragon := Dragon.new(screen, arkandor)
	screen.dragon = dragon
	dragon.time_scale = 40.0
	dragon.subtitle = func(_text: String) -> void: pass
	await dragon.start(true)
	_expect(dragon.lines_shown == [3, 4, 5, 6, 0, 1, 2], "Eingangssequenz: Priester 3–6, Drache 0–2 (%s)" % [dragon.lines_shown])
	_expect(dragon.pose == Dragon.INTRO_POSE, "nach dem Auftritt Halsstellung 0x3B")
	if npc != null:
		_expect(slots[6].hero == npc and slots[6].has_status(&"petrified"), "der NPC ist versteinert")
	else:
		print("       Keine NPCs exportiert - Versteinerung nicht geprüft")
	await _save("special_dragon.png")

	# Kopfstoß auf (1,9) mit vorgegebenem Wurf: trifft auch den Nachbarn auf (2,9)
	var first := slots[0]
	var second := slots[1]
	first.cell = Vector2i(1, 9)
	second.cell = Vector2i(2, 9)
	GameState.rules.dice.forced = [1]
	var choice := await dragon.choose()
	_expect(choice.action == Dragon.Action.STRIKE and choice.strike == Dragon.Strike.SWEEP and choice.target == first,
			"Wahl: Kopfstoß auf das erste Feld der Zone")
	var before := [first.hero.life, second.hero.life]
	await dragon._strike(choice.strike, choice.target)
	_expect(first.hero.life <= before[0] and second.hero.life <= before[1], "Kopfstoß trifft beide Felder")
	_expect(dragon.pose == 0x41, "Hals in Stellung 0x41")
	await _save("special_dragon_sweep.png")
	# Feueratem auf Spalte 8
	first.cell = Vector2i(19, 5)
	second.cell = Vector2i(8, 3)
	var life := second.hero.life
	await dragon._fire(second)
	_expect(second.hero.life <= life and dragon.pose == 0x1E, "Feueratem auf Spalte 8")
	dragon._show_still()
	# Gnade: LE höchstens 100
	# Dazu ein feindlicher und ein verbündeter Zant (G20.2, B-41): Die Gnade beendet den Kampf, der feindliche verschwindet
	var hostile := screen.spawn_enemy(80, Vector2i(18, 5), false)
	var friendly := screen.spawn_enemy(80, Vector2i(18, 7), true)
	arkandor.life = 100
	var result := await dragon.choose()
	_expect(result.action == Dragon.Action.SPARED and not arkandor.is_alive() and world.dragon_spared,
			"bei 100 LE verschont der Drache die Gruppe")
	# Siegbedingung wie `_check_end`: auf dem Brett nur noch Verbündete
	_expect(hostile.fled and not hostile.visible and not friendly.fled and screen._enemies_on_board().all(
			func(other: FightEnemy) -> bool: return other.has_status(&"ally")),
			"Gnade: feindliche Beschwörung verschwindet, auf dem Brett nur Verbündete (Sieg)")
	hostile.free()
	friendly.free()
	_expect(dragon.lines_shown.slice(-3) == [7, 8, 9], "Zeilen der Gnade 7–9")
	if npc != null:
		_expect(not slots[6].has_status(&"petrified"), "der NPC ist wieder frei")
	var diary_before := world.diary.size()
	var heroes: Array[Hero] = []
	for slot in slots:
		if slot.hero != null and slot.is_alive():
			heroes.append(slot.hero)
	# A82 (Forum B-46): DSA2 750 AP für alle zusammen, modern 600 je Held
	var saved_split := Settings.rules.dragon_ap_split
	Settings.rules.dragon_ap_split = false
	var before_ap := heroes[0].adventure_points
	var ap: Dictionary = await screen.split_ap([arkandor], heroes, FightScreen.DRAGON_FIGHT)
	_expect(ap.share == CombatDSA2.DRAGON_AP_EACH and ap.total == CombatDSA2.DRAGON_AP_EACH * heroes.size()
			and heroes[0].adventure_points == before_ap + CombatDSA2.DRAGON_AP_EACH,
			"A82 modern: 600 AP je Held für Arkandor (%d je Held)" % ap.share)
	world.defeated_monsters.erase(CombatDSA2.ARKANDOR)
	Settings.rules.dragon_ap_split = true
	var split: Dictionary = GameState.rules.combat.experience([arkandor], heroes)
	_expect(split.total == CombatDSA2.ARKANDOR_AP, "A82 DSA2: 750 AP für Arkandor, geteilt (%d)" % split.total)
	Settings.rules.dragon_ap_split = saved_split
	# Stufenaufstiege der Helden schreiben vorher eigene Einträge
	_expect(world.diary.size() > diary_before and "Urviech" in str(world.diary[-1].text), "Tagebuch FIGHT 104")
	screen.queue_free()
	await get_tree().process_frame

	# Niederlage: der NPC geht, die Eingangssequenz entfällt beim nächsten Mal
	var lost: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	add_child(lost)
	lost.battlefield = (load(DRAGON) as PackedScene).instantiate()
	lost.get_node("%Battlefield").add_child(lost.battlefield)
	lost._place_heroes()
	var lost_enemy := lost.battlefield.get_node("%Enemies").get_child(0) as DragonEnemy
	lost.dragon = Dragon.new(lost, lost_enemy)
	await lost._finish(FightScreen.Result.DEFEAT)
	# Eine Niederlage überlebt niemand (KAMPF.md 16.2); für die nächsten Prüfungen stehen die Helden wieder auf
	_expect(GameState.active().members.all(func(hero: Hero) -> bool: return hero.dead), "Niederlage gegen den Drachen: alle tot")
	for hero in GameState.active().members:
		hero.dead = false
		hero.unconscious = false
		hero.life = hero.max_life
	_expect(world.dragon_lost and GameState.guest == null, "Niederlage: NPC weg, dragon_lost gesetzt")
	var again := Dragon.new(lost, lost_enemy)
	again.time_scale = 40.0
	again.subtitle = func(_text: String) -> void: pass
	await again.start(true)
	_expect(again.lines_shown.is_empty(), "nach einer Niederlage keine Eingangssequenz")
	lost.queue_free()
	world.dragon_lost = false
	world.dragon_spared = false
	await get_tree().process_frame

	# Sieg ohne Gnade (A46, Forum B-46): Die Versteinerung bleibt am Helden (wie im Original, G20.1b); DSA2 bleibt der NPC versteinert,
	# modern befreit ihn der Sieg
	var keep_setting := Settings.rules.dragon_kill_keeps_petrified
	for keeps: bool in [true, false]:
		Settings.rules.dragon_kill_keeps_petrified = keeps
		var companion := GameState.join_npc(2)
		if companion == null:
			break
		var won: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
		add_child(won)
		won.battlefield = (load(DRAGON) as PackedScene).instantiate()
		won.get_node("%Battlefield").add_child(won.battlefield)
		won._place_heroes()
		var won_enemy := won.battlefield.get_node("%Enemies").get_child(0) as DragonEnemy
		won.dragon = Dragon.new(won, won_enemy)
		won.dragon.time_scale = 40.0
		won.dragon.subtitle = func(_text: String) -> void: pass
		await won.dragon.start(false)
		_expect(companion.petrified, "G20.1b: der beim Auftritt versteinerte NPC ist es auch am Helden")
		won_enemy.life = 0
		await won._finish(FightScreen.Result.VICTORY)
		_expect(companion.petrified == keeps, "A46 %s: Sieg ohne Gnade → NPC %s" % ["DSA2" if keeps else "modern",
				"bleibt versteinert" if keeps else "frei"])
		print("Sonderkampf: A46 %s, Sieg ohne Gnade, NPC versteinert: %s" % ["DSA2" if keeps else "modern", companion.petrified])
		companion.petrified = false
		won.queue_free()
		await get_tree().process_frame
	Settings.rules.dragon_kill_keeps_petrified = keep_setting
	world.dragon_spared = false
	world.defeated_monsters.erase(51)


func _check_fire_demon(answers: Array, expect_victory: bool) -> void:
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	add_child(screen)
	screen.battlefield = (load(FIRE_DEMON) as PackedScene).instantiate()
	screen.get_node("%Battlefield").add_child(screen.battlefield)
	screen._place_heroes()
	_expect(screen.battlefield.special == FightScene.Special.FIRE_DEMON, "die Szene trägt den Sonderkampf 0x495")
	_expect(screen.battlefield.music != null, "die Szene trägt ihre Musik (FIREGHST)")
	var demon := FireDemon.new(screen)
	demon.time_scale = 20.0
	var lines: Array[String] = []
	var asked: Array[String] = []
	var answered := [0]
	demon.say = func(text: String) -> void:
		lines.append(text)
		if lines.size() == 6 and expect_victory:
			await _save("special_fire_demon_idle.png")
	demon.ask = func(text: String) -> Variant:
		asked.append(text)
		var word: String = answers[answered[0]]
		answered[0] += 1
		return word
	var result: FightScreen.Result = await demon.run()
	var expected := FightScreen.Result.VICTORY if expect_victory else FightScreen.Result.DEFEAT
	_expect(result == expected, "%s: Ausgang %s" % [answers, "Sieg" if expect_victory else "Niederlage"])
	_expect(asked.size() == 3, "dreimal gefragt")
	var count := 4 + 5 + 2 * 2 + 1    # 4 vorweg, 5 nach der Beschwörung, zwei Antworten mit Magierzeile, Schluss
	_expect(lines.size() == count, "%d Zeilen gezeigt (%d)" % [count, lines.size()])
	_expect(lines[-1] == NltTexts.text("FDEMON", 15 if expect_victory else 16), "Schlusszeile des Feuerelementars")
	await _save("special_fire_demon_%s.png" % ("victory" if expect_victory else "defeat"))
	for node in screen.battlefield.get_node("%Heroes").get_children():
		var hero := (node as FightHeroSlot).hero
		if hero != null:
			_expect((hero.life > 0) == expect_victory, "%s: LE nach dem Kampf" % hero.character_name)
	screen.queue_free()
	await get_tree().process_frame


func _save(file: String) -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(SCREENS + file)
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("Sonderkampf: %s (%s)" % [path, error_string(err)])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		errors += 1


func _finish() -> void:
	print("Prüfung beendet, %d Fehler." % errors)
	get_tree().quit(1 if errors > 0 else 0)
