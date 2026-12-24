class_name PopupNumber
extends NinePatchRect
## Zahleneingabe im Popup-Fenster des Originals, z. B. „Wie viele
## Lebenspunkte sollen geheilt werden?“. `ask()` liefert die Zahl, `Ui.CANCELLED` bei Rechtsklick oder Esc.

signal answered(value: int)

## Erlaubter Bereich der laufenden Frage
var _minimum := 0
var _maximum := 99


func _ready() -> void:
	ModalShield.guard(self)
	%Input.text_submitted.connect(_on_submitted)
	%Input.text_changed.connect(_on_changed)


## Frage stellen; erlaubt sind ganze Zahlen von `minimum` bis `maximum` (Ziffernzahl danach)
## `preset`: vorgegebene Zahl (markiert, Tippen ersetzt sie), `Ui.CANCELLED` = leer
func ask(question: String, minimum: int, maximum: int, preset := Ui.CANCELLED) -> int:
	%Question.text = NltTexts.bbcode(question)
	%Input.max_length = maxi(str(maximum).length(), str(minimum).length())
	%Input.text = "" if preset == Ui.CANCELLED else str(clampi(preset, minimum, maximum))
	_minimum = minimum
	_maximum = maximum
	show()
	%Input.grab_focus()
	%Input.select_all()
	%Input.caret_column = (%Input.text as String).length()
	var value: int = await answered
	hide()
	return value


## Nur Ziffern stehen lassen (und ein Minus vorn, wenn negative Werte erlaubt sind)
func _on_changed(text: String) -> void:
	var digits := ""
	for character in text:
		if character >= "0" and character <= "9" or (character == "-" and digits.is_empty() and _minimum < 0):
			digits += character
	# Nie über der Obergrenze (z. B. Balsam: nicht mehr als die AE; PT12)
	if digits.is_valid_int() and int(digits) > _maximum:
		digits = str(_maximum)
	if digits != text:
		%Input.text = digits
		%Input.caret_column = digits.length()


func _on_submitted(text: String) -> void:
	if text.is_empty() or text == "-":
		return
	answered.emit(clampi(int(text), _minimum, _maximum))


func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	# Hat das Eingabefeld den Fokus verloren (z. B. ein Klick daneben), holt es ihn mit der nächsten Taste zurück –
	# sonst ging die Eingabe manchmal ins Leere (PT12)
	if event is InputEventKey and event.pressed and not %Input.has_focus():
		%Input.grab_focus()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(Ui.CANCELLED)
