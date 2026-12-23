@tool
class_name DiceCountLayout
extends Resource
## Anordnung und Schrift der Würfel für eine bestimmte Würfelanzahl im Würfelfenster
## (docs/formate/WUERFELFENSTER.md). DiceWindow hält neun davon, Index = Anzahl − 1.
## Jede Änderung meldet `changed`, damit die Editor-Vorschau sofort nachzieht.

## Schriftgröße der Zahlen in Bildschirmpixeln
@export var d6_font_size := 14:
	set(value):
		d6_font_size = value
		emit_changed()
@export var d20_font_size := 10:
	set(value):
		d20_font_size = value
		emit_changed()
## Größe der Würfel (1 = füllt eine Rasterzelle)
@export_range(0.1, 3.0, 0.01) var die_scale := 1.0:
	set(value):
		die_scale = value
		emit_changed()
## Abstand der Würfel voneinander (1 = Rasterzelle); kleiner rückt sie zusammen
@export_range(0.1, 2.0, 0.01) var spacing := 1.0:
	set(value):
		spacing = value
		emit_changed()
## Verschiebung aller Würfel in Rasterzellen (x nach rechts, y nach unten)
@export var offset := Vector2.ZERO:
	set(value):
		offset = value
		emit_changed()
## Eigene Lage je Würfel in Rasterzellen (Spalte, Zeile; 0–2, Zeile 0 oben). Leer = Anordnung wie
## die Augen eines Würfels; sonst braucht es genau so viele Einträge wie Würfel.
@export var positions := PackedVector2Array():
	set(value):
		positions = value
		emit_changed()


static func create(d6_size: int, d20_size: int, scale: float) -> DiceCountLayout:
	var layout := DiceCountLayout.new()
	layout.d6_font_size = d6_size
	layout.d20_font_size = d20_size
	layout.die_scale = scale
	return layout
