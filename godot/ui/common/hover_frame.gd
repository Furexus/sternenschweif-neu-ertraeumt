class_name HoverFrame
extends Control
## Pulsierende Umrandung eines Bedienfelds unter der Maus (Inventar, 11.11.2026): ein Rechteck in `color`, dessen
## Deckkraft langsam zwischen 0 und 1 wechselt. Der Bildschirm setzt es mit `frame()` auf das Feld und nimmt es mit
## `clear()` weg; es fängt selbst keine Maus ab.

## Farbe der Umrandung (Gelb der Hervorhebungen)
@export var color := Color("f2d926")
## Breite der Linie in Pixeln
@export var line_width := 1
## Abstand nach außen um das Feld
@export var grow := 1
## Dauer eines Pulses (hell → dunkel → hell) in Sekunden
@export var period := 1.2

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	visible = false


## Um `rect` (in Bildschirmkoordinaten des CanvasLayers) legen; ein neues Feld beginnt hell
func frame(rect: Rect2) -> void:
	var grown := rect.grow(grow)
	if visible and grown.is_equal_approx(Rect2(position, size)):
		return
	position = grown.position
	size = grown.size
	if not visible:
		_time = 0.0
	visible = true
	queue_redraw()


func clear() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var alpha := 0.5 + 0.5 * cos(_time * TAU / maxf(period, 0.05))
	var line := color
	line.a *= alpha
	var w := float(line_width)
	draw_rect(Rect2(0, 0, size.x, w), line)
	draw_rect(Rect2(0, size.y - w, size.x, w), line)
	draw_rect(Rect2(0, w, w, size.y - 2 * w), line)
	draw_rect(Rect2(size.x - w, w, w, size.y - 2 * w), line)
