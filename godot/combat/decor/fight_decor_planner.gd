class_name FightDecorPlanner
extends RefCounted
## Verteilt die Dekoration auf ein Kampfbrett (`FightDecor.plan`); hier stehen die Regeln, damit alle Figuren stehen und
## laufen können.

const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Versuche je Zusatz
const TRIES := 40
## Feste Türen: Kampf → erstes von vier Feldern entlang y. Das zweite Gebäude am Marktplatz hätte sonst nie einen Eingang, weil seine
## Wand nicht in der Teilung des Musters liegt (Nutzervorgabe 26.12.2026)
const FIXED_DOORS := {157: [Vector2i(4, 4), Vector2i(3, 17)], 158: [Vector2i(4, 4), Vector2i(3, 17)]}
## Aussicht auf das erste und das zweite große Motiv (Prozent)
const GIANT_CHANCES: Array[int] = [40]

var _scene: FightScene
var _themes: PackedStringArray
var _rng: RandomNumberGenerator
var _outdoors := false
## Was im Schnee nicht wächst
const NOT_IN_SNOW: Array[String] = ["flowers", "mushrooms", "grass_tuft", "leaves"]

var _winter := false
## Kampffiguren der Gegner (Namen) auf dem Brett
var _figures: PackedStringArray = []
## Begehbare Felder (Feld → true), wird mit jedem Zusatz kleiner
var _free := {}
var _start := {}
var _near_start := {}
## Felder, die von den Startplätzen aus erreichbar sind: Nur dort (und davor an der Wand) steht Neues, nicht außerhalb der
## Räume. `_open` davon im Bild
var _reach := {}
var _open: Array[Vector2i] = []
var _flat_used := {}
## Felder mit einer Mauer oder Holzwand des Originals; Feld → Stil der eigenen Wand bzw. Tür davor
var _wall_fields := {}
var _styled := {}
var _doors := {}
var _ground: FightGroundPlanner
## Ohne Wasser und Sumpf (Schalter A129)
var dry := false
var _out: Array = []
## Zusammenhang der begehbaren Felder je Figurengröße 1–3 (Zahl der Teile)
var _parts: Array[int] = [0, 0, 0, 0]


func _init(scene: FightScene, themes: PackedStringArray, rng: RandomNumberGenerator, winter := false) -> void:
	_winter = winter
	_scene = scene
	_themes = themes
	_rng = rng
	_outdoors = Array(themes).any(func(theme: String) -> bool: return theme in FightDecor.OUTDOORS)
	for field in scene.walkable_fields():
		_free[field] = true
	for group: String in ["%Enemies", "%Heroes"]:
		for node in scene.get_node(group).get_children():
			var figure := node as FightFigure
			var fields := figure.occupied_fields()
			var enemy := figure as FightEnemy
			if enemy != null and enemy.enemy != null and enemy.enemy.figure != null:
				var figure_name := enemy.enemy.figure.resource_path.get_file().get_basename()
				if not _figures.has(figure_name):
					_figures.append(figure_name)
			if not fields.has(figure.cell):
				fields.append(figure.cell)
			for field in fields:
				_start[field] = true
				var d := FightDecor.START_DISTANCE
				for dx in range(-d, d + 1):
					for dy in range(-d, d + 1):
						_near_start[field + Vector2i(dx, dy)] = true
	for cell in (scene.get_node("Board/FlatObjects") as TileMapLayer).get_used_cells():
		_flat_used[FightScene.to_field(cell)] = true
	_find_reach()
	for span in range(1, 4):
		_parts[span] = _components(span)


func _find_reach() -> void:
	var open: Array[Vector2i] = []
	for field: Vector2i in _start:
		if _free.has(field) and not _reach.has(field):
			_reach[field] = true
			open.append(field)
	while not open.is_empty():
		var field: Vector2i = open.pop_back()
		for step in NEIGHBOURS:
			if _free.has(field + step) and not _reach.has(field + step):
				_reach[field + step] = true
				open.append(field + step)
	for field: Vector2i in _reach:
		if FightDecor.SCREEN.has_point(FightFigure.cell_to_board(field) + FightDecor.BOARD_OFFSET):
			_open.append(field)
	_open.sort()


func run(fixed: Array) -> Array:
	for entry: Array in fixed:
		var field := Vector2i(int(entry[1]), int(entry[2]))
		if _fits(str(entry[0]), field, false):
			_put(str(entry[0]), field)
		else:
			push_warning("Dekoration %s passt nicht auf (%d, %d), Kampf %d" % [entry[0], field.x, field.y, _scene.fight_id])
	_swap_objects()
	_build_walls()
	_ground = FightGroundPlanner.new(self)
	_ground.run()
	_add_giants()
	_add_extras()
	_decorate_walls()
	_add_flat()
	return _out


# --- Tauschen ----------------------------------------------------------------------------------------------------------

## Teil der Originalobjekte gegen Varianten mit denselben Feldern
func _swap_objects() -> void:
	var numbers := _object_numbers()
	var mixed := _mixed_fields()
	var kinds := {}
	for group: String in FightDecor.KINDS:
		kinds[group] = _some_of(_seasonal(_choices(group)), FightDecor.KINDS[group])
	var fields := numbers.keys()
	fields.sort()
	for field: Vector2i in fields:
		var group: Array = FightDecor.GROUPS.get(numbers[field], [])
		if group.is_empty() or (kinds[group[0]] as Array).is_empty() or not _winter and _rng.randi_range(1, 100) <= FightDecor.KEEP[group[0]]:
			continue
		var removed: Array = [[numbers[field], field.x, field.y]]
		var complete := true
		for piece: Array in group[1]:
			var at := field + Vector2i(int(piece[1]), int(piece[2]))
			complete = complete and numbers.get(at, -1) == piece[0]
			removed.append([piece[0], at.x, at.y])
		for cell in _group_cells(group[0], field):
			complete = complete and not mixed.has(cell)
		if not complete:
			continue   # am Rand angeschnitten oder mit Durchsichtigem verwachsen: bleibt
		var fitting: Array = (kinds[group[0]] as Array).filter(func(decor_name: String) -> bool:
			return not FightDecor.data()[decor_name].dense or _hidden(decor_name, field) <= FightDecor.MAX_HIDDEN)
		if fitting.is_empty():
			continue
		_out.append({"name": _weighted(fitting), "x": field.x, "y": field.y, "removed": removed})


func _group_cells(group: String, field: Vector2i) -> Array[Vector2i]:
	return _cells(FightDecor.of_class(group)[0], field)


## Im Winter die verschneiten Fassungen (`…_snow`), sonst die anderen
func _seasonal(choices: Array) -> Array:
	return choices.filter(func(decor_name: String) -> bool: return decor_name.ends_with("_snow") == _winter)


## Felder, auf denen sich ein durchsichtiges und ein undurchsichtiges Objekt überlappen: Dort hinge die Sicht davon ab,
## welches von beiden getauscht wird
func _mixed_fields() -> Dictionary:
	var layer: TileMapLayer = _scene.get_node("%Objects")
	var seen := {}
	var out := {}
	for cell in layer.get_used_cells():
		var tile := layer.get_cell_tile_data(cell)
		var see_through: bool = tile.get_custom_data("see_through")
		var fields: Array[Vector2i] = [FightScene.to_field(cell)]
		for offset: Vector2 in tile.get_custom_data("footprint"):
			fields.append(fields[0] + Vector2i(offset))
		for field in fields:
			if seen.get(field, see_through) != see_through:
				out[field] = true
			seen[field] = see_through
	return out


## Feld → FIGHTOBJ-Nummer
func _object_numbers() -> Dictionary:
	var layer: TileMapLayer = _scene.get_node("%Objects")
	var out := {}
	for cell in layer.get_used_cells():
		out[FightScene.to_field(cell)] = int(layer.get_cell_tile_data(cell).get_custom_data("fightobj"))
	return out


# --- Wände -------------------------------------------------------------------------------------------------------------

## Mauern und Holzwände Stück für Stück durch einen eigenen Stil ersetzen (je Art einer auf dem ganzen Brett), dazu Türen
func _build_walls() -> void:
	var numbers := _object_numbers()
	for field: Vector2i in numbers:
		if FightDecor.MASONRY.has(numbers[field]):
			_wall_fields[field] = numbers[field]
	# Türen und offene Durchgänge des dynamischen Kampfs gibt es nur im eigenen Stil (sie lassen sich öffnen)
	var doors := numbers.keys().filter(func(field: Vector2i) -> bool: return FightDecor.DOORS.has(numbers[field]))
	doors.sort()
	for kind: String in FightDecor.KEEP_WALLS:
		var styles := FightDecor.walls().keys().filter(func(style: String) -> bool:
			var entry: Dictionary = FightDecor.walls()[style]
			return entry.kind == kind and entry.themes.any(func(theme: String) -> bool: return _themes.has(theme)))
		var own: Dictionary = {}   # Feld → Stück ohne Lage
		for field: Vector2i in _wall_fields:
			if FightDecor.MASONRY.has(numbers[field]) and FightDecor.MASONRY[numbers[field]][0] == kind:
				own[field] = FightDecor.MASONRY[numbers[field]][1]
		var given: Array = doors if kind == "stone" else []
		var entrances: Array = FIXED_DOORS.get(_scene.fight_id, []) if kind == "stone" else []
		if own.is_empty() or styles.is_empty() or given.is_empty() and entrances.is_empty() and _rng.randi_range(1, 100) <= FightDecor.KEEP_WALLS[kind]:
			continue
		var style := _weighted_wall(styles)
		for field: Vector2i in given:
			_styled[field] = style
			_doors[field] = true
			_wall_fields[field] = numbers[field]
			_out.append({"name": "%s/%s" % [style, FightDecor.DOORS[numbers[field]]], "x": field.x, "y": field.y,
				"removed": [[numbers[field], field.x, field.y]]})
		if kind == "stone":
			_add_open_doors(style)
		if given.is_empty():
			_set_doors(own)
		var fixed := {}   # Feld → Stück der festen Tür
		for first: Vector2i in entrances:
			for i in FightDecor.WALL_PERIOD:
				var part := first + Vector2i(0, i)
				if own.has(part):
					fixed[part] = "highU%d" % i
					_doors[part] = true
					_flat_used[part + Vector2i(1, 0)] = true
		var fields := own.keys()
		fields.sort()
		for field: Vector2i in fields:
			var piece: String = own[field]
			var along := field.x if piece.ends_with("L") or piece.ends_with("E") else field.y
			if piece.ends_with("V") or piece.ends_with("A"):
				along = 0
			if _doors.has(field):
				piece = piece.replace("L", "T").replace("R", "U")
			_styled[field] = style
			_out.append({"name": "%s/%s" % [style, fixed.get(field, piece + str(posmod(along, FightDecor.WALL_PERIOD)))], "x": field.x, "y": field.y,
				"removed": [[numbers[field], field.x, field.y]]})


## Ein, zwei Türen in hohe Wände: vier Felder in der Teilung des Musters, davor begehbar
func _set_doors(own: Dictionary) -> void:
	var places: Array = []
	for field: Vector2i in own:
		var left: bool = own[field] == "highL"
		if not left and own[field] != "highR" or posmod(field.x if left else field.y, FightDecor.WALL_PERIOD) != 0:
			continue
		var along := Vector2i(1, 0) if left else Vector2i(0, 1)
		var front := Vector2i(0, -1) if left else Vector2i(1, 0)
		var place: Array[Vector2i] = []
		for i in FightDecor.WALL_PERIOD:
			var part := field + along * i
			if own.get(part, "") == own[field] and _reach.has(part + front) and _free.has(part + front) \
					and FightDecor.SCREEN.has_point(FightFigure.cell_to_board(part) + FightDecor.BOARD_OFFSET):
				place.append(part)
		if place.size() == FightDecor.WALL_PERIOD:
			places.append([place, front])
	places.sort()
	for i in _rng.randi_range(1, 2):
		if places.is_empty():
			return
		var chosen: Array = places.pop_at(_rng.randi_range(0, places.size() - 1))
		for part: Vector2i in chosen[0]:
			_doors[part] = true
			_flat_used[part + chosen[1]] = true   # vor der Tür bleibt Platz


## Schon offene Türen des Dungeons (`DynamicFight`, „open_doors“): Rahmen und Flügel, wo sie niemanden behindern
func _add_open_doors(style: String) -> void:
	for door: Array in (_scene.get_meta(&"plan", {}) as Dictionary).get("open_doors", []):
		var form := str(door[2])
		var fields: Array[Vector2i] = []
		for i in FightDecor.WALL_PERIOD:
			fields.append(Vector2i(int(door[0]), int(door[1])) + (Vector2i(i, 0) if form == "O" else Vector2i(0, i)))
		if not fields.all(func(field: Vector2i) -> bool: return _free.has(field) and not _start.has(field)):
			continue
		_free.erase(fields[0])
		_free.erase(fields[3])
		if range(1, 4).any(func(span: int) -> bool: return _components(span) > _parts[span]):
			_free[fields[0]] = true
			_free[fields[3]] = true
			continue
		for i in fields.size():
			_flat_used[fields[i]] = true
			_out.append({"name": "%s/high%s%d" % [style, form, i], "x": fields[i].x, "y": fields[i].y, "removed": []})


func _weighted_wall(styles: Array) -> String:
	var total := 0.0
	for style: String in styles:
		total += float(FightDecor.walls()[style].weight)
	var roll := _rng.randf() * total
	for style: String in styles:
		roll -= float(FightDecor.walls()[style].weight)
		if roll <= 0.0:
			return style
	return styles.back()


# --- Große Motive ------------------------------------------------------------------------------------------------------

## Ein, selten zwei große Motive (2 × 2 bis 4 × 4 Felder). Eigener Zufall, damit Bretter ohne Platz dafür bleiben, wie sie waren
func _add_giants() -> void:
	var own := RandomNumberGenerator.new()
	own.seed = hash([_rng.seed, "giants"])
	var saved := _rng
	_rng = own
	var choices := _seasonal(_choices("giant")).filter(func(decor_name: String) -> bool: return FightDecor.data()[decor_name].get("board", false))
	var count := 0
	for chance: int in GIANT_CHANCES:
		count += int(count >= 0 and _rng.randi_range(1, 100) <= chance)
	while count > 0 and not choices.is_empty():
		var decor_name := _weighted(choices)
		var base := decor_name.trim_suffix("_snow").trim_suffix("_q")
		var field := _place_for(decor_name)
		choices = choices.filter(func(other: String) -> bool: return other.trim_suffix("_snow").trim_suffix("_q") != base)
		if field.x >= 0:
			_put(decor_name, field)
			count -= 1
	_rng = saved


# --- Zusätze -----------------------------------------------------------------------------------------------------------

func _add_extras() -> void:
	var choices := _choices("extra")
	# Lager und Überfall: nicht jeder Trupp hat ein Zelt oder einen Wagen dabei
	var by_enemy: Array = choices.filter(func(decor_name: String) -> bool: return not _by_theme(decor_name))
	var by_theme: Array = choices.filter(_by_theme)
	var count := 0
	if _outdoors:
		var town := _themes.has("town") or _themes.has("market")
		count = _rng.randi_range(2, 4) if town else int(_rng.randi_range(1, 100) <= 30)
		if not by_enemy.is_empty() and _rng.randi_range(1, 100) <= 65:
			_add_some(by_enemy, _rng.randi_range(2, 4), 1)
	else:
		count = _rng.randi_range(3, 6)
		if not by_enemy.is_empty():
			_add_some(by_enemy, _rng.randi_range(0, 2), 1)
	_add_some(by_theme, count, 1 if _outdoors else 2)


## `count` verschiedene Zusätze, höchstens `large` davon über mehr als zwei Felder
func _add_some(choices: Array, count: int, large: int) -> void:
	var left := choices.duplicate()
	while count > 0 and not left.is_empty():
		var decor_name := _weighted(left)
		var base := decor_name.trim_suffix("_q")
		left = left.filter(func(other: String) -> bool: return other.trim_suffix("_q") != base)
		var big: bool = FightDecor.data()[decor_name].cells.size() > 2
		if big and large <= 0:
			continue
		var field := _place_for(decor_name)
		if field.x < 0:
			continue
		_put(decor_name, field)
		large -= int(big)
		count -= 1


## Der beste aus einigen zufälligen Plätzen: möglichst am Rand oder neben etwas; x = −1, wenn nichts passt
func _place_for(decor_name: String) -> Vector2i:
	if _open.is_empty():
		return Vector2i(-1, -1)
	var found: Array = []   # [Güte, Feld]
	var needs_wall: bool = FightDecor.data()[decor_name].has("wall")
	for i in _open.size() if needs_wall else TRIES:
		var field := _open[i] if needs_wall else _open[_rng.randi_range(0, _open.size() - 1)]
		if not _is_clear(decor_name, field) or needs_wall and not _faces_room(decor_name, field):
			continue
		var score := _rng.randf() * 0.8
		var cells := _cells(decor_name, field)
		for cell in cells:
			for step in NEIGHBOURS:
				if not _free.has(cell + step) and not cells.has(cell + step):
					score += 1.0 / cells.size()
		found.append([score, field])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry: Array in found.slice(0, 6):
		if _fits(decor_name, entry[1], true):
			return entry[1]
	return Vector2i(-1, -1)


## Schränke und Kamine stehen mit dem Rücken an einer Wand und mit der Schauseite zum Raum. Die Schauseite des Bilds
## zeigt nach +x (gespiegelt nach −y); bei den Rückansichten („front“) steht die Wand auf dieser Seite des Betrachters.
func _faces_room(decor_name: String, field: Vector2i) -> bool:
	var room := _room_side(decor_name)
	return _cells(decor_name, field).all(func(cell: Vector2i) -> bool:
		return _wall_fields.has(cell - room) and not _doors.has(cell - room) and _free.has(cell + room))


func _room_side(decor_name: String) -> Vector2i:
	var toward := Vector2i(0, -1) if decor_name.ends_with("_q") else Vector2i(1, 0)
	return -toward if FightDecor.data()[decor_name].wall == "front" else toward


func _cells(decor_name: String, field: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Array in FightDecor.data()[decor_name].cells:
		out.append(field + Vector2i(int(cell[0]), int(cell[1])))
	return out


## Freie, erreichbare Felder mit Abstand zu den Startplätzen?
func _is_clear(decor_name: String, field: Vector2i) -> bool:
	return _cells(decor_name, field).all(func(cell: Vector2i) -> bool:
		return _free.has(cell) and _reach.has(cell) and not _near_start.has(cell) and not _flat_used.has(cell))


## Darf der Zusatz hier stehen? Dazu gehört: Niemand wird abgeschnitten
func _fits(decor_name: String, field: Vector2i, check_view: bool) -> bool:
	if not FightDecor.data().has(decor_name) or not _is_clear(decor_name, field):
		return false
	var cells := _cells(decor_name, field)
	if check_view and not FightDecor.data()[decor_name].low and _hidden(decor_name, field) > FightDecor.MAX_HIDDEN:
		return false
	for cell in cells:
		_free.erase(cell)
	var whole := _ground == null or _ground.is_connected_dry()
	for span in range(1, 4):
		if _components(span) > _parts[span]:
			whole = false
			break
	for cell in cells:
		_free[cell] = true
	return whole


func _put(decor_name: String, field: Vector2i) -> void:
	for cell in _cells(decor_name, field):
		_free.erase(cell)
	if FightDecor.data()[decor_name].has("wall"):   # vor Schrank und Kamin bleibt Platz
		for cell in _cells(decor_name, field):
			_flat_used[cell + _room_side(decor_name)] = true
	for span in range(1, 4):
		_parts[span] = _components(span)
	_out.append({"name": decor_name, "x": field.x, "y": field.y, "removed": []})


## In wie viele getrennte Teile zerfällt das Brett für eine Figur mit `span` × `span` Feldern?
func _components(span: int) -> int:
	var spots := {}
	for field: Vector2i in _free:
		var fits := true
		for dx in span:
			for dy in span:
				if not _free.has(field + Vector2i(dx, dy)):
					fits = false
		if fits:
			spots[field] = true
	var count := 0
	while not spots.is_empty():
		count += 1
		var open: Array[Vector2i] = [spots.keys()[0]]
		spots.erase(open[0])
		while not open.is_empty():
			var field: Vector2i = open.pop_back()
			for step in NEIGHBOURS:
				if spots.erase(field + step):
					open.append(field + step)
	return count


## So viele begehbare Felder, deren Figur hinter dem Bild verschwände; ein Startplatz zählt wie sehr viele
func _hidden(decor_name: String, field: Vector2i) -> int:
	var entry: Dictionary = FightDecor.data()[decor_name]
	var foot := FightFigure.cell_to_board(field)
	var rect := Rect2()
	for i in entry.parts.size():
		var part: Dictionary = entry.parts[i]
		var at := FightFigure.cell_to_board(field + Vector2i(int(part.cell[0]), int(part.cell[1])))
		var area := Rect2(at + Vector2(part.top_left[0], part.top_left[1]), Vector2(part.size[0], part.size[1]) * 8.0)
		rect = area if i == 0 else rect.merge(area)
	var own := _cells(decor_name, field)
	var count := 0
	for other: Vector2i in _free:
		var point := FightFigure.cell_to_board(other)
		if own.has(other) or point.y >= foot.y:
			continue
		var figure := Rect2(point - Vector2(FightDecor.FIGURE_SIZE.x / 2.0, FightDecor.FIGURE_SIZE.y), FightDecor.FIGURE_SIZE)
		if rect.intersection(figure).get_area() > figure.get_area() * 0.6:
			count += 100 if _start.has(other) else 1
	return count


# --- Wände und Boden ---------------------------------------------------------------------------------------------------

func _decorate_walls() -> void:
	var numbers := _object_numbers()
	var fields := numbers.keys()
	fields.sort()
	var last := {}   # Name ohne Seite → letztes Feld, damit sich nichts drängt
	for field: Vector2i in fields:
		var left: bool = numbers[field] in FightDecor.WALL_LEFT
		if not left and not numbers[field] in FightDecor.WALL_RIGHT or _rng.randi_range(1, 100) > FightDecor.WALL_SHARE:
			continue
		if not _reach.has(field + (Vector2i(0, -1) if left else Vector2i(1, 0))):
			continue   # diese Seite sieht keiner
		if _doors.has(field) or not FightDecor.walls().get(_styled.get(field, ""), {"ornaments": true}).ornaments:
			continue
		var choices: Array = _choices("wall").filter(func(decor_name: String) -> bool:
			var base := decor_name.trim_suffix("_q")
			var other: Vector2i = last.get(base, Vector2i(99, 99))
			return decor_name.ends_with("_q") != left and maxi(absi(other.x - field.x), absi(other.y - field.y)) >= 3)
		if choices.is_empty():
			continue
		var chosen := _weighted(choices)
		last[chosen.trim_suffix("_q")] = field
		_out.append({"name": chosen, "x": field.x, "y": field.y, "removed": []})


func _add_flat() -> void:
	var choices := _choices("flat")
	if choices.is_empty() or _open.is_empty():
		return
	var used := _flat_used.duplicate()
	if choices.has("summoning_circle"):
		choices.erase("summoning_circle")
		_add_circle(used)
	var count := {}
	for i in _rng.randi_range(4, 9):
		if choices.is_empty():
			return
		var field := _open[_rng.randi_range(0, _open.size() - 1)]
		if used.has(field) or not _free.has(field):
			continue
		used[field] = true
		var chosen := _weighted(choices)
		count[chosen] = int(count.get(chosen, 0)) + 1
		if count[chosen] >= 3:
			choices.erase(chosen)
		_out.append({"name": chosen, "x": field.x, "y": field.y, "removed": []})


## Der Beschwörungskreis braucht 3 × 3 freie Felder; er hält niemanden auf
func _add_circle(used: Dictionary) -> void:
	for i in TRIES:
		var field := _open[_rng.randi_range(0, _open.size() - 1)]
		var area: Array[Vector2i] = []
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				area.append(field + Vector2i(dx, dy))
		if area.all(func(cell: Vector2i) -> bool: return _free.has(cell) and not used.has(cell)):
			for cell in area:
				used[cell] = true
			_out.append({"name": "summoning_circle", "x": field.x, "y": field.y, "removed": []})
			return


# --- Auswahl -----------------------------------------------------------------------------------------------------------

func _by_theme(decor_name: String) -> bool:
	return FightDecor.data()[decor_name].themes.any(func(theme: String) -> bool: return _themes.has(theme))


## Was zu Ort oder Gegnern passt
func _choices(group: String) -> Array:
	var out: Array = []
	for decor_name: String in FightDecor.of_class(group):
		if _winter and decor_name in NOT_IN_SNOW:
			continue
		var entry: Dictionary = FightDecor.data()[decor_name]
		if _by_theme(decor_name):
			out.append(decor_name)
		elif entry.enemies.any(func(figure: String) -> bool: return _figures.has(figure)):
			# zu den Gegnern: Zelte nur im Freien, Schreibtische nur drinnen
			var side: bool = entry.themes.is_empty() or entry.themes.any(func(theme: String) -> bool:
				return (theme in FightDecor.OUTDOORS) == _outdoors)
			if side and not (entry.themes.is_empty() and _outdoors):
				out.append(decor_name)
	return out


func _weighted(choices: Array) -> String:
	var total := 0.0
	for decor_name: String in choices:
		total += float(FightDecor.data()[decor_name].weight)
	var roll := _rng.randf() * total
	for decor_name: String in choices:
		roll -= float(FightDecor.data()[decor_name].weight)
		if roll <= 0.0:
			return decor_name
	return choices.back()


func _some_of(choices: Array, count: int) -> Array:
	var left := choices.duplicate()
	var out: Array = []
	while out.size() < count and not left.is_empty():
		var chosen := _weighted(left)
		out.append(chosen)
		left.erase(chosen)
	return out


## Alle Felder, die von `from` aus erreichbar sind (Wasser gilt als begehbar)
func _start_group(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var open: Array[Vector2i] = [from]
	while not open.is_empty():
		var field: Vector2i = open.pop_back()
		for step in NEIGHBOURS:
			if _free.has(field + step) and not seen.has(field + step):
				seen[field + step] = true
				open.append(field + step)
	return seen
