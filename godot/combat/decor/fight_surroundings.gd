class_name FightSurroundings
extends Node2D
## Umgebung des Kampffelds (Schalter A130, experimentell): Boden und Dekoration laufen über das Brett hinaus weiter und füllen
## den ganzen Bereich des Kampfbilds. Reine Anzeige – begehbar bleiben nur die Felder des Bretts, nichts davon kennt der
## Kampf. Alles entsteht beim Start aus dem Hintergrundbild und der vorhandenen Dekoration, auch wo das Bild des
## Originals rechts und unten abgeschnitten ist. Verteilt wird nur einmal je Kampf: Feste Kämpfe sehen immer gleich
## aus, Zufallskämpfe jedes Mal anders. Das Ergebnis (`record`) steht im Spielstand (`FightSave`) und wird nach dem Laden
## genau so wieder aufgebaut.
##
## Der Boden liegt in diesem Knoten hinter dem Brett, Mauern, Häuser, Dekoration und Rand (`LAYERS`) unter `Board`, alles vor den
## Figuren gezeichnet, also immer hinter ihnen. Mauern des Bretts laufen weiter; in Städten stehen ringsum Häuser
## (`FightHouse`). Ein Kampf im Haus (`_house`) bekommt nur dieses eine Haus: Seine Wände schließen sich zum Viereck, ringsum
## liegen Straßen und die Stadt. Unter Tage und in Burgen schließen Nachbarräume an.

const NAME := "Surroundings"
## Meta der Kampfszene mit der fertigen Umgebung: {seed, area [x, y, b, h], board [[x, y], …], ground [[x, y, Kind], …], house
## [x, y, b, h], flat [[x, y], …] (Felder außerhalb des Bretts, die eben bleiben; nur mit Gelände), pieces [[Name oder FIGHTOBJ-Nummer, x, y], …], houses [[x, y, Breite, Tiefe, Zufallszahl], …]}
const RECORD := &"surroundings"
## So viel wird mindestens verteilt (das übliche Kampfbild)
const USUAL_AREA := Rect2(-165, -115, 650, 320)
const TILE_SHADER := preload("res://combat/decor/surrounding_tiles.gdshader")
const SHADER := preload("res://combat/decor/fight_surroundings.gdshader")
const LUT_PATH := "res://assets/nlt/ui/palettes/ALL_lut.png"
const LINE_COLOR := Color(0.85, 0.08, 0.05)
const DIM := 0.5
## Hintergründe mit Fugen, die auch außerhalb weiterlaufen
const JOINTS: Array[String] = ["dungback", "shipback"]
## Chance je freiem Feld (Prozent) und Klasse; Bäume richten sich nach dem Thema. In der Landschaft gilt sie nur in Gruppen
## (`_density`), dazwischen bleibt es offen: wenige große Formen statt vieler kleiner (Rückmeldung eines Testers, 26.12.2026). Alles mal
## `fullness`: Meist ist ringsum flacher, leerer Boden wie auf dem Brett, nur ab und zu steht viel (Nutzervorgabe 26.12.2026)
const CHANCES := {"tree": 3.0, "large": 1.4, "pair": 0.8, "rock": 0.8, "shrub": 3.6, "thicket": 1.0, "flat": 2.0, "extra": 1.6}
## Große Motive in der Landschaft: [mindestens so viele Felder, höchstens so viele Stücke], das Größte zuerst
const GIANTS := [[25, 3], [9, 5], [4, 2]]
const GIANTS_INDOORS := [[4, 5]]
const GIANTS_TOWN := [[4, 3]]
## Baum des Originals (FIGHTOBJ) und Zahl der Bäume auf dem Brett, ab der ringsum dichter Wald steht
const TREE := 86
const TREES_FOR_WOOD := 7.0
## Abstand zwischen zwei großen Motiven und Versuche je Stück
const GIANT_GAP := 3
const GIANT_TRIES := 40
## So dicht steht Kleines zwischen den Gruppen (Anteil der Chance)
const OPEN_DENSITY := 0.05
const TREES := {"forest": 9.0, "river_meadow": 3.5, "mountain": 3.0, "swamp": 3.5, "steppe": 0.8}
const INDOOR_EXTRA := 5.0
## In der Landschaft stehen Wagen, Wegweiser und dergleichen nur vereinzelt
const NATURE_EXTRA := 0.3
## So oft höchstens dasselbe Stück der Klasse „extra“
const MAX_SAME := 2
const LAYERS: Array[String] = ["SurroundingGrid", "SurroundingBase", "SurroundingFlat", "SurroundingDecor", "SurroundingObjects", "Houses", "Border"]
## Nachbarräume: Abstand der ersten Wand zum Brett und Größe
const ROOM_GAP := 4
const ROOM_SIZE := 9
## Länge weiterlaufender Mauern im Freien
const WALL_LENGTH := Vector2i(5, 10)
const HOUSES := 9
## Breite der Straßen um das Haus, in dem gekämpft wird
const STREET := 3
## Felder Deck rings um das Brett auf dem Schiff, dahinter Wasser (nur ohne eigene Dekorationen)
const DECK := 2
## Das ganze Schiff (`_build_ship`), 36 Felder breit: Reling hinten und Bordwand vorn (x), Ecke, an der der Bug beginnt, und Bugspitze (y),
## Wand der Kajüte (y), dahinter `UPPER` Bildpunkte höher das Achterdeck
const SHIP_BACK := -11
const SHIP_FRONT := 24
const SHIP_BOW := Vector2i(-1, -15)
const SHIP_CABIN := 27
const UPPER := 36
## Feste Stücke auf dem Deck: [Name, Feld]. Der Großmast steht in der Mitte des Schiffs gleich hinter dem Brett: So verdecken er und sein
## Segel nie eine Figur (Nutzervorgabe 26.12.2026)
const SHIP_DECK := [["ship_mast", Vector2i(7, 24)], ["ship_hatch", Vector2i(2, -6)], ["ship_boat", Vector2i(-4, 6)], ["ship_capstan", Vector2i(-5, -4)],
	["ship_rotze", Vector2i(-9, 17)], ["ship_rotze", Vector2i(-9, 1)], ["ship_stairs", Vector2i(-6, 23)]]
## Stücke auf dem Achterdeck
const SHIP_UPPER := [["ship_wheel", Vector2i(-4, 31)]]

## Gebäude am Rand des Marktplatzes (Kämpfe 157 und 158), deren Mauern der Bildrand des Originals abschneidet: Umriss samt Mauern und feste
## Einrichtung. Sie werden geschlossen; Zufälliges steht nur draußen (Nutzervorgabe 26.12.2026)
const MARKET := [
	[Rect2i(-6, 2, 11, 8), [["fireplace", Vector2i(-5, 5)], ["bookcase_q", Vector2i(-2, 8)], ["wardrobe_q", Vector2i(2, 8)], ["table_q", Vector2i(-1, 6)],
		["bench_q", Vector2i(-1, 7)], ["bed", Vector2i(-5, 3)], ["desk", Vector2i(2, 5)]]],
	[Rect2i(-6, 16, 10, 6), [["rack_wine_q", Vector2i(-3, 20)], ["wardrobe_q", Vector2i(1, 20)], ["bed", Vector2i(-5, 18)], ["table_q", Vector2i(-1, 18)],
		["stool_fallen", Vector2i(1, 18)]]],
]
const BUILDINGS := {157: MARKET, 158: MARKET}

## Bereich in Bildkoordinaten (das Bild des Originals ist 320 × 200 ab 0, 0)
var _area := Rect2()
var _rng := RandomNumberGenerator.new()
## Art der Mauern des Originals, die gerade gesetzt werden
var _kind := "stone"
## Mauern des Bretts: Feld → [Wandstil oder "" (Original), Stück ohne Lage, „stone“ oder „thin“]
var _walls := {}
## Haus in der Stadt, in dem gekämpft wird, nach seinen Wänden; leer = keins
var _house := Rect2i()
var _record: Dictionary = {}
## Gelände in der Landschaft, sonst null
var _relief: FightRelief
var _at_sea := false
## Bäume des Bretts: Name der Dekoration, "" = Baum des Originals
var _board_trees: Array[String] = []


## Umgebung nach den Schaltern zeigen oder entfernen. `area`: der sichtbare Bereich in Koordinaten der Kampfszene
static func update(scene: FightScene, area: Rect2, themes: PackedStringArray) -> void:
	remove(scene)
	if Settings.rules.no_fight_extension or scene.special != FightScene.Special.NONE:
		return
	var background := scene.get_node("Background") as Sprite2D
	var node := FightSurroundings.new()
	node.name = NAME
	scene.add_child(node)
	scene.move_child(node, background.get_index() + 1)
	node._build(scene, area, themes, background.texture)


static func remove(scene: FightScene) -> void:
	for layer_name in [NAME] + LAYERS.map(func(layer: String) -> String: return "Board/" + layer):
		var node := scene.get_node_or_null(layer_name as String)
		if node != null:
			node.get_parent().remove_child(node)
			node.queue_free()
	(scene.get_node("%Grid") as CanvasItem).show()
	(scene.get_node("Board/FlatObjects") as CanvasItem).show()
	var ground := scene.get_node_or_null("%Ground") as FightGround
	if ground != null:
		ground.set_surroundings({}, Rect2(Vector2.ZERO, FightGround.SIZE), 1.0, {})


func _build(scene: FightScene, area: Rect2, themes: PackedStringArray, texture: Texture2D) -> void:
	_area = area
	var background := texture.resource_path.get_file().get_basename()
	_record = scene.get_meta(RECORD, {})
	var fresh := _record.is_empty() or not _rect(_record.area).encloses(Rect2i(area))
	var board := {}
	if fresh:
		var extent := Rect2i(area.merge(USUAL_AREA))
		_record = {"seed": _record.get("seed", _new_seed(scene)), "area": _numbers(extent), "pieces": [], "houses": []}
		_rng.seed = int(_record.seed)
		board = shown_board(scene)
		_find_walls(scene)
		if background == "cityback" and not _walls.is_empty() \
				and (_indoors(themes) or _walls.values().all(func(wall: Array) -> bool: return wall[2] == "thin")):
			_house = _bounds(_walls)
		_record["board"] = board.keys().map(func(field: Vector2i) -> Array: return [field.x, field.y])
		_record["house"] = _numbers(_house)
	else:
		for field: Array in _record.board:
			board[Vector2i(int(field[0]), int(field[1]))] = true
		_house = _rect(_record.house)
	var outside := outer_fields(_rect(_record.area), board)
	_copy_layers(scene, board)
	var border := Settings.rules.fight_border
	var dim := 1.0 if border == RuleOptions.FightBorder.LINE else DIM
	var kinds := {}
	if fresh:
		_at_sea = background == "shipback"
		kinds = _ground_kinds(scene, board, outside, _at_sea)
		if _at_sea and themes.has("ship") and not Settings.rules.no_new_decorations:
			_record["ship"] = true
		_record["ground"] = kinds.keys().map(func(field: Vector2i) -> Array: return [field.x, field.y, int(kinds[field])])
	else:
		for entry: Array in _record.ground:
			kinds[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])
	(scene.get_node("%Ground") as FightGround).set_surroundings(kinds, area, dim, board, bool(_record.get("ship", false)))
	_add_layers(scene, dim)
	if fresh:
		_decorate(scene, board, outside, kinds, themes, background == "landback")
		scene.set_meta(RECORD, _record)
	else:
		if _record.get("ship", false):
			_build_ship({})
		if _record.has("flat"):
			var flat := board.duplicate()
			for field: Array in _record.flat:
				flat[Vector2i(int(field[0]), int(field[1]))] = true
			_relief = FightRelief.new(int(_record.seed), themes, flat, _reach(_rect(_record.area)))
		for piece: Array in _record.pieces:
			var field := Vector2i(int(piece[1]), int(piece[2]))
			if piece[0] is String:
				if FightDecor.data().has(piece[0]):
					_put(piece[0], field)
			else:
				_put_object(int(piece[0]), field)
		for house: Array in _record.houses:
			_put_house(Vector2i(int(house[0]), int(house[1])), Vector2i(int(house[2]), int(house[3])), int(house[4]))
	_paint_floor(texture, board, outside, dim, background in JOINTS)
	if border != RuleOptions.FightBorder.DIMMED:
		_draw_border(scene, board)


## Feste Kämpfe immer gleich, Zufallskämpfe und Dungeonkämpfe bei jedem Kampf neu
static func _new_seed(scene: FightScene) -> int:
	return randi() if scene.shuffle_decor or scene.has_meta(&"plan") else scene.fight_id


static func _numbers(rect: Rect2i) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


static func _rect(numbers: Array) -> Rect2i:
	return Rect2i(int(numbers[0]), int(numbers[1]), int(numbers[2]), int(numbers[3]))


## Das Brett, wie es zu sehen ist: alles, was von den Figuren aus zusammenhängt, samt den Objekten und Mauern am Rand. Schwarze
## Sperrfelder und abgetrennte Teile rechts neben dem Bild des Originals gehören zur Umgebung.
static func shown_board(scene: FightScene) -> Dictionary:
	var all := {}
	for field in scene.board_fields():
		all[field] = true
	var flat := scene.get_node("Board/FlatObjects") as TileMapLayer
	for cell in flat.get_used_cells():
		if int(flat.get_cell_tile_data(cell).get_custom_data("fightobj")) in DynamicFight.INVISIBLE:
			all.erase(FightScene.to_field(cell))
	var objects := scene.object_fields()
	var out := {}
	var open: Array[Vector2i] = []
	for group: String in ["%Heroes", "%Enemies"]:
		for node in scene.get_node(group).get_children():
			var start := (node as FightFigure).cell
			if all.has(start) and not out.has(start):
				out[start] = true
				open.append(start)
	while not open.is_empty():
		var field: Vector2i = open.pop_back()
		for x in range(-1, 2):
			for y in range(-1, 2):
				var other := field + Vector2i(x, y)
				if out.has(other) or not all.has(other):
					continue
				if objects.has(other):
					out[other] = true   # Rand des Bretts, dahinter geht es nicht weiter
				elif x == 0 or y == 0:
					out[other] = true
					open.append(other)
	return out


## Raster und flache Objekte nur auf dem sichtbaren Brett: Kopien, die Ebenen des Kampfs bleiben unverändert (und verborgen)
static func _copy_layers(scene: FightScene, board: Dictionary) -> void:
	for entry: Array in [["SurroundingBase", scene.get_node("Board/FlatObjects")], ["SurroundingGrid", scene.get_node("%Grid")]]:
		var original: TileMapLayer = entry[1]
		var copy := TileMapLayer.new()
		copy.name = entry[0]
		copy.tile_set = original.tile_set
		for cell in original.get_used_cells():
			if board.has(FightScene.to_field(cell)):
				copy.set_cell(cell, original.get_cell_source_id(cell), original.get_cell_atlas_coords(cell))
		original.get_parent().add_child(copy)
		original.get_parent().move_child(copy, original.get_index() + 1)
		original.hide()


## Die gezeigten Felder des Bretts, solange es eine Umgebung hat (`shown_board`: ohne die Felder jenseits des alten Bildausschnitts)
static func board_of(scene: FightScene) -> Dictionary:
	var board := {}
	for field: Array in (scene.get_meta(RECORD, {}) as Dictionary).get("board", []):
		board[Vector2i(int(field[0]), int(field[1]))] = true
	return board


## Alle Felder im Bereich, die nicht zum Brett gehören
static func outer_fields(area: Rect2, board: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var shown := area.grow_individual(12, 8, 12, 8)
	var reach := _reach(area)
	for x in range(reach.position.x, reach.end.x):
		for y in range(reach.position.y, reach.end.y):
			var field := Vector2i(x, y)
			if not board.has(field) and shown.has_point(FightFigure.cell_to_board(field) + FightDecor.BOARD_OFFSET):
				out.append(field)
	return out


## Kleinstes Rechteck in Feldern, das den Bereich überdeckt
static func _reach(area: Rect2) -> Rect2i:
	var out := Rect2()
	var first := true
	for corner: Vector2 in [area.position, area.end, Vector2(area.position.x, area.end.y), Vector2(area.end.x, area.position.y)]:
		var d := corner - Vector2(10, 116)
		var field := Vector2(d.x / 20.0 + d.y / 10.0, d.x / 20.0 - d.y / 10.0)
		out = Rect2(field, Vector2.ZERO) if first else out.expand(field)
		first = false
	return Rect2i(out.grow(2.0))


# --- Boden --------------------------------------------------------------------------------------------------------------

## Der Boden wird einmal in ein eigenes Bild gezeichnet; das Gelände wäre für jedes Einzelbild zu aufwendig
var _picture: SubViewport


func _draw() -> void:
	if _picture != null:
		draw_texture(_picture.get_texture(), _area.position.floor())


static func _bounds(fields: Dictionary) -> Rect2i:
	var out := Rect2i(fields.keys()[0], Vector2i.ONE)
	for field: Vector2i in fields:
		out = out.expand(field).expand(field + Vector2i.ONE)
	return out


static func _indoors(themes: PackedStringArray) -> bool:
	return Array(themes).any(func(theme: String) -> bool: return theme in FightDecor.INDOORS + ["crypt", "mage"])


func _paint_floor(texture: Texture2D, board: Dictionary, outside: Array[Vector2i], dim: float, joints: bool) -> void:
	var reach := Rect2i(Vector2i.ZERO, FightScene.BOARD_SIZE)
	for field in outside:
		reach = reach.expand(field)
	reach = reach.grow(1)
	var rooms: Array = [_house] + (_record.get("buildings", []) as Array).map(func(numbers: Array) -> Rect2i: return _rect(numbers))
	var image := Image.create_empty(reach.size.x + 1, reach.size.y + 1, false, Image.FORMAT_RG8)
	for x in image.get_width():
		for y in image.get_height():
			var field := reach.position + Vector2i(x, y)
			image.set_pixel(x, y, Color(float(board.has(field)), float(joints or rooms.any(func(room: Rect2i) -> bool: return room.has_point(field))), 0))
	var shade := ShaderMaterial.new()
	shade.shader = SHADER
	shade.set_shader_parameter(&"background", texture)
	shade.set_shader_parameter(&"fields", ImageTexture.create_from_image(image))
	shade.set_shader_parameter(&"first", reach.position)
	shade.set_shader_parameter(&"dim", dim)
	if _relief != null:
		shade.set_shader_parameter(&"has_relief", true)
		shade.set_shader_parameter(&"relief", _relief.texture())
		shade.set_shader_parameter(&"ramps", _relief.ramps())
		shade.set_shader_parameter(&"relief_first", Vector2(_relief.first))
		shade.set_shader_parameter(&"highest", _relief.highest)
		if ResourceLoader.exists(LUT_PATH):
			shade.set_shader_parameter(&"has_lut", true)
			shade.set_shader_parameter(&"lut", load(LUT_PATH))
	if _record.get("ship", false):
		shade.set_shader_parameter(&"upper_from", float(SHIP_CABIN + 1))
		shade.set_shader_parameter(&"upper_height", float(UPPER))
	var from := _area.position.floor()
	_picture = SubViewport.new()
	_picture.name = "Picture"
	_picture.size = Vector2i((_area.end - from).ceil())
	_picture.disable_3d = true
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := Node2D.new()
	painter.position = -from
	painter.material = shade
	painter.draw.connect(func() -> void: painter.draw_rect(Rect2(from, _picture.size), Color.WHITE))
	_picture.add_child(painter)
	add_child(_picture)
	queue_redraw()


## Bäche, Wege und Sümpfe laufen vom Brettrand aus weiter; auf See liegt rings um das Deck Wasser
func _ground_kinds(scene: FightScene, board: Dictionary, outside: Array[Vector2i], at_sea: bool) -> Dictionary:
	var kinds := {}
	if at_sea:
		# das Deck als ganzes Viereck, auch wo das Bild des Originals es rechts und unten abschneidet
		var deck := _bounds(board)
		deck = deck.grow(DECK)
		if not Settings.rules.no_new_decorations:   # das ganze Schiff, längs bis aus dem Bild
			deck = Rect2i(SHIP_BACK, SHIP_BOW.y, SHIP_FRONT - SHIP_BACK + 1, 400)
		for field in outside:
			if not deck.has_point(field) or not Settings.rules.no_new_decorations and not _within_bow(field):
				kinds[field] = FightGround.Kind.WATER
		return kinds
	if _house.has_area():   # Straßen rings um das Haus (samt Hof) bis aus dem Bild
		var block := _house.merge(_bounds(board))
		var streets := block.grow(STREET)
		for field in outside:
			var beside := field.x >= streets.position.x and field.x < streets.end.x \
				and not (field.x >= block.position.x and field.x < block.end.x)
			var along := field.y >= streets.position.y and field.y < streets.end.y \
				and not (field.y >= block.position.y and field.y < block.end.y)
			if beside or along:
				kinds[field] = FightGround.Kind.COBBLES
	var free := {}
	for field in outside:
		free[field] = true
	var ground := scene.get_node("%Ground") as FightGround
	var starts := ground.kinds.keys()
	starts.sort()
	for start: Vector2i in starts:
		var kind: FightGround.Kind = ground.kinds[start]
		if kind == FightGround.Kind.HOLE:
			continue
		for step: Vector2i in FightFigure.STEPS:
			if board.has(start + step):
				continue
			var side := Vector2i(step.y, step.x)
			var at := start + step
			while free.has(at):
				kinds[at] = FightGround.Kind.WATER if kind == FightGround.Kind.FORD else kind
				if _rng.randf() < 0.22:   # leichte Windungen
					var turn := side if _rng.randf() < 0.5 else -side
					if free.has(at + turn):
						at += turn
						kinds[at] = kinds[at - turn]
				at += step
	return kinds


## Umriss des Rumpfs für den Wasserzeichner (`FightGround`)
static func hull() -> Vector4:
	return Vector4(SHIP_BACK - 0.5, SHIP_FRONT + 0.5, SHIP_BOW.x - 0.5, SHIP_BOW.y)


## Vorn läuft das Deck zum Bug spitz zu (Form wie `ship_bow` in tools/dekoration_schiff.py); nur Felder, die ganz auf dem Deck liegen
static func _within_bow(field: Vector2i) -> bool:
	if field.y >= SHIP_BOW.x:
		return true
	var along := clampf((field.y - SHIP_BOW.y + 0.5) / 13.5, 0.0, 1.0)
	return absf(field.x - (SHIP_BACK + SHIP_FRONT) / 2.0) <= 17.9 * pow(sin(along * PI / 2.0), 0.8) - 0.5


# --- Dekoration ---------------------------------------------------------------------------------------------------------

var _layers := {}
var _houses: Node2D
var _snow := false


## Leere Ebenen für Dekoration und Häuser vor den Figuren
func _add_layers(scene: FightScene, dim: float) -> void:
	_snow = (scene.get_node("%Ground") as FightGround).snow
	var shade := ShaderMaterial.new()
	shade.shader = TILE_SHADER
	shade.set_shader_parameter(&"dim", dim)
	var board_node: Node2D = scene.get_node("%Board")
	var at := board_node.get_node("Entities").get_index()
	for entry: Array in [["SurroundingFlat", "%FlatDecor"], ["SurroundingDecor", "%Decor"], ["SurroundingObjects", "%Objects"]]:
		var layer := TileMapLayer.new()
		layer.name = entry[0]
		layer.tile_set = (scene.get_node(entry[1]) as TileMapLayer).tile_set
		layer.y_sort_enabled = true
		layer.material = shade
		board_node.add_child(layer)
		board_node.move_child(layer, at)
		at += 1
		_layers[entry[0]] = layer
	_houses = Node2D.new()
	_houses.name = "Houses"
	_houses.modulate = Color(dim, dim, dim)
	board_node.add_child(_houses)
	board_node.move_child(_houses, at)


func _decorate(scene: FightScene, board: Dictionary, outside: Array[Vector2i], kinds: Dictionary, themes: PackedStringArray,
		landscape: bool) -> void:
	var used := {}   # belegt: Boden, Objekte des Kampfs, Gesetztes
	for field: Vector2i in kinds:
		used[field] = true
	for field: Vector2i in scene.object_fields():
		used[field] = true
	for entry: Dictionary in scene.decor_placements:
		if FightDecor.data().get(entry.name, {}).get("class", "") == "tree":
			_board_trees.append(entry.name)
	var objects := scene.get_node("%Objects") as TileMapLayer
	for cell in objects.get_used_cells():
		if int(objects.get_cell_tile_data(cell).get_custom_data("fightobj")) == TREE:
			_board_trees.append("")
	var indoors := not landscape and _indoors(themes) and not _house.has_area()
	var town := themes.has("town") or themes.has("market") or _house.has_area()
	var own := not Settings.rules.no_new_decorations
	_close_buildings(scene, board, used, own)
	_complete_objects(scene, board, used)
	var style := _continue_walls(board, used, indoors)
	if landscape and not town and Array(themes).any(func(theme: String) -> bool: return theme in FightDecor.NATURE):
		var flat := board.duplicate()
		var level: Array = []
		for field: Vector2i in used:
			if not board.has(field):
				flat[field] = true
				level.append([field.x, field.y])
		_record["flat"] = level
		_relief = FightRelief.new(int(_record.seed), themes, flat, _reach(_rect(_record.area)))
	if _record.get("ship", false):
		_build_ship(used)
	var rooms := {}   # Innenraum des Hauses neben dem Brett
	if _house.has_area():
		_close_house(board, used, style)
		for field in outside:
			if _house.has_point(field):
				rooms[field] = true
	if own and town and not indoors:
		var streets := outside.filter(func(field: Vector2i) -> bool: return not rooms.has(field))
		var taken := used.duplicate()
		taken.merge(rooms)
		_add_houses(streets, board, taken)
		used.merge(taken)
		for field: Vector2i in rooms:
			if not _layers["SurroundingDecor"].get_used_cells().has(FightScene.to_cell(field)) \
					and not _layers["SurroundingObjects"].get_used_cells().has(FightScene.to_cell(field)):
				used.erase(field)
	elif indoors:
		_add_rooms(outside, board, used, themes, style)
	var choices := _choices(themes, _snow) if own else {}
	var choices_town := _choices(PackedStringArray(["town"]), _snow) if own and _house.has_area() else choices
	var full := fullness(int(_record.seed))
	var chances := CHANCES.duplicate()
	for group: String in chances:
		chances[group] *= full
	chances.tree = 0.0
	for theme in themes:
		chances.tree = maxf(chances.tree, TREES.get(theme, 0.0))
	var nature: bool = chances.tree > 0.0
	# viele Bäume auf dem Brett: ringsum ebenso, auch zwischen den Gruppen
	var wooded := minf(_board_trees.size() / TREES_FOR_WOOD, 1.0)
	if nature:
		chances.tree = maxf(chances.tree, 3.0 * ceilf(wooded)) * (1.0 + 1.2 * wooded) * lerpf(full, 1.0, 0.6 * wooded)
	if indoors:
		chances.extra = INDOOR_EXTRA * full
	elif nature:
		chances.extra = NATURE_EXTRA * full
	var count := {}
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.09
	if own and not themes.has("ship"):
		_add_giants(outside.filter(func(field: Vector2i) -> bool: return not rooms.has(field)), board, used, choices_town if town else choices,
			GIANTS if nature and not town else GIANTS_INDOORS if indoors else GIANTS_TOWN, full)
	for field in outside:
		if used.has(field):
			continue
		var inside := indoors or rooms.has(field)
		var roll := _rng.randf() * 100.0
		if nature and not inside:
			var density := _density(noise, field)
			if _rng.randf() * 100.0 < chances.tree * lerpf(density, 1.0, 0.45 * wooded):
				if _place_tree(own, choices, field, board, used):
					continue
			roll /= density
		for group: String in chances:
			if group == "tree" and nature and not inside:
				continue
			roll -= chances[group]
			if roll >= 0.0:
				continue
			if own:
				var names: Array = ((choices if inside or not _house.has_area() else choices_town).get(group, []) as Array).filter(func(decor_name: String) -> bool:
					return group != "extra" or inside or count.get(decor_name, 0) < MAX_SAME)
				if not names.is_empty():
					var chosen: String = names[_rng.randi() % names.size()]
					if _place(chosen, field, board, used):
						count[chosen] = count.get(chosen, 0) + 1
			elif nature:
				_place_original(group, field, board, used)
			break


## Meist einer der Bäume, die auch auf dem Brett stehen
func _place_tree(own: bool, choices: Dictionary, field: Vector2i, board: Dictionary, used: Dictionary) -> bool:
	var tree := ""
	if not _board_trees.is_empty() and (_rng.randf() < 0.7 or not own):
		tree = _board_trees[_rng.randi() % _board_trees.size()]
	elif own and not (choices.get("tree", []) as Array).is_empty():
		tree = _weighted(choices.tree)
	return _place_object([[TREE, 0, 0]], field, board, used) if tree.is_empty() else _place(tree, field, board, used)


## Kleines steht in Gruppen: 1 mitten in einer Gruppe, dazwischen `OPEN_DENSITY`
static func _density(noise: FastNoiseLite, field: Vector2i) -> float:
	return lerpf(OPEN_DENSITY, 1.0, smoothstep(0.12, 0.35, noise.get_noise_2d(field.x, field.y)))


## Hügel, Hänge, Felsen, Baumgruppen: das Größte zuerst, mit Abstand zueinander
func _add_giants(outside: Array[Vector2i], board: Dictionary, used: Dictionary, choices: Dictionary, sizes: Array, full: float) -> void:
	var names: Array = choices.get("giant", [])
	var near := {}
	var count := {}
	for i in sizes.size():
		var most: int = sizes[i - 1][0] if i > 0 else 1000
		var fitting := names.filter(func(decor_name: String) -> bool:
			var size: int = FightDecor.data()[decor_name].cells.size()
			return size >= sizes[i][0] and size < most)
		for piece in ceili(sizes[i][1] * full):
			if fitting.is_empty() or outside.is_empty():
				break
			var decor_name := _weighted(fitting)
			var base := decor_name.trim_suffix("_snow").trim_suffix("_q")
			for try in GIANT_TRIES:
				var field := outside[_rng.randi() % outside.size()]
				var cells := (FightDecor.data()[decor_name].cells as Array).map(func(cell: Array) -> Vector2i:
					return field + Vector2i(int(cell[0]), int(cell[1])))
				if cells.any(func(cell: Vector2i) -> bool: return near.has(cell)) or not _place(decor_name, field, board, used):
					continue
				for cell: Vector2i in cells:
					for x in range(-GIANT_GAP, GIANT_GAP + 1):
						for y in range(-GIANT_GAP, GIANT_GAP + 1):
							near[cell + Vector2i(x, y)] = true
				count[base] = count.get(base, 0) + 1
				if count[base] >= (1 if FightDecor.data()[decor_name].weight < 1.5 else MAX_SAME):   # Auffälliges nur einmal
					fitting = fitting.filter(func(other: String) -> bool: return other.trim_suffix("_snow").trim_suffix("_q") != base)
				break


## Wie voll die Umgebung ist: meist ruhig, manchmal mehr, selten voll. Hängt nur an der Zufallszahl des Kampfs
static func fullness(number: int) -> float:
	var roll := RandomNumberGenerator.new()
	roll.seed = number + 77
	var value := roll.randf()
	return 0.35 if value < 0.7 else 0.6 if value < 0.92 else 1.0


## Schiff rings um das Deck: Bordwände, Kajüte mit Achterdeck, Bug, Beiboot, Rotzen. Immer gleich, deshalb nicht im Spielstand
func _build_ship(used: Dictionary) -> void:
	var reach := _reach(_rect(_record.area))
	var put := func(decor_name: String, field: Vector2i, height := 0) -> void:
		if not FightDecor.data().has(decor_name):   # älteres Datenpaket
			return
		_put(decor_name, field, height)
		used[field] = true
		for cell: Array in FightDecor.data()[decor_name].cells:
			used[field + Vector2i(int(cell[0]), int(cell[1]))] = true
	put.call("ship_bow", Vector2i(roundi((SHIP_BACK + SHIP_FRONT) / 2.0), SHIP_BOW.y))
	for y in range(SHIP_CABIN - 4, SHIP_BOW.x - 1, -4):
		put.call("ship_rail", Vector2i(SHIP_BACK, y))
	for y in range(SHIP_CABIN - 3, SHIP_BOW.x - 1, -4):
		put.call("ship_hull", Vector2i(SHIP_FRONT, y))
	var walls := ["ship_cabin", "ship_cabin_window", "ship_cabin_door", "ship_cabin_window"]
	var i := 0
	for x in range(SHIP_BACK + 3, SHIP_FRONT + 4, 4):
		put.call(walls[i % walls.size()], Vector2i(x, SHIP_CABIN))
		put.call("ship_rail_q", Vector2i(x, SHIP_CABIN + 1), UPPER)
		i += 1
	for y in range(SHIP_CABIN + 1, reach.end.y + 4, 4):
		put.call("ship_rail", Vector2i(SHIP_BACK, y), UPPER)
	for entry: Array in SHIP_DECK:
		put.call(entry[0], entry[1])
	for entry: Array in SHIP_UPPER:
		put.call(entry[0], entry[1], UPPER)
	for x in range(SHIP_BACK, SHIP_FRONT + 1):   # auf dem Achterdeck stände sonst manches zu tief
		for y in range(SHIP_CABIN, reach.end.y + 1):
			used[Vector2i(x, y)] = true


func _weighted(names: Array) -> String:
	var total := 0.0
	for decor_name: String in names:
		total += float(FightDecor.data()[decor_name].weight)
	var roll := _rng.randf() * total
	for decor_name: String in names:
		roll -= float(FightDecor.data()[decor_name].weight)
		if roll <= 0.0:
			return decor_name
	return names.back()


# --- Mauern, Räume, Häuser ----------------------------------------------------------------------------------------------

func _find_walls(scene: FightScene) -> void:
	for entry: Dictionary in scene.decor_placements:
		var decor_name: String = entry.name
		if "/" in decor_name:
			var style := decor_name.get_slice("/", 0)
			_walls[Vector2i(int(entry.x), int(entry.y))] = [style, decor_name.get_slice("/", 1).left(-1), FightDecor.walls()[style].kind]
	var objects := scene.get_node("%Objects") as TileMapLayer
	for cell in objects.get_used_cells():
		var number := int(objects.get_cell_tile_data(cell).get_custom_data("fightobj"))
		if FightDecor.MASONRY.has(number):
			_walls[FightScene.to_field(cell)] = ["", FightDecor.MASONRY[number][1], FightDecor.MASONRY[number][0]]


## Vorgegebene Gebäude (`BUILDINGS`) schließen und einrichten
func _close_buildings(scene: FightScene, board: Dictionary, used: Dictionary, own: bool) -> void:
	for entry: Array in BUILDINGS.get(scene.fight_id, []):
		var area: Rect2i = entry[0]
		var last := area.end - Vector2i.ONE
		var known: Array = _walls.get(Vector2i(0, area.position.y), [])
		if known.is_empty():
			continue
		_kind = known[2]
		_place_wall(known[0], "high", "W", area.position, board, used)
		for x in range(area.position.x, area.end.x):
			for y: int in [area.position.y, last.y]:
				var form := "A" if x == area.position.x and y == last.y else "L"
				_place_wall(known[0], "high", form, Vector2i(x, y), board, used)
		for y in range(area.position.y, area.end.y):
			_place_wall(known[0], "high", "R", Vector2i(area.position.x, y), board, used)
		if own:
			for piece: Array in entry[1]:
				if FightDecor.data().has(piece[0]):
					_place(piece[0], piece[1], board, used)
		var around := area.grow(1)
		for x in range(around.position.x, around.end.x):
			for y in range(around.position.y, around.end.y):
				used[Vector2i(x, y)] = true
		_record["buildings"] = (_record.get("buildings", []) as Array) + [_numbers(area)]


## Büsche und Felsen aus zwei Hälften, von denen am Bildrand des Originals nur eine steht: die andere ergänzen
func _complete_objects(scene: FightScene, board: Dictionary, used: Dictionary) -> void:
	var layer := scene.get_node("%Objects") as TileMapLayer
	var numbers := {}
	for cell in layer.get_used_cells():
		numbers[FightScene.to_field(cell)] = int(layer.get_cell_tile_data(cell).get_custom_data("fightobj"))
	for field: Vector2i in numbers:
		for main: int in FightDecor.GROUPS:
			var parts: Array = [[main, 0, 0]] + (FightDecor.GROUPS[main][1] as Array)
			for part: Array in parts:
				if part[0] != numbers[field] or parts.size() < 2:
					continue
				var origin := field - Vector2i(int(part[1]), int(part[2]))
				for other: Array in parts:
					var at := origin + Vector2i(int(other[1]), int(other[2]))
					if not numbers.has(at) and not used.has(at) and not board.has(at):
						_put_object(int(other[0]), at)
						_record.pieces.append([int(other[0]), at.x, at.y])
						used[at] = true


## Mauern, die am Rand des Bretts enden, laufen in derselben Richtung und im selben Stil weiter: unter Tage bis aus dem Bild,
## im Haus bis zu seiner Außenwand, im Freien ein Stück. Liefert den Stil (Name eines Wandstils, "" = Wände des Originals)
func _continue_walls(board: Dictionary, used: Dictionary, indoors: bool) -> String:
	var walls := _walls
	var fields := walls.keys()
	fields.sort()
	var style := ""
	for field: Vector2i in fields:
		var entry: Array = walls[field]
		style = entry[0] if style.is_empty() else style
		_kind = entry[2]
		var piece: String = entry[1]
		var height := "high" if piece.begins_with("high") else "low"
		for steps: Array in [[["L", "T", "O", "E", "V", "A"], "L", Vector2i(1, 0)], [["R", "U", "Q", "S", "V", "A"], "R", Vector2i(0, 1)]]:
			if not piece.right(1) in steps[0]:
				continue
			for direction: Vector2i in [steps[2], -(steps[2] as Vector2i)]:
				if walls.has(field + direction) or not walls.has(field - direction) or board.has(field + direction):
					continue
				var length := 60 if indoors or _house.has_area() else _rng.randi_range(WALL_LENGTH.x, WALL_LENGTH.y)
				var at := field + direction
				for i in length:
					if _house.has_area() and not _house.has_point(at):
						break
					if used.has(at) or board.has(at) or not _place_wall(entry[0], height, steps[1], at, board, used):
						break
					at += direction
	return style


## Das Haus zum Viereck schließen: hinten hohe Wände, vorn niedrige wie auf den Brettern, damit man hineinsieht
func _close_house(board: Dictionary, used: Dictionary, style: String) -> void:
	var last := _house.end - Vector2i.ONE
	var corners := {Vector2i(last.x, _house.position.y): ["low", "V"], Vector2i(_house.position.x, last.y): ["high", "A"]}
	var line := func(field: Vector2i, height: String, form: String) -> void:
		if used.has(field) or board.has(field) or _walls.has(field):
			return
		if corners.has(field) and _place_wall(style, corners[field][0], corners[field][1], field, board, used, true):
			return
		_place_wall(style, height, form, field, board, used, true)
	for x in range(_house.position.x, _house.end.x):
		line.call(Vector2i(x, last.y), "high", "L")
		line.call(Vector2i(x, _house.position.y), "low", "L")
	for y in range(_house.position.y, _house.end.y):
		line.call(Vector2i(_house.position.x, y), "high", "R")
		line.call(Vector2i(last.x, y), "low", "R")


## Ein Wandstück; wo ein hohes das Brett verdecken würde, ein niedriges, sonst keins
func _place_wall(style: String, height: String, form: String, field: Vector2i, board: Dictionary, used: Dictionary,
		low_anywhere := false) -> bool:
	for size: String in [height, "low"]:
		if style.is_empty():
			var numbers := FightDecor.MASONRY.keys().filter(func(number: int) -> bool:
				return FightDecor.MASONRY[number] == [_kind, size + form])
			if not numbers.is_empty() and _place_object([[numbers[posmod(field.x + field.y, numbers.size())], 0, 0]], field, board, used, low_anywhere and size == "low"):
				return true
			continue
		var along := field.x if form in ["L", "T", "E"] else 0 if form in ["V", "A", "W"] else field.y
		var piece := "%s/%s%s%d" % [style, size, form, posmod(along, FightDecor.WALL_PERIOD)]
		if FightDecor.data().has(piece) and _place(piece, field, board, used, low_anywhere and size == "low"):
			return true
	return false


## Nachbarräume: Wände in einem Gitter um das Brett, je Wand zwischen zwei Kreuzungen eine Tür oder ein Durchgang
func _add_rooms(outside: Array[Vector2i], board: Dictionary, used: Dictionary, themes: PackedStringArray, style: String) -> void:
	if Settings.rules.no_new_decorations:
		style = ""
	elif style.is_empty():
		var styles := FightDecor.walls().keys().filter(func(wall: String) -> bool:
			return (FightDecor.walls()[wall].themes as Array).any(func(theme: String) -> bool: return themes.has(theme)))
		if not styles.is_empty():
			style = styles[_rng.randi() % styles.size()]
	var bounds := _bounds(board)
	var doorways := {}
	for field in outside:
		if used.has(field):
			continue
		var across := _line(field.x, bounds.position.x, bounds.end.x)   # Wand entlang y
		var along := _line(field.y, bounds.position.y, bounds.end.y)   # Wand entlang x
		if not across and not along:
			continue
		var form := "A" if across and along else "R" if across else "L"
		if form != "A":
			# Türen liegen in der Teilung des Wandmusters (vier Felder)
			var run := field.y if across else field.x
			var key := [across, field.x if across else field.y, floori(run / 4.0)]
			if not doorways.has(key):
				doorways[key] = _rng.randf()
			if doorways[key] < 0.14:
				form = "U" if across else "T"
			elif doorways[key] < 0.22:
				continue
		if not _place_wall(style, "high", form, field, board, used) and form in ["A", "T", "U"]:
			_place_wall(style, "high", "R" if across else "L", field, board, used)


static func _line(value: int, first: int, end: int) -> bool:
	if value < first:
		return posmod(first - ROOM_GAP - value, ROOM_SIZE) == 0 and value <= first - ROOM_GAP
	return value >= end and posmod(value - (end - 1) - ROOM_GAP, ROOM_SIZE) == 0 and value >= end - 1 + ROOM_GAP


## Häuser rings um den Platz, so viele hinpassen, ohne das Brett oder einander zu verdecken
func _add_houses(outside: Array[Vector2i], board: Dictionary, used: Dictionary) -> void:
	var styles := FightDecor.walls().keys().filter(func(wall: String) -> bool:
		var entry: Dictionary = FightDecor.walls()[wall]
		return entry.kind == "stone" and entry.themes.has("town") and not entry.ornaments)
	var taken: Array[Rect2] = []
	var spots := outside.duplicate()
	# ab der Ecke des Musters (Lage 0), damit Fenster und Balken ganz sind
	spots = spots.filter(func(field: Vector2i) -> bool: return posmod(field.x, 4) == 0 and posmod(field.y, 4) == 3)
	for i in range(spots.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap: Vector2i = spots[i]
		spots[i] = spots[j]
		spots[j] = swap
	for corner: Vector2i in spots:
		if taken.size() >= HOUSES or styles.is_empty():
			return
		var size := Vector2i(4 * _rng.randi_range(1, 2), 4 * _rng.randi_range(1, 2))
		var place := FightHouse.area(corner, size)
		var cells: Array[Vector2i] = []
		for x in range(-size.x, 1):
			for y in range(0, size.y + 1):
				cells.append(corner + Vector2i(x, y))
		if cells.any(func(cell: Vector2i) -> bool: return board.has(cell) or used.has(cell)) \
				or taken.any(func(other: Rect2) -> bool: return other.grow(6).intersects(place)) \
				or _covers(place, FightFigure.cell_to_board(corner) + Vector2(0, 5), board):
			continue
		taken.append(place)
		var style: String = styles[_rng.randi() % styles.size()]
		_place_wall(style, "high", "V", corner, board, used)
		for i in range(1, size.x + 1):
			_place_wall(style, "high", "L", corner - Vector2i(i, 0), board, used)
		for i in range(1, size.y + 1):
			_place_wall(style, "high", "R", corner + Vector2i(0, i), board, used)
		var number := _rng.randi() % 100000
		_put_house(corner, size, number)
		_record.houses.append([corner.x, corner.y, size.x, size.y, number])
		for cell in cells:   # auch der Platz davor bleibt frei
			for step in FightFigure.STEPS:
				used[cell + step] = true


# --- Einzelne Stücke ----------------------------------------------------------------------------------------------------

## Passende eigene Dekorationen je Klasse
static func _choices(themes: PackedStringArray, snow: bool) -> Dictionary:
	var out := {}
	for group: String in CHANCES.keys() + ["giant"]:
		out[group] = FightDecor.of_class(group).filter(func(decor_name: String) -> bool:
			var entry: Dictionary = FightDecor.data()[decor_name]
			if entry.has("wall") or snow and decor_name in FightDecorPlanner.NOT_IN_SNOW:
				return false
			var seasonal: bool = FightDecor.data().has(decor_name + "_snow") or decor_name.ends_with("_snow")
			return (not seasonal or decor_name.ends_with("_snow") == snow) \
				and (entry.themes as Array).any(func(theme: String) -> bool: return themes.has(theme)))
	return out


## `anywhere`: auch direkt vor Feldern des Bretts (niedrige Hauswände)
func _place(decor_name: String, field: Vector2i, board: Dictionary, used: Dictionary, anywhere := false) -> bool:
	var entry: Dictionary = FightDecor.data()[decor_name]
	var cells: Array[Vector2i] = [field]
	for cell: Array in entry.cells:
		cells.append(field + Vector2i(int(cell[0]), int(cell[1])))
	if cells.any(func(cell: Vector2i) -> bool: return used.has(cell) or board.has(cell)):
		return false
	if _relief != null and not _relief.carries(cells):
		return false
	var raised := Vector2(0, _level(field))
	for part: Dictionary in entry.parts:
		var foot := FightFigure.cell_to_board(field + Vector2i(int(part.cell[0]), int(part.cell[1])))
		if not anywhere and _covers(Rect2(foot - raised + Vector2(part.top_left[0], part.top_left[1]), Vector2(part.size[0], part.size[1]) * 8.0), foot, board):
			return false
	_put(decor_name, field)
	_record.pieces.append([decor_name, field.x, field.y])
	for cell in cells:
		used[cell] = true
	return true


func _put(decor_name: String, field: Vector2i, height := 0) -> void:
	var entry: Dictionary = FightDecor.data()[decor_name]
	var layer := _raised_layer("SurroundingFlat" if entry["class"] == "flat" or decor_name == "ship_bow" else "SurroundingDecor", height if height > 0 else _level(field))
	var tiles := FightDecor._tiles_of(layer.tile_set, decor_name)
	for i in tiles.size():
		var cell: Array = entry.parts[i].cell
		layer.set_cell(FightScene.to_cell(field + Vector2i(int(cell[0]), int(cell[1]))), 0, tiles[i])


func _level(field: Vector2i) -> int:
	return _relief.level(field) if _relief != null else 0


## Ebene für das, was so hoch im Gelände steht; mit der untersten zusammen nach der Tiefe sortiert
func _raised_layer(layer_name: String, height: int) -> TileMapLayer:
	var base: TileMapLayer = _layers[layer_name]
	if height == 0:
		return base
	var layer := base.get_node_or_null("Level%d" % height) as TileMapLayer
	if layer == null:
		layer = TileMapLayer.new()
		layer.name = "Level%d" % height
		layer.tile_set = base.tile_set
		layer.material = base.material
		layer.y_sort_enabled = true
		layer.position.y = -height
		base.add_child(layer)
	return layer


func _put_house(corner: Vector2i, size: Vector2i, number: int) -> void:
	var house := FightHouse.new()
	_houses.add_child(house)
	house.setup(corner, size, number, _snow)


func _put_object(number: int, field: Vector2i) -> void:
	var layer := _raised_layer("SurroundingObjects", _level(field))
	var tiles := _object_tiles(layer)
	if tiles.has(number):
		layer.set_cell(FightScene.to_cell(field), 0, tiles[number])


## FIGHTOBJ-Nummer → Kachel im Atlas
static func _object_tiles(layer: TileMapLayer) -> Dictionary:
	var tiles := {}
	var source := layer.tile_set.get_source(0) as TileSetAtlasSource
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		tiles[int(source.get_tile_data(coords, 0).get_custom_data("fightobj"))] = coords
	return tiles


## Ohne die neuen Dekorationen (A122): Bäume, Felsen und Sträucher des Originals
func _place_original(group: String, field: Vector2i, board: Dictionary, used: Dictionary) -> void:
	var numbers := FightDecor.GROUPS.keys().filter(func(number: int) -> bool: return FightDecor.GROUPS[number][0] == group)
	if numbers.is_empty():
		return
	var number: int = numbers[_rng.randi() % numbers.size()]
	_place_object([[number, 0, 0]] + (FightDecor.GROUPS[number][1] as Array), field, board, used)


## Objekte des Originals: [[FIGHTOBJ, dx, dy], …]
func _place_object(pieces: Array, field: Vector2i, board: Dictionary, used: Dictionary, anywhere := false) -> bool:
	var layer: TileMapLayer = _layers["SurroundingObjects"]
	var tiles := _object_tiles(layer)
	var source := layer.tile_set.get_source(0) as TileSetAtlasSource
	var height := _level(field)
	if _relief != null and not _relief.carries(pieces.map(func(piece: Array) -> Vector2i: return field + Vector2i(int(piece[1]), int(piece[2])))):
		return false
	for piece: Array in pieces:
		var at := field + Vector2i(int(piece[1]), int(piece[2]))
		if used.has(at) or board.has(at) or not tiles.has(piece[0]):
			return false
		var foot := FightFigure.cell_to_board(at)
		var size := Vector2(source.get_tile_size_in_atlas(tiles[piece[0]])) * 8.0
		if not anywhere and _covers(Rect2(foot - Vector2(size.x / 2.0, size.y + height), size), foot, board):
			return false
	for piece: Array in pieces:
		var at := field + Vector2i(int(piece[1]), int(piece[2]))
		_raised_layer("SurroundingObjects", _level(at)).set_cell(FightScene.to_cell(at), 0, tiles[piece[0]])
		_record.pieces.append([int(piece[0]), at.x, at.y])
		used[at] = true
	return true


## Ragt ein Bild mit Fußpunkt `foot` über Felder des Bretts, die hinter ihm liegen?
static func _covers(rect: Rect2, foot: Vector2, board: Dictionary) -> bool:
	var inner := rect.grow_individual(4, 0, 4, 0)
	for field: Vector2i in board:
		var point := FightFigure.cell_to_board(field)
		if point.y < foot.y and inner.has_point(point):
			return true
	return false


# --- Rand ---------------------------------------------------------------------------------------------------------------

## Rote Linie um das Brett: je Feldkante zum Rand fünf Stufen von zwei Bildpunkten
func _draw_border(scene: FightScene, board: Dictionary) -> void:
	var border := Node2D.new()
	border.name = "Border"
	var board_node: Node2D = scene.get_node("%Board")
	board_node.add_child(border)
	board_node.move_child(border, board_node.get_node("Entities").get_index())
	var spots: Array[Rect2] = []
	for field: Vector2i in board:
		var middle := FightFigure.cell_to_board(field)
		# Nachbar → Ecke, an der die Kante links beginnt, und ihre Richtung nach rechts (1 abwärts, −1 aufwärts)
		for edge: Array in [[Vector2i(1, 0), Vector2(0, 4), -1], [Vector2i(-1, 0), Vector2(-10, 0), -1],
				[Vector2i(0, 1), Vector2(0, -5), 1], [Vector2i(0, -1), Vector2(-10, 0), 1]]:
			if board.has(field + (edge[0] as Vector2i)):
				continue
			for i in 5:
				spots.append(Rect2(middle + (edge[1] as Vector2) + Vector2(i * 2, i * int(edge[2])), Vector2(2, 1)))
	border.draw.connect(func() -> void:
		for spot in spots:
			border.draw_rect(spot, LINE_COLOR))
