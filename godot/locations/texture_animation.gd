class_name TextureAnimation
extends Node
## Animierte Texturen der Original-Modelle (PT67, `docs/formate/NLT_FORMATE_3D.md` „Animierte Texturen“): Wasser,
## Rauch der Schmieden, Sumpfboden, Poltergeist im Phextempel und die Glut in den Blutzinnen. Das Original tauscht je
## Karte die Texturen einzelner Modelle in festem Takt; hier wechselt ein Knoten je Karte (`MapLoader.textures`) die
## Textur aller betroffenen Flächen gemeinsam. Feuer kann statt der Bilder ein Shader zeigen (`Settings.fire_style`):
## pulsierende Glut (`fire_embers.gdshader`), Flammen (`fire_flames.gdshader`) und flackerndes Licht.

const EMBER_SHADER := preload("res://locations/fire_embers.gdshader")
const FLAME_SHADER := preload("res://locations/fire_flames.gdshader")
## Modell → Bilder der Reihe nach und Dauer eines Bilds in Sekunden; `maps` (leer = alle) begrenzt auf Karten
const FRAMES := {
	"WATER": {"frames": ["water1", "water2", "water3", "water4"], "seconds": 0.3},
	"SMITH": {"frames": ["smoke1", "smoke2", "smoke3", "smoke4"], "seconds": 0.3},
	"N_FLOOR5": {"frames": ["n_floo51", "n_floo52", "n_floo53", "n_floo54"], "seconds": 0.35},
	"N_CORPSE": {"frames": ["n_corps1", "n_corps2", "n_corps3", "n_corps4"], "seconds": 0.35},
	"PH_GHOST": {"frames": ["ph_pg01", "ph_pg02", "ph_pg03", "ph_pg04"], "seconds": 0.2},
	"Z1FIRE1": {"frames": ["z1fire1", "z1fire2", "z1fire3"], "seconds": 0.2, "maps": ["BLUT1"]},
	"Z1FIRE2": {"frames": ["z1fire1", "z1fire2", "z1fire3"], "seconds": 0.2, "maps": ["BLUT1"]},
	"Z1FIRE3": {"frames": ["z1fire1", "z1fire2", "z1fire3"], "seconds": 0.2, "maps": ["BLUT1"]},
}
## Im Sumpf läuft auch das Wasser langsamer
const SWAMP := "NATURE"
const SWAMP_SECONDS := 0.35
## Feuerflächen für den Shader: Textur → schlagen Flammen heraus? (die Kohlen im Phextempel glühen nur)
const FIRE := {"z1fire1": true, "z2fire1": true, "ph_coal3": false}
## Flammen je Feuerstelle: Lage und Größe in Original-Einheiten
const FLAMES := [[Vector2(0, 0), 46.0, 62.0], [Vector2(-22, 12), 30.0, 38.0], [Vector2(20, 16), 32.0, 44.0],
	[Vector2(8, -22), 34.0, 48.0]]
## Unter einem Kessel züngeln sie niedrig um dessen Rand
const KETTLE := "z1fire5"
const KETTLE_FLAMES := [[Vector2(-50, 12), 24.0, 28.0], [Vector2(50, 8), 24.0, 32.0], [Vector2(6, 52), 26.0, 26.0],
	[Vector2(-8, -52), 26.0, 28.0], [Vector2(-37, -36), 22.0, 24.0], [Vector2(37, -36), 22.0, 28.0], [Vector2(38, 38), 20.0, 24.0],
	[Vector2(-34, 40), 22.0, 26.0]]
const LIGHT_COLOR := Color(1.0, 0.5, 0.18)
const LIGHT_ENERGY := 1.3
const LIGHT_RANGE := 4.5

## Kartenname in Großbuchstaben
var map_name := ""
## Gruppen gleicher Bildfolge: Schlüssel → {"frames": Array[Texture2D], "seconds", "surfaces": [[Knoten, Fläche], …], "shown"}
var _groups := {}
## Feuerstellen: {"node", "surface", "standard", "modern", "ember", "extras"}
var _fires: Array[Dictionary] = []
var _time := 0.0
var _style := -1


## Eine Kachel aufnehmen, falls ihr Modell animierte Texturen oder Feuer hat (nach `MapLoader.apply_pixel_material`)
func add(node: MeshInstance3D, file: String) -> void:
	if not node.has_meta(&"pixel_materials"):
		return
	var model := file.get_basename().to_upper()
	var plan: Dictionary = FRAMES.get(model, {})
	if not plan.is_empty() and plan.has("maps") and not map_name in plan.maps:
		plan = {}
	var materials: Array = node.get_meta(&"pixel_materials")
	for i in materials.size():
		var material := materials[i] as BaseMaterial3D
		if material == null or material.albedo_texture == null:
			continue
		var stem := material.albedo_texture.resource_path.get_file().get_basename()
		if not plan.is_empty() and stem in plan.frames:
			_group(model, plan, material.albedo_texture.resource_path.get_base_dir()).surfaces.append([node, i])
		if FIRE.has(stem):
			_fires.append({"node": node, "surface": i, "standard": material, "modern": node.get_meta(&"modern_materials")[i],
				"flames": FIRE[stem]})
			_style = -1
	set_process(not _groups.is_empty() or not _fires.is_empty())


func _group(model: String, plan: Dictionary, dir: String) -> Dictionary:
	if not _groups.has(model):
		var frames: Array[Texture2D] = []
		for stem: String in plan.frames:
			frames.append(MapLoader.sized_texture(load("%s/%s.png" % [dir, stem]), MapLoader.large_textures))
		_groups[model] = {"frames": frames, "seconds": SWAMP_SECONDS if map_name == SWAMP else float(plan.seconds),
			"surfaces": [], "shown": -1}
	return _groups[model]


func _ready() -> void:
	set_process(not _groups.is_empty() or not _fires.is_empty())


func _process(delta: float) -> void:
	_time += delta
	if _style != Settings.fire_style:
		_style = Settings.fire_style
		_fires = _fires.filter(func(fire: Dictionary) -> bool: return is_instance_valid(fire.node))
		for fire in _fires:
			_apply_fire(fire, _style == Settings.FireStyle.SHADER)
		# die Texturen standen unter dem Shader still: jetzt alle auf das laufende Bild
		for group: Dictionary in _groups.values():
			group.shown = -1
	for group: Dictionary in _groups.values():
		var shown: int = int(_time / group.seconds) % group.frames.size()
		if shown == group.shown:
			continue
		group.shown = shown
		group.surfaces = group.surfaces.filter(func(entry: Array) -> bool: return is_instance_valid(entry[0]))
		for entry: Array in group.surfaces:
			_show_texture(entry[0], entry[1], group.frames[shown])


## Große Texturen an oder aus (`MapLoader.set_large_textures`): Bildfolgen und die gerade nicht gezeigten Materialien der
## Feuerstellen umstellen; danach zeigt jede Fläche das laufende Bild neu
func set_large_textures(on: bool) -> void:
	for group: Dictionary in _groups.values():
		for i in group.frames.size():
			group.frames[i] = MapLoader.sized_texture(group.frames[i], on)
		group.shown = -1
	for fire in _fires:
		for key: String in ["standard", "modern", "ember"]:
			if fire.get(key) != null:
				MapLoader.size_material(fire[key], on)


## Welches Bild gerade zu sehen ist (Prüfung); −1 ohne Bildfolge
func shown_frame(model: String) -> int:
	return _groups[model].shown if _groups.has(model) else -1


func _show_texture(node: MeshInstance3D, surface: int, texture: Texture2D) -> void:
	for key: StringName in [&"pixel_materials", &"modern_materials"]:
		var saved := StringName("own_" + key)
		var material: Material = node.get_meta(saved if node.has_meta(saved) else key)[surface]
		if material is BaseMaterial3D:
			(material as BaseMaterial3D).albedo_texture = texture
		elif material is ShaderMaterial and (material as ShaderMaterial).shader != EMBER_SHADER:
			(material as ShaderMaterial).set_shader_parameter(&"albedo_texture", texture)


## Feuerstelle auf Shader bzw. zurück auf die Texturen stellen
func _apply_fire(fire: Dictionary, shader: bool) -> void:
	var node: MeshInstance3D = fire.node
	if shader and not fire.has("ember"):
		var ember := ShaderMaterial.new()
		ember.shader = EMBER_SHADER
		ember.set_shader_parameter(&"albedo_texture", (fire.standard as BaseMaterial3D).albedo_texture)
		fire.ember = ember
		fire.extras = _flames(node, fire.surface, fire.flames)
	for pair: Array in [[&"pixel_materials", "standard"], [&"modern_materials", "modern"]]:
		var material: Material = fire.ember if shader else fire[pair[1]]
		var saved := StringName("own_" + pair[0])                # eigene Fläche davor (`OwnDungeon`): Original bleibt verborgen
		if node.has_meta(saved):
			(node.get_meta(saved) as Array)[fire.surface] = material
		if not OwnDungeon.is_hidden(node, pair[0], fire.surface):
			(node.get_meta(pair[0]) as Array)[fire.surface] = material
	MapLoader._use_materials(node)
	for extra: Node3D in fire.get("extras", []):
		extra.visible = shader


## Flammen und Licht über der Fläche; `burning` falsch: nur ein schwaches Glühen
func _flames(node: MeshInstance3D, surface: int, burning: bool) -> Array[Node3D]:
	var points: PackedVector3Array = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	var center := box.get_center()
	center.y = box.end.y
	var out: Array[Node3D] = []
	if burning:
		var kettle := false
		for i in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(i)
			kettle = kettle or (material is BaseMaterial3D and (material as BaseMaterial3D).albedo_texture != null \
				and (material as BaseMaterial3D).albedo_texture.resource_path.get_file().get_basename() == KETTLE)
		var places: Array = KETTLE_FLAMES if kettle else FLAMES
		for i in places.size():
			var quad := QuadMesh.new()
			quad.size = Vector2(places[i][1], places[i][2])
			quad.center_offset = Vector3(0, places[i][2] / 2.0, 0)
			var burn := ShaderMaterial.new()
			burn.shader = FLAME_SHADER
			burn.set_shader_parameter(&"seed", i * 7.3 + node.position.x)
			var flame := MeshInstance3D.new()
			flame.name = "Flame%d" % i
			flame.mesh = quad
			flame.material_override = burn
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.position = center + Vector3(places[i][0].x, 1.0, places[i][0].y)
			node.add_child(flame)
			out.append(flame)
	var light := FireLight.new()
	light.name = "FireLight"
	light.light_color = LIGHT_COLOR
	light.full_energy = LIGHT_ENERGY * (1.0 if burning else 0.4)
	light.omni_range = LIGHT_RANGE * (1.0 if burning else 0.6)
	light.position = center + Vector3(0, 40, 0)
	node.add_child(light)
	out.append(light)
	return out


## Flackerndes Licht einer Feuerstelle
class FireLight extends OmniLight3D:
	var full_energy := 1.0
	var _clock := randf() * 10.0

	func _process(delta: float) -> void:
		_clock += delta
		light_energy = full_energy * (0.86 + 0.09 * sin(_clock * 9.0) + 0.05 * sin(_clock * 23.0 + 1.3))
