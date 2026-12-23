extends Label
## Zeigt die X/Y-Koordinaten des in der Automap markierten Feldes oben
## links im Bild an. Steuert Text, Sichtbarkeit und Aussehen komplett
## selbst - automap.gd kennt dieses Label nicht, sondern sendet nur sein
## "marker_changed"-Signal (siehe dort).

## Automap-Knoten (CanvasLayer), dessen Markierungssignal wir abonnieren.
@export var automap_path: NodePath = ^"../.."
## Feste Position oben links im Bild (die Ebene, ueber die die Karte
## selbst zentriert/gezoomt wird, betrifft dieses Label nicht - es haengt
## direkt am Rahmen).
@export var position_in_image: Vector2 = Vector2(16.0, 16.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 4)
	position = position_in_image
	visible = false
	var automap: Node = get_node_or_null(automap_path)
	if automap == null:
		push_warning("KoordinatenLabel: Automap unter %s nicht gefunden." % automap_path)
		return
	automap.marker_changed.connect(_marker_changed)


func _marker_changed(is_active: bool, field: Vector2i, _field_rect: Rect2, _info: String) -> void:
	visible = is_active
	if is_active:
		text = "X: %d  Y: %d" % [field.x, field.y]
