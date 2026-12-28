class_name HouseViewer
extends Node
## Häuserschau: das normale Spiel mit eigenen Varianten der Häuser, Mauern, Zäune, Brunnen, Felsen … (`assets/eigen/buildings/`,
## `tools/haeuser_grafik.py`), der Bäume, Büsche und Böden (`assets/eigen/nature/`, `tools/pflanzen_grafik.py`,
## `tools/boden_grafik.py`) anstelle der Originale. Im Editor `tools/HouseViewer.tscn` mit F6 starten und wie gewohnt durch die Stadt laufen; H
## wechselt zwischen allen neuen Häusern, jedem zweiten neuen (zum Vergleichen) und den Originalen, K reist in die nächste
## Stadt (`towns`; das zweistöckige Haus steht in Lowangen und Tiefhusen, nicht in Kvirasim). Karte und Feld im
## Inspector. Das Spiel selbst benutzt die Varianten noch nicht; Einstellungen und Spielstände bleiben unberührt.

enum Show { ALL, EVERY_SECOND, ORIGINAL }
const SHOW_NAMES := ["alle neu", "jedes zweite neu", "alle original"]   # NO_TRANSLATE

@export var map := "KVIRASIM"
@export var field := Vector2i(11, 9)
@export_enum("Nord:0", "Ost:1", "Süd:2", "West:3") var facing := 2
## Modell des Originals -> eigene Häuser; gibt es mehrere, entscheidet das Feld (immer gleich verteilt)
@export var houses: Dictionary[String, Array] = {}
## Modell des Originals -> Bodenart (`GROUND_NAMES`): eigener Boden unter dem Modell bzw. statt der Bodenkachel
@export var grounds: Dictionary[String, String] = {}
## Modelle, von denen ein Teil des Originals stehen bleibt (Figuren): Modell -> Namen der Materialien
@export var kept_parts: Dictionary[String, PackedStringArray] = {}
## Modelle aus Stücken je Feldkante (Mauer, Palisade): das eigene Stück steht vorn (-z) und kommt an jede Kante, die man sieht
@export var edge_models: PackedStringArray = []
## Städte für die Taste K
@export var towns: Array[String] = ["KVIRASIM", "LOWANGEN", "TIEFHUS", "GASHOK", "TJOLMAR", "FINSTER", "NATURE", "BINGE2", "BINGE3", "BINGE4", "BINGE5",
	"BINGE6A", "BINGE6B", "BINGE7", "BLUT1", "BLUT2", "BLUT3", "PHEXTEMP", "FINAL1", "FINAL2", "FINAL3"]
@export var show_houses := Show.EVERY_SECOND

const GROUND_NAMES := ["erde", "pflaster", "gras", "sumpf", "lehm", "laub", "wasser"]   # NO_TRANSLATE
## Boden wie die meisten Nachbarfelder (`grounds`)
const AROUND := "umgebung"   # NO_TRANSLATE
const NATURE_DIR := "res://assets/eigen/nature/"
const HALF := 86.0
## Bodentexturen reichen über so viele Felder
const GROUND_FIELDS := 4
## Saum: Tiefe in Einheiten, Zeile in saeume.png je Bodenart; Gras ragt auf alles, Erde und Pflaster nur aufs Wasser
const SEAM_DEPTH := 56.0 / 294.0 * 172.0
const SEAM_ROWS := {"gras": 0, "erde": 1, "pflaster": 2, "sumpf": 3, "laub": 1, "lehm": 1}
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

static var _ground_materials := {}
static var _meshes := {}

var _moving: Array = []

@onready var _hint: Label = $Hint/Label


func _ready() -> void:
	Settings.persist = false
	get_tree().node_added.connect(_on_node_added)
	add_child(load("res://main/Main.tscn").instantiate())
	for i in 10:
		await get_tree().process_frame
	if GameState.active_heroes().is_empty():
		GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": map, "field": field, "facing": facing})
	_show_hint()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_H:
		show_only(wrapi(show_houses + 1, 0, Show.size()))
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_K:
		map = towns[(towns.find(map) + 1) % towns.size()]
		SceneRouter.change_mode(&"exploration", {"map": map})
		get_viewport().set_input_as_handled()


func show_only(which: Show) -> void:
	show_houses = which
	for node: Node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta(&"original_house"):
			_dress(node as MeshInstance3D)
	_show_hint()


## Neue Kacheln der Karte: ersetzbare merken, sobald ihr Netz steht
func _on_node_added(node: Node) -> void:
	var tile := node as MeshInstance3D
	if tile == null or not tile.has_meta(&"field") or not (tile.get_parent() is MapLoader):
		return
	var model := _model_of(tile)
	if not tile.get_parent().has_meta(&"viewer_ready"):
		_prepare_dungeon(tile.get_parent() as MapLoader)
	if houses.has(model) or grounds.has(model) or _in_dungeon(tile):
		tile.set_meta(&"original_house", true)
		_dress(tile)


## Zum Ansehen: Fackel für die Gruppe, keine Ereignisse
func _prepare_dungeon(loader: MapLoader) -> void:
	loader.set_meta(&"viewer_ready", true)
	if loader.sky_place() != SkyState.Place.DUNGEON:
		return
	loader._triggers.clear()
	for hero: Hero in GameState.active_heroes().slice(0, 1):
		if PartyLight.of_hero(hero) == 0:
			for number: String in ["022 - Fackel", "249 - Laterne"]:
				hero.add_to_backpack(load("res://assets/nlt/items/%s.tres" % number))


## Name des Originalmodells; Bodenplatten unter Modellen ohne eigenen Boden heißen nach dem Boden der Karte
func _model_of(tile: MeshInstance3D) -> String:
	if String(tile.name).begins_with("boden_"):
		return (tile.get_parent() as MapLoader)._default_floor_file.get_basename().to_upper()
	return String(tile.name).rsplit("_", true, 2)[0]


func _dress(tile: MeshInstance3D) -> void:
	var at: Vector2i = tile.get_meta(&"field")
	var changed := show_houses == Show.ALL or (show_houses == Show.EVERY_SECOND and (at.x + at.y) % 2 == 0)
	var own := tile.get_node_or_null(^"OwnHouse") as Node3D
	if own == null:
		# eigener Knoten: am Original tauscht `TextureAnimation` Texturen aus (Feuer der Schmiede)
		own = Node3D.new()
		own.name = "OwnHouse"
		_furnish(own, tile, _model_of(tile), at)
		tile.add_child(own)
		if _in_dungeon(tile):
			var shell := Node3D.new()
			shell.name = "Shell"
			shell.rotation.y = -tile.rotation.y
			own.add_child(shell)
			_furnish_dungeon(shell, tile)
			if not ModelAnimation.frames_of((tile.get_parent() as MapLoader).export_dir, _model_of(tile)).is_empty():
				_moving.append(tile)
	own.visible = changed
	if _in_dungeon(tile):
		OwnDungeon.hide_original(tile, changed, houses.has(_model_of(tile)))
	else:
		tile.layers = 0 if changed else 1


func _in_dungeon(tile: MeshInstance3D) -> bool:
	return (tile.get_parent() as MapLoader).sky_place() == SkyState.Place.DUNGEON and tile.has_meta(&"pixel_materials") and tile.mesh != null


## Bewegte Wände (Türen, Geheimtüren) dem Bild ihrer Animation nachbauen
func _process(_delta: float) -> void:
	_moving = _moving.filter(func(tile: Variant) -> bool: return is_instance_valid(tile))
	for tile: MeshInstance3D in _moving:
		if tile.is_inside_tree() and tile.get_meta(&"own_mesh") != tile.mesh:
			_furnish_dungeon(tile.get_node(^"OwnHouse/Shell") as Node3D, tile)


func _furnish_dungeon(shell: Node3D, tile: MeshInstance3D) -> void:
	var loader := tile.get_parent() as MapLoader
	var at: Vector2i = tile.get_meta(&"field")
	tile.set_meta(&"own_mesh", tile.mesh)
	for child in shell.get_children():
		child.free()
	OwnDungeon.build(shell, tile.mesh, tile.rotation.y, at, func(side: Vector2i) -> bool:
		var file := loader.model_at(at + side)
		return file.is_empty() or OwnDungeon.is_solid(loader._get_mesh(file)),
		not houses.has(_model_of(tile)))


func _furnish(own: Node3D, tile: MeshInstance3D, model: String, at: Vector2i) -> void:
	var loader := tile.get_parent() as MapLoader
	if model in edge_models:
		_furnish_edges(own, tile, model, at, loader)
	elif houses.has(model):
		var choice: Array = houses[model]
		var part := MeshInstance3D.new()
		var number := hash(at) >> 4
		part.mesh = choice[(floori((at.x * 3 + at.y * 5) / 2.0) if choice.size() < 3 else number) % choice.size()]
		if part.mesh.resource_path.begins_with(NATURE_DIR):    # Pflanzen: jede etwas anders gedreht und groß
			part.rotation.y = number % 628 / 100.0
			part.position.y = -60.0
			part.scale = Vector3.ONE * (0.88 + number / 628 % 100 / 100.0 * 0.18)
			part.position.y += 60.0 * part.scale.y
		own.add_child(part)
		use_materials(part, true)
	if kept_parts.has(model):
		var part := MeshInstance3D.new()
		part.mesh = _part_of(tile.mesh, kept_parts[model])
		own.add_child(part)
		use_materials(part, false)
	var ground := _ground_of(loader, model, at)
	if ground.is_empty():
		return
	var floor_node := Node3D.new()                             # Boden immer nach Norden, das Muster läuft über die Felder
	floor_node.rotation.y = -tile.rotation.y
	own.add_child(floor_node)
	_add_mesh(floor_node, _ground_mesh(at), _ground_material(ground))
	for side in 4:
		var next := _ground_at(loader, at + SIDES[side])
		if next == ground or not SEAM_ROWS.has(next) or (next not in ["gras", "sumpf"] and ground != "wasser") or (next == "sumpf" and ground == "gras"):
			continue
		var seam := _add_mesh(floor_node, _seam_mesh(SEAM_ROWS[next], posmod((at.x if side % 2 == 0 else at.y) + side * 3, GROUND_FIELDS)), _ground_material("saeume"))
		seam.rotation.y = -side * PI / 2.0
		seam.position.y = 1.2 + side * 0.1


func _furnish_edges(own: Node3D, tile: MeshInstance3D, model: String, at: Vector2i, loader: MapLoader) -> void:
	var walls := int(loader._cells.get(at, {}).get("walls", 0))
	for side in 4:
		var shown := walls & MapLoader.WALL_BITS[side] != 0 if walls != 0 else loader.model_at(at + SIDES[side]).get_basename().to_upper() != model
		if not shown:
			continue
		var part := MeshInstance3D.new()
		part.mesh = houses[model][(hash(at * 4 + Vector2i(side, 0)) >> 4) % houses[model].size()]
		part.rotation.y = -side * PI / 2.0 - tile.rotation.y
		own.add_child(part)
		use_materials(part, true)


func _ground_of(loader: MapLoader, model: String, at: Vector2i) -> String:
	if grounds.get(model, "") == AROUND:
		var counts := {}
		for side in SIDES:
			var kind := _ground_at(loader, at + side)
			if not kind.is_empty() and kind != "wasser":
				counts[kind] = counts.get(kind, 0) + 1
		var kinds := counts.keys()
		kinds.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
		return kinds[0] if not kinds.is_empty() else "erde"
	if grounds.has(model):
		return grounds[model]
	var cell: Dictionary = loader._cells.get(at, {})           # Modell brachte seinen Boden mit: Boden der Karte
	return grounds.get(loader._default_floor_file.get_basename().to_upper(), "") if cell.get("has_floor", false) else ""


## Bodenart eines Feldes; Felder mit Häusern und Mauern zählen nicht (keine Säume von dort)
func _ground_at(loader: MapLoader, at: Vector2i) -> String:
	var kind: String = grounds.get(loader.model_at(at).get_basename().to_upper(), "")
	return kind if kind != AROUND else ""


static func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	parent.add_child(node)
	return node


## Feld des großen Bodenmusters
static func _ground_mesh(at: Vector2i) -> Mesh:
	var part := Vector2i(posmod(at.x, GROUND_FIELDS), posmod(at.y, GROUND_FIELDS))
	if not _meshes.has(part):
		_meshes[part] = _quad(Rect2(-HALF, -HALF, 2 * HALF, 2 * HALF), Rect2(Vector2(part) / GROUND_FIELDS, Vector2.ONE / GROUND_FIELDS))
	return _meshes[part]


## Saum an der Nordkante des Feldes, die Feldkante oben im Bild
static func _seam_mesh(row: int, part: int) -> Mesh:
	var key := "%d/%d" % [row, part]
	if not _meshes.has(key):
		var strip := Rect2(part / float(GROUND_FIELDS), row / 4.0 + 0.002, 1.0 / GROUND_FIELDS, 1.0 / 4.0 - 0.004)
		var mesh := _quad(Rect2(-HALF, -HALF, 2 * HALF, SEAM_DEPTH), strip)
		# kleiner Absatz an der Feldkante: der Saum liegt etwas über dem Boden
		_meshes[key] = _quad(Rect2(-HALF, -HALF, 2 * HALF, 0), Rect2(strip.position, Vector2(strip.size.x, 0.03)), -62.0, mesh)
	return _meshes[key]


static func _quad(area: Rect2, uv: Rect2, first_edge := -60.0, mesh := ArrayMesh.new()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var a := area.position
	var b := area.end
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(a.x, first_edge, a.y), Vector3(b.x, first_edge, a.y), Vector3(b.x, -60, b.y), Vector3(a.x, -60, b.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _ground_material(kind: String) -> Material:
	if _ground_materials.has(kind):
		return _ground_materials[kind]
	var material: Material
	if kind == "wasser":
		material = ShaderMaterial.new()
		material.shader = preload("res://locations/sky/own_water.gdshader")
		material.set_shader_parameter("waves", load(NATURE_DIR + "wellen.png"))
	else:
		material = StandardMaterial3D.new()
		material.albedo_texture = load(NATURE_DIR + ("%s.png" if kind == "saeume" else "boden_%s.png") % kind)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind == "saeume":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			material.alpha_scissor_threshold = 0.5
	_ground_materials[kind] = material
	return material


## Nur die Flächen mit diesen Materialien
static func _part_of(source: Mesh, names: PackedStringArray) -> Mesh:
	var result := ArrayMesh.new()
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		if material != null and String(material.resource_name) in names:
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(i))
			result.surface_set_material(result.get_surface_count() - 1, material)
	return result


## Materialien wie die der Karte; die feineren eigenen Texturen mit Mipmaps wie die großen Texturen des Spiels
static func use_materials(house: MeshInstance3D, own: bool) -> void:
	MapLoader.apply_pixel_material(house, false, false)
	if not own:
		return
	for i in house.mesh.get_surface_count():
		var material := house.get_surface_override_material(i) as BaseMaterial3D
		if material != null:
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
			material.cull_mode = BaseMaterial3D.CULL_BACK


func _show_hint() -> void:
	_hint.text = "H: Häuser wechseln (%s)   K: nächste Stadt" % SHOW_NAMES[show_houses]   # NO_TRANSLATE
