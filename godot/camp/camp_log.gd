class_name CampLog
extends RefCounted
## Protokoll des Wildnislagers (Debug): vom Aufschlagen bis zum Verlassen alle Zustände (vor dem Schlafen,
## beim Verlassen), jede Entscheidung mit ihrer Chance und jeder Wurf (`Dice.rolled`). Es geht in die
## Debug-Konsole und nach `user://logs/camp.log` (%APPDATA%\Sternenschweif\logs\camp.log).
##
## Standard: an, und die Datei wird beim ersten Lager nach dem Programmstart überschrieben, alle weiteren
## Lager dieser Sitzung werden angehängt (Nutzerentscheidung 28.10.2026). Debug-Befehl `camplog on|off|
## overwrite|append`.

const PATH := "user://logs/camp.log"
## Prüfszenen (`res://tests/…`) schreiben hierhin, damit das Protokoll des Spielers erhalten bleibt
const TEST_PATH := "user://test_logs/camp.log"

## Die Datei
static var path := default_path()
## Protokoll an
static var enabled := true
## Beim ersten Lager der Sitzung neu beginnen (sonst immer anhängen)
static var overwrite := true

## Ein Lager läuft und wird protokolliert
static var _active := false
## In dieser Sitzung schon geschrieben (danach wird angehängt)
static var _started := false
## Würfe seit der letzten Zeile
static var _rolls: PackedStringArray = []


## `PATH`, in Prüfszenen `TEST_PATH`
static func default_path() -> String:
	var test_scene := Array(OS.get_cmdline_args()).any(func(arg: String) -> bool: return arg.begins_with("res://tests/"))
	return TEST_PATH if test_scene else PATH


## Neu beginnen wie nach dem Programmstart (Prüfläufe)
static func restart(new_path: String) -> void:
	path = new_path
	_started = false


## Das Lager beginnt (bzw. geht nach einem Kampf weiter): ab jetzt Würfe mitschreiben
static func begin(title: String) -> void:
	if not enabled:
		return
	if not _active:
		GameState.rules.dice.rolled.connect(_on_rolled)
	_active = true
	_rolls.clear()
	line("")
	line("=== %s – %s, %s ===" % [title, World.clock.clock_text(), Time.get_datetime_string_from_system(false, true)])


## Das Lager endet (Weiterreise, Kampf, Spielende)
static func end(title: String) -> void:
	if not _active:
		return
	line("=== %s ===" % title)
	GameState.rules.dice.rolled.disconnect(_on_rolled)
	_active = false


static func is_active() -> bool:
	return _active


## Eine Zeile; offene Würfe kommen davor
static func line(text: String) -> void:
	if not _active:
		return
	_flush_rolls()
	_write(text)


## Eine Entscheidung mit ihrer Chance (0–1, < 0 = keine Angabe) und den Würfen, die dafür gefallen sind
static func decision(text: String, chance := -1.0) -> void:
	if not _active:
		return
	var parts: PackedStringArray = [text]
	if chance >= 0.0:
		parts.append("Chance %s" % percent(chance))
	if not _rolls.is_empty():
		parts.append("Würfe: " + ", ".join(_rolls))
		_rolls.clear()
	_write(" — ".join(parts))


static func percent(chance: float) -> String:
	return ("%.1f %%" % (chance * 100.0)).replace(".0 %", " %")


static func _on_rolled(low: int, high: int, value: int) -> void:
	_rolls.append(("W%d = %d" if low == 1 else "%d–%d = %d") % ([high, value] if low == 1 else [low, high, value]))


static func _flush_rolls() -> void:
	if _rolls.is_empty():
		return
	var text := "  weitere Würfe (Wetter, Zeitgeber, Krankheiten …): " + ", ".join(_rolls)
	_rolls.clear()
	_write(text)


static func _write(text: String) -> void:
	DebugConsole.print_line(text)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var fresh := overwrite and not _started
	var file := FileAccess.open(path, FileAccess.WRITE if fresh or not FileAccess.file_exists(path) else FileAccess.READ_WRITE)
	if file == null:
		return
	_started = true
	file.seek_end()
	file.store_line(text)


## Debug-Befehl `camplog [on|off|overwrite|append]`
static func command(args: String) -> String:
	match args.strip_edges():
		"on":
			enabled = true
		"off":
			enabled = false
		"overwrite":
			overwrite = true
		"append":
			overwrite = false
	return "Lagerprotokoll %s, %s – %s" % ["an" if enabled else "aus",
		"je Programmstart neu" if overwrite else "wird immer angehängt", ProjectSettings.globalize_path(path)]
