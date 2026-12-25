class_name PopupAutoFight
extends NinePatchRect
## Computerkampf und „Kampf berechnen“: ein Fenster mit Kippschaltern, was die Helden dabei dürfen (Nutzerwunsch 25.12.2026; statt der
## einzelnen Zauberfrage des Originals). Rechtsklick und Esc brechen ab.

signal answered(start: bool)

const TOGGLE_ON := preload("res://assets/eigen/ui/options/toggle_on.png")
const TOGGLE_OFF := preload("res://assets/eigen/ui/options/toggle_off.png")

## Die letzte Wahl gilt als Vorschlag für den nächsten Kampf, bis das Spiel endet
static var last_magic := true
static var last_remedies := true


func _ready() -> void:
	ModalShield.guard(self)
	for toggle: CheckButton in [%Magic, %Remedies]:
		toggle.add_theme_icon_override(&"checked", TOGGLE_ON)
		toggle.add_theme_icon_override(&"unchecked", TOGGLE_OFF)
	%Start.pressed.connect(answered.emit.bind(true))
	%Cancel.pressed.connect(answered.emit.bind(false))
	%Margin.minimum_size_changed.connect(_fit)


## Nur die Schalter zeigen, die es gerade braucht. Liefert {magic, remedies}, leer = abgebrochen
func ask(with_magic: bool, with_remedies: bool) -> Dictionary:
	%Magic.visible = with_magic
	%Remedies.visible = with_remedies
	%Magic.button_pressed = last_magic
	%Remedies.button_pressed = last_remedies
	show()
	_fit.call_deferred()
	var start: bool = await answered
	hide()
	if not start:
		return {}
	if with_magic:
		last_magic = %Magic.button_pressed
	if with_remedies:
		last_remedies = %Remedies.button_pressed
	return {"magic": with_magic and last_magic, "remedies": with_remedies and last_remedies}


func _fit() -> void:
	size = %Margin.get_combined_minimum_size().max(custom_minimum_size)


func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(false)
