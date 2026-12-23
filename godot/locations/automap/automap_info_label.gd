extends Label
## Zeigt die INF-Beschriftung des in der Automap markierten Feldes direkt
## darueber an (leer, wenn das Feld keine hat). Steuert Text, Position und
## Sichtbarkeit komplett selbst - automap.gd kennt dieses Label nicht,
## sondern sendet nur sein "marker_changed"-Signal (siehe dort) mit
## dem Bildschirmrechteck des markierten Feldes.

## Automap-Knoten (CanvasLayer), dessen Markierungssignal wir abonnieren.
@export var automap_path: NodePath = ^"../.."
## Abstand zwischen Feld-Oberkante und Textunterkante, in Pixeln.
@export var field_distance: float = 2.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 4)
	visible = false
	var automap: Node = get_node_or_null(automap_path)
	if automap == null:
		push_warning("InfoLabel: Automap unter %s nicht gefunden." % automap_path)
		return
	automap.marker_changed.connect(_marker_changed)


func _marker_changed(is_active: bool, _field: Vector2i, field_rect: Rect2, info: String) -> void:
	text = info
	visible = is_active and info != ""
	if not visible:
		return
	reset_size()   # noetig, damit size unten die aktuelle Textbreite hat
	position = Vector2(
		field_rect.position.x + field_rect.size.x * 0.5 - size.x * 0.5,
		field_rect.position.y - size.y - field_distance)
