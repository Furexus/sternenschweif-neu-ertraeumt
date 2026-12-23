class_name FightGroundPlanner
extends RefCounted
## Verteilt Wasser und Wege auf ein Kampfbrett (`FightDecorPlanner`): Flüsse und Wege schlängeln sich quer über das Brett,
## Teiche und Sumpflöcher liegen mittendrin. Kein Startplatz liegt im Wasser, und alle Startplätze bleiben trockenen
## Fußes verbunden – über eine Furt, wenn ein Fluss dazwischenliegt.

const NEIGHBOURS := FightDecorPlanner.NEIGHBOURS
const WATER := FightGround.Kind.WATER
## Chancen in Prozent
const RIVER := {"river_meadow": 45, "forest": 18, "steppe": 12, "mountain": 18, "swamp": 10}
const POND := {"river_meadow": 25, "forest": 12, "steppe": 8, "mountain": 10, "cave": 40, "mine": 15}
const BOG := {"swamp": 65}
const DIRT := {"road": 40, "forest": 12, "steppe": 12, "river_meadow": 12, "camp": 20, "graveyard": 60}
const COBBLES := {"town": 50, "market": 50}
## So weit müssen Anfang und Ende auseinanderliegen
const LENGTH := 9

var _planner: FightDecorPlanner
var _rng: RandomNumberGenerator
var _kinds := {}   # Feld → FightGround.Kind


func _init(planner: FightDecorPlanner) -> void:
	_planner = planner
	_rng = planner._rng


func run() -> void:
	if _chance(COBBLES):
		_way(FightGround.Kind.COBBLES)
	elif _chance(DIRT):
		_way(FightGround.Kind.DIRT)
	if _planner.dry:
		pass   # A129: nur Wege, kein Wasser
	elif _chance(RIVER):
		_river()
	elif _chance(POND):
		_pond(WATER, _rng.randf_range(1.6, 3.0))
	if not _planner.dry and _chance(BOG):
		for i in _rng.randi_range(2, 4):
			_pond(FightGround.Kind.SWAMP, _rng.randf_range(1.1, 2.2))
	for ground_name: String in FightGround.NAMES:
		var fields: Array = []
		for field: Vector2i in _kinds:
			if _kinds[field] == FightGround.NAMES[ground_name]:
				fields.append([field.x, field.y])
				_planner._flat_used[field] = true
		if not fields.is_empty():
			fields.sort()
			_planner._out.append({"name": ground_name, "x": fields[0][0], "y": fields[0][1], "removed": [], "fields": fields})


func _chance(table: Dictionary) -> bool:
	var best := 0
	for theme in _planner._themes:
		best = maxi(best, table.get(theme, 0))
	return best > 0 and _rng.randi_range(1, 100) <= best


# --- Bänder quer über das Brett ----------------------------------------------------------------------------------------

func _way(kind: FightGround.Kind) -> void:
	for field in _wide(_line(_planner._reach)):
		_kinds[field] = kind


func _river() -> void:
	var allowed := {}
	for field: Vector2i in _planner._reach:
		if _dry_shore(field):
			allowed[field] = true
	for i in 4:
		var line := _line(allowed)
		if line.is_empty():
			continue
		var before := _kinds.duplicate()
		var wide := _wide(line, allowed)
		for field in wide:
			_kinds[field] = FightGround.Kind.FORD if before.has(field) else WATER
		if is_connected_dry():
			return
		# Furten: zwei Felder breit quer durch den Fluss
		var cuts := range(1, line.size() - 2)
		for k in range(cuts.size() - 1, 0, -1):
			var other := _rng.randi_range(0, k)
			var swap: int = cuts[k]
			cuts[k] = cuts[other]
			cuts[other] = swap
		for cut: int in cuts:
			var ford := {}
			for field in wide:
				var along := _nearest(line, field)
				if along == cut or along == cut + 1:
					ford[field] = true
			for field: Vector2i in ford:
				_kinds[field] = FightGround.Kind.FORD
			if is_connected_dry():
				return
			for field: Vector2i in ford:
				_kinds[field] = FightGround.Kind.FORD if before.has(field) else WATER
		_kinds = before


func _nearest(line: Array[Vector2i], field: Vector2i) -> int:
	var best := 0
	for i in line.size():
		if line[i].distance_squared_to(field) < line[best].distance_squared_to(field):
			best = i
	return best


## Geschlängelter Weg zwischen zwei Rändern des sichtbaren Bretts über `allowed`; leer, wenn es keinen langen gibt
func _line(allowed: Dictionary) -> Array[Vector2i]:
	var ends: Array[Vector2i] = []
	for field in _planner._open:
		if allowed.has(field) and _at_rim(field):
			ends.append(field)
	if ends.size() < 2:
		return []
	var weight := {}
	for field: Vector2i in allowed:
		weight[field] = _rng.randf_range(1.0, 4.0) + (3.0 if _at_rim(field) else 0.0)
	for i in 8:
		var from := ends[_rng.randi_range(0, ends.size() - 1)]
		var far := ends.filter(func(field: Vector2i) -> bool: return (field - from).length() >= LENGTH)
		if far.is_empty():
			continue
		var line := _cheapest(from, far[_rng.randi_range(0, far.size() - 1)], weight)
		if not line.is_empty():
			return line
	return []


## Rand des Bretts oder des Bildausschnitts
func _at_rim(field: Vector2i) -> bool:
	return NEIGHBOURS.any(func(step: Vector2i) -> bool:
		return not _board().has(field + step) or not FightDecor.SCREEN.has_point(FightFigure.cell_to_board(field + step) + FightDecor.BOARD_OFFSET))


var _board_fields := {}

func _board() -> Dictionary:
	if _board_fields.is_empty():
		for field in _planner._scene.board_fields():
			_board_fields[field] = true
	return _board_fields


func _cheapest(from: Vector2i, to: Vector2i, weight: Dictionary) -> Array[Vector2i]:
	var cost := {from: 0.0}
	var before := {}
	var open: Array = [[0.0, from]]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if open[i][0] < open[best][0]:
				best = i
		var entry: Array = open.pop_at(best)
		var field: Vector2i = entry[1]
		if field == to:
			break
		if entry[0] > cost[field]:
			continue
		for step in NEIGHBOURS:
			var next := field + step
			if not weight.has(next):
				continue
			var total: float = cost[field] + weight[next]
			if total < cost.get(next, INF):
				cost[next] = total
				before[next] = field
				open.append([total, next])
	var line: Array[Vector2i] = []
	if not before.has(to):
		return line
	var at := to
	while at != from:
		line.push_front(at)
		at = before[at]
	line.push_front(from)
	return line


## Das Band: die Linie und daneben je ein Feld nach +x und +y, wo Platz ist
func _wide(line: Array[Vector2i], allowed: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = line.duplicate()
	for field in line:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next := field + step
			if not out.has(next) and _planner._free.has(next) and (allowed.is_empty() or allowed.has(next)):
				out.append(next)
	return out


# --- Teiche ------------------------------------------------------------------------------------------------------------

func _pond(kind: FightGround.Kind, radius: float) -> void:
	for i in 12:
		if _planner._open.is_empty():
			return
		var middle := _planner._open[_rng.randi_range(0, _planner._open.size() - 1)]
		var stretch := _rng.randf_range(0.75, 1.35)
		var fields: Array[Vector2i] = []
		for x in range(-4, 5):
			for y in range(-4, 5):
				var field := middle + Vector2i(x, y)
				if Vector2(x * stretch, y / stretch).length() <= radius + _rng.randf_range(-0.25, 0.25) and _planner._reach.has(field) \
						and _dry_shore(field) and not _kinds.has(field):
					fields.append(field)
		if fields.size() < radius * radius * 2.0:
			continue
		for field in fields:
			_kinds[field] = kind
		if is_connected_dry():
			return
		for field in fields:
			_kinds.erase(field)


# --- Regeln ------------------------------------------------------------------------------------------------------------

## Kein Startplatz auf dem Feld oder daneben
func _dry_shore(field: Vector2i) -> bool:
	if _planner._start.has(field) or not _planner._free.has(field):
		return false
	return NEIGHBOURS.all(func(step: Vector2i) -> bool: return not _planner._start.has(field + step))


## Kommt man trocken von jedem Startplatz zu jedem anderen?
func is_connected_dry() -> bool:
	if not _kinds.values().any(func(kind: int) -> bool: return kind in FightGround.DEEP):
		return true
	var starts: Array = _planner._start.keys().filter(func(field: Vector2i) -> bool: return _planner._free.has(field))
	if starts.is_empty():
		return true
	var seen := {starts[0]: true}
	var open: Array[Vector2i] = [starts[0]]
	while not open.is_empty():
		var field: Vector2i = open.pop_back()
		for step in NEIGHBOURS:
			var next := field + step
			if _planner._free.has(next) and not seen.has(next) and not _kinds.get(next, FightGround.Kind.NONE) in FightGround.DEEP:
				seen[next] = true
				open.append(next)
	var before := _planner._start_group(starts[0])
	return starts.all(func(field: Vector2i) -> bool: return seen.has(field) or not before.has(field))
