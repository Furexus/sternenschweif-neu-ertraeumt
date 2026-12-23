class_name HoverTooltip
extends Control
## Tooltip im Stil der Popup-Fenster (9-Patch-Rahmen, Inneres etwas gedämpft wie im Optionsmenü), für Bildschirme,
## die ihre Bedienfelder selbst verfolgen (Inventar). `show_text()` zeigt ihn nach `delay` Sekunden an der Maus,
## `hide_text()` nimmt ihn weg. Mit `Settings.tooltips` = false bleibt er aus. Der Text darf BBCode enthalten.

const FRAME := "res://assets/nlt/ui/popup/popup_frame.png"
const FONT := "res://assets/nlt/ui/fonts/font_nvf.fnt"
## Rand des Rahmens bis zum Marmor-Inneren: links, oben (position) und rechts, unten (size), in Pixeln von `FRAME`; nur
## dieses Innere wird gedämpft
const BORDER := Rect2i(13, 13, 13, 10)
## Eckstücke des Rahmens (Kachelränder des 9-Patch), gleiche Reihenfolge
const CORNERS := Rect2i(14, 14, 14, 10)
## Abstand des Textes vom Marmorrand
const PADDING := Vector2i(3, 2)

## Gilt der Schalter `Settings.tooltips`? Aus, wo ein eigener Schalter entscheidet (Symbole der 3D-Ansicht:
## `Settings.icon_tooltips`)
@export var follow_setting := true
## Wartezeit, bis der Tooltip erscheint
@export var delay := 0.45
## Breite des Textes (der Rahmen kommt dazu)
@export var text_width := 210
## Abstand zur Maus
@export var offset := Vector2(10, 12)
## Dämpfung über dem marmorierten Inneren des Rahmens (weniger Kontrast, Text besser lesbar)
@export var shade := Color(0.16, 0.08, 0.03, 0.62)
@export var text_color := Color(1, 0.88, 0.72)

var _frame := NinePatchRect.new()
var _shade := ColorRect.new()
var _label := RichTextLabel.new()
var _timer := Timer.new()
var _pending := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	visible = false
	_frame.texture = load(FRAME) if ResourceLoader.exists(FRAME) else null
	# Kachelränder = die Eckstücke des Rahmens (oben, links, rechts 14, unten 10 Pixel); kleiner würde ein Eckpixel ins
	# gekachelte Randstück rutschen und an jeder Naht einen Strich zeichnen
	_frame.patch_margin_left = CORNERS.position.x
	_frame.patch_margin_top = CORNERS.position.y
	_frame.patch_margin_right = CORNERS.size.x
	_frame.patch_margin_bottom = CORNERS.size.y
	_frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	_frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	_shade.color = shade
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(FONT):
		_label.add_theme_font_override(&"normal_font", load(FONT))
		_label.add_theme_font_size_override(&"normal_font_size", 8)
	_label.add_theme_color_override(&"default_color", text_color)
	_label.add_theme_constant_override(&"line_separation", 1)
	add_child(_label)
	_timer.one_shot = true
	_timer.timeout.connect(_appear)
	add_child(_timer)


## Nach der Wartezeit `text` zeigen; derselbe Text bleibt einfach stehen (die Maus bewegt sich im selben Feld)
func show_text(text: String) -> void:
	if follow_setting and not Settings.tooltips or text.strip_edges().is_empty():
		hide_text()
		return
	if text == _pending and (visible or not _timer.is_stopped()):
		if visible:
			_label.text = text
		return
	_pending = text
	visible = false
	_timer.start(delay)


## Der Text, der gerade steht oder gleich erscheint ("" ohne)
func pending_text() -> String:
	return _pending


func hide_text() -> void:
	_pending = ""
	_timer.stop()
	visible = false


func _appear() -> void:
	_label.text = _pending
	_label.custom_minimum_size = Vector2.ZERO
	_label.size = Vector2(text_width, 0)
	_label.position = Vector2(BORDER.position + PADDING)
	await get_tree().process_frame
	if _pending.is_empty():
		return
	# Breite an den Text anpassen (kurze Tooltips werden schmal), dann die Höhe nach dem neuen Umbruch messen
	var width := mini(text_width, ceili(_label.get_content_width()) + 2)
	_label.size = Vector2(width, 0)
	await get_tree().process_frame
	if _pending.is_empty():
		return
	_label.size = Vector2(width, _label.get_content_height())
	size = _label.size + Vector2(BORDER.position + BORDER.size + PADDING * 2)
	_frame.size = size
	_shade.position = Vector2(BORDER.position)
	_shade.size = size - Vector2(BORDER.position + BORDER.size)
	var screen := get_viewport_rect().size
	var mouse := get_viewport().get_mouse_position()
	var at := mouse + offset
	if at.x + size.x > screen.x:
		at.x = mouse.x - offset.x - size.x
	if at.y + size.y > screen.y:
		at.y = mouse.y - offset.y - size.y
	position = at.clamp(Vector2.ZERO, (screen - size).max(Vector2.ZERO))
	visible = true
