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
## [x, y, b, h], pieces [[Name oder FIGHTOBJ-Nummer, x, y], …], houses [[x, y, Breite, Tiefe, Zufallszahl], …]}
const RECORD := &"surroundings"
## So viel wird mindestens verteilt (das übliche Kampfbild)
const USUAL_AREA := Rect2(-165, -115, 650, 320)
const TILE_SHADER := preload("res://combat/decor/surrounding_tiles.gdshader")
const SHADER := preload("res://combat/decor/fight_surroundings.gdshader")
const LINE_COLOR := Color(0.85, 0.08, 0.05)
const DIM := 0.5
## Hintergründe mit Fugen, die auch außerhalb weiterlaufen
const JOINTS: Array[String] = ["dungback", "shipback"]
## Chance je freiem Feld (Prozent) und Klasse; Bäume richten sich nach dem Thema
const CHANCES := {"tree": 3.0, "large": 1.6, "pair": 1.2, "rock": 1.4, "shrub": 5.0, "thicket": 0.8, "flat": 3.0, "extra": 1.6}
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
## Felder Deck rings um das Brett auf dem Schiff, dahinter Wasser
const DECK := 2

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
	_paint_floor(texture, board, outside, dim, background in JOINTS)
	var kinds := {}
	if fresh:
		kinds = _ground_kinds(scene, board, outside, background == "shipback")
		_record["ground"] = kinds.keys().map(func(field: Vector2i) -> Array: return [field.x, field.y, int(kinds[field])])
	else:
		for entry: Array in _record.ground:
			kinds[Vector2i(int(entry[0]), int(entry[1]))] = int(entry[2])
	(scene.get_node("%Ground") as FightGround).set_surroundings(kinds, area, dim, board)
	_add_layers(scene, dim)
	if fresh:
		_decorate(scene, board, outside, kinds, themes, background == "landback")
		scene.set_meta(RECORD, _record)
	else:
		for piece: Array in _record.pieces:
			var field := Vector2i(int(piece[1]), int(piece[2]))
			if piece[0] is String:
				if FightDecor.data().has(piece[0]):
					_put(piece[0], field)
			else:
				_put_object(int(piece[0]), field)
		for house: Array in _record.houses:
			_put_house(Vector2i(int(house[0]), int(house[1])), Vector2i(int(house[2]), int(house[3])), int(house[4]))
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

func _draw() -> void:
	draw_rect(_area, Color.WHITE)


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
	var image := Image.create_empty(reach.size.x + 1, reach.size.y + 1, false, Image.FORMAT_RG8)
	for x in image.get_width():
		for y in image.get_height():
			var field := reach.position + Vector2i(x, y)
			image.set_pixel(x, y, Color(float(board.has(field)), float(joints or _house.has_point(field)), 0))
	var shade := ShaderMaterial.new()
	shade.shader = SHADER
	shade.set_shader_parameter(&"background", texture)
	shade.set_shader_parameter(&"fields", ImageTexture.create_from_image(image))
	shade.set_shader_parameter(&"first", reach.position)
	shade.set_shader_parameter(&"dim", dim)
	material = shade
	queue_redraw()


## Bäche, Wege und Sümpfe laufen vom Brettrand aus weiter; auf See liegt rings um das Deck Wasser
func _ground_kinds(scene: FightScene, board: Dictionary, outside: Array[Vector2i], at_sea: bool) -> Dictionary:
	var kinds := {}
	if at_sea:
		# das Deck als ganzes Viereck, auch wo das Bild des Originals es rechts und unten abschneidet
		var deck := _bounds(board)
		deck = deck.grow(DECK)
		for field in outside:
			if not deck.has_point(field):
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
	var indoors := not landscape and _indoors(themes) and not _house.has_area()
	var town := themes.has("town") or themes.has("market") or _house.has_area()
	var own := not Settings.rules.no_new_decorations
	var style := _continue_walls(board, used, indoors)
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
	var chances := CHANCES.duplicate()
	chances.tree = 0.0
	for theme in themes:
		chances.tree = maxf(chances.tree, TREES.get(theme, 0.0))
	var nature: bool = chances.tree > 0.0
	if indoors:
		chances.extra = INDOOR_EXTRA
	elif nature:
		chances.extra = NATURE_EXTRA
	var count := {}
	for field in outside:
		if used.has(field):
			continue
		var inside := indoors or rooms.has(field)
		var roll := _rng.randf() * 100.0
		for group: String in chances:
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
		var along := field.x if form in ["L", "T", "E"] else 0 if form in ["V", "A"] else field.y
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
	for group: String in CHANCES:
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
	for part: Dictionary in entry.parts:
		var foot := FightFigure.cell_to_board(field + Vector2i(int(part.cell[0]), int(part.cell[1])))
		if not anywhere and _covers(Rect2(foot + Vector2(part.top_left[0], part.top_left[1]), Vector2(part.size[0], part.size[1]) * 8.0), foot, board):
			return false
	_put(decor_name, field)
	_record.pieces.append([decor_name, field.x, field.y])
	for cell in cells:
		used[cell] = true
	return true


func _put(decor_name: String, field: Vector2i) -> void:
	var entry: Dictionary = FightDecor.data()[decor_name]
	var layer: TileMapLayer = _layers["SurroundingFlat" if entry["class"] == "flat" else "SurroundingDecor"]
	var tiles := FightDecor._tiles_of(layer.tile_set, decor_name)
	for i in tiles.size():
		var cell: Array = entry.parts[i].cell
		layer.set_cell(FightScene.to_cell(field + Vector2i(int(cell[0]), int(cell[1]))), 0, tiles[i])


func _put_house(corner: Vector2i, size: Vector2i, number: int) -> void:
	var house := FightHouse.new()
	_houses.add_child(house)
	house.setup(corner, size, number, _snow)


func _put_object(number: int, field: Vector2i) -> void:
	var layer: TileMapLayer = _layers["SurroundingObjects"]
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
	for piece: Array in pieces:
		var at := field + Vector2i(int(piece[1]), int(piece[2]))
		if used.has(at) or board.has(at) or not tiles.has(piece[0]):
			return false
		var foot := FightFigure.cell_to_board(at)
		var size := Vector2(source.get_tile_size_in_atlas(tiles[piece[0]])) * 8.0
		if not anywhere and _covers(Rect2(foot - Vector2(size.x / 2.0, size.y), size), foot, board):
			return false
	for piece: Array in pieces:
		var at := field + Vector2i(int(piece[1]), int(piece[2]))
		layer.set_cell(FightScene.to_cell(at), 0, tiles[piece[0]])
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
