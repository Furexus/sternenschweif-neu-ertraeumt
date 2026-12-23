@tool
class_name TravelEventMarker
extends Marker2D
## Ein Reiseereignis auf der Weltkarte: Punktereignis an einer Kreuzung (`junction`), Abschnittsereignis
## auf einer Route (`section`, Anteile `fractions` von der Anfangskreuzung aus) oder Zufallsereignis
## (`random`: je Routenpunkt mit der Chance seines Start-Knotens; ein Marker je zugeordneter Strecke) oder
## Lager-Nachtereignis (`camp`: nächtlicher Besucher, wenn die Gruppe an dieser Strecke lagert; läuft im Lager,
## nicht unterwegs).
## Die Lage wird berechnet, nicht gezeichnet: Im Editor verschoben, rastet der Marker auf die
## nächste Kreuzung (bis `SNAP_JUNCTION` Pixel) oder die nächste Route ein.

## Fangradius einer Kreuzung in Pixeln
const SNAP_JUNCTION := 4.0
## So weit (Pixel) darf die gespeicherte Lage von der berechneten abweichen, ohne neu einzurasten
const MOVE_TOLERANCE := 0.5

## Ereignis in den Editor-Dateien („reise.A12“, „punkt.P7“) und seine Datei (leer: aus dem
## Ereigniskatalog gesucht, `TravelPlaces.event_path`)
@export var event_id := ""
@export_file("*.devt") var event_file := ""
## Kreuzungs-ID (Punktereignis) bzw. −1
@export var junction := -1
## Abschnitt (Abschnittsereignis) bzw. −1
@export var section := -1
## Anteile entlang der Route, an denen das Ereignis läuft (Original: ½ bzw. 1/30, 29/30, Ende), für den Startwert des
## Abschnitts; unterwegs gelten die Anteile des laufenden Auslösers (`TravelRoute.fractions_for`)
@export var fractions := PackedFloat32Array()
## Läuft bei einem Auslöser ab 50 zusätzlich auf halber Strecke (Phase Mitte): Zweige, die im Original nie erreicht
## werden (A110, A138; `docs/regeln/ABWEICHUNGEN_DSA2.md` F71)
@export var middle_too := false
## Zufallsereignis der Strecke statt festem Ereignis
@export var random := false
## Eigenes festes Ereignis (A97, `reise_eigene.devt`): läuft bei jedem Durchgang an seinen eigenen `fractions`,
## unabhängig vom Auslöser des Abschnitts (SECTION Byte 8); ob es etwas tut, entscheidet das Ereignis selbst
@export var fixed := false
## Lager-Nachtereignis der Strecke (läuft im Lager, `CampMode`)
@export var camp := false

var _snapping := false


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and not _snapping and _moved_away():
		snap()


## Weicht die Lage um mehr als `MOVE_TOLERANCE` von der aus den Daten ab? (Nur dann rastet der Marker
## neu ein; beim Laden und Speichern der Szene bleiben die Daten unberührt.)
func _moved_away() -> bool:
	var world_map := _world_map()
	if world_map == null:
		return false
	var expected := position
	if junction >= 0 and world_map.junction(junction) != null:
		expected = world_map.junction(junction).position
	elif world_map.route(section) != null and not fractions.is_empty():
		expected = world_map.route(section).point_at(fractions[0])
	else:
		return true
	return position.distance_to(expected) > MOVE_TOLERANCE


## Auf die nächste Kreuzung bzw. Route der Weltkarte setzen und `junction`/`section`/`fractions`
## danach richten (nur im Editor nötig; die Daten bestimmen die Lage)
func snap() -> void:
	var world_map := _world_map()
	if world_map == null:
		return
	_snapping = true
	var nearest_junction: TravelJunction = null
	for candidate in world_map.junctions():
		if candidate.position.distance_to(position) <= SNAP_JUNCTION and (nearest_junction == null
				or candidate.position.distance_to(position) < nearest_junction.position.distance_to(position)):
			nearest_junction = candidate
	if nearest_junction != null:
		junction = nearest_junction.id
		section = -1
		fractions = PackedFloat32Array()
		_move_to(nearest_junction.position)
	else:
		var best_route: TravelRoute = null
		var best: Array = [0.0, INF]
		for route in world_map.routes():
			var found := route.nearest_fraction(position)
			if found[1] < best[1]:
				best = found
				best_route = route
		if best_route != null:
			junction = -1
			section = best_route.section
			if fractions.is_empty():
				fractions = PackedFloat32Array([best[0]])
			else:
				fractions[0] = best[0]
			_move_to(best_route.point_at(best[0]))
	_snapping = false


## Lage aus den Daten (Kreuzung bzw. erster Anteil der Route)
func place_on(world_map: WorldMap) -> void:
	_snapping = true
	if junction >= 0 and world_map.junction(junction) != null:
		_move_to(world_map.junction(junction).position)
	elif world_map.route(section) != null:
		_move_to(world_map.route(section).point_at(fractions[0] if not fractions.is_empty() else 0.5))
	_snapping = false


## Nur bei echter Änderung setzen: die Transform-Meldung kommt verzögert und löst sonst erneut aus
func _move_to(target: Vector2) -> void:
	if not position.is_equal_approx(target):
		position = target


## Datei des Ereignisses
func event_path() -> String:
	return event_file if not event_file.is_empty() else TravelPlaces.event_path(event_id)


## Kurzname für Beschriftungen („A12“, „P7“)
func label() -> String:
	var short := event_id.get_slice(".", 1) if "." in event_id else event_id
	if camp:
		return "L:" + short
	return "Z:" + short if random else short


func _world_map() -> WorldMap:
	var node := get_parent()
	while node != null and not node is WorldMap:
		node = node.get_parent()
	return node as WorldMap
