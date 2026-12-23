@tool
class_name Teleporter
extends FieldObject
## Teleporter bzw. Wirbel als Feldobjekt (G5.3): Betritt die Gruppe das Feld, setzt er sie auf eines der Ziele
## (`targets`, bei mehreren zufällig) und dreht sie um `turn` Viertel (2 = umdrehen, Umkehrfelder PT8); ohne Ziel
## bleibt sie auf dem Feld und dreht sich nur. `random_facing`: danach in eine zufällige Richtung schauen.
## `target_facings`: feste Blickrichtung je Ziel (0 = N … 3 = W, −1 = wie `turn`). `spin`: Wirbel des Originals –
## Geräusch 0x95, die 3D-Ansicht dreht sich, noch einmal 0x95, dann der Sprung.

## Zielfelder auf derselben Karte (leer = bleiben)
@export var targets: Array[Vector2i] = []
## Drehung in Vierteln im Uhrzeigersinn
@export_range(0, 3) var turn := 0
@export var random_facing := false
## Blickrichtung je Ziel (leer bzw. −1 = `turn`)
@export var target_facings: Array[int] = []
## Wirbel: Geräusch und Drehung vor dem Sprung
@export var spin := false


func _draw_marker() -> void:
	_draw_letter("W", Color(0.6, 0.4, 1))
