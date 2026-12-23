@tool
class_name WorldMap
extends Node2D
## Die Weltkarte der Überlandreise (G10.1): Kartenbild, Wege (`TravelRoute` unter `Routes`),
## Kreuzungen (`TravelJunction` unter `Junctions`), Orte (`TravelPlace` unter `Places`) und feste
## Reiseereignisse (`TravelEventMarker` unter `Events`). Erzeugt von `tools/reise_godot.py` nach
## `assets/nlt/travel/world_map.tscn`; dort lassen sich Wege, Orte und Ereignisse im Editor ergänzen.
## Routenkoordinaten sind Szenenkoordinaten (das Kartenbild liegt um seinen Rand verschoben).
##
## Was die Gruppe vom Wegenetz kennt, steht im Weltzustand (`WorldState.travel_known_sections`,
## `travel_known_directions`) zusätzlich zu dem, was zu Spielbeginn bekannt ist.

## Kreuzung mit dem verborgenen Pfad nach Nordwesten (zu Artherion): Die Richtung bleibt unbekannt,
## bis die Gruppe in Gashok vom Elfen gehört hat (`game_artherion_hint_2`, `REISE.md` §2/§3)
const HIDDEN_PATH_JUNCTION := 86
const HIDDEN_PATH_DIRECTION := 7
const HIDDEN_PATH_FLAG := &"game_artherion_hint_2"
## Darstellung im Spiel: bekannte Wege weiß, 1 Pixel breit (im Editor nach Landschaft gefärbt)
const KNOWN_COLOR := Color.WHITE
const LINE_WIDTH := 1.0

## Die Weltkarte für Abfragen außerhalb der Reise (Wegwissen im Lager), einmal geladen, nicht im Baum
static var _shared: WorldMap = null

var _graph: JunctionGraph
var _boat_graph: JunctionGraph
var _routes: Dictionary[int, TravelRoute] = {}
var _junctions: Dictionary[int, TravelJunction] = {}


## Die Weltkarte ohne Reisemodus (null, wenn die erzeugte Szene fehlt)
static func shared() -> WorldMap:
	if _shared == null and ResourceLoader.exists(TravelMode.WORLD_MAP):
		_shared = (load(TravelMode.WORLD_MAP) as PackedScene).instantiate() as WorldMap
	return _shared


func routes() -> Array[TravelRoute]:
	var result: Array[TravelRoute] = []
	result.assign(_children("Routes").filter(func(node: Node) -> bool: return node is TravelRoute))
	return result


func junctions() -> Array[TravelJunction]:
	var result: Array[TravelJunction] = []
	result.assign(_children("Junctions").filter(func(node: Node) -> bool: return node is TravelJunction))
	return result


func places() -> Array[TravelPlace]:
	var result: Array[TravelPlace] = []
	result.assign(_children("Places").filter(func(node: Node) -> bool: return node is TravelPlace))
	return result


func event_markers() -> Array[TravelEventMarker]:
	var result: Array[TravelEventMarker] = []
	result.assign(_children("Events").filter(func(node: Node) -> bool: return node is TravelEventMarker))
	return result


## Route mit der Abschnittsnummer (null = keine)
func route(section: int) -> TravelRoute:
	_index()
	return _routes.get(section)


## Kreuzung mit der ID (null = keine)
func junction(id: int) -> TravelJunction:
	_index()
	return _junctions.get(id)


## Ort, zu dem die Kreuzung gehört (null = keiner)
func place_at(junction_id: int) -> TravelPlace:
	for place in places():
		if junction_id in place.junctions:
			return place
	return null


## Der Graph des Wegenetzes zu Fuß (wird beim ersten Aufruf gebaut; `rebuild` nach Änderungen).
## Ohne die Bootsstrecken (Landschaft Boot, Abschnitte 25–29): Sie liegen neben den Uferwegen, fehlen
## in den Richtungen der Kreuzungen (POINT Byte 2) und werden nur mit dem Boot befahren, das ein
## Punktereignis anlegt (`REISE.md` §4).
func graph() -> JunctionGraph:
	if _graph == null:
		var walking: Array[TravelRoute] = []
		walking.assign(routes().filter(func(travel_route: TravelRoute) -> bool:
			return travel_route.landscape != TravelRoute.Landscape.WATER_BOAT))
		_graph = JunctionGraph.new(walking)
	return _graph


## Der Graph der Bootsstrecken (Landschaft Boot), für die Bootsfahrt
func boat_graph() -> JunctionGraph:
	if _boat_graph == null:
		var boat: Array[TravelRoute] = []
		boat.assign(routes().filter(func(travel_route: TravelRoute) -> bool:
			return travel_route.landscape == TravelRoute.Landscape.WATER_BOAT))
		_boat_graph = JunctionGraph.new(boat)
	return _boat_graph


func rebuild() -> void:
	_graph = null
	_boat_graph = null
	_routes.clear()
	_junctions.clear()


## Kennt die Gruppe die Route?
func is_known(travel_route: TravelRoute) -> bool:
	return travel_route.known_at_start or GameState.world.travel_known_sections.has(travel_route.section)


## Route als bekannt merken (Original: SECTION Byte 9 := 1)
func mark_known(travel_route: TravelRoute) -> void:
	if not travel_route.known_at_start:
		GameState.world.travel_known_sections[travel_route.section] = true


## Kennt die Gruppe die Kreuzung? (ein bekannter Abschnitt führt hin)
func is_junction_known(junction_id: int) -> bool:
	for exit in graph().exits(junction_id):
		if is_known(exit.route):
			return true
	return false


## Bekannte Richtungen der Kreuzung (Bitmaske, POINT Byte 1)
func known_directions(junction_id: int) -> int:
	var start := junction(junction_id).known_directions_at_start if junction(junction_id) != null else 0
	return start | GameState.world.travel_known_directions.get(junction_id, 0)


## Richtungen als bekannt merken (Original beim Erreichen: POINT Byte 1 := Byte 2)
func mark_directions_known(junction_id: int, mask: int) -> void:
	var known := known_directions(junction_id) | mask
	if known != known_directions(junction_id):
		GameState.world.travel_known_directions[junction_id] = known


## Die Gruppe erreicht die Kreuzung: Alle Richtungen werden bekannt (POINT Byte 1 := Byte 2), außer
## dem verborgenen Pfad an Kreuzung 86
func reach_junction(junction_id: int) -> void:
	var mask := graph().directions(junction_id)
	if junction_id == HIDDEN_PATH_JUNCTION and GameState.world.flag(HIDDEN_PATH_FLAG) != 1:
		mask &= ~(1 << HIDDEN_PATH_DIRECTION)
	mark_directions_known(junction_id, mask)
	var place := place_at(junction_id)
	if place != null:
		GameState.world.travel_visited_places[String(place.name)] = true


## Hat die Gruppe den Ort schon besucht (an einer seiner Kreuzungen gestanden)?
static func is_visited(place: TravelPlace) -> bool:
	return GameState.world.travel_visited_places.has(String(place.name))


## Darstellung im Spiel: bekannte Wege weiß und dünn, unbekannte verborgen (`reveal_all`: alle zeigen)
func show_known_routes(reveal_all := false) -> void:
	for travel_route in routes():
		travel_route.default_color = KNOWN_COLOR
		travel_route.width = LINE_WIDTH
		travel_route.antialiased = false
		travel_route.visible = reveal_all or is_known(travel_route)


func _index() -> void:
	if not _routes.is_empty() or not _junctions.is_empty():
		return
	for travel_route in routes():
		_routes[travel_route.section] = travel_route
	for travel_junction in junctions():
		_junctions[travel_junction.id] = travel_junction


func _children(container: String) -> Array[Node]:
	var node := get_node_or_null(container)
	return node.get_children() if node != null else [] as Array[Node]
