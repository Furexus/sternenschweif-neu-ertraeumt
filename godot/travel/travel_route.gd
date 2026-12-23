@tool
class_name TravelRoute
extends Line2D
## Ein Abschnitt des Wegenetzes (SECTION.DAT, `docs/regeln/REISE.md` §2): Linie von Kreuzung
## `from_junction` nach `to_junction`. Erster und letzter Punkt liegen auf den Kreuzungen.
##
## Die Länge (`length`) ist die Spiellänge des Originals in 1000 Wegeinheiten und hängt nicht an der
## Pixellänge der Linie (Faktor 0,45–1,5). Die Reise setzt die Figur deshalb nach dem Anteil
## Fortschritt/Länge auf die Linie (`point_at`); so stimmen Dauer und Ereignispunkte mit dem Original.

## Landschaft (SECTION Byte 4); wählt Zufallsbegegnungen, Lagergefechte und das Landschaftsbild
enum Landscape { STEPPE, FOREST, RIVER_MEADOW, SWAMP, MOUNTAINS, MOUNTAIN_VALLEY, WATER_BOAT, WATER_FERRY }
## Namen der Landschaften in den Editor-Dateien (Bedingung und Weiche `landscape`, Start-Knoten `landscapes`)
const LANDSCAPE_IDS: PackedStringArray = ["steppe", "forest", "river_meadow", "swamp", "mountains", "mountain_valley",
	"water_boat", "water_ferry"]
## Straßentyp (SECTION Byte 5); bestimmt den Wegfaktor des Tempos
enum Street { IMPERIAL_ROAD, SMALL_ROAD, GOOD_ROAD, FIELD_PATH, GOOD_PATH, MEDIUM_PATH, BAD_PATH,
	VERY_BAD_PATH, RIVER }

## Abschnittsnummer (Index in SECTION.DAT = Routennummer = Abschnittsereignis A n); eigene Wege ab 1000
@export var section := -1
## Kreuzungs-IDs am Anfang und am Ende
@export var from_junction := 0
@export var to_junction := 0
## Himmelsrichtung 0 = N … 7 = NW, mit der die Route die Anfangskreuzung verlässt bzw. die
## Endkreuzung erreicht (von der Endkreuzung aus gesehen: die Richtung, in die man sie verlässt)
@export_range(0, 7) var dir_from := 0
@export_range(0, 7) var dir_to := 0
@export var landscape := Landscape.STEPPE
@export var street := Street.IMPERIAL_ROAD
## Spiellänge in 1000 Wegeinheiten (SECTION Byte 6)
@export var length := 0
## Verfolger-Annäherung mit dem Salamanderstein (SECTION Byte 7, `REISE.md` §5)
@export var pursuer_step := 0
## Auslöser des Abschnittsereignisses (SECTION Byte 8): 0 = Zufallsbegegnungen, 1–49 = einmal auf
## halber Strecke, ab 50 = bei 1/30, 29/30 und am Ende
@export var event_trigger := 0
## Zu Spielbeginn bekannt (SECTION Byte 9); im Spiel bekannt gewordene stehen im Weltzustand
@export var known_at_start := false

## Pixellängen bis zu jedem Punkt (Zwischenspeicher, wird bei geänderten Punkten neu berechnet)
var _lengths := PackedFloat32Array()
var _cached_points := PackedVector2Array()


## Die Kreuzung am anderen Ende
func other_end(junction: int) -> int:
	return to_junction if junction == from_junction else from_junction


## Richtung, in der die Route `junction` verlässt
func direction_at(junction: int) -> int:
	return dir_from if junction == from_junction else dir_to


## Anteile entlang der Route, an denen das Abschnittsereignis läuft (`event_trigger` = Startwert)
func event_fractions() -> PackedFloat32Array:
	return fractions_for(event_trigger)


## Anteile für den Auslöser `state` (SECTION Byte 8): 0 = kein Ereignis, 1–49 = halbe Strecke, ab 50 = 1/30, 29/30, Ende
static func fractions_for(state: int) -> PackedFloat32Array:
	if state <= 0:
		return PackedFloat32Array()
	if state < 50:
		return PackedFloat32Array([0.5])
	return PackedFloat32Array([1.0 / 30.0, 29.0 / 30.0, 1.0])


## Laufender Auslöser (SECTION Byte 8) im Weltzustand
func event_state() -> int:
	return GameState.world.flag(WorldState.section_state_name(section))


## Pixellänge der Linie
func pixel_length() -> float:
	_update_lengths()
	return _lengths[-1] if not _lengths.is_empty() else 0.0


## Punkt beim Anteil `fraction` (0 = Anfangs-, 1 = Endkreuzung) entlang der Linie; `from_end` zählt
## von der Endkreuzung aus (Laufrichtung rückwärts)
func point_at(fraction: float, from_end := false) -> Vector2:
	_update_lengths()
	if points.is_empty():
		return Vector2.ZERO
	if from_end:
		fraction = 1.0 - fraction
	var wanted := clampf(fraction, 0.0, 1.0) * _lengths[-1]
	for i in range(1, points.size()):
		if _lengths[i] >= wanted:
			var part := _lengths[i] - _lengths[i - 1]
			var t := 0.0 if part <= 0.0 else (wanted - _lengths[i - 1]) / part
			return points[i - 1].lerp(points[i], t)
	return points[-1]


## Anteil (0–1, von der Anfangskreuzung aus) des Linienpunkts, der `position_local` am nächsten
## liegt, und dessen Abstand in Pixeln: `[anteil, abstand]`
func nearest_fraction(position_local: Vector2) -> Array:
	_update_lengths()
	if points.size() < 2:
		return [0.0, INF]
	var best_distance := INF
	var best_length := 0.0
	for i in range(1, points.size()):
		var closest := Geometry2D.get_closest_point_to_segment(position_local, points[i - 1], points[i])
		var distance := closest.distance_to(position_local)
		if distance < best_distance:
			best_distance = distance
			best_length = _lengths[i - 1] + points[i - 1].distance_to(closest)
	return [best_length / maxf(_lengths[-1], 0.001), best_distance]


func _update_lengths() -> void:
	if _cached_points == points and not _lengths.is_empty():
		return
	_cached_points = points.duplicate()
	_lengths.resize(points.size())
	var total := 0.0
	for i in points.size():
		if i > 0:
			total += points[i - 1].distance_to(points[i])
		_lengths[i] = total
