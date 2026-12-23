extends Node
## Alle Regelvarianten an (DSA2) bzw. aus (Regelwerk/Ergänzung), Nutzerwunsch 20.11.2026: Mit beiden Extremen darf
## nichts hängen. Je Voreinstellung und Klasse mehrere Zufallshelden (Erschaffung mit Computerverteilung), dann vom
## Computer bis Stufe 20 gesteigert; dazu jeder `FIGHT_STEP`-te Kampf des Spiels als Computerkampf mit der
## vorgefertigten Gruppe. Jeder Schritt meldet sich, damit ein Hänger zu sehen ist. Das Spiel selbst prüft der Bot
## (`CheckBot -- --rules=on|off`).
##
##     Godot --headless --path godot res://tests/CheckRuleExtremes.tscn [-- --no-fights] [--rules=on|off]

## Nicht im Standardlauf (etwa 35 Minuten, je Extrem gut 15): `RunTests -- --only=CheckRuleExtremes`
const ON_DEMAND := true

const HEROES_PER_CLASS := 6
const TOP_LEVEL := 20
## Ein Schritt (ein Held erschaffen bzw. eine Stufe), der länger braucht, gilt als hängend
const STEP_LIMIT_MS := 3000
## Jeder so vielte Kampf (1 … 171) läuft als Computerkampf; länger als FIGHT_LIMIT_S gilt als hängend
const FIGHT_STEP := 6
const FIGHT_COUNT := 171
const FIGHT_LIMIT_S := 300.0
## Zeitraffer der Kämpfe (Animationen, Wartezeiten)
const TIME_SCALE := 20.0

var _errors := 0


func _ready() -> void:
	await get_tree().process_frame
	var saved := Settings.rules.duplicate() as RuleOptions
	var mode := GameState.game_mode
	var presets := [RuleOptions.Preset.DSA2, RuleOptions.Preset.RULEBOOK]
	if "--rules=on" in OS.get_cmdline_user_args():
		presets = [RuleOptions.Preset.DSA2]
	elif "--rules=off" in OS.get_cmdline_user_args():
		presets = [RuleOptions.Preset.RULEBOOK]
	for preset in presets:
		Settings.rules.apply_preset(preset)
		print("== alle Regelvarianten %s" % ("an (DSA2)" if preset == RuleOptions.Preset.DSA2 else "aus"))
		for automatic in [true, false]:
			GameState.game_mode = GameState.GameMode.BEGINNER if automatic else GameState.GameMode.ADVANCED
			_run_heroes()
		if not "--no-fights" in OS.get_cmdline_user_args():
			await _run_fights()
	Settings.rules = saved
	GameState.game_mode = mode
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _run_heroes() -> void:
	var creation := GameState.rules.creation
	var advancement := GameState.rules.advancement
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		if hero_class == Hero.HeroClass.NONE:
			continue
		var slowest := 0
		for i in HEROES_PER_CLASS:
			var started := Time.get_ticks_msec()
			var hero := Hero.new()
			hero.character_name = "Prüfling"
			var session := creation.begin(hero)
			creation.random_hero(session, hero_class, 0)
			creation.distribute_increases(session)
			slowest = maxi(slowest, Time.get_ticks_msec() - started)
			for level in range(1, TOP_LEVEL):
				started = Time.get_ticks_msec()
				hero.adventure_points = advancement.ap_threshold(level + 1)
				advancement.advance(hero)
				advancement.complete_automatically(hero)
				var took := Time.get_ticks_msec() - started
				slowest = maxi(slowest, took)
				if took > STEP_LIMIT_MS:
					_expect(false, "Klasse %d, Stufe %d: %d ms" % [hero_class, level + 1, took])
			_expect(hero.level == TOP_LEVEL and not advancement.has_open_steps(hero),
				"Klasse %d Held %d: Stufe %d, nichts offen" % [hero_class, i + 1, hero.level], false)
		print("       Klasse %d: %d Helden bis Stufe %d, längster Schritt %d ms" % [hero_class, HEROES_PER_CLASS,
			TOP_LEVEL, slowest])


func _run_fights() -> void:
	Settings.auto_fight_speed = Settings.Speed.TURBO
	# Animationen laufen headless in Echtzeit (etwa 30 s je Runde): Zeit beschleunigen
	Engine.time_scale = TIME_SCALE
	# Rückfragen des Kampfs (Beute, Computerkampf) beantwortet die Bot-Oberfläche: immer die erste Wahl
	var answers := BotUi.new()
	Ui.event_ui_override = answers
	Ui.dialogs = answers
	Ui.skip_presentations = true
	var only := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fight="):
			only = int(arg.trim_prefix("--fight="))
	for number in range(1, FIGHT_COUNT + 1, FIGHT_STEP) if only < 0 else [only]:
		var path := Database.fight_scene_path(number)
		if path.is_empty():
			continue
		GameState.new_game()
		GameState.fill_demo_group()
		var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
		screen.fight = load(path)
		screen.auto_play = true
		screen.auto_play_calculate = false
		screen.auto_play_magic = not "--no-magic" in OS.get_cmdline_user_args()
		var results: Array = []
		screen.finished.connect(func(result: FightScreen.Result) -> void: results.append(result))
		var started := Time.get_ticks_msec()
		add_child(screen)
		var next_report := 15000
		while results.is_empty() and Time.get_ticks_msec() - started < FIGHT_LIMIT_S * 1000.0:
			await get_tree().process_frame
			if only >= 0 and Time.get_ticks_msec() - started > next_report:
				next_report += 15000
				print("       %.0f s: %s" % [(Time.get_ticks_msec() - started) / 1000.0, _fight_state(screen)])
		var seconds := (Time.get_ticks_msec() - started) / 1000.0
		_expect(not results.is_empty(), "Kampf %d (%s): %s nach %.0f s%s" % [number, path.get_file(),
			FightScreen.Result.keys()[results[0]] if not results.is_empty() else "HÄNGT", seconds,
			"" if not results.is_empty() else " – " + _fight_state(screen)])
		screen.queue_free()
		await get_tree().process_frame
	Engine.time_scale = 1.0
	Ui.event_ui_override = null
	Ui.dialogs = Dialogs.new()
	Ui.skip_presentations = false


## Was der Kampf gerade tut (beim Hängen)
func _fight_state(screen: FightScreen) -> String:
	var windows: Array = Ui.get_children().filter(func(node: Node) -> bool: return node is CanvasItem and node.visible)
	return "Runde %d, Modus %s, Menü %s, berechnet %s, am Zug %s, offene Fenster %d (%s)" % [screen.round_number,
		FightScreen.Mode.keys()[screen.mode], screen._menu.visible, screen.calculating,
		screen.active_slot.hero.character_name if screen.active_slot != null else "-", Ui.open_windows,
		", ".join(windows.map(func(node: Node) -> String: return node.name))]


func _expect(ok: bool, caption: String, verbose := true) -> void:
	if ok and not verbose:
		return
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
