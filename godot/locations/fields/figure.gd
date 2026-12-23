@tool
class_name Figure
extends FieldObject
## Ein Modell auf einem Feld, das nur bei bestimmten Werten eines Merkers zu sehen ist (G6.3), z. B. der Poltergeist im
## Phex-Tempel (PH_GHOST auf (26,17), solange `phextempel_poltergeist_state` 1 oder 3 ist; das Original zeichnet ihn als
## Objekt der Ansicht). `MapLoader` baut das Modell und schaltet es bei jeder Änderung des Merkers.

## Modelldatei des Originals (z. B. `PH_GHOST.3D`, `tools/nltmap.py export` → `assets/nlt/modelle/`)
@export var model := ""
## Merker und die Werte, bei denen die Figur steht (leer = immer)
@export var flag: StringName = &""
@export var values: Array[int] = []
## Drehung 0 N, 1 O, 2 S, 3 W
@export_range(0, 3) var turn := 0
## Das Feld ist nicht begehbar, solange die Figur steht (Möbel wie Esse, Fass, Schrein; der Poltergeist sperrt über sein
## Ereignis)
@export var blocks := false


## Steht die Figur gerade da?
func shown() -> bool:
	if Engine.is_editor_hint():
		return true
	return flag == &"" or values.is_empty() or GameState.world.flag(flag) in values


func _draw_marker() -> void:
	_draw_letter("F", Color(0.9, 0.9, 0.6))
