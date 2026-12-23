class_name CompassRose
extends Control
## Kompassrose an Kreuzungen (ROSE.NVF, `docs/regeln/REISE.md` §6): die Rose (Bild 0) und je Richtung,
## in die die Gruppe weiterkann, eine Spitze. Blau sind die möglichen Richtungen, orange die unter der
## Maus (Vermutung nach einem Bild des Originals: die Rose zeigte nur blaue Spitzen). Ein Klick auf
## eine Spitze meldet `direction_chosen`.
##
## Bilder der Spitzen: 1 N, 2 S, 3 W, 4 O, 5 NW, 6 NO, 7 SO, 8 SW (orange), dieselbe Folge ab 9 in blau.
## Die Rose steht in einer Ecke der Karte, die die Gruppe nicht verdeckt (oben links, oben
## rechts, unten links, unten rechts, je 10 Pixel vom Rand).

signal direction_chosen(direction: int)

const IMAGE_DIR := "res://assets/nlt/ui/travel/rose/"
const SIZE := 51
const EDGE := 10
## Bild der orangen Spitze je Richtung 0 = N … 7 = NW (blau: + 8)
const SPIKE_FRAMES: Array[int] = [1, 6, 4, 7, 2, 8, 3, 5]
## Lage der Spitze je Richtung in der Rose
const SPIKE_POSITIONS: Array[Vector2] = [Vector2(19, 0), Vector2(26, 7), Vector2(26, 19), Vector2(26, 26),
	Vector2(19, 26), Vector2(7, 26), Vector2(0, 19), Vector2(7, 7)]
const BLUE := 8

## Mögliche Richtungen (Bitmaske, Bit = 1 << Richtung)
var directions := 0:
	set(value):
		directions = value
		_hovered = -1
		_update()

var _spikes: Array[TextureRect] = []
var _textures: Array[Texture2D] = []
var _hovered := -1


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	for frame in 17:
		var path := "%s%03d.png" % [IMAGE_DIR, frame]
		_textures.append(load(path) if ResourceLoader.exists(path) else null)
	var rose := TextureRect.new()
	rose.texture = _textures[0]
	rose.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rose)
	for direction in 8:
		var spike := TextureRect.new()
		spike.position = SPIKE_POSITIONS[direction]
		spike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(spike)
		_spikes.append(spike)
	_update()


## Die Rose in eine Ecke von `area` setzen, die `avoid` (Punkt der Gruppe in derselben Fläche) nicht
## verdeckt
func place_in(area: Rect2, avoid: Vector2) -> void:
	var corners := [Vector2(EDGE, EDGE), Vector2(area.size.x - SIZE - EDGE, EDGE),
		Vector2(EDGE, area.size.y - SIZE - EDGE), Vector2(area.size.x - SIZE - EDGE, area.size.y - SIZE - EDGE)]
	for corner: Vector2 in corners:
		if not Rect2(corner, Vector2(SIZE, SIZE)).grow(2).has_point(avoid):
			position = area.position + corner
			return
	position = area.position + corners[0]


## Richtung unter einem Punkt der Rose (−1 = keine mögliche Spitze)
func direction_at(point: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for direction in 8:
		if directions & (1 << direction) == 0 or _textures[SPIKE_FRAMES[direction]] == null:
			continue
		var rect := Rect2(SPIKE_POSITIONS[direction], _textures[SPIKE_FRAMES[direction]].get_size())
		var distance := rect.get_center().distance_to(point)
		if rect.has_point(point) and distance < best_distance:
			best = direction
			best_distance = distance
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hovered := direction_at((event as InputEventMouseMotion).position)
		if hovered != _hovered:
			_hovered = hovered
			_update()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var direction := direction_at((event as InputEventMouseButton).position)
		if direction >= 0:
			accept_event()
			direction_chosen.emit(direction)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hovered >= 0:
		_hovered = -1
		_update()


func _update() -> void:
	if _spikes.is_empty():
		return
	for direction in 8:
		var possible := directions & (1 << direction) != 0
		_spikes[direction].visible = possible
		_spikes[direction].texture = _textures[SPIKE_FRAMES[direction] + (0 if direction == _hovered else BLUE)]
