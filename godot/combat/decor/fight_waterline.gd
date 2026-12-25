class_name FightWaterline
extends Node2D
## Eine Figur im Tiefen (`FightTerrain.update`): Sie sinkt bis zum Bauch ins Feld ein – ihr Bild rutscht nach unten, und was unter
## der Wasserlinie (`SURFACE`) liegt, ist nicht zu sehen (`FigureHull`, `waterline`). Gezeichnet werden hier nur die Kräusel dort,
## wo der Körper eintaucht. Reine Anzeige.

const NODE := "Waterline"
## Wasserlinie: so viele Pixel unter dem Fußpunkt, etwa in der Feldmitte
const SURFACE := 2.0
## So viel der Figur steckt im Wasser, höchstens aber `MAX_DEPTH` Pixel
const SHARE := 0.5
const MAX_DEPTH := 22.0
## Pixel je Sekunde beim Ein- und Auftauchen
const SPEED := 70.0
const WATER := [Color(0.08, 0.20, 0.38), Color(0.58, 0.78, 0.90)]
const BOG := [Color(0.09, 0.14, 0.05), Color(0.34, 0.40, 0.18)]

var _figure: FightFigure
var _wet := false
var _depth := 0.0
var _colors: Array = WATER
var _time := 0.0
## Bild → sein sichtbarer Bereich; [Bild, Zeile] → erste und letzte deckende Spalte
static var _used := {}
static var _rows := {}


static func show_on(figure: FightFigure, kind: FightGround.Kind) -> void:
	var line := figure.get_node_or_null(NODE) as FightWaterline
	var wet := kind in FightGround.DEEP   # `kind` ist NONE, wo Eis trägt
	if line == null:
		if not wet:
			return
		line = FightWaterline.new()
		line.name = NODE
		line._figure = figure
		figure.add_child(line)
	line._wet = wet
	if wet:
		line._colors = BOG if kind == FightGround.Kind.SWAMP else WATER


## Wie viele Pixel tief steckt die Figur gerade im Wasser?
static func depth(figure: Node) -> float:
	var line := figure.get_node_or_null(NODE) as FightWaterline
	return roundf(line._depth) if line != null else 0.0


func _process(delta: float) -> void:
	_time += delta
	var frames := _figure.sprite_frames as IsoFigure
	var image := _image()
	if frames == null or image == null:
		return
	var goal := 0.0
	if _wet:
		var used := _used_rect(image)
		goal = SURFACE + minf(roundf(used.size.y * SHARE), MAX_DEPTH) - (used.end.y + frames.origin.y)
	_depth = move_toward(_depth, maxf(goal, 0.0), SPEED * delta)
	visible = _depth > 0.0
	_figure.offset = frames.origin + Vector2(0, roundf(_depth))
	if visible or _figure.material != null:
		FigureHull.of(_figure).set_shader_parameter(&"waterline", SURFACE if visible else 1000.0)
	queue_redraw()


func _image() -> Texture2D:
	var frames := _figure.sprite_frames
	if frames == null or not frames.has_animation(_figure.animation) or frames.get_frame_count(_figure.animation) == 0:
		return null
	return frames.get_frame_texture(_figure.animation, mini(_figure.frame, frames.get_frame_count(_figure.animation) - 1))


static func _pixels(image: Texture2D) -> Image:
	var pixels := image.get_image()
	if pixels.is_compressed():
		pixels.decompress()
	return pixels


## Rand eines Atlasbilds: Sein Bild kommt ohne ihn
static func _margin(image: Texture2D) -> Vector2:
	return (image as AtlasTexture).margin.position if image is AtlasTexture else Vector2.ZERO


static func _used_rect(image: Texture2D) -> Rect2:
	if not _used.has(image):
		var rect := Rect2(_pixels(image).get_used_rect())
		_used[image] = Rect2(rect.position + _margin(image), rect.size)
	return _used[image]


## Erste und letzte deckende Spalte in Bildzeile `row` (x > y: keine)
static func _span(image: Texture2D, row: int) -> Vector2i:
	var key := [image, row]
	if not _rows.has(key):
		var pixels := _pixels(image)
		var margin := Vector2i(_margin(image))
		var out := Vector2i(1, 0)
		var y := row - margin.y
		if y >= 0 and y < pixels.get_height():
			for x in pixels.get_width():
				if pixels.get_pixel(x, y).a > 0.5:
					out = Vector2i(x, x) if out.x > out.y else Vector2i(out.x, x)
			out += Vector2i(margin.x, margin.x) if out.x <= out.y else Vector2i.ZERO
		_rows[key] = out
	return _rows[key]


## Dunkler Saum, wo der Körper ins Wasser geht, und zwei helle Kräusel, die sich langsam entfernen
func _draw() -> void:
	var image := _image()
	if image == null:
		return
	var span := _span(image, int(SURFACE - _figure.offset.y) - 1)
	if span.x > span.y:
		return
	var left := span.x + _figure.offset.x
	var width := span.y - span.x + 1.0
	var step := int(_time * 4.0) % 3
	draw_rect(Rect2(left, SURFACE, width, 1), _colors[0])
	var bright: Color = _colors[1]
	draw_rect(Rect2(left - 2, SURFACE, 2, 1), bright)
	draw_rect(Rect2(left + width, SURFACE, 2, 1), bright)
	bright.a = 0.75 - 0.2 * step
	draw_rect(Rect2(left - 2 - step, SURFACE + 1, 2, 1), bright)
	draw_rect(Rect2(left + width + step, SURFACE + 1, 2, 1), bright)
	draw_rect(Rect2(left + 1 - step, SURFACE + 2 + (step >> 1), width - 2 + 2 * step, 1), bright)
