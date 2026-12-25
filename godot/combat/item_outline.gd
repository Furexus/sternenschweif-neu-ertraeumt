class_name ItemOutline
extends Node2D
## Umrandung eines Bilds auf dem Kampfbrett (A125): pulsiert leicht, unter der Maus ist sie weiß. Liegt als Kind hinter dem Bild und
## zeichnet dessen Form um je ein Pixel versetzt in einer Farbe.

const SHADER := preload("res://combat/item_outline.gdshader")
const COLOR_DIM := Color(0.86, 0.70, 0.24, 0.25)
const COLOR_BRIGHT := Color(1.0, 0.87, 0.42, 0.65)
const PULSE_SECONDS := 1.6
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

## Felder des Gegenstands bzw. des Toten (`FightLoot.hover`)
var fields: Array[Vector2i] = []
var highlighted := false
var _owner: Node2D
var _time := 0.0


static func around(owner: Node2D) -> ItemOutline:
	var outline := ItemOutline.new()
	outline.name = "Outline"
	outline._owner = owner
	outline.show_behind_parent = true
	outline.material = ShaderMaterial.new()
	(outline.material as ShaderMaterial).shader = SHADER
	owner.add_child(outline)
	return outline


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var texture: Texture2D
	var offset := Vector2.ZERO
	var flipped := false
	if _owner is Sprite2D:
		texture = (_owner as Sprite2D).texture
		offset = (_owner as Sprite2D).offset
	elif _owner is AnimatedSprite2D:
		var figure := _owner as AnimatedSprite2D
		if figure.sprite_frames != null and figure.sprite_frames.has_animation(figure.animation):
			texture = figure.sprite_frames.get_frame_texture(figure.animation, figure.frame)
		offset = figure.offset
		flipped = figure.flip_h
		(material as ShaderMaterial).set_shader_parameter(&"waterline", FightWaterline.SURFACE if FightWaterline.depth(figure) > 0.0 else 1000.0)
	if texture == null:
		return
	var color := Color.WHITE if highlighted else COLOR_DIM.lerp(COLOR_BRIGHT, 0.5 - 0.5 * cos(_time * TAU / PULSE_SECONDS))
	var rect := Rect2(offset, texture.get_size())
	if flipped:
		rect.size.x = -rect.size.x
	for side in SIDES:
		draw_texture_rect(texture, Rect2(rect.position + side, rect.size), false, color)
