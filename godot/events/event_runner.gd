class_name EventRunner
extends RefCounted
## Ereignisläufer (G6.2): führt ein Ereignis bzw. Gespräch einer Editor-Datei (`EditorFlow`) Knoten für
## Knoten aus, Format in `tools/ereignis_editor/README.md`. Jeder Knotentyp hat einen Handler
## (`EventFlowNodes`, `EventTextNodes`, `EventHeroNodes`, `EventWorldNodes`, je `handlers()`: Typ →
## `func(runner, node_id, node) -> String`); er liefert den Ausgang,
## über den es weitergeht. Ein unverbundener Ausgang beendet das Ereignis, außer nach den
## Rückfall-Regeln (`FALLBACK`); in einem Unterablauf (`on_fail`, `hit`, `miss`, `each`) kehrt er zum
## Knoten zurück, der ihn gestartet hat (`run_branch`).
##
## Knoten, die einen Helden, eine Heldenliste, einen Gegenstand oder eine Zahl liefern, legen sie unter
## ihrer Kennung ab (`heroes`, `hero_lists`, `items`, `counts`, `values`); Platzhalter und spätere
## Knoten lesen sie dort (`EventPlaceholders`). `tmp_…`-Zähler leben nur im Ereignis (`temp`).
##
##     var result := await EventRunner.new(file, "strasse.S16").run()

## Ergebnis eines Ereignisses (Knoten `end`; ein offener Ausgang gilt als „done“)
const DONE := "done"
const ABORT := "abort"
const GAME_OVER := "game_over"
## Spiel gewonnen (nach dem Outro, FN1-2; G13.3): Endstand sichern, dann Hauptmenü (`GameOver`)
const GAME_WON := "game_won"

## Unverbundene Ausgänge, die als ein anderer gelten (README „Rückfall-Regeln“)
const FALLBACK := {"crit": "success", "auto": "success", "not_found": "out", "all_hit": "after", "all_miss": "after", "not_split": "out", "partial": "out", "bought": "out", "empty": "out",
	# Kampf unbemerkt (Visibili, Ergebnis 3): die Aufrufer prüfen fast nur auf 0, die 3 nimmt den Zweig „nicht gewonnen“
	"unseen": "fled",
	# Kampf gewonnen, aber alle Gegner sind geflohen und keiner ist gefallen (die Bärin läuft zu ihrem Jungen)
	"driven_off": "won"}
## Rückgabe eines Handlers „weiter bei diesem Knoten“ statt eines Ausgangs (`GOTO + kennung`, leer =
## Zweig zu Ende), z. B. Text mit Antworten des folgenden Auswahlknotens
const GOTO := ">"
## Höchstzahl Knoten je Lauf (gegen Endlosschleifen in fehlerhaften Dateien)
const MAX_STEPS := 20000


## Kantenabdeckung (G18.2, nur für Prüfläufe): ist sie an, zählt jeder Lauf die genommenen Ausgänge als
## „Ereignis|Knoten|Ausgang“ → Anzahl (`tests/CheckEventCoverage.tscn`)
static var coverage_enabled := false
static var coverage := {}

var file: EditorFile
var flow: EditorFlow
## Held, der das Ereignis ausgelöst hat (Zeitgeber je Held, `select_hero` mit `trigger`)
var trigger_hero: Hero
## Fenster und Eingaben; Prüfläufe setzen hier eine eigene Umsetzung ein
var ui: EventUi = Ui.event_ui()
## Gelieferte Werte je Knotenkennung
var heroes := {}
var hero_lists := {}
var items := {}
var counts := {}
var values := {}
## Ergebnis der letzten verdeckten Probe je Knoten (Erfolge, Fehlschläge) für Bedingungen
var check_results := {}
## Kennung der zuletzt gewürfelten verdeckten Probe (Engine `all_failed_last_check`)
var last_check := ""
## Der zuletzt hergegebene Gegenstand (Knoten `item_handover`; Engine `last_given_item`, `given_item_value_over`)
var last_given: Item = null
## `tmp_…`-Zähler
var temp := {}
## Befund des letzten „Item identifizieren“ (Platzhalter {identify_result})
var identify_result := ""
## Was der Lauf getan hat (Knotentypen ohne Handler, unbekannte Engine-Funktionen …), für Prüfung und
## Debug-Konsole
var notes := PackedStringArray()
## Weitere Werte des Aufrufers, die Formeln kennen (in Gesprächen `tolerance`)
var extra_values := {}
## Bild eines Bildknotens (`media`), das im nächsten Textfenster erscheint (Textknoten mit `image`-Feld)
var pending_image := {}
## Aufräumen am Ende des Ereignisses (z. B. ein Gebäudebild, das ein Medien-Knoten gezeigt hat)
var on_finish: Array[Callable] = []
## Erzwingen (Debug-Konsole, `event … force`): Bedingungen und Heldenwahlen, die das Ereignis still
## beenden würden (ihr „falsch“- bzw. „keiner passt“-Ausgang ist offen), gelten als erfüllt; der Lauf
## notiert jede Stelle
var force_start := false
## Einmaliger Pfadläufer (G15.12, nur Prüfläufe, `EventPathDriver`): bereitet vor jeder Entscheidung den Zustand vor
## (`before_node`, ein Ausgang zurück = Handler überspringen) und prüft danach den Ausgang (`after_node`)
var driver: RefCounted = null

var _handlers := {}
## Die Handler-Objekte selbst (gebundene Callables halten sie nicht am Leben)
var _node_sets: Array[RefCounted] = []
var _result := ""
var _jump_target: Array = []
var _steps := 0
## Fortsetzung nach einem gespeicherten Kampf (29.11.2026): Rahmen, in denen der Ablauf gerade steckt, von außen nach
## innen – angesprungene Unterereignisse (`call_flow`: {type "call", file, event, node}) und Schleifen mit ihrem Stand
## ({type "each_hero" / "random_each" / "check", node, …}, `EventHeroNodes`, `EventFlowNodes`)
var _frames: Array = []
## Speichern während eines Ereignisses (29.11.2026): Zu Beginn jedes Knotens, der auf den Spieler warten kann, hält der
## Läufer den ganzen Spielstand fest (`SaveSerializer.capture`) und wo er steht. Wird gespeichert, solange das Ereignis
## läuft, schreibt der Spielstand diesen Stand; Laden lässt den Knoten mit denselben Würfen neu anlaufen – eine Wirkung vor
## dem Fenster geschieht dann noch einmal genauso, nicht doppelt. Reine Logikknoten warten nie und bekommen keinen
static var save_points_enabled := true
const LOGIC_NODES: PackedStringArray = ["start", "if", "switch", "counter", "set_flag", "end", "sequence", "map_change",
	"diary", "turn_back", "remove_item", "learn_topic", "party", "jump", "comment", "face", "timer", "has_item",
	"travel_to", "random", "dialog_start", "topics", "speaker", "answer_toggle"]
## Laufende Läufer (außen zuerst). Läuft einer im anderen (Gespräch aus einem Ereignis, Knoten `dialog`), speichert der
## innerste seinen Speicherpunkt, die äußeren ihre Stelle am Knoten, der ihn begonnen hat (`save_point`)
static var _active: Array = []
## Ladegeneration (`forget_active`): Läufer von vor dem Laden warten womöglich noch auf ein geschlossenes Fenster; wachen
## sie auf, brechen sie ab, ohne den geladenen Stand anzufassen (keine Knoten, kein Aufräumen, keine Sperre)
static var _generation := 0
var _gen := -1
var _save_point := {}
## Der Knoten, an dem der Läufer gerade steht
var _current_node := ""
## Ausgang, an dem ein äußerer Läufer nach dem inneren weitergeht (Knoten, die einen Läufer beginnen)
const NESTING_PORTS := {"dialog": "out"}
## Was der Aufrufer nach dem Lauf tut, für das Fortsetzen nach dem Laden (`BuildingScreen.after_resumed`: Zeche, Zeit,
## Rest der Nacht); steht in der Fortsetzung
var after := {}
## Der zuletzt fortgesetzte Läufer (`resume`), für sein Kennzeichen `after`
static var last_resumed: EventRunner = null


func _init(editor_file: EditorFile, flow_id: String, hero: Hero = null) -> void:
	file = editor_file
	flow = editor_file.flow(flow_id) if editor_file != null else null
	trigger_hero = hero
	_node_sets = [EventFlowNodes.new(), EventTextNodes.new(), EventHeroNodes.new(), EventWorldNodes.new(),
		EventPlaceNodes.new(), EventPartyNodes.new(), EventGroups.new()]
	for nodes in _node_sets:
		_handlers.merge(nodes.handlers())


## Ein Ereignis aus einer Datei unter `res://data/` starten (Debug-Konsole, Auslöser)
static func start(path: String, flow_id: String, hero: Hero = null) -> String:
	var editor_file: Variant = load(path)
	if not editor_file is EditorFile or editor_file.flow(flow_id) == null:
		push_error("EventRunner: %s in %s gibt es nicht" % [flow_id, path])
		return ABORT
	return await EventRunner.new(editor_file, flow_id, hero).run()


## Führt das Ereignis aus und liefert sein Ergebnis (`DONE`, `ABORT`, `GAME_OVER`)
func run() -> String:
	if flow == null:
		return ABORT
	var start_node: Dictionary = flow.start()
	if start_node.get("repeat") == "once":
		if GameState.world.finished_events.has(StringName(flow.id)):
			return DONE
		GameState.world.finished_events[StringName(flow.id)] = true
	_enter()
	while true:
		await run_branch(EditorFlow.START)
		if stale():
			return ABORT
		if _jump_target.is_empty():
			break
		var target: Array = _jump_target
		_jump_target = []
		file = target[0]
		flow = target[1]
	for cleanup in on_finish:
		await cleanup.call()
	on_finish.clear()
	_leave()
	# erst beim Aufruf geladen (sonst Ladezyklus über GameState/World)
	load("res://core/state_audit.gd").debug_check("Ereignis %s" % (flow.id if flow != null else "?"))
	return report_result()


## Ergebnis des Laufs; ein Spielende meldet es an `GameOver` (G13.2, über `EventBus.game_over`)
func report_result() -> String:
	var result := _result if not _result.is_empty() else DONE
	if result == GAME_OVER:
		var reason: int = load("res://ui/game_over/game_over.gd").reason_for_event(flow.id if flow != null else "")
		EventBus.game_over.emit(reason)
	elif result == GAME_WON:
		EventBus.game_won.emit()
	return result


## Läuft ab `node_id`, bis ein offener Ausgang den Zweig beendet (false) oder das ganze Ereignis
## endet bzw. springt (true)
func run_branch(node_id: String) -> bool:
	while not node_id.is_empty():
		if stale():
			return true
		if not count_step():
			return true
		var node := flow.node(node_id)
		if node.is_empty():
			note("Knoten %s fehlt" % node_id)
			return false
		var port := ""
		_current_node = node_id
		_take_save_point(node_id, node)
		if driver != null:
			port = driver.call("before_node", self, node_id, node)
		if port.is_empty():
			port = await _handle(node_id, node)
		if driver != null:
			port = driver.call("after_node", self, node_id, node, port)
		if coverage_enabled:
			_cover(node_id, node, port)
		if stopped():
			return true
		node_id = port.substr(GOTO.length()) if port.begins_with(GOTO) else next_of(node, port)
		# Kampf ohne Gegner (dynamischer Kampf 171, keine Gruppe kam zustande): offener Ausgang endet ohne Notiz
		var silent_end: bool = node_id.is_empty() and not port in ["", "out"] and not port.begins_with(GOTO) \
			and not (port == "none" and node.get("type") == "combat")
		if silent_end and not node.get("type") in ["if", "end", "jump"]:
			note("%s: Ausgang „%s“ ist offen, Ende" % [_node_name(node), port])
	return false


## Genommenen Ausgang zählen, nach den Rückfall-Regeln aufgelöst wie in `next_of` (Sprünge „>Knoten“ zählen als „>“)
func _cover(node_id: String, node: Dictionary, port: String) -> void:
	if port.begins_with(GOTO):
		port = GOTO
	else:
		var next: Dictionary = node.get("next", {})
		while not (next.get(port) is String and not String(next.get(port)).is_empty()) and FALLBACK.has(port):
			port = FALLBACK[port]
	var key := "%s|%s|%s" % [flow.id if flow != null else "?", node_id, port]
	coverage[key] = coverage.get(key, 0) + 1


func _node_name(node: Dictionary) -> String:
	for node_id in flow.nodes:
		if flow.nodes[node_id] == node:
			return node_id
	return str(node.get("type"))


## Einen Schritt zählen (Knoten oder Wiederholung einer Probe); false = Abbruch nach `MAX_STEPS`
func count_step() -> bool:
	_steps += 1
	if _steps > MAX_STEPS:
		if _result.is_empty():
			note("Abbruch nach %d Schritten (Schleife?)" % MAX_STEPS)
		_result = ABORT
		return false
	return true


## Startet den Unterablauf am Ausgang `port` (kehrt bei einem offenen Ausgang zurück); true = das
## Ereignis ist zu Ende
func run_port(node: Dictionary, port: String) -> bool:
	if coverage_enabled:
		_cover(_node_name(node), node, port)
	var target: String = node.get("next", {}).get(port, "")
	return await run_branch(target) if not target.is_empty() else false


## Ziel des Ausgangs `port`, mit Rückfall-Regeln; "" = offen
func next_of(node: Dictionary, port: String) -> String:
	var next: Dictionary = node.get("next", {})
	while true:
		var target: String = next.get(port, "") if next.get(port) is String else ""
		if not target.is_empty() or not FALLBACK.has(port):
			return target
		port = FALLBACK[port]
	return ""


## Ereignis beenden (Knoten `end`)
func finish(result: String) -> void:
	_result = result


## Sprung in ein anderes Ereignis (Knoten `jump`); `path` leer = dieselbe Datei
func jump(flow_id: String, path := "") -> void:
	var target_file: Variant = file if path.is_empty() else load(path)
	if not target_file is EditorFile or target_file.flow(flow_id) == null:
		note("Sprungziel %s fehlt" % flow_id)
		_result = ABORT
		return
	_jump_target = [target_file, target_file.flow(flow_id)]


## Ein anderes Ereignis wie ein Unterprogramm ausführen (Knoten `jump` mit `return`): Es teilt Zähler, Helden und
## `tmp_`-Werte; Sprünge darin bleiben im Aufruf. Ein Ende „erledigt“ kehrt zurück, Abbruch und Spielende gelten
## für dieses Ereignis mit.
func call_flow(flow_id: String, path := "", jump_node := "") -> void:
	var caller_file := file
	var caller_flow := flow
	push_frame({"type": "call", "file": caller_file.resource_path if caller_file != null else "",
		"event": caller_flow.id if caller_flow != null else "", "node": jump_node})
	jump(flow_id, path)
	while not _jump_target.is_empty():
		var target: Array = _jump_target
		_jump_target = []
		file = target[0]
		flow = target[1]
		await run_branch(EditorFlow.START)
	file = caller_file
	flow = caller_flow
	pop_frame()
	if _result == DONE:
		_result = ""


# --- Fortsetzung nach einem gespeicherten Kampf --------------------------------------------------------------------

## Rahmen anlegen bzw. den innersten entfernen (Unterereignis, Schleife); das Dictionary darf der Halter fortschreiben
func push_frame(frame: Dictionary) -> Dictionary:
	_frames.append(frame)
	return frame


func pop_frame() -> void:
	_frames.pop_back()


## Wo es nach dem Kampf am Knoten `node_id` weitergeht, als speicherbares Dictionary; leer = nicht fortsetzbar.
## Gespräche ergänzen ihren Zustand (`DialogRunner.continuation`)
func continuation(node_id: String) -> Dictionary:
	if file == null or flow == null or file.resource_path.is_empty():
		return {}
	return {"file": file.resource_path, "event": flow.id, "node": node_id, "frames": _encode(_frames),
		"heroes": _encode(heroes), "hero_lists": _encode(hero_lists), "items": _encode(items), "counts": _encode(counts),
		"values": _encode(values), "check_results": _encode(check_results), "last_check": last_check,
		"temp": _encode(temp), "extra_values": _encode(extra_values), "trigger_hero": _encode(trigger_hero),
		"after": after.duplicate(true)}


## Ein Ereignis nach dem geladenen Kampf fortsetzen: Ausgang `port` des Kampfknotens, dann die Rahmen der Unterereignisse
## von innen nach außen, zuletzt wie `run` (Sprünge, Aufräumen, Ergebnis)
static func resume(data: Dictionary, port: String) -> String:
	var outer: Variant = load(str(data.get("file", "")))
	if not outer is EditorFile or (outer as EditorFile).flow(str(data.get("event", ""))) == null:
		return ABORT
	var runner: EventRunner = DialogRunner.new(outer, str(data.event)) if data.get("dialog") is Dictionary \
		else EventRunner.new(outer, str(data.event))
	runner.heroes = _decode(data.get("heroes", {}))
	runner.hero_lists = _decode(data.get("hero_lists", {}))
	runner.items = _decode(data.get("items", {}))
	runner.counts = _decode(data.get("counts", {}))
	runner.values = _decode(data.get("values", {}))
	runner.check_results = _decode(data.get("check_results", {}))
	runner.last_check = str(data.get("last_check", ""))
	runner.temp = _decode(data.get("temp", {}))
	runner.extra_values = _decode(data.get("extra_values", {}))
	runner.trigger_hero = _decode(data.get("trigger_hero")) as Hero
	runner.after = data.get("after", {})
	last_resumed = runner
	if not port.is_empty() and runner.flow != null and str(runner.flow.node(str(data.get("node", ""))).get("type", "")) == "combat":
		EventWorldNodes.store_outcome(runner)
	if runner is DialogRunner:
		return await (runner as DialogRunner).resume_dialog(data, port)
	return await runner._resume(str(data.get("node", "")), port, _decode(data.get("frames", [])))


## Fortsetzen: erst der Rest des Zweigs nach dem Kampf, dann die Rahmen von innen nach außen – eine Schleife läuft mit den
## übrigen Helden weiter und geht danach an ihrem Ausgang weiter, ein Unterereignis kehrt zum Sprungknoten zurück
func _resume(node_id: String, port: String, frames: Array) -> String:
	_enter()
	# Ausgang "" = den Knoten selbst neu anlaufen lassen (Speichern während eines Fensters)
	await run_branch(node_id if port.is_empty() else next_of(flow.node(node_id), port))
	await resume_frames(frames)
	while not _jump_target.is_empty():
		var target: Array = _jump_target
		_jump_target = []
		file = target[0]
		flow = target[1]
		await run_branch(EditorFlow.START)
	if stale():
		return ABORT
	for cleanup in on_finish:
		await cleanup.call()
	on_finish.clear()
	_leave()
	return report_result()


## Läuft (Sperre der Erkundung, Liste der Läufer für Speicherpunkte)
func _enter() -> void:
	_gen = _generation
	InputManager.event_lock += 1
	_active.append(self)


## Fertig; ein Läufer von vor dem Laden fasst Sperre und Liste nicht an
func _leave() -> void:
	if stale():
		return
	InputManager.event_lock = maxi(InputManager.event_lock - 1, 0)
	_active.erase(self)


## Lief vor dem Laden eines Spielstands (`forget_active`)
func stale() -> bool:
	return _gen >= 0 and _gen != _generation


## Speicherpunkt am Beginn eines Knotens, der warten kann (nicht in Prüfläufen ohne Hauptszene, im Pfad- und
## Abdeckungslauf); sonst bleibt der vorige stehen
func _take_save_point(node_id: String, node: Dictionary) -> void:
	if str(node.get("type", "")) in LOGIC_NODES:
		return
	store_save_point(continuation(node_id))


## Speicherpunkt mit der Fortsetzung `data` festhalten (auch Gespräche an Stellen ohne Knoten, z. B. im Themenmenü)
func store_save_point(data: Dictionary) -> void:
	if not save_points_enabled or driver != null or coverage_enabled or SceneRouter.slot == null or data.is_empty():
		return
	var serializer: Script = load("res://core/save/save_serializer.gd")   # erst beim Aufruf (Ladezyklus)
	var state: Dictionary = serializer.call("capture_world")
	if state.is_empty():
		return
	_save_point = {"state": state, "continuation": data}


static func resumed_runner() -> EventRunner:
	return last_resumed


## Ein Gebäude ruht (`BuildingScreen._idle`): Wartet der innerste Läufer am Knoten „Gebäude betreten“, ist hier sein
## Speicherpunkt (der Besuch bis jetzt; Laden betritt das Haus wieder und der Knoten wartet aufs Verlassen)
static func refresh_building_save_point() -> void:
	if _active.is_empty():
		return
	var runner: EventRunner = _active[-1]
	if runner.waits_in_building():
		runner.store_save_point(runner.continuation(runner._current_node))


## Steht der Läufer am Knoten „Gebäude betreten“ (die Gruppe ist im Haus)?
func waits_in_building() -> bool:
	return flow != null and str(flow.node(_current_node).get("type", "")) == "enter_building"


## Der Speicherpunkt des laufenden Ereignisses (leer = gerade keiner): Stand und Stelle des innersten Läufers, dazu
## (`outer`) die Stellen der äußeren am Knoten, der den inneren begonnen hat, von innen nach außen
static func save_point() -> Dictionary:
	if _active.is_empty():
		return {}
	var inner: EventRunner = _active[-1]
	if inner._save_point.get("continuation", {}).is_empty():
		return {}
	var outer: Array = []
	for i in range(_active.size() - 2, -1, -1):
		var runner: EventRunner = _active[i]
		var node := runner.flow.node(runner._current_node) if runner.flow != null else {}
		var port: Variant = NESTING_PORTS.get(str(node.get("type", "")))
		var data := runner.continuation(runner._current_node)
		if port == null or data.is_empty():
			return {}
		outer.append({"continuation": data, "port": port})
	return {"state": inner._save_point.state, "continuation": inner._save_point.continuation, "outer": outer}


## Läuft gerade ein Ereignis?
static func is_any_running() -> bool:
	return not _active.is_empty()


## Beim Laden: Läufer, die vor dem Laden liefen, sind vorbei
static func forget_active() -> void:
	_active.clear()
	_generation += 1


## Die gespeicherten Rahmen von innen nach außen abarbeiten (nach dem Rest des Zweigs hinter dem Kampf)
func resume_frames(frames: Array) -> void:
	var stack := frames.duplicate()
	while not stack.is_empty():
		var frame: Dictionary = stack.pop_back()
		if frame.get("type") == "call":
			# Sprünge im Unterereignis bleiben dort (wie `call_flow`)
			while not _jump_target.is_empty():
				var target: Array = _jump_target
				_jump_target = []
				file = target[0]
				flow = target[1]
				await run_branch(EditorFlow.START)
			var caller: Variant = load(str(frame.get("file", "")))
			if not caller is EditorFile or (caller as EditorFile).flow(str(frame.get("event", ""))) == null:
				break
			file = caller
			flow = (caller as EditorFile).flow(str(frame.event))
			if _result == DONE:
				_result = ""
			if not stopped():
				await run_branch(next_of(flow.node(str(frame.get("node", ""))), "out"))
			continue
		if stopped():
			continue
		var loop_port := await _continue_loop(frame)
		if not loop_port.is_empty() and not stopped():
			await run_branch(next_of(flow.node(str(frame.get("node", ""))), loop_port))


## Eine gespeicherte Schleife mit ihrem Stand weiterlaufen lassen; liefert den Ausgang danach ("" = Ereignis zu Ende)
func _continue_loop(frame: Dictionary) -> String:
	match str(frame.get("type", "")):
		"each_hero":
			return await EventHeroNodes.new().continue_each(self, frame)
		"check":
			return await EventHeroNodes.new().continue_check(self, frame)
		"random_each":
			return await EventFlowNodes.new().continue_random(self, frame)
	note("Rahmen %s lässt sich nicht fortsetzen" % frame.get("type"))
	return ""


## Werte des Laufs speicherbar machen: Helden als Platz in `GameState.all_heroes`, Gegenstände als Nummer, Listen und
## Dictionaries rekursiv; anderes fällt weg
static func _encode(value: Variant) -> Variant:
	if value is Hero:
		return {"$hero": GameState.all_heroes().find(value)}
	if value is Item:
		return {"$item": (value as Item).item_index}
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[str(key)] = _encode(value[key])
		return result
	if value is Array:
		return (value as Array).map(func(entry: Variant) -> Variant: return _encode(entry))
	if value is Object:
		return null
	return value


static func _decode(value: Variant) -> Variant:
	if value is Dictionary:
		if value.has("$hero"):
			var all := GameState.all_heroes()
			var index := int(value["$hero"])
			return all[index] if index >= 0 and index < all.size() else null
		if value.has("$item"):
			return Database.item(int(value["$item"]))
		var result := {}
		for key: Variant in value:
			result[key] = _decode(value[key])
		return result
	if value is Array:
		return (value as Array).map(func(entry: Variant) -> Variant: return _decode(entry))
	return value


func stopped() -> bool:
	return not _result.is_empty() or not _jump_target.is_empty()


func note(text: String) -> void:
	notes.append("%s: %s" % [flow.id if flow != null else "?", text])
	print_verbose("EventRunner: ", notes[-1])


## Held eines früheren Knotens (null = keiner)
func hero_of(node_id: Variant) -> Hero:
	return heroes.get(node_id) if node_id is String else null


## Verfügbare Helden der aktiven Gruppe (nicht tot, bewusstlos, versteinert), in Gruppenreihenfolge
func available_heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in GameState.active_heroes():
		if hero.is_available():
			result.append(hero)
	return result


## Zähler- bzw. Merkerwert: `tmp_…` aus dem Ereignis, sonst der Weltzustand
func counter(counter_name: String) -> int:
	if counter_name.begins_with("tmp_"):
		return temp.get(counter_name, 0)
	return GameState.world.flag(StringName(counter_name))


func set_counter(counter_name: String, value: int) -> void:
	if counter_name.begins_with("tmp_"):
		temp[counter_name] = value
	else:
		GameState.world.set_flag(StringName(counter_name), value)


## Text eines Knotens mit Verweisen (`text_ref`/`text_args`) oder eigenem Text, Platzhalter aufgelöst
func text_of(node: Dictionary, ref_key := "text_ref", own_key := "text", args_key := "text_args") -> String:
	var placeholders := EventPlaceholders.new(self)
	var resolver := placeholders.resolve
	var refs: Variant = node.get(ref_key)
	if refs is Dictionary:
		refs = [refs]
	if refs is Array and not refs.is_empty():
		return NltTexts.resolve(refs, node.get(args_key, []), resolver)
	# eigener Text (G17): erst übersetzen (msgid = Rohtext mit Platzhaltern, tools/lokalisierung.py), dann auflösen
	return NltTexts.expand(TranslationServer.translate(str(node.get(own_key, ""))), resolver)


func _handle(node_id: String, node: Dictionary) -> String:
	var type: String = node.get("type", "")
	if _handlers.has(type):
		return await (_handlers[type] as Callable).call(self, node_id, node)
	note("%s: Knotentyp %s hat keinen Handler" % [node_id, type])
	var next: Dictionary = node.get("next", {})
	return "out" if next.has("out") or next.is_empty() else next.keys()[0]
