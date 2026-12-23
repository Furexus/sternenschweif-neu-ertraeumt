class_name RuleSwitch
extends HBoxContainer
## Eine Regelvariante als Schiebeschalter (Nutzerwunsch 20.11.2026): links das Thema und darunter genau, was bei der
## gewählten Seite geschieht (`RuleOptions.SIDES`, wechselt mit dem Schalter); rechts „DSA2 ◄► Modern“. Knopf links = wie
## im Original (`RuleOptions`-Schalter an), rechts = modern (Regelwerk, behoben oder ergänzt). Die gewählte Seite
## leuchtet, die andere ist gedämpft; der Hinweis (Tooltip) nennt beide Seiten.
## Startbildschirm „Neues Spiel“ und Optionsmenü.

## Gemeldet, wenn der Spieler umschaltet: true = DSA2
signal switched(dsa2: bool)

const KNOB_LEFT := preload("res://assets/eigen/ui/options/rule_dsa2.png")
const KNOB_RIGHT := preload("res://assets/eigen/ui/options/rule_modern.png")
const TEXT_LEFT := "DSA2"  # TR
const TEXT_RIGHT := "Modern"  # TR
const COLOR_ACTIVE := Color(0.949, 0.851, 0.149)
const COLOR_INACTIVE := Color(0.55, 0.47, 0.37)
const COLOR_DESCRIPTION := Color(0.85, 0.75, 0.6)

var option: StringName
var _button := CheckButton.new()
var _left := Label.new()
var _right := Label.new()
var _description := Label.new()
var _sides: Array = []
var _tip_controls: Array[Control] = []


func _init(rule: StringName = &"", title := "") -> void:
	option = rule
	add_theme_constant_override(&"separation", 4)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := Label.new()
	label.text = title if not title.is_empty() else RuleOptions.LABELS.get(rule, String(rule))
	_description.add_theme_color_override(&"font_color", COLOR_DESCRIPTION)
	for line: Label in [label, _description]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		texts.add_child(line)
	add_child(texts)
	_left.text = I18n.t(TEXT_LEFT)
	_right.text = I18n.t(TEXT_RIGHT)
	for side in [_left, _right]:
		side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		side.mouse_filter = Control.MOUSE_FILTER_PASS
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_left.custom_minimum_size.x = 30
	_right.custom_minimum_size.x = 40
	for icon in [&"unchecked", &"unchecked_disabled"]:
		_button.add_theme_icon_override(icon, KNOB_LEFT)
	for icon in [&"checked", &"checked_disabled"]:
		_button.add_theme_icon_override(icon, KNOB_RIGHT)
	_button.focus_mode = Control.FOCUS_NONE
	_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button.toggled.connect(func(modern: bool) -> void:
		_paint()
		switched.emit(not modern))
	add_child(_left)
	add_child(_button)
	add_child(_right)
	_sides = RuleOptions.SIDES.get(rule, [])
	_description.visible = _sides.size() == 2
	_tip_controls = [label, _description, _left, _button, _right]
	_set_tooltip()
	_paint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_set_tooltip()


## Hinweis mit beiden Seiten. Thema, Beschreibung und Seitennamen übersetzen die Labels selbst; der zusammengesetzte
## Hinweis wird aus den übersetzten Teilen gebaut (G17, Texte aus `RuleOptions.SIDES` in der Vorlage)
func _set_tooltip() -> void:
	if _sides.size() != 2:
		return
	tooltip_text = "%s: %s\n%s: %s" % [tr(TEXT_LEFT), tr(_sides[0]), tr(TEXT_RIGHT), tr(_sides[1])]
	for control: Control in _tip_controls:
		control.tooltip_text = tooltip_text


## Ohne Signal stellen (Füllen aus den Einstellungen)
func set_dsa2(dsa2: bool) -> void:
	_button.set_pressed_no_signal(not dsa2)
	_paint()


func is_dsa2() -> bool:
	return not _button.button_pressed


## Wie ein Klick des Spielers (Prüfungen)
func toggle() -> void:
	_button.button_pressed = not _button.button_pressed


## Beschreibung der gewählten Seite
func description() -> String:
	return _description.text


func _paint() -> void:
	if _sides.size() == 2:
		_description.text = _sides[1 if _button.button_pressed else 0]
	_left.add_theme_color_override(&"font_color", COLOR_INACTIVE if _button.button_pressed else COLOR_ACTIVE)
	_right.add_theme_color_override(&"font_color", COLOR_ACTIVE if _button.button_pressed else COLOR_INACTIVE)
