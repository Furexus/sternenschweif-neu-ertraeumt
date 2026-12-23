class_name MarqueeLabel
extends Control
## Eine Textzeile (BBCode) auf fester Breite: passt sie nicht, fährt sie langsam nach links, bis das Ende sichtbar
## ist, bleibt kurz stehen, kehrt an den Anfang zurück und beginnt von vorn (Inventar: gewählter Gegenstand).

## Pixel je Sekunde beim Fahren
@export var speed := 18.0
## Pause am Anfang und am Ende (Sekunden)
@export var pause := 1.2
@export var font: Font
@export var font_size := 16
@export var color := Color.WHITE

var _label := RichTextLabel.new()
var _tween: Tween
var _text := ""


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font != null:
		_label.add_theme_font_override(&"normal_font", font)
	_label.add_theme_font_size_override(&"normal_font_size", font_size)
	_label.add_theme_color_override(&"default_color", color)
	add_child(_label)


## Text setzen (BBCode); derselbe Text läuft ungestört weiter
func set_text(text: String) -> void:
	if text == _text:
		return
	_text = text
	if _tween != null:
		_tween.kill()
	_label.text = text
	_label.position = Vector2.ZERO
	await get_tree().process_frame
	if _text != text:
		return
	var width := _label.get_content_width()
	_label.size = Vector2(width + 2, size.y)
	var overflow := width - size.x
	if overflow <= 0:
		return
	var travel := overflow / maxf(speed, 1.0)
	_tween = create_tween().set_loops()
	_tween.tween_interval(pause)
	_tween.tween_property(_label, "position:x", -overflow, travel)
	_tween.tween_interval(pause)
	_tween.tween_property(_label, "position:x", 0.0, travel * 0.5)


func get_text() -> String:
	return _text
