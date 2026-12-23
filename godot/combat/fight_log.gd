class_name FightLog
extends RefCounted
## Kampfprotokoll (Debug-Modus, Playtest PT7): je Kampf eine Datei unter `user://logs/fights/`
## (%APPDATA%\Sternenschweif\logs\fights), damit sich Fehlverhalten aus dem Protokoll nachvollziehen lässt.
##
## Es schreibt mit: Kopf (Kampf, Szenario, Kampfart, Initiative, Uhrzeit), zu jeder Runde und jeder Phase eine
## Aufstellung aller Figuren (Feld, Blick, LE/AE, BP, Phasen, sichtbar, Erscheinungsrunde, Zustände, gezeigte
## Animation), jede Meldung und Zeile des Kampfprotokolls, jeden Wurf (`Dice.rolled`), jeden Wechsel der gezeigten
## Animation und der Sichtbarkeit einer Figur und zum Schluss Ergebnis und Grund des Kampfendes.
##
## Nur im Debug-Modus (`DebugConsole.debug_mode`); Prüfszenen schreiben nach `user://test_logs/fights/`. Es bleiben
## die neuesten `KEEP` Dateien.

const DIR := "user://logs/fights"
const TEST_DIR := "user://test_logs/fights"
const KEEP := 50

## Die Datei des laufenden Kampfs ("" = kein Protokoll)
static var path := ""
## Würfe seit der letzten Zeile
static var _rolls: PackedStringArray = []
## Figuren, deren Signale schon verbunden sind
static var _watched: Array[FightFigure] = []
static var _file: FileAccess = null
## Zuletzt geschriebene Zeile je Figur (für die Änderungen vor jeder Phase)
static var _last := {}


static func enabled() -> bool:
	return DebugConsole.debug_mode


static func active() -> bool:
	return _file != null


## Ordner der Protokolle (Prüfszenen: `TEST_DIR`)
static func directory() -> String:
	var test_scene := Array(OS.get_cmdline_args()).any(func(arg: String) -> bool: return arg.begins_with("res://tests/"))
	return TEST_DIR if test_scene else DIR


## Der Kampf beginnt: Datei anlegen, Kopf und erste Aufstellung
static func begin(screen: FightScreen) -> void:
	if active():
		finish("abgebrochen (neuer Kampf)")  # NO_TRANSLATE
	if not enabled() or screen.battlefield == null:
		return
	var scene := screen.battlefield
	DirAccess.make_dir_recursive_absolute(directory())
	_prune()
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var safe_name := scene.fight_name.validate_filename().replace(" ", "_")
	path = "%s/%s_%03d_%s.log" % [directory(), stamp, scene.fight_id, safe_name]
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("Kampfprotokoll: %s nicht schreibbar (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	_rolls.clear()
	_watched.clear()
	var dice := GameState.rules.dice
	if not dice.rolled.is_connected(_on_rolled):
		dice.rolled.connect(_on_rolled)
	line("=== Kampf %d „%s“ – Szenario %s, Karte %s ===" % [scene.fight_id, scene.fight_name, scene.scenario_name,  # NO_TRANSLATE
		screen.map_name])
	line("Spielzeit %s, Start %s" % [World.clock.clock_text(), Time.get_datetime_string_from_system(false, true)])
	line("Kampfart %s, Initiative %s, Besonderheit %s, Computerkampf %s" % [
		FightScene.Kind.find_key(screen.fight_kind), FightScene.Initiative.find_key(scene.initiative),
		FightScene.Special.find_key(scene.special), screen.calculating or screen.auto_play])
	snapshot(screen, "Aufstellung")


## Eine Zeile (mit den Würfen seit der letzten Zeile davor)
static func line(text: String) -> void:
	if _file == null:
		return
	if not _rolls.is_empty():
		_file.store_line("    Würfe: " + ", ".join(_rolls))  # NO_TRANSLATE
		_rolls.clear()
	_file.store_line(text)
	_file.flush()


## Meldung oder Zeile des Kampfprotokolls, wie sie auf dem Bildschirm steht
static func shown(where: String, text: String) -> void:
	if _file != null:
		line("  [%s] %s" % [where, NltTexts.plain(text).replace("\n", " ").strip_edges()])


## Aufstellung aller Figuren (Helden und Gegner, auch Nachzügler und Gefallene)
static func snapshot(screen: FightScreen, title: String) -> void:
	if _file == null or screen.battlefield == null:
		return
	line("--- %s (Runde %d) ---" % [title, screen.round_number])  # NO_TRANSLATE
	for group in ["%Heroes", "%Enemies"]:
		for node in screen.battlefield.get_node(group).get_children():
			var figure := node as FightFigure
			if figure == null:
				continue
			_watch(figure)
			_last[figure] = describe(figure)
			line("  " + _last[figure])


## Name einer Figur; leere Heldenplätze heißen nach ihrem Knoten
static func name_of(figure: FightFigure) -> String:
	if figure is FightHeroSlot and (figure as FightHeroSlot).hero == null:
		return "(%s leer)" % figure.name
	return figure.display_name()


## Beginn einer Phase: zuerst die Figuren, die sich seit ihrer letzten Zeile geändert haben, dann wer handelt
static func phase(screen: FightScreen, figure: FightFigure) -> void:
	if _file == null or screen.battlefield == null:
		return
	for group in ["%Heroes", "%Enemies"]:
		for node in screen.battlefield.get_node(group).get_children():
			var other := node as FightFigure
			if other == null:
				continue
			_watch(other)
			var text := describe(other)
			if _last.get(other, "") != text:
				_last[other] = text
				line("  geändert: " + text)  # NO_TRANSLATE
	line("> Phase: %s (BP %d, Phasen übrig %d)" % [name_of(figure), figure.bp, figure.phases])  # NO_TRANSLATE


## Eine Figur in einer Zeile
static func describe(figure: FightFigure) -> String:
	var side := "H" if figure is FightHeroSlot else "G"
	var life := ""
	if figure is FightHeroSlot:
		var hero := (figure as FightHeroSlot).hero
		life = "LE %d/%d AE %d/%d%s" % [hero.life, hero.max_life, hero.astral_energy, hero.max_astral,  # NO_TRANSLATE
			" bewusstlos" if hero.unconscious else ""] if hero != null else "leer"
	elif figure is FightEnemy:
		var enemy := figure as FightEnemy
		life = "LE %d AE %d" % [enemy.life, enemy.astral_energy]  # NO_TRANSLATE
	var states: PackedStringArray = []
	for status in figure.statuses:
		var rounds: int = figure.statuses[status]
		states.append(String(status) if rounds < 0 else "%s(%d)" % [status, rounds])
	return "%s %-18s Feld %s Blick %d | %s | BP %d Phasen %d | %s%s%s%s | Zustände [%s] | Bild %s%s" % [  # NO_TRANSLATE
		side, name_of(figure), figure.cell, figure.facing, life, figure.bp, figure.phases,
		"lebt" if figure.is_alive() else "TOT", "" if figure.visible else " unsichtbar",
		" Nachzügler(%d)" % figure.appear_round if figure.appear_round > 0 else "", " geflohen" if figure.fled else "",  # NO_TRANSLATE
		", ".join(states), figure.animation, " (läuft)" if figure.is_playing() else ""]  # NO_TRANSLATE


## Der Kampf endet: Ergebnis, Grund, letzte Aufstellung
static func end(screen: FightScreen, result_text: String, reason: String) -> void:
	if _file == null:
		return
	snapshot(screen, "Kampfende")
	finish("%s – %s" % [result_text, reason])


static func finish(text: String) -> void:
	if _file == null:
		return
	line("=== Ende: %s ===" % text)  # NO_TRANSLATE
	var dice := GameState.rules.dice
	if dice.rolled.is_connected(_on_rolled):
		dice.rolled.disconnect(_on_rolled)
	for figure in _watched:
		if is_instance_valid(figure):
			if figure.animation_changed.is_connected(_on_animation):
				figure.animation_changed.disconnect(_on_animation)
			if figure.visibility_changed.is_connected(_on_visibility):
				figure.visibility_changed.disconnect(_on_visibility)
	_watched.clear()
	_last.clear()
	_file.close()
	_file = null


static func _watch(figure: FightFigure) -> void:
	if figure in _watched:
		return
	_watched.append(figure)
	figure.animation_changed.connect(_on_animation.bind(figure))
	figure.visibility_changed.connect(_on_visibility.bind(figure))


static func _on_animation(figure: FightFigure) -> void:
	line("    Bild: %s → %s (Feld %s)" % [name_of(figure), figure.animation, figure.cell])


static func _on_visibility(figure: FightFigure) -> void:
	line("    %s: %s (Feld %s)" % [name_of(figure), "sichtbar" if figure.visible else "unsichtbar", figure.cell])


static func _on_rolled(low: int, high: int, value: int) -> void:
	_rolls.append("%d (%d–%d)" % [value, low, high])


## Nur die neuesten Protokolle behalten
static func _prune() -> void:
	var files := Array(DirAccess.get_files_at(directory())).filter(func(f: String) -> bool: return f.ends_with(".log"))
	files.sort()
	while files.size() >= KEEP:
		DirAccess.remove_absolute(directory() + "/" + String(files.pop_front()))
