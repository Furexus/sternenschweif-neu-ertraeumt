class_name EventFlowNodes
extends RefCounted
## Ablaufknoten des Ereignisläufers: `start`, `end`, `jump`, `comment`, `if`, `switch`, `random`,
## `sequence`, `wait` (README „Knotentypen“). Die Auslöser am Start (`trigger`: Chance, verdeckte
## Probe) wertet der Auslöser aus (G6.5), nicht der Lauf.

## Ordner der Editor-Dateien je Endung
const DIRS := {"devt": "res://data/dsa/events/", "dtlk": "res://data/dsa/dialogs/",
	"evt": "res://data/events/", "tlk": "res://data/dialogs/"}


func handlers() -> Dictionary:
	return {"start": _out, "comment": _out, "end": _end, "jump": _jump, "if": _if, "switch": _switch,
		"random": _random, "sequence": _sequence, "wait": _wait}


func _out(_runner: EventRunner, _id: String, _node: Dictionary) -> String:
	return "out"


func _end(runner: EventRunner, _id: String, node: Dictionary) -> String:
	runner.finish(node.get("result", EventRunner.DONE))
	return ""


## Sprung in ein anderes Ereignis; mit `return` wie ein Unterprogramm, danach weiter über „out“
func _jump(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var file_name: String = node.get("file", "") if node.get("file") is String else ""
	var path: String = DIRS.get(file_name.get_extension(), "") + file_name if not file_name.is_empty() else ""
	if node.get("return", false):
		await runner.call_flow(node.get("event", ""), path, _id)
		return "out"
	runner.jump(node.get("event", ""), path)
	return ""


func _if(runner: EventRunner, id: String, node: Dictionary) -> String:
	if EventConditions.test(runner, node):
		return "true"
	if runner.force_start and runner.next_of(node, "false").is_empty():
		runner.note("%s: Bedingung erzwungen" % id)
		return "true"
	if runner.next_of(node, "false").is_empty():
		var failed: Array = node.get("conditions", []).filter(func(condition: Dictionary) -> bool:
			return not EventConditions.condition_holds(runner, condition))
		runner.note("%s: Bedingung nicht erfüllt, Ende (%s; Ort der Gruppe %s)" % [id,
			", ".join(failed.map(func(condition: Dictionary) -> String: return JSON.stringify(condition))),
			MapLoader.place_of(GameState.active().map)])
	return "false"


func _switch(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var value := ""
	match node.get("dimension", ""):
		"time_of_day":
			value = EventConditions.time_of_day(World.clock.hour())
		"season":
			value = EventConditions.SEASONS[GameState.rules.calendar.season(World.clock)]
		"month":
			value = str(World.clock.month)
		"weather":
			value = str(World.weather.level())
		"landscape":
			value = EventConditions.travel_landscape()
		"travel_heading":
			value = TravelMode.active.travel_heading() if TravelMode.active != null \
				else str(EventConditions.travel_override.get("heading", ""))
		_:
			runner.note("Weiche %s gilt erst mit der Reise (G10)" % node.get("dimension"))
	return value if node.get("next", {}).has(value) else "else"


func _random(runner: EventRunner, id: String, node: Dictionary) -> String:
	var dice := GameState.rules.dice
	if node.get("mode", "once") == "once":
		var roll := dice.about(I18n.t("Ereignis %s: Zufall") % RollLog.event_name(runner.flow)).between(1, 100)
		var sum := 0
		for branch: Dictionary in node.get("branches", []):
			sum += EventFormula.evaluate(runner, branch.get("percent", 0))
			if roll <= sum:
				return branch.id
		return "else"
	# je Held würfeln: Treffer und Fehlschläge mit eigenem Unterablauf
	var percent := EventFormula.evaluate(runner, node.get("percent", 0))
	return await _random_loop(runner, id, node, percent, runner.available_heroes(), [], [])


## Nach dem Laden: „je Held würfeln“ mit den übrigen Helden und den bisherigen Treffern fortsetzen
func continue_random(runner: EventRunner, frame: Dictionary) -> String:
	var id := str(frame.get("node", ""))
	return await _random_loop(runner, id, runner.flow.node(id), int(frame.get("percent", 0)), frame.get("left", []),
		frame.get("hits", []), frame.get("misses", []))


func _random_loop(runner: EventRunner, id: String, node: Dictionary, percent: int, heroes: Array, hits_before: Array,
		misses_before: Array) -> String:
	var dice := GameState.rules.dice
	var hits: Array[Hero] = []
	var misses: Array[Hero] = []
	hits.assign(hits_before.filter(func(hero: Variant) -> bool: return hero is Hero))
	misses.assign(misses_before.filter(func(hero: Variant) -> bool: return hero is Hero))
	var frame := runner.push_frame({"type": "random_each", "node": id, "percent": percent, "left": [], "hits": hits,
		"misses": misses})
	for i in heroes.size():
		var hero := heroes[i] as Hero
		if hero == null:
			continue
		var hit := dice.about(I18n.t("Ereignis %s, %s") % [RollLog.event_name(runner.flow), hero.character_name], percent).between(1, 100) <= percent
		(hits if hit else misses).append(hero)
		runner.heroes[id] = hero
		frame.left = heroes.slice(i + 1)
		if await runner.run_port(node, "hit" if hit else "miss"):
			runner.pop_frame()
			return ""
	runner.pop_frame()
	runner.heroes.erase(id)
	runner.hero_lists[id + ".hit"] = hits
	runner.hero_lists[id + ".miss"] = misses
	if misses.is_empty() and not hits.is_empty():
		return "all_hit"
	return "all_miss" if hits.is_empty() else "after"


func _sequence(runner: EventRunner, id: String, node: Dictionary) -> String:
	var branches: Array = node.get("branches", [])
	if branches.is_empty():
		return ""
	var key := StringName("%s/%s" % [runner.flow.id, id])
	var counts := GameState.world.sequence_counts
	var reached: int = counts.get(key, 0)
	var index := reached % branches.size() if node.get("after_last") == "loop" else mini(reached, branches.size() - 1)
	if not branches[index].get("stay", false):
		counts[key] = reached + 1
	return branches[index].id


func _wait(runner: EventRunner, _id: String, node: Dictionary) -> String:
	return "interrupt" if await runner.ui.wait(float(node.get("seconds", 1.0))) else "timeout"
