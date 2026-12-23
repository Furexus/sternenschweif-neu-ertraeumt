class_name MemoryGame
extends Control
## Das Aufdeckspiel im Phex-Tempel (PT23, `docs/regeln/DUNGEONS.md`): 15 verdeckte Karten im Raster 5 × 3, zwölf
## Motive (3–14) je einmal und dreimal Motiv 2, zufällig gemischt. Höchstens drei Karten liegen offen; wer eine vierte
## aufdeckt, dreht die älteste wieder um. Gelöst, sobald die drei offenen Karten Motiv 2 zeigen. Rechtsklick oder Esc gibt
## auf (beliebig oft wiederholbar).
##
## Gestartet über den Ereignisknoten „Godot-Szene“: meldet `finished(1)` (gelöst) bzw. `finished(0)` (aufgegeben).
## Grafiken: RIDDLE.NVF (0 Brett, 1 Rückseite, 2–14 Motive; `tools/ereignisbilder_godot.py`).

signal finished(result: int)

const IMAGES := "res://assets/nlt/events/RIDDLE.NVF/%03d.png"
const BACK := 1
const WINNER := 2
const MOTIFS: Array[int] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14]
const COLUMNS := 5
const ROWS := 3
const OPEN_MAX := 3
## Lage im Original (320 × 200, Brett mittig): Karten ab (19, 17) im Brett, Abstand Kartenbreite + 2 bzw. Höhe + 1
const FIRST_CARD := Vector2(19, 17)
const GAP := Vector2(2, 1)
## Vergrößerung gegenüber dem Original (das Spielbild ist 640 × 360)
const ZOOM := 2.0
## So lange bleiben die drei richtigen Karten stehen, bevor das Spiel endet
const SOLVED_SECONDS := 1.0

## Motiv je Platz (Zeile für Zeile)
var cards: Array[int] = []
## Offene Plätze, die älteste zuerst
var open: Array[int] = []
var _buttons: Array[TextureRect] = []
var _done := false


func _ready() -> void:
	size = Ui.SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	cards.assign(MOTIFS)
	cards.append_array([WINNER, WINNER, WINNER])
	for i in range(cards.size() - 1, 0, -1):
		var j := GameState.rules.dice.about(Dice.UNLOGGED).roll(i + 1) - 1
		var swap := cards[i]
		cards[i] = cards[j]
		cards[j] = swap
	var board := TextureRect.new()
	board.texture = load(IMAGES % 0)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.scale = Vector2(ZOOM, ZOOM)
	board.position = ((Ui.SCREEN - board.texture.get_size() * ZOOM) / 2).round()
	add_child(board)
	var card_size: Vector2 = (load(IMAGES % BACK) as Texture2D).get_size()
	for i in cards.size():
		var card := TextureRect.new()
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		@warning_ignore("integer_division")
		card.position = FIRST_CARD + Vector2(i % COLUMNS, i / COLUMNS) * (card_size + GAP)
		card.gui_input.connect(_on_card_input.bind(i))
		board.add_child(card)
		_buttons.append(card)
	_show()
	grab_focus()


## Platz `index` aufdecken (wie ein Klick); liegt er schon offen, nichts
func reveal(index: int) -> void:
	if _done or index in open:
		return
	open.append(index)
	if open.size() > OPEN_MAX:
		open.pop_front()
	_show()
	if open.size() == OPEN_MAX and open.all(func(i: int) -> bool: return cards[i] == WINNER):
		_done = true
		await get_tree().create_timer(SOLVED_SECONDS).timeout
		finished.emit(1)


func give_up() -> void:
	if not _done:
		_done = true
		finished.emit(0)


func _show() -> void:
	for i in _buttons.size():
		_buttons[i].texture = load(IMAGES % (cards[i] if i in open else BACK))


func _on_card_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		reveal(index)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		give_up()
