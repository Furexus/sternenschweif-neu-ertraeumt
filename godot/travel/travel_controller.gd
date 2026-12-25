class_name TravelController
extends Node
## Bewegung auf der Weltkarte (G10.2, `docs/regeln/REISE.md` §3–§5): Die Gruppe läuft einen Weg aus
## Abschnitten, je Takt vergehen 10 Spielminuten und der Fortschritt wächst um das Tempo aus
## `GameState.rules.travel`. Ein Abschnitt ist durchlaufen, wenn der Fortschritt seine Länge × 1000
## erreicht; dann wird er bekannt, die Kreuzung auch, und der nächste Abschnitt des Wegs beginnt.
##
## Die Lage steht in `Party.travel` (`TravelPosition`, im Spielstand). Die Figur steht beim Anteil
## Fortschritt/Länge auf der Linie; zwischen zwei Takten gleitet sie (`ms_per_day`). Halte, Ereignisse
## und Abläufe unterwegs hängen sich an die Signale und halten die Reise mit `hold` an.

## Ein neuer Abschnitt beginnt
signal section_started(route: TravelRoute)
## Ein Takt ist gelaufen: Anteile des Abschnitts in Laufrichtung vorher und nachher (Prüfpunkte wie
## 1/30, 1/2, 29/30 liegen dazwischen, wenn `before < punkt <= after`)
signal progressed(route: TravelRoute, before: float, after: float)
## Der Abschnitt ist durchlaufen (danach steht die Gruppe an seiner Endkreuzung)
signal section_finished(route: TravelRoute)
## Die Gruppe läuft durch eine Kreuzung weiter
signal junction_passed(junction: int)
## Der Weg ist zu Ende: Halt an der Kreuzung (rote Wegline wird weiß)
signal stopped(junction: int)
## Die Figur hat sich bewegt (Anzeige, auch zwischen den Takten)
signal moved(point: Vector2)

## Prüfpunkte des Eilmarsch-Schadens (Anteile des Abschnitts in Laufrichtung)
const FORCED_MARCH_POINTS: Array[float] = [1.0 / 30.0, 0.5, 29.0 / 30.0]
## Bei einem Drittel des Abschnitts rechnet das Original das Tempo neu (nach der Verfolgerprüfung),
## ebenso nach jedem Ereignis (`release`); erst dort gilt der Eilmarsch wieder (A27)
const SPEED_UPDATE_POINT := 1.0 / 3.0
## A97 (Z-02b): Wildpfad der Jägerin (A204) bis zur nächsten Kreuzung
const GUIDE_FLAG := &"reise_huntress_shortcut"
## A97 (FZ-2, FZ-5): Postkutsche bis zur nächsten Kreuzung; Hundeschlitten im Winter, solange der Zeitgeber läuft
const COACH_FLAG := &"reise_coach_ride"
const DOG_SLED_TIMER := &"dog_sled"
const RIDE_FACTOR := 2
## Takte je Spieltag
const TICKS_PER_DAY := 144
## Stunden der Anzeige-Takte und die Wetterstufe mit Donner (`_thunder`)
const DISPLAY_HOURS := [10, 12, 15, 18]
const THUNDER_WEATHER := 4

## Anzeigedauer eines Spieltags in Millisekunden (ein Takt = ms_per_day / 144)
@export var ms_per_day := 24000
## Tempo aus den Optionen (`Settings.travel_speed`), nicht mit der Debug-Vorgabe `travel speed`
var speed_factor := 1.0

var world_map: WorldMap
var party: Party
## Die Gruppe ist auf einem Weg unterwegs (auch wenn sie gerade angehalten ist)
var walking := false
## Fortschritt je Takt im laufenden Abschnitt
var speed := 0

## Gründe, aus denen die Reise gerade steht (`hold`/`release`)
var _holds: Dictionary[StringName, bool] = {}
## Abschnitt, dessen Ende wartet, bis die Reise nicht mehr steht (ein Ereignis am Ende läuft noch)
var _finish_pending: TravelRoute = null
## Meldungen werden gezeigt
var _busy := false
var _elapsed_ms := 0.0
var _display_from := Vector2.ZERO
var _display_to := Vector2.ZERO


## Mit Weltkarte und Gruppe verbinden; ohne Reiselage steht die Gruppe an `start_junction`
func setup(map: WorldMap, travelling: Party, start_junction := -1) -> void:
	world_map = map
	party = travelling
	if party.travel == null:
		party.travel = TravelPosition.new()
		party.travel.junction = start_junction
	var here := party.travel
	if here.is_at_junction():
		world_map.reach_junction(here.junction)
		walking = false
	else:
		walking = true
		_update_speed()
	_display_from = point()
	_display_to = _display_from


func position() -> TravelPosition:
	return party.travel


## Der Abschnitt, in dem die Gruppe gerade läuft (null = sie steht an einer Kreuzung)
func current_route() -> TravelRoute:
	return null if party.travel.is_at_junction() else world_map.route(party.travel.section)


## Anteil des laufenden Abschnitts in Laufrichtung (0 an der Kreuzung)
func fraction() -> float:
	var route := current_route()
	if route == null:
		return 0.0
	return float(party.travel.progress) / float(maxi(route.length * TravelRules.LENGTH_UNIT, 1))


## Punkt der Gruppe nach dem letzten Takt
func point() -> Vector2:
	var route := current_route()
	if route == null:
		var junction := world_map.junction(party.travel.junction)
		return junction.position if junction != null else Vector2.ZERO
	return route.point_at(fraction(), party.travel.backwards)


## Punkt der Figur in der Anzeige (gleitet zwischen zwei Takten)
func display_point() -> Vector2:
	return _display_from.lerp(_display_to, clampf(_elapsed_ms / _tick_ms(), 0.0, 1.0))


## Tempostufe 0–4 der Pferdeanzeige (0, solange die Gruppe steht). `in_window`: Ein offenes Fenster der
## Leiste (Halt „menu“, z. B. der Tempotext nach dem Klick aufs Pferd) zählt nicht als Stehen.
func speed_stage(in_window := false) -> int:
	var is_stopped := is_held() and not (in_window and not _busy and _holds.size() == 1 and _holds.has(&"menu"))
	return GameState.rules.travel.speed_stage(speed if walking and not is_stopped else 0)


## Von der Kreuzung aus in Richtung des Ausgangs bis zum nächsten Halt losgehen
func walk(exit: JunctionGraph.Exit) -> void:
	_start(world_map.graph().until_stop(exit), -1, false)


## Auf dem kürzesten bekannten Weg zu einer der Kreuzungen gehen (Routenplanung); false = kein Weg
func walk_to(targets: PackedInt32Array) -> bool:
	if not party.travel.is_at_junction():
		return false
	var path := world_map.graph().shortest_path(party.travel.junction, targets, world_map.is_known)
	if path.is_empty():
		return false
	_start(path, path[-1].target, false)
	return true


## Einen Weg über die Kreuzungen `junctions` gehen (der erste ist der Standort; Engine `set_route`,
## Bootsfahrt `boat_route`); false = zwischen zwei Kreuzungen fehlt der Abschnitt
func walk_path(junctions: PackedInt32Array, boat := false) -> bool:
	if not party.travel.is_at_junction() or junctions.is_empty():
		return false
	if junctions[0] != party.travel.junction:
		junctions = junctions.duplicate()
		junctions.insert(0, party.travel.junction)
	var graph := world_map.boat_graph() if boat else world_map.graph()
	var exits: Array[JunctionGraph.Exit] = []
	for i in range(1, junctions.size()):
		var found: JunctionGraph.Exit = null
		for exit in graph.exits(junctions[i - 1]):
			if exit.target == junctions[i]:
				found = exit
		if found == null:
			return false
		exits.append(found)
	_start(exits, junctions[-1], boat)
	return true


## Mit dem Boot zu einer der Kreuzungen fahren (festes Tempo, nur Bootsstrecken); false = kein Weg
func sail_to(targets: PackedInt32Array) -> bool:
	if not party.travel.is_at_junction():
		return false
	var path := world_map.boat_graph().shortest_path(party.travel.junction, targets,
		func(_route: TravelRoute) -> bool: return true)
	if path.is_empty():
		return false
	_start(path, path[-1].target, true)
	return true


## Umdrehen (Reiseoptionen, Ereignisknoten `turn_back`): zurück zur Kreuzung, von der die Gruppe kam
func turn_back() -> void:
	var route := current_route()
	if route == null:
		return
	var here := party.travel
	_finish_pending = null
	here.junction = route.other_end(here.junction)
	here.backwards = not here.backwards
	here.progress = maxi(route.length * TravelRules.LENGTH_UNIT - here.progress, 0)
	here.plan = PackedInt32Array()
	here.target = -1
	# Die Wegline zeigt nur, was in die neue Richtung gelaufen wird
	here.walked = PackedInt32Array()
	here.trip_start = -1
	walking = true
	_display_from = point()
	_display_to = _display_from


## Die Route an der Kreuzung beenden, die die Gruppe gerade erreicht hat (Engine `route_ends_here`):
## sie steht dort, der Rest des Wegs entfällt
func stop_here() -> void:
	var here := party.travel
	here.stop_at(here.junction)
	here.plan = PackedInt32Array()
	here.target = -1
	walking = false
	speed = 0
	_display_from = point()
	_display_to = _display_from


## Auf dem zuletzt gelaufenen Abschnitt zurück zur vorigen Kreuzung (Engine `route_back`, P7/P9)
func walk_back() -> void:
	var here := party.travel
	var last := here.walked[-1] if not here.walked.is_empty() else -1
	stop_here()
	var route := world_map.route(last)
	if route == null:
		return
	for exit in world_map.graph().exits(here.junction):
		if exit.route == route:
			var back: Array[JunctionGraph.Exit] = [exit]
			_start(back, exit.target, false)
			return


## Debug (G10.4): an die Kreuzung versetzen; die Gruppe steht dort, ihre Richtungen werden bekannt
## (ohne Ankunft: Stadtfrage und Punktereignis löst `TravelMode.teleport_to_junction` aus)
func teleport_to_junction(junction_id: int) -> void:
	var here := party.travel
	here.stop_at(junction_id)
	here.plan = PackedInt32Array()
	here.walked = PackedInt32Array()
	here.target = -1
	here.boat = false
	walking = false
	speed = 0
	world_map.reach_junction(junction_id)
	_display_from = point()
	_display_to = _display_from


## Debug (G10.4): mitten in einen Abschnitt versetzen (Anteil von der Anfangskreuzung aus); die Gruppe
## läuft von dort zur Endkreuzung weiter
func teleport_to_route(route: TravelRoute, route_fraction: float) -> void:
	var here := party.travel
	here.junction = route.from_junction
	here.section = route.section
	here.backwards = false
	here.progress = roundi(clampf(route_fraction, 0.0, 1.0) * route.length * TravelRules.LENGTH_UNIT)
	here.plan = PackedInt32Array()
	here.walked = PackedInt32Array()
	here.trip_start = -1
	here.target = -1
	here.boat = false
	walking = true
	_update_speed()
	_display_from = point()
	_display_to = _display_from
	moved.emit(_display_from)


## Eilmarsch an oder aus (das Tempo gilt sofort)
func set_forced_march(on: bool) -> void:
	party.travel.forced_march = on
	if current_route() != null:
		_update_speed()


## Die Reise anhalten (Grund z. B. &"evening", &"event"); weiter erst, wenn alle Gründe gelöst sind
func hold(reason: StringName) -> void:
	_holds[reason] = true


## Einen Haltegrund lösen; das Tempo wird neu bestimmt (Wetter und Gruppe können sich geändert haben)
func release(reason: StringName) -> void:
	if not _holds.erase(reason):
		return
	if is_held():
		return
	if _finish_pending != null:
		var route := _finish_pending
		_finish_pending = null
		if current_route() == route:
			_finish_section(route)
	if current_route() != null:
		_update_speed()


func held_by(reason: StringName) -> bool:
	return _holds.has(reason)


func is_held() -> bool:
	return not _holds.is_empty() or _busy


## Ein Takt: 10 Minuten vergehen, die Gruppe rückt vor; liefert die Meldungen des Takts
func tick() -> Array[String]:
	var messages: Array[String] = []
	var route := current_route()
	if not walking or route == null:
		return messages
	var here := party.travel
	_display_from = point()
	var hour_before := World.clock.hour()
	World.clock.advance(TravelRules.TICK_SECONDS)
	_thunder(hour_before, here.boat)
	var total := maxi(route.length * TravelRules.LENGTH_UNIT, 1)
	var before := fraction()
	here.progress = mini(here.progress + speed, total)
	var after := fraction()
	if not here.boat:
		if here.forced_march:
			for checkpoint in FORCED_MARCH_POINTS:
				if before < checkpoint and checkpoint <= after:
					GameState.rules.travel.forced_march_toll(party.members, checkpoint, messages)
		if before < SPEED_UPDATE_POINT and SPEED_UPDATE_POINT <= after:
			_update_speed()
	progressed.emit(route, before, after)
	if here.progress >= total and current_route() == route:
		if is_held():
			_finish_pending = route   # ein Ereignis am Ende des Abschnitts läuft noch
		else:
			_finish_section(route)
	_display_to = point()
	return messages


## Anzeige-Takt (`REISE.md`): ab 10, 12, 15 und 18 Uhr, im Boot alle drei Stunden (2, 5, …, 23 Uhr), baut das
## Original Landschaftsbild und Karte neu auf und spielt dabei bei Wetterstufe 4 den Donner (0xAD), wenn gerade kein
## anderes Geräusch läuft
func _thunder(hour_before: int, boat: bool) -> void:
	var hour := World.clock.hour()
	if hour == hour_before or World.weather.level() != THUNDER_WEATHER:
		return
	if (hour % 3 == 2) if boat else hour in DISPLAY_HOURS:
		Audio.play_fx(Fx.THUNDER, true)


func _process(delta: float) -> void:
	if world_map == null or not walking or is_held():
		return
	_elapsed_ms += delta * 1000.0
	while _elapsed_ms >= _tick_ms() and walking and not is_held():
		_elapsed_ms -= _tick_ms()
		var messages := tick()
		if not messages.is_empty():
			_show(messages)
	moved.emit(display_point())


func _tick_ms() -> float:
	return maxf(float(ms_per_day) / TICKS_PER_DAY / speed_factor, 1.0)


func _show(messages: Array[String]) -> void:
	_busy = true
	for message in messages:
		await Ui.message(message)
	_busy = false


func _start(exits: Array[JunctionGraph.Exit], target: int, boat: bool) -> void:
	if exits.is_empty():
		return
	var here := party.travel
	here.plan = PackedInt32Array(exits.map(func(exit: JunctionGraph.Exit) -> int: return exit.route.section))
	here.target = target
	here.boat = boat
	here.walked = PackedInt32Array()
	here.trip_start = here.junction
	walking = true
	_elapsed_ms = 0.0
	_enter_next()
	_display_from = point()
	_display_to = _display_from


func _enter_next() -> void:
	var here := party.travel
	var route := world_map.route(here.plan[0])
	here.plan.remove_at(0)
	here.section = route.section
	here.backwards = route.from_junction != here.junction
	here.progress = 0
	here.landscape = route.landscape
	here.evening_asked = evening_passed_at_start()
	_update_speed(not Settings.rules.forced_march_late)
	section_started.emit(route)


## Die Abendfrage ist eine lokale Variable der Reiseschleife: neu je Abschnitt und nach jedem Lager;
## beginnt der Lauf nach 18 Uhr (vor 20 Uhr), gilt sie als schon gestellt
static func evening_passed_at_start() -> bool:
	var seconds := World.clock.time_seconds
	return seconds > TravelMode.EVENING_HOUR * Clock.HOUR_SECONDS and seconds < TravelMode.NIGHT_HOUR * Clock.HOUR_SECONDS


func _finish_section(route: TravelRoute) -> void:
	var here := party.travel
	world_map.mark_known(route)
	if here.trip_start < 0:
		here.trip_start = route.other_end(here.junction)
	else:
		here.walked.append(route.section)
	var reached := route.other_end(here.junction)
	if GameState.world.flag(GUIDE_FLAG) != 0:
		GameState.world.set_flag(GUIDE_FLAG, 0)
		_update_speed()
	GameState.world.set_flag(COACH_FLAG, 0)
	here.stop_at(reached)
	world_map.reach_junction(reached)
	section_finished.emit(route)
	if here.plan.is_empty():
		walking = false
		speed = 0
		here.boat = false
		here.target = -1
		stopped.emit(reached)
	else:
		junction_passed.emit(reached)
		# ein Ereignis an der Kreuzung kann die Route beendet haben (Sumpf betreten, Routenende, Ort)
		if not walking or here.plan.is_empty() or here.junction != reached:
			return
		_enter_next()


## Tempo neu bestimmen (Wetter und Gruppe wie gerade); `with_forced_march`: Eilmarsch einrechnen,
## falls gewählt
func _update_speed(with_forced_march := true) -> void:
	var route := current_route()
	if route == null:
		speed = 0
	elif party.travel.boat:
		speed = GameState.rules.travel.boat_speed(party.travel.junction, route.other_end(party.travel.junction))
	else:
		speed = GameState.rules.travel.speed(route, World.weather.felt_level(), party.members,
			party.travel.forced_march and with_forced_march)
		# A97 (Z-02b): die Jägerin führt die Gruppe auf einem Wildpfad – die nächste Etappe ist ein Viertel kürzer
		if GameState.world.flag(GUIDE_FLAG) != 0:
			@warning_ignore("integer_division")
			speed = speed * 4 / 3
		if rides():
			speed *= RIDE_FACTOR


## A97: Fährt die Gruppe gerade mit der Postkutsche oder im Winter mit dem Hundeschlitten?
static func rides() -> bool:
	if Settings.rules.no_extra_probes:
		return false
	return GameState.world.flag(COACH_FLAG) != 0 or (World.timers.is_running(DOG_SLED_TIMER)
		and GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER)
