extends Node
## Testläufer (G0.5): startet jede Prüfszene `tests/Check*.tscn` als eigenen Godot-Prozess
## und fasst die Exitcodes zusammen. Jede Prüfung beendet sich selbst (0 = in Ordnung), keine
## kann eine andere stören. Prüfungen mit `const NEEDS_RENDERING := true` laufen mit echtem
## Rendering, alle anderen headless. `CheckFightScreen` läuft je Gruppe (`GROUPS`) in einem
## frischen Kampf.
##
##     Godot --headless --path godot res://tests/RunTests.tscn                  # alles
##     Godot --headless --path godot res://tests/RunTests.tscn -- --no-fight    # ohne Kampf
##     Godot --headless --path godot res://tests/RunTests.tscn -- --only=CheckConditions,CheckItems
##     Godot --headless --path godot res://tests/RunTests.tscn -- --fight=items,melee
##
## `--only` wählt Prüfszenen nach Namen, `--fight` die Kampfgruppen (ohne Angabe alle). Bei
## einem Fehler zeigt der Läufer das Ende der Ausgabe dieser Prüfung. Exitcode 1, wenn
## eine Prüfung fehlschlägt.
##
## Eine Prüfung ist fehlgeschlagen (G18.2), wenn ihr Exitcode nicht 0 ist, wenn ihre Ausgabe einen Skriptfehler
## enthält (`SCRIPT ERROR`, auch bei Exitcode 0) oder wenn sie nach `TIMEOUT_SECONDS` noch läuft bzw. ihr Skript nicht
## lädt (sie beendet sich dann nie und wird abgebrochen). Eine Prüfszene darf mit `const TIMEOUT_SECONDS := …` mehr
## Zeit verlangen. Die Ausgabe jedes Laufs steht in `user://test_logs/<Name>.log`.

const TESTS_DIR := "res://tests/"
const FIGHT_SCENE := "CheckFightScreen"
## So viele Zeilen der Ausgabe zeigt der Läufer bei einem Fehler
const TAIL_LINES := 15
## Zeitlimit je Prüfung (Sekunden), wenn die Szene keins nennt
const TIMEOUT_SECONDS := 600
## Ordner der Ausgaben je Lauf
const LOG_DIR := "user://test_logs/"
## Zeilen der Ausgabe, die eine Prüfung scheitern lassen, auch wenn sie mit 0 endet
const SCRIPT_ERROR_MARKERS: PackedStringArray = ["SCRIPT ERROR"]
## Nach dem ersten Skriptfehler so lange auf das Ende der Prüfung warten (Sekunden)
const SCRIPT_ERROR_GRACE := 5.0
## Daran erkennt der Läufer, dass die Szene nie anlaufen wird (Skript lädt nicht): sofort abbrechen
const LOAD_FAILURE_MARKERS: PackedStringArray = ["Failed to load script", "Parse Error"]


func _ready() -> void:
	var options := _options()
	var results: Array[Array] = []   # [Name, ok, Sekunden]
	for scene in _scenes():
		var test_name := scene.get_file().get_basename()
		if options.has("only") and test_name not in options.only:
			continue
		var script: Script = _root_script(scene)
		# Ein Skript, das nicht lädt, liefert keine Konstanten; der Lauf zeigt dann den Fehler
		var constants: Dictionary = script.get_script_constant_map() if script != null and script.can_instantiate() else {}
		# Prüfungen auf Abruf (Bot, G18.12) nur, wenn `--only` sie nennt
		if constants.get("ON_DEMAND", false) and not (options.has("only") and test_name in options.only):
			continue
		var rendering: bool = constants.get("NEEDS_RENDERING", false)
		var timeout: float = constants.get("TIMEOUT_SECONDS", TIMEOUT_SECONDS)
		if test_name == FIGHT_SCENE:
			if options.has("no-fight"):
				continue
			var groups: Array = constants.get("GROUPS", [])
			# Lädt das Skript nicht, gibt es keine Gruppen: einmal starten, damit der Fehler als Fehlschlag zählt
			if groups.is_empty():
				results.append(await _run(scene, rendering, [], test_name, timeout))
			for group in groups:
				if options.has("fight") and String(group) not in options.fight:
					continue
				results.append(await _run(scene, rendering, ["--check=%s" % group], "%s:%s" % [test_name, group], timeout))
		else:
			results.append(await _run(scene, rendering, [], test_name, timeout))
	var failed := results.filter(func(result: Array) -> bool: return not result[1])
	print("\n%d Prüfungen, %d fehlgeschlagen" % [results.size(), failed.size()])
	for result in failed:
		print("  FEHLER: ", result[0])
	get_tree().quit(1 if not failed.is_empty() else 0)


## Eine Prüfszene als eigenen Prozess starten; liefert [Name, ok, Sekunden]. Die Ausgabe geht in eine Logdatei
## (`--log-file`), damit der Läufer währenddessen auf die Uhr schauen und abbrechen kann.
func _run(scene: String, rendering: bool, extra: Array, label: String, timeout: float) -> Array:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	var log_path := ProjectSettings.globalize_path(LOG_DIR + label.replace(":", "_") + ".log")
	DirAccess.remove_absolute(log_path)
	var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path])
	if not rendering:
		args.append("--headless")
	args.append(scene)
	if not extra.is_empty():
		args.append("--")
		args.append_array(PackedStringArray(extra))
	var start := Time.get_ticks_msec()
	var pid := OS.create_process(OS.get_executable_path(), args)
	var reason := ""
	while pid > 0 and OS.is_process_running(pid):
		await get_tree().create_timer(0.25).timeout
		if (Time.get_ticks_msec() - start) / 1000.0 > timeout:
			reason = "Zeitüberschreitung nach %d s" % timeout
		elif _contains_any(_read(log_path), LOAD_FAILURE_MARKERS):
			# Lädt das Skript nicht, beendet sich die Szene nie: nicht bis zum Zeitlimit warten
			await get_tree().create_timer(1.0).timeout
			reason = "Skript lädt nicht"
		elif _contains_any(_read(log_path), SCRIPT_ERROR_MARKERS):
			# Ein Skriptfehler lässt die Prüfung ohnehin scheitern, und bricht er ihren Ablauf ab, endet sie nie:
			# kurz nachlaufen lassen (weitere Meldungen), dann abbrechen, falls sie noch läuft
			await get_tree().create_timer(SCRIPT_ERROR_GRACE).timeout
			if OS.is_process_running(pid):
				reason = "Skriptfehler, Prüfung abgebrochen"
			else:
				break
		if not reason.is_empty():
			OS.kill(pid)
			break
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	var output := _read(log_path)
	var code := OS.get_process_exit_code(pid) if pid > 0 and reason.is_empty() else -1
	if pid <= 0:
		reason = "Prozess startet nicht"
	elif reason.is_empty() and code != 0:
		reason = "Exitcode %d" % code
	if reason.is_empty():
		var errors := _lines_with(output, SCRIPT_ERROR_MARKERS)
		if not errors.is_empty():
			reason = "%d Skriptfehler, z. B. %s" % [errors.size(), errors[0].strip_edges()]
	var ok := reason.is_empty()
	print("%-6s %-34s %5.1f s%s" % ["ok" if ok else "FEHLER", label, seconds, "" if ok else "  (%s)" % reason])
	if not ok:
		var lines := output.split("\n")
		for line in lines.slice(maxi(0, lines.size() - TAIL_LINES)):
			print("       | ", line)
	return [label, ok, seconds]


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


static func _contains_any(text: String, markers: PackedStringArray) -> bool:
	return Array(markers).any(func(marker: String) -> bool: return marker in text)


static func _lines_with(text: String, markers: PackedStringArray) -> PackedStringArray:
	var found := PackedStringArray()
	for line in text.split("\n"):
		if _contains_any(line, markers):
			found.append(line)
	return found


## Alle Prüfszenen `Check*.tscn`, alphabetisch
func _scenes() -> Array[String]:
	var scenes: Array[String] = []
	for file in DirAccess.get_files_at(TESTS_DIR):
		if file.begins_with("Check") and file.ends_with(".tscn"):
			scenes.append(TESTS_DIR + file)
	scenes.sort()
	return scenes


## Skript des Wurzelknotens einer Szene, ohne sie zu instanzieren
func _root_script(scene: String) -> Script:
	var state := (load(scene) as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"script":
			return state.get_node_property_value(0, i)
	return null


## Argumente nach `--`: `--no-fight`, `--only=a,b`, `--fight=a,b`
func _options() -> Dictionary:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() > 1:
			options[parts[0]] = parts[1].split(",")
		else:
			options[parts[0]] = true
	return options
