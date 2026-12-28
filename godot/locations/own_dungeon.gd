class_name OwnDungeon
extends RefCounted
## Eigene Wände, Böden und Decken der Dungeons (`assets/eigen/dungeon/`, `tools/dungeon_grafik.py`) anstelle der Flächen des
## Originals: Jede Fläche, deren Material in `SHELLS` steht, wird aus der Form der Kachel neu gebaut. Ganze Wandflächen bekommen
## das Relief ihres Materials, alles Übrige (Türrahmen, Treppenschächte, Böden) die passende Stelle der Textur. Die Muster laufen
## über die Felder hinweg. Was nicht in `SHELLS` steht (Türen, Truhen, Hebel …), bleibt am Original sichtbar.

const DIR := "res://assets/eigen/dungeon/"
const HALF := 86.0
const HEIGHT := 120.0
## Die Räume des Palasts sind höher; ihre Wandtexturen reichen über die ganze Höhe
const TALL: PackedStringArray = ["f1w02", "f1w03", "f1w05"]
const TALL_HEIGHT := 140.0
## Wandtexturen reichen über so viele Felder, Böden und Decken über `GROUND_FIELDS`
const WALL_FIELDS := 4
const GROUND_FIELDS := 2
## Material des Originals -> eigene Textur (gleiche Mauer mit anderen Einzelheiten); die übrigen heißen wie ihre Datei
const ALIASES := {
	"f3w02": "f3w01", "f3w03": "f3w01", "f3w05": "f3w01", "f3w06": "f3w01", "f3w07": "f3w01", "f3t01": "f3w01",
	"f3b01": "f3b02", "f3d01": "f3d03", "f2b01": "f2b02", "f2d01": "f2d02", "f2stein1": "f2w01", "f2gitt02": "f2w01",
}
## Diese Materialien gibt es als eigene Textur; mit Relief
const WALLS: PackedStringArray = ["k2wall1", "k4wall1", "k7wall1", "k2wall2", "k4wall2", "k4rubble", "k5brook1", "z0wall2", "z0wall1", "f2w01",
	"f3w01", "ph_wall1", "ph_wall3", "ph_wall4", "f1w02", "f1w05", "f1w03"]
const GROUNDS: PackedStringArray = ["k2floor1", "k4floor1", "k4floor2", "k7floor1", "z0floor1", "z0ceil1", "z0floor2", "z0ceil2", "f2d02", "f2b02",
	"f3d03", "f3b02", "ph_ceil1", "ph_ceil2", "ph_flor1", "ph_flor2", "f01d02", "f01d03", "f01b01", "f01b02", "f01b03"]

static var _reliefs := {}          ## Material -> Array[Mesh], je Feld eines
static var _materials := {}        ## Material -> [Standard, modern]
static var _flat_meshes := {}
static var _face_cache := {}       ## Mesh -> Flächen (`faces_of`)
static var _hidden: StandardMaterial3D


## Eigene Textur für ein Material des Originals, "" = keine
static func shell_of(material: Material) -> String:
	if material == null:
		return ""
	var name := String(material.resource_name).to_lower().trim_suffix("_raw")
	name = ALIASES.get(name, name)
	return name if name in WALLS or name in GROUNDS else ""


## Hat das Modell Flächen, die ersetzt werden?
static func has_shells(mesh: Mesh) -> bool:
	return mesh != null and not faces_of(mesh).is_empty()


## Ganze Mauerblöcke: vier volle Wände nach außen; Wände zwischen zweien sieht man nie
static func is_solid(mesh: Mesh) -> bool:
	var sides := 0
	for face: Dictionary in faces_of(mesh):
		sides += int(face.full and face.level == 0 and absf(face.offset - HALF) < 0.5)
	return sides == 4


## Flächen des Modells mit eigenem Material: {shell, normal, offset, points, full, level, decal}
static func faces_of(mesh: Mesh) -> Array:
	if _face_cache.has(mesh):
		return _face_cache[mesh]
	var groups := {}
	var decals: Array[Plane] = []
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var shell := shell_of(material)
		var points := _triangles(mesh, i)
		for t in range(0, points.size(), 3):
			var normal := -(points[t + 1] - points[t]).cross(points[t + 2] - points[t])
			if normal.length_squared() < 0.01:
				continue
			normal = normal.normalized()
			var offset := normal.dot(points[t])
			if shell.is_empty():
				if material is BaseMaterial3D and (material as BaseMaterial3D).albedo_texture != null:
					decals.append(Plane(normal, offset))
				continue
			var level := floori(((points[t].y + points[t + 1].y + points[t + 2].y) / 3.0 + 60.0) / HEIGHT) if absf(normal.y) < 0.5 else 0
			var key := "%s %v %d %d" % [shell, normal.snappedf(0.05), roundi(offset * 2), level]
			if not groups.has(key):
				groups[key] = {"shell": shell, "normal": normal, "offset": offset, "points": PackedVector3Array(), "level": level, "area": 0.0}
			groups[key].points.append_array(PackedVector3Array([points[t], points[t + 1], points[t + 2]]))
			groups[key].area += (points[t + 1] - points[t]).cross(points[t + 2] - points[t]).length() / 2.0
	for face: Dictionary in groups.values():
		face.full = absf(face.normal.y) < 0.05 and absf(face.area - 2 * HALF * _height(face.shell)) < 60.0 and face.shell in WALLS
		face.decal = decals.any(func(plane: Plane) -> bool: return plane.normal.dot(face.normal) > 0.99 and absf(plane.d - face.offset) < 6.0)
	_face_cache[mesh] = groups.values()
	return _face_cache[mesh]


static func _height(shell: String) -> float:
	return TALL_HEIGHT if shell in TALL else HEIGHT


static func _triangles(mesh: Mesh, surface: int) -> PackedVector3Array:
	var arrays := mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if arrays[Mesh.ARRAY_INDEX] == null:
		return points
	var result := PackedVector3Array()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		result.append(points[index])
	return result


## Die eigenen Flächen einer Kachel unter `parent` (nach Norden ausgerichtet) aufbauen. `turn`: Drehung der Kachel, `at`: Feld,
## `hidden_side`: liefert für eine Richtung (Vector2i), ob dort ein Mauerblock anschließt
static func build(parent: Node3D, mesh: Mesh, turn: float, at: Vector2i, hidden_side: Callable) -> void:
	var basis := Basis(Vector3.UP, turn)
	var solid := is_solid(mesh)
	var flat := {}
	for face: Dictionary in faces_of(mesh):
		var normal: Vector3 = basis * face.normal
		if face.full and solid and hidden_side.call(Vector2i(roundi(normal.x), roundi(normal.z))):
			continue
		if face.full and not face.decal and face.level == 0:
			var node := _add(parent, _relief(face.shell, posmod(_along(normal, at), WALL_FIELDS)), face.shell)
			node.rotation.y = atan2(-normal.x, -normal.z)
			node.position = normal * (face.offset - HALF)
			continue
		if not flat.has(face.shell):
			flat[face.shell] = []
		flat[face.shell].append(face)
	for shell: String in flat:
		var key := [mesh, shell, roundi(turn / (PI / 2)), posmod(at.x, 4), posmod(at.y, 4), flat[shell].size()]
		if not _flat_meshes.has(key):
			_flat_meshes[key] = _flat_mesh(flat[shell], basis, at)
		_add(parent, _flat_meshes[key], shell)


## Rechte Seite aus Sicht dessen, der auf die Fläche schaut (auf die Achsen gerundet)
static func _right(normal: Vector3) -> Vector3:
	var straight := Vector3(signf(normal.x), 0, 0) if absf(normal.x) > absf(normal.z) else Vector3(0, 0, signf(normal.z))
	return (-straight).cross(Vector3.UP)


static func _along(normal: Vector3, at: Vector2i) -> int:
	var right := _right(normal)
	return roundi(at.x * right.x + at.y * right.z)


static func _flat_mesh(faces: Array, basis: Basis, at: Vector2i) -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for face: Dictionary in faces:
		var normal: Vector3 = basis * face.normal
		var right := _right(normal)
		var wall: bool = face.shell in WALLS
		for local: Vector3 in face.points:
			var point := basis * local
			var uv := Vector2(at.x + (point.x + HALF) / (2 * HALF), at.y + (point.z + HALF) / (2 * HALF))    # in Feldern
			if absf(normal.y) < 0.7:
				uv = Vector2(_along(normal, at) + (point.dot(right) + HALF) / (2 * HALF), (_height(face.shell) - 60.0 - point.y) / _height(face.shell))
			if not wall and absf(normal.y) < 0.7:
				uv.y *= _height(face.shell) / (2 * HALF)
			uvs.append(Vector2(uv.x / WALL_FIELDS, uv.y) if wall else uv / GROUND_FIELDS)
			points.append(point)
			normals.append(normal)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Relief eines Feldes der Wand (Oberfläche `part` der OBJ-Datei)
static func _relief(shell: String, part: int) -> Mesh:
	if not _reliefs.has(shell):
		var source: Mesh = load(DIR + shell + ".obj")
		var parts: Array[Mesh] = []
		for i in source.get_surface_count():
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(i))
			parts.append(mesh)
		_reliefs[shell] = parts
	return _reliefs[shell][part]


static func _add(parent: Node3D, mesh: Mesh, shell: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	if not _materials.has(shell):
		var standard := StandardMaterial3D.new()
		standard.albedo_texture = load(DIR + shell + ".png")
		standard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		standard.cull_mode = BaseMaterial3D.CULL_DISABLED
		var modern := ShaderMaterial.new()
		modern.shader = MapLoader.MODERN_SHADER
		modern.set_shader_parameter("albedo_texture", standard.albedo_texture)
		modern.set_shader_parameter("mipmaps", true)
		_materials[shell] = [standard, modern]
	node.set_meta(&"pixel_materials", [_materials[shell][0]])
	node.set_meta(&"modern_materials", [_materials[shell][1]])
	MapLoader._use_materials(node)
	return node


## Am Original die ersetzten Flächen (`everything`: alle) aus- bzw. wieder einblenden; Animationen laufen dort weiter
static func hide_original(tile: MeshInstance3D, on: bool, everything := false) -> void:
	if _hidden == null:
		_hidden = StandardMaterial3D.new()
		_hidden.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hidden.albedo_color = Color(1, 1, 1, 0)
	for key: StringName in [&"pixel_materials", &"modern_materials"]:
		var saved := StringName("own_" + key)
		if not tile.has_meta(saved):
			tile.set_meta(saved, (tile.get_meta(key) as Array).duplicate())
		var materials: Array = tile.get_meta(key)
		for i in materials.size():
			if everything or not shell_of(tile.mesh.surface_get_material(i)).is_empty():
				materials[i] = (_hidden if key == &"pixel_materials" else null) if on else tile.get_meta(saved)[i]
	MapLoader._use_materials(tile)
