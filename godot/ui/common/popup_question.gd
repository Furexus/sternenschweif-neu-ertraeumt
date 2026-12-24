class_name PopupQuestion
extends NinePatchRect
## Ja/Nein-Frage im Popup-Fenster des Originals (POPUP.NVF). Wiederverwendbar, z. B. „Willst Du
## fliehen?“ im Kampf. `ask()` zeigt die Frage und liefert die Antwort; Rechtsklick heißt Nein.

signal answered(yes: bool)


func _ready() -> void:
	ModalShield.guard(self)
	%Yes.pressed.connect(answered.emit.bind(true))
	%No.pressed.connect(answered.emit.bind(false))


## Frage aus einer LTX-Datei (`text_file`, `text_index`) stellen und auf die Antwort warten
func ask(text_file: String, text_index: int) -> bool:
	%Question.text = NltTexts.bbcode(NltTexts.text(text_file, text_index))
	show()
	var yes: bool = await answered
	hide()
	return yes


## Frage mit eigenem Text (kein Originaltext) stellen und auf die Antwort warten
func ask_text(question: String) -> bool:
	%Question.text = NltTexts.bbcode(question)
	show()
	var yes: bool = await answered
	hide()
	return yes


## Rechtsklick oder Esc (irgendwo auf dem Bildschirm) heißt Nein
func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(false)
