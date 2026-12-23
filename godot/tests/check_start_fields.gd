extends Node
## Startplätze der Karten (`start_field` der Ortsszenen, wie im Original): Jede Karte öffnet ohne vorgegebenes
## Feld auf ihrem Startplatz mit Blick, und das Feld ist begehbar. Bild von Tjolmar nach
## screens/start_tjolmar.png (Boden und Bäume ohne Spalt, TREE2). Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckStartFields.tscn -- --mute

const NEEDS_RENDERING := true

var _errors := 0


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	var count := 0
	for map_name in MapLoader.map_names():
		var info := MapLoader.info(map_name)
		if not ResourceLoader.exists(MapLoader.layout_path(map_name)) or info.start_field.x < 0:
			continue
		count += 1
		var mode: Node = SceneRouter.change_mode(&"exploration", {"map": map_name})
		await _frames(5)
		var player: Player = mode.get_node("Screen/View3D/Player")
		var map: MapLoader = mode.get_node("Screen/View3D/Map")
		var start: Vector2i = info.start_field
		_expect(player.field == start and player.facing == info.start_facing and map.walkable(start.x, start.y),
			"%s: Start %s Blick %d, begehbar (%s)" % [map_name, player.field, player.facing, map._cells.get(start, {})])
		# Ortsname auf der grauen Leiste über den Portraits: Städte mit Namen, Dungeons ohne (PT26)
		var place := main.find_child("PlaceName", true, false) as Label
		var town := Diary.town_name(map_name) if Diary.TOWN_TEXTS.has(map_name) else ""
		_expect(place != null and place.text == town, "%s: Ortsname „%s“" % [map_name, place.text if place != null else "?"])
		if map_name == "TJOLMAR":
			await _frames(20)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/start_tjolmar.png"))
	_expect(count == 21, "21 Originalkarten mit Startplatz (%d)" % count)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
