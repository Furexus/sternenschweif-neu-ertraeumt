extends Node
## Kantenabdeckung der Ereignisse und Gespräche (G18.2, Code-Durchsicht §7 Stufe 1): Jedes DSA-Ereignis und jedes
## Gespräch (`DialogRunner`, erbt die Zählung) läuft mehrmals mit
## zufälligen Antworten, Zahlen, Kampfausgängen und Würfen (fester Seed je Lauf), bis `STALE_RUNS` Läufe hintereinander
## keine neue Kante mehr bringen (höchstens `MAX_RUNS`). Ab dem zweiten Lauf setzt die Prüfung die Bedingungen des
## Ablaufs zufällig (Merker 0/1, Zähler um ihren Vergleichswert, abgefragte Gegenstände im Gepäck, Geld). Eine Kante ist ein Ausgang eines Knotens mit Ziel
## („Ereignis|Knoten|Ausgang“, `EventRunner.coverage`). Nach jedem Lauf prüft `StateAudit` die Invarianten (Stufe 2),
## am Ende einmal der Speichern-Laden-Vergleich.
##
## Ergebnis: Anteil der erreichten Kanten und die Liste der nie erreichten in `user://test_logs/event_coverage.txt`
## (Merkerbedingungen, die der Lauf nicht setzt, Zweige für seltene Lagen, tote Zweige des Originals). Die Prüfung
## scheitert, wenn die Abdeckung unter `MIN_COVERAGE` fällt, eine Invariante verletzt ist oder der Vergleich
## Unterschiede findet.
##
##     Godot --headless --path godot res://tests/CheckEventCoverage.tscn

const RunnerCheck := preload("res://tests/check_event_runner.gd")
const REPORT := "user://test_logs/event_coverage.txt"
const MAX_RUNS := 30
const STALE_RUNS := 6
## Untergrenzen der Abdeckung (Anteil der Kanten) für Ereignisse und Gespräche; bei Verbesserungen anheben, damit
## nichts zurückfällt
## (44,5 % seit 14.12.2026: die neuen Zweige in B7-4/B7-8/B7-9/B7-12 und FN1-11 erreicht der Zufall kaum, 44,9 %;
## 43,5 % seit 15.12.2026: die Zauberzweige von A97 brauchen einen Zaubernden mit genug AE, 43,9 %;
## 42,5 % seit 15.12.2026: Geister rufen, Sturmgebrüll und die Irrlichter (2 %) kommen im Zufall kaum vor, 43,1 %)
## 41,5 % seit 19.12.2026: die eigenen Reiseereignisse (Kamin, Verfolger, Nordhag …) haben viele Kanten hinter
## Proben, die der Zufall selten trifft (42,1 %; jeder Pfad läuft im Pfadläufer CheckEventPaths)
## 41 % seit 22.12.2026: ebenso die Ideen AS-1 … FZ-5 (41,4 %; ihre 808 Pfade laufen im Pfadläufer ohne Abweichung)
## 39 % seit 22.12.2026: Zauberzweige bei Orkpatrouille, Reh und Felssturz stehen in über dreißig Reiseabschnitten; seither
## bringt die Prüfung den Helden die abgefragten Zauber bei (39,4 %; jeder Pfad läuft im Pfadläufer)
const MIN_COVERAGE := 0.39
const MIN_DIALOG_COVERAGE := 0.26
## Der Lauf dauert einige Minuten
const TIMEOUT_SECONDS := 1800
## So viele Verstöße nennt die Ausgabe einzeln
const LIST_LIMIT := 20

var _errors := 0


## Antwortet zufällig: Auswahl, Zahl, Held, Kampfausgang
class RandomUi extends RunnerCheck.ScriptedUi:
	var rng := RandomNumberGenerator.new()

	func show_text(title: String, text: String, image: Dictionary, options: Array, cancelable: bool) -> int:
		if not options.is_empty():
			answers = [rng.randi_range(0, options.size() - 1)]
		return super(title, text, image, options, cancelable)

	func ask_number(_text: String, minimum: int, maximum: int) -> int:
		return rng.randi_range(minimum, maxi(minimum, mini(maximum, minimum + 100)))

	func choose_heroes(_title: String, candidates: Array[Hero], _maximum: int) -> Array[Hero]:
		var chosen: Array[Hero] = []
		if not candidates.is_empty():
			chosen.append(candidates[rng.randi_range(0, candidates.size() - 1)])
		return chosen

	func fight(fight_number: int, limit := 0, extra := {}) -> String:
		fight_port = ["won", "fled", "lost"][rng.randi_range(0, 2)]
		return super(fight_number, limit, extra)


func _ready() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members():
		print("Keine Helden exportiert (tools/chr.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var helper: Node = RunnerCheck.new()
	Ui.dialogs = RunnerCheck.ScriptedDialogs.new()
	EventRunner.coverage_enabled = true
	EventRunner.coverage.clear()
	var snapshot: Dictionary = helper._snapshot()
	# Ereignisse teilen Gruppen (Kobold in Binge 3) oder nehmen Gäste auf: alle Gruppen mit zurücksetzen
	snapshot["groups"] = GameState.groups.map(func(group: Party) -> Array: return [group.members.duplicate(), group.map,
		group.field, group.money_heller])
	snapshot["active_group"] = GameState.active_group
	snapshot["guest"] = GameState.guest
	snapshot["hero_pool"] = GameState.hero_pool.duplicate()
	var audit := StateAudit.new()
	var violations := PackedStringArray()
	var started := Time.get_ticks_msec()
	var events: Array = EventCatalog.entries().map(func(entry: EventCatalog.Entry) -> Array: return [entry.path, entry.id])
	var event_edges := _edges(events)
	var runs := await _play(events, false, helper, snapshot, audit, violations)
	var dialogs := _dialog_flows()
	var dialog_edges := _edges(dialogs)
	runs += await _play(dialogs, true, helper, snapshot, audit, violations)
	EventRunner.coverage_enabled = false
	@warning_ignore("integer_division")
	print("       %d Läufe, %d s" % [runs, (Time.get_ticks_msec() - started) / 1000])
	var lines := PackedStringArray()
	for pair in [["Ereignisse", event_edges, MIN_COVERAGE], ["Gespräche", dialog_edges, MIN_DIALOG_COVERAGE]]:
		var edges: Dictionary = pair[1]
		var missing := PackedStringArray()
		for key: String in edges:
			if not EventRunner.coverage.has(key):
				missing.append(key)
		var reached := edges.size() - missing.size()
		var share := reached / float(maxi(edges.size(), 1))
		lines.append("%s: %d von %d Kanten erreicht" % [pair[0], reached, edges.size()])
		lines.append_array(missing)
		lines.append("")
		_expect(share >= pair[2], "Kantenabdeckung %s %.1f %% (%d von %d; Untergrenze %.1f %%)" % [pair[0], share * 100.0,
			reached, edges.size(), pair[2] * 100.0])
	_write_report(lines)
	print("       nie erreichte Kanten: %s" % ProjectSettings.globalize_path(REPORT))
	_expect(violations.is_empty(), "Invarianten nach jedem Lauf%s" % (
		"" if violations.is_empty() else ": %d Verstöße, z. B.\n         %s" % [violations.size(),
			"\n         ".join(violations.slice(0, LIST_LIMIT))]))
	_restore(helper, snapshot)
	var diffs := StateAudit.roundtrip()
	_expect(diffs.is_empty(), "Speichern und Laden ergeben denselben Stand%s" % (
		"" if diffs.is_empty() else ": " + "; ".join(diffs)))
	helper.free()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Jedes Ablauf-Paar [Pfad, Kennung] mehrmals spielen, bis keine neue Kante mehr kommt; liefert die Zahl der Läufe
func _play(flows: Array, dialog: bool, helper: Node, snapshot: Dictionary, audit: StateAudit,
		violations: PackedStringArray) -> int:
	var runs := 0
	for pair: Array in flows:
		var stale := 0
		for run in MAX_RUNS:
			_restore(helper, snapshot)
			audit.restart_clock()
			audit.check()
			var before := EventRunner.coverage.size()
			var ui := RandomUi.new()
			ui.rng.seed = hash(pair[1]) + run * 7919
			ui.patience = 40
			GameState.rules.dice.set_seed(hash(pair[1]) + run)
			var file: EditorFile = load(pair[0])
			if run > 0:
				_vary_conditions(file.flow(pair[1]), ui.rng)
			var runner: EventRunner = DialogRunner.new(file, pair[1], GameState.active().members[0]) if dialog \
				else EventRunner.new(file, pair[1], GameState.active().members[0])
			runner.ui = ui
			await runner.run()
			runs += 1
			for problem in audit.check():
				if violations.size() < 200:
					violations.append("%s (Lauf %d): %s" % [pair[1], run, problem])
			stale = stale + 1 if EventRunner.coverage.size() == before else 0
			if stale >= STALE_RUNS:
				break
	return runs


## Bedingungen des Ablaufs zufällig erfüllen oder brechen (`if`-Knoten und Bedingungen an Antworten und Startknoten)
func _vary_conditions(flow: EditorFlow, rng: RandomNumberGenerator) -> void:
	if flow == null:
		return
	var hero: Hero = GameState.active().members[0]
	var conditions: Array = []
	_collect_conditions(flow.nodes, conditions)
	for c: Dictionary in conditions:
		match c.get("kind"):
			"flag":
				GameState.world.set_flag(StringName(c.flag), rng.randi_range(0, 1))
			"counter":
				if not String(c.counter).begins_with("tmp_") and (c.get("value") is int or c.get("value") is float):
					GameState.world.set_flag(StringName(c.counter), maxi(0, int(c.value) + rng.randi_range(-1, 1)))
			"item":
				for term: Variant in c.get("query", {}).get("terms", []):
					if term is Dictionary and term.has("item") and rng.randi_range(0, 1) == 1:
						var item := Database.item(int(term.item))
						var wanted := maxi(1, int(term.get("count", 1)))
						if item != null and item.stackable:
							hero.add_to_backpack(item, wanted)
						elif item != null:
							for i in wanted:
								hero.add_to_backpack(item)
			"engine":
				if c.get("name") in ["spell_castable", "spell_known"] and rng.randi_range(0, 3) > 0:
					_teach(int(c.args[0]), rng)
			"money":
				GameState.active().money_heller = [0, 50, 5000, 100000][rng.randi_range(0, 3)]


## Den abgefragten Zauber einem Zauberkundigen der Gruppe beibringen, mit reichlich oder knapp genug Astralenergie
func _teach(number: int, rng: RandomNumberGenerator) -> void:
	var spell := Database.spell_by_number(number)
	var casters := GameState.active_heroes().filter(func(hero: Hero) -> bool: return hero.is_spellcaster())
	if spell == null or casters.is_empty():
		return
	var caster: Hero = casters[rng.randi_range(0, casters.size() - 1)]
	caster.spells[spell.spell_name] = 10
	caster.max_astral = maxi(caster.max_astral, 60)
	caster.astral_energy = [caster.max_astral, caster.max_astral, 3][rng.randi_range(0, 2)]


static func _collect_conditions(value: Variant, out: Array) -> void:
	if value is Dictionary:
		if value.get("kind") is String and value.has("value"):
			out.append(value)
		for child: Variant in value.values():
			_collect_conditions(child, out)
	elif value is Array:
		for child: Variant in value:
			_collect_conditions(child, out)


## Zustand vor dem Lauf: die aktive Gruppe mit ihren Helden (`CheckEventRunner._restore`), dazu alle Gruppen und der Gast
func _restore(helper: Node, snapshot: Dictionary) -> void:
	for i in GameState.groups.size():
		var saved: Array = snapshot.groups[i]
		var group: Party = GameState.groups[i]
		group.members.assign(saved[0])
		group.map = saved[1]
		group.field = saved[2]
		group.money_heller = saved[3]
	GameState.active_group = snapshot.active_group
	GameState.guest = snapshot.guest
	GameState.hero_pool.assign(snapshot.hero_pool)
	helper._restore(snapshot)


## Alle Gespräche der DSA-Dateien als [Pfad, Kennung]
func _dialog_flows() -> Array:
	var flows := []
	var dir := GameContent.active().dialog_dirs[0]
	for file_name in DirAccess.get_files_at(dir):
		if file_name.get_extension() != "dtlk":
			continue
		var file: EditorFile = load(dir + file_name)
		for flow_id: String in file.flows:
			flows.append([dir + file_name, flow_id])
	return flows


## Kanten der Abläufe: Ausgänge mit Ziel, je „Ablauf|Knoten|Ausgang“
func _edges(flows: Array) -> Dictionary:
	var edges := {}
	for pair: Array in flows:
		var flow: EditorFlow = (load(pair[0]) as EditorFile).flow(pair[1])
		if flow == null:
			continue
		for node_id: String in flow.nodes:
			var next: Variant = flow.nodes[node_id].get("next", {})
			if not next is Dictionary:
				continue
			for port: String in next:
				if next[port] is String and not String(next[port]).is_empty():
					edges["%s|%s|%s" % [flow.id, node_id, port]] = true
	return edges


func _write_report(lines: PackedStringArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT.get_base_dir()))
	var out := FileAccess.open(REPORT, FileAccess.WRITE)
	if out != null:
		out.store_string("\n".join(lines))


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
