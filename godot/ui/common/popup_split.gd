class_name PopupSplit
extends NinePatchRect
## Stapel teilen im Popup-Fenster: links bleibt liegen, rechts kommt an die Maus. Schieberegler und
## beide Zahlen lassen sich einstellen; Eingabe oder „Teilen“ bestaetigt, Rechtsklick/Esc bricht ab.
## Kein Fenster des Originals (dort teilt man ueber die Zahleneingabe), Wunsch des Nutzers.
## `ask_value` nutzt dasselbe Fenster fuer einen einzelnen Wert (nur das rechte Zahlenfeld), `ask_parts` fuer eine
## Verteilung auf zwei benannte Teile (LE/AE beim Stufenaufstieg, PT49), `ask_amount` fuer die Staerke eines Zaubers mit
## einer Zeile fuer Wirkung und Kosten.

signal answered(taken: int)

var _total := 2
## Bereich des Reglers; beim Teilen 1 bis total - 1
## Beschriftung der Schaltfläche
const TEXT_SET := "Setzen"
const TEXT_CAST := "Zaubern"

var _minimum := 1
var _maximum := 1
## Verhindert, dass sich Regler und Zahlenfelder beim Abgleich gegenseitig neu ausloesen
var _syncing := false
## Beschriftet den eingestellten Wert (`ask_amount`)
var _describe := Callable()


func _ready() -> void:
	ModalShield.guard(self)
	%Slider.value_changed.connect(func(value: float) -> void: _set_taken(int(value)))
	%Left.text_submitted.connect(func(_text: String) -> void: _confirm())
	%Right.text_submitted.connect(func(_text: String) -> void: _confirm())
	%Left.text_changed.connect(func(text: String) -> void: _set_taken(_total - _digits(%Left, text)))
	%Right.text_changed.connect(func(text: String) -> void: _set_taken(_digits(%Right, text)))
	%Split.pressed.connect(_confirm)


## `total` Stueck aufteilen; liefert, wie viele an die Maus kommen (1 bis total − 1), `Ui.CANCELLED` = Abbruch
func ask(title: String, total: int) -> int:
	%Title.text = NltTexts.bbcode(title)
	_total = total
	_set_range(1, total - 1)
	@warning_ignore("integer_division")
	_set_taken(total / 2)
	show()
	%Right.grab_focus()
	var taken: int = await answered
	hide()
	return taken


## Einen Wert von `minimum` bis `maximum` einstellen; liefert ihn, `Ui.CANCELLED` = Abbruch
func ask_value(title: String, minimum: int, maximum: int, value: int, confirm := TEXT_SET) -> int:
	%Title.text = NltTexts.bbcode(title)
	%Left.hide()
	%Split.own_text = confirm
	_set_range(minimum, maximum)
	_set_taken(value)
	show()
	%Right.grab_focus()
	var result: int = await answered
	hide()
	return result


## Staerke eines Zaubers von 1 bis `maximum`: `describe` liefert zum Wert die Zeile mit Wirkung und Kosten; liefert den
## Wert, `Ui.CANCELLED` = Abbruch
func ask_amount(title: String, maximum: int, value: int, describe: Callable) -> int:
	_describe = describe
	%Info.show()
	%Margin.minimum_size_changed.connect(func() -> void: size.y = %Margin.get_combined_minimum_size().y)
	return await ask_value(title, 1, maximum, value, TEXT_CAST)


## `total` Punkte auf zwei Teile verteilen (`left_name` links, `right_name` rechts, beide 0 bis total); liefert den
## linken Teil, `Ui.CANCELLED` = Abbruch
func ask_parts(title: String, total: int, left_name: String, right_name: String, left: int) -> int:
	%Title.text = NltTexts.bbcode(title)
	%LeftName.text = left_name
	%RightName.text = right_name
	%LeftName.show()
	%RightName.show()
	%Split.own_text = "Verteilen"
	_total = total
	_set_range(0, total)
	_set_taken(total - left)
	show()
	%Left.grab_focus()
	var result: int = await answered
	hide()
	return result if result == Ui.CANCELLED else total - result


func _set_range(minimum: int, maximum: int) -> void:
	_minimum = minimum
	_maximum = maximum
	%Slider.min_value = minimum
	%Slider.max_value = maximum
	%Right.max_length = str(maximum).length()
	%Left.max_length = str(maximum).length()


func _set_taken(taken: int) -> void:
	if _syncing:
		return
	_syncing = true
	taken = clampi(taken, _minimum, _maximum)
	%Slider.value = taken
	_show_number(%Left, _total - taken)
	_show_number(%Right, taken)
	if _describe.is_valid():
		%Info.text = _describe.call(taken)
	_syncing = false


## Zahl ins Feld schreiben, ohne die Schreibmarke beim Tippen zu verlieren
func _show_number(field: LineEdit, value: int) -> void:
	if field.text != str(value):
		field.text = str(value)
		field.caret_column = field.text.length()


## Nur die Ziffern eines Feldes als Zahl (leer = 0)
func _digits(field: LineEdit, text: String) -> int:
	var digits := ""
	for character in text:
		if character >= "0" and character <= "9":
			digits += character
	if digits != text:
		field.text = digits
	return int(digits) if not digits.is_empty() else 0


func _confirm() -> void:
	answered.emit(int(%Slider.value))


func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(Ui.CANCELLED)
