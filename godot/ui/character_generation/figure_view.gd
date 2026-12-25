class_name FigureView
extends Control
## Zeigt eine Kampffigur im Stehen (Pixel ganzzahlig vergrößert, Fußpunkt unten mittig). `turning`: dreht sich durch die acht
## Blickrichtungen.

const TURN_TIME := 0.22
const RING: Array[String] = ["sw", "s", "se", "e", "ne", "n", "nw", "w"]

@export var zoom := 1
## Abstand des Fußpunkts vom unteren Rand
@export var ground := 14

var figure: IsoFigure = null:
	set(value):
		figure = value
		queue_redraw()
var turning := false:
	set(value):
		turning = value
		_step = 0
		_time = 0.0
		set_process(value)
		queue_redraw()
var _step := 0
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(turning)


func _process(delta: float) -> void:
	_time += delta
	if _time >= TURN_TIME:
		_time = 0.0
		_step = (_step + 1) % RING.size()
		queue_redraw()


func _draw() -> void:
	if figure == null:
		return
	var animation := StringName("stand_" + RING[_step])
	if not figure.has_animation(animation):
		return
	var texture := figure.get_frame_texture(animation, 0)
	var foot := Vector2(floorf(size.x / 2), size.y - ground)
	draw_texture_rect(texture, Rect2(foot + figure.origin * zoom, texture.get_size() * zoom), false)
