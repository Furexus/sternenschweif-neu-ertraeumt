@tool
class_name SkyPreview
extends Control
## Vorschau des modernen Himmels im Editor (Nutzerwunsch 07.11.2026): alle fünf Wetterstufen nebeneinander, wie im
## Spiel gerechnet (`LocationSky`, Palettenbegrenzer mit Zusatzfarben). Die Zusatzfarben je Wetterstufe (`steps`, die
## Datei `sky_steps.tres`) hier im Inspector einstellen; die Bilder folgen sofort. Mit Strg+S gespeichert, gelten sie im
## Spiel (`LocationSky.steps` liest dieselbe Datei).
##
## Szene im Editor öffnen (`locations/sky/SkyPreview.tscn`); `hour` und `winter` wählen Tageszeit und Jahreszeit,
## `palette` die Szenenpalette („ohne“ = ohne Begrenzer, volle Farben); die Wolken ziehen von selbst.

const LEVEL_NAMES: PackedStringArray = ["0 klar", "1 leicht bewölkt", "2 bewölkt", "3 Regen", "4 Unwetter"]
const NO_PALETTE := "ohne"

## Zusatzfarben je Wetterstufe – dieselbe Datei wie im Spiel
@export var steps: SkySteps = preload("res://locations/sky/sky_steps.tres")
## Uhrzeit (Stunden), Winter (Schnee statt Regen)
@export_range(0.0, 24.0, 0.25) var hour := 12.0
@export var winter := false
## Szenenpalette des Begrenzers („ohne“ = volle Farben)
@export_enum("TOWNPAL", "NATPAL", "ALL", "ohne") var palette := "TOWNPAL"
## Blickrichtung (Grad)
@export_range(-180.0, 180.0, 1.0) var view_yaw := 0.0


func _process(_delta: float) -> void:
	var cells := find_children("Level*", "VBoxContainer", true, false)
	for i in cells.size():
		var cell := cells[i] as Control
		var level := clampi(cell.name.trim_prefix("Level").to_int(), 0, SkySteps.LEVELS - 1)
		var sky := cell.get_node_or_null("Screen/View/Sky") as LocationSky
		var camera := cell.get_node_or_null("Screen/View/Camera3D") as Camera3D
		if sky == null or camera == null or not sky.is_node_ready():
			continue
		camera.rotation_degrees.y = view_yaw
		sky.steps = steps
		sky.preview_palette = "" if palette == NO_PALETTE else palette
		var state := SkyState.compute(int(hour * SkyState.TICKS_PER_HOUR), SkyState.Place.CITY, 0, Vector2i(6, 28),
			level, winter)
		sky.apply(state)
		var label := cell.get_node("Label") as Label
		label.text = "%s – %s" % [LEVEL_NAMES[level], _describe(level)]


func _describe(level: int) -> String:
	if palette == NO_PALETTE or steps == null:
		return "volle Farben"
	if not steps.any(level):
		return "nur Ortspalette"
	return "Palette + Verlauf %d, Wolken %d, eigene %d%s" % [steps.gradient(level), steps.clouds(level),
		steps.manual(level).size(), ", Dithering" if steps.dithered(level) else ""]
