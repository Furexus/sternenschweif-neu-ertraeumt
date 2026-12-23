class_name EndingScreen
extends CanvasLayer
## Spielende-Bildschirm (G13.2): Bild und Text entstehen in Originalgröße (320 × 200, eigener Viewport, Schrift 8 Pixel)
## und werden als Ganzes mit Nearest-Filter bildfüllend skaliert (schwarzer Rand) – so bleibt die Pixelschrift so
## gleichmäßig wie das Bild. Musik 0x22 (GAMEOVER). DEATH.AIF ohne Text; TIME_OUT.AIF mit den Texten unten im Bild über
## die ganze Breite (die Zeilen der SEQUENCE-Texte sind im Original auf gut 70 Zeichen umbrochen; die genaue Lage ist
## nicht geklärt, Vermutung), einer nach dem anderen. Jeder Abschnitt bleibt `seconds` Sekunden (Original 5)
## oder bis zum Klick bzw. einer Taste. Meldet danach `finished` (für `Ui.run_scene`).

signal finished(result: Variant)

const DEATH := "res://assets/nlt/ui/game_over/death.png"
const TIME_OUT := "res://assets/nlt/ui/game_over/time_out.png"
## Musik (Stück 0x22 = GAMEOVER)
const MUSIC := 0x22

@export var seconds := 5.0

var _death := true
var _texts := PackedStringArray()
var _skip := false


func setup(death: bool, texts: PackedStringArray) -> void:
	_death = death
	_texts = texts


func _ready() -> void:
	var path := DEATH if _death else TIME_OUT
	%Image.texture = load(path) if ResourceLoader.exists(path) else null
	%Text.text = ""
	Music.push(MusicTrack.by_id(MUSIC))
	_run()


func _run() -> void:
	for text in _texts:
		%Text.text = text
		await _hold()
	if _texts.is_empty():
		await _hold()
	Music.pop()
	finished.emit(null)


## `seconds` warten oder bis zum Klick bzw. einer Taste
func _hold() -> void:
	_skip = false
	var left := seconds
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed and not event.echo:
		_skip = true
		get_viewport().set_input_as_handled()
