class_name TravelDebugLabels
extends Node2D
## Debug-Beschriftung der Weltkarte (G10.4, Befehl `travel labels`): Orte mit Kürzel (gelb), feste
## Reiseereignisse mit Kennung (A12, P7; hellblau, Punkt an der Auslösestelle), Zufallsereignisse je
## Strecke (Z:Steppe …, orange), nächtliche Besucher im Lager (L:Streuner …, grün) und auf Wunsch die
## Kreuzungs-IDs (grau, für `travel <Kreuzung>`). Schrift FONT.NVF in Originalgröße mit Schatten.

const FONT := "res://assets/nlt/ui/fonts/font_nvf.fnt"
const FONT_SIZE := 8
const PLACE_COLOR := Color(1.0, 0.9, 0.2)
const EVENT_COLOR := Color(0.55, 0.9, 1.0)
const RANDOM_COLOR := Color(1.0, 0.6, 0.3)
const CAMP_COLOR := Color(0.5, 1.0, 0.5)
const JUNCTION_COLOR := Color(0.8, 0.8, 0.8)
## Ortsnamen, die keine Eigennamen sind (die Namen kommen aus der erzeugten Weltkarte)
const PLACE_NAMES := {  # TR
	"Hütte am Waldsee": "Hütte am Waldsee",
	"Sümpfe des Vergessens": "Sümpfe des Vergessens",
}

var world_map: WorldMap
var show_places_and_events := false:
	set(value):
		show_places_and_events = value
		queue_redraw()
## Namen der besuchten Orte (Forum D-07, im Spiel immer an; die Debug-Ansicht zeigt stattdessen alle Kürzel)
var show_visited_places := true:
	set(value):
		show_visited_places = value
		queue_redraw()
var show_junctions := false:
	set(value):
		show_junctions = value
		queue_redraw()

var _font: Font


func _ready() -> void:
	_font = load(FONT) if ResourceLoader.exists(FONT) else ThemeDB.fallback_font


func _draw() -> void:
	if world_map == null:
		return
	if show_junctions:
		for junction in world_map.junctions():
			_text(junction.position + Vector2(2, -2), str(junction.id), JUNCTION_COLOR)
	if show_places_and_events:
		for marker in world_map.event_markers():
			var color := CAMP_COLOR if marker.camp else (RANDOM_COLOR if marker.random else EVENT_COLOR)
			draw_rect(Rect2(marker.position.round() - Vector2(1, 1), Vector2(2, 2)), color)
			_text(marker.position + Vector2(2, 8), marker.label(), color)
		for place in world_map.places():
			_text(place.position + Vector2(4, -4), place.abbreviation, PLACE_COLOR)
	elif show_visited_places:
		for place in world_map.places():
			if WorldMap.is_visited(place):
				_text(place.position + Vector2(4, -4), place_name(place), PLACE_COLOR)


## Angezeigter Name eines Orts (übersetzt, wo er kein Eigenname ist)
static func place_name(place: TravelPlace) -> String:
	return I18n.t(PLACE_NAMES[place.display_name]) if PLACE_NAMES.has(place.display_name) else place.display_name


func _text(at: Vector2, text: String, color: Color) -> void:
	var position_px := at.round()
	draw_string(_font, position_px + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK)
	draw_string(_font, position_px, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
