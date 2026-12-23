class_name EventPathPlan
extends RefCounted
## Pfadanalyse der Ereignisse und Gespräche (G15.12 a, einmaliger Pfadläufer `tests/CheckEventPaths.tscn`).
##
## Ein **Pfad** ist die Folge der Entscheidungen eines Laufs, in Laufreihenfolge: `[[knoten, ausgang], …]`.
## Entscheidungen sind die Knoten, deren Ausgang nicht feststeht (`if`, Antworten, Proben, Zufall, Kampf, Heldenwahl,
## Gegenstand da/fehlt, Eingaben, Weichen, `sequence` nach Besuchszahl). Aufgezählt werden alle Pfade vom Start bis
## zu einem Ende, wobei jede Kante (Knoten, Ausgang) je Pfad höchstens einmal genommen wird – Schleifen also einmal.
## Ein offener Ausgang ist ein Ende (in einem Unterablauf: zurück zum Knoten, der ihn gestartet hat).
##
## Unterabläufe: `each_hero` (each je Held, dann after), `random` je Held (Entscheidung all_hit / all_miss / after;
## die hit- bzw. miss-Zweige laufen darunter). Ihre Entscheidungen stehen einmal im Pfad, der Fahrer wiederholt sie
## für jeden weiteren Helden.
##
## Gespräche (`DialogRunner`): Entscheidung `[start, refuse|talk]`, bei talk die Begrüßung, dann **ein** Thema
## `[themen, kN]` mit seinem Teilbaum; danach verabschiedet sich der Lauf (ohne weitere Entscheidungen im Plan).

## Höchstzahl Pfade je Ablauf (größter Ablauf 2026-12: A19 Patrouille und Furt mit 6218)
const MAX_PATHS := 10000

## Mögliche Ausgänge je Typ; ein nicht verbundener gehört trotzdem dazu (er beendet den Pfad), außer er hat eine
## Rückfall-Regel (`EventRunner.FALLBACK`), dann zählt das Ziel der Regel
const PORTS := {"if": ["true", "false"], "has_item": ["true", "false"], "combat": ["won", "fled", "lost"],
	"select_hero": ["out", "none"], "remove_item": ["out", "not_found"], "item_effect": ["out", "not_found"],
	"loot": ["out", "empty"], "input_number": ["out", "cancelled"], "input_text": ["correct", "wrong", "cancelled"],
	"wait": ["timeout", "interrupt"], "item_handover": ["accepted", "rejected", "cancelled"], "shop": ["bought", "out"],
	"receive_item": ["out"]}
## Knotentypen ohne Entscheidung, die über ihren einzigen Ausgang weiterlaufen
const STRAIGHT := ["out"]

var flow: EditorFlow
## Ergebnis: Liste der Pfade
var paths: Array = []
## true, wenn `MAX_PATHS` erreicht wurde
var capped := false
var _dialog := false


func _init(editor_flow: EditorFlow, dialog := false) -> void:
	flow = editor_flow
	_dialog = dialog


## Alle Pfade aufzählen
func build() -> Array:
	paths.clear()
	capped = false
	if flow == null:
		return paths
	var start_id := EditorFlow.START
	var start: Dictionary = flow.node(start_id)
	var next: Dictionary = start.get("next", {})
	if _dialog and (next.has("topics") or next.has("refuse") or next.has("greeting")):
		_dialog_paths(start_id, start)
	else:
		_walk(start_id, [], {}, [])
	return paths


## Ist der Knoten eine Entscheidung?
static func is_decision(node: Dictionary) -> bool:
	var type: String = node.get("type", "")
	if PORTS.has(type) or type in ["mc", "hidden_check", "switch", "sequence"]:
		return true
	if type == "random":
		return true
	return false


## Ausgänge einer Entscheidung, aufgelöst nach den Rückfall-Regeln (doppelte entfallen)
static func decision_ports(node: Dictionary) -> Array:
	var type: String = node.get("type", "")
	var next: Dictionary = node.get("next", {})
	var ports: Array = []
	match type:
		"mc":
			for option: Dictionary in node.get("options", []):
				ports.append(option.id)
			if node.get("cancelable", false) or _connected(next, "cancelled"):
				ports.append("cancelled")
		"hidden_check":
			var negative: bool = node.get("check", {}).get("kind") == "negative"
			ports = ["succumb", "resist"] if negative else ["success", "fail"]
			if _connected(next, "crit"):
				ports.append("crit")
		"random":
			if node.get("mode", "once") == "once":
				for branch: Dictionary in node.get("branches", []):
					ports.append(branch.id)
				ports.append("else")
			else:
				ports = ["all_hit", "all_miss", "after"]
		"sequence":
			for branch: Dictionary in node.get("branches", []):
				ports.append(branch.id)
		"switch":
			for port: String in next:
				ports.append(port)
			ports.append("else")
		"combat":
			ports = ["won", "lost"]
			if node.get("can_flee", true):
				ports.insert(1, "fled")
			if _connected(next, "unseen"):
				ports.append("unseen")
		_:
			ports = PORTS.get(type, []).duplicate()
			for port: String in next:
				if not port in ports and _connected(next, port):
					ports.append(port)
	# Ausgänge mit Rückfall-Regel, die nicht verbunden sind, fallen weg (sie laufen wie ihr Ziel)
	var result: Array = []
	for port: String in ports:
		if not _connected(next, port) and EventRunner.FALLBACK.has(port) and port != "unseen":
			continue
		if not port in result:
			result.append(port)
	return result


static func _connected(next: Dictionary, port: String) -> bool:
	return next.get(port) is String and not String(next.get(port)).is_empty()


## Ziel eines Ausgangs mit Rückfall-Regeln; "" = offen
static func target(node: Dictionary, port: String) -> String:
	var next: Dictionary = node.get("next", {})
	while true:
		if _connected(next, port):
			return next[port]
		if not EventRunner.FALLBACK.has(port):
			return ""
		port = EventRunner.FALLBACK[port]
	return ""


## Tiefensuche ab `node_id`. `rest`: was nach dem Ende eines Unterablaufs folgt (Stapel aus [knoten, ausgang, art]:
## art "run" = Unterablauf an diesem Ausgang starten, "go" = über diesen Ausgang weiter); `used`: genommene Kanten
func _walk(node_id: String, decisions: Array, used: Dictionary, rest: Array) -> void:
	while true:
		if paths.size() >= MAX_PATHS:
			capped = true
			return
		if node_id.is_empty():
			if rest.is_empty():
				paths.append(decisions)
				return
			# Ende eines Unterablaufs: nächster Auftrag vom Stapel
			var task: Array = rest[-1]
			rest = rest.slice(0, rest.size() - 1)
			var parent: Dictionary = flow.node(task[0])
			if task[2] == "run":
				node_id = String(parent.get("next", {}).get(task[1], "")) if _connected(parent.get("next", {}), task[1]) else ""
				if node_id.is_empty():
					continue
			else:
				node_id = target(parent, task[1])
			continue
		var node: Dictionary = flow.node(node_id)
		if node.is_empty():
			node_id = ""
			continue
		var type: String = node.get("type", "")
		if type == "end" or (type == "jump" and not node.get("return", false)):
			paths.append(decisions)
			return
		if type == "each_hero":
			var key := node_id + "|each"
			if used.has(key):
				node_id = target(node, "after")
				continue
			used = used.duplicate()
			used[key] = true
			rest = rest + [[node_id, "after", "go"]]
			node_id = target(node, "each")
			continue
		if is_decision(node):
			for port: String in decision_ports(node):
				var key := node_id + "|" + port
				if used.has(key):
					continue
				var now_used := used.duplicate()
				now_used[key] = true
				var now_rest := rest
				var go := target(node, port)
				if type == "random" and node.get("mode", "once") != "once":
					# je Held: die Unterabläufe hit/miss laufen zuerst, dann der Ausgang
					var tasks: Array = [[node_id, port, "go"]]
					if port != "all_hit":
						tasks.append([node_id, "miss", "run"])
					if port != "all_miss":
						tasks.append([node_id, "hit", "run"])
					now_rest = rest + tasks
					go = ""
				_walk(go, decisions + [[node_id, port]], now_used, now_rest)
				if capped:
					return
			return
		# gerader Knoten: der verbundene Ausgang (out bzw. der einzige), sonst Ende
		var next: Dictionary = node.get("next", {})
		var go_to := ""
		if _connected(next, "out"):
			go_to = next.out
		else:
			for port: String in next:
				if _connected(next, port):
					go_to = next[port]
					break
		var straight_key := node_id + "|>"
		if used.has(straight_key) and not go_to.is_empty():
			# zweiter Besuch einer geraden Strecke in derselben Schleife: hier endet der Pfad
			paths.append(decisions)
			return
		used = used.duplicate() if go_to.is_empty() else used.merged({straight_key: true})
		node_id = go_to


## Gespräche: [start, refuse] mit den Pfaden des refuse-Zweigs; [start, talk] mit Begrüßung und je einem Thema
func _dialog_paths(start_id: String, start: Dictionary) -> void:
	var next: Dictionary = start.get("next", {})
	if next.has("greeting") and not next.has("topics"):
		# Dialogbaum (binäre TLK): nur die Begrüßung, sie ist der ganze Baum
		_walk(String(next.greeting), [[start_id, "talk"]], {}, [])
		return
	if _connected(next, "refuse"):
		_walk(String(next.refuse), [[start_id, "refuse"]], {}, [])
	else:
		paths.append([[start_id, "refuse"]])
	var greetings: Array = [[]]
	if _connected(next, "greeting"):
		var sub := EventPathPlan.new(flow)
		sub._walk(String(next.greeting), [], {}, [])
		greetings = sub.paths
	var hub_id: String = next.get("topics", "") if next.get("topics") is String else ""
	var hub: Dictionary = flow.node(hub_id)
	var entries: Array = hub.get("entries", [])
	for greeting: Array in greetings:
		if entries.is_empty():
			paths.append([[start_id, "talk"]] + greeting)
			continue
		for entry: Dictionary in entries:
			var topic_target := String(hub.get("next", {}).get(entry.id, ""))
			_walk(topic_target, [[start_id, "talk"]] + greeting + [[hub_id, entry.id]], {}, [])
			if capped:
				return
		# gleich verabschieden: der Abschiedszweig mit seinen Entscheidungen
		if _connected(next, "farewell"):
			_walk(String(next.farewell), [[start_id, "talk"]] + greeting + [[hub_id, "getoff"]], {}, [])
		# ein Stichwort, das das Skript nicht kennt (Ausgang „unknown“)
		if _connected(hub.get("next", {}), "unknown"):
			_walk(String(hub.next.unknown), [[start_id, "talk"]] + greeting + [[hub_id, "unknown"]], {}, [])
