extends Node
## Große 3D-Texturen (`Settings.hd_textures`, `MapLoader.sized_texture`): jede fertige große Textur hat genau die
## doppelte Größe ihrer kleinen (Ausblicke ins Freie eine eigene), der Schalter stellt alle Flächen einer Karte im laufenden Spiel um und wieder zurück (auch Bildfolgen und Feuer). Bilder je
## Karte mit beiden Fassungen nach screens/large_textures_*.png. Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckLargeTextures.tscn [-- --maps=KVIRASIM,BINGE2]

const NEEDS_RENDERING := true
const SMALL := "res://assets/nlt/texturen/"
const LARGE := "res://assets/nlt/texturen_gross/"
## Karte, dazu Feld und Blickrichtung oder ein Modell (Bild vor jeder begehbaren Seite); ohne beides das Startfeld
const VIEWS := [["KVIRASIM", "TAVERN"], ["KVIRASIM", "SHOP"], ["TJOLMAR"], ["GASHOK"], ["LOWANGEN"], ["BINGE2", Vector2i(9, 6), 2],
	["BINGE4"], ["BLUT1"], ["NATURE"], ["PHEXTEMP"],
	["BLUT1", "Z1EXIT"], ["FINSTER", "B1PORTAL"], ["BLUT3", "Z1EXIT"]]

## Eigene Bilder der Ausblicke ins Freie: vom Feld davor ein Texturpunkt je Bildpunkt
const OUTSIDE := {"b1city01": Vector2i(636, 507), "z1exit1": Vector2i(460, 320), "z1exit2": Vector2i(460, 320)}

var _errors := 0
var _checks := 0
var _names := PackedStringArray()


func _ready() -> void:
	_check_files()
	var saved := [Settings.hd_textures, Settings.fire_style]
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	GameState.fill_demo_group()
	GameState.active_heroes()[0].add_to_backpack(Database.item(22), 1)
	var maps := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--maps="):
			maps = argument.trim_prefix("--maps=")
	for view: Array in VIEWS:
		if maps.is_empty() or view[0] in maps.split(","):
			await _view(view)
	Settings.hd_textures = saved[0]
	Settings.fire_style = saved[1]
	print("Prüfungen: %d, Fehler: %d" % [_checks, _errors])
	get_tree().quit(1 if _errors > 0 else 0)


func _check_files() -> void:
	var wrong := PackedStringArray()
	for file in ResourceLoader.list_directory(LARGE):
		if not file.ends_with(".png"):
			continue
		_names.append(file)
		var small: Texture2D = load(SMALL + file) if ResourceLoader.exists(SMALL + file) else null
		var wanted: Vector2i = Vector2i.ZERO if small == null else OUTSIDE.get(file.get_basename(), Vector2i(small.get_size()) * 2)
		if small == null or Vector2i((load(LARGE + file) as Texture2D).get_size()) != wanted:
			wrong.append(file)
	_expect(wrong.is_empty() and not _names.is_empty(), "%d große Texturen in richtiger Größe (falsch: %s)" % [_names.size(), ", ".join(wrong)])


func _view(view: Array) -> void:
	var map: String = view[0]
	# die Karte entsteht mit kleinen Texturen, der Schalter wirkt im laufenden Spiel
	Settings.hd_textures = false
	Settings.fire_style = Settings.FireStyle.TEXTURE
	var target := {"map": map}
	if view.size() == 3:
		target.merge({"field": view[1], "facing": view[2]})
	var mode: Node = SceneRouter.change_mode(&"exploration", target)
	await _frames(12)
	var title := map
	if view.size() == 2:
		title = "%s_%s" % [map, view[1]]
		var loader := mode.find_children("*", "MapLoader", true, false)[0] as MapLoader
		var sides := _sides(loader, view[1])
		_expect(not sides.is_empty(), title + ": Modell mit begehbarem Nachbarfeld")
		for side: Array in sides:
			mode = SceneRouter.change_mode(&"exploration", {"map": map, "field": side[0], "facing": side[1]})
			await _frames(8)
			await _close_windows()
			for on: bool in [false, true]:
				Settings.hd_textures = on
				await _shot("%s_%d_%s" % [title, side[1], "large" if on else "small"])
		Settings.hd_textures = false
		await _frames(4)
	var all := _count(mode)
	_expect(all[1] == 0, "%s: ausgeschaltet nur kleine Texturen %s" % [title, all])
	if view.size() != 2:
		await _shot(title + "_small")
	Settings.hd_textures = true
	await _frames(6)
	_expect(_count(mode) == [0, all[0]], "%s: eingeschaltet nur große Texturen %s" % [title, _count(mode)])
	if view.size() != 2:
		await _shot(title + "_large")
	for style: int in [Settings.FireStyle.SHADER, Settings.FireStyle.TEXTURE]:
		Settings.fire_style = style as Settings.FireStyle
		await _frames(3)
		Settings.hd_textures = style == Settings.FireStyle.TEXTURE
		await _frames(3)
	_expect(_count(mode) == [0, all[0]], "%s: nach dem Umschalten unter dem Feuer-Shader wieder nur große %s" % [title, _count(mode)])
	Settings.hd_textures = false
	await _frames(3)
	_expect(_count(mode) == all, "%s: wieder ausgeschaltet nur kleine %s" % [title, _count(mode)])


## Begehbare Nachbarfelder des ersten Modells `model`, je mit Blick darauf: [[Feld, Blickrichtung], …]
func _sides(loader: MapLoader, model: String) -> Array:
	var sides := []
	for node in loader.get_children():
		if not (node is MeshInstance3D and String(node.name).begins_with(model + "_")):
			continue
		var at := Vector2(node.position.x, node.position.z) / (MapLoader.CELL * loader.scale_factor)
		var field := Vector2i(at.round())
		var steps: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]
		for facing in 4:
			var stand := field + steps[facing]
			if loader.walkable(stand.x, stand.y):
				sides.append([stand, facing])
		break
	return sides


## [Flächen mit kleiner, Flächen mit großer Textur]; gezählt werden nur Texturen, die es in beiden Größen gibt
func _count(mode: Node) -> Array[int]:
	var out: Array[int] = [0, 0]
	for node: MeshInstance3D in mode.find_children("*", "MeshInstance3D", true, false):
		if not node.has_meta(&"pixel_materials"):
			continue
		for i in node.get_surface_override_material_count():
			var material := node.get_surface_override_material(i)
			var texture: Texture2D = null
			if material is BaseMaterial3D:
				texture = (material as BaseMaterial3D).albedo_texture
			elif material is ShaderMaterial:
				texture = (material as ShaderMaterial).get_shader_parameter(&"albedo_texture")
			if texture != null and texture.resource_path.get_file() in _names:
				out[1 if texture.resource_path.begins_with(LARGE) else 0] += 1
	return out


func _shot(title: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../screens/large_textures_%s.png" % title.to_lower())


## Fenster von Ereignissen, die beim Betreten des Feldes aufgehen, schließen
func _close_windows() -> void:
	for i in 6:
		await get_tree().create_timer(0.1).timeout
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				child._done.emit(-1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
	print(("ok      " if ok else "FEHLER  ") + text)
