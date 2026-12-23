class_name Compass
extends Control
## Kompass oben in der Mitte der 3D-Ansicht wie im Original (`docs/formate/3D_UI.md` „Kompass“): ein Fenster von 24×9 Pixeln
## gleitet über den Buchstabenstreifen „N O S W N“ (COMPASS.NVF Bild 0, 120×9) und zeigt die Himmelsrichtung, in die
## die Gruppe schaut; darum liegt der Rahmen (Bild 1 grau in Städten, Bild 2 violett in Dungeons, je 50×13).
##
## Der Streifen folgt dem tatsächlichen Blickwinkel der Kamera in jedem Bild, nicht der Blickrichtung des Felds:
## Beim Drehen (`Player._turn`) gleitet er also mit der Ansicht weiter, wie im Original, das den Kompass bei jedem Bild
## der Drehung neu zeichnet. Winkel wie dort in 1024 Teilen je Umdrehung (Nord 0, Ost 256, Süd 512, West 768),
## Versatz im Streifen = Winkel · 947 / 10000 (ganzzahlig): Nord 0, Ost 24, Süd 48, West 72, Nord wieder bei 96.
##
## `exploration_mode.gd` legt den Knoten ins HUD, unmittelbar vor den Rahmen: Rahmen, Sockel und Portraits liegen
## immer davor. Solange ein Gebäude offen ist, bleibt er verborgen (im Original gibt es dort keinen Kompass).

const TEXTURES := "res://assets/nlt/ui/compass/%03d.png"
## Bildnummern in COMPASS.NVF
const STRIP := 0
const FRAME_CITY := 1
const FRAME_DUNGEON := 2
## Größe des Rahmens
const FRAME_SIZE := Vector2i(50, 13)
## Sichtbarer Ausschnitt des Streifens und seine Lage im Rahmen
const WINDOW := Rect2i(13, 2, 24, 9)
## Teile je Umdrehung und Umrechnung in Pixel des Streifens (· 947 / 10000)
const ANGLE_STEPS := 1024
const STRIP_FACTOR := 947
const STRIP_DIVISOR := 10000

## Die Gruppe, deren Blickwinkel der Kompass zeigt
var player: Node3D
## Solange dieser Knoten sichtbar ist (das Gebäude), bleibt der Kompass verborgen
var hidden_by: CanvasItem
## Rahmen der Städte (grau) statt der Dungeons (violett)
var city := true:
	set(value):
		city = value
		_frame = _load(FRAME_CITY if city else FRAME_DUNGEON)
		queue_redraw()

var _strip: Texture2D = _load(STRIP)
var _frame: Texture2D = _load(FRAME_CITY)
## Gerade gezeichneter Versatz im Streifen (−1 = noch keiner)
var _offset := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = FRAME_SIZE


## Oben mittig über der Fläche `area` (Bildschirmkoordinaten der 3D-Ansicht)
func place_over(area: Rect2i) -> void:
	position = Vector2(area.position.x + floorf((area.size.x - FRAME_SIZE.x) / 2.0), area.position.y)


func _process(_delta: float) -> void:
	visible = player != null and is_instance_valid(player) and (hidden_by == null or not hidden_by.visible)
	if not visible:
		return
	var offset := strip_offset(view_angle(player.global_rotation_degrees.y))
	if offset != _offset:
		_offset = offset
		queue_redraw()


func _draw() -> void:
	if _frame != null:
		draw_texture(_frame, Vector2.ZERO)
	if _strip != null and _offset >= 0:
		draw_texture_rect_region(_strip, Rect2(WINDOW.position, WINDOW.size),
			Rect2(Vector2(_offset, 0), WINDOW.size))


## Blickwinkel in 1024 Teilen je Umdrehung (Nord 0, im Uhrzeigersinn) aus der Drehung um die Hochachse: Blick nach
## Norden ist 0°, nach Osten −90° (`Player`: `rotation_degrees.y = -facing * 90`)
static func view_angle(yaw_degrees: float) -> int:
	return posmod(roundi(-yaw_degrees * ANGLE_STEPS / 360.0), ANGLE_STEPS)


## Linker Rand des sichtbaren Ausschnitts im Streifen zum Winkel `angle` (0–1023)
static func strip_offset(angle: int) -> int:
	@warning_ignore("integer_division")
	return posmod(angle, ANGLE_STEPS) * STRIP_FACTOR / STRIP_DIVISOR


static func _load(index: int) -> Texture2D:
	var path := TEXTURES % index
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
