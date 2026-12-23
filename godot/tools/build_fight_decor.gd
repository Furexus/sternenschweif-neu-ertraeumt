extends Node
## Baut das TileSet der eigenen Kampfdekoration (`combat/decor/fight_decor.tres`, im Repo) aus
## `assets/eigen/fight/decor/decor.png` und `decor.json`. Nur nach Änderungen an den Grafiken nötig:
##   python tools/dekoration_grafik.py
##   Godot_console --headless --path godot --import
##   Godot_console --headless --path godot res://tools/BuildFightDecor.tscn
##   Godot_console --headless --path godot res://tools/BuildFightAssets.tscn   # Kampfszenen neu
## Mehrteilige Dekorationen (Wagen, Zelte) liegen zusätzlich als Muster in der TileMap-Palette (Reiter „Muster“).

const ATLAS := "res://assets/eigen/fight/decor/decor.png"


func _ready() -> void:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FightDecor.DATA))
	var unit := int(json.unit)
	var tile_set := TileSet.new()
	tile_set.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tile_set.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_RIGHT
	tile_set.tile_size = Vector2i(20, 10)
	var layers := {"decor": TYPE_STRING, "title": TYPE_STRING, "part": TYPE_INT, "see_through": TYPE_BOOL,
		"footprint": TYPE_PACKED_VECTOR2_ARRAY}
	for key: String in layers:
		var index := tile_set.get_custom_data_layers_count()
		tile_set.add_custom_data_layer()
		tile_set.set_custom_data_layer_name(index, key)
		tile_set.set_custom_data_layer_type(index, layers[key])
	var source := TileSetAtlasSource.new()
	source.texture = load(ATLAS)
	source.texture_region_size = Vector2i(unit, unit)
	tile_set.add_source(source, 0)
	for decor_name: String in json.decor:
		var entry: Dictionary = json.decor[decor_name]
		for i in entry.parts.size():
			var part: Dictionary = entry.parts[i]
			var coords := Vector2i(part.atlas[0], part.atlas[1])
			var size := Vector2i(part.size[0], part.size[1])
			source.create_tile(coords, size)
			if int(part.frames) > 1:
				source.set_tile_animation_columns(coords, 0)
				source.set_tile_animation_frames_count(coords, int(part.frames))
				source.set_tile_animation_speed(coords, 7.0)
				source.set_tile_animation_mode(coords, TileSetAtlasSource.TILE_ANIMATION_MODE_RANDOM_START_TIMES)
			var tile := source.get_tile_data(coords, 0)
			tile.texture_origin = -size * unit / 2 - Vector2i(part.top_left[0], part.top_left[1])
			if entry["class"] == "wall":
				tile.y_sort_origin = 1   # vor der Mauer desselben Felds, hinter allem davor
			var footprint := PackedVector2Array()
			if part.cell[0] == 0 and part.cell[1] == 0:
				for cell: Array in entry.cells:
					footprint.append(Vector2(cell[0], cell[1]))
			var values := {"decor": decor_name, "title": entry.title, "part": i, "see_through": entry.low, "footprint": footprint}
			for key: String in values:
				tile.set_custom_data(key, values[key])
		if entry.parts.size() > 1:
			var pattern := TileMapPattern.new()
			var low := Vector2i.ZERO
			for part: Dictionary in entry.parts:
				low = low.min(Vector2i(part.cell[1], part.cell[0]))
			for part: Dictionary in entry.parts:
				pattern.set_cell(Vector2i(part.cell[1], part.cell[0]) - low, 0, Vector2i(part.atlas[0], part.atlas[1]))
			tile_set.add_pattern(pattern)
	var err := ResourceSaver.save(tile_set, FightDecor.TILESET)
	print("%d Dekorationen, %d Kacheln: %s" % [json.decor.size(), source.get_tiles_count(), error_string(err)])
	get_tree().quit(int(err != OK))
