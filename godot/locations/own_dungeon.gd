class_name OwnDungeon
extends RefCounted
## Eigene Wände, Böden und Decken der Dungeons (`assets/eigen/dungeon/`, `tools/dungeon_grafik.py`) anstelle der Flächen des
## Originals: Jede Fläche, deren Material in `SHELLS` steht, wird aus der Form der Kachel neu gebaut. Ganze Wandflächen bekommen
## das Relief ihres Materials, alles Übrige (Türrahmen, Treppenschächte, Böden) die passende Stelle der Textur. Die Muster laufen
## über die Felder hinweg. Die Einrichtung (Türen, Truhen, Hebel, Reliefs …) kommt aus Tafeln (`tafeln/`,
## `tools/dungeon_tafeln.py`): Bild mit den Texturkoordinaten des Originals, dazu die erhabenen Teile im Rahmen jeder Fläche; so
## bewegen sich Türen und Hebel von selbst mit. Was weder das eine noch das andere hat, bleibt am Original sichtbar.

const DIR := "res://assets/eigen/dungeon/"
const PANEL_DIR := DIR + "tafeln/"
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
	"f2w04": "f2w01", "f3t03": "f3w01", "ph_sec1": "ph_wall1", "z1sec": "z0wall2",
}
## Wände und Böden mit einem Motiv: eigene Mauer bzw. eigener Boden, die Tafel (ausgeschnitten) liegt davor
const OVERLAYS := {
	"z1hearth": "z0wall2", "z1wall1": "z0wall2", "z1wall2": "z0wall2", "z3wall1": "z0wall2", "z2wall1": "z0wall1", "k7ciste2": "k2wall2",
	"f2t02": "f2w01", "f2w05": "f2w01", "f2w06": "f2w01", "f2w07": "f2w01", "f2w08": "f2w01", "f3tafel": "f3w01", "f3tafel2": "f3w01",
	"ph_boron": "ph_wall1", "ph_wall2": "ph_wall1", "ph_wall5": "ph_wall1", "ph_wall6": "ph_wall1", "f1w01": "f1w02", "f1w04": "f1w05",
	"k4track": "k4floor1", "f2straw": "f2b02", "f3telep": "f3b02", "z1straw": "z0floor2", "z2straw": "z0floor1", "z3straw": "z0floor2",
	"z3ceil1": "z0ceil2",
}
## Tafeln mit Inschrift: Außerhalb des Deutschen gilt die englische Fassung (`_en`)
const TEXTS: PackedStringArray = ["f3tafel", "f3tafel2", "ph_boron"]
## Motivwände am Rand eines freien Feldes (Zisterne) rücken so weit vor, dass das Relief der Nachbarmauer sie nicht verdeckt
const FORWARD := 10.0
## Tafeln dicht vor der Rückwand des eigenen Felds (sitzendes Skelett): so weit rücken ihre stehenden Teile ins Feld
const INTO_FIELD := {"k2skelet": 16.0}
## Bewegte Glut: je drei Bilder (Name, `_2`, `_3`), beim modernen Feuer der pulsierende Shader (`EmberPanel`)
const EMBERS: PackedStringArray = ["z1fire1", "z2fire1", "ph_coal3"]
## Diese Materialien gibt es als eigene Textur; mit Relief
const WALLS: PackedStringArray = ["k2wall1", "k4wall1", "k7wall1", "k2wall2", "k4wall2", "k4rubble", "k5brook1", "z0wall2", "z0wall1", "f2w01",
	"f3w01", "ph_wall1", "ph_wall3", "ph_wall4", "f1w02", "f1w05", "f1w03"]
const GROUNDS: PackedStringArray = ["k2floor1", "k4floor1", "k4floor2", "k7floor1", "z0floor1", "z0ceil1", "z0floor2", "z0ceil2", "f2d02", "f2b02",
	"f3d03", "f3b02", "ph_ceil1", "ph_ceil2", "ph_flor1", "ph_flor2", "f01d02", "f01d03", "f01b01", "f01b02", "f01b03"]

static var _reliefs := {}          ## Material -> Array[Mesh], je Feld eines
static var _materials := {}        ## Material -> [Standard, modern]
static var _flat_meshes := {}
static var _face_cache := {}       ## Mesh -> Flächen (`faces_of`)
static var _panel_meshes := {}       ## Mesh -> [[Tafel, ausgeschnitten, Mesh], …]
static var _panel_files := {}        ## Material -> gibt es eine Tafel?
static var _hidden: StandardMaterial3D


## Eigene Textur für ein Material des Originals, "" = keine
static func shell_of(material: Material) -> String:
	if material == null:
		return ""
	var name := _name_of(material)
	name = OVERLAYS.get(name, ALIASES.get(name, name))
	return name if name in WALLS or name in GROUNDS else ""


## Tafel für ein Material des Originals, "" = keine
static func panel_of(material: Material) -> String:
	if material == null:
		return ""
	var name := _name_of(material)
	if not _panel_files.has(name):
		_panel_files[name] = not name.is_empty() and ResourceLoader.exists(PANEL_DIR + name + ".png")
	return name if _panel_files[name] else ""


## Wird die Fläche des Originals durch eigene ersetzt?
static func is_replaced(material: Material) -> bool:
	return not shell_of(material).is_empty() or not panel_of(material).is_empty()


static func _name_of(material: Material) -> String:
	return String(material.resource_name).to_lower().trim_suffix(MapLoader.CUT_SUFFIX).trim_suffix("_raw")


## Hat das Modell Flächen, die ersetzt werden?
static func has_shells(mesh: Mesh) -> bool:
	return mesh != null and not (faces_of(mesh).is_empty() and _panels_of(mesh).is_empty())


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
	var motifs := {}               ## Mauern, vor denen eine Tafel liegt: ohne Relief
	var decals: Array[Plane] = []
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var shell := shell_of(material)
		var points := _triangles(mesh, i)
		var motif := material != null and OVERLAYS.has(_name_of(material))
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
			if motif:
				motifs[key] = true
			groups[key].points.append_array(PackedVector3Array([points[t], points[t + 1], points[t + 2]]))
			groups[key].area += (points[t + 1] - points[t]).cross(points[t + 2] - points[t]).length() / 2.0
	for key: String in groups:
		var face: Dictionary = groups[key]
		var sum := Vector3.ZERO
		for point: Vector3 in face.points:
			sum += point
		face.along = (sum / face.points.size()).dot(_right(face.normal)) if absf(face.normal.y) < 0.5 else 0.0    # seitlich verschoben?
		face.full = absf(face.normal.y) < 0.05 and absf(face.area - 2 * HALF * _height(face.shell)) < 60.0 and face.shell in WALLS and absf(face.along) < 1.0
		face.motif = motifs.has(key)
		face.decal = face.motif or decals.any(func(plane: Plane) -> bool: return plane.normal.dot(face.normal) > 0.99 and absf(plane.d - face.offset) < 6.0)
	_face_cache[mesh] = groups.values()
	return _face_cache[mesh]


## Wand auf der Feldgrenze, die ins eigene Feld schaut?
static func _faces_inside(normal: Vector3, offset: float) -> bool:
	return absf(normal.y) < 0.3 and offset < -HALF + 2.0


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
static func build(parent: Node3D, mesh: Mesh, turn: float, at: Vector2i, hidden_side: Callable, furnished := true) -> void:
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
	if furnished:
		furnish(parent, mesh, turn)


## Nur die Tafeln eines Modells (auch für die Figuren im Freien)
static func furnish(parent: Node3D, mesh: Mesh, turn := 0.0) -> void:
	for panel: Array in _panels_of(mesh):
		var node: MeshInstance3D = EmberPanel.new() if panel[0] in EMBERS else MeshInstance3D.new()
		node.mesh = panel[2]
		node.rotation.y = turn
		node.set_meta(&"panel", panel[0])
		_dress(node, panel)
		parent.add_child(node)


## Tafeln eines Modells, je Bild ein Mesh: die Flächen mit den Texturkoordinaten des Originals und das Relief je ganzer Fläche
static func _panels_of(mesh: Mesh) -> Array:
	if _panel_meshes.has(mesh):
		return _panel_meshes[mesh]
	var tools := {}                ## [Bild, ausgeschnitten] -> [Punkte, UV, Normalen]
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var name := panel_of(material)
		if name.is_empty():
			continue
		var cut := OVERLAYS.has(name) or String(material.resource_name).to_lower().contains(MapLoader.CUT_SUFFIX)
		var key := [name, cut]
		if not tools.has(key):
			tools[key] = [PackedVector3Array(), PackedVector2Array(), PackedVector3Array()]
		for frame: Dictionary in _frames_of(mesh, i):
			var lift: Vector3 = frame.normal * (0.5 if cut else 0.0)
			if OVERLAYS.has(name) and _faces_inside(frame.normal, frame.normal.dot(frame.points[0])):
				lift += frame.normal * FORWARD
			if INTO_FIELD.has(name) and absf(frame.normal.y) < 0.3:
				lift = Vector3(frame.normal.x, 0, frame.normal.z) * -signf(frame.normal.dot(frame.points[0])) * INTO_FIELD[name]
			_append(tools[key], frame.points, frame.uvs, lift)
			if frame.full:
				_append_relief(tools[key], name, frame, lift)
	var result := []
	for key: Array in tools:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = tools[key][0]
		arrays[Mesh.ARRAY_TEX_UV] = tools[key][1]
		arrays[Mesh.ARRAY_NORMAL] = tools[key][2]
		var panel := ArrayMesh.new()
		panel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.append([key[0], key[1], panel])
	_panel_meshes[mesh] = result
	return result


## Rahmen der Flächen eines Materials: Dreiecke mit gleicher Lage des Bilds; {origin, right, down, normal, points, uvs, full}
static func _frames_of(mesh: Mesh, surface: int) -> Array:
	var points := _triangles(mesh, surface)
	var uvs := _triangle_uvs(mesh, surface)
	var frames: Array[Dictionary] = []
	for t in range(0, points.size(), 3):
		var a := points[t + 1] - points[t]
		var b := points[t + 2] - points[t]
		var normal := -a.cross(b)
		if normal.length_squared() < 0.01:
			continue
		normal = normal.normalized()
		var p := uvs[t + 1] - uvs[t]
		var q := uvs[t + 2] - uvs[t]
		var det := p.x * q.y - q.x * p.y
		var right := (a * q.y - b * p.y) / det if absf(det) > 0.0001 else Vector3.ZERO
		var down := (b * p.x - a * q.x) / det if absf(det) > 0.0001 else Vector3.ZERO
		var origin := points[t] - right * uvs[t].x - down * uvs[t].y
		var frame := {}
		for known in frames:           # leicht trapezförmige Wände: die beiden Hälften weichen etwas voneinander ab
			if known.normal.dot(normal) > 0.99 and maxf(known.origin.distance_to(origin), maxf(known.right.distance_to(right), known.down.distance_to(down))) < 7.0:
				frame = known
		if frame.is_empty():
			frame = {"origin": origin, "right": right, "down": down, "normal": normal, "points": PackedVector3Array(), "uvs": PackedVector2Array(), "area": 0.0}
			frames.append(frame)
		for i in 3:
			frame.points.append(points[t + i])
			frame.uvs.append(uvs[t + i])
		frame.area += absf(det) / 2.0
	for frame in frames:
		frame.full = absf(frame.area - 1.0) < 0.06 and frame.right.length() > 4.0 and frame.down.length() > 4.0
	return frames


static func _triangle_uvs(mesh: Mesh, surface: int) -> PackedVector2Array:
	var arrays := mesh.surface_get_arrays(surface)
	var uvs := PackedVector2Array()
	if arrays[Mesh.ARRAY_TEX_UV] == null:
		uvs.resize(_triangles(mesh, surface).size())
		return uvs
	if arrays[Mesh.ARRAY_INDEX] == null:
		return arrays[Mesh.ARRAY_TEX_UV]
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		uvs.append(arrays[Mesh.ARRAY_TEX_UV][index])
	return uvs


static func _append(tool: Array, points: PackedVector3Array, uvs: PackedVector2Array, lift: Vector3) -> void:
	for t in range(0, points.size(), 3):
		var normal := -(points[t + 1] - points[t]).cross(points[t + 2] - points[t]).normalized()
		if normal.dot(lift) < 0.0:
			normal = -normal
		for i in 3:
			tool[0].append(points[t + i] + lift)
			tool[1].append(uvs[t + i])
			tool[2].append(normal)


## Relief der Tafel (x, y als Bildanteile, z = Höhe in Einheiten) in den Rahmen einer Fläche setzen
static func _append_relief(tool: Array, name: String, frame: Dictionary, lift: Vector3) -> void:
	if not ResourceLoader.exists(PANEL_DIR + name + ".obj"):
		return
	if not _reliefs.has(name):
		var source: Mesh = load(PANEL_DIR + name + ".obj")
		_reliefs[name] = [_triangles(source, 0), _triangle_uvs(source, 0)]
	var points: PackedVector3Array = _reliefs[name][0]
	for t in range(0, points.size(), 3):
		var corners: Array[Vector3] = []
		for i in 3:
			var local := points[t + i]
			corners.append(frame.origin + frame.right * local.x + frame.down * local.y + frame.normal * local.z + lift)
		var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
		if normal.dot(frame.normal) < 0.0:
			normal = -normal
		# Vorderseite nach außen, auch bei gespiegelt liegendem Bild (sonst dreht Godot die Normale um: schwarz)
		var turned := (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0
		for k in 3:
			var i := [0, 2, 1][k] as int if turned else k
			tool[0].append(corners[i])
			tool[1].append(_reliefs[name][1][t + i])
			tool[2].append(normal)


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
		var forward: Vector3 = face.normal * (FORWARD if face.motif and _faces_inside(face.normal, face.offset) else 0.0)
		for local: Vector3 in face.points:
			local += forward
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


static func _dress(node: MeshInstance3D, panel: Array) -> void:
	var file: String = panel[0]
	if file in TEXTS and not Settings.current_language().begins_with("de"):
		file += "_en"
	if node is EmberPanel:
		var pictures: Array[Texture2D] = []
		for suffix: String in ["", "_2", "_3"]:
			pictures.append(load(PANEL_DIR + file + suffix + ".png"))
		(node as EmberPanel).set_up(pictures, _new_materials(pictures[0], panel[1]))
		return
	var key := "%s %s" % [file, panel[1]]
	if not _materials.has(key):
		_materials[key] = _new_materials(load(PANEL_DIR + file + ".png"), panel[1])
	node.set_meta(&"pixel_materials", [_materials[key][0]])
	node.set_meta(&"modern_materials", [_materials[key][1]])
	MapLoader._use_materials(node)


static func _new_materials(texture: Texture2D, cut := false) -> Array:
	var standard := StandardMaterial3D.new()
	standard.albedo_texture = texture
	standard.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	standard.cull_mode = BaseMaterial3D.CULL_DISABLED
	if cut:
		standard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		standard.alpha_scissor_threshold = 0.5
	var modern := ShaderMaterial.new()
	modern.shader = MapLoader.MODERN_SHADER
	modern.set_shader_parameter("albedo_texture", texture)
	modern.set_shader_parameter("mipmaps", true)
	modern.set_shader_parameter("scissor", cut)
	return [standard, modern]


static func _add(parent: Node3D, mesh: Mesh, shell: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	if not _materials.has(shell):
		_materials[shell] = _new_materials(load(DIR + shell + ".png"))
	node.set_meta(&"pixel_materials", [_materials[shell][0]])
	node.set_meta(&"modern_materials", [_materials[shell][1]])
	MapLoader._use_materials(node)
	return node


## Eigene Glut: drei Bilder im Wechsel bzw. (`Settings.fire_style` Modern) der pulsierende Shader über dem ersten
class EmberPanel extends MeshInstance3D:
	const SECONDS := 0.22
	var _pictures: Array[Texture2D] = []
	var _own_materials: Array = []
	var _ember := ShaderMaterial.new()
	var _shown := -1
	var _style := -1
	var _time := 0.0

	func set_up(pictures: Array[Texture2D], materials: Array) -> void:
		_pictures = pictures
		_own_materials = materials
		_ember.shader = TextureAnimation.EMBER_SHADER
		_ember.set_shader_parameter(&"albedo_texture", pictures[0])
		_show()

	func shown_frame() -> int:
		return _shown

	func _process(delta: float) -> void:
		_time += delta
		if _style != Settings.fire_style:
			_show()
		var frame := int(_time / SECONDS) % _pictures.size()
		if frame != _shown:
			_shown = frame
			(_own_materials[0] as StandardMaterial3D).albedo_texture = _pictures[frame]
			(_own_materials[1] as ShaderMaterial).set_shader_parameter(&"albedo_texture", _pictures[frame])

	func _show() -> void:
		_style = Settings.fire_style
		var modern := _style == Settings.FireStyle.SHADER
		set_meta(&"pixel_materials", [_ember if modern else _own_materials[0]])
		set_meta(&"modern_materials", [_ember if modern else _own_materials[1]])
		MapLoader._use_materials(self)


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
			if everything or is_replaced(tile.mesh.surface_get_material(i)):
				materials[i] = _hidden_material(key) if on else tile.get_meta(saved)[i]
	MapLoader._use_materials(tile)


static func _hidden_material(key: StringName) -> Material:
	return _hidden if key == &"pixel_materials" else null


## Ist diese Fläche des Originals gerade ausgeblendet? (`TextureAnimation` ändert dann nur das gemerkte Material)
static func is_hidden(tile: MeshInstance3D, key: StringName, surface: int) -> bool:
	return _hidden != null and tile.has_meta(StringName("own_" + key)) and (tile.get_meta(key) as Array)[surface] == _hidden_material(key)
