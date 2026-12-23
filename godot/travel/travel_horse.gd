class_name TravelHorse
extends Control
## Pferdeanzeige der Reiseleiste (72 × 33, `docs/regeln/REISE.md` §6): Himmel (HORSEBAK
## Bild 0), davor zwei Bergstreifen (Bilder 1 und 2, je 114 breit, nebeneinander gekachelt) mit eigenem
## Versatz und darüber das Pferd der Tempostufe (HORSE0 grast … HORSE4 galoppiert, je 8 Bilder).
## Bei jedem Bildwechsel rückt der hintere Streifen um 1 Pixel weiter, sobald die Gruppe läuft, der
## vordere um `FRONT_STEP[Stufe]`. Wie lange ein Bild steht, ist nicht geklärt
## (Vermutung, `frame_seconds`).

const IMAGE_DIR := "res://assets/nlt/ui/travel/"
const FRAMES := 8
## Breite eines Bergstreifens (Umlauf des Versatzes)
const STRIP_WIDTH := 114
## Pixel je Bildwechsel für den vorderen Streifen je Tempostufe (Vermutung nach REISE.md §6)
const FRONT_STEP: Array[int] = [0, 1, 1, 2, 3]

## Sekunden je Pferdebild und Tempostufe 0–4 (Vermutung; im Original 5 Durchläufe bei Stufe 0)
@export var frame_seconds: Array[float] = [0.28, 0.2, 0.15, 0.1, 0.07]

var stage := 0:
	set(value):
		stage = clampi(value, 0, FRONT_STEP.size() - 1)
		if not _horses.is_empty():
			_horse.texture = _horses[stage][_frame]

var _horses: Array = []
var _frame := 0
var _back_offset := 0
var _front_offset := 0
var _elapsed := 0.0

@onready var _horse: TextureRect = $Horse
@onready var _back: Array[TextureRect] = [$Back1, $Back2]
@onready var _front: Array[TextureRect] = [$Front1, $Front2]


func _ready() -> void:
	clip_contents = true
	for speed in FRONT_STEP.size():
		var frames: Array[Texture2D] = []
		for frame in FRAMES:
			frames.append(_load("horse%d/%03d.png" % [speed, frame]))
		_horses.append(frames)
	($Sky as TextureRect).texture = _load("horsebak/000.png")
	for rect in _back:
		rect.texture = _load("horsebak/001.png")
	for rect in _front:
		rect.texture = _load("horsebak/002.png")
	_horse.texture = _horses[0][0]
	_place_strips()


func _process(delta: float) -> void:
	_elapsed += delta
	var duration := frame_seconds[stage] if stage < frame_seconds.size() else 0.2
	while _elapsed >= duration:
		_elapsed -= duration
		advance()


## Ein Bildwechsel: nächstes Pferdebild, Streifen weiter
func advance() -> void:
	_frame = (_frame + 1) % FRAMES
	_horse.texture = _horses[stage][_frame]
	if stage > 0:
		_back_offset = (_back_offset + 1) % STRIP_WIDTH
	_front_offset = (_front_offset + FRONT_STEP[stage]) % STRIP_WIDTH
	_place_strips()


## Wie im Original: Streifen bei Versatz − 114 und Versatz, das Fenster zeigt 0–72
func _place_strips() -> void:
	for pair: Array in [[_back, _back_offset], [_front, _front_offset]]:
		var rects: Array[TextureRect] = pair[0]
		rects[0].position.x = pair[1] - STRIP_WIDTH
		rects[1].position.x = pair[1]


static func _load(file: String) -> Texture2D:
	return load(IMAGE_DIR + file) if ResourceLoader.exists(IMAGE_DIR + file) else null
