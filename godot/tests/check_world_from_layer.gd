extends Node
## Prueft, dass die 3D-Welt der Ebene `Grid` der Layout-Szene folgt (`MapLoader`, `MapLayout`,
## `docs/formate/KARTENSZENEN.md`): gemalte Kacheln erscheinen in 3D, Palisaden sind eine einzelne
## Wand an der Feldkante (Feld von der anderen Seite betretbar, nur die Kante gesperrt), und
## Testkarte sowie alle Originalkarten lassen sich laden; jede Karte hat ihre Ortsszene
## (`content/dsa/locations/`), die Erkundung lädt sie, und ein Neubau lässt eigene Objekte stehen.
##
##     Godot --headless --path godot res://tests/CheckWorldFromLayer.tscn
##
## Aendert die Ebene nur im Speicher. Exitcode 0 = alles wie erwartet.

## Feld -> [Quelle, Atlaskoordinate, erwartetes Modell]. (7, 3) = Kachel 23 (WATER.3D) in Kvirasim,
## kommt auf der Originalkarte dort nicht vor; (11, 11) = eigene Palisadenkachel Nordkante.
const PAINTED := {Vector2i(7, 3): [0, Vector2i(7, 1), "WATER"], Vector2i(11, 11): [1, Vector2i(0, 0), "PALISADE"]}

var _errors := 0


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllen HUD und Kampf die Gruppe nicht mehr selbst
	if not ResourceLoader.exists(MapLoader.layout_path("KVIRASIM")):
		print("Keine Kartenszenen - erst 'python tools/karten_godot.py' laufen lassen.")
		get_tree().quit(1)
		return
	var layout := (load(MapLoader.layout_path("KVIRASIM")) as PackedScene).instantiate() as MapLayout
	var grid := layout.grid()
	for field: Vector2i in PAINTED:
		grid.set_cell(field, PAINTED[field][0], PAINTED[field][1])
	# Nachbarn der Palisade begehbar machen (Boden, Kachel 0), damit nur die Wand zaehlt
	for field in [Vector2i(11, 10), Vector2i(11, 12)]:
		grid.set_cell(field, 0, Vector2i(0, 0))
	var map := MapLoader.new()
	map.map = "KVIRASIM"
	map.layout = layout
	add_child(map)

	for field: Vector2i in PAINTED:
		var node := _model_node(map, field)
		_expect(node != null and node.name.begins_with(PAINTED[field][2]),
				"Feld %s zeigt %s (%s)" % [field, PAINTED[field][2], str(node.name) if node else "nichts"])
	var wall := _model_node(map, Vector2i(11, 11))
	@warning_ignore("integer_division")
	var triangles := wall.mesh.get_faces().size() / 3 if wall else 0
	_expect(triangles == 2, "Palisade ist eine einzelne Wand (%d Dreiecke, Kasten hätte 8)" % triangles)
	var faces := wall.mesh.get_faces() if wall else PackedVector3Array()
	_expect(not faces.is_empty() and Array(faces).all(func(v: Vector3) -> bool: return is_equal_approx(v.z, -86.0)),
			"die Wand steht auf der Nordkante (z = -86)")
	_expect(map.walls_at(Vector2i(11, 11)) == 1, "Wandbits der Kachel: Nord")
	_expect(map.can_move(Vector2i(11, 12), Vector2i(11, 11)), "Palisadenfeld von Süden betretbar")
	_expect(not map.can_move(Vector2i(11, 11), Vector2i(11, 10)), "über die Nordkante nach Norden gesperrt")
	_expect(not map.can_move(Vector2i(11, 10), Vector2i(11, 11)), "von Norden über die Kante gesperrt")
	map.queue_free()

	for map_name in [MapLoader.TEST_MAP, "GASHOK", "BINGE2", "NATURE"]:
		var other := MapLoader.new()
		other.map = map_name
		add_child(other)
		_expect(other.width > 0 and other.get_child_count() > 0,
				"%s geladen (%dx%d, %d Knoten)" % [map_name, other.width, other.height, other.get_child_count()])
		other.queue_free()
	await _check_locations()
	print("--- %s ---" % ("alles korrekt" if _errors == 0 else "%d Abweichungen" % _errors))
	get_tree().quit(0 if _errors == 0 else 1)


func _model_node(map: Node3D, field: Vector2i) -> MeshInstance3D:
	for node in map.get_children():
		if node is MeshInstance3D and node.get_meta("field", Vector2i(-1, -1)) == field \
				and not node.name.begins_with("boden"):
			return node
	return null


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1


## Ortsszenen: zu jeder Kartenszene eine, die Erkundung lädt sie samt `Props`, `rebuild` ersetzt nur
## die erzeugten Knoten
func _check_locations() -> void:
	var missing: Array[String] = []
	for map_name in MapLoader.map_names():
		if not ResourceLoader.exists(MapLoader.location_path(map_name)):
			missing.append(map_name)
	if not ResourceLoader.exists(MapLoader.location_path(MapLoader.TEST_MAP)):
		missing.append(MapLoader.TEST_MAP)
	_expect(missing.is_empty(), "jede Karte hat eine Ortsszene (fehlen: %s)" % ", ".join(missing))
	var mode := (load("res://locations/ExplorationMode.tscn") as PackedScene).instantiate() as ExplorationMode
	mode.configure({"map": "GASHOK"})
	var map := mode.get_node("Screen/View3D/Map") as MapLoader
	_expect(map.map == "GASHOK" and map.has_node("Props"), "Erkundung lädt die Ortsszene GASHOK mit Props")
	var prop := Node3D.new()
	prop.name = "EigenesObjekt"
	map.get_node("Props").add_child(prop)
	add_child(mode)
	var built := map.get_children().filter(func(node: Node) -> bool: return node.has_meta("field")).size()
	map.rebuild()
	var rebuilt := map.get_children().filter(func(node: Node) -> bool:
		return node.has_meta("field") and not node.is_queued_for_deletion()).size()
	_expect(built > 0 and rebuilt == built and map.has_node("Props/EigenesObjekt"),
			"Neubau: %d Kartenknoten wieder da, eigenes Objekt bleibt" % rebuilt)
	# eigenes Objekt mit Original-Modell, Sperre und Auslöser auf einem begehbaren Feld
	var field := Vector2i(-1, -1)
	for y in map.height:
		for x in map.width:
			if field.x < 0 and map.walkable(x, y):
				field = Vector2i(x, y)
	var tree := NltModel.new()
	tree.model = "TREE1"
	tree.add_child(Blocker.new())
	var trigger := Interactable.new()
	tree.add_child(trigger)
	map.get_node("Props").add_child(tree)
	tree.position = map.field_center(field) + Vector3(0.3, 0.0, -0.4)
	map.rebuild()
	var mesh := tree.get_children().filter(func(node: Node) -> bool: return node is MeshInstance3D)
	_expect(not mesh.is_empty() and (mesh[0] as MeshInstance3D).mesh != null, "NltModel baut TREE1")
	_expect(not map.walkable(field.x, field.y) and map.interactables_at(field) == [trigger],
			"Blocker sperrt Feld %s, Interactable meldet sich dort" % field)
	var bumps := []
	trigger.bumped.connect(func(facing: int) -> void: bumps.append(facing))
	await mode._door_ahead(field)
	_expect(bumps.size() == 1, "Dagegenlaufen meldet `bumped`")
	mode.queue_free()
