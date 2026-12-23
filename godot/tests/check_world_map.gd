extends Node
## Prüflauf für die Weltkarte der Reise (G10.1, `tools/reise_godot.py` → `world_map.tscn`):
## Routen enden exakt auf ihren Kreuzungen, Richtungen der Kreuzungen wie POINT.DAT, Halteregel,
## Weg bis zum nächsten Halt, kürzester (bekannter) Weg, Lage entlang der Route, Ereignismarker auf
## ihrer Route bzw. Kreuzung, Orte und Ankünfte, bekannte Wege im Weltzustand. Ohne `--headless`
## zusätzlich ein Bild nach `screens/world_map.png`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckWorldMap.tscn

const WORLD_MAP := "res://assets/nlt/travel/world_map.tscn"
const TRAVEL_DATA := "res://../tools/daten/reise.json"
const TARGET := "res://../screens/world_map.png"
const SCALE := 2
## Kreuzungen, deren Richtungen bewusst von POINT Byte 2 abweichen: 10 verliert den nicht exportierten
## Übergang 260, 16 (Tiefhusen-Anleger, nur über einen fest eingebauten Wegweiser erreichbar) hat nur
## Bootsstrecken, die nicht zum Fußwegenetz gehören
const DIRECTION_EXCEPTIONS: PackedInt32Array = [10, 16]

var _errors := 0


func _ready() -> void:
	if not ResourceLoader.exists(WORLD_MAP):
		push_error("%s fehlt – erst python tools/reise_godot.py ausführen" % WORLD_MAP)
		get_tree().quit(1)
		return
	var world_map: WorldMap = load(WORLD_MAP).instantiate()
	add_child(world_map)
	_check_endpoints(world_map)
	_check_directions(world_map)
	_check_stops(world_map)
	_check_paths(world_map)
	_check_route_points(world_map)
	_check_markers(world_map)
	_check_places(world_map)
	_check_known(world_map)
	if DisplayServer.get_name() != "headless":
		await _save_image(world_map)
	print("Weltkarte: %d Fehler" % _errors)
	get_tree().quit(0 if _errors == 0 else 1)


func _fail(text: String) -> void:
	_errors += 1
	printerr(text)


func _check_endpoints(world_map: WorldMap) -> void:
	var count := 0
	for route in world_map.routes():
		count += 1
		var start := world_map.junction(route.from_junction)
		var end := world_map.junction(route.to_junction)
		if start == null or end == null:
			_fail("%s: Kreuzung %d/%d fehlt" % [route.name, route.from_junction, route.to_junction])
		elif route.points[0] != start.position or route.points[-1] != end.position:
			_fail("%s: Endpunkte %s/%s, Kreuzungen %s/%s" % [route.name, route.points[0], route.points[-1],
				start.position, end.position])
	print("Routen: %d, Kreuzungen: %d" % [count, world_map.junctions().size()])


## Richtungen aus den Routen = mögliche Richtungen des Originals (POINT Byte 2)
func _check_directions(world_map: WorldMap) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRAVEL_DATA))
	var graph := world_map.graph()
	var differences := PackedStringArray()
	for entry: Dictionary in data.knoten:
		var id := int(entry.id)
		var expected := int(entry.moegliche_richtungen) if entry.moegliche_richtungen != null else 0
		if graph.directions(id) != expected:
			differences.append("%d (%d statt %d)" % [id, graph.directions(id), expected])
			if not id in DIRECTION_EXCEPTIONS:
				_fail("Kreuzung %d: Richtungen %d, POINT.DAT %d" % [id, graph.directions(id), expected])
	print("Richtungen abweichend (erwartet nur %s): %s" % [DIRECTION_EXCEPTIONS, ", ".join(differences)])
	# Jede Richtung einer Kreuzung führt über genau eine Route
	for junction in world_map.junctions():
		var seen := {}
		for exit in graph.exits(junction.id):
			if seen.has(exit.direction):
				_fail("Kreuzung %d: Richtung %d doppelt (%s, %s)" % [junction.id, exit.direction,
					seen[exit.direction], exit.route.name])
			seen[exit.direction] = exit.route.name


func _check_stops(world_map: WorldMap) -> void:
	var graph := world_map.graph()
	var stops := 0
	for junction in world_map.junctions():
		if graph.is_stop(junction.id):
			stops += 1
	for id in [1, 2, 7, 44, 103]:
		if not graph.is_stop(id):
			_fail("Ort %d muss Halt sein" % id)
	# Abschnitt 0 führt von Kvirasim (1) nach 92; ab dort weiter bis zum nächsten Halt
	var first := graph.exit_towards(1, world_map.route(0).dir_from)
	if first == null or first.route.section != 0 or first.target != 92 or first.backwards:
		_fail("Kvirasim: Ausgang Richtung %d ist nicht Abschnitt 0 nach 92" % world_map.route(0).dir_from)
	else:
		var path := graph.until_stop(first)
		var last := path[-1].target
		if not graph.is_stop(last):
			_fail("Weg ab Kvirasim endet nicht an einem Halt (%d)" % last)
		for i in range(path.size() - 1):
			if graph.is_stop(path[i].target):
				_fail("Weg ab Kvirasim läuft durch den Halt %d" % path[i].target)
		print("Halte: %d von %d Kreuzungen; ab Kvirasim Richtung %d: %s → %d" % [stops,
			world_map.junctions().size(), first.direction,
			" ".join(path.map(func(exit: JunctionGraph.Exit) -> String: return str(exit.route.section))), last])


func _check_paths(world_map: WorldMap) -> void:
	var graph := world_map.graph()
	var lowangen := world_map.place_at(7).junctions
	var any_route := func(_route: TravelRoute) -> bool: return true
	var path := graph.shortest_path(1, lowangen, any_route)
	if path.is_empty() or not path[-1].target in lowangen:
		_fail("kein Weg Kvirasim → Lowangen")
	else:
		var junction := 1
		var length := 0
		for exit in path:
			if exit.route.other_end(exit.target) != junction:
				_fail("Weg Kvirasim → Lowangen nicht zusammenhängend bei %d" % junction)
			junction = exit.target
			length += exit.route.length
		print("Kvirasim → Lowangen: %d Abschnitte, Länge %d (%s)" % [path.size(), length,
			" ".join(path.map(func(exit: JunctionGraph.Exit) -> String: return str(exit.route.section)))])
	if not graph.shortest_path(1, PackedInt32Array([1]), any_route).is_empty():
		_fail("Weg zum eigenen Standort muss leer sein")
	var known_only := func(route: TravelRoute) -> bool: return route.known_at_start
	for exit in graph.shortest_path(1, PackedInt32Array([2, 3, 4]), known_only):
		if not exit.route.known_at_start:
			_fail("bekannter Weg benutzt unbekannten Abschnitt %d" % exit.route.section)


func _check_route_points(world_map: WorldMap) -> void:
	var route := world_map.route(0)
	if not route.point_at(0.0).is_equal_approx(route.points[0]) or not route.point_at(1.0).is_equal_approx(route.points[-1]):
		_fail("point_at: Enden stimmen nicht")
	if not route.point_at(0.25, true).is_equal_approx(route.point_at(0.75)):
		_fail("point_at rückwärts stimmt nicht")
	var middle := route.point_at(0.5)
	var found: Array = route.nearest_fraction(middle)
	if absf(found[0] - 0.5) > 0.001 or found[1] > 0.01:
		_fail("nearest_fraction(Mitte) = %s" % [found])


func _check_markers(world_map: WorldMap) -> void:
	var sections := 0
	var points := 0
	for marker in world_map.event_markers():
		var expected := Vector2.INF
		if marker.junction >= 0:
			points += 1
			if world_map.junction(marker.junction) != null:
				expected = world_map.junction(marker.junction).position
		else:
			sections += 1
			var route := world_map.route(marker.section)
			if route != null and not marker.fractions.is_empty():
				expected = route.point_at(marker.fractions[0])
				var wanted := route.event_fractions()
				var same := marker.fractions.size() == wanted.size()
				for i in mini(marker.fractions.size(), wanted.size()):
					same = same and is_equal_approx(marker.fractions[i], wanted[i])
				# Zufalls- und Lagermarker und feste eigene Ereignisse liegen an eigener Stelle, nicht an den Anteilen des Abschnittsereignisses
				if not same and route.event_trigger > 0 and not marker.random and not marker.camp and not marker.fixed:
					_fail("%s: Anteile %s, Route %s" % [marker.name, marker.fractions, route.event_fractions()])
		if expected == Vector2.INF or marker.position.distance_to(expected) > 0.01:
			_fail("%s liegt bei %s statt %s" % [marker.name, marker.position, expected])
	print("Ereignismarker: %d an Abschnitten, %d an Kreuzungen" % [sections, points])


func _check_places(world_map: WorldMap) -> void:
	var arrivals := 0
	for junction in world_map.junctions():
		if junction.leads_to_location():
			arrivals += 1
			if MapLoader.info(junction.arrival_map).start_field.x < 0:
				_fail("Kreuzung %d: unbekannte Karte %s" % [junction.id, junction.arrival_map])
	for place in world_map.places():
		for id in place.junctions:
			if world_map.junction(id) == null:
				_fail("%s: Kreuzung %d fehlt" % [place.display_name, id])
			elif place.kind != TravelPlace.Kind.VILLAGE and not world_map.junction(id).leads_to_location():
				_fail("%s: Kreuzung %d ohne Ankunft" % [place.display_name, id])
	if arrivals != 22:
		_fail("Ankünfte: %d statt 22 (15 Stadttore, 7 Sumpfeingänge)" % arrivals)
	print("Orte: %d, Kreuzungen mit Ankunft: %d" % [world_map.places().size(), arrivals])


## Bekannte Abschnitte und Richtungen: Spielbeginn aus der Karte, dazu der Weltzustand
func _check_known(world_map: WorldMap) -> void:
	var known := world_map.routes().filter(func(route: TravelRoute) -> bool: return world_map.is_known(route))
	if known.size() != 30:
		_fail("zu Spielbeginn %d bekannte Abschnitte statt 30" % known.size())
	var unknown: TravelRoute = world_map.routes().filter(func(route: TravelRoute) -> bool:
		return not route.known_at_start)[0]
	world_map.mark_known(unknown)
	if not world_map.is_known(unknown) or GameState.world.travel_known_sections.size() != 1:
		_fail("mark_known merkt Abschnitt %d nicht" % unknown.section)
	var before := world_map.known_directions(92)
	world_map.mark_directions_known(92, world_map.graph().directions(92))
	if world_map.known_directions(92) != world_map.graph().directions(92):
		_fail("Kreuzung 92: bekannte Richtungen %d statt %d" % [world_map.known_directions(92),
			world_map.graph().directions(92)])
	print("Bekannt: %d Abschnitte zu Spielbeginn; Kreuzung 92 vorher %d, nachher %d" % [known.size(),
		before, world_map.known_directions(92)])
	GameState.world.clear()


func _save_image(world_map: WorldMap) -> void:
	# Eigener SubViewport in doppelter Größe, damit die dünnen Linien sichtbar bleiben
	remove_child(world_map)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(560, 640) * SCALE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world_map.scale = Vector2(SCALE, SCALE)
	world_map.position = Vector2(16, 20) * SCALE
	viewport.add_child(world_map)
	add_child(viewport)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var path := ProjectSettings.globalize_path(TARGET)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if image.save_png(path) != OK:
		_fail("Bild %s nicht gespeichert" % path)
	else:
		print("Bild: %s" % path)
