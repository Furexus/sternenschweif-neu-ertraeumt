extends Node
## Prüfung der modernen Zauberdarstellung (`SpellVisuals`, `StatusVisuals`): spielt den Effekt jedes Kampfzaubers im
## Zauberlabor ohne Regeln ab, prüft, dass er endet und nichts hinterlässt, und zeigt danach die Dauerzustände. Kontaktbögen
## nach screens/spell_visuals_*.png (je Zauber fünf Augenblicke). Nur mit echtem Rendering.
##
##     Godot --path godot res://tests/CheckSpellVisuals.tscn [-- --spells=1-30]

const NEEDS_RENDERING := true
const CROP := Rect2i(280, 90, 130, 120)
const SHOTS := [0.2, 0.45, 0.8, 1.2, 1.7]
const LIMIT := 6.0

var errors := 0
var _lab: Node
var _screen: FightScreen


func _ready() -> void:
	Settings.persist = false
	Settings.spell_style = Settings.SpellStyle.MODERN
	Settings.rules.gardianum = RuleOptions.Gardianum.MODERN
	var from := 1
	var to := 85
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spells="):
			var parts := arg.trim_prefix("--spells=").split("-")
			from = int(parts[0])
			to = int(parts[-1])
	_lab = load("res://tools/SpellLab.tscn").instantiate()
	add_child(_lab)
	_screen = _lab.screen
	while _screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	_lab.get_node("%Bar").hide()
	var visuals: SpellVisuals = _screen.magic.view.visuals
	var caster: FightHeroSlot = _lab.caster()
	var enemy: FightEnemy = _lab.target()
	for number: int in _screen.magic._handlers:
		_expect(number == 3 or visuals._recipes.has(number), "Zauber %d hat ein Bild" % number)
	var rows: Array[Image] = []
	var numbers: Array = visuals._recipes.keys().filter(func(n: int) -> bool: return n >= from and n <= to)
	numbers.sort()
	for number: int in numbers:
		var spell: Spell = _screen.magic.spells[number]
		var target: FightFigure = enemy
		if spell.target in [Spell.Target.NONE, Spell.Target.OWN_SIDE]:
			target = caster
		var before := _board_children()
		rows.append(await _shoot(func() -> void:
			await visuals.play({"caster": caster, "spell": spell, "target": target, "field": target.cell}, true)
			if number == Hailstorm.NUMBER:
				await visuals.hail(target.cell, Hailstorm.RADIUS + 0.5, 2.0)
			elif number == CombatMagicDSA2.TRANSVERSALIS:
				await visuals.arrive(caster), number))
		var waited := 0.0
		while _board_children() > before and waited < 4.0:
			await get_tree().process_frame
			waited += get_process_delta_time()
		_expect(_board_children() == before, "Zauber %d hinterlässt nichts auf dem Brett" % number)
	_save_sheet(rows, "spells_%02d_%02d" % [numbers[0], numbers[-1]])
	if to >= 85:
		await _states(caster, enemy)
	print("Zauberdarstellung: %d Fehler." % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _board_children() -> int:
	return _screen.battlefield.get_node("%Board").get_child_count()


## Effekt abspielen, dabei Augenblicke festhalten
func _shoot(play: Callable, number: int) -> Image:
	var done := [false]
	var run := func() -> void:
		await play.call()
		done[0] = true
	run.call()
	var row := Image.create(CROP.size.x * SHOTS.size(), CROP.size.y, false, Image.FORMAT_RGB8)
	var time := 0.0
	var shot := 0
	while (not done[0] or shot < SHOTS.size()) and time < LIMIT:
		await RenderingServer.frame_post_draw
		time += get_process_delta_time()
		if shot < SHOTS.size() and time >= SHOTS[shot]:
			var image := get_viewport().get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			row.blit_rect(image, CROP, Vector2i(shot * CROP.size.x, 0))
			shot += 1
		await get_tree().process_frame
	_expect(done[0], "Zauber %d endet" % number)
	return row


## Dauerzustände an Held und Gegner
func _states(caster: FightHeroSlot, enemy: FightEnemy) -> void:
	var rows: Array[Image] = []
	for pair: Array in [["bewitched", "duplicatus"], ["pacified", "duplicatus2"], ["banned", "chameleon"], ["asleep", "fire_ward"],
			["dancing", "berserk"], ["blinded", "axxeleratus"], ["knotted", "concentrating"], ["confusion", "armatrutz"],
			["leaden", "fleeing"], ["greedy", "ecliptifactus"]]:
		for i in 2:
			var figure: FightFigure = [enemy, caster][i]
			if pair[i] in ["confusion", "armatrutz", "leaden"]:
				figure.add_modifier(&"at", 0, -1, StringName(pair[i]))
			else:
				figure.add_status(StringName(pair[i]))
			if pair[i] == "greedy":
				figure.add_status(&"fleeing")
		await get_tree().create_timer(0.5).timeout
		_expect(StatusVisuals.of(enemy) != null and StatusVisuals.of(caster) != null, "Zustände %s sichtbar" % [pair])
		rows.append(await _still())
		for figure: FightFigure in [enemy, caster]:
			figure.statuses.clear()
			figure.modifiers.clear()
	await get_tree().process_frame
	_expect(FigureHull.of(enemy).get_shader_parameter(&"rim_color").a == 0.0, "Zustand zu Ende: Hülle wieder leer")
	GameState.rules.conditions.add_effect(caster.hero, TimedEffect.Kind.DARKNESS, "", 1, 3600, [] as Array[String])
	await get_tree().create_timer(1.2).timeout
	_expect(_screen.battlefield.get_node("%Board").has_node("Night"), "Dunkelheit liegt über dem Brett")
	rows.append(await _still())
	Settings.spell_style = Settings.SpellStyle.ORIGINAL
	await get_tree().create_timer(1.2).timeout
	_expect(not _screen.battlefield.get_node("%Board").has_node("Night"), "wie im Original: keine Nacht")
	_save_sheet(rows, "states")


func _still() -> Image:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image.get_region(CROP)


## Bilder zu einem Bogen: Zeilen untereinander, schmale Bilder fünf nebeneinander
func _save_sheet(rows: Array[Image], label: String) -> void:
	var columns := 5 if rows[0].get_width() == CROP.size.x else 1
	var size := rows[0].get_size()
	var sheet := Image.create(size.x * columns, size.y * ceili(float(rows.size()) / columns), false, Image.FORMAT_RGB8)
	for i in rows.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(rows[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * size)
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(ProjectSettings.globalize_path("res://../screens/spell_visuals_%s.png" % label))


func _expect(ok: bool, text: String) -> void:
	if not ok:
		errors += 1
		print("  FEHLER: ", text)
