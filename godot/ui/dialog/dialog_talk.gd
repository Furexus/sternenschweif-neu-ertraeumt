class_name DialogTalk
extends Control
## Gesprächsfenster (G6.6) nach TALKMASK des Originals, für 16:9 umgebaut: links auf heller Steinfläche Portrait
## (HEADS.NVF, weiß gerahmt), Name in Rot und das Tagebuch-Symbol, darunter die Frage der Helden in Gelb und die
## Antwort in Weiß; rechts auf dunkler Fläche die Stichwörter (hellblau, unter der Maus weiß). Alles in Containern,
## alle Pixel 1:1 wie im Original (Schrift FONT.NVF in Größe 8), nur die Flächen füllen 640 × 360. Rechtsklick öffnet die Gesprächs-Optionen (XDIALOG.LTX: Letzte Antwort ins
## Tagebuch schreiben, Gespräch abbrechen, Weiterreden). Den Ablauf steuert `DialogRunner` über `DialogUi`.
##
##     var talk: DialogTalk = Ui.open_dialog_talk()
##     talk.set_partner("Peraida Hender", portrait)
##     var topic := await talk.choose_topic([{"id": &"elves", "text": "Elfen"}])

## Das Tagebuch-Symbol wurde angeklickt: die letzte Antwort kommt ins Tagebuch (`DialogRunner` → `EventBus.dialog_noted`)
signal diary_requested(question: String, answer: String)
signal _chosen(result: Variant)

## Rückgabe von `choose_topic`/`choose_option`, wenn das Gespräch abgebrochen wird (Menü oder Esc)
const ABORT := &"__abort"
## Texte des Menüs (XDIALOG.LTX)
const MENU_FILE := "XDIALOG"
const MENU_TITLE := 0
const MENU_DIARY := 1
const MENU_ABORT := 2
const MENU_CONTINUE := 3
## Farben aus dem Original (Palette des Gesprächsbildschirms)
const COLOR_NAME := Color("ff0000")
const COLOR_QUESTION := Color("ffff00")
const COLOR_ANSWER := Color("ffffff")
const COLOR_TOPIC := Color("aedbdb")
const COLOR_TOPIC_HOVER := Color("ffffff")

@onready var _portrait: TextureRect = %Portrait
@onready var _name: Label = %PartnerName
@onready var _book: TextureButton = %Book
@onready var _question: Label = %Question
@onready var _answer: Label = %Answer
@onready var _options: VBoxContainer = %Options
@onready var _topics: VBoxContainer = %Topics
@onready var _text_scroll: ScrollContainer = %TextScroll

## Wartet das Fenster gerade auf eine Wahl (Stichwort, Antwort oder Klick)?
var _waiting := false
## Was gerade erwartet wird: „topic“, „option“ oder „click“
var _mode := ""
var _menu_open := false


func _ready() -> void:
	_book.toggled.connect(_on_book_toggled)
	clear_text()
	_options.visible = false


## Name und Portrait (null = keins)
func set_partner(shown_name: String, picture: Texture2D) -> void:
	_name.text = shown_name
	_portrait.texture = picture
	_portrait.get_parent().visible = picture != null


## Frage und Antwort leeren (neues Stichwort) – das Tagebuch-Symbol ist wieder frei
func clear_text() -> void:
	_question.text = ""
	_question.visible = false
	_answer.text = ""
	_book.set_pressed_no_signal(false)


## Die Frage der Helden (gelb)
func show_question(text: String) -> void:
	_question.text = NltTexts.plain(text)
	_question.visible = not text.is_empty()


## Antwort der Person (weiß); mehrere Texte einer Antwort stehen untereinander
func add_answer(text: String) -> void:
	var plain := NltTexts.plain(text)
	if plain.is_empty():
		return
	_answer.text = plain if _answer.text.is_empty() else _answer.text + "\n" + plain
	_text_scroll.scroll_vertical = 0


func partner_name() -> String:
	return _name.text


func portrait() -> Texture2D:
	return _portrait.texture


func question_text() -> String:
	return _question.text


func answer_text() -> String:
	return _answer.text


## Die Stichwörter rechts ([{id, text}]); leer = rechte Seite ohne Einträge (Dialogbäume)
func set_topics(entries: Array) -> void:
	for child in _topics.get_children():
		_topics.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		var button := Button.new()
		button.text = entry.text
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_color_override("font_color", COLOR_TOPIC)
		button.add_theme_color_override("font_hover_color", COLOR_TOPIC_HOVER)
		button.add_theme_color_override("font_pressed_color", COLOR_TOPIC_HOVER)
		button.add_theme_color_override("font_hover_pressed_color", COLOR_TOPIC_HOVER)
		button.name = "Topic_" + str(entry.id)
		button.pressed.connect(_pick.bind(entry.id, "topic"))
		_topics.add_child(button)


## Stichwort wählen lassen; liefert seine Kennung oder `ABORT`
func choose_topic() -> Variant:
	return await _wait_for("topic")


## Antworten der Helden (Dialogbäume, Auswahl im Text) [{text, disabled}]; liefert den Index oder `ABORT`
func choose_option(options: Array) -> Variant:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	for i in options.size():
		var entry: Dictionary = options[i]
		var button := Button.new()
		button.text = NltTexts.plain(entry.get("text", ""))
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = entry.get("disabled", false)
		button.add_theme_color_override("font_color", COLOR_TOPIC)
		button.add_theme_color_override("font_hover_color", COLOR_TOPIC_HOVER)
		button.add_theme_color_override("font_pressed_color", COLOR_TOPIC_HOVER)
		button.pressed.connect(_pick.bind(i, "option"))
		_options.add_child(button)
	_options.visible = true
	var result: Variant = await _wait_for("option")
	_options.visible = false
	return result


## Auf einen Klick warten (Ende des Gesprächs nach dem Abschied); liefert true, oder `ABORT`
func wait_click() -> Variant:
	return await _wait_for("click")


func _wait_for(mode: String) -> Variant:
	_mode = mode
	_waiting = true
	var result: Variant = await _chosen
	_waiting = false
	_mode = ""
	return result


func _pick(value: Variant, mode: String) -> void:
	if _waiting and _mode == mode and not _menu_open:
		_chosen.emit(value)


## Linksklick (beim Warten auf einen Klick) bzw. Rechtsklick (Menü) irgendwo im Fenster, auch über den Knöpfen;
## Esc bricht ab
func _input(event: InputEvent) -> void:
	if not _waiting or _menu_open or InputManager.under_menu(self) or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_chosen.emit(ABORT)
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		_open_menu()
	elif click.button_index == MOUSE_BUTTON_LEFT and _mode == "click":
		get_viewport().set_input_as_handled()
		_chosen.emit(true)


## Gesprächs-Optionen (Original: Rechtsklick, mit 2 bzw. 3 Einträgen)
func _open_menu() -> void:
	_menu_open = true
	var entries: Array[int] = []
	if not _answer.text.is_empty():
		entries.append(MENU_DIARY)
	entries.append_array([MENU_ABORT, MENU_CONTINUE])
	var labels := entries.map(func(index: int) -> String: return NltTexts.text(MENU_FILE, index))
	var chosen := await Ui.choose(NltTexts.text(MENU_FILE, MENU_TITLE), labels)
	_menu_open = false
	if chosen < 0:
		return
	match entries[chosen]:
		MENU_DIARY:
			_book.button_pressed = true
		MENU_ABORT:
			if _waiting:
				_chosen.emit(ABORT)


## Tagebuch-Symbol: grüner Ring, letzte Frage und Antwort gehen ans Tagebuch (`diary_requested`)
func _on_book_toggled(on: bool) -> void:
	if not on:
		_book.set_pressed_no_signal(true)
		return
	if _answer.text.is_empty():
		_book.set_pressed_no_signal(false)
		return
	diary_requested.emit(_question.text, _answer.text)
