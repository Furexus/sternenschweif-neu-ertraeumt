class_name OriginalCredits
extends CanvasLayer
## Credits des Originals (G13.3, `docs/regeln/INTRO_OUTRO.md` §4): CREDITS.AIF mit 18
## Portraitkästchen der Mitwirkenden (je x1, y1, x2, y2 und Nummer). Liegt die Maus über einem Kästchen
## oder blättern die Pfeiltasten (links/oben zurück, rechts/unten vor, Bild↑ erstes, Bild↓ letztes), bekommt es einen
## roten Rahmen (Farbe 0xFD) und oben links steht sein Text aus CREDITS.LTX (Fenster ab x 14, y 3, 180 Pixel breit,
## Farbe 0xFE). Musik 44 (CREDITS). Ein Klick, Esc oder Rechtsklick beendet.
##
## Bild, Rahmen und Text entstehen in Originalgröße (320 × 200, eigener Viewport) und werden als Ganzes skaliert, damit
## die Pixelschrift gleichmäßig bleibt (wie `EndingScreen`).

signal finished(result: Variant)

const IMAGE := "res://assets/nlt/ui/credits/credits.png"
const ORIGINAL := Vector2(320, 200)
const MUSIC := 44
## Kästchen der 18 Mitwirkenden (Originalpixel, x2/y2 einschließlich)
const BOXES: Array[Rect2i] = [
	Rect2i(244, 2, 35, 35), Rect2i(209, 37, 35, 35), Rect2i(244, 44, 35, 35), Rect2i(279, 32, 35, 35),
	Rect2i(249, 80, 35, 35), Rect2i(285, 75, 35, 35), Rect2i(166, 92, 35, 35), Rect2i(202, 102, 35, 35),
	Rect2i(82, 118, 35, 35), Rect2i(92, 153, 35, 35), Rect2i(57, 166, 35, 35), Rect2i(128, 166, 35, 35),
	Rect2i(175, 139, 35, 35), Rect2i(208, 165, 35, 35), Rect2i(240, 124, 35, 35), Rect2i(243, 159, 35, 35),
	Rect2i(279, 142, 35, 35), Rect2i(127, 131, 35, 35)]

## Gewähltes Kästchen (0–17), −1 = keins
var selected := -1


func _ready() -> void:
	%Image.texture = load(IMAGE) if ResourceLoader.exists(IMAGE) else null
	select(-1)
	Music.push(MusicTrack.by_id(MUSIC))


func select(index: int) -> void:
	selected = clampi(index, -1, BOXES.size() - 1)
	%Frame.visible = selected >= 0
	%Text.text = ""
	if selected < 0:
		return
	var box := BOXES[selected]
	%Frame.position = Vector2(box.position)
	%Frame.size = Vector2(box.size)
	%Text.text = NltTexts.bbcode(NltTexts.text("CREDITS", selected).replace("\r\n", "\n").replace("\r", "\n"))


## Bildschirmpunkt → Originalpixel (Bild mittig, Seitenverhältnis erhalten)
func to_original(point: Vector2) -> Vector2:
	var area: Vector2 = (%Root as Control).size
	var factor := minf(area.x / ORIGINAL.x, area.y / ORIGINAL.y)
	var origin := (area - ORIGINAL * factor) / 2
	return (point - origin) / factor


## Kästchen unter einem Originalpixel, −1 = keins
static func box_at(point: Vector2) -> int:
	for i in BOXES.size():
		if Rect2(BOXES[i]).has_point(point):
			return i
	return -1


func close() -> void:
	Music.pop()
	finished.emit(null)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var index := box_at(to_original(event.position))
		if index >= 0 and index != selected:
			select(index)
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		match event.keycode:
			KEY_LEFT, KEY_UP:
				select(maxi(selected - 1, 0))
			KEY_RIGHT, KEY_DOWN:
				select(mini(selected + 1, BOXES.size() - 1))
			KEY_PAGEUP, KEY_HOME:
				select(0)
			KEY_PAGEDOWN, KEY_END:
				select(BOXES.size() - 1)
			KEY_ESCAPE:
				close()
