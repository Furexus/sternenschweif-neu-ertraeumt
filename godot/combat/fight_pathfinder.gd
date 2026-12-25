class_name FightPathfinder
extends RefCounted
## Wegsuche auf dem Kampfbrett wie im Original (docs/regeln/KAMPF.md 10.3): Breitensuche in den
## vier Brettrichtungen (±x, ±y = SO, NW, NO, SW), keine Diagonalen, jedes Feld kostet einen BP.
## Unter den kürzesten Wegen gewinnt der mit den wenigsten Richtungswechseln – das Original zählt
## sie und nimmt den Weg mit den wenigsten. Gerade Strecken laufen dadurch als
## Doppelschritte statt im Zickzack.
##
## Begehbar sind die übergebenen Felder ohne die Felder anderer Figuren. Die Suche geht einmal
## vom Startfeld über das ganze Brett; `path_to` liest danach nur noch ab.
##
## Mit `water` und `plunge` zählt der Schritt vom Land ins Wasser so viel wie `plunge` Felder Umweg: Der Weg führt nur dann
## hindurch, wenn es trocken deutlich länger dauert (oder gar nicht geht). Felder in `rough` (dünnes Eis) zählen doppelt. Ohne all
## das ist es die reine Breitensuche.

const STEPS := FightFigure.STEPS

var _from: Vector2i
## Feld → Abstand vom Start (mit den Zuschlägen fürs Wasser)
var _distance := {}
var _water := {}
var _plunge := 0
var _rough := {}
## Vector3i(x, y, Richtung des letzten Schritts) → wenigste Richtungswechsel bis dorthin
var _turns := {}


func _init(walkable: Array[Vector2i], occupied: Array[Vector2i], from: Vector2i, water: Array[Vector2i] = [], plunge := 0,
		rough: Array[Vector2i] = []) -> void:
	_from = from
	for field in rough:
		_rough[field] = true
	_plunge = plunge
	for field in water:
		_water[field] = true
	var free := {}
	for field in walkable:
		free[field] = true
	for field in occupied:
		free.erase(field)
	# Breitensuche: Abstände und die Reihenfolge, in der die Felder erreicht werden. `waves[n]`: Felder mit Abstand n
	_distance[from] = 0
	var order: Array[Vector2i] = []
	var waves := {0: [from]}
	var done := {}
	var distance := 0
	while not waves.is_empty():
		for field: Vector2i in waves.get(distance, []):
			if done.has(field):
				continue
			done[field] = true
			order.append(field)
			for step in STEPS:
				var next: Vector2i = field + step
				var reached := distance + _cost(field, next)
				if free.has(next) and reached < _distance.get(next, 1 << 30):
					_distance[next] = reached
					waves.get_or_add(reached, []).append(next)
		waves.erase(distance)
		distance += 1
	# Richtungswechsel entlang der kürzesten Wege, in Reihenfolge der Breitensuche
	for field in order.slice(1):
		for dir in STEPS.size():
			var before: Vector2i = field - STEPS[dir]
			if not _distance.has(before) or _distance[before] + _cost(before, field) != _distance[field]:
				continue
			var turns := 0 if before == from else _fewest_turns(before, dir)
			var key := Vector3i(field.x, field.y, dir)
			if turns < _turns.get(key, 1 << 30):
				_turns[key] = turns


## Ein Schritt kostet 1, vom Land ins Wasser dazu den Zuschlag
func _cost(from: Vector2i, to: Vector2i) -> int:
	return 1 + (_plunge if _water.has(to) and not _water.has(from) else 0) + int(_rough.has(to))


## Weg zu `to` ohne das Startfeld; leer, wenn `to` nicht erreichbar ist
func path_to(to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if to == _from or not _distance.has(to):
		return path
	var field := to
	var dir := _best_dir(field)
	while field != _from:
		path.push_front(field)
		var before: Vector2i = field - STEPS[dir]
		if before != _from:
			dir = _best_dir_before(before, dir)
		field = before
	return path


## Weg über den Brettrand auf das Feld `outside` (nicht begehbar, z. B. außerhalb des Bretts) zur
## Flucht: zum erreichbaren Nachbarfeld mit dem kürzesten Weg, dann hinaus; leer, wenn keines angrenzt
func path_out_to(outside: Vector2i) -> Array[Vector2i]:
	var best := Vector2i(-1, -1)
	for step in STEPS:
		var next: Vector2i = outside + step
		if _distance.has(next) and (best.x < 0 or _distance[next] < _distance[best]):
			best = next
	var path: Array[Vector2i] = []
	if best.x < 0 or _distance.has(outside):
		return path
	path = path_to(best)
	path.append(outside)
	return path


## Schritte vom Start bis `field` (mit den Zuschlägen fürs Wasser), −1 = nicht erreichbar
func distance_to(field: Vector2i) -> int:
	return _distance.get(field, -1)


## Wenigste Richtungswechsel auf einem kürzesten Weg bis `field` (0 für den Start)
func turns_to(field: Vector2i) -> int:
	if field == _from:
		return 0
	var best := _best_dir(field)
	return _turns[Vector3i(field.x, field.y, best)] if best >= 0 else -1


## Unter `candidates` das erreichbare Feld mit dem kürzesten Weg, bei Gleichstand dem mit den
## wenigsten Richtungswechseln; (−1, −1), wenn keines erreichbar ist
func nearest(candidates: Array[Vector2i]) -> Vector2i:
	var best := Vector2i(-1, -1)
	for field in candidates:
		if not _distance.has(field):
			continue
		if best.x < 0 or _distance[field] < _distance[best] \
				or (_distance[field] == _distance[best] and turns_to(field) < turns_to(best)):
			best = field
	return best


## Wenigste Wechsel bis `field`, wenn der nächste Schritt in Richtung `dir` geht
func _fewest_turns(field: Vector2i, dir: int) -> int:
	var best := 1 << 30
	for d in STEPS.size():
		var key := Vector3i(field.x, field.y, d)
		if _turns.has(key):
			best = mini(best, _turns[key] + int(d != dir))
	return best


func _best_dir(field: Vector2i) -> int:
	var best := -1
	for d in STEPS.size():
		var key := Vector3i(field.x, field.y, d)
		if _turns.has(key) and (best < 0 or _turns[key] < _turns[Vector3i(field.x, field.y, best)]):
			best = d
	return best


## Richtung, mit der man `field` erreicht, wenn es danach in Richtung `next_dir` weitergeht
func _best_dir_before(field: Vector2i, next_dir: int) -> int:
	var best := -1
	var best_turns := 1 << 30
	for d in STEPS.size():
		var key := Vector3i(field.x, field.y, d)
		if _turns.has(key) and _turns[key] + int(d != next_dir) < best_turns:
			best = d
			best_turns = _turns[key] + int(d != next_dir)
	return best
