extends Node
## Animierte Texturen und Feuer (PT67, `TextureAnimation`): je Karte mit bewegten Flächen läuft die Bildfolge, die
## richtigen Flächen zeigen ihr Bild, das Feuer wechselt zwischen Textur und Shader (`Settings.fire_style`) und zurück.
## Bilder nach screens/texture_animation_*.png. Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckTextureAnimation.tscn [-- --maps=BLUT1,NATURE]

const NEEDS_RENDERING := true
## Karte, Modell, Bilder je Folge (0 = im Original kein Bildwechsel), Feuer?
const CASES := [["GASHOK", "WATER", 4, false], ["GASHOK", "SMITH", 4, false], ["NATURE", "N_FLOOR5", 4, false],
	["NATURE", "N_CORPSE", 4, false], ["PHEXTEMP", "PH_GHOST", 4, false], ["PHEXTEMP", "PH_COAL", 0, true],
	["BLUT1", "Z1FIRE1", 3, true], ["BLUT1", "Z1FIRE2", 3, true], ["BLUT2", "Z2FIRE1", 0, true],
	["BLUT3", "Z3FIRE2", 0, true]]

var _errors := 0
var _checks := 0


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	GameState.fill_demo_group()
	GameState.active_heroes()[0].add_to_backpack(Database.item(22), 1)
	var saved := [Settings.fire_style, Settings.dungeon_light]
	var maps := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--maps="):
			maps = argument.trim_prefix("--maps=")
	for case: Array in CASES:
		if not maps.is_empty() and not case[0] in maps.split(","):
			continue
		await _case(case[0], case[1], case[2], case[3])
	Settings.fire_style = saved[0]
	Settings.dungeon_light = saved[1]
	print("Prüfungen: %d, Fehler: %d" % [_checks, _errors])
	get_tree().quit(1 if _errors > 0 else 0)


func _case(map: String, model: String, count: int, fire: bool) -> void:
	var title := "%s %s" % [map, model]
	if model == "PH_GHOST":
		GameState.world.set_flag(&"phextempel_poltergeist_state", 1)
	var mode: Node = SceneRouter.change_mode(&"exploration", {"map": map})
	await _frames(4)
	var loader := mode.find_children("*", "MapLoader", true, false)[0] as MapLoader
	var node := _find(loader, model)
	_expect(node != null, title + ": Modell auf der Karte")
	if node == null:
		return
	var view := _view_field(loader, node)
	mode = SceneRouter.change_mode(&"exploration", {"map": map, "field": view[0], "facing": view[1]})
	await _frames(6)
	loader = mode.find_children("*", "MapLoader", true, false)[0] as MapLoader
	node = _find(loader, model)
	Settings.fire_style = Settings.FireStyle.TEXTURE
	Settings.dungeon_light = Settings.DungeonLight.MODERN
	await _frames(4)
	var seen := {}
	var start := Time.get_ticks_msec()
	while count > 0 and seen.size() < count and Time.get_ticks_msec() - start < 4000:
		var frame := loader.textures.shown_frame(model)
		if frame >= 0:
			seen[frame] = _texture(node, TextureAnimation.FRAMES[model].frames)
		await _frames(1)
	if count > 0:
		_expect(seen.size() == count, "%s: %d Bilder laufen (%s)" % [title, count, seen.values()])
		for frame: int in seen:
			_expect(seen[frame] == TextureAnimation.FRAMES[model].frames[frame], "%s: Fläche zeigt Bild %d" % [title, frame])
	else:
		_expect(loader.textures.shown_frame(model) == -1, title + ": ein Standbild wie im Original")
	await _shot("%s_%s_texture" % [map, model])
	if not fire:
		return
	var before := node.find_children("Flame*", "MeshInstance3D", false, false).filter(func(n: Node3D) -> bool: return n.visible)
	_expect(before.is_empty(), title + ": als Textur ohne Flammen")
	for light: int in [Settings.DungeonLight.MODERN, Settings.DungeonLight.CLASSIC]:
		Settings.dungeon_light = light as Settings.DungeonLight
		Settings.fire_style = Settings.FireStyle.SHADER
		await _frames(20)
		_expect(_ember(node), "%s: Glut als Shader (Licht %d)" % [title, light])
		await _shot("%s_%s_shader%d" % [map, model, light])
	Settings.fire_style = Settings.FireStyle.TEXTURE
	await _frames(3)
	_expect(not _ember(node), title + ": zurück auf die Textur")


func _find(loader: MapLoader, model: String) -> MeshInstance3D:
	for node in loader.get_children():
		if node is MeshInstance3D and (String(node.name).begins_with(model + "_") or String(node.name).begins_with("Figure_" + model)):
			return node
	return null


## Begehbares Nachbarfeld (möglichst zwei Felder weg) mit Blick auf die Kachel
func _view_field(loader: MapLoader, node: MeshInstance3D) -> Array:
	var field := Vector2i((Vector2(node.position.x, node.position.z) / (MapLoader.CELL * loader.scale_factor)).round())
	var steps: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]
	for distance in ([1, 2] if String(node.name).contains("FIRE") else [2, 1]):
		for facing in 4:
			var clear := true
			for i in range(1, distance + 1):
				var at := field + steps[facing] * i
				clear = clear and loader.walkable(at.x, at.y)
			if clear:
				return [field + steps[facing] * distance, facing]
	return [field, 0]


func _texture(node: MeshInstance3D, frames: Array) -> String:
	for i in node.mesh.get_surface_count():
		var material := node.get_surface_override_material(i)
		var texture: Texture2D = material.albedo_texture if material is BaseMaterial3D \
			else (material as ShaderMaterial).get_shader_parameter(&"albedo_texture") if material is ShaderMaterial else null
		if texture != null and texture.resource_path.get_file().get_basename() in frames:
			return texture.resource_path.get_file().get_basename()
	return ""


func _ember(node: MeshInstance3D) -> bool:
	for i in node.mesh.get_surface_count():
		var material := node.get_surface_override_material(i) as ShaderMaterial
		if material != null and material.shader == TextureAnimation.EMBER_SHADER:
			return true
	return false


func _shot(title: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://") + "../screens/texture_animation_%s.png" % title)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, text: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
	print(("ok      " if ok else "FEHLER  ") + text)
