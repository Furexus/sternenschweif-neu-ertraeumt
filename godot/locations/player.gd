class_name Player
extends Node3D
## Rasterbewegung wie im Original: ui_left/ui_right drehen 90°, ui_up/
## ui_down bewegen ein Feld vor/zurueck in Blickrichtung (Tasten: `KEY_ACTIONS`, voreingestellt die Pfeile). Jede Aktion ist
## animiert (Tween). Ein Tastendruck waehrend der Animation geht nicht verloren: der letzte wird
## gemerkt und gleich danach ausgefuehrt, wenn er hoechstens `input_buffer` Sekunden alt ist
## (Input Buffering). Bleibt ui_up bzw. ui_down gedrueckt, folgt nach jedem Schritt und einer Pause
## (`repeat_delay`) der naechste, bis die Gruppe anstoesst. Ob ein Schritt geht, fragt er bei map_loader.gd (`can_move`: Ziel begehbar, keine
## Wand auf der Kante dazwischen). Jeder Schritt klingt, wenn die Option an ist (`Footsteps`).
##
## Wie im Original laeuft die Gruppe ein Stueck gegen ein gesperrtes Feld und prallt zurueck
## (`bump_distance`, `bump_duration`). Hat das Zielfeld ein Ereignis beim Feldwechsel
## (`MapLoader.crossing_event`: Wegweiser, Wasser), haelt sie an der Feldgrenze (`crossing_distance`),
## meldet `crossing` und geht erst nach `finish_crossing` weiter oder zurueck.

@export var map_path: NodePath
@export var start_field: Vector2i = Vector2i(11, 12)
@export_enum("Nord:0", "Ost:1", "Sued:2", "West:3") var start_facing: int = 0
## Ein Startpfeil in der Layout-Szene der Karte (Ebene `Start`, `map_loader.start_marker`) hat
## Vorrang vor start_field/start_facing, außer `use_start_marker` ist aus (Spielstand, Eingang).
var use_start_marker := true

## `start_field`-Wert fuer „ein begehbares Feld suchen“ (Kartenwechsel ohne Eingang)
const FIND_START := Vector2i(-1, -1)

## Wird nach jeder abgeschlossenen Bewegung/Drehung ausgeloest - die
## Automap zeichnet daraufhin ihre Spielermarkierung neu.
signal moved(new_field: Vector2i, new_facing: int)
## Ein Schritt nach `target` ging nicht (Feld gesperrt, Wand oder geschlossene Tür)
signal blocked(target: Vector2i)
## Die Gruppe steht an der Grenze zu `target`, das ein Ereignis beim Feldwechsel hat; weiter geht es mit
## `finish_crossing`
signal crossing(target: Vector2i)
## Eine Bewegung, Drehung oder ein Rückprall ist zu Ende; die Gruppe steht auf `at` mit Blick `looking`
## (Auslöser „Blick auf“ und „jeder Feldwechsel“, `LocationEvents`)
signal settled(at: Vector2i, looking: int)
signal _crossing_done(proceed: bool)
## Antwort auf das letzte Ereignis an der Feldgrenze (−1 = steht noch aus, 0 = zurück, 1 = weiter)
var _crossing_answer := -1

@export_group("Animation")
## Sekunden fuer ein Feld vor/zurueck.
@export_range(0.05, 1.0, 0.01) var move_duration: float = 0.25
## Sekunden fuer eine 90-Grad-Drehung.
@export_range(0.05, 1.0, 0.01) var turn_duration: float = 0.2
## Taste gedrueckt gehalten: Pause zwischen zwei Schritten in Sekunden
@export_range(0.0, 1.0, 0.01) var repeat_delay: float = 0.08
## Tastendruck waehrend einer Animation: so viele Sekunden bleibt er gemerkt (0 = verwerfen)
@export_range(0.0, 1.0, 0.01) var input_buffer: float = 0.25

@export_group("Rueckprall und Feldgrenze")
## Rueckprall an gesperrten Feldern; aus = einfach stehen bleiben
@export var bump_enabled := true
## So weit (Anteil eines Feldes) laeuft die Gruppe gegen ein gesperrtes Feld, bevor sie zurueckprallt.
## Im Original stoesst das Pruefquadrat (halbe Feldbreite um die Gruppe) nach 1/4 Feld an die Feldgrenze.
@export_range(0.0, 0.5, 0.01) var bump_distance: float = 0.25
## Sekunden fuer hin und zurueck
@export_range(0.05, 1.0, 0.01) var bump_duration: float = 0.2
## Ereignis beim Feldwechsel (Wegweiser, Wasser): hier (Anteil eines Feldes) haelt die Gruppe an, bis es
## vorbei ist. Das Original wechselt das Feld an der Feldgrenze (1/2).
@export_range(0.1, 0.9, 0.01) var crossing_distance: float = 0.5

@export_group("Kamera")
@export_range(30.0, 120.0, 1.0) var field_of_view: float = 70.0:
	set(v):
		field_of_view = v
		if is_inside_tree():
			_update_camera()
@export var eye_height: float = 1.5

const CELL := 172.0
# Blickrichtung -> Verschiebung im Kachelraster (x,y). 0=Nord 1=Ost 2=Sued 3=West,
# passend zur "NOSW"-Reihenfolge aus nltmap.py/nltext.py.
const DIRECTION_VECTOR: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
]

@onready var camera: Camera3D = $Camera3D
@onready var map: Node = get_node_or_null(map_path)

var field: Vector2i
var facing: int
## Vor jedem Schritt nach vorn gefragt (`func(ziel: Vector2i, blick: int) -> bool`); true = der Schritt löst dort etwas aus
## (Treppe, `LocationEvents.step_ahead`), die Gruppe bleibt stehen
var step_hook: Callable
var _animating := false
## Gehaltene Taste: Richtung des wiederholten Schritts (1 vor, −1 zurück, 0 keiner) und Restpause
var _repeat := 0
var _repeat_wait := 0.0
## Gemerkter Tastendruck waehrend der Animation (Aktion, leer = keiner) und sein Alter in Sekunden
var _buffered: StringName = &""
var _buffered_age := 0.0

const ACTIONS: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]
## Tasten der Bewegung (Input Map, in den Optionen belegbar, PT57) → Befehl
const KEY_ACTIONS := {&"turn_left": &"ui_left", &"turn_right": &"ui_right", &"move_forward": &"ui_up",
	&"move_back": &"ui_down"}


func _ready() -> void:
	field = start_field
	facing = start_facing
	if use_start_marker:
		_read_start_marker()
	# Kartenwechsel ohne Startplatz: das naechste begehbare Feld (ein gesetzter Pfeil gilt immer)
	if field == FIND_START and map != null:
		field = _nearest_walkable(field)
	_update_camera()
	if map == null:
		push_warning("spieler.gd: karte_pfad ist nicht gesetzt oder zeigt ins Leere.")
	_set_transform_now()
	moved.emit(field, facing)


## Startfeld und Blickrichtung aus dem Startpfeil der Karte uebernehmen, falls einer gesetzt ist
func _read_start_marker() -> void:
	if map == null or not map.has_method("start_marker"):
		return
	var marker: Dictionary = map.start_marker()
	if not marker.is_empty():
		field = marker.field
		facing = marker.facing


## Das naechste begehbare Feld zu `from` (Kartenmitte, wenn `from` ausserhalb liegt), Suche in
## wachsenden Quadraten; ohne begehbares Feld bleibt `from`
func _nearest_walkable(from: Vector2i) -> Vector2i:
	var size := Vector2i(int(map.width), int(map.height))
	if from.x < 0 or from.y < 0 or from.x >= size.x or from.y >= size.y:
		@warning_ignore("integer_division")
		from = size / 2
	for radius in maxi(size.x, size.y):
		for y in range(from.y - radius, from.y + radius + 1):
			for x in range(from.x - radius, from.x + radius + 1):
				if maxi(absi(x - from.x), absi(y - from.y)) == radius and x >= 0 and y >= 0 \
						and x < size.x and y < size.y and map.walkable(x, y):
					return Vector2i(x, y)
	return from


## Sofort auf ein Feld mit Blick setzen (Ereignisse: Ortswechsel, Blickrichtung)
func place(new_field: Vector2i, new_facing: int) -> void:
	field = new_field
	facing = posmod(new_facing, 4)
	_set_transform_now()
	moved.emit(field, facing)


func _update_camera() -> void:
	if camera:
		camera.fov = field_of_view


func _process(delta: float) -> void:
	# Input.is_action_just_pressed() statt _unhandled_input(): Spieler haengt
	# unter einem SubViewport (Pixel-Skalierung, siehe exploration_mode.gd) - dessen
	# GUI-Eingaberouting soll die Steuerung nicht abhaengig machen.
	if map == null or not InputManager.is_active(InputManager.Context.EXPLORATION):
		_repeat = 0
		_buffered = &""
		return
	if _repeat != 0 and not Input.is_action_pressed(&"move_forward" if _repeat > 0 else &"move_back"):
		_repeat = 0
	var pressed: StringName = &""
	for key_action: StringName in KEY_ACTIONS:
		# mit Strg oder Alt nur die genaue Belegung: Strg+D (Spielmenü) dreht nicht
		if Input.is_action_just_pressed(key_action, Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT)):
			pressed = KEY_ACTIONS[key_action]
			break
	if _animating:
		if pressed != &"":
			_buffered = pressed
			_buffered_age = 0.0
		elif _buffered != &"":
			_buffered_age += delta
		return
	if pressed != &"":
		_run(pressed)
	elif _repeat != 0:
		_repeat_wait -= delta
		if _repeat_wait <= 0.0:
			_start_walking(_repeat)


## Eine Bewegung wie ein Tastendruck auslösen (`ui_left`, `ui_right`, `ui_up`, `ui_down`), z. B. per Mausklick
## in die 3D-Ansicht (`ViewMouse`); während einer Animation wird sie gemerkt
func command(action: StringName) -> void:
	if map == null or not action in ACTIONS or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return
	if _animating:
		_buffered = action
		_buffered_age = 0.0
	else:
		_run(action)


func _run(action: StringName) -> void:
	match action:
		&"ui_left":
			_turn(-1)
		&"ui_right":
			_turn(1)
		&"ui_up":
			_start_walking(1)
		&"ui_down":
			_start_walking(-1)


## Ein Schritt; gelingt er, geht es bei gehaltener Taste nach `repeat_delay` weiter
func _start_walking(forward: int) -> void:
	_repeat = forward if _move(forward) else 0
	_repeat_wait = repeat_delay


func _cell_size() -> float:
	return CELL * (map.scale_factor if map else 1.0 / 86.0)


## Bodenhoehe + augenhoehe. Der Boden liegt NICHT bei Godot-Y=0 (siehe
## map_loader.gd, FLOOR_Y) - ohne das hier einzurechnen schwebt die Kamera
## ueber dem sichtbaren Boden.
func _eye_height_world() -> float:
	return (map.floor_height() if map else 0.0) + eye_height


func _set_transform_now() -> void:
	var z := _cell_size()
	position = Vector3(field.x * z, _eye_height_world(), field.y * z)
	rotation_degrees.y = -facing * 90.0


func _turn(step: int) -> void:
	facing = posmod(facing + step, 4)
	moved.emit(field, facing)   # Automap gleich mitdrehen, nicht erst nach der Animation
	_animating = true
	var target_degrees := -facing * 90.0
	# kuerzester Drehweg, auch ueber die 0/360-Grenze hinweg
	var current := rotation_degrees.y
	var delta := wrapf(target_degrees - current, -180.0, 180.0)
	var tw := create_tween()
	tw.tween_property(self, "rotation_degrees:y", current + delta, turn_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(_animation_finished)


## Ein Feld vor bzw. zurück; false, wenn es nicht geht
func _move(forward: int) -> bool:
	GameState.active().last_step_backward = forward < 0
	var direction: Vector2i = DIRECTION_VECTOR[facing] * forward
	var target: Vector2i = field + direction
	if forward > 0 and step_hook.is_valid() and step_hook.call(target, facing):
		return false
	if not map.can_move(field, target):
		_bump(target)   # blockiertes Feld, Wand auf der Kante oder geschlossene Tür
		return false
	if map.has_method("crossing_event") and map.crossing_event(target, facing):
		_cross(target)
		return false
	field = target
	moved.emit(field, facing)
	if map.has_method("sky_place"):
		Footsteps.step(map.sky_place(), _ground_model())
	_animating = true
	var tw := create_tween()
	tw.tween_property(self, "position", _field_position(field), move_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(_animation_finished)
	return true


## Kachelmodell unter der Gruppe (Schrittgeräusch)
func _ground_model() -> String:
	return map.ground_model(field) if map.has_method("ground_model") else ""


## Mitte eines Feldes in Weltkoordinaten (Augenhoehe)
func _field_position(of: Vector2i) -> Vector3:
	var z := _cell_size()
	return Vector3(of.x * z, _eye_height_world(), of.y * z)


## Gegen ein gesperrtes Feld laufen und zurueckprallen; `blocked` (Eingang, Tuer) am weitesten Punkt
func _bump(target: Vector2i) -> void:
	if not bump_enabled or bump_distance <= 0.0:
		blocked.emit(target)
		return
	_animating = true
	var start := _field_position(field)
	var tw := create_tween()
	tw.tween_property(self, "position", start.lerp(_field_position(target), bump_distance), bump_duration / 2.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: blocked.emit(target))
	tw.tween_property(self, "position", start, bump_duration / 2.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.finished.connect(_animation_finished)


## Bis an die Feldgrenze gehen, `crossing` melden und auf `finish_crossing` warten; dann ins Feld oder
## zurueck in die Mitte des alten
func _cross(target: Vector2i) -> void:
	_animating = true
	var start := _field_position(field)
	var share := move_duration * crossing_distance
	var tw := create_tween()
	tw.tween_property(self, "position", start.lerp(_field_position(target), crossing_distance), share) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	var before := field
	_crossing_answer = -1
	crossing.emit(target)
	# Endet das Ereignis sofort (z. B. seine Bedingung gilt nicht mehr), kommt die Antwort schon während `emit`
	var proceed: bool = _crossing_answer == 1 if _crossing_answer >= 0 else await _crossing_done
	if not is_inside_tree():
		return
	# Hat das Ereignis die Gruppe versetzt (`place`, z. B. K1 vor die Taverne), bleibt sie dort
	if field != before:
		proceed = false
	if proceed:
		field = target
		moved.emit(field, facing)
		if map.has_method("sky_place"):
			Footsteps.step(map.sky_place(), _ground_model())
	tw = create_tween()
	tw.tween_property(self, "position", _field_position(field), move_duration - share) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.finished.connect(_animation_finished)


## Das Ereignis an der Feldgrenze ist vorbei: ins Feld weitergehen (`proceed`) oder zurueck
func finish_crossing(proceed: bool) -> void:
	_crossing_answer = 1 if proceed else 0
	_crossing_done.emit(proceed)


## Ende der Animation; ein gemerkter Tastendruck folgt ohne Pause (er geht der gehaltenen Taste vor)
func _animation_finished() -> void:
	_animating = false
	settled.emit(field, facing)
	var action := _buffered
	_buffered = &""
	if action != &"" and _buffered_age <= input_buffer \
			and InputManager.is_active(InputManager.Context.EXPLORATION):
		_run(action)
