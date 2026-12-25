class_name TravelMode
extends Control
## Spielmodus Überlandreise (G10): links ein Goldrahmen (32 px) und die Weltkarte (528 × 360 ohne den
## schwarzen Rand des Kartenbilds, scrollt senkrecht mit der Gruppe), rechts die Reiseleiste (80 px,
## `TravelBar`). Bekannte Wege sind weiß, unbekannte verborgen; der Weg, den die Gruppe gerade läuft,
## ist rot und wird beim Halt weiß.
##
## Steht die Gruppe, zeigt die Kompassrose die möglichen Richtungen; ein Klick auf eine Spitze läuft
## bis zum nächsten Halt. Ein Klick auf eine bekannte Kreuzung oder einen Ort schickt die Gruppe auf dem
## kürzesten bekannten Weg dorthin (Routenplanung). Rechtsklick oder Bild↑ öffnet das Reisemenü, Esc
## das Spielmenü. Tasten wie im Original: w Wetter, l Landschaft, p Weg, s Geschwindigkeit,
## h/F1 Helden, F4 Datum. Solange ein Fenster offen ist, steht die Reise.
##
## Orte (G10.5, `TravelPlaces`): Erreicht die Gruppe eine Kreuzung, fragt eine Stadt, ob sie betreten
## werden soll (FEATURE 28), dann läuft das Punktereignis der Kreuzung. Beendet es die Route
## (`route_ends_here`) oder setzt es ein Sonderziel, geht es dorthin bzw. in den Ort der Kreuzung; im
## Sumpf betritt die Gruppe den Dungeon, wenn das Ereignis sie hineinschickt. Hält die Gruppe an einer
## Kreuzung ohne Ereignis, meldet das Original „Ihr habt die nächste Kreuzung erreicht.“ bzw. „… den
## Endpunkt der geplanten Route“.
##
## Halte (G10.7, `REISE.md` §8): Zwischen 18 und 20 Uhr fragt das Spiel einmal je Abschnitt, ob die
## Gruppe ein Lager aufschlägt (FEATURE 3–5); ab 20 Uhr bis 6 Uhr muss sie es (FEATURE 6, Schlaf −2), außer
## auf dem Boot. Ist sie erschöpft, kann sie nicht weiter (FEATURE 22) und lagert ebenfalls.
##
## Ereignisse (G10.8): Abschnittsereignisse laufen an ihren Anteilen der Route, Zufallsereignisse je
## passiertem Routenpunkt mit der Chance ihres Start-Knotens (0,5 % = W200, nur auf ihren Strecken), Punkt-
## ereignisse bei der Ankunft. Alles läuft nacheinander (Warteschlange); solange steht die Reise, und das
## Ende eines Abschnitts wartet. Was die Reisebedingungen der Ereignisse sehen (Phase, Herkunft,
## Marschrichtung, Landschaft), steht in `event_context`.
##
## Debug (G10.4, Befehl `travel`, Werte in `Settings`): alle Wege zeigen, Orte und Ereignisse bzw.
## Kreuzungs-IDs beschriften, Zeitraffer; im Debug-Modus versetzt Strg+Linksklick die Gruppe an die
## Kreuzung oder auf die Route unter der Maus (ebenso der nächste Klick nach `travel teleport`).

## Kartenname der Gruppe auf Reisen (`Party.map`, Ortsbedingung der Ereignisse „OVERLAND“)
const MAP_NAME := "OVERLAND"
## Musik der Reise: Stück 22 GMTRAVEL (35 SBTRAVEL ist dieselbe CD-Spur 19)
const TRAVEL_MUSIC := 22
const WORLD_MAP := "res://assets/nlt/travel/world_map.tscn"
const CHARACTER_SCREEN := "res://ui/screens/CharacterScreen.tscn"
## Fangradius eines Klicks auf Kreuzung oder Ort in Kartenpixeln
const CLICK_RADIUS := 6.0
const TRAIL_COLOR := Color(0.9, 0.1, 0.1)
## Eigener Hinweis (kein Originaltext), wenn kein bekannter Weg zum angeklickten Ziel führt
const TEXT_NO_PATH := "Dorthin kennt Ihr keinen Weg."
## D-19 (Nutzerentscheidung 12.12.2026): unterwegs bleibt die Kompassrose mit Vorwärts- und Rückwärtsrichtung; ein
## Klick auf die Gegenrichtung oder ein Klick in die Karte (Anhalten) fragt, ob die Gruppe umkehrt
const TEXT_TURN_BACK_ASK := "Wollt Ihr umkehren?"
const TEXT_HALT_ASK := "Ihr haltet an. Wollt Ihr umkehren?"
const HOLD_TURN_BACK := &"turn_back_question"
## Haltegrund, solange ein Fenster oder Bildschirm offen ist bzw. eine Ankunft läuft
const HOLD_WINDOW := &"window"
const HOLD_ARRIVAL := &"arrival"
## FEATURE: Meldungen am Ziel der Route und an der nächsten Kreuzung; GLOBLTXT „Ja“, „Nein“
const TEXT_PLAN_END := 30
const TEXT_NEXT_JUNCTION := 35
const TEXT_YES := 446
const TEXT_NO := 447
## FEATURE: Abendfrage mit „Lagerplatz suchen“/„Weitermarschieren“, Nachtlager, Erschöpfung
const TEXT_EVENING := 3
const TEXT_SEEK_CAMP := 4
const TEXT_MARCH_ON := 5
const TEXT_NIGHT_CAMP := 6
const TEXT_EXHAUSTED := 22
## Treffen mit der eigenen Teilgruppe: „… Lagerfeuer … Eure eigenen Kameraden … gesellen?“ bzw. bei einer
## Gruppe, in der niemand handeln kann, „… niedergebranntes Lagerfeuer … Eure Kameraden …“
const TEXT_OWN_GROUP := 36
const TEXT_OWN_GROUP_DOWN := 80
## Abendfrage ab 18 Uhr, Nachtlager ab 20 bis 6 Uhr; das Zwangslager kostet 2 auf den Schlaf
const EVENING_HOUR := 18
const NIGHT_HOUR := 20
const MORNING_HOUR := 6
const NIGHT_CAMP_SLEEP := -2
## Marschrichtung je Himmelsrichtung 0 = N … 7 = NW als Quadrant der Ereignisse (N/NO, O/SO, S/SW, W/NW)
const HEADINGS: PackedStringArray = ["n", "n", "e", "e", "s", "s", "w", "w"]

## Fangradius beim Versetzen auf eine Route
const TELEPORT_RADIUS := 8.0

var world_map: WorldMap
var controller: TravelController
var menus: TravelMenus
var _start_junction := -1
## Zuletzt gezeigter Zustand der Leiste (nur bei Änderung neu zeichnen)
var _bar_state := []
## Anzeigedauer eines Spieltags aus der Szene (Debug-Zeitraffer ersetzt sie)
var _scene_day_ms := 0
## Der nächste Linksklick auf die Karte versetzt die Gruppe (`travel teleport`)
var teleport_armed := false
var _labels: TravelDebugLabels
## Fenster der Ankunft und der Punktereignisse; Prüfläufe setzen `Ui.event_ui_override` (gilt für jeden neuen
## Reisemodus, auch nach einem Ortswechsel)
var event_ui: EventUi = Ui.event_ui()
## Ein Punktereignis hat die Route beendet (`route_ends_here`)
var _route_ended := false
## Ankunft an einer Kreuzung, während ihre Punktereignisse laufen (Kennzeichen für das Fortsetzen nach dem Laden)
var _arrival := {}
## Der laufende Weg ist eine Routenplanung (Meldung am Endpunkt)
var _planned := false
## Gegenrichtung der Kompassrose unterwegs (D-19)
var _walk_back_direction := -1
## Was unterwegs von selbst geschieht (G10.6)
var _underway: TravelUnderway
## Der laufende Reisemodus (für die Reisebedingungen und Engine-Funktionen der Ereignisse)
static var active: TravelMode
## Heldenleiste: Lage wie die Portraits der 3D-Ansicht (`ui/hud/Hud.tscn`)
const HERO_BAR_LEFT := 19
const HERO_BAR_STEP := 80
const HERO_BAR_TOP := 294
const HERO_BAR_SIZE := 64
## Lage beim Auslösen des laufenden Ereignisses: {"route", "from", "fraction", "point", "heading"}
var event_context := {}
## Von Ereignissen gesetzt: Weg der Umkehr (`set_route`) bzw. der Bootsfahrt (`boat_route`), Kreuzungen
var pending_route := PackedInt32Array()
var pending_boat := PackedInt32Array()
## Die Ereignisse laufen nacheinander
var _queue: Array[Callable] = []
var _queue_running := false
## Das Lager kam, während ein Ereignis lief (Nacht und Abschnittsereignis im selben Takt): es folgt danach
var _camp_after_events := false
## Das zuletzt gestartete Ereignis (Debug, Prüfläufe)
var last_event := ""
## Chance der Zufallsereignisse je Routenpunkt in Prozent (Ereignis-ID → Chance)
var _random_chances := {}

@onready var _viewport: SubViewport = %MapViewport
@onready var _map_view: SubViewportContainer = %MapView
@onready var _trail: Line2D = %Trail
@onready var _marker: TravelPartyMarker = %PartyMarker
@onready var _camera: Camera2D = %Camera
@onready var _bar: TravelBar = %TravelBar
@onready var _compass: CompassRose = %Compass


## Vor dem Einhängen: `junction` = Startkreuzung (setzt eine vorhandene Reiselage dorthin)
func configure(options: Dictionary) -> void:
	_start_junction = int(options.get("junction", -1))
	if options.has("junction") and GameState.active().travel != null:
		GameState.active().travel.stop_at(_start_junction)


func _ready() -> void:
	Ambience.set_source(self, Ambience.travel_kind)
	menus = TravelMenus.new(self)
	world_map = load(WORLD_MAP).instantiate()
	_viewport.add_child(world_map)
	_viewport.move_child(world_map, 0)
	var party := GameState.active()
	party.map = MAP_NAME
	controller = %Controller
	controller.setup(world_map, party, _start_junction)
	controller.moved.connect(_on_moved)
	controller.section_finished.connect(func(_route: TravelRoute) -> void: _refresh_routes())
	controller.stopped.connect(func(junction: int) -> void:
		_refresh_routes()
		_on_moved(controller.point())
		_enqueue(_on_junction_reached.bind(junction, true)))
	controller.junction_passed.connect(func(junction: int) -> void:
		_refresh_routes()
		_enqueue(_on_junction_reached.bind(junction, false)))
	controller.progressed.connect(_on_progressed_events)
	active = self
	_play_travel_music()
	_underway = TravelUnderway.new(controller, _say, func(event_id: String) -> void:
		_enqueue(run_event.bind(TravelPlaces.event_path(event_id), event_id, _context(controller.current_route(), ""))))
	controller.progressed.connect(func(_route: TravelRoute, _before: float, _after: float) -> void: _check_own_groups())
	controller.progressed.connect(func(_route: TravelRoute, _before: float, _after: float) -> void: _check_halts())
	_trail.default_color = TRAIL_COLOR
	_labels = TravelDebugLabels.new()
	_labels.world_map = world_map
	_viewport.add_child(_labels)
	_scene_day_ms = controller.ms_per_day
	apply_debug()
	(%FrameWood as TextureRect).texture = _bar.wood_texture()
	(%FrameBorderLeft as TextureRect).texture = _bar.border_texture()
	(%FrameBorderRight as TextureRect).texture = _bar.border_texture()
	_bar.info_requested.connect(func(kind: TravelBar.Info) -> void: _with_hold(show_info.bind(kind)))
	_bar.logo_pressed.connect(func() -> void: _with_hold(LogoMenu.run))
	_bar.options_pressed.connect(func() -> void: _with_hold(menus.options_menu))
	_bar.heroes_pressed.connect(show_heroes)
	_compass.direction_chosen.connect(_on_direction_chosen)
	_refresh_routes()
	_on_moved(controller.point())
	_check_swamp_exit.call_deferred()
	_check_building_return.call_deferred()
	if controller.walking:
		_check_exhausted.call_deferred()
	_check_cold_camp.call_deferred()


## Die Frage nach der eigenen Teilgruppe kam schon ([bp−9])
var _met_group := false


func map_name() -> String:
	return MAP_NAME


func _exit_tree() -> void:
	if active == self:
		active = null


## Eine Aufgabe (Ankunft, Ereignis) in die Warteschlange; sie laufen nacheinander, solange steht die Reise
func _enqueue(job: Callable) -> void:
	_queue.append(job)
	if _queue_running:
		return
	_queue_running = true
	controller.hold(&"events")
	while not _queue.is_empty() and is_inside_tree():
		await _queue.pop_front().call()
	_queue_running = false
	if is_inside_tree():
		controller.release(&"events")
		if _camp_after_events:
			_camp_after_events = false
			start_camp()


## Nach jedem Takt: Abschnittsereignisse an ihren Anteilen, sonst Zufallsereignisse je Routenpunkt
func _on_progressed_events(route: TravelRoute, before: float, after: float) -> void:
	var here := controller.position()
	var fired := false
	# Der laufende Auslöser des Abschnitts (SECTION Byte 8): 0 = Zufallsbegegnungen, sonst das Abschnittsereignis
	var state := route.event_state()
	for marker in _markers_of(route.section):
		if marker.random:
			continue
		var fractions := marker.fractions if marker.fixed else TravelRoute.fractions_for(state)
		if marker.middle_too and state >= 50:
			fractions.append(0.5)
		for fraction in fractions:
			# Die Anteile zählen in Laufrichtung (Byte 8 des Originals gilt in beiden Richtungen gleich)
			if before < fraction and fraction <= after:
				fired = true
				_enqueue(run_event.bind(marker.event_path(), marker.event_id, _context(route, _point_name(fraction))))
	if fired or here.boat or state != 0:
		return
	var points := int(floor(after * route.pixel_length())) - int(floor(before * route.pixel_length()))
	for marker in _markers_of(route.section):
		if not marker.random:
			continue
		var chance := _random_chance(marker)
		var what := I18n.t("Reiseereignis %s") % RollLog.event_name((load(marker.event_path()) as EditorFile).flow(str(marker.event_id)))
		for i in points:
			if GameState.rules.dice.about(what, roundi(chance * 100.0)).between(1, 10000) <= roundi(chance * 100.0):
				_enqueue(run_event.bind(marker.event_path(), marker.event_id, _context(route, "")))
				return


func _play_travel_music() -> void:
	if Music.current == null or Music.current.id != TRAVEL_MUSIC:
		Music.play_id(TRAVEL_MUSIC)


## Ein Ereignis der Editor-Dateien laufen lassen, mit der Lage `context` für die Reisebedingungen. `after`: was nach
## einem geladenen Lauf noch kommt (`after_resumed`; Kreuzung: die übrigen Punktereignisse und die Ankunft)
func run_event(path: String, event_id: String, context: Dictionary, after := {"kind": "travel"}) -> void:
	var file: Variant = load(path) if not path.is_empty() else null
	if not file is EditorFile or (file as EditorFile).flow(event_id) == null:
		return
	event_context = context
	last_event = event_id
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(file, event_id, heroes[0] if not heroes.is_empty() else null)
	runner.ui = event_ui
	runner.after = after
	await runner.run()
	_event_finished()


## Nach jedem Ereignis: Heldenleiste weg, Reisemusik, Lage vergessen, Wege neu
func _event_finished() -> void:
	hide_hero_bar()
	if is_inside_tree():
		# Hat das Ereignis eigene Musik gespielt (A37: F037), geht danach die Reisemusik weiter
		_play_travel_music()
		event_context = {}
		_refresh_routes()


# --- Speichern während eines Reiseereignisses (29.11.2026) ---------------------------------------------------------

## Was der Reisemodus während eines Ereignisses nur bei sich hält (Teil des Speicherpunkts, `SaveSerializer`): Lage des
## Ereignisses, Weg der Umkehr bzw. Bootsfahrt, Routenende, Routenplanung
func save_state() -> Dictionary:
	var context := {}
	if not event_context.is_empty():
		context = event_context.duplicate()
		context.route = (event_context.route as TravelRoute).section if event_context.get("route") is TravelRoute else -1
	return {"context": context, "pending_route": Array(pending_route), "pending_boat": Array(pending_boat),
		"route_ended": _route_ended, "planned": _planned}


## Nach dem Laden, bevor das Ereignis weiterläuft
func restore(state: Dictionary) -> void:
	var context: Dictionary = state.get("context", {})
	if not context.is_empty():
		context = context.duplicate()
		var section := int(context.get("route", -1))
		context.route = world_map.route(section) if section >= 0 else null
		context.from = int(context.get("from", -1))
		context.fraction = float(context.get("fraction", 0.0))
	event_context = context
	pending_route = PackedInt32Array(state.get("pending_route", []))
	pending_boat = PackedInt32Array(state.get("pending_boat", []))
	_route_ended = bool(state.get("route_ended", false))
	_planned = bool(state.get("planned", false))
	controller.hold(&"events")   # die Reise steht, bis das Ereignis und was danach kommt fertig sind


## Ein geladenes Ereignis lief zu Ende: wie nach `run_event`; an einer Kreuzung die übrigen Punktereignisse und die Ankunft
func after_resumed(tag: Dictionary, _runner: EventRunner) -> void:
	_event_finished()
	if is_inside_tree() and str(tag.get("kind", "")) == "travel_point":
		var junction_id := int(tag.get("junction", -1))
		controller.hold(HOLD_ARRIVAL)
		await run_point_events(junction_id, int(tag.get("marker", -1)) + 1)
		if is_inside_tree():
			await _arrived(junction_id, bool(tag.get("stopping", true)), bool(tag.get("announce", true)),
				bool(tag.get("swamp_before", false)), true)
	if is_inside_tree():
		controller.release(&"events")


## Heldenleiste über der Reisekarte (Knoten „Medien/Effekte“, Original `show_hero_bar` in A181/A209): die Portraits der
## aktiven Gruppe unten, wie in der 3D-Ansicht; verschwindet, wenn das Ereignis zu Ende ist
func show_hero_bar() -> void:
	hide_hero_bar()
	var bar := Control.new()
	bar.name = "HeroBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in GameState.active().members.size():
		var hero: Hero = GameState.active().members[i]
		var portrait := TextureRect.new()
		portrait.texture = hero.current_portrait() if hero != null else null
		portrait.position = Vector2(HERO_BAR_LEFT + i * HERO_BAR_STEP, HERO_BAR_TOP)
		portrait.size = Vector2(HERO_BAR_SIZE, HERO_BAR_SIZE)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(portrait)
	add_child(bar)


func hide_hero_bar() -> void:
	var bar := get_node_or_null(^"HeroBar")
	if bar != null:
		bar.free()


## Lage der Gruppe für die Reisebedingungen: Abschnitt, Herkunftskreuzung, Anteil, Prüfpunkt, Richtung
func _context(route: TravelRoute, point: String) -> Dictionary:
	var here := controller.position()
	if route == null:
		return {"route": null, "from": _came_from(), "fraction": 0.0, "point": point, "heading": ""}
	return {"route": route, "from": here.junction, "fraction": controller.fraction(), "point": point,
		"heading": HEADINGS[route.direction_at(here.junction)]}


## Die Kreuzung, von der die Gruppe zuletzt kam (an einer Kreuzung: der Anfang des letzten Abschnitts)
func _came_from() -> int:
	var here := controller.position()
	if not here.is_at_junction() or here.walked.is_empty():
		return here.junction
	return world_map.route(here.walked[-1]).other_end(here.junction)


static func _point_name(fraction: float) -> String:
	if is_equal_approx(fraction, 0.5):
		return "half"
	if is_equal_approx(fraction, 1.0 / 30.0):
		return "p1_30"
	if is_equal_approx(fraction, 29.0 / 30.0):
		return "p29_30"
	return "end" if is_equal_approx(fraction, 1.0) else ""


func _markers_of(section: int) -> Array[TravelEventMarker]:
	var result: Array[TravelEventMarker] = []
	result.assign(world_map.event_markers().filter(func(marker: TravelEventMarker) -> bool:
		return marker.junction < 0 and marker.section == section and not marker.camp))
	return result


## Chance eines Zufallsereignisses je Routenpunkt (Start-Knoten `trigger.chance`, in Prozent)
func _random_chance(marker: TravelEventMarker) -> float:
	if not _random_chances.has(marker.event_id):
		var file: Variant = load(marker.event_path())
		var flow: EditorFlow = (file as EditorFile).flow(marker.event_id) if file is EditorFile else null
		var trigger: Variant = flow.start().get("trigger") if flow != null else null
		var chance := 0.0
		if trigger is Dictionary and trigger.get("chance") != null:
			chance = float(trigger.chance)
		_random_chances[marker.event_id] = chance
	return _random_chances[marker.event_id]


func _live_context() -> Dictionary:
	return event_context if not event_context.is_empty() else _context(controller.current_route(), "")


## Reiseteil für die Bedingungen der Ereignisse (`EventConditions`): Phasen des Abschnitts
## (Anfang < 1/8, Mitte 1/3 … 2/3, Ende > 7/8, dazwischen keine) und der Prüfpunkt
func travel_phases() -> PackedStringArray:
	var context := _live_context()
	var phases := PackedStringArray()
	if context.route != null:
		var fraction: float = context.fraction
		if fraction < 1.0 / 8.0:
			phases.append("start")
		elif fraction >= 1.0 / 3.0 and fraction <= 2.0 / 3.0:
			phases.append("middle")
		elif fraction > 7.0 / 8.0:
			phases.append("end")
	if not str(context.point).is_empty():
		phases.append(context.point)
	return phases


func travel_from() -> int:
	return _live_context().from


## Marschrichtung als Quadrant n/e/s/w (N/NO, O/SO, S/SW, W/NW)
func travel_heading() -> String:
	return _live_context().heading


func travel_landscape() -> String:
	var context := _live_context()
	var landscape: int = (context.route as TravelRoute).landscape if context.route != null else controller.position().landscape
	return TravelRoute.LANDSCAPE_IDS[clampi(landscape, 0, TravelRoute.LANDSCAPE_IDS.size() - 1)]


## Engine `set_route`: Weg für die nächste Umkehr (leer = die Route ist gelöscht)
func set_route(junctions: PackedInt32Array) -> void:
	pending_route = junctions
	controller.position().plan = PackedInt32Array()


## Knoten `turn_back`: mitten im Abschnitt umdrehen; an einer Kreuzung den Weg von `set_route` gehen,
## sonst zurück auf dem letzten Abschnitt
func turn_back() -> void:
	if controller.current_route() != null:
		controller.turn_back()
	elif not pending_route.is_empty():
		controller.stop_here()
		controller.walk_path(pending_route)
	else:
		controller.walk_back()
	pending_route = PackedInt32Array()
	_refresh_routes()


## Engine `boat_end_at`: die Bootsfahrt endet an Kreuzung `junction` (bekannt), die Route ist gelöscht
func boat_end_at(junction: int) -> void:
	pending_boat = PackedInt32Array()
	controller.teleport_to_junction(junction)
	_refresh_routes()
	_on_moved(controller.point())


## Die Gruppe erreicht eine Kreuzung (im Durchlauf `stopping` = false): Stadtfrage, Punktereignis,
## Routenende und Sonderziel, Sumpf, Meldung beim Halt
func _on_junction_reached(junction_id: int, stopping: bool, announce := true) -> void:
	controller.hold(HOLD_ARRIVAL)
	var junction := world_map.junction(junction_id)
	if TravelPlaces.asks_to_enter(junction) and await _ask(NltTexts.text("FEATURE", TravelPlaces.TEXT_ENTER_TOWN)):
		TravelPlaces.enter_at(junction)
		return
	_route_ended = false
	var swamp_before := GameState.world.is_set(TravelPlaces.SWAMP_FLAG)
	_arrival = {"kind": "travel_point", "junction": junction_id, "stopping": stopping, "announce": announce,
		"swamp_before": swamp_before}
	var had_event := await run_point_events(junction_id)
	_arrival = {}
	if not is_inside_tree():
		return
	# hier Zurückgelassenes (Forum B-35) wieder anbieten
	if LeftItems.any_here():
		await LeftItems.offer_here(Ui.event_ui())
		if not is_inside_tree():
			return
	await _arrived(junction_id, stopping, announce, swamp_before, had_event)


## Nach den Punktereignissen einer Kreuzung: Routenende, Sonderziel, Sumpf, Bootsfahrt, Meldung beim Halt
func _arrived(junction_id: int, stopping: bool, announce: bool, swamp_before: bool, had_event: bool) -> void:
	var junction := world_map.junction(junction_id)
	var state := GameState.world.flag(TravelPlaces.STATE_FLAG)
	if _route_ended or TravelPlaces.SPECIAL_TARGETS.has(state):
		controller.stop_here()
		if TravelPlaces.enter_special(state):
			return
		if TravelPlaces.arrival_at_end(junction) and junction.arrival_map != TravelPlaces.SWAMP_MAP:
			TravelPlaces.enter_at(junction)
			return
	if junction != null and junction.arrival_map == TravelPlaces.SWAMP_MAP and not swamp_before \
			and GameState.world.is_set(TravelPlaces.SWAMP_FLAG):
		controller.stop_here()
		TravelPlaces.enter_at(junction)
		return
	if state == TravelPlaces.STATE_CONTINUE:
		GameState.world.set_flag(TravelPlaces.STATE_FLAG, 0)
	if not pending_boat.is_empty():
		var boat := pending_boat
		pending_boat = PackedInt32Array()
		controller.stop_here()
		controller.walk_path(boat, true)
	if stopping and announce and not had_event and not controller.walking:
		await _say(NltTexts.text("FEATURE", TEXT_PLAN_END if _planned else TEXT_NEXT_JUNCTION))
	if stopping:
		_planned = false
	controller.release(HOLD_ARRIVAL)
	_refresh_routes()
	_on_moved(controller.point())


## Die Punktereignisse der Kreuzung laufen lassen (ab dem Marker `first`, nach dem Laden); false = es gibt keins
func run_point_events(junction_id: int, first := 0) -> bool:
	var found := false
	var markers := world_map.event_markers()
	for index in range(first, markers.size()):
		var marker := markers[index]
		if marker.junction != junction_id or marker.event_path().is_empty():
			continue
		var file: Variant = load(marker.event_path())
		if not file is EditorFile or (file as EditorFile).flow(marker.event_id) == null:
			continue
		found = true
		var after := {"kind": "travel"}
		if not _arrival.is_empty():
			after = _arrival.duplicate()
			after["marker"] = index
		await run_event(marker.event_path(), marker.event_id, _context(null, ""), after)
		if not is_inside_tree():
			break
	return found


## Ins Lager (Abend, Nacht, Erschöpfung, „Reise unterbrechen“); die Reise setzt danach an derselben
## Stelle fort (`Party.travel`)
func start_camp() -> void:
	# Läuft noch ein Ereignis (Nachtmeldung und Abschnittsereignis im selben Takt), erst danach – sonst ersetzte das
	# Lager dessen Kampf, und das Ereignis wartete für immer auf das Kampfende. Ersetzt das Ereignis die Reise (Kampf),
	# fragt die neue Reise beim nächsten Takt selbst wieder nach dem Lager.
	if _queue_running:
		_camp_after_events = true
		return
	controller.hold(&"camp")
	var route := shown_route()
	if route != null:
		controller.position().landscape = route.landscape
	if SceneRouter.slot != null:
		SceneRouter.change_mode(&"camp", {"new": true})


## Treffen mit einer eigenen Teilgruppe nach jedem Takt: Steht eine andere Gruppe auf der Reise in Reichweite,
## kommt die Frage, ob man sich zu ihr gesellt; „Ja“ unterbricht die Reise (Lager, dort „Gruppen vereinen“). Der Merker
## `_met_group` verhindert die Frage, solange man in Reichweite bleibt; eine Gruppe außer Reichweite löscht ihn (wie
## das Original, ein Merker für alle Gruppen).
func _check_own_groups() -> void:
	if TravelPlaces.is_game_over():
		return
	for meeting in GroupChoices.travel_meetings(controller.speed):
		if not meeting[1]:
			_met_group = false
		elif not _met_group:
			_met_group = true
			var text := TEXT_OWN_GROUP if GroupChoices.can_lead(meeting[0]) else TEXT_OWN_GROUP_DOWN
			_enqueue(func() -> void:
				if await _ask(NltTexts.text("FEATURE", text).replace("@", " ")):
					start_camp())


## Abendfrage und Nachtlager nach jedem Takt
func _check_halts() -> void:
	var here := controller.position()
	if not controller.walking or here.boat or controller.held_by(&"halt") or controller.held_by(&"camp"):
		return
	var hour: int = World.clock.hour()
	if hour >= NIGHT_HOUR or hour < MORNING_HOUR:
		controller.hold(&"halt")
		await _say(NltTexts.text("FEATURE", TEXT_NIGHT_CAMP).replace("@", " "))
		GameState.world.add_to_flag(CampMode.SLEEP_FLAG, NIGHT_CAMP_SLEEP)
		start_camp()
	elif hour >= EVENING_HOUR and not here.evening_asked:
		here.evening_asked = true
		controller.hold(&"halt")
		var choice := await event_ui.show_text("", NltTexts.text("FEATURE", TEXT_EVENING), {},
			[{"text": NltTexts.text("FEATURE", TEXT_SEEK_CAMP)}, {"text": NltTexts.text("FEATURE", TEXT_MARCH_ON)}], false)
		if choice == 0:
			start_camp()
		else:
			controller.release(&"halt")


## Nach einem Bad im Eiswasser will die Gruppe lagern (`ColdBath`), sobald das Ereignis mit dem Kampf vorbei ist
func _check_cold_camp() -> void:
	if not ColdBath.camp_wanted:
		return
	ColdBath.camp_wanted = false
	controller.hold(&"halt")
	while is_inside_tree() and EventRunner.is_any_running():
		await get_tree().process_frame
	if is_inside_tree():
		start_camp()


## Erschöpft? Dann „In Eurer momentanen Verfassung …“ und ins Lager; true = so
func _check_exhausted() -> bool:
	if not GameState.rules.camp.exhausted(controller.party.members):
		return false
	controller.hold(&"halt")
	# Kein marschfähiger Held mehr: Spielende (Reisezustand 1)
	if not controller.party.members.any(func(hero: Hero) -> bool: return hero != null and hero.can_act()):
		if not await FightAftermath.next_group():   # eine andere Gruppe kann noch: mit ihr weiter
			TravelPlaces.game_over()   # den Bildschirm zeigt `GameOver` (G13.2)
		return true
	await _say(NltTexts.text("FEATURE", TEXT_EXHAUSTED).replace("|", " "))
	start_camp()
	return true


## Engine `route_ends_here`: die Route endet an dieser Kreuzung
func end_route() -> void:
	_route_ended = true
	controller.stop_here()


## Engine `route_back`: zurück zur vorigen Kreuzung
func route_back() -> void:
	controller.walk_back()
	_refresh_routes()


## Kommt die Gruppe aus dem Sumpf (Ausgang = Kreuzung), läuft das Sumpfereignis mit dem Abschiedstext
## (Sumpfkreuzung → G-Altsvelltsümpfe)
func _check_swamp_exit() -> void:
	var junction := world_map.junction(controller.position().junction)
	if controller.position().is_at_junction() and junction != null and junction.arrival_map == TravelPlaces.SWAMP_MAP \
			and GameState.world.is_set(TravelPlaces.SWAMP_FLAG):
		controller.hold(HOLD_ARRIVAL)
		await run_point_events(junction.id)
		if is_inside_tree():
			controller.release(HOLD_ARRIVAL)


## Zurück aus einem Gebäude des Dorfs (Reisezustand 4): Das Punktereignis der Kreuzung läuft erneut wie bei der
## Ankunft (Rückkehrtext, wieder hinein oder den Ort verlassen)
func _check_building_return() -> void:
	if GameState.world.flag(TravelPlaces.STATE_FLAG) == TravelPlaces.STATE_BUILDING \
			and controller.position().is_at_junction():
		await _on_junction_reached(controller.position().junction, true, false)


func _ask(text: String) -> bool:
	return await event_ui.show_text("", text, {}, [{"text": NltTexts.text("GLOBLTXT", TEXT_YES)},
		{"text": NltTexts.text("GLOBLTXT", TEXT_NO)}], false) == 0


func _say(text: String) -> void:
	await event_ui.show_text("", text, {}, [], false)


## Debug-Einstellungen anwenden (`Settings.travel_*`, Befehl `travel`)
func apply_debug() -> void:
	_labels.show_places_and_events = Settings.travel_labels
	_labels.show_junctions = Settings.travel_junction_ids
	controller.ms_per_day = Settings.travel_day_ms if Settings.travel_day_ms > 0 else _scene_day_ms
	controller.speed_factor = 1.0 if Settings.travel_day_ms > 0 else Settings.travel_speed
	_refresh_routes()


## Debug: Gruppe an die Kreuzung bzw. auf die Route unter `point` (Kartenkoordinaten) versetzen;
## false = nichts in der Nähe
func teleport_at(point: Vector2) -> bool:
	var best_junction: TravelJunction = null
	for junction in world_map.junctions():
		if junction.position.distance_to(point) <= CLICK_RADIUS and (best_junction == null
				or junction.position.distance_to(point) < best_junction.position.distance_to(point)):
			best_junction = junction
	if best_junction != null:
		teleport_to_junction(best_junction.id)
		return true
	else:
		var best_route: TravelRoute = null
		var best: Array = [0.0, TELEPORT_RADIUS]
		for route in world_map.routes():
			var found := route.nearest_fraction(point)
			if found[1] <= best[1]:
				best = found
				best_route = route
		if best_route == null:
			return false
		controller.teleport_to_route(best_route, best[0])
	_refresh_routes()
	_on_moved(controller.point())
	return true


## Debug: Gruppe an die Kreuzung `junction_id` versetzen; Stadtfrage und Punktereignis laufen wie bei
## einer Ankunft, nur ohne Haltemeldung
func teleport_to_junction(junction_id: int) -> void:
	controller.teleport_to_junction(junction_id)
	_refresh_routes()
	_on_moved(controller.point())
	_on_junction_reached(junction_id, true, false)


func _process(_delta: float) -> void:
	if InputManager.is_active(InputManager.Context.TRAVEL):
		controller.release(HOLD_WINDOW)
	else:
		controller.hold(HOLD_WINDOW)
	_update_bar()
	_update_compass()
	_marker.standing = not controller.walking or controller.is_held()


## Der Abschnitt, den Landschaftsbild und Infotexte zeigen: der laufende, sonst der zuletzt gelaufene,
## sonst einer an der Kreuzung
func shown_route() -> TravelRoute:
	if controller.current_route() != null:
		return controller.current_route()
	var here := controller.position()
	if not here.walked.is_empty():
		return world_map.route(here.walked[-1])
	var exits := world_map.graph().exits(here.junction)
	return exits[0].route if not exits.is_empty() else null


## Infotext (Klick auf die Leiste, Reiseinformationen, Tasten w/l/p/s)
func show_info(kind: TravelBar.Info) -> void:
	var route := shown_route()
	var value := 0
	match kind:
		TravelBar.Info.SPEED:
			value = controller.speed_stage(true)
		TravelBar.Info.WEATHER:
			value = World.weather.level()
		TravelBar.Info.LANDSCAPE:
			value = route.landscape if route != null else 0
		TravelBar.Info.ROAD:
			value = route.street if route != null else 0
	await Ui.message(TravelBar.info_text(kind, value))


## Helden anschauen: der Charakterbildschirm über der Karte
func show_heroes() -> void:
	var screen := get_node_or_null("CharacterScreen") as CharacterScreen
	if screen == null:
		screen = (load(CHARACTER_SCREEN) as PackedScene).instantiate()
		screen.name = "CharacterScreen"
		add_child(screen)
	var heroes := GameState.active_heroes()
	if not heroes.is_empty():
		screen.open_for(heroes[0])


func _with_hold(action: Callable) -> void:
	controller.hold(&"menu")
	await action.call()
	controller.release(&"menu")


func _update_bar() -> void:
	var route := shown_route()
	var state := [route, World.weather.level(), SkyState.now(SkyState.Place.CITY).display_day, controller.speed_stage()]
	if state != _bar_state:
		_bar_state = state
		_bar.show_state(route, state[1], state[2], state[3])


func _update_compass() -> void:
	var here := controller.position()
	var standing := not controller.walking and here.is_at_junction()
	var underway := controller.walking and controller.current_route() != null and not controller.is_held()
	_compass.visible = standing or underway
	if underway:
		var ahead := walking_direction()
		_walk_back_direction = (ahead + 4) % 8
		var both := (1 << ahead) | (1 << _walk_back_direction)
		if both != _compass.directions:
			_compass.directions = both
		_compass.place_in(Rect2(_map_view.position, _map_view.size), _viewport.get_canvas_transform() * controller.point())
		return
	if not standing:
		return
	var directions := world_map.graph().directions(here.junction) & world_map.known_directions(here.junction)
	if directions != _compass.directions:
		_compass.directions = directions
	var figure := _viewport.get_canvas_transform() * controller.point()
	_compass.place_in(Rect2(_map_view.position, _map_view.size), figure)


## Marschrichtung unterwegs als Richtung der Kompassrose (0 = Nord, im Uhrzeigersinn), aus dem Weg vor der Figur
func walking_direction() -> int:
	var route := controller.current_route()
	if route == null:
		return 0
	var line := _oriented(route, controller.position().junction)
	var walked := route.pixel_length() * controller.fraction()
	var here := controller.point()
	var ahead := line[line.size() - 1]
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
		if length > walked + 1.0:
			ahead = line[i]
			break
	var step := ahead - here
	if step.length() < 0.01:
		step = line[line.size() - 1] - line[0]
	return posmod(roundi(atan2(step.x, -step.y) / (PI / 4.0)), 8)


## D-19: unterwegs auf Nachfrage umkehren (Gegenrichtung der Kompassrose, Anhalten per Klick in die Karte)
func ask_turn_back(text: String) -> void:
	if controller.is_held() or controller.current_route() == null:
		return
	controller.hold(HOLD_TURN_BACK)
	if await _ask(I18n.t(text)):
		controller.turn_back()
		_refresh_routes()
	controller.release(HOLD_TURN_BACK)


func _on_direction_chosen(direction: int) -> void:
	if controller.walking and controller.current_route() != null:
		if direction == _walk_back_direction:
			await ask_turn_back(TEXT_TURN_BACK_ASK)
		return
	var exit := world_map.graph().exit_towards(controller.position().junction, direction)
	if exit != null and not controller.walking and not await _check_exhausted():
		controller.walk(exit)
		_refresh_routes()


func _unhandled_input(event: InputEvent) -> void:
	if not InputManager.is_active(InputManager.Context.TRAVEL):
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_with_hold(menus.main_menu)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Strg+Buchstabe sind die allgemeinen Kürzel (`Hotkeys`); Strg+E zeigt hier wie h die Helden
	if key.ctrl_pressed:
		if key.physical_keycode == KEY_E:
			get_viewport().set_input_as_handled()
			show_heroes()
		return
	match key.keycode:
		KEY_PAGEUP:
			_with_hold(menus.main_menu)
		KEY_W:
			_with_hold(show_info.bind(TravelBar.Info.WEATHER))
		KEY_L:
			_with_hold(show_info.bind(TravelBar.Info.LANDSCAPE))
		KEY_P:
			_with_hold(show_info.bind(TravelBar.Info.ROAD))
		KEY_S:
			_with_hold(show_info.bind(TravelBar.Info.SPEED))
		KEY_H:
			show_heroes()
		KEY_F4:
			_with_hold(func() -> void: await Ui.message(GameState.rules.calendar.date_text(World.clock)))
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh_routes() -> void:
	world_map.show_known_routes(Settings.travel_reveal)
	if _labels != null:
		_labels.queue_redraw()   # neu besuchte Orte tragen ihren Namen (D-07)
	_update_trail(controller.display_point())


## Rote Wegline: die schon gelaufenen Abschnitte dieses Wegs und der laufende bis zur Figur
func _update_trail(figure: Vector2) -> void:
	var here := controller.position()
	var points := PackedVector2Array()
	if controller.walking:
		var junction := here.trip_start
		for section in here.walked:
			var route := world_map.route(section)
			points.append_array(_oriented(route, junction))
			junction = route.other_end(junction)
		var current := controller.current_route()
		if current != null and here.trip_start >= 0:
			var line := _oriented(current, here.junction)
			var walked_length := current.pixel_length() * controller.fraction()
			var length := 0.0
			points.append(line[0])
			for i in range(1, line.size()):
				length += line[i - 1].distance_to(line[i])
				if length >= walked_length:
					break
				points.append(line[i])
			points.append(figure)
	_trail.points = points


## Punkte der Route, ab Kreuzung `start` gelaufen
static func _oriented(route: TravelRoute, start: int) -> PackedVector2Array:
	if start == route.from_junction:
		return route.points
	var result := route.points.duplicate()
	result.reverse()
	return result


func _on_moved(figure: Vector2) -> void:
	_marker.position = figure.round()
	_camera.position = Vector2(_camera.position.x, figure.y)
	if controller.walking:
		_update_trail(figure)


func _on_map_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if not InputManager.is_active(InputManager.Context.TRAVEL):
		return
	var clicked: Vector2 = _viewport.get_canvas_transform().affine_inverse() * click.position
	if teleport_armed or (click.ctrl_pressed and DebugConsole.debug_mode):
		teleport_armed = false
		teleport_at(clicked)
		return
	if controller.walking:
		await ask_turn_back(TEXT_HALT_ASK)
		return
	var targets := _target_at(clicked)
	if targets.is_empty() or controller.position().junction in targets or await _check_exhausted():
		return
	if controller.walk_to(targets):
		_planned = true
	else:
		_with_hold(func() -> void: await Ui.message(I18n.t(TEXT_NO_PATH)))
	_refresh_routes()


## Kreuzungen des Ziels unter dem Klick: ein Ort (alle seine Tore) oder eine bekannte Kreuzung
func _target_at(point: Vector2) -> PackedInt32Array:
	for place in world_map.places():
		for id in place.junctions:
			var junction := world_map.junction(id)
			if junction != null and junction.position.distance_to(point) <= CLICK_RADIUS and world_map.is_junction_known(id):
				return place.junctions
	var best: TravelJunction = null
	for junction in world_map.junctions():
		if junction.position.distance_to(point) <= CLICK_RADIUS and world_map.is_junction_known(junction.id) \
				and (best == null or junction.position.distance_to(point) < best.position.distance_to(point)):
			best = junction
	return PackedInt32Array([best.id]) if best != null else PackedInt32Array()
