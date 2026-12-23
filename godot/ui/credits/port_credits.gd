class_name PortCredits
extends CanvasLayer
## Credits des Ports (G13.3, Nutzerwunsch 07.11.2026): getrennt von denen des Originals, aus dem Hauptmenü. Stein und
## Pergament wie der Startbildschirm; der Inhalt steht in `data/credits_port.json` (gepflegt zusammen mit
## `CREDITS.md`), am Ende der Lizenztext der Godot Engine (`Engine.get_license_text`, verlangt die MIT-Lizenz).
## Scrollbar, auch mit dem Mausrad; „Zurück“, Esc oder Rechtsklick beenden.

signal finished(result: Variant)

const DATA := "res://data/credits_port.json"
## Urheber der eigenen Klänge (`tools/eigene_klaenge.py`), als ein Block nach dem Abschnitt `SOUNDS_AFTER`
const SOUNDS := "res://data/credits_sounds.json"
const SOUNDS_AFTER := "Fremde Inhalte"
const TEXT_SOUNDS := "Klänge"
const TEXT_SOUNDS_NOTE := "Gemeinfreie Klänge, überwiegend von freesound.org:"
const YELLOW := Color(0.949, 0.851, 0.149)
const DIM := Color(0.85, 0.75, 0.6)


func _ready() -> void:
	%Back.pressed.connect(close)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	if data is Dictionary:
		# Titel, Abschnitte und beide Seiten der Zeilen sind eigene Texte (lokalisierung.py JSON_TEXTE)
		%Title.text = I18n.t(str(data.get("title", %Title.text)))
		for section: Dictionary in data.get("sections", []):
			_add_header(I18n.t(str(section.get("title", ""))))
			for line: String in section.get("lines", []):
				_add_line(line)
			if str(section.get("title", "")) == SOUNDS_AFTER:
				_add_sounds()
	_add_header("Godot Engine")
	_add_text(Engine.get_license_text(), DIM)


## Alle Urheber der Klänge, durch Kommas getrennt, als ein Block
func _add_sounds() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOUNDS)) if FileAccess.file_exists(SOUNDS) else null
	if not data is Dictionary or (data.get("authors", []) as Array).is_empty():
		return
	_add_header(I18n.t(TEXT_SOUNDS))
	_add_text(I18n.t(TEXT_SOUNDS_NOTE), DIM)
	_add_text(", ".join(PackedStringArray(data.authors)), Color.WHITE)


func _add_header(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	%Lines.add_child(gap)
	_add_text(text, YELLOW)


## „Aufgabe|Namen“ als zwei Spalten, sonst eine Zeile
func _add_line(line: String) -> void:
	if not "|" in line:
		_add_text(I18n.t(line), Color.WHITE)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	var left := Label.new()
	left.text = I18n.t(line.get_slice("|", 0))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_theme_color_override(&"font_color", DIM)
	row.add_child(left)
	var right := Label.new()
	right.text = I18n.t(line.get_slice("|", 1))
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.2
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(right)
	%Lines.add_child(row)


func _add_text(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override(&"font_color", color)
	%Lines.add_child(label)


func close() -> void:
	finished.emit(null)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close()
