@tool
class_name LifeBar
extends Range
## Senkrechter Energie-Balken neben dem Portrait (wie im Original): füllt sich von unten. Der
## LE-Balken nimmt die Farbe nach Füllstand aus `colors` (voll grün, bei sehr wenig LE rot); ohne
## `colors` gilt immer `fill_color` (AE-Balken: rot).

@export var colors: Gradient:
	set(value):
		colors = value
		queue_redraw()
@export var background := Color.BLACK
@export var fill_color := Color.GREEN:
	set(value):
		fill_color = value
		queue_redraw()


func _ready() -> void:
	changed.connect(queue_redraw)
	value_changed.connect(func(_v: float) -> void: queue_redraw())


## Wert setzen; ohne Maximum (z. B. AE eines Nichtzauberers) bleibt der Balken leer
func show_value(current: int, maximum: int) -> void:
	max_value = maxi(1, maximum)
	value = clampi(current, 0, maxi(1, maximum)) if maximum > 0 else 0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background)
	var inner := Rect2(Vector2.ONE, size - Vector2(2, 2))
	var height := roundf(inner.size.y * ratio)
	var color := colors.sample(ratio) if colors != null else fill_color
	draw_rect(Rect2(inner.position.x, inner.end.y - height, inner.size.x, height), color)
