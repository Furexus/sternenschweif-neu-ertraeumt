extends Node
## Einmaliger Pfadläufer (G15.12, Nutzerauftrag 20.11.2026; **nicht** im Standardlauf): jeder Pfad jedes Ereignisses
## und Gesprächs (`EventPathPlan`, jede Kante je Pfad höchstens einmal) läuft einmal durch den echten Ereignis- bzw.
## Gesprächsläufer mit den Regeln des Spiels. Vor jeder Entscheidung stellt der Fahrer (`EventPathDriver`) den Zustand
## her (Gegenstände geben, Werte und Merker setzen, Würfe und Antworten vorgeben); geht das nicht, erzwingt er den
## Ausgang und vermerkt es. Statt der Fenster antwortet eine Prüf-Oberfläche (11 500 Läufe mit echten Fenstern
## dauerten Stunden).
##
## Nach jedem Lauf prüft `StateAudit` die Invarianten; vor jedem Lauf gilt derselbe Ausgangsstand (Startgruppe in
## Kvirasim, leere Welt). Bericht in `user://test_logs/event_paths.txt`: je Ablauf Pfade bestanden / erzwungen /
## abweichend, jeder nicht bestandene Pfad mit seinen Entscheidungen und Notizen des Läufers, dazu die Kanten, die kein
## Pfad erreicht hat. Die Prüfung scheitert nur an Invarianten-Verstößen und Skriptfehlern; „erzwungen“ und
## „abweichend“ sind Befunde zum Durchsehen.
##
##     Godot --headless --path godot res://tests/CheckEventPaths.tscn [-- --only=lowangen.,binge2.B2-9 --limit=50]
##     RunTests -- --only=CheckEventPaths
##
## `--only`: nur Abläufe, deren Kennung mit einem der Teile beginnt; `--limit`: höchstens so viele Pfade je Ablauf.

const CoverageCheck := preload("res://tests/check_event_coverage.gd")
const RunnerCheck := preload("res://tests/check_event_runner.gd")
const REPORT := "user://test_logs/event_paths.txt"
## Auf Abruf (`RunTests -- --only=CheckEventPaths`), nicht im Standardlauf
const ON_DEMAND := true
const TIMEOUT_SECONDS := 7200
const LIST_LIMIT := 20

var _errors := 0
## Geladene Ortsszenen je Karte (Türen, Behälter), mit ihrem Ausgangszustand
var _maps := {}
var _initial := {}
## Wächter: ein Pfad, der länger als `PATH_TIMEOUT_MS` hängt, beendet die Prüfung mit seiner Kennung
const PATH_TIMEOUT_MS := 20000
var _path_label := ""
var _path_started := 0


func _process(_delta: float) -> void:
	if not _path_label.is_empty() and Time.get_ticks_msec() - _path_started > PATH_TIMEOUT_MS:
		print("FEHLER Pfad hängt (über %d s): %s" % [PATH_TIMEOUT_MS / 1000, _path_label])
		get_tree().quit(1)


func _ready() -> void:
	var options := _options()
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members():
		print("Keine Helden exportiert (tools/chr.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var coverage_helper: Node = CoverageCheck.new()
	var helper: Node = RunnerCheck.new()
	Ui.dialogs = RunnerCheck.ScriptedDialogs.new()
	EventRunner.coverage_enabled = true
	EventRunner.coverage.clear()
	var snapshot: Dictionary = helper._snapshot()
	snapshot["groups"] = GameState.groups.map(func(group: Party) -> Array: return [group.members.duplicate(), group.map,
		group.field, group.money_heller])
	snapshot["active_group"] = GameState.active_group
	snapshot["guest"] = GameState.guest
	snapshot["hero_pool"] = GameState.hero_pool.duplicate()
	var audit := StateAudit.new()
	var started := Time.get_ticks_msec()
	var flows: Array = EventCatalog.entries().map(func(entry: EventCatalog.Entry) -> Array: return [entry.path, entry.id, false])
	for pair: Array in coverage_helper._dialog_flows():
		flows.append([pair[0], pair[1], true])
	flows = flows.filter(func(f: Array) -> bool: return _selected(f[1], options.only))
	var totals := {"bestanden": 0, "erzwungen": 0, "abweichend": 0}
	var how_counts := {}
	var reasons := {}
	var lines := PackedStringArray()
	var details := PackedStringArray()
	var violations := PackedStringArray()
	var capped := PackedStringArray()
	var path_total := 0
	for f: Array in flows:
		if options.progress:
			print("       ", f[1])
		var file: EditorFile = load(f[0])
		var place := _place_map(f[0])
		var plan := EventPathPlan.new(file.flow(f[1]), f[2])
		var paths := plan.build()
		if plan.capped:
			capped.append(f[1])
		if options.limit > 0:
			paths = paths.slice(0, options.limit)
		var counts := {"bestanden": 0, "erzwungen": 0, "abweichend": 0}
		var flow_started := Time.get_ticks_msec()
		for i in paths.size():
			var path: Array = paths[i]
			coverage_helper._restore(helper, snapshot)
			_reset_map(place)
			audit.restart_clock()
			audit.check()
			GameState.rules.dice.forced.clear()
			GameState.rules.dice.set_seed(hash(f[1]) + i)
			_path_label = "%s Pfad %d: %s" % [f[1], i + 1, path]
			_path_started = Time.get_ticks_msec()
			var driver := EventPathDriver.new(path, f[1])
			var runner: EventRunner = DialogRunner.new(file, f[1], GameState.active().members[0]) if f[2] \
				else EventRunner.new(file, f[1], GameState.active().members[0])
			runner.ui = driver.ui
			runner.driver = driver
			await runner.run()
			_path_label = ""
			GameState.rules.dice.forced.clear()
			path_total += 1
			var status := driver.status()
			counts[status] += 1
			for step in driver.steps:
				how_counts[step.how] = how_counts.get(step.how, 0) + 1
				if step.how == "erzwungen":
					var why: String = step.get("reason", "")
					reasons[why] = reasons.get(why, 0) + 1
			for problem in audit.check():
				if violations.size() < 500:
					violations.append("%s Pfad %d: %s" % [f[1], i + 1, problem])
			if status != "bestanden":
				details.append(_describe(f[1], i + 1, paths.size(), status, driver, runner))
		if options.progress:
			print("       %s fertig: %.1f s" % [f[1], (Time.get_ticks_msec() - flow_started) / 1000.0])
		for key: String in counts:
			totals[key] += counts[key]
		lines.append("%-28s %5d Pfade: %d bestanden, %d erzwungen, %d abweichend (%.1f s)" % [f[1], paths.size(),
			counts.bestanden, counts.erzwungen, counts.abweichend, (Time.get_ticks_msec() - flow_started) / 1000.0])
	EventRunner.coverage_enabled = false
	EventConditions.travel_override = {}
	EventLocation.map_override = null
	@warning_ignore("integer_division")
	var seconds := (Time.get_ticks_msec() - started) / 1000
	var summary := "%d Abläufe, %d Pfade in %d s: %d bestanden, %d erzwungen, %d abweichend; Entscheidungen %s" % [
		flows.size(), path_total, seconds, totals.bestanden, totals.erzwungen, totals.abweichend, how_counts]
	print("       " + summary)
	var missing := _missing_edges(coverage_helper, flows)
	_write_report(summary, lines, details, missing, capped, violations, reasons)
	print("       Bericht: %s" % ProjectSettings.globalize_path(REPORT))
	_expect(capped.is_empty(), "jeder Ablauf vollständig aufgezählt%s" % ("" if capped.is_empty() else ": " + ", ".join(capped)))
	_expect(violations.is_empty(), "Invarianten nach jedem Lauf%s" % ("" if violations.is_empty() else
		": %d Verstöße, z. B.\n         %s" % [violations.size(), "\n         ".join(violations.slice(0, LIST_LIMIT))]))
	coverage_helper._restore(helper, snapshot)
	helper.free()
	coverage_helper.free()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Die Ortsszene der Ereignisdatei laden (einmal je Karte) und als Karte der Ereignisse vorgeben; "" = keine
func _place_map(path: String) -> String:
	var places: PackedStringArray = GameContent.active().file_places.get(path.get_file().get_basename(), PackedStringArray())
	var place := places[0] if not places.is_empty() else ""
	if place.is_empty() or not ResourceLoader.exists(MapLoader.location_path(place)):
		EventLocation.map_override = null
		return ""
	if not _maps.has(place):
		var map := (load(MapLoader.location_path(place)) as PackedScene).instantiate() as MapLoader
		add_child(map)
		_maps[place] = map
		var doors := {}
		for door in map.doors():
			doors[door] = door.state
		var stashes := {}
		for stash: Stash in _stashes(map):
			stashes[stash] = stash.contents.map(func(s: ItemStack) -> ItemStack: return s.duplicate() if s != null else null)
		_initial[place] = {"doors": doors, "stashes": stashes}
	EventLocation.map_override = _maps[place]
	return place


## Türen und Behälter der Ortsszene auf den Ausgangszustand, die Gruppe auf diese Karte
func _reset_map(place: String) -> void:
	if place.is_empty():
		return
	GameState.active().map = place
	var initial: Dictionary = _initial[place]
	for door: Door in initial.doors:
		door.state = initial.doors[door]
		door.attempts = 0
	for stash: Stash in initial.stashes:
		stash.contents.assign((initial.stashes[stash] as Array).map(func(s: Variant) -> Variant:
			return (s as ItemStack).duplicate() if s != null else null))
		stash.taken = false


static func _stashes(map: MapLoader) -> Array:
	var found: Array = []
	for objects: Array in map._objects.values():
		for object: FieldObject in objects:
			if object is Stash:
				found.append(object)
	return found


func _describe(flow_id: String, number: int, total: int, status: String, driver: EventPathDriver,
		runner: EventRunner) -> String:
	var steps := PackedStringArray()
	for step in driver.steps:
		var mark := "" if step.how == "hergestellt" else " [%s]" % step.how
		steps.append("%s→%s%s" % [step.node, step.wanted, mark])
	var planned := PackedStringArray()
	for decision: Array in driver.plan:
		planned.append("%s→%s" % decision)
	var text := "%s Pfad %d/%d %s\n    Plan: %s\n    Lauf: %s" % [flow_id, number, total, status, ", ".join(planned),
		", ".join(steps)]
	if not runner.notes.is_empty():
		text += "\n    Notizen: " + " | ".join(runner.notes.slice(0, 6))
	return text


## Kanten der gewählten Abläufe, die kein Pfad erreicht hat
func _missing_edges(coverage_helper: Node, flows: Array) -> PackedStringArray:
	var missing := PackedStringArray()
	var edges: Dictionary = coverage_helper._edges(flows.map(func(f: Array) -> Array: return [f[0], f[1]]))
	for key: String in edges:
		if not EventRunner.coverage.has(key):
			missing.append(key)
	return missing


func _write_report(summary: String, lines: PackedStringArray, details: PackedStringArray, missing: PackedStringArray,
		capped: PackedStringArray, violations: PackedStringArray, reasons: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT.get_base_dir()))
	var out := FileAccess.open(REPORT, FileAccess.WRITE)
	if out == null:
		return
	out.store_line("Pfadläufer (G15.12): " + summary)
	out.store_line("bestanden = Zustand hergestellt, das Ereignis entschied selbst; erzwungen = mindestens eine Entscheidung "
		+ "ließ sich nicht herstellen, der Lauf ging über den geplanten Ausgang weiter; abweichend = ein anderer Knoten "
		+ "kam als geplant (Ablauf dort weiter ohne Plan) oder der Plan wurde nicht zu Ende gelaufen")
	out.store_line("")
	out.store_line("== Erzwungene Entscheidungen nach Grund")
	var keys := reasons.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return reasons[a] > reasons[b])
	for key: String in keys:
		out.store_line("%6d  %s" % [reasons[key], key])
	out.store_line("")
	out.store_line("== Abläufe")
	out.store_string("\n".join(lines) + "\n\n")
	out.store_line("== Nicht bestandene Pfade (%d)" % details.size())
	out.store_string("\n".join(details) + "\n\n")
	out.store_line("== Kanten ohne Pfad (%d)" % missing.size())
	out.store_string("\n".join(missing) + "\n\n")
	if not capped.is_empty():
		out.store_line("== Abläufe über der Pfadgrenze: " + ", ".join(capped))
	if not violations.is_empty():
		out.store_line("== Invarianten")
		out.store_string("\n".join(violations) + "\n")


func _options() -> Dictionary:
	var options := {"only": PackedStringArray(), "limit": 0, "progress": false}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			options.only = arg.substr(7).split(",", false)
		elif arg == "--progress":
			options.progress = true
		elif arg.begins_with("--limit="):
			options.limit = int(arg.substr(8))
	return options


static func _selected(flow_id: String, only: PackedStringArray) -> bool:
	if only.is_empty():
		return true
	for prefix in only:
		if flow_id.begins_with(prefix):
			return true
	return false


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
