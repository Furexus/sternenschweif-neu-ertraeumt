extends Node
## Beidseitige Flächen (`MapLoader.all_double_sided`): Modelle aus einzelnen Flächen (Zelt, Gitter, Zaun) von allen vier
## Seiten, je mit und ohne Backface-Culling, Bilder nach screens/double_sided_<modell>_<blick>_<an|aus>.png; dazu
## ein Straßenblick in Kvirasim (Flimmern aufeinanderliegender Wände). Echtes Rendering, kein --headless.
##
##     Godot --path godot res://tests/DoubleSidedShots.tscn

## [Karte, Modell]
const CASES := [["KVIRASIM", "TENT.3D"], ["KVIRASIM", "TENT2.3D"], ["FINAL2", "F2GATE.3D"], ["KVIRASIM", "FENCE.3D"]]


func _ready() -> void:
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	GameState.fill_demo_group()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../screens"))
	for case: Array in CASES:
		await _views(case[0], case[1])
	for map_name in ["KVIRASIM", "LOWANGEN", "BINGE3", "FINAL1"]:
		await _samples(map_name)
	MapLoader.all_double_sided = true
	print("Fehler: 0")
	get_tree().quit(0)


func _views(map_name: String, model: String) -> void:
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var target := Vector2i(-1, -1)
	for field: Vector2i in _map()._cells:
		if _map().model_at(field) == model:
			target = field
			break
	if target.x < 0:
		print("%s: kein Feld mit %s" % [map_name, model])
		return
	print("%s auf %s %s" % [model, map_name, target])
	for direction in 4:
		var front: Vector2i = target - Player.DIRECTION_VECTOR[direction] * 2
		if not _map().walkable(front.x, front.y):
			front = target - Player.DIRECTION_VECTOR[direction]
		if not _map().walkable(front.x, front.y):
			continue
		for on in [false, true]:
			MapLoader.all_double_sided = on
			SceneRouter.change_mode(&"exploration", {"map": map_name, "field": front, "facing": direction})
			await _frames(8)
			_shot("double_sided_%s_%d_%s" % [model.get_basename().to_lower(), direction, "an" if on else "aus"])


## Stichproben: sechs begehbare Felder der Karte, je vier Blickrichtungen (Flimmern aufeinanderliegender Flächen)
func _samples(map_name: String) -> void:
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var fields: Array[Vector2i] = []
	for field: Vector2i in _map()._cells:
		if _map().walkable(field.x, field.y):
			fields.append(field)
	@warning_ignore("integer_division")
	var step := maxi(fields.size() / 6, 1)
	for n in 6:
		var field := fields[mini(n * step, fields.size() - 1)]
		for direction in 4:
			for on in [false, true]:
				MapLoader.all_double_sided = on
				SceneRouter.change_mode(&"exploration", {"map": map_name, "field": field, "facing": direction})
				await _frames(8)
				_shot("double_sided_view_%s_%d_%d_%s" % [map_name.to_lower(), n, direction, "an" if on else "aus"])


func _shot(file: String) -> void:
	get_viewport().get_texture().get_image().save_png("res://../screens/%s.png" % file)


func _map() -> MapLoader:
	return SceneRouter.current.get_node("Screen/View3D/Map")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
