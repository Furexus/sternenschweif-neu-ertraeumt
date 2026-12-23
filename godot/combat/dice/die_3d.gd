@tool
class_name Die3D
extends Node3D
## Ein 3D-Würfel (W6 oder W20) für die Würfelfenster, docs/formate/WUERFELFENSTER.md.
##
## Form und Beschriftung entstehen im Skript: Würfel bzw. Ikosaeder mit flachen Flächen, je Fläche
## eine Zahl als Label3D oder – beim W6 wahlweise – Augen als schwarze Punkte. Gegenüberliegende
## Flächen ergeben zusammen Seitenzahl + 1 (wie bei echten Würfeln). `start_spin()` dreht frei,
## `result_basis(value)` ist die Lage, in der die Fläche mit `value` zur Kamera (+Z) zeigt und ihre
## Zahl aufrecht steht. Bewegungsunschärfe: halbdurchsichtige Kopien der Form in den Lagen der
## letzten Bilder.
##
## Aussehen vor `build()` setzen (das Würfelfenster erledigt das).

## Augenlage je Wert in Flächenkoordinaten (rechts, oben; ±1 = halber Abstand zum Rand)
const PIPS := {
	1: [Vector2(0, 0)],
	2: [Vector2(-1, -1), Vector2(1, 1)],
	3: [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1)],
	4: [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)],
	5: [Vector2(-1, -1), Vector2(-1, 1), Vector2(0, 0), Vector2(1, -1), Vector2(1, 1)],
	6: [Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1)],
}

var body_color := Color(0.93, 0.89, 0.8)
var number_color := Color(0.08, 0.06, 0.05)
var font: Font
## Schriftgröße in Bildschirmpixeln und Weltmaß eines Bildschirmpixels
var font_size := 12
var pixel_size := 0.02
## Kantenglättung statt Nearest-Neighbour für die Zahlen
var smooth := true
## W6 mit Augen statt Zahlen; Augenradius im Verhältnis zur halben Kantenlänge
var pips := true
var pip_size := 0.22
## Abstand der äußeren Augen von der Flächenmitte im Verhältnis zur halben Kantenlänge
var pip_spread := 0.55

var sides := 20
## Wert → [Flächennormale, Richtung "oben" der Zahl]
var _faces := {}
var _mesh: ArrayMesh
var _ghosts: Array[MeshInstance3D] = []
var _history: Array[Basis] = []
var _angular_velocity := Vector3.ZERO


## Form mit `die_sides` Seiten und Umkreisradius `radius` anlegen
func build(die_sides: int, radius: float) -> void:
	sides = die_sides
	var faces := _d20_faces() if sides == 20 else _d6_faces()
	for face in faces:
		for i in face.size():
			face[i] *= radius
	_mesh = _build_mesh(faces, body_color)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	add_child(body)
	_number_faces(faces)
	var distance := _face_distance() * radius
	for value in _faces:
		var normal: Vector3 = _faces[value][0]
		var up: Vector3 = _faces[value][1]
		var face_basis := Basis(up.cross(normal), up, normal)
		if sides == 6 and pips:
			_add_pips(value, face_basis, normal * distance, radius / sqrt(3.0))
		else:
			_add_number(value, face_basis, normal * (distance + 0.002))


func _add_number(value: int, face_basis: Basis, center: Vector3) -> void:
	var label := Label3D.new()
	label.text = str(value)
	label.font = font
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = number_color
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED if smooth else Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if smooth else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.transform = Transform3D(face_basis, center)
	add_child(label)


## Augen als flache schwarze Scheiben; `half_edge`: halbe Kantenlänge der Fläche
func _add_pips(value: int, face_basis: Basis, center: Vector3, half_edge: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = pip_size * half_edge
	disc.bottom_radius = disc.top_radius
	disc.height = 0.004
	disc.radial_segments = 20
	disc.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = number_color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = material
	# Zylinderachse (y) entlang der Flächennormale
	var disc_basis := Basis(face_basis.x, face_basis.z, -face_basis.y)
	for pip in PIPS[value]:
		var pip_node := MeshInstance3D.new()
		pip_node.mesh = disc
		var spot: Vector2 = pip * half_edge * pip_spread
		pip_node.transform = Transform3D(disc_basis, center + face_basis.x * spot.x + face_basis.y * spot.y)
		add_child(pip_node)


## Bewegungsunschärfe: `count` Nachbilder, das erste mit Deckkraft `strength`
func set_motion_blur(count: int, strength: float, color: Color) -> void:
	for ghost in _ghosts:
		ghost.queue_free()
	_ghosts.clear()
	for i in count:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(color, strength * (1.0 - float(i) / count))
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var ghost := MeshInstance3D.new()
		ghost.mesh = _mesh
		ghost.material_override = material
		ghost.top_level = true
		ghost.visible = false
		add_child(ghost)
		_ghosts.append(ghost)


## Schnelles Drehen beginnen: zufällige Achse, `turns_per_second` Umdrehungen je Sekunde
func start_spin(turns_per_second: float) -> void:
	_angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() \
			* turns_per_second * TAU
	basis = Basis(Quaternion(Vector3(randf(), randf(), randf()).normalized(), randf() * TAU))
	_history.clear()


func stop_spin() -> void:
	_angular_velocity = Vector3.ZERO
	for ghost in _ghosts:
		ghost.visible = false


func _process(delta: float) -> void:
	if _angular_velocity == Vector3.ZERO:
		return
	_history.push_front(basis)
	_history.resize(mini(_history.size(), _ghosts.size()))
	basis = (Basis(_angular_velocity.normalized(), _angular_velocity.length() * delta) * basis).orthonormalized()
	for i in _ghosts.size():
		_ghosts[i].visible = i < _history.size()
		if _ghosts[i].visible:
			_ghosts[i].global_transform = Transform3D(_history[i], global_position)


## Lage, in der die Fläche `value` zur Kamera zeigt und ihre Zahl aufrecht steht, um
## `tilt_degrees` nach hinten gekippt und `turn_degrees` seitlich gedreht (damit der Würfel räumlich
## wirkt)
func result_basis(value: int, tilt_degrees: float, turn_degrees: float) -> Basis:
	var normal: Vector3 = _faces[value][0]
	var up: Vector3 = _faces[value][1]
	var face := Basis(up.cross(normal), up, normal)
	return Basis(Vector3.UP, deg_to_rad(turn_degrees)) * Basis(Vector3.RIGHT, deg_to_rad(-tilt_degrees)) \
				* face.transposed()


# --- Form ---------------------------------------------------------------------------------------

## Flächen als Eckpunkt-Listen (Umkreisradius 1)
func _d20_faces() -> Array:
	var phi := (1.0 + sqrt(5.0)) / 2.0
	var points: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-phi, phi]:
			points.append(Vector3(0, a, b))
			points.append(Vector3(a, b, 0))
			points.append(Vector3(b, 0, a))
	var faces := []
	for i in points.size():
		for j in range(i + 1, points.size()):
			for k in range(j + 1, points.size()):
				if is_equal_approx(points[i].distance_to(points[j]), 2.0) \
						and is_equal_approx(points[j].distance_to(points[k]), 2.0) \
						and is_equal_approx(points[i].distance_to(points[k]), 2.0):
					faces.append([points[i].normalized(), points[j].normalized(), points[k].normalized()])
	return faces


func _d6_faces() -> Array:
	var faces := []
	var s := 1.0 / sqrt(3.0)
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for side in [-1.0, 1.0]:
			var n: Vector3 = axis * side
			var u := Vector3.UP if axis != Vector3.UP else Vector3.BACK
			var r := u.cross(n)
			faces.append([(n + u + r) * s, (n + u - r) * s, (n - u - r) * s, (n - u + r) * s])
	return faces


func _face_distance() -> float:
	var face: Array = (_d20_faces() if sides == 20 else _d6_faces())[0]
	var center := Vector3.ZERO
	for p in face:
		center += p
	return (center / face.size()).length()


func _build_mesh(faces: Array, color: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.6
	st.set_material(material)
	for face in faces:
		var center := Vector3.ZERO
		for p in face:
			center += p
		var normal := center.normalized()
		for i in range(1, face.size() - 1):
			for p in [face[0], face[i], face[i + 1]]:
				st.set_normal(normal)
				st.add_vertex(p)
	return st.commit()


## Werte verteilen: Gegenüberliegende Flächen ergeben Seitenzahl + 1; die Zahl steht aufrecht
## zur ersten Ecke der Fläche hin
func _number_faces(faces: Array) -> void:
	var normals: Array[Vector3] = []
	var ups: Array[Vector3] = []
	for face in faces:
		var center := Vector3.ZERO
		for p in face:
			center += p
		center /= face.size()
		normals.append(center.normalized())
		var up: Vector3 = face[0] - center
		if face.size() == 4:          # Quadrat: zur Kantenmitte, nicht zur Ecke
			up = (face[0] + face[1]) / 2.0 - center
		ups.append((up - normals[-1] * up.dot(normals[-1])).normalized())
	var used := {}
	var value := 1
	for i in normals.size():
		if used.has(i):
			continue
		for j in normals.size():
			if j != i and normals[i].dot(normals[j]) < -0.99:
				_faces[value] = [normals[i], ups[i]]
				_faces[sides + 1 - value] = [normals[j], ups[j]]
				used[i] = true
				used[j] = true
				value += 1
				break
