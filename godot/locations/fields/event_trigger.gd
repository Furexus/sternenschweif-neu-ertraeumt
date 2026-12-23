@tool
class_name EventTrigger
extends TileMapLayer
## Auslöser eines Ereignisses der Editor-Dateien in einer Karte (Fahrplan G5.2, `docs/formate/KARTENSZENEN.md`
## „Ereignisauslöser“). Je Ereignis eine Ebene unter `Events` in der Kartenszene; gemalt wird, wo es
## auslösen kann. Voraussetzungen, Chance und Wiederholung stehen im Startknoten des Ereignisses, hier
## steht nur der Ort. Ein Ereignis darf mehrere Ebenen haben (z. B. Feldwechsel auf vier Feldern und Blick
## auf ein fünftes).
##
## Jede Ebene zeigt sich im Editor in einer von 32 Farben (`color_index`) mit 40 % Deckkraft; im Spiel ist
## sie unsichtbar, `MapLoader` liest sie einmal in seinen Auslöser-Index (`event_triggers`).
##
## Vorbefüllt aus den Ortsangaben der Editor-Dateien: `tools/dsa_ereignisse/ausloeser.py`.

## Wie das Ereignis auslöst (Bits von `kinds`)
const ENTER := 1    ## Feldwechsel auf ein gemaltes Feld
const LOOK := 2     ## Blick auf ein gemaltes Feld (die Gruppe steht davor und schaut hin)
const BUMP := 4     ## Schritt gegen ein gemaltes Feld (gesperrt; z. B. eine Hausfront)
const ARRIVE := 8   ## Betreten der Karte (Felder egal)

## Welches Feld gemalt ist: das Ziel (betreten, angeschaut, angerempelt) oder das Feld, auf dem die Gruppe
## dabei steht (Wohnhaus-Tipps W3: das Standfeld vor einer Hausfront)
enum Origin { TARGET, STANDING }

const OPACITY := 0.4
const PALETTE: Array[Color] = [
	Color("ff0000"), Color("00ff00"), Color("0000ff"), Color("ffff00"), Color("ff00ff"), Color("00ffff"),
	Color("ff8000"), Color("80ff00"), Color("00ff80"), Color("0080ff"), Color("8000ff"), Color("ff0080"),
	Color("ff4040"), Color("40ff40"), Color("4040ff"), Color("ffc000"), Color("c0ff00"), Color("00ffc0"),
	Color("00c0ff"), Color("c000ff"), Color("ff00c0"), Color("ff6060"), Color("a0ff60"), Color("60a0ff"),
	Color("ffa060"), Color("60ffa0"), Color("a060ff"), Color("ff60a0"), Color("e0e000"), Color("00e0e0"),
	Color("e000e0"), Color("ffffff"),
]

## Ereignis in den Editor-Dateien („binge2.B2-12“)
@export var event_id := ""
@export_flags("Feldwechsel auf", "Blick auf", "Schritt gegen", "Betreten der Karte") var kinds := ENTER
## Löst auf jedem Feld der Karte aus (gemalte Felder zählen dann nicht), z. B. „jeder Feldwechsel“
@export var whole_map := false
## Nur mit dieser Blickrichtung der Gruppe (keine gesetzt = jede)
@export_flags("Nord", "Ost", "Süd", "West") var facings := 0
@export var origin := Origin.TARGET
## Nur solange auf dem Feld eines dieser Modelle steht (leer = immer). Im Original hängt „Blick auf“ am Objektcode
## des Modells; ist z. B. ein Netz zerschnitten oder Geröll weggeräumt, löst das Ereignis dort nicht mehr aus.
@export var only_models := PackedStringArray()
## Farbe im Editor (Index in `PALETTE`)
@export_range(0, 31) var color_index := 0:
	set(value):
		color_index = value
		_apply_color()


func _ready() -> void:
	_apply_color()
	if not Engine.is_editor_hint():
		visible = false


func _apply_color() -> void:
	var color := PALETTE[posmod(color_index, PALETTE.size())]
	color.a = OPACITY
	self_modulate = color


## Löst die Ebene bei `kind` (eine der Konstanten) auf `field` mit Blickrichtung `facing` aus? `field` ist
## das Ziel bzw. bei `Origin.STANDING` das Standfeld.
func fires(kind: int, field: Vector2i, facing: int) -> bool:
	if kinds & kind == 0:
		return false
	if facings != 0 and facing >= 0 and facings & (1 << facing) == 0:
		return false
	return whole_map or kind == ARRIVE or get_cell_source_id(field) != -1
