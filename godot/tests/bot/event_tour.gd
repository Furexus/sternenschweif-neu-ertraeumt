class_name EventTour
extends RefCounted
## Ereignis-Rundgang (G18.12, Nutzerauftrag 05.12.2026): jede Auslöser-Ebene (`EventTrigger`) jeder Karte im echten
## Spiel auslösen – die Gruppe geht hin, schaut hin bzw. läuft dagegen wie ein Spieler (`WalkthroughBot`), nichts wird
## per Debug-Befehl gestartet. Je Karte beginnt der Rundgang beim ersten Kontrollpunkt des Gesamtlaufs auf dieser Karte
## (`user://bot/`, in der Reihenfolge der Geschichte); die Welt läuft dann weiter wie im Spiel, so dass Questketten
## innerhalb einer Karte (ein Ereignis setzt den Merker, den ein anderes braucht) wirklich durchgespielt werden. Was beim
## ersten Durchgang an seiner Torbedingung hängt, kommt in einem zweiten Durchgang noch einmal.
##
## Ergebnis je Ereignis: gezeigt (mindestens ein sichtbarer Knoten lief), Tor zu (gestartet, aber vor dem ersten
## sichtbaren Knoten still beendet – mit der Bedingung und den Ablaufen, die ihre Merker setzen), nicht ausgelöst (die
## Gruppe stand richtig, das Ereignis startete nicht – ein Fehler der Auslöser), nicht erreichbar (kein Weg zu einem
## Auslösefeld). Bericht nach `REPORT`; scheitern lässt den Rundgang nur „nicht ausgelöst“ und ein Verstoß gegen die
## Invarianten (`StateAudit`).

const REPORT := "user://test_logs/event_tour.txt"
## Knoten, die nichts zeigen: lief nur so etwas, endete das Ereignis an seiner Torbedingung
const SILENT := ["start", "if", "counter", "random", "switch", "comment", "jump", "set_flag", "end"]
## So oft kommt ein Ereignis, dessen Torbedingung an einem Zufallswurf im Ereignis hängt (`tmp_roll_d100`)
const RANDOM_GATE_TRIES := 5

enum Result { SHOWN, GATED, NOT_FIRED, UNREACHABLE, SKIPPED }
const RESULT_NAMES := {Result.SHOWN: "gezeigt", Result.GATED: "Tor zu", Result.NOT_FIRED: "NICHT AUSGELÖST",
	Result.UNREACHABLE: "nicht erreichbar", Result.SKIPPED: "übersprungen"}

var bot: WalkthroughBot
var report: PackedStringArray = []
var errors := 0
## Ereignis-ID → Ergebnis (das beste aus allen Versuchen)
var results := {}
## Ereignis-ID → Text zum Ergebnis (Bedingung, Grund)
var details := {}
## Alle Abläufe (Ereignisse und Gespräche): ID → EditorFlow
var _flows := {}
## „merker=true“ bzw. „zähler“ → IDs der Abläufe, die ihn setzen
var _producers := {}
## Ereignis, dessen Torbedingung `_gate_text` gerade beschreibt
var _current := ""


func _init(walkthrough_bot: WalkthroughBot) -> void:
	bot = walkthrough_bot
	_load_flows()


## Alle Karten (bzw. die, deren Name mit einem der Teile beginnt) ablaufen; true, wenn kein Ereignis an seinem Auslöser
## versagt hat
func run(only: PackedStringArray) -> bool:
	EventRunner.coverage_enabled = true
	bot.ui.strategy = "random"
	bot.ui.rng.seed = 1
	var order := checkpoints()
	for map_name in MapLoader.map_names():
		if not only.is_empty() and not Array(only).any(func(part: String) -> bool: return map_name.begins_with(part)):
			continue
		await _tour_map(map_name, _checkpoint_for(map_name, order))
	_summary()
	EventRunner.coverage_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(REPORT.get_base_dir()))
	FileAccess.open(REPORT, FileAccess.WRITE).store_string("\n".join(report) + "\n")
	return errors == 0


# --- Kontrollpunkte ------------------------------------------------------------------------------------------------

## Kontrollpunkte des Gesamtlaufs in der Reihenfolge, in der er sie geschrieben hat: [[Name, Karte der aktiven Gruppe]]
static func checkpoints() -> Array:
	var found: Array = []
	var dir := ProjectSettings.globalize_path(WalkthroughBot.CHECKPOINTS)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "json":
			continue
		var path := dir.path_join(file)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary:
			continue
		found.append([FileAccess.get_modified_time(path), file.get_basename(), _active_map(data)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1] < b[1])
	return found.map(func(entry: Array) -> Array: return [entry[1], entry[2]])


static func _active_map(data: Dictionary) -> String:
	var game: Dictionary = data.get("game", {})
	var groups: Array = game.get("groups", [])
	var index := int(game.get("active_group", 0))
	if index < groups.size() and groups[index] is Dictionary:
		return str((groups[index] as Dictionary).get("map", ""))
	return ""


## Der erste Kontrollpunkt auf dieser Karte; sonst der letzte vor dem ersten auf einer Karte desselben Orts, sonst der
## letzte überhaupt (die Gruppe wird dann hingesetzt)
func _checkpoint_for(map_name: String, order: Array) -> String:
	for entry: Array in order:
		if entry[1] == map_name:
			return entry[0]
	return order[-1][0] if not order.is_empty() else "neues_spiel"


## Alle Kontrollpunkte auf dieser Karte in der Reihenfolge der Geschichte
func _checkpoints_for(map_name: String) -> Array:
	return checkpoints().filter(func(entry: Array) -> bool: return entry[1] == map_name).map(
		func(entry: Array) -> String: return entry[0])


# --- Rundgang je Karte ---------------------------------------------------------------------------------------------

func _tour_map(map_name: String, checkpoint: String) -> void:
	_line("")
	_line("== %s (Kontrollpunkt %s)" % [map_name, checkpoint])
	bot.errors.clear()
	if not await bot._start(checkpoint):
		_line("   Kontrollpunkt fehlt: %s" % "; ".join(bot.errors))
		bot.errors.clear()
		return
	await bot._debug_command("win auto on")
	if not await _enter(map_name):
		_line("   Karte nicht erreicht")
		return
	var layers := {}
	for trigger in bot._map().all_event_triggers():
		if not layers.has(trigger.event_id):
			layers[trigger.event_id] = []
		layers[trigger.event_id].append(trigger.name)
	var ids: Array = layers.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	# Erster Durchgang alle, zweiter die mit geschlossenem Tor (ein späteres Ereignis der Karte kann den Merker setzen)
	for pass_number in 2:
		for event_id: String in ids:
			if pass_number == 1 and results.get(event_id) != Result.GATED:
				continue
			await _try(map_name, checkpoint, event_id, layers[event_id])
	# Dritter Durchgang: was noch zu oder nicht erreichbar ist, von jedem späteren Kontrollpunkt auf der Karte (die
	# Geschichte weiter: Türen offen, Merker gesetzt), zur verlangten Uhrzeit; Torbedingungen auf einen Zufallswurf im
	# Ereignis (`tmp_…`) mehrmals
	for later: String in _checkpoints_for(map_name):
		var open := ids.filter(func(event_id: String) -> bool: return results.get(event_id) in [Result.GATED, Result.UNREACHABLE])
		if open.is_empty():
			break
		if later == checkpoint or not await bot._start(later):
			continue
		_line("   weiter ab %s: %d offen" % [later, open.size()])
		await bot._debug_command("win auto on")
		for event_id: String in open:
			for attempt in (RANDOM_GATE_TRIES if str(details.get(event_id, "")).contains("tmp_") else 1):
				await _try(map_name, later, event_id, layers[event_id], true)
				if results.get(event_id) == Result.SHOWN:
					break
	for event_id: String in ids:
		_line("   %-17s %-28s %s" % [RESULT_NAMES[results[event_id]], event_id, details.get(event_id, "")])


## Die Gruppe in die Karte setzen (Startplatz der Ortsszene), wenn sie nicht schon dort ist
func _enter(map_name: String, arrive := false) -> bool:
	if bot.in_building():
		BuildingScreen.current.leave()
		await bot._idle()
	if not arrive and SceneRouter.current_mode == &"exploration" and GameState.active().map == map_name and bot._player() != null:
		return true
	var info := MapLoader.info(map_name)
	if arrive:
		GameState.active().map = ""
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": info.start_field, "facing": info.start_facing})
	await bot._idle()
	bot.errors.clear()
	return bot._player() != null and GameState.active().map == map_name


## Ein Ereignis über seine Ebenen auslösen und das Ergebnis festhalten
func _try(map_name: String, checkpoint: String, event_id: String, layer_names: Array, wait_for_clock := false) -> void:
	if results.get(event_id) == Result.SHOWN:
		return
	await _recover(map_name, checkpoint)
	if wait_for_clock:
		_wait_for_clock(event_id)
	EventRunner.coverage.clear()
	var reason := ""
	for layer_name: String in layer_names:
		var map := bot._map()
		if map == null:
			break
		var trigger := map.layout.get_node_or_null("Events/" + layer_name) as EventTrigger
		if trigger == null:
			continue
		reason = await _fire(map_name, Layer.new(trigger))
		if _started(event_id):
			break
		if not await _enter(map_name):
			break
	var unreached := ["kein Weg", "unterwegs versetzt", "Karte verlassen"].any(
		func(prefix: String) -> bool: return reason.begins_with(prefix))
	var result := Result.UNREACHABLE if unreached else Result.NOT_FIRED
	if _started(event_id):
		result = Result.SHOWN if _shown(event_id) else Result.GATED
	elif reason.begins_with("Modell nicht mehr da"):
		result = Result.SKIPPED
	if results.has(event_id) and results[event_id] < result:
		return   # ein früherer Versuch kam weiter
	results[event_id] = result
	match result:
		Result.GATED:
			details[event_id] = _gate_text(event_id)
		Result.NOT_FIRED, Result.UNREACHABLE, Result.SKIPPED:
			details[event_id] = reason
		_:
			details.erase(event_id)
	var diffs := bot.audit.check()
	if not diffs.is_empty():
		errors += 1
		_line("   FEHLER Invarianten nach %s: %s" % [event_id, ", ".join(diffs)])


## Nach einem Ereignis: Tote und Kranke heilen, satt machen (Prüfhilfe), zurück in die Karte; ist das Spiel aus,
## von vorn ab dem Kontrollpunkt
func _recover(map_name: String, checkpoint: String) -> void:
	bot.errors.clear()
	if bot._game_over():
		bot._close_game_menu()
		await bot._start(checkpoint)
		await bot._debug_command("win auto on")
	for hero in GameState.all_heroes():
		if hero.dead or hero.life * 2 < hero.max_life or hero.active_disease() != 0 or hero.active_poison() != 0:
			await bot._debug_command("status %s heal" % hero.character_name)
			hero.life = hero.max_life
		hero.hunger = 0
		hero.thirst = 0
	await _enter(map_name)


## Verlangt eine Torbedingung des Ereignisses eine Uhrzeit (`clock`, „von“–„bis“), bis zu ihrem Anfang warten (wie
## ein Spieler, der das Ereignis kennt)
func _wait_for_clock(event_id: String) -> void:
	var flow: EditorFlow = _flows.get(event_id)
	if flow == null:
		return
	for node: Dictionary in flow.nodes.values():
		if node.get("type") != "if":
			continue
		for condition: Dictionary in node.get("conditions", []):
			if condition.get("kind") == "clock" and str(condition.get("from", "")).contains(":"):
				var parts := str(condition.from).split(":")
				var target := (int(parts[0]) * 60 + int(parts[1])) * 60 + 60
				var day := 24 * Clock.HOUR_SECONDS
				World.clock.advance(posmod(target - World.clock.time_seconds, day))
				return


# --- Auslösen ------------------------------------------------------------------------------------------------------

## Was der Rundgang von einer Ebene braucht – als Werte, denn ein Ereignis kann die Karte neu laden
class Layer:
	var event_id := ""
	var name := ""
	var kinds := 0
	var whole_map := false
	var facings := 0
	var origin := EventTrigger.Origin.TARGET
	var cells: Array[Vector2i] = []
	var only_models := PackedStringArray()

	func _init(trigger: EventTrigger) -> void:
		only_models = trigger.only_models
		event_id = trigger.event_id
		name = trigger.name
		kinds = trigger.kinds
		whole_map = trigger.whole_map
		facings = trigger.facings
		origin = trigger.origin
		cells = trigger.get_used_cells()


## Die Gruppe so stellen und bewegen, dass die Ebene auslöst; "" = ausgelöst bzw. versetzt, sonst der Grund des
## letzten Fehlversuchs
func _fire(map_name: String, layer: Layer) -> String:
	var info := LocationEvents.flow_info(layer.event_id)
	var chance := float(info[1]) if not info.is_empty() else 0.0
	if layer.kinds & EventTrigger.ARRIVE:
		await _enter(map_name, true)
		return "" if _started(layer.event_id) else "Betreten der Karte ohne Wirkung"
	if layer.whole_map:
		# „jeder Feldwechsel“: Zufallsereignisse an, bis zu 48 Schritte (Straßenereignisse zählen Feldwechsel)
		var steps := func() -> String:
			for i in 48:
				var reason: String = await _any_step(map_name)
				if not reason.is_empty():
					return reason
				if _shown(layer.event_id):
					return ""   # startet bei jedem Schritt, endet aber meist still (z. B. jeder 8. Feldwechsel)
			return "48 Feldwechsel ohne Wirkung"
		return await _with_chance(steps, chance > 0.0)
	var map := bot._map()
	var cells := layer.cells.duplicate()
	# Ebenen am Modell (Geröll, Netz): nur, wo es noch steht
	if not layer.only_models.is_empty():
		cells = cells.filter(func(cell: Vector2i) -> bool: return map.model_at(cell) in layer.only_models)
		if cells.is_empty():
			return "Modell nicht mehr da (%s)" % ", ".join(layer.only_models)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _distance(map, a) < _distance(map, b))
	var attempt := func() -> String:
		var last := "kein Weg zu einem Feld der Ebene %s" % layer.name
		var tries := 0
		for cell: Vector2i in cells:
			for direction in 4:
				if layer.facings != 0 and layer.facings & (1 << direction) == 0:
					continue
				if tries >= 12:
					return last
				var result: String = await _fire_at(map_name, layer, cell, direction)
				# Ein Ereignis unterwegs hat die Gruppe versetzt: noch einmal (es hat dann meist schon stattgefunden)
				for retry in 2:
					if not result.begins_with("unterwegs versetzt") or _started(layer.event_id):
						break
					result = await _fire_at(map_name, layer, cell, direction)
				if result.is_empty() or _started(layer.event_id):
					return ""
				if not result.begins_with("Seite offen"):
					tries += 1
					last = result
		return last
	return await _with_chance(attempt, chance > 0.0)


## Zufallsereignisse an (in Prüfszenen sonst aus); mit `chance` ist der nächste W100 eine 1
func _with_chance(attempt: Callable, chance: bool) -> String:
	var before := LocationEvents.random_enabled
	LocationEvents.random_enabled = true
	if chance:
		GameState.rules.dice.forced = [1]
	var result: String = await attempt.call()
	GameState.rules.dice.forced.clear()
	LocationEvents.random_enabled = before
	return result


## Ein Schritt irgendwohin (Auslöser „jeder Feldwechsel“)
func _any_step(map_name: String) -> String:
	if not await _enter(map_name):
		return "Karte verlassen"
	var player := bot._player()
	if player == null:
		return "keine Erkundung"
	for direction in 4:
		var target: Vector2i = player.field + Player.DIRECTION_VECTOR[direction]
		if WalkthroughBot._passable(bot._map(), player.field, target):
			await bot._step_to(target)
			bot.errors.clear()
			return ""
	return "kein Weg: kein freies Nachbarfeld"


## Auf `cell` mit Blick `direction`: Feldwechsel (vom Nachbarfeld hineingehen), Blick (vom Nachbarfeld hinschauen; beim
## Bezug Standfeld auf dem Feld stehen und sich hinwenden), Schritt gegen (vom Nachbarfeld bzw. Standfeld dagegenlaufen).
## "" = ausgelöst oder die Gruppe ist versetzt worden; sonst was geschah
func _fire_at(map_name: String, layer: Layer, cell: Vector2i, direction: int) -> String:
	if not await _enter(map_name):
		return "Karte verlassen"
	var map := bot._map()
	var step: Vector2i = Player.DIRECTION_VECTOR[direction]
	var standing := layer.origin == EventTrigger.Origin.STANDING
	var stand := cell if standing else cell - step
	if layer.kinds & EventTrigger.BUMP and standing and WalkthroughBot._passable(map, cell, cell + step):
		return "Seite offen"   # nur gegen eine gesperrte Seite (Hausfront)
	if bot._player().field != stand and WalkthroughBot.find_path(map, bot._player().field, stand).is_empty():
		return "kein Weg nach %s" % stand
	var start_map := GameState.active().map
	if not await bot.walk_to(stand):
		bot.errors.clear()
		return "kein Weg nach %s" % stand
	if _started(layer.event_id):
		return ""
	if bot._moved(stand, start_map):
		return "unterwegs versetzt (%s %s)" % [GameState.active().map, GameState.active().field]
	if layer.kinds & EventTrigger.LOOK:
		await bot.face((direction + 1) % 4)
		await bot.face(direction)
		if _started(layer.event_id):
			return ""
	if layer.kinds & (EventTrigger.ENTER | EventTrigger.BUMP) and not (standing and layer.kinds & EventTrigger.ENTER):
		if not await bot.face(direction):
			return "kann sich auf %s nicht nach %d wenden" % [stand, direction]
		bot._player().command(&"ui_up")
		await bot._idle()
		bot.errors.clear()
		if _started(layer.event_id):
			return ""
		# Statt des Ereignisses ein Gebäude betreten (andere Hausfront am selben Standfeld): hinaus, nächste Seite
		if bot.in_building():
			BuildingScreen.current.leave()
			await bot._idle()
			return "Gebäude statt Ereignis (auf %s, Blick %d)" % [stand, direction]
		if bot._player() != null and bot._player().field == stand:
			return "auf %s Blick %d gegen %s: nichts" % [stand, direction, cell]
		return "von %s nach %s gegangen: nichts" % [stand, cell]
	return "auf %s Blick %d: nichts" % [stand, direction]


func _distance(map: MapLoader, cell: Vector2i) -> int:
	var player := bot._player()
	if player == null:
		return 9999
	var path := WalkthroughBot.find_path(map, player.field, cell)
	return path.size() if not path.is_empty() or player.field == cell else 9999


# --- Auswertung ----------------------------------------------------------------------------------------------------

func _started(event_id: String) -> bool:
	var prefix := event_id + "|"
	return EventRunner.coverage.keys().any(func(key: String) -> bool: return key.begins_with(prefix))


func _shown(event_id: String, depth := 0) -> bool:
	var flow: EditorFlow = _flows.get(event_id)
	if flow == null or depth > 4:
		return false
	var prefix := event_id + "|"
	for key: String in EventRunner.coverage:
		if not key.begins_with(prefix):
			continue
		var node: Dictionary = flow.nodes.get(key.split("|")[1], {})
		if not str(node.get("type", "")) in SILENT:
			return true
		# Sprung in ein anderes Ereignis (Straßenverteiler): das läuft als eigener Ablauf
		if node.get("type") == "jump" and _shown(str(node.get("event", "")), depth + 1):
			return true
		# ein stiller Knoten, dessen Ausgang weiterführt, zählt nicht; wohl aber ein Ziel hinter ihm
		var target := EventPathPlan.target(node, key.split("|")[2])
		if not target.is_empty() and not str(flow.nodes.get(target, {}).get("type", "")) in SILENT:
			return true
	return false


## Die Bedingung, an der das Ereignis still endete, mit den Abläufen, die ihre Merker setzen
func _gate_text(event_id: String) -> String:
	_current = event_id
	var flow: EditorFlow = _flows.get(event_id)
	var parts := PackedStringArray()
	var prefix := event_id + "|"
	for key: String in EventRunner.coverage:
		if not key.begins_with(prefix):
			continue
		var bits := key.split("|")
		var node: Dictionary = flow.nodes.get(bits[1], {})
		if node.get("type") != "if" or not EventPathPlan.target(node, bits[2]).is_empty():
			continue
		for condition: Dictionary in node.get("conditions", []):
			parts.append(_condition_text(condition, bits[2] == "true"))
	return "; ".join(parts) if not parts.is_empty() else "(still beendet)"


func _condition_text(c: Dictionary, wanted_false: bool) -> String:
	var kind := str(c.get("kind", ""))
	var text := ""
	var key := ""
	match kind:
		"flag":
			var wanted := bool(c.get("value", true)) != wanted_false
			text = "%s%s" % ["" if wanted else "!", c.flag]
			key = "%s=%s" % [c.flag, wanted]
		"counter":
			text = "%s %s %s" % [c.counter, c.get("op", "=="), c.get("value")]
			key = str(c.counter)
		_:
			return kind
	var by: Array = _producers.get(key, [])
	if by.is_empty() and kind == "flag" and _producers.get("%s=%s" % [c.flag, not bool(key.ends_with("true"))], []).has(_current):
		return "%s (einmalig, schon erledigt)" % text
	return "%s <- %s" % [text, ", ".join(by.slice(0, 6)) if not by.is_empty() else "KEIN ERZEUGER"]


func _load_flows() -> void:
	var dirs: Array = [GameContent.active().events_dir]
	dirs.append_array(GameContent.active().dialog_dirs)
	for dir: String in dirs:
		for file_name in DirAccess.get_files_at(dir):
			if not file_name.get_extension() in ["devt", "dtlk"]:
				continue
			var file := load(dir.path_join(file_name)) as EditorFile
			if file == null:
				continue
			for flow: EditorFlow in file.flows.values():
				_flows[flow.id] = flow
				for node: Dictionary in flow.nodes.values():
					var key := ""
					if node.get("type") == "set_flag":
						key = "%s=%s" % [node.flag, bool(node.get("value", true))]
					elif node.get("type") == "counter":
						key = str(node.counter)
					if not key.is_empty():
						if not _producers.has(key):
							_producers[key] = []
						if not flow.id in _producers[key]:
							_producers[key].append(flow.id)


func _summary() -> void:
	var counts := {}
	for result: int in results.values():
		counts[result] = counts.get(result, 0) + 1
	_line("")
	_line("Zusammenfassung: %d Ereignisse mit Auslöser-Ebenen" % results.size())
	for result: int in RESULT_NAMES:
		_line("   %-17s %d" % [RESULT_NAMES[result], counts.get(result, 0)])
	errors += counts.get(Result.NOT_FIRED, 0)


func _line(text: String) -> void:
	report.append(text)
	print(text)
