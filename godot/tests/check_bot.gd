extends Node
## Der Bot (G18.12): spielt die Drehbücher in `tests/walkthrough/` der Reihe nach im echten Spiel (Hauptszene) und
## macht einen Zufallslauf mit festem Seed. Protokoll nach user://test_logs/bot.log, Kontrollpunkte nach user://bot/.
## Exitcode 0 = alle Erwartungen erfüllt, keine Verstöße gegen die Invarianten.
##
##     Godot --headless --path godot res://tests/CheckBot.tscn                         # alles
##     … -- --walkthrough=02                     # nur Kapitel 02 (ab seinem Kontrollpunkt)
##     … -- --walkthrough=01,02,03               # mehrere Kapitel der Reihe nach
##     … -- --walkthrough=26 --from=26_westtuer --segment   # nur das Stück ab diesem Kontrollpunkt bis zum nächsten
##     … -- --seed=5                             # andere Würfel ab dem Kontrollpunkt (findet, was nur manchmal schiefgeht)
##     … -- --monkey=7:500:GASHOK                # nur Zufallslauf: Seed 7, 500 Schritte, in Gashok
##     … -- --random                             # Zufallsereignisse und Auslöser „ganze Karte“ wie im Spiel (sonst aus)
##     … -- --reload                             # nach jedem Schritt speichern und laden (Protokoll „NACH DEM LADEN ANDERS“)
##     … -- --rules=on|off                       # alle Regelvarianten an (DSA2) bzw. aus
##
## Schneller: `python tools/bot.py` spielt alle Stücke gleichzeitig oder nur die, die eine Änderung berührt.
##
## Im Testläufer eigene Gruppe, nicht im Standardlauf (`RunTests -- --only=CheckBot`).

const WALKTHROUGHS := "res://tests/walkthrough/"
const LOG := "user://test_logs/bot.log"
const TIMEOUT_SECONDS := 3600
## Nicht im Standardlauf des Testläufers (`RunTests -- --only=CheckBot`)
const ON_DEMAND := true
## Zufallslauf ohne Angabe: Seed, Schritte, Karte
const MONKEY_DEFAULT := [1, 300, "KVIRASIM"]

var _errors := 0
var _protocol: PackedStringArray = []
var _from := ""
var _one_segment := false
var _seed := -1
## Was der Lauf berührt hat (für die Auswahl in `tools/bot.py`): Modi, Karten, Ereignisse
var _touched := {}


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	var only_walk := ""
	var monkey: Array = []
	SceneRouter.mode_changed.connect(_note_mode)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--walkthrough="):
			only_walk = arg.trim_prefix("--walkthrough=")
		elif arg.begins_with("--from="):
			_from = arg.trim_prefix("--from=")
		elif arg == "--segment":
			_one_segment = true
		elif arg == "--random":
			LocationEvents.random_enabled = true
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--rules="):
			# alle Regelvarianten an (= DSA2) bzw. aus (= Regelwerk/Ergänzung), Nutzerwunsch 20.11.2026
			var all_on := arg.trim_prefix("--rules=") == "on"
			Settings.rules.apply_preset(RuleOptions.Preset.DSA2 if all_on else RuleOptions.Preset.RULEBOOK)
			# Die Höchstlast (A30) bleibt: Die Kontrollpunkte stammen aus Läufen mit der des Originals, sonst passt nichts mehr ins Gepäck
			Settings.rules.carrying_dsa2 = true
			print("Regelvarianten: alle %s" % ("an" if all_on else "aus"))
		elif arg.begins_with("--monkey="):
			var parts := arg.trim_prefix("--monkey=").split(":")
			monkey = [int(parts[0]), int(parts[1]) if parts.size() > 1 else MONKEY_DEFAULT[1],
				parts[2] if parts.size() > 2 else MONKEY_DEFAULT[2]]
	if monkey.is_empty() or not only_walk.is_empty():
		for file in ResFiles.list(WALKTHROUGHS, "json"):
			if only_walk.is_empty() or Array(only_walk.split(",", false)).any(
					func(prefix: String) -> bool: return file.begins_with(prefix)):
				await _walkthrough(WALKTHROUGHS + file)
	if only_walk.is_empty():
		await _monkey(monkey if not monkey.is_empty() else MONKEY_DEFAULT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG.get_base_dir()))
	FileAccess.open(LOG, FileAccess.WRITE).store_string("\n".join(_protocol) + "\n")
	FileAccess.open(LOG.get_base_dir().path_join("bot_touched.json"), FileAccess.WRITE).store_string(JSON.stringify(_touched.keys()))
	print("Protokoll: %s" % ProjectSettings.globalize_path(LOG))
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _note_mode(mode: StringName, _node: Node) -> void:
	_touched["modus:" + mode] = true
	if GameState.active() != null:
		_touched["karte:" + GameState.active().map] = true


func _walkthrough(path: String) -> void:
	var bot := WalkthroughBot.new(get_tree())
	bot.seed_value = _seed
	bot.reload_each = "--reload" in OS.get_cmdline_user_args()
	var ok := await bot.run_file(path, _from, _one_segment)
	bot.finish()
	_touched.merge(bot.ui.touched)
	_protocol.append_array(bot.protocol)
	for difference in bot.reload_differences:
		_protocol.append("NACH DEM LADEN ANDERS: " + difference)
	_expect(ok, "Drehbuch %s%s" % [path.get_file(), "" if ok else ": " + "; ".join(bot.errors.slice(0, 5))])


func _monkey(settings: Array) -> void:
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	# vor der Karte: ihr Ankunftsereignis soll schon auf den Bot treffen
	var bot := WalkthroughBot.new(get_tree())
	var info := MapLoader.info(settings[2])
	SceneRouter.change_mode(&"exploration", {"map": settings[2], "field": info.start_field, "facing": info.start_facing})
	await bot._idle()
	var ok := await bot.monkey(int(settings[0]), int(settings[1]))
	bot.finish()
	_protocol.append_array(bot.protocol)
	_expect(ok, "Zufallslauf Seed %d, %d Schritte in %s%s" % [settings[0], settings[1], settings[2],
		"" if ok else ": " + "; ".join(bot.errors.slice(0, 5))])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print("%s %s" % ["ok    " if condition else "FEHLER", text])
	if not condition:
		_errors += 1
