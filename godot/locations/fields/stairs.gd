@tool
class_name Stairs
extends FieldObject
## Treppe, Luke oder Ausgang als Feldobjekt (G5.3): Schaut die Gruppe darauf, wechselt sie auf eine andere Karte
## bzw. ein anderes Feld (`target_map`, `target_cell`, `target_facing`) oder verlässt den Dungeon zur Reise
## (`exit_name`, Ausgänge in `TravelPlaces`). Optional kommt vorher ein Text, als Frage mit Ja/Nein (`ask`);
## bei „Nein“ dreht sich die Gruppe um (Sumpfausgänge). Die Originaltreppen schreibt
## `tools/feldobjekte_godot.py` in die Kartenszenen.

## Zielkarte (leer = dieselbe Karte)
@export var target_map := ""
@export var target_cell := Vector2i.ZERO
## Blick nach dem Wechsel (−1 = behalten; 0 N, 1 O, 2 S, 3 W)
@export_range(-1, 3) var target_facing := -1
## Statt der Zielkarte den Dungeon über diesen Ausgang verlassen (z. B. „binge7“ oder eine Kreuzungsnummer)
@export var exit_name := ""
@export_group("Text")
## Text vorher (LTX-Datei ohne Endung und Nummer, `NltTexts`); leer = keiner
@export var text_file := ""
@export var text_index := 0
## Der Text ist eine Frage; nur „Ja“ wechselt, „Nein“ dreht die Gruppe um
@export var ask := false


## Die Treppe benutzen
func use() -> void:
	if not text_file.is_empty():
		var text := NltTexts.text(text_file, text_index)
		if ask:
			if not await Ui.confirm(text):
				EventLocation.face(GameState.active().facing + 2)
				return
		else:
			await Ui.message(text)
	if not exit_name.is_empty():
		var exit := TravelPlaces.dungeon_exit(exit_name)
		if exit < 0:
			push_warning("Stairs: Ausgang %s unbekannt" % exit_name)
		else:
			TravelPlaces.leave_to(exit)
		return
	EventLocation.travel(target_map, target_cell, target_facing)


func _draw_marker() -> void:
	_draw_letter("A" if not exit_name.is_empty() else "T", Color(0.9, 0.8, 0.3))
