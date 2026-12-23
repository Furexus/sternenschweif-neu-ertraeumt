class_name ViewMouse
extends Control
## Mausbewegung in der 3D-Ansicht wie im Original: Über der Ansicht wird der Zeiger zu einem der Pfeile aus
## MOUSE.NVF (oben vor, unten zurück, links und rechts drehen), ein Linksklick löst die Bewegung aus
## (`Player.command`). Die Bereiche folgen DSA1 (Aufteilung des 3D-Fensters 208×135 in vier
## Felder), auf die Ansicht des Ports skaliert; die genauen DSA2-Grenzen sind nicht nachgelesen.
## `exploration_mode.gd` legt diesen Knoten beim Start über die 3D-Ansicht.

## Rechtsklick in die Ansicht (Stadt- bzw. Dungeon-Optionen, `LocationMenu`)
signal right_clicked

const CURSORS := "res://assets/nlt/ui/mouse/%03d.png"
## Bildnummern in MOUSE.NVF
const CURSOR_LEFT := 1
const CURSOR_RIGHT := 2
const CURSOR_DOWN := 3
const CURSOR_UP := 4
## Bereiche als Anteil der Ansicht: [Rechteck, Aktion, Bild]
const ZONES: Array = [
	[Rect2(0.25, 0.0, 0.5, 0.35), &"ui_up", CURSOR_UP],
	[Rect2(0.25, 0.65, 0.5, 0.35), &"ui_down", CURSOR_DOWN],
	[Rect2(0.0, 0.24, 0.25, 0.44), &"ui_left", CURSOR_LEFT],
	[Rect2(0.75, 0.24, 0.25, 0.44), &"ui_right", CURSOR_RIGHT],
]
## Höhe des Spielrasters (das Fenster ist ein ganzzahliges Vielfaches)
const BASE_HEIGHT := 360

var player: Player
## Gerade gezeigtes Pfeilbild (−1 = normaler Zeiger)
var _shown := -1
var _textures := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(_show_cursor.bind(-1))


func _exit_tree() -> void:
	_show_cursor(-1)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var zone := _zone_at((event as InputEventMouse).position)
	if event is InputEventMouseMotion:
		_show_cursor(int(zone[2]) if not zone.is_empty() else -1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not zone.is_empty() and player != null:
		player.command(zone[1])
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			and InputManager.is_active(InputManager.Context.EXPLORATION):
		right_clicked.emit()
		accept_event()


func _process(_delta: float) -> void:
	# Fenster, Automap oder Charakterbildschirm: wieder der normale Zeiger
	if _shown >= 0 and not InputManager.is_active(InputManager.Context.EXPLORATION):
		_show_cursor(-1)


## Der Bereich unter `at` ([Rechteck, Aktion, Bild]; leer = keiner oder gerade keine Erkundung)
func _zone_at(at: Vector2) -> Array:
	if size.x <= 0 or size.y <= 0 or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return []
	var relative := at / size
	for zone: Array in ZONES:
		if (zone[0] as Rect2).has_point(relative):
			return zone
	return []


func _show_cursor(index: int) -> void:
	if index == _shown:
		return
	_shown = index
	if index < 0 or not ResourceLoader.exists(CURSORS % index):
		Input.set_custom_mouse_cursor(null)
		return
	var factor := maxi(1, roundi(float(DisplayServer.window_get_size().y) / BASE_HEIGHT))
	var key := Vector2i(index, factor)
	if not _textures.has(key):
		var image := (load(CURSORS % index) as Texture2D).get_image()
		image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
		_textures[key] = ImageTexture.create_from_image(image)
	var texture: Texture2D = _textures[key]
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, texture.get_size() / 2.0)
