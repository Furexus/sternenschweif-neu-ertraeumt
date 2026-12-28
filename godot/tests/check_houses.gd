extends Node
## Eigene Häuser (`assets/eigen/buildings/`): Bilder von allen vier Seiten (Spiellicht) und im Spiel neben den Originalen nach
## screens/house_*.png; prüft Größe (Grundfläche innerhalb des Feldes samt Dachüberstand) und die Umschaltung der
## Häuserschau. Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckHouses.tscn [-- --houses=buergerhaus_e --views=12,13 | --views=none]
##
## `--at=LOWANGEN:27:17:0,…` nimmt weitere Felder dazu (Karte, Feld, Blickrichtung; Bilder house_game_at0_*.png …), ein Name in
## Großbuchstaben bei `--houses=` zeigt das Original (NOBLE1).

const NEEDS_RENDERING := true
const HOUSES := ["buergerhaus_a", "buergerhaus_b", "buergerhaus_c", "buergerhaus_d", "buergerhaus_e", "buergerhaus_f", "tempel_a", "taverne_a", "herberge_a", "kraemer_a", "kraeuter_a", "waffen_a", "schmied_a", "heiler_a", "wache_a", "tor_a", "bordell_a", "patrizier_a", "magistrat_a", "burg_a", "burg_b", "muehle_a", "zwerg_a", "zwerg_b", "zwerg_c"]
## Mauern, Zäune, Felsen … (`tools/haeuser_gelaende.py`); die Berge sind Kulisse und dürfen über das Feld ragen
const SCENERY := ["steg_a", "steg_ecke", "steg_abzweig", "steg_offen", "erdhuegel_a", "ruinenmauer_a", "ruinenmauer_b", "ruinenmauer_c", "beet_a", "berg_a", "berg_b", "berg_ecke", "boje_a", "boje_b", "bruecke_a", "brunnen_a", "fels_a", "fels_b", "mist_a", "palisade_a", "palisade_b", "palisade_c", "sperrmauer_a", "stadtmauer_a", "stadtmauer_b", "stadtmauer_c", "wassergitter_a", "wegweiser_a", "zaun_a", "zelt_a", "zelt_b", "zeltgeruest_a"]
## Einzelstücke (`tools/haeuser_abseits.py`)
const REMOTE := ["torgitter_a", "portal_a", "portalwand_l", "portalwand_r", "turm_a", "inselufer_a", "inselufer_ecke", "waldhaus_a", "hexenhaus_a", "truhe_a", "skelett_a", "ausgang_a", "ausgang_steg"]
const PLANTS := ["sumpfbaum_a", "sumpfbaum_b", "sumpfbaum_c", "wurzelstock_a", "wurzelstock_b", "hecke_a", "hecke_b", "hecke_c", "baum_linde", "baum_eiche", "baum_birke", "baum_fichte", "baum_apfel", "herbst_ahorn", "herbst_eiche", "herbst_birke", "herbst_buche", "herbst_kastanie", "busch_hasel", "busch_rose", "busch_holunder", "busch_ginster", "busch_farn"]
const SHOT := Vector2i(640, 480)
## Seite und Blickwinkel (Grad um die Hochachse; 0 = von vorn auf die Tür)
const SIDES := {"front": 28.0, "left": 118.0, "back": 208.0, "right": 298.0}
## Bilder im Spiel: Karte, Feld und Blickrichtung
const VIEWS: Array[Array] = [["KVIRASIM", Vector2i(11, 10), 2], ["KVIRASIM", Vector2i(16, 13), 2], ["KVIRASIM", Vector2i(12, 14), 3],
	["LOWANGEN", Vector2i(28, 20), 2], ["LOWANGEN", Vector2i(28, 18), 2], ["LOWANGEN", Vector2i(27, 20), 3], ["LOWANGEN", Vector2i(15, 21), 0], ["LOWANGEN", Vector2i(8, 26), 0],
	["GASHOK", Vector2i(17, 24), 1], ["GASHOK", Vector2i(15, 24), 1], ["GASHOK", Vector2i(14, 23), 1], ["GASHOK", Vector2i(17, 6), 0],
	["LOWANGEN", Vector2i(31, 27), 1], ["LOWANGEN", Vector2i(29, 30), 1], ["LOWANGEN", Vector2i(29, 27), 1], ["LOWANGEN", Vector2i(28, 19), 3],
	["KVIRASIM", Vector2i(7, 10), 0], ["KVIRASIM", Vector2i(7, 11), 0], ["KVIRASIM", Vector2i(8, 13), 3], ["KVIRASIM", Vector2i(14, 15), 1],
	["KVIRASIM", Vector2i(15, 8), 1], ["KVIRASIM", Vector2i(13, 8), 1], ["TJOLMAR", Vector2i(13, 12), 2], ["LOWANGEN", Vector2i(5, 14), 3],
	["KVIRASIM", Vector2i(11, 9), 3], ["KVIRASIM", Vector2i(12, 9), 3], ["LOWANGEN", Vector2i(6, 12), 3], ["TIEFHUS", Vector2i(18, 31), 3],
	["KVIRASIM", Vector2i(14, 15), 2], ["GASHOK", Vector2i(14, 12), 0], ["LOWANGEN", Vector2i(23, 7), 2], ["TJOLMAR", Vector2i(9, 12), 1],
	["KVIRASIM", Vector2i(12, 12), 2], ["KVIRASIM", Vector2i(12, 10), 2], ["GASHOK", Vector2i(9, 11), 0], ["LOWANGEN", Vector2i(11, 20), 0],
	["KVIRASIM", Vector2i(5, 14), 0], ["GASHOK", Vector2i(16, 29), 1], ["LOWANGEN", Vector2i(24, 7), 3], ["TIEFHUS", Vector2i(19, 35), 3],
	["LOWANGEN", Vector2i(5, 25), 0], ["LOWANGEN", Vector2i(5, 27), 0], ["LOWANGEN", Vector2i(12, 27), 3], ["TIEFHUS", Vector2i(16, 27), 3],
	["TJOLMAR", Vector2i(16, 16), 2], ["TJOLMAR", Vector2i(16, 14), 2], ["LOWANGEN", Vector2i(15, 20), 1], ["LOWANGEN", Vector2i(27, 35), 2],
	["LOWANGEN", Vector2i(5, 17), 3], ["LOWANGEN", Vector2i(7, 17), 3], ["LOWANGEN", Vector2i(25, 8), 0], ["TIEFHUS", Vector2i(29, 18), 1]]

var _errors := 0
## Erste Nummer der Bilder zu `--at=` (`--first=`), für mehrere Läufe gleichzeitig
var _first := 0


func _ready() -> void:
	var houses := PackedStringArray(HOUSES + SCENERY + REMOTE + PLANTS)
	var views := VIEWS.duplicate()
	var extra: Array[Array] = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--houses="):
			houses = argument.trim_prefix("--houses=").split(",")
		elif argument.begins_with("--views="):
			views = Array(argument.trim_prefix("--views=").split(",")).filter(func(text: String) -> bool: return text.is_valid_int()).map(func(text: String) -> Array: return VIEWS[int(text)])
		elif argument.begins_with("--first="):
			_first = int(argument.trim_prefix("--first="))
		elif argument.begins_with("--at="):
			for text in argument.trim_prefix("--at=").split(","):
				var parts := text.split(":")
				extra.append([parts[0], Vector2i(int(parts[1]), int(parts[2])), int(parts[3])])
	for house in houses:
		await _studio(house)
	if not views.is_empty() or not extra.is_empty():
		await _game(views + extra)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _studio(house: String) -> void:
	var original := house == house.to_upper()
	var mesh: Mesh = load(("res://assets/nlt/modelle/%s.obj" if original else "res://assets/eigen/nature/%s.obj" if house in PLANTS else "res://assets/eigen/buildings/%s.obj") % house)
	var box := mesh.get_aabb()
	print("%s: %s" % [house, box])
	_expect(original or house.begins_with("berg_") or house.begins_with("portal") or ((box.position.y >= -60.01 or house in PLANTS or house in ["truhe_a", "skelett_a"]) and maxf(absf(box.position.x), absf(box.position.z)) < 104.0 and maxf(box.end.x, box.end.z) < 104.0), house + ": Größe")
	var view := SubViewport.new()
	view.size = SHOT
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.36, 0.5, 0.74)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.75
	view.add_child(environment)
	var light := DirectionalLight3D.new()
	light.light_energy = 0.45
	view.add_child(light)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale = Vector3.ONE / 86.0
	HouseViewer.use_materials(node, not original)
	view.add_child(node)
	var floor_node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14, 14)
	floor_node.mesh = plane
	floor_node.position.y = -60.2 / 86.0
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.33, 0.27, 0.2)
	floor_node.material_override = ground
	view.add_child(floor_node)
	var camera := Camera3D.new()
	camera.fov = 45.0
	view.add_child(camera)
	var sheet := Image.create(SHOT.x * 2, SHOT.y * 2, false, Image.FORMAT_RGBA8)
	var i := 0
	for side: String in SIDES:
		var angle := deg_to_rad(SIDES[side])
		var middle := (box.end.y - 60.0) / 172.0   # höhere Häuser aus größerem Abstand
		var away := 2.0 + box.size.y / 108.0
		var from := Vector3(sin(angle) * away, middle + 0.65, -cos(angle) * away)
		camera.look_at_from_position(from, Vector3(0, middle - 0.1, 0))
		light.look_at_from_position(from.rotated(Vector3.UP, 0.7) + Vector3(0, 2.4, 0), Vector3.ZERO)
		await _frames(4)
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.save_png("res://../screens/house_%s_%s.png" % [house, side])
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, SHOT), Vector2i(i % 2, int(i >= 2)) * SHOT)
		i += 1
	sheet.save_png("res://../screens/house_%s.png" % house)
	view.queue_free()


func _game(views: Array) -> void:
	var viewer: HouseViewer = load("res://tools/HouseViewer.tscn").instantiate()
	add_child(viewer)
	await _frames(25)
	var houses := 0
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		houses += int(node.has_meta(&"original_house"))
	_expect(houses > 30, "Häuser in Kvirasim gefunden: %d" % houses)
	for view: Array in views:
		var number := VIEWS.find(view)
		var label := str(number) if number >= 0 else "at%d" % (_first + views.slice(0, views.find(view)).filter(func(other: Array) -> bool: return other not in VIEWS).size())
		SceneRouter.change_mode(&"exploration", {"map": view[0], "field": view[1], "facing": view[2]})
		await _frames(8)
		for which: int in [HouseViewer.Show.ALL, HouseViewer.Show.ORIGINAL]:
			viewer.show_only(which)
			await _frames(3)
			get_viewport().get_texture().get_image().save_png("res://../screens/house_game_%s_%s.png" % [label, "new" if which == 0 else "original"])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, text: String) -> void:
	print(("ok      " if ok else "FEHLER  ") + text)
	_errors += int(not ok)
