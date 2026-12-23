extends Node
## Prueft die zwei Spieler-Funktionen der Automap:
##   1. Startplatz/Blickrichtung kommen aus der Start-Ebene der Kartenszene (Pfeilkachel).
##   2. Die Spieler-Ebene markiert Standort und Blickrichtung und folgt
##      der Bewegung.
##
##     Godot --headless --path godot res://tests/CheckPlayerMarker.tscn
##
## Aendert die Szene nur im Speicher. Exitcode 0 = alles wie erwartet.

const PLAYER_LAYER := "Automap/Frame/View/Player"
const PLAYER := "Screen/View3D/Player"

## Startpfeil, den wir setzen: Feld (8,14), Blick nach Westen (Spalte 3).
const START_FIELD := Vector2i(8, 14)
const START_FACING := 3


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllen HUD und Kampf die Gruppe nicht mehr selbst
	var world: Node = load("res://locations/ExplorationMode.tscn").instantiate()
	# Testkarte mit eigenem Startpfeil (der Pfeil der Szene wird ersetzt)
	var map_loader: MapLoader = world.get_node("Screen/View3D/Map")
	map_loader.layout = (load(MapLoader.layout_path(map_loader.map)) as PackedScene).instantiate()
	var start := map_loader.layout.start_layer()
	start.clear()
	start.set_cell(START_FIELD, 0, Vector2i(START_FACING, 0))
	add_child(world)
	await get_tree().process_frame

	var player: Node3D = world.get_node(PLAYER)
	var marker: TileMapLayer = world.get_node(PLAYER_LAYER)
	var errors := 0

	errors += _check("Startfeld aus Ebene", player.field, START_FIELD)
	errors += _check("Startblick aus Ebene", player.facing, START_FACING)
	errors += _check("Markierung steht auf dem Spielerfeld",
		marker.get_used_cells(), [START_FIELD] as Array[Vector2i])
	errors += _check("Markierung zeigt die Blickrichtung",
		marker.get_cell_atlas_coords(START_FIELD).x, START_FACING)

	# Drehung nach rechts: West(3) -> Nord(0)
	player._turn(1)
	await get_tree().process_frame
	errors += _check("Markierung folgt der Drehung",
		marker.get_cell_atlas_coords(START_FIELD).x, 0)

	# einen Schritt nach Norden (nur wenn begehbar, sonst Schritt ueberspringen)
	var map: Node3D = world.get_node("Screen/View3D/Map")
	var target := START_FIELD + Vector2i(0, -1)
	if map.walkable(target.x, target.y):
		player._move(1)
		await get_tree().process_frame
		errors += _check("Markierung folgt der Bewegung",
			marker.get_used_cells(), [target] as Array[Vector2i])
	else:
		print("Feld %s nicht begehbar - Bewegungsschritt uebersprungen" % target)

	print("--- %s ---" % ("alles korrekt" if errors == 0 else "%d Abweichungen" % errors))
	get_tree().quit(0 if errors == 0 else 1)


func _check(what: String, actual: Variant, expected: Variant) -> int:
	var ok: bool = str(actual) == str(expected)
	print("%-42s ist %-12s soll %-12s | %s"
		% [what, str(actual), str(expected), "OK" if ok else "FALSCH"])
	return 0 if ok else 1
