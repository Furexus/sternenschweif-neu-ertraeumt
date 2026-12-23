class_name TravelTour
extends EventTour
## Reiseteil des Ereignis-Rundgangs (G18.12): jedes feste Reiseereignis der Weltkarte im echten Reisemodus auslösen.
## Punktereignisse: die Gruppe kommt an der Kreuzung an (`TravelMode.teleport_to_junction`, wie eine Ankunft);
## Abschnittsereignisse: die Gruppe steht kurz vor dem ersten Anteil, an dem der laufende Auslöser des Abschnitts
## (`TravelRoute.event_state`) das Ereignis startet, und reist von dort zur Endkreuzung – erst in der einen, dann in der
## anderen Richtung (viele Ereignisse fragen die Herkunft). Zufalls- und Lagerereignisse zählen nicht (Würfel bzw.
## Lagernacht, eigene Prüfungen).
##
## Die Welt läuft zwischen den Versuchen weiter wie im Spiel (Questketten auf der Reise: ein Ereignis setzt den Zustand
## eines anderen Abschnitts oder einen Merker). Begonnen wird beim ersten Kontrollpunkt des Gesamtlaufs; was zu bleibt,
## kommt an jedem späteren Kontrollpunkt noch einmal – aber nur, wenn seine Torbedingung dort aufgeht bzw. der Abschnitt
## einen Auslöser hat (sonst ohne Reise übersprungen).

const TRAVEL_REPORT := "user://test_logs/travel_tour.txt"
## So lange (Sekunden) darf ein Versuch dauern
const ATTEMPT_TIMEOUT := 60.0
## So weit (Anteil der Strecke) vor dem Auslösepunkt beginnt die Gruppe
const LEAD := 0.01
## Bedingungsarten, die sich ohne laufende Reise auswerten lassen (Vorprüfung an späteren Kontrollpunkten)
const WORLD_KINDS := ["flag", "counter"]

## Ein Reiseereignis der Weltkarte, als Werte
class Marker:
	var event_id := ""
	var junction := -1
	var section := -1

	func _init(marker: TravelEventMarker) -> void:
		event_id = marker.event_id
		junction = marker.junction
		section = marker.section

## Ereignis-ID → Torbedingungen beim letzten stillen Ende: [[Bedingungsblock, genommener Ausgang]]
var _gates := {}


func run_travel() -> bool:
	EventRunner.coverage_enabled = true
	bot.ui.strategy = "random"
	bot.ui.rng.seed = 1
	var day_ms := Settings.travel_day_ms
	Settings.travel_day_ms = WalkthroughBot.TRAVEL_DAY_MS
	var markers := _markers()
	var order: Array = ["neues_spiel"]
	order.append_array(checkpoints().map(func(entry: Array) -> String: return entry[0]))
	_line("== Reise: %d feste Ereignisse, %d Kontrollpunkte" % [markers.size(), order.size()])
	for checkpoint: String in order:
		var open := markers.filter(func(marker: Marker) -> bool: return results.get(marker.event_id) != Result.SHOWN)
		if open.is_empty():
			break
		bot.errors.clear()
		if not await bot._start(checkpoint):
			continue
		await bot._debug_command("win auto on")
		var tried := 0
		for marker: Marker in open:
			if results.has(marker.event_id) and not _may_open(marker):
				continue
			tried += 1
			var begin := Time.get_ticks_msec()
			await _try_marker(marker, checkpoint)
			# Fortschritt nur auf der Konsole (nicht im Bericht): ein Versuch kann bis zu ATTEMPT_TIMEOUT dauern
			print("     [%d/%d] %s: %s (%.1f s)" % [tried, open.size(), marker.event_id,
				RESULT_NAMES[results.get(marker.event_id, Result.SKIPPED)], (Time.get_ticks_msec() - begin) / 1000.0])
		_line("   ab %s: %d offen, %d versucht" % [checkpoint, open.size(), tried])
	for marker: Marker in markers:
		var event_id := marker.event_id
		_line("   %-17s %-14s %-12s %s" % [RESULT_NAMES[results.get(event_id, Result.SKIPPED)], event_id,
			("Kreuzung %d" % marker.junction) if marker.junction >= 0 else ("Abschnitt %d" % marker.section),
			details.get(event_id, "")])
	Settings.travel_day_ms = day_ms
	_summary()
	EventRunner.coverage_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TRAVEL_REPORT.get_base_dir()))
	FileAccess.open(TRAVEL_REPORT, FileAccess.WRITE).store_string("\n".join(report) + "\n")
	return errors == 0


## Die festen Reiseereignisse (Punkt und Abschnitt) der Weltkarte, ohne Zufall und Lager; je Ereignis eins
func _markers() -> Array[Marker]:
	var world_map: WorldMap = load(TravelMode.WORLD_MAP).instantiate()
	var found: Array[Marker] = []
	var seen := {}
	for marker in world_map.event_markers():
		if marker.random or marker.camp or marker.event_id.is_empty() or seen.has(marker.event_id):
			continue
		seen[marker.event_id] = true
		found.append(Marker.new(marker))
	world_map.free()
	found.sort_custom(func(a: Marker, b: Marker) -> bool: return a.event_id.naturalnocasecmp_to(b.event_id) < 0)
	return found


## Lohnt ein neuer Versuch an diesem Kontrollpunkt? Nur wenn der Abschnitt jetzt einen Auslöser hat und keine der
## zuletzt geschlossenen Torbedingungen (Merker, Zähler) noch zu ist
func _may_open(marker: Marker) -> bool:
	if results.get(marker.event_id) in [Result.NOT_FIRED, Result.UNREACHABLE]:
		return true
	if marker.section >= 0 and GameState.world.flag(WorldState.section_state_name(marker.section)) == 0:
		return false
	var runner := EventRunner.new(null, "", null)
	for gate: Array in _gates.get(marker.event_id, []):
		var block: Dictionary = gate[0]
		if block.conditions.any(func(c: Dictionary) -> bool: return not str(c.get("kind", "")) in WORLD_KINDS):
			continue
		if EventConditions.test(runner, block) == (gate[1] == "true"):
			return false   # führt wieder in denselben stillen Ausgang
	return true


# --- Versuch -------------------------------------------------------------------------------------------------------

func _try_marker(marker: Marker, checkpoint: String) -> void:
	var event_id := marker.event_id
	var reason := ""
	EventRunner.coverage.clear()
	if marker.junction >= 0:
		reason = await _arrive(marker.junction, checkpoint)
	else:
		for backwards: bool in [false, true]:
			reason = await _cross(marker.section, backwards, checkpoint)
			if _shown(event_id) or reason.begins_with("ohne Auslöser"):
				break
	var result := Result.NOT_FIRED
	if _started(event_id):
		result = Result.SHOWN if _shown(event_id) else Result.GATED
	elif reason.begins_with("ohne Auslöser"):
		result = Result.GATED
	elif not reason.is_empty() and not reason.begins_with("vorbei"):
		result = Result.UNREACHABLE
	if result == Result.GATED and _started(event_id):
		_gates[event_id] = _gate_blocks(event_id)
	if results.has(event_id) and results[event_id] < result:
		return
	results[event_id] = result
	match result:
		Result.GATED:
			details[event_id] = reason if not _started(event_id) else _gate_text(event_id)
		Result.NOT_FIRED, Result.UNREACHABLE:
			details[event_id] = "%s (ab %s)" % [reason, checkpoint]
		_:
			details[event_id] = "ab %s" % checkpoint
	var diffs := bot.audit.check()
	if not diffs.is_empty():
		errors += 1
		_line("   FEHLER Invarianten nach %s: %s" % [event_id, ", ".join(diffs)])


## Ankunft an einer Kreuzung (Punktereignisse wie bei einer Ankunft); "" = angekommen
func _arrive(junction: int, checkpoint: String) -> String:
	var mode := await _travel_mode(junction, checkpoint)
	if mode == null:
		return "Reise nicht erreicht"
	if mode.world_map.junction(junction) == null:
		return "Kreuzung %d fehlt" % junction
	mode.teleport_to_junction(junction)
	await _settle()
	return ""


## Den Abschnitt ab kurz vor seinem ersten Auslösepunkt bis zur Endkreuzung bereisen; "" bzw. "vorbei" = gelaufen
func _cross(section: int, backwards: bool, checkpoint: String) -> String:
	var world_map: WorldMap = load(TravelMode.WORLD_MAP).instantiate()
	var data := world_map.route(section)
	var start_junction := -1
	if data != null:
		start_junction = data.to_junction if backwards else data.from_junction
	world_map.free()
	if start_junction < 0:
		return "Abschnitt %d fehlt" % section
	var mode := await _travel_mode(start_junction, checkpoint)
	if mode == null:
		return "Reise nicht erreicht"
	var route := mode.world_map.route(section)
	var state := route.event_state()
	if state == 0:
		var state_name := String(WorldState.section_state_name(section))
		var by: Array = _producers.get(state_name, [])
		return "ohne Auslöser (%s = 0 <- %s)" % [state_name, ", ".join(by.slice(0, 6)) if not by.is_empty() else "KEIN ERZEUGER"]
	var first := TravelRoute.fractions_for(state)[0]
	var from := maxf(first - LEAD, 0.0)
	mode.controller.teleport_to_route(route, 1.0 - from if backwards else from)
	if backwards:
		mode.controller.turn_back()
	mode._refresh_routes()
	mode._on_moved(mode.controller.point())
	await _settle()
	return "vorbei"


## In den Reisemodus an die Kreuzung `junction`, um 8 Uhr, Gruppe versorgt; null = nicht möglich
func _travel_mode(junction: int, checkpoint: String) -> TravelMode:
	bot.errors.clear()
	if bot._game_over() or SceneRouter.current is CampMode or SceneRouter.current is FightScreen:
		bot._close_game_menu()
		await bot._start(checkpoint)
		await bot._debug_command("win auto on")
	# Aus einem Dorfhaus (Modus „Gebäude“) direkt in die Reise: Verlassen ließe das Dorfereignis erneut laufen
	if bot.in_building() and not SceneRouter.current is BuildingMode:
		BuildingScreen.current.leave()
		await bot._idle()
	elif SceneRouter.current is BuildingMode:
		InputManager.clear_layers()   # wie beim Laden: der Haus-Kontext bliebe sonst über der Reise liegen
	for hero in GameState.all_heroes():
		if hero.dead or hero.life * 2 < hero.max_life or hero.active_disease() != 0 or hero.active_poison() != 0:
			await bot._debug_command("status %s heal" % hero.character_name)
			hero.life = hero.max_life
		hero.hunger = 0
		hero.thirst = 0
	var day := 24 * Clock.HOUR_SECONDS
	World.clock.advance(posmod(8 * Clock.HOUR_SECONDS - World.clock.time_seconds, day))
	var mode := SceneRouter.current as TravelMode
	if mode != null:
		mode.controller.teleport_to_junction(junction)
		mode._refresh_routes()
		mode._on_moved(mode.controller.point())
	else:
		SceneRouter.change_mode(&"travel", {"junction": junction})
		for i in 10:
			await bot.tree.process_frame
		mode = SceneRouter.current as TravelMode
	if mode != null:
		mode.apply_debug()
		# Was die Ankunft an der Startkreuzung auslöste (Stadtfrage, Punktereignis), erst abwarten
		await _settle()
		mode = SceneRouter.current as TravelMode
	return mode


## Warten, bis die Reise steht (an einer Kreuzung angekommen, in einem Ort oder Dorfhaus, im Lager, Spielende) oder die Zeit um ist;
## Kämpfe spielt der Computer
func _settle() -> void:
	var waited := 0.0
	while waited < ATTEMPT_TIMEOUT:
		await bot.tree.create_timer(0.1).timeout
		waited += 0.1
		var screen := SceneRouter.current as FightScreen
		if screen != null and not screen.auto_play:
			bot._take_over(screen)
		if bot._game_over() or SceneRouter.current is CampMode:
			return
		# Ein Dorfereignis hat die Gruppe in ein Haus geschickt (Modus „Gebäude“): gezeigt, fertig
		if SceneRouter.current is BuildingMode and waited > 0.5:
			return
		if SceneRouter.current_mode == &"exploration" and waited > 0.5:
			if bot.in_building():
				BuildingScreen.current.leave()
			await bot._idle()
			return
		var mode := SceneRouter.current as TravelMode
		if mode != null and not mode.controller.walking and not mode.controller.held_by(&"events") \
				and GameState.active().travel.is_at_junction() and waited > 0.5:
			return
	# Zeitlimit: Zustand auf die Konsole, damit Hänger auffallen
	var travel_mode := SceneRouter.current as TravelMode
	print("     Zeitlimit: Modus %s, Kontexte %s, Ereignissperre %d, %s, Kreuzung %s, Fenster %s" % [SceneRouter.current_mode,
		InputManager._stack.map(func(c: int) -> String: return InputManager.Context.keys()[c]), InputManager.event_lock,
		("läuft, Halt %s, beschäftigt %s" % [travel_mode.controller._holds.keys(), travel_mode.controller._busy])
			if travel_mode != null else "-",
		GameState.active().travel.is_at_junction(), bot.ui.lines.slice(-2)])


## Die stillen Ausgänge der `if`-Knoten, die das Ereignis zuletzt nahm: [[Bedingungsblock, Ausgang]]
func _gate_blocks(event_id: String) -> Array:
	var flow: EditorFlow = _flows.get(event_id)
	var blocks: Array = []
	var prefix := event_id + "|"
	for key: String in EventRunner.coverage:
		if not key.begins_with(prefix):
			continue
		var bits := key.split("|")
		var node: Dictionary = flow.nodes.get(bits[1], {})
		if node.get("type") == "if" and EventPathPlan.target(node, bits[2]).is_empty():
			blocks.append([{"combine": node.get("combine", "and"), "conditions": node.get("conditions", [])}, bits[2]])
	return blocks
