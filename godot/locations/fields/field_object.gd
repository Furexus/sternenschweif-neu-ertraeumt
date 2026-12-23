@tool
class_name FieldObject
extends Node2D
## Grundlage der Feldobjekte einer Kartenszene (`MapLayout`, Knoten `Fields`) mit eigenen Werten im Inspector:
## Feld (`cell`), Einrasten beim Ziehen im 2D-Editor, Kennzeichen im Editor (`_draw_marker`). Unterklassen:
## `Stairs`, `Stash`, `Trap`, `Teleporter`, `Lever` (Tür und Truhe sind eigene Klassen, `Door`, `Chest`).
## Im Spiel liegt die Kartenszene nicht im Baum; `MapLoader` sammelt die Objekte (`objects_at`), `LocationEvents`
## löst sie aus.

## Kantenlänge einer Kachel der Layout-Ebene in Pixeln
const TILE := 16

## Feld des Objekts
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value * TILE)
		queue_redraw()
## Nur mit dieser Blickrichtung der Gruppe (keine gesetzt = jede)
@export_flags("Nord", "Ost", "Süd", "West") var facings := 0


func _init() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	# Im Editor gezogen: auf das nächste Feld einrasten
	if what == NOTIFICATION_TRANSFORM_CHANGED and position != Vector2(cell * TILE):
		cell = Vector2i((position / TILE).round())


## Gilt das Objekt für diese Blickrichtung?
func faces(facing: int) -> bool:
	return facings == 0 or facing < 0 or facings & (1 << facing) != 0


func _draw() -> void:
	if Engine.is_editor_hint():
		_draw_marker()


## Kennzeichen im 2D-Editor (Unterklassen)
func _draw_marker() -> void:
	pass


## Ein Buchstabe im Kasten als Kennzeichen
func _draw_letter(letter: String, colour: Color) -> void:
	draw_rect(Rect2(Vector2(2, 2), Vector2(TILE - 4, TILE - 4)), colour, false, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(4, TILE - 4), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, colour)
