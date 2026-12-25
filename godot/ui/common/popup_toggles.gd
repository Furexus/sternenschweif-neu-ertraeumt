class_name PopupToggles
extends NinePatchRect
## Fenster mit Kippschaltern (Nutzerwünsche 25.12.2026): was die Helden im Computerkampf dürfen, was der Computer beim Stufenaufstieg
## verteilt. Rechtsklick und Esc brechen ab.

signal answered(start: bool)

const TOGGLE_ON := preload("res://assets/eigen/ui/options/toggle_on.png")
const TOGGLE_OFF := preload("res://assets/eigen/ui/options/toggle_off.png")


func _ready() -> void:
	ModalShield.guard(self)
	%Start.pressed.connect(answered.emit.bind(true))
	%Cancel.pressed.connect(answered.emit.bind(false))
	%Margin.minimum_size_changed.connect(_fit)


## `entries`: [{key, text, tooltip, on}]. Liefert {key: an?}, leer = abgebrochen
func ask(title: String, entries: Array, start_text: String) -> Dictionary:
	%Title.text = title
	%Start.own_text = start_text
	for entry: Dictionary in entries:
		var toggle := CheckButton.new()
		toggle.name = entry.key
		toggle.text = entry.text
		toggle.tooltip_text = entry.tooltip
		toggle.button_pressed = entry.on
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		toggle.add_theme_icon_override(&"checked", TOGGLE_ON)
		toggle.add_theme_icon_override(&"unchecked", TOGGLE_OFF)
		%Toggles.add_child(toggle)
	show()
	_fit.call_deferred()
	var start: bool = await answered
	hide()
	var result := {}
	if start:
		for entry: Dictionary in entries:
			result[entry.key] = toggle_of(entry.key).button_pressed
	return result


func toggle_of(key: String) -> CheckButton:
	return %Toggles.get_node_or_null(key)


func _fit() -> void:
	size = %Margin.get_combined_minimum_size().max(custom_minimum_size)


func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(false)
