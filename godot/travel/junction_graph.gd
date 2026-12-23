class_name JunctionGraph
extends RefCounted
## Das Wegenetz als Graph, gebaut aus den `TravelRoute`s einer `WorldMap` (`docs/regeln/REISE.md`
## §2–§3): Ausgänge je Kreuzung und Richtung, Halteregel, Weg bis zum nächsten Halt und kürzester
## bekannter Weg (Routenplanung).

## Orte ohne Durchlauf (neben allen IDs bis `LAST_PLACE_ID`): Sumpf-Kreuzung 44 und Lowangen-Burgruine 103
const STOP_IDS: PackedInt32Array = [44, 103]
const LAST_PLACE_ID := 32


## Ein Ausgang einer Kreuzung: die Route, die Richtung, in der sie die Kreuzung verlässt, die
## Kreuzung am anderen Ende und ob die Route dabei rückwärts (vom Ende zum Anfang) gelaufen wird
class Exit:
	var route: TravelRoute
	var direction := 0
	var target := 0
	var backwards := false


## Kreuzungs-ID → Ausgänge
var _exits: Dictionary[int, Array] = {}


func _init(routes: Array[TravelRoute]) -> void:
	for route in routes:
		_add_exit(route.from_junction, route, route.dir_from, route.to_junction, false)
		_add_exit(route.to_junction, route, route.dir_to, route.from_junction, true)


## Alle Ausgänge der Kreuzung
func exits(junction: int) -> Array[Exit]:
	var result: Array[Exit] = []
	result.assign(_exits.get(junction, []))
	return result


## Mögliche Richtungen als Bitmaske (Bit = 1 << Richtung, wie POINT Byte 2)
func directions(junction: int) -> int:
	var mask := 0
	for exit: Exit in _exits.get(junction, []):
		mask |= 1 << exit.direction
	return mask


## Der Ausgang in Richtung `direction` (null = keiner)
func exit_towards(junction: int, direction: int) -> Exit:
	for exit: Exit in _exits.get(junction, []):
		if exit.direction == direction:
			return exit
	return null


## Hält die Gruppe hier? Durchgangskreuzungen mit genau zwei Richtungen werden ohne Halt
## durchlaufen, außer an Orten (ID ≤ 32, 44, 103)
func is_stop(junction: int) -> bool:
	var count := 0
	for direction in 8:
		count += (directions(junction) >> direction) & 1
	return count != 2 or junction <= LAST_PLACE_ID or junction in STOP_IDS


## Ausgänge vom Ausgang `first` bis zum nächsten Halt (Durchgangskreuzungen nehmen den anderen Ausgang)
func until_stop(first: Exit) -> Array[Exit]:
	var result: Array[Exit] = [first]
	var current := first
	while not is_stop(current.target) and result.size() <= _exits.size():
		var next: Exit = null
		for exit: Exit in _exits[current.target]:
			if exit.route != current.route:
				next = exit
		if next == null:
			break
		result.append(next)
		current = next
	return result


## Kürzester Weg (nach Spiellänge) von `from` zu einer der Kreuzungen `targets` nur über Routen, für
## die `usable` (func(route: TravelRoute) -> bool) wahr ist; leer = kein Weg bzw. schon am Ziel
func shortest_path(from: int, targets: PackedInt32Array, usable: Callable) -> Array[Exit]:
	var distance: Dictionary[int, int] = {from: 0}
	var came_by: Dictionary[int, Exit] = {}
	var open: Array[int] = [from]
	var done: Dictionary[int, bool] = {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if distance[open[i]] < distance[open[best]]:
				best = i
		var junction := open[best]
		open.remove_at(best)
		if done.has(junction):
			continue
		done[junction] = true
		if junction in targets:
			return _path_to(junction, came_by)
		for exit: Exit in _exits.get(junction, []):
			if done.has(exit.target) or not usable.call(exit.route):
				continue
			var length := distance[junction] + maxi(exit.route.length, 1)
			if length < distance.get(exit.target, 1 << 30):
				distance[exit.target] = length
				came_by[exit.target] = exit
				open.append(exit.target)
	return []


func _path_to(junction: int, came_by: Dictionary[int, Exit]) -> Array[Exit]:
	var path: Array[Exit] = []
	while came_by.has(junction):
		var exit := came_by[junction]
		path.push_front(exit)
		junction = exit.route.other_end(exit.target)
	return path


func _add_exit(junction: int, route: TravelRoute, direction: int, target: int, backwards: bool) -> void:
	var exit := Exit.new()
	exit.route = route
	exit.direction = direction
	exit.target = target
	exit.backwards = backwards
	if not _exits.has(junction):
		_exits[junction] = []
	_exits[junction].append(exit)
