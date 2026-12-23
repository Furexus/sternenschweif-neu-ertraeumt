class_name GrabCursor
extends Node
## Mauszeiger „Gegenstand aufheben“ (A125): eine offene Hand, die über einem Gegenstand zugreift

const FRAMES := preload("res://assets/eigen/fight/ground/hand.png")
const FRAME_SIZE := 17
## Reihenfolge der Bilder beim Greifen
const GRAB: Array[int] = [0, 1, 2, 3, 3, 2, 1]
const FRAME_SECONDS := 0.12
const BASE_HEIGHT := 360.0

var active := false:
	set(value):
		if active != value:
			active = value
			_time = 0.0
			_show(0 if value else -1)
var grabbing := false:
	set(value):
		if grabbing != value:
			grabbing = value
			_time = 0.0
var _time := 0.0
var _shown := -1
var _factor := 0
var _textures: Array[ImageTexture] = []


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	_show(GRAB[int(_time / FRAME_SECONDS) % GRAB.size()] if grabbing else 0)


func _exit_tree() -> void:
	active = false


func _show(index: int) -> void:
	if index == _shown:
		return
	_shown = index
	if index < 0:
		Input.set_custom_mouse_cursor(null)
		return
	var factor := maxi(1, roundi(float(DisplayServer.window_get_size().y) / BASE_HEIGHT))
	if factor != _factor:
		_factor = factor
		_textures.clear()
		for i in ceili(FRAMES.get_width() / float(FRAME_SIZE)):
			var image := FRAMES.get_image().get_region(Rect2i(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE))
			image.resize(FRAME_SIZE * factor, FRAME_SIZE * factor, Image.INTERPOLATE_NEAREST)
			_textures.append(ImageTexture.create_from_image(image))
	Input.set_custom_mouse_cursor(_textures[index], Input.CURSOR_ARROW, Vector2(FRAME_SIZE, FRAME_SIZE) * factor / 2.0)
