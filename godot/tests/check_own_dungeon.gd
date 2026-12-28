extends Node
## Eigene Wände, Böden und Decken der Dungeons (`OwnDungeon`, `tools/HouseViewer.tscn`): alle 14 Karten laden, Umschalten zwischen
## eigenen und originalen Flächen, Reliefs ohne Lücken an den Feldgrenzen, bewegte Geheimtüren, Tafeln der Einrichtung. Listet Materialien ohne eigene
## Fassung (`-- --list`). Karten wählen mit `-- --maps=BINGE2,FINAL1`.

const MAPS := ["BINGE2", "BINGE3", "BINGE4", "BINGE5", "BINGE6A", "BINGE6B", "BINGE7", "BLUT1", "BLUT2", "BLUT3", "PHEXTEMP", "FINAL1", "FINAL2", "FINAL3"]

## Bleibt das Original: Glut der Kohlenbecken (bewegt, `TextureAnimation`)
const OPEN: PackedStringArray = ["ph_coal3"]

var _errors := 0
var _open := {}                    ## Material ohne eigene Fassung -> Karten


func _ready() -> void:
	var maps := PackedStringArray(MAPS)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--maps="):
			maps = argument.trim_prefix("--maps=").split(",")
	_check_files()
	for leaf: String in ["f3t02", "f3t04", "k2door", "k3door", "z1door", "f2t01", "f1t02", "ph_door1"]:
		var material := StandardMaterial3D.new()
		material.resource_name = leaf + "_raw"
		_expect(OwnDungeon.shell_of(material).is_empty(), "Türblatt %s ist keine Mauer" % leaf)
	var viewer: HouseViewer = load("res://tools/HouseViewer.tscn").instantiate()
	viewer.show_houses = HouseViewer.Show.ALL
	add_child(viewer)
	await _frames(20)
	for map in maps:
		await _check_map(viewer, map)
	if "--list" in OS.get_cmdline_user_args():
		for material: String in _open:
			print("offen   %s: %s" % [material, ", ".join(_open[material].keys())])
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_files() -> void:
	for shell in OwnDungeon.WALLS + OwnDungeon.GROUNDS:
		_expect(ResourceLoader.exists(OwnDungeon.DIR + shell + ".png"), "Textur %s" % shell, true)
	for shell in OwnDungeon.WALLS:
		var parts := (load(OwnDungeon.DIR + shell + ".obj") as Mesh)
		_expect(parts.get_surface_count() == OwnDungeon.WALL_FIELDS, "%s: vier Felder" % shell, true)
		var box := parts.get_aabb()
		_expect(box.position.x >= -86.05 and box.end.x <= 86.05 and box.position.y >= -60.05 and box.end.y <= (80.05 if shell in OwnDungeon.TALL else 60.05) and box.end.z <= -85.9
			and box.position.z >= -97.0, "%s: Relief bleibt auf seiner Wand %s" % [shell, box], true)
	for name: String in OwnDungeon.OVERLAYS:
		_expect(ResourceLoader.exists(OwnDungeon.PANEL_DIR + name + ".png"), "Tafel %s" % name, true)
	_check_panels("K2DOOR", "k2door", 1.5)
	_check_panels("K2SKELET", "k2skelet", 0.0)
	_check_panels("F3SIGN", "f3tafel*", 0.0)
	_check_panels("PH_BORON", "ph_boron*", 0.0)
	print("ok      %d Texturen, %d Reliefs" % [OwnDungeon.WALLS.size() + OwnDungeon.GROUNDS.size(), OwnDungeon.WALLS.size()])


## Hat das Modell eine Tafel dieses Namens (`*`: Schrift des Originals), deren Relief mindestens `depth` vorsteht?
func _check_panels(model: String, panel: String, depth: float) -> void:
	var mesh: Mesh = load("res://assets/nlt/modelle/%s.obj" % model)
	var found := OwnDungeon._panels_of(mesh).filter(func(entry: Array) -> bool: return entry[0] == panel)
	var size: Vector3 = (found[0][2] as Mesh).get_aabb().size if not found.is_empty() else Vector3.ZERO
	_expect(not found.is_empty() and minf(size.x, size.z) >= depth, "%s: Tafel %s %s" % [model, panel, size])


func _check_map(viewer: HouseViewer, map: String) -> void:
	SceneRouter.change_mode(&"exploration", {"map": map})
	await _frames(6)
	var tiles := 0
	var faces := 0
	var moving: MeshInstance3D = null
	var loader: MapLoader = null
	for tile: MeshInstance3D in find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool: return node.has_meta(&"original_house")):
		loader = tile.get_parent() as MapLoader
		tiles += 1
		faces += OwnDungeon.faces_of(tile.mesh).size()
		if tile.has_node(^"Animation") and ModelAnimation.is_triggered(viewer._model_of(tile)) and OwnDungeon.has_shells(tile.mesh):
			moving = tile
		for i in tile.mesh.get_surface_count():
			var material := tile.mesh.surface_get_material(i) as BaseMaterial3D
			if material != null and material.albedo_texture != null and not OwnDungeon.is_replaced(material) and not viewer.houses.has(viewer._model_of(tile)):
				var name := String(material.resource_name).trim_suffix("_raw")
				_open.get_or_add(name, {})[map] = true
	_expect(loader != null and loader.map.to_upper() == map and faces > 200, "%s: %d Kacheln, %d eigene Flächen" % [map, tiles, faces])
	_expect(_open.keys().all(func(name: String) -> bool: return name in OwnDungeon.KEPT or name in OPEN), "%s: alle Flächen haben eine eigene Fassung %s" % [map, _open.keys()])
	if moving != null:
		var shell := moving.get_node(^"OwnHouse/Shell") as Node3D
		var before := _bounds(shell)
		var animation := moving.get_node(^"Animation") as ModelAnimation
		animation.play(ModelAnimation.ANIMATION)
		animation.seek(animation.current_animation_length * 0.9, true)
		animation.pause()
		await _frames(2)
		_expect(moving.get_meta(&"own_mesh") == moving.mesh and (moving.mesh == null or _bounds(shell).size != Vector3.ZERO), "%s: %s bewegt sich mit (%s -> %s)" % [map, moving.name, before.size, _bounds(shell).size])
	viewer.show_only(HouseViewer.Show.ORIGINAL)
	await _frames(1)
	_expect(_shown_shells() == 0, "%s: Umschalten auf das Original" % map)
	viewer.show_only(HouseViewer.Show.ALL)


func _shown_shells() -> int:
	return find_children("Shell", "Node3D", true, false).filter(func(node: Node3D) -> bool: return node.is_visible_in_tree()).size()


func _bounds(shell: Node3D) -> AABB:
	var box := AABB()
	for part: MeshInstance3D in shell.get_children():
		box = box.merge(part.transform * part.get_aabb()) if box.size != Vector3.ZERO else part.transform * part.get_aabb()
	return box


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, text: String, quiet := false) -> void:
	if not ok or not quiet:
		print(("ok      " if ok else "FEHLER  ") + text)
	_errors += int(not ok)
