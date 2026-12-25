class_name RuleChoice
extends HBoxContainer
## Eine Regelvariante mit mehr als zwei Stufen (`RuleOptions.CHOICES`, z. B. A37 Meister Eolan): links das Thema und
## darunter, was bei der gewählten Stufe geschieht; rechts eine Auswahl der Stufen (kurze Namen). Gegenstück zu
## `RuleSwitch`; Startbildschirm „Neues Spiel“ und Optionsmenü.

## Gemeldet, wenn der Spieler eine Stufe wählt (0 = wie im Original)
signal chosen(index: int)

const COLOR_DESCRIPTION := Color(0.85, 0.75, 0.6)

var option: StringName
var _choice := OptionButton.new()
var _description := Label.new()
var _steps: Array = []
var _tip_controls: Array[Control] = []


func _init(rule: StringName = &"") -> void:
	option = rule
	add_theme_constant_override(&"separation", 4)
	_steps = RuleOptions.CHOICES.get(rule, [])
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := Label.new()
	label.text = RuleOptions.LABELS.get(rule, String(rule))
	_description.add_theme_color_override(&"font_color", COLOR_DESCRIPTION)
	for line: Label in [label, _description]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		texts.add_child(line)
	add_child(texts)
	for step: Array in _steps:
		_choice.add_item(I18n.t(step[0]))
	_choice.focus_mode = Control.FOCUS_NONE
	_choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_choice.item_selected.connect(func(index: int) -> void:
		_paint()
		chosen.emit(index))
	add_child(_choice)
	_tip_controls = [label, _description, _choice]
	_set_tooltip()
	_paint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_set_tooltip()


## Hinweis mit allen Stufen, aus den übersetzten Teilen gebaut (G17; Labels und Auswahl übersetzen sich selbst)
func _set_tooltip() -> void:
	var tip := PackedStringArray()
	for step: Array in _steps:
		tip.append("%s: %s" % [tr(step[0]), tr(step[1])])
	tooltip_text = "\n".join(tip)
	for control: Control in _tip_controls:
		control.tooltip_text = tooltip_text


## Ohne Signal stellen (Füllen aus den Einstellungen)
func set_index(index: int) -> void:
	_choice.select(clampi(index, 0, maxi(0, _steps.size() - 1)))
	_paint()


## Gesperrt, solange der Schalter nicht wirkt (`RuleOptions.is_locked`)
func set_locked(locked: bool) -> void:
	_choice.disabled = locked
	modulate = Color(1, 1, 1, 0.45) if locked else Color.WHITE


func selected_index() -> int:
	return _choice.selected


## Wie eine Wahl des Spielers (Prüfungen)
func choose(index: int) -> void:
	_choice.select(index)
	_choice.item_selected.emit(index)


## Beschreibung der gewählten Stufe
func description() -> String:
	return _description.text


func _paint() -> void:
	if _choice.selected >= 0 and _choice.selected < _steps.size():
		_description.text = _steps[_choice.selected][1]
