@tool
class_name PopupOption
extends Button
## Menüpunkt im Popup-Fenster des Originals (Kampfmenü, Ereignisse): Kästchen, Text und optional
## rechtsbündige weitere Spalten (im LTX-Text nach '~', z. B. die BP-Kosten "(3)", oder per Code
## `columns`, z. B. ZfW und AE eines Zaubers). Unter der Maus wird der Text weiß und das Kästchen
## grün (Farben im Theme, Kästchen hier). Der Text kommt aus einer Original-LTX-Datei oder
## `own_text` und wird nicht in der Szene gespeichert. Ein Tooltip (`tooltip_text`) bricht um.

@export var text_file := "FIGHT":
	set(value):
		text_file = value
		refresh()
@export var text_index := -1:
	set(value):
		text_index = value
		refresh()
## Eigener Text statt eines Originaltexts (für neue Menüpunkte); '~' trennt die zweite Spalte ab
@export var own_text := "":
	set(value):
		own_text = value
		refresh()
@export var hover_icon: Texture2D

## Weitere Spalten rechts (statt der Spalte nach '~'); ihre Breiten setzt die Liste
## (`column_widths`), damit die Spalten aller Zeilen untereinander stehen
var columns := PackedStringArray():
	set(value):
		columns = value
		queue_redraw()
var column_widths := PackedFloat32Array():
	set(value):
		column_widths = value
		queue_redraw()

const COLUMN_GAP := 6.0
const TOOLTIP_WIDTH := 200.0

var _normal_icon: Texture2D
var _column := ""


func _validate_property(property: Dictionary) -> void:
	if property.name == "text":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_normal_icon = icon
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func refresh() -> void:
	var raw := own_text if not own_text.is_empty() else NltTexts.text(text_file, text_index)
	var parts := raw.split("~")
	text = parts[0]
	_column = parts[1] if parts.size() > 1 else ""
	queue_redraw()


## Alle Spalten rechts vom Text
func all_columns() -> PackedStringArray:
	if not columns.is_empty():
		return columns
	return PackedStringArray([_column]) if not _column.is_empty() else PackedStringArray()


func _set_hover(hovered: bool) -> void:
	if not disabled and hover_icon != null:
		icon = hover_icon if hovered else _normal_icon


func _draw() -> void:
	var cells := all_columns()
	if cells.is_empty():
		return
	var font := get_theme_font("font")
	var font_size := get_theme_font_size("font_size")
	var color := get_theme_color("font_color")
	if disabled:
		color = get_theme_color("font_disabled_color")
	elif is_hovered():
		color = get_theme_color("font_hover_color")
	var baseline := font.get_ascent(font_size) + (size.y - font.get_height(font_size)) / 2
	var right := size.x
	for i in range(cells.size() - 1, -1, -1):
		var width := font.get_string_size(cells[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, Vector2(right - width, baseline), cells[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		var column := column_widths[i] if i < column_widths.size() else width
		right -= column + COLUMN_GAP


## Tooltip mit Zeilenumbruch (die Godot-Vorgabe bricht nicht um)
func _make_custom_tooltip(for_text: String) -> Object:
	# Ohne Text kein Tooltip-Fenster
	if for_text.strip_edges().is_empty():
		return null
	var label := Label.new()
	label.text = for_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = TOOLTIP_WIDTH
	label.theme_type_variation = &"TooltipLabel"
	return label
