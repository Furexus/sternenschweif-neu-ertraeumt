class_name ScrollPaper
extends TextureRect
## Schriftrolle des Beute- und Eselfachs: Wo das Pergament weggebrannt ist, gehen Klicks hindurch (Heldenpfeil und
## Lebensbalken liegen dort frei)

var _mask := BitMap.new()


func _ready() -> void:
	_mask.create_from_image_alpha(texture.get_image())


func _has_point(point: Vector2) -> bool:
	return has_paper(point)


## Liegt an dieser Stelle (eigene Koordinaten) Pergament?
func has_paper(point: Vector2) -> bool:
	var pixel := Vector2i(point.floor())
	return Rect2i(Vector2i.ZERO, _mask.get_size()).has_point(pixel) and _mask.get_bitv(pixel)
