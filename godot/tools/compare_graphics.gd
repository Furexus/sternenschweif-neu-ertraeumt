extends Node
## Bilder für das Vergleichsbild aller Grafiken (`tools/grafikvergleich.py` startet diese Szene): sucht auf jeder Karte zu jedem
## gewünschten Modell den Standort, von dem aus am meisten davon zu sehen ist, und speichert dort Original und eigene Fassung nach
## screens/vergleich/<MODELL>_original.png und _neu.png.
##
##     Godot --path godot res://tools/CompareGraphics.tscn -- --plan=BINGE2:K2DOOR+K2CHEST,BLUT1:Z1DOOR

const FOLDER := "res://../screens/vergleich/"
## Ausschnitt der 3D-Ansicht im Spielbild
const VIEW := Rect2i(34, 14, 412, 206)
const INSTANCES := 7
## Dicht davor steht man im Original mitten im Bild
const FAR: PackedStringArray = ["N_TREE"]
## Was von keinem Feld aus gut zu sehen ist: Kamera und Blickpunkt in Einheiten der Kachel
const CLOSE := {
	"F1BUSH": [Vector3(-150, 40, -150), Vector3(0, 10, 0)], "F1ICE01": [Vector3(150, 40, -150), Vector3(0, 25, 0)],
	"F1TREE": [Vector3(-150, 40, -150), Vector3(0, 25, 0)], "K2SKELET": [Vector3(0, 10, -50), Vector3(60, -30, 70)],
	"K4SKELET": [Vector3(0, 10, -50), Vector3(60, -30, 70)], "K4LATRIN": [Vector3(0, 30, 70), Vector3(0, -59, -45)],
}
const STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var _viewer: HouseViewer
var _player: Player


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	_viewer = load("res://tools/HouseViewer.tscn").instantiate()
	add_child(_viewer)
	await _frames(20)
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--plan="):
			continue
		for part in argument.trim_prefix("--plan=").split(","):
			await _photograph(part.get_slice(":", 0), part.get_slice(":", 1).split("+"))
	get_tree().quit()


func _photograph(map: String, models: PackedStringArray) -> void:
	LocationSky.overrides = {"clouds": 0.25, "darkness": 0.0, "rain": 0.0, "storm": false, "snow": false}      # NO_TRANSLATE
	World.clock.time_seconds = 13 * 3600
	SceneRouter.change_mode(&"exploration", {"map": map})
	await _frames(8)
	_player = find_children("*", "Player", true, false)[0]
	var tiles := {}
	var loader: MapLoader = null
	for tile: MeshInstance3D in find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool: return node.has_meta(&"original_house")):
		loader = tile.get_parent() as MapLoader
		tiles.get_or_add(_viewer._model_of(tile), []).append(tile)
	_viewer.show_only(HouseViewer.Show.ALL)
	for model in models:
		if not tiles.has(model):
			print("fehlt   %s auf %s" % [model, map])
			continue
		if CLOSE.has(model):
			var camera := _player.get_node(^"Camera3D") as Camera3D
			var tile: MeshInstance3D = tiles[model][0]
			_stand(tile.get_meta(&"field"), 0)
			var kept := camera.transform
			camera.global_position = tile.to_global(CLOSE[model][0])
			camera.look_at(tile.to_global(CLOSE[model][1]))
			await _both(model)
			camera.transform = kept
			continue
		var best := []
		var all: Array = tiles[model]
		var inside := {}                                    # Felder voller Mauer: dort steht die Kamera nie
		for other: Array in tiles.values():
			for block: MeshInstance3D in other:
				if OwnDungeon.is_solid(block.mesh):
					inside[block.get_meta(&"field")] = true
		for i in mini(INSTANCES, all.size()) * 2:
			if i >= mini(INSTANCES, all.size()) and not best.is_empty() and best[0] > 0.045:
				break                                       # sonst zweiter Durchgang: auch von Feldern, die niemand betreten kann
			var anywhere := i >= mini(INSTANCES, all.size())
			var tile: MeshInstance3D = all[(i % mini(INSTANCES, all.size())) * all.size() / mini(INSTANCES, all.size())]
			var at: Vector2i = tile.get_meta(&"field")
			for facing in 4:
				for distance: int in [2, 3] if model in FAR else ([1, 2, 3, 4] if anywhere else [1, 2]):
					var from: Vector2i = at - STEPS[facing] * distance
					if not anywhere and (not _free(loader, from) or (distance == 2 and not _free(loader, at - STEPS[facing]))):
						continue
					if anywhere and (inside.has(from) or (distance > 1 and inside.has(at - STEPS[facing]))):
						continue
					var score := await _score(tile, from, facing)
					if anywhere:
						score *= 0.5
					var front := tile.basis * Vector3(0, 0, -1)          # Häuser von der Türseite
					if not _viewer._in_dungeon(tile) and front.normalized().dot(Vector3(-STEPS[facing].x, 0, -STEPS[facing].y)) > 0.9:
						score *= 1.6
					if best.is_empty() or score > best[0]:
						best = [score, from, facing]
		if best.is_empty():
			print("kein Standort %s auf %s" % [model, map])
			continue
		_stand(best[1], best[2])
		await _both(model)
		print("%s %s %v %d %.3f" % [model, map, best[1], best[2], best[0]])


func _both(model: String) -> void:
	for which: int in [HouseViewer.Show.ORIGINAL, HouseViewer.Show.ALL]:
		_viewer.show_only(which)
		await _frames(3)
		_shot().save_png(FOLDER + "%s_%s.png" % [model, "neu" if which == HouseViewer.Show.ALL else "original"])


## Anteil des Bilds, den die Kachel einnimmt; riesige und stockdunkle Ansichten zählen weniger
func _score(tile: MeshInstance3D, from: Vector2i, facing: int) -> float:
	_stand(from, facing)
	# Teile mit einem Motiv (Tafeln) zählen vor der Mauer, in der sie sitzen
	var motifs: Array = tile.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool: return node.has_meta(&"panel"))
	if motifs.is_empty():
		motifs = [tile]
	await _frames(1)
	var with := _small()
	for node: Node3D in motifs:
		node.visible = false
	await _frames(1)
	var without := _small()
	for node: Node3D in motifs:
		node.visible = true
	await _frames(1)
	var again := _small()          # was sich von selbst ändert (Fackelschein, Wasser), zählt nicht
	var share := 0.0
	var light := 0.0
	for y in with.get_height():
		for x in with.get_width():
			var a := with.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			var c := again.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06 and absf(a.r - c.r) + absf(a.g - c.g) + absf(a.b - c.b) < 0.02:
				share += 1.0 - 0.6 * absf(x / float(with.get_width()) - 0.5) * 2.0
				light += a.get_luminance()
	if share < 1.0:
		return 0.0
	light /= share
	share /= with.get_width() * with.get_height()
	return minf(share, 0.42) * minf(1.0, 0.25 + light * 5.0) - maxf(0.0, share - 0.62) * 0.4


func _stand(field: Vector2i, facing: int) -> void:
	_player.field = field
	_player.facing = facing
	_player._set_transform_now()


func _free(loader: MapLoader, field: Vector2i) -> bool:
	return loader.walkable(field.x, field.y)


func _shot() -> Image:
	return get_viewport().get_texture().get_image().get_region(VIEW)


func _small() -> Image:
	var image := _shot()
	image.resize(103, 52, Image.INTERPOLATE_NEAREST)
	return image


func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw
