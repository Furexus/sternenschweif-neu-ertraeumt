class_name EventPathDriver
extends RefCounted
## Fahrer des einmaligen Pfadläufers (G15.12 b): hängt am `EventRunner` (`driver`) und führt einen Lauf über einen
## Pfad aus `EventPathPlan`. Vor jeder geplanten Entscheidung stellt er den Zustand so her, dass das Ereignis von
## selbst den gewünschten Ausgang nimmt:
##
## - Bedingungen (`if`, Voraussetzungen von Antworten und Themen): Merker, Zähler, Geld, Götterstimmung, Gruppen-
##   merkmal, Gesprächsthema, Gegenstände (geben bzw. abnehmen), Heldenwerte AP/LE/AE
## - Proben: Würfe vorgeben (`Dice.forced`: 2 = gelingt, 20 = misslingt, 1 = kritisch)
## - Zufall: Wurf vorgeben; `sequence`: Besuchszahl setzen
## - Antworten, Zahlen, Texte, Warten, Kampfausgang: über die Prüf-Oberfläche (`PathUi`)
## - Gegenstand da/fehlt (`remove_item`, `item_effect`, `has_item`): geben bzw. abnehmen
##
## Gelingt das nicht, **erzwingt** er den Ausgang (der Lauf geht über den gewünschten Ausgang weiter) und vermerkt
## es. Jede Entscheidung landet im Protokoll `steps` als {node, wanted, got, how}: how = "hergestellt" (Zustand
## vorbereitet, das Ereignis entschied selbst so), "erzwungen", "frei" (nicht im Plan, z. B. nach dem Ende des Plans
## oder in einem aufgerufenen fremden Ablauf). `derailed`: ein anderer Knoten kam als geplant.

const RunnerCheck := preload("res://tests/check_event_runner.gd")
const NO_ANSWER := -2
const ROLL_PASS := 2
const ROLL_FAIL := 20
const ROLL_CRIT := 1
## So oft wiederholt der Fahrer eine Entscheidung in Unterabläufen (je Held einmal)
const MAX_REPEATS := 6
## Nach so vielen Knoten bricht der Fahrer einen Lauf ab (Menüschleifen nach dem Ende des Plans)
const MAX_NODES := 3000


## Prüf-Oberfläche: Antworten und Eingaben kommen vom Fahrer
class PathUi extends RunnerCheck.ScriptedUi:
	var driver: EventPathDriver

	func show_text(title: String, text: String, image: Dictionary, options: Array, cancelable: bool) -> int:
		if not options.is_empty() and driver.pending_answer != NO_ANSWER:
			answers = [driver.pending_answer]
			driver.pending_answer = NO_ANSWER
		return super(title, text, image, options, cancelable)

	func ask_number(text: String, minimum: int, maximum: int) -> int:
		if driver.pending_number != null:
			var value: int = driver.pending_number
			driver.pending_number = null
			return value
		return super(text, minimum, maximum)

	func ask_text(text: String, max_length: int) -> Variant:
		if driver.text_set:
			return driver.pending_text
		return super(text, max_length)

	func wait(_seconds: float) -> bool:
		return driver.pending_interrupt


var plan: Array = []
var flow_id := ""
var index := 0
var steps: Array[Dictionary] = []
var derailed := false
var pending_answer := NO_ANSWER
var pending_number: Variant = null
var pending_text: Variant = null
var text_set := false
var pending_interrupt := false
var ui: PathUi
## Zuletzt gewollter Ausgang je Knoten (Wiederholungen in Unterabläufen je Held)
var _chosen := {}
var _repeats := {}
var _repeating := false
var _current := {}
## Helden, die nur für eine Heldenwahl bewusstlos sind
var _fainted: Array[Hero] = []
var _topic_asked := false
var _nodes := 0
## Lauf wegen der Knotengrenze abgebrochen
var looped := false


func _init(path: Array, flow: String) -> void:
	EventConditions.travel_override = {}
	plan = path
	flow_id = flow
	ui = PathUi.new()
	ui.driver = self
	ui.patience = 80


## Status des Laufs: bestanden, erzwungen, abweichend
func status() -> String:
	if derailed or index < plan.size():
		return "abweichend"
	for step in steps:
		if step.how == "erzwungen":
			return "erzwungen"
	return "bestanden"


# --- Haken im Läufer -------------------------------------------------------------------------------------------------

## Vor einem Knoten; ein Ausgang zurück = Handler überspringen und so weiter
func before_node(runner: EventRunner, id: String, node: Dictionary) -> String:
	_nodes += 1
	if _nodes > MAX_NODES and not looped:
		looped = true
		runner.note("Pfadläufer: Abbruch nach %d Knoten (Schleife nach dem Ende des Plans)" % MAX_NODES)
		runner.finish(EventRunner.ABORT)
		return ""
	var decision_id := id
	var decision := node
	var via_text := false
	if node.get("type") == "text":
		var next_id := String(node.get("next", {}).get("out", "")) if node.get("next", {}).get("out") is String else ""
		var choice: Dictionary = runner.flow.node(next_id) if not next_id.is_empty() else {}
		if choice.get("type") != "mc":
			return ""
		decision_id = next_id
		decision = choice
		via_text = true
	elif node.get("type") == "each_hero":
		# der Unterablauf läuft nur mit einem passenden Helden (der Plan rechnet mit mindestens einem Durchlauf)
		if runner.flow != null and runner.flow.id == flow_id and not derailed:
			Solver.hero_for(runner, node)
		return ""
	elif not EventPathPlan.is_decision(node):
		return ""
	var wanted := _wanted(runner, decision_id)
	if wanted.is_empty():
		return ""
	_current = {"node": decision_id, "wanted": wanted, "how": "hergestellt", "via_text": via_text, "decision": decision,
		"repeat": _repeating, "text": id}
	var skip := _prepare(runner, decision_id, decision, wanted)
	if not skip.is_empty():
		_current.how = "erzwungen"
	return skip


## Nach einem Knoten: tatsächlicher Ausgang; weicht er ab, gilt der gewollte (erzwungen)
func after_node(_runner: EventRunner, id: String, node: Dictionary, port: String) -> String:
	if _current.is_empty() or (_current.node != id and not _current.via_text):
		return port
	var current := _current
	_current = {}
	for hero in _fainted:
		hero.unconscious = false
	_fainted.clear()
	GameState.rules.dice.forced.clear()
	pending_answer = NO_ANSWER
	pending_number = null
	text_set = false
	var decision: Dictionary = current.decision
	var wanted_target := EventPathPlan.target(decision, current.wanted)
	var got: String = port
	var matches := false
	if current.via_text:
		got = port.substr(EventRunner.GOTO.length()) if port.begins_with(EventRunner.GOTO) else port
		matches = got == wanted_target
	else:
		matches = port == current.wanted or (not wanted_target.is_empty() and EventPathPlan.target(node, port) == wanted_target) \
			or (wanted_target.is_empty() and EventPathPlan.target(node, port).is_empty() and current.how == "erzwungen")
	if matches and not current.via_text and port != current.wanted:
		# anderer Ausgang mit demselben Ziel (z. B. crit wie success): der Lauf ist derselbe
		_cover(_runner, current.node, String(current.wanted))
	if not matches:
		current.how = "erzwungen"
		port = (EventRunner.GOTO + wanted_target) if current.via_text else String(current.wanted)
		if current.via_text and wanted_target.is_empty():
			port = EventRunner.GOTO
	# Kanten, die der Läufer selbst nicht zählt: Text mit Antworten (GOTO) und die Auswahl dahinter
	if current.via_text:
		_cover(_runner, current.text, "out")
		_cover(_runner, current.node, String(current.wanted) if current.how == "erzwungen" or matches else got)
	if not current.repeat:
		steps.append({"node": current.node, "wanted": current.wanted, "got": got, "how": current.how,
			"reason": reason(decision) if current.how == "erzwungen" else ""})
	return port


## Grund einer erzwungenen Entscheidung: Knotentyp, bei Bedingungen die Arten (Engine-Abfragen mit Namen)
static func reason(node: Dictionary) -> String:
	var type: String = node.get("type", "")
	if type != "if":
		return type
	var kinds := PackedStringArray()
	for c: Dictionary in node.get("conditions", []):
		var kind: String = "engine:" + str(c.get("name")) if c.get("kind") == "engine" else str(c.get("kind"))
		if not kind in kinds:
			kinds.append(kind)
	return "if " + "+".join(kinds)


## Gespräch: reden oder ablehnen (über den Ärger)
func dialog_mode(runner: DialogRunner) -> void:
	var wanted := _wanted(runner, EditorFlow.START)
	if wanted.is_empty():
		return
	runner.anger = maxi(runner.tolerance, 1) if wanted == "refuse" else 0
	var start_next: Dictionary = runner.flow.start().get("next", {})
	for port: String in (["refuse"] if wanted == "refuse" else ["greeting", "topics", "farewell"]):
		if start_next.has(port):
			_cover(runner, EditorFlow.START, port)
	var how := "hergestellt"
	var next: Dictionary = runner.flow.start().get("next", {})
	var tree: bool = next.has("greeting") and not next.has("topics")
	if wanted == "talk" and runner.tolerance <= 0 and not tree:
		how = "erzwungen"
	steps.append({"node": EditorFlow.START, "wanted": wanted, "got": wanted, "how": how})


## Gespräch: das geplante Thema, danach der Abschied
func choose_topic(runner: DialogRunner, hub: Dictionary, entries: Array) -> Variant:
	if _topic_asked:
		return DialogRunner.GETOFF
	_topic_asked = true
	var hub_id := ""
	for node_id: String in runner.flow.nodes:
		if runner.flow.nodes[node_id] == hub:
			hub_id = node_id
	var wanted := _wanted(runner, hub_id)
	if wanted.is_empty():
		return DialogRunner.GETOFF
	if wanted == "getoff":
		steps.append({"node": hub_id, "wanted": wanted, "got": wanted, "how": "hergestellt"})
		return DialogRunner.GETOFF
	if wanted == "unknown":
		# ein angebotenes Stichwort, das das Skript nicht kennt
		var scripted: Array = hub.get("entries", []).map(func(e: Dictionary) -> StringName: return StringName(e.get("topic", "")))
		for offered: Dictionary in entries:
			if not offered.id in scripted and offered.id != DialogRunner.GETOFF:
				steps.append({"node": hub_id, "wanted": wanted, "got": wanted, "how": "hergestellt"})
				_cover(runner, hub_id, wanted)
				return offered.id
		steps.append({"node": hub_id, "wanted": wanted, "got": "", "how": "erzwungen", "reason": "topics unknown"})
		return DialogRunner.GETOFF
	var entry: Dictionary = {}
	for candidate: Dictionary in hub.get("entries", []):
		if candidate.id == wanted:
			entry = candidate
	var topic := StringName(entry.get("topic", ""))
	var how := "hergestellt"
	if not _offers(entries, topic):
		GameState.world.known_topics[topic] = true
		Solver.block(runner, entry.get("requires"), true)
		if not _offers(runner.menu_entries(hub), topic):
			how = "erzwungen"
	steps.append({"node": hub_id, "wanted": wanted, "got": wanted, "how": how})
	_cover(runner, hub_id, wanted)
	return topic


## Eine Kante in die Abdeckung des Läufers eintragen (`EventRunner.coverage`)
static func _cover(runner: EventRunner, node_id: String, port: String) -> void:
	if not EventRunner.coverage_enabled or runner.flow == null:
		return
	var key := "%s|%s|%s" % [runner.flow.id, node_id, port]
	EventRunner.coverage[key] = EventRunner.coverage.get(key, 0) + 1


static func _offers(entries: Array, topic: StringName) -> bool:
	return entries.any(func(e: Dictionary) -> bool: return e.id == topic)


# --- Plan ------------------------------------------------------------------------------------------------------------

func _wanted(runner: EventRunner, node_id: String) -> String:
	_repeating = false
	if derailed or runner.flow == null or runner.flow.id != flow_id:
		return ""
	if index < plan.size() and plan[index][0] == node_id:
		var wanted: String = plan[index][1]
		index += 1
		_chosen[node_id] = wanted
		return wanted
	# Wiederholung in einem Unterablauf (each_hero, random je Held): solange der Plan läuft, dieselbe Entscheidung
	if index < plan.size() and _chosen.has(node_id) and _repeats.get(node_id, 0) < MAX_REPEATS:
		_repeats[node_id] = _repeats.get(node_id, 0) + 1
		_repeating = true
		return _chosen[node_id]
	if index >= plan.size():
		return ""
	if index < plan.size():
		derailed = true
		steps.append({"node": node_id, "wanted": "(geplant: %s)" % plan[index][0], "got": "", "how": "abweichend"})
	return ""


# --- Vorbereitung je Knotentyp ---------------------------------------------------------------------------------------

## Zustand für `wanted` herstellen; liefert einen Ausgang, wenn der Handler übersprungen werden soll
func _prepare(runner: EventRunner, id: String, node: Dictionary, wanted: String) -> String:
	var dice := GameState.rules.dice
	match node.get("type", ""):
		"if":
			return "" if Solver.block(runner, node, wanted == "true") else wanted
		"has_item":
			var c := {"kind": "item", "query": node.get("query", {}), "value": true}
			return "" if Solver.make(runner, c, wanted == "true") else wanted
		"mc":
			_prepare_mc(runner, node, wanted)
		"hidden_check":
			# gelingt: 1er, wenn kein Ausgang „kritisch“ daneben liegt (sonst 2er, die bei hohen Zuschlägen misslingen können)
			var crit_connected: bool = not EventPathPlan.target(node, "crit").is_empty() and node.get("next", {}).has("crit")
			var value := ROLL_FAIL
			if wanted == "crit" or (wanted in ["success", "succumb"] and not crit_connected):
				value = ROLL_CRIT
			elif wanted in ["success", "succumb"]:
				value = ROLL_PASS
			dice.forced.assign(_repeat(value, 60))
		"random":
			if node.get("mode", "once") == "once":
				var sum := 0
				for branch: Dictionary in node.get("branches", []):
					var percent := EventFormula.evaluate(runner, branch.get("percent", 0))
					if branch.id == wanted:
						if percent <= 0:
							return wanted
						dice.forced.assign([sum + 1])
						return ""
					sum += percent
				if sum >= 100:
					return wanted
				dice.forced.assign([100])
			else:
				var count := runner.available_heroes().size()
				match wanted:
					"all_hit":
						dice.forced.assign(_repeat(1, count))
					"all_miss":
						dice.forced.assign(_repeat(100, count))
					_:
						dice.forced.assign([1] + _repeat(100, maxi(count - 1, 0)))
		"sequence":
			var branches: Array = node.get("branches", [])
			for i in branches.size():
				if branches[i].id == wanted:
					GameState.world.sequence_counts[StringName("%s/%s" % [runner.flow.id, id])] = i
		"switch":
			if not Solver.switch_to(node, wanted):
				return wanted
		"combat":
			ui.fight_port = wanted if wanted != "unseen" else "fled"
			# dynamischer Kampf: jede Gegnergruppe mit Chance erscheint (W100 = 1)
			if not node.get("groups", []).is_empty():
				dice.forced.assign(_repeat(1, 20))
		"loot":
			var key := StringName(str(node.get("stock", "")))
			var stash := EventEngine._stash(str(key))
			if stash != null:
				Solver.stash_fill(stash, wanted == "out")
			if node.get("persistent", false):
				var items: Array = node.get("items", []).duplicate(true)
				if wanted == "out" and items.is_empty():
					items = [{"item": Solver._food_item(), "count": 1}]
				GameState.world.stocks[key] = {"items": [] if wanted == "empty" else items, "taken": false}
		"select_hero":
			if wanted == "out":
				Solver.hero_for(runner, node)
			if wanted == "none":
				# kein passender Held: die passenden sind während der Wahl bewusstlos (danach wieder wach)
				for hero in runner.available_heroes():
					if EventHeroes.matches(runner, hero, node):
						hero.unconscious = true
						_fainted.append(hero)
		"remove_item", "item_effect":
			var terms: Array = node.get("query", {}).get("terms", [])
			if node.get("item") != null:
				terms = [{"item": node.item, "count": node.get("count", 1)}]
			for term: Dictionary in terms:
				if wanted == "out":
					Solver.give(runner, term, null)
				else:
					Solver.take_all(term)
		"input_number":
			pending_number = Ui.CANCELLED if wanted == "cancelled" else EventFormula.evaluate(runner, node.get("min", 0))
		"input_text":
			text_set = true
			var answers: Array = node.get("answers", [])
			pending_text = null if wanted == "cancelled" else "XQXQ" if wanted == "wrong" or answers.is_empty() \
				else answers[0]
		"wait":
			pending_interrupt = wanted == "interrupt"
		"item_handover":
			_prepare_give(runner, node, wanted)
		"receive_item":
			if wanted == "partial":
				Solver.fill_backpacks(runner)
	return ""


## Gegenstand hergeben: der Held (hero_ref bzw. der erste) bekommt einen passenden bzw. unpassenden Gegenstand, die
## Antwort zeigt auf seinen Platz in der Liste (dieselbe Reihenfolge wie `EventPartyNodes._give_item`)
func _prepare_give(runner: EventRunner, node: Dictionary, wanted: String) -> void:
	if wanted == "cancelled":
		pending_answer = -1
		return
	var hero := runner.hero_of(node.get("hero_ref"))
	if hero == null:
		var heroes := runner.available_heroes()
		if heroes.is_empty():
			return
		hero = heroes[0]
	var accept: Variant = node.get("accept")
	var wanted_items: Array = []
	if accept is Dictionary:
		wanted_items = (accept as Dictionary).get("terms", []).map(func(term: Dictionary) -> int: return int(term.get("item", -1)))
	if wanted == "accepted" and not wanted_items.is_empty():
		Solver.give(runner, {"item": wanted_items[0], "count": 1}, hero)
	var slots: Array[String] = []
	for slot: String in hero.body.keys() + hero.backpack.keys():
		if hero.item_at(slot) != null:
			slots.append(slot)
	for i in slots.size():
		var accepted: bool = wanted_items.is_empty() or hero.item_at(slots[i]).item_index in wanted_items
		if accepted == (wanted == "accepted"):
			pending_answer = i
			return


func _prepare_mc(runner: EventRunner, node: Dictionary, wanted: String) -> void:
	if wanted == "cancelled":
		pending_answer = -1
		return
	for option: Dictionary in node.get("options", []):
		if option.id == wanted and not EventConditions.test(runner, option.get("requires")):
			Solver.block(runner, option.get("requires"), true)
	var shown := 0
	for option: Dictionary in node.get("options", []):
		var available := EventConditions.test(runner, option.get("requires"))
		if not available and option.get("unavailable", "hide") == "hide":
			continue
		if option.id == wanted:
			pending_answer = shown
			return
		shown += 1


static func _repeat(value: int, count: int) -> Array[int]:
	var values: Array[int] = []
	for i in count:
		values.append(value)
	return values


## Löser für Bedingungen: Zustand so setzen, dass eine Bedingung bzw. ein Block gilt (oder nicht)
class Solver:
	## Block `{combine, conditions}` wahr bzw. falsch machen; liefert, ob es gelungen ist
	static func block(runner: EventRunner, block: Variant, truth: bool) -> bool:
		if not block is Dictionary or block.get("conditions", []).is_empty():
			return truth
		var any: bool = block.get("combine", "and") == "or"
		var conditions: Array = block.conditions
		if truth != any:
			for c: Dictionary in conditions:
				make(runner, c, truth)
		else:
			for c: Dictionary in conditions:
				if make(runner, c, truth):
					break
		return EventConditions.test(runner, block) == truth

	## Eine Bedingung wahr bzw. falsch machen; liefert, ob sie danach so ausfällt
	static func make(runner: EventRunner, c: Dictionary, truth: bool) -> bool:
		if EventConditions.condition_holds(runner, c) == truth:
			return true
		var world := GameState.world
		var party := GameState.active()
		var value: Variant = c.get("value", true)
		var positive: bool = (value if value is bool else true) == truth
		match c.get("kind", ""):
			"flag":
				world.set_flag(StringName(c.flag), 1 if positive else 0)
			"counter":
				runner.set_counter(c.counter, number(c.op, EventFormula.evaluate(runner, c.value), truth))
			"money":
				party.money_heller = maxi(0, number(c.op, EventFormula.evaluate(runner, c.value), truth))
			"god_favor":
				world.god_favour[int(c.god)] = number(c.op, EventFormula.evaluate(runner, c.value), truth)
			"party_mark":
				party.marks[StringName(str(c.get("mark", "")))] = positive
			"topic":
				if positive:
					world.known_topics[StringName(c.topic)] = true
				else:
					world.known_topics.erase(StringName(c.topic))
			"item":
				var hero := runner.hero_of(c.get("ref"))
				var terms: Array = c.get("query", {}).get("terms", [])
				for term: Dictionary in terms:
					if positive:
						give(runner, term, hero)
						if c.get("query", {}).get("op", "any") != "all":
							break
					else:
						take_all(term)
			"stat":
				_stat(runner, c, truth)
			"class":
				_class(runner, c, positive)
			"party_size":
				_party_size(runner, number(c.op, EventFormula.evaluate(runner, c.value), truth))
			"companion":
				_companion(c, positive)
			"engine":
				_engine(runner, c, positive)
			"given_item":
				_given_item(runner, c, positive)
			"clock":
				var from := _seconds(str(c.from))
				World.clock.time_seconds = from if truth else _seconds(str(c.to))
			"time_of_day":
				_time_of_day(c.get("values", []), truth)
			"month":
				_month(func() -> bool: return World.clock.month in c.get("values", []).map(
					func(v: Variant) -> int: return int(v)), truth)
			"season":
				_month(func() -> bool: return EventConditions.SEASONS[GameState.rules.calendar.season(World.clock)] \
					in c.get("values", []), truth)
			"location":
				var values: Array = c.get("values", [])
				if truth and not values.is_empty():
					party.map = str(values[0]).to_upper()
				elif not truth:
					party.map = "KVIRASIM" if not "KVIRASIM" in values else "GASHOK"
			"travel_phase", "travel_from", "travel_heading", "landscape":
				_travel(c, truth)
		return EventConditions.condition_holds(runner, c) == truth

	## Weiche: den Wert ihrer Dimension herstellen
	static func switch_to(node: Dictionary, wanted: String) -> bool:
		match node.get("dimension", ""):
			"travel_heading":
				EventConditions.travel_override["heading"] = wanted if wanted != "else" else "x"
				return true
			"landscape":
				EventConditions.travel_override["landscape"] = wanted if wanted != "else" else "x"
				return true
			"time_of_day":
				if wanted != "else":
					_time_of_day([wanted], true)
					return true
			"month":
				if wanted != "else":
					World.clock.month = int(wanted)
					return true
			"season":
				if wanted != "else":
					_month(func() -> bool: return EventConditions.SEASONS[GameState.rules.calendar.season(World.clock)] \
						== wanted, true)
					return true
		return false

	static func _seconds(text: String) -> int:
		var parts := text.split(":")
		return int(parts[0]) * 3600 + (int(parts[1]) * 60 if parts.size() > 1 else 0)

	## Uhr auf den Anfang einer Tageszeit aus `values` (bzw. einer anderen)
	static func _time_of_day(values: Array, truth: bool) -> void:
		for entry: Array in EventConditions.TIMES_OF_DAY:
			if (entry[0] in values) == truth:
				World.clock.time_seconds = int(entry[1]) * 3600
				return

	## Monat suchen, für den `holds` gilt bzw. nicht gilt
	static func _month(holds: Callable, truth: bool) -> void:
		for month in range(1, 14):
			World.clock.month = month
			if holds.call() == truth:
				return

	## Reiselage für Reisebedingungen vorgeben (`EventConditions.travel_override`)
	static func _travel(c: Dictionary, truth: bool) -> void:
		var values: Array = c.get("values", [])
		var o := EventConditions.travel_override
		var first := str(values[0]) if not values.is_empty() else ""
		match c.kind:
			"travel_phase":
				o["phases"] = [first] if truth else ["-"]
			"travel_from":
				o["from"] = first if truth else "-1"
			"travel_heading":
				o["heading"] = first if truth else "x"
			"landscape":
				o["landscape"] = first if truth else "x"

	## Der Gegenstand, den ein `item_handover`-Knoten (`ref`) bekommen hat: genau dieser, mit dieser Tabellennummer bzw. teurer
	## als `price` (oder nicht)
	static func _given_item(runner: EventRunner, c: Dictionary, holds: bool) -> void:
		for index in range(1, Database.item_count()):
			var item := Database.item(index)
			if item == null:
				continue
			var fits := false
			if c.get("item") != null:
				fits = item.item_index == int(c.item)
			elif c.get("table_index") != null:
				fits = item.table_index() == int(c.table_index)
			else:
				fits = EventConditions.compare(item.price * int(item.price_unit), str(c.get("op", ">")),
					EventFormula.evaluate(runner, c.get("price", 0)))
			if fits == holds:
				runner.items[c.get("ref")] = item
				return

	## Heldentyp in der Gruppe: der erste verfügbare Held bekommt den ersten Typ bzw. keiner behält einen der Typen
	static func _class(runner: EventRunner, c: Dictionary, present: bool) -> void:
		var values: Array = c.get("values", [])
		var heroes := runner.available_heroes()
		if values.is_empty() or heroes.is_empty():
			return
		if present:
			heroes[0].hero_class = int(values[0])
			return
		for hero in heroes:
			if int(hero.hero_class) in values:
				for other in range(1, 13):
					if not other in values:
						hero.hero_class = other
						break

	## Zahl der verfügbaren Helden: überzählige werden bewusstlos, fehlende wachen auf
	static func _party_size(runner: EventRunner, wanted: int) -> void:
		var members := GameState.active().members
		for hero in members:
			if runner.available_heroes().size() >= wanted:
				break
			hero.unconscious = false
		for i in range(members.size() - 1, -1, -1):
			if runner.available_heroes().size() <= maxi(wanted, 1):
				break
			if members[i].is_available() and runner.available_heroes().size() > 1:
				members[i].unconscious = true

	## Begleiter dabei (als Gast) bzw. nicht
	static func _companion(c: Dictionary, present: bool) -> void:
		if not present:
			GameState.guest = null
			return
		var wanted: String = c.get("companion", "any")
		var id := 1 if wanted == "any" else EventHeroes.COMPANIONS.find(wanted)
		if id > 0:
			GameState.join_npc(id)

	## Engine-Abfragen, die sich ohne geladene Karte herstellen lassen
	static func _engine(runner: EventRunner, c: Dictionary, holds: bool) -> void:
		var args: Array = c.get("args", [])
		match str(c.get("name", "")):
			"fur_state":
				var hero := EventEngine.hero_arg(runner, args[0])
				if hero != null:
					hero.event_states[&"fur"] = int(args[1]) if holds else (0 if int(args[1]) != 0 else 1)
			"fur_kind_is":
				var hero := EventEngine.hero_arg(runner, args[0])
				if hero != null:
					var burning: bool = args[1] == "burning"
					hero.event_states[&"fur"] = (1 if burning else EventStatus.FUR_HARMLESS) if holds \
						else (0 if burning else 1)
			"group_on_field":
				if holds:
					GameState.active().field = Vector2i(int(args[0]), int(args[1]))
				else:
					for group: Party in GameState.groups:
						if group.field == Vector2i(int(args[0]), int(args[1])):
							group.field = Vector2i(-1, -1)
			"escape_caught":
				runner.values["guard_escape"] = 0 if holds else CityGuard.ESCAPED
			"available_heroes_without_npc_at_least":
				var wanted := EventFormula.evaluate(runner, args[0])
				_party_size(runner, wanted if holds else wanted - 1)
			"door_is_open":
				var door := EventEngine._find_door(int(args[0]) if not args.is_empty() else -1)
				if door != null:
					door.state = Door.State.OPEN if holds else Door.State.LOCKED
			"stock_empty":
				var stash := EventEngine._stash(str(args[0]))
				if stash != null:
					stash_fill(stash, not holds)
				else:
					GameState.world.stocks[StringName(str(args[0]))] = {"items": [] if holds else [{"item": 1, "count": 1}],
						"taken": holds}
			"stock_taken_any":
				var stash := EventEngine._stash(str(args[0]))
				if stash != null:
					stash.taken = holds
				else:
					var stock: Dictionary = GameState.world.stocks.get(StringName(str(args[0])), {"items": []})
					stock["taken"] = holds
					GameState.world.stocks[StringName(str(args[0]))] = stock
			"water_refillable":
				# ein Wasserschlauch, der nicht voll ist (bzw. alle voll)
				if holds and EventEngine._waterskins(runner).is_empty():
					give(runner, {"item": EventEngine.WATERSKIN, "count": 1}, null)
				EventEngine._fill_waterskins(runner, Food.Fill.EMPTY if holds else Food.Fill.FULL)
			"camp_guard_awake":
				runner.extra_values["camp_guard_awake"] = holds
			"party_has_food":
				if holds:
					give(runner, {"item": _food_item(), "count": 1}, null)
				else:
					for hero in GameState.active().members:
						for slot: String in Hero.BACKPACK_SLOTS:
							var food := hero.item_at(slot) as Food
							if food != null and food.satiates == Food.Satiation.HUNGER:
								hero.backpack.erase(slot)
								hero.backpack_counts.erase(slot)
			"first_two_wield":
				var heroes := runner.available_heroes()
				for i in mini(2, heroes.size()):
					if holds:
						var weapon := _weapon_with_skill(args.map(func(arg: Variant) -> int: return int(str(arg))))
						if weapon != null:
							heroes[i].body[Hero.RIGHT_HAND_SLOT] = weapon
					elif i == 0:
						heroes[i].body.erase(Hero.RIGHT_HAND_SLOT)

	## Der erste verfügbare Held erfüllt den Filter einer Heldenwahl (Waffe, freier Platz, Gegenstand, Typ, NPC)
	static func hero_for(runner: EventRunner, filter: Dictionary) -> void:
		var heroes := runner.available_heroes()
		if heroes.is_empty() or heroes.any(func(h: Hero) -> bool: return EventHeroes.matches(runner, h, filter)):
			return
		if filter.get("npc_only", false):
			var excluded: Array = filter.get("exclude_companions", [])
			for id in range(1, EventHeroes.COMPANIONS.size()):
				if not EventHeroes.COMPANIONS[id] in excluded and GameState.join_npc(id) != null:
					return
		var hero := heroes[0]
		var wielding: Variant = filter.get("wielding")
		if wielding is Dictionary:
			var items: Array = wielding.get("items", [])
			var weapon: Item = Database.item(int(items[0])) if not items.is_empty() \
				else _weapon_with_skill(wielding.get("talents", []))
			if weapon != null:
				hero.body[Hero.RIGHT_HAND_SLOT] = weapon
		var empty_slot: Variant = filter.get("slot_empty")
		if empty_slot is String:
			hero.body.erase(EventHeroes.SLOTS.get(empty_slot, empty_slot))
			hero.body_counts.erase(EventHeroes.SLOTS.get(empty_slot, empty_slot))
		var carrying: Variant = filter.get("carrying")
		if carrying is Dictionary and not carrying.get("negate", false):
			for item_index: Variant in carrying.get("items", []):
				give(runner, {"item": item_index, "count": 1}, hero)
		var classes: Array = filter.get("classes", [])
		if not classes.is_empty():
			hero.hero_class = int(classes[0])
		if filter.get("has_status") is String:
			EventStatus.add(runner, hero, filter.has_status)
		if filter.get("lacks_status") is String:
			EventStatus.remove(runner, hero, filter.lacks_status)

	## Gepäck aller verfügbaren Helden mit einem nicht stapelbaren Gegenstand füllen (nichts passt mehr hinein)
	static func fill_backpacks(runner: EventRunner) -> void:
		var filler: Item = null
		for index in range(1, Database.item_count()):
			var item := Database.item(index)
			if item != null and not item.stackable:
				filler = item
				break
		if filler == null:
			return
		for hero in runner.available_heroes():
			for i in Hero.BACKPACK_SLOTS.size():
				if not hero.add_to_backpack(filler):
					break

	## Behälter füllen (sein Inhalt bzw. ein Nahrungsmittel) oder leeren
	static func stash_fill(stash: Stash, filled: bool) -> void:
		stash.taken = false
		if not filled:
			for i in stash.contents.size():
				stash.contents[i] = null
			return
		if stash.contents.all(func(s: ItemStack) -> bool: return s == null or s.count <= 0):
			stash.contents.assign([ItemStack.of(Database.item(_food_item()), 1)])

	static func _food_item() -> int:
		for index in range(1, Database.item_count()):
			var food := Database.item(index) as Food
			if food != null and food.satiates == Food.Satiation.HUNGER:
				return index
		return 0

	static func _weapon_with_skill(skills: Array) -> Weapon:
		for index in range(1, Database.item_count()):
			var item := Database.item(index)
			if item is Weapon and int((item as Weapon).weapon_skill) in skills:
				return item
		return null

	## Eine Zahl, für die `x op rechts` gilt bzw. nicht gilt
	static func number(op: String, right: int, truth: bool) -> int:
		if truth:
			return {">=": right, "<=": right, ">": right + 1, "<": right - 1, "==": right, "!=": right + 1}.get(op, right)
		return {">=": right - 1, "<=": right + 1, ">": right, "<": right, "==": right + 1, "!=": right}.get(op, right)

	## Gegenstände eines Abfrageteils geben (Held `hero`, sonst der erste verfügbare)
	static func give(runner: EventRunner, term: Dictionary, hero: Hero) -> void:
		if hero == null:
			var heroes := runner.available_heroes()
			if heroes.is_empty():
				return
			hero = heroes[0]
		var item := Database.item(int(term.item)) if term.get("item") != null else _matching_item(term)
		if item == null:
			return
		var count := maxi(1, EventFormula.evaluate(runner, term.get("count", 1)))
		if item.stackable:
			hero.add_to_backpack(item, count)
		else:
			for i in count:
				hero.add_to_backpack(item)

	## Alles, was auf den Abfrageteil passt, allen Helden der Gruppe abnehmen
	static func take_all(term: Dictionary) -> void:
		for hero in GameState.active_heroes():
			for pair: Array in [[hero.body, hero.body_counts], [hero.backpack, hero.backpack_counts]]:
				var slots: Dictionary = pair[0]
				for slot: String in slots.keys():
					var item: Item = slots[slot]
					if item != null and EventConditions.item_matches(item, term):
						slots.erase(slot)
						(pair[1] as Dictionary).erase(slot)

	static func _matching_item(term: Dictionary) -> Item:
		for index in range(1, Database.item_count()):
			var item := Database.item(index)
			if item != null and EventConditions.item_matches(item, term):
				return item
		return null

	## Heldenwerte AP, LE, AE: alle betroffenen Helden auf denselben Wert (bei „sum“ der erste auf den Rest)
	static func _stat(runner: EventRunner, c: Dictionary, truth: bool) -> void:
		var stat: Dictionary = c.get("stat", {})
		var kind := str(stat.get("kind", ""))
		var id := str(stat.get("id", ""))
		if not (kind in ["attribute", "negative", "spell"] or (kind == "value" and id in ["ap", "le", "ae", "staff_level", "class"])):
			return
		var wanted := number(str(c.op), EventFormula.evaluate(runner, c.value), truth)
		var heroes: Array[Hero] = runner.available_heroes()
		if c.get("who") == "ref":
			var hero := runner.hero_of(c.get("ref"))
			heroes.assign([hero] if hero != null else [])
		if heroes.is_empty():
			return
		var values: Array[int] = []
		if c.get("who") == "sum":
			values.assign(_repeat(0, heroes.size()))
			values[0] = wanted
		else:
			values.assign(_repeat(wanted, heroes.size()))
		for i in heroes.size():
			var hero := heroes[i]
			if kind == "attribute" or kind == "negative":
				var abbr: String = EventFormula.ATTRIBUTES.get(id, id)
				if abbr in Hero.NEGATIVE_ATTRIBUTES:
					hero.negative_attributes[abbr] = values[i] - hero.negative_attribute_mods.get(abbr, 0)
				else:
					hero.attributes[abbr] = values[i] - hero.attribute_mods.get(abbr, 0)
				continue
			if kind == "spell":
				var spell := Database.spell_by_number(int(id))
				if spell != null:
					hero.spells[spell.spell_name] = values[i]
				continue
			match id:
				"ap":
					hero.adventure_points = maxi(values[i], 0)
				"le":
					hero.life = clampi(values[i], 1, hero.max_life)
				"ae":
					hero.astral_energy = clampi(values[i], 0, hero.max_astral)
				"staff_level":
					hero.staff_spell = clampi(values[i], 0, 7)
				"class":
					hero.hero_class = clampi(values[i], 1, 12)

	static func _repeat(value: int, count: int) -> Array[int]:
		return EventPathDriver._repeat(value, count)
