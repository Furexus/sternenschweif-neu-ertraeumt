@tool
class_name TravelPartyMarker
extends Node2D
## Figur der Gruppe auf der Weltkarte: unterwegs ein kleines Quadrat mit dunklem Rand (eigene Grafik), wenn
## die Gruppe steht, der rote Kreis des Originals (CIRCLE.NVF, Bilder 16 bis 12 rückwärts in Schleife,
## `tools/reiseleiste_godot.py`). Ohne exportierte Bilder bleibt es beim Quadrat.

## Bilder des Kreises (in dieser Reihenfolge)
const CIRCLE_PATH := "res://assets/nlt/ui/travel/circle/%03d.png"
const CIRCLE_FRAMES: Array[int] = [16, 15, 14, 13, 12]
## Mitte des Kreises im Bild (16 × 16, vom Punkt in Bild 16 bis zum großen Ring in Bild 12)
const CIRCLE_CENTER := Vector2(7, 7)

@export var color := Color(1.0, 0.85, 0.2)
@export var outline := Color(0.1, 0.05, 0.0)
## Sekunden je Bild des Kreises (Vermutung, das Tempo des Originals ist nicht nachgelesen)
@export var circle_frame_seconds := 0.12

## Die Gruppe steht (Kreis statt Quadrat); `TravelMode` setzt das
var standing := false:
	set(value):
		if standing != value:
			standing = value
			queue_redraw()

var _circle: Array[Texture2D] = []
var _frame := 0
var _time := 0.0


func _ready() -> void:
	for index in CIRCLE_FRAMES:
		var path := CIRCLE_PATH % index
		if ResourceLoader.exists(path):
			_circle.append(load(path))


func _process(delta: float) -> void:
	if not standing or _circle.is_empty():
		return
	_time += delta
	if _time >= circle_frame_seconds:
		_time = fmod(_time, circle_frame_seconds)
		_frame = (_frame + 1) % _circle.size()
		queue_redraw()


func _draw() -> void:
	if standing and not _circle.is_empty():
		var texture := _circle[_frame]
		draw_texture(texture, -CIRCLE_CENTER)
		return
	draw_rect(Rect2(-2, -2, 5, 5), outline)
	draw_rect(Rect2(-1, -1, 3, 3), color)
