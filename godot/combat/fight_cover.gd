class_name FightCover
extends RefCounted
## Große Gegner (`FightEnemy.covers_others`) werden halb durchsichtig, solange sie eine lebende Figur dahinter verdecken.
## Verglichen werden die Bilder selbst (jedes zweite Pixel), nicht die Felder: Erst wenn ein spürbarer Teil der anderen
## Figur unter dem großen Körper liegt, blendet er sich weich ab.

## Deckkraft, solange jemand verdeckt ist, und Änderung je Sekunde
const ALPHA := 0.5
const SPEED := 3.0
## Ab diesem Anteil verdeckter Pixel zählt eine Figur als verdeckt
const COVERED := 0.12
const SAMPLE := 2

## Bild → BitMap der gezeichneten Pixel
static var _masks := {}
## Sammelbild → sein Bild im Speicher (`_image`)
static var _sheets := {}
## Großer Gegner → [Schlüssel der letzten Lage, verdeckt er jemanden]
var _last := {}


func update(battlefield: FightScene, delta: float) -> void:
	for node in battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy == null or not enemy.visible or enemy.appear_round > 0 or not enemy.covers_others():
			continue
		var goal := ALPHA if covers_someone(battlefield, enemy) else 1.0
		if enemy.self_modulate.a != goal:
			enemy.self_modulate.a = move_toward(enemy.self_modulate.a, goal, SPEED * delta)


## Liegt eine lebende Figur, die weiter hinten steht, spürbar unter dem Bild von `large`?
func covers_someone(battlefield: FightScene, large: FightFigure) -> bool:
	var own := area(large)
	var behind: Array[FightFigure] = []
	var key: Array = [large.animation, large.frame, large.position]
	for other in battlefield.figures_on_board():
		if other != large and other.position.y < large.position.y and area(other).intersects(own):
			behind.append(other)
			key.append_array([other, other.animation, other.frame, other.position])
	var last: Array = _last.get(large, [])
	if not last.is_empty() and last[0] == key:
		return last[1]
	var covered := behind.any(func(other: FightFigure) -> bool: return _share(large, other) >= COVERED)
	_last[large] = [key, covered]
	return covered


## Anteil der Figur `other`, der unter dem Bild von `large` liegt (0–1)
func _share(large: FightFigure, other: FightFigure) -> float:
	var front := mask(large)
	var back := mask(other)
	if front == null or back == null:
		return 0.0
	var shift := Vector2i((area(other).position - area(large).position).round())
	var size := back.get_size()
	var bounds := Rect2i(Vector2i.ZERO, front.get_size())
	var drawn := 0
	var hidden := 0
	for y in range(0, size.y, SAMPLE):
		for x in range(0, size.x, SAMPLE):
			if not back.get_bit(x, y):
				continue
			drawn += 1
			var at := Vector2i(x, y) + shift
			if bounds.has_point(at) and front.get_bitv(at):
				hidden += 1
	return float(hidden) / drawn if drawn > 0 else 0.0


static func _texture(figure: FightFigure) -> Texture2D:
	var frames := figure.sprite_frames
	if frames == null or not frames.has_animation(figure.animation) or figure.frame >= frames.get_frame_count(figure.animation):
		return null
	return frames.get_frame_texture(figure.animation, figure.frame)


## Lage des gezeichneten Bildes auf dem Brett (ohne den Rand eines Atlasbilds)
static func area(figure: FightFigure) -> Rect2:
	var texture := _texture(figure)
	if texture == null:
		return Rect2()
	var atlas := texture as AtlasTexture
	if atlas == null:
		return Rect2(figure.position + figure.offset, texture.get_size())
	return Rect2(figure.position + figure.offset + atlas.margin.position, atlas.region.size)


## Bild der Textur; ein Sammelbild (tools/figuren_bogen.py) kommt nur einmal von der Grafikkarte
static func _image(texture: Texture2D) -> Image:
	var part := texture as AtlasTexture
	if part == null or part.atlas == null or part.region.size == part.atlas.get_size():
		return texture.get_image()
	if not _sheets.has(part.atlas):
		var sheet := part.atlas.get_image()
		if sheet != null and sheet.is_compressed():
			sheet.decompress()
		_sheets[part.atlas] = sheet
	var whole: Image = _sheets[part.atlas]
	return whole.get_region(Rect2i(part.region)) if whole != null else null


static func mask(figure: FightFigure) -> BitMap:
	var texture := _texture(figure)
	if texture == null:
		return null
	if not _masks.has(texture):
		var bits: BitMap = null
		var image := _image(texture)
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			bits = BitMap.new()
			bits.create_from_image_alpha(image, 0.5)
		_masks[texture] = bits
	return _masks[texture]
