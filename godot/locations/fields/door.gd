@tool
class_name Door
extends Node2D
## Tür als Feldobjekt einer Kartenszene (`MapLayout`, Knoten `Fields`), siehe
## `docs/formate/KARTENSZENEN.md` Abschnitt „Türen“. Wie die Gegner im Kampfbrett ist sie ein
## eigener Knoten statt einer Kachel, weil sie eigene Werte trägt: Schloss, Schlüssel, Zustand.
## Beim Ziehen im 2D-Editor rastet sie auf das Feld ein.
##
## Eine geschlossene Tür sperrt ihr Feld. Versucht die Gruppe hineinzugehen, fragt
## `DoorLock.try_open` (Schlüssel, Gewalt, Schloss knacken, Foramen, Claudibus; Regeln aus
## `docs/regeln/DUNGEONS.md` §3). Geht sie auf, setzt `MapLoader.open_door` die Kachel `open_tile`
## ein; die zeigt den Flügel oben und ist begehbar.

## Zustand wie Byte 6 in DOOR.DAT
enum State { LOCKED, UNLOCKED, OPEN, BROKEN, SEALED }

## Kantenlänge einer Kachel der Layout-Ebene in Pixeln
const TILE := 16
## Felder, die der Spielstand je Tür festhält (`MapLoader.store_fields`, `LocationState`)
const PERSISTENT: PackedStringArray = ["state", "attempts"]

## Feld der Tür
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value * TILE)
		queue_redraw()
## Satz in DOOR.DAT (nur Herkunft, −1 = eigene Tür)
@export var door_number := -1
## Schlosstyp 0–15: Schwellen für Gewalt, Schloss knacken und Foramen (`DoorLock.DIFFICULTY`);
## 13–15 gehen praktisch nur mit Schlüssel auf
@export_range(0, 15) var lock_type := 0
## Gegenstände, die die Tür öffnen, wenn ein Held der Gruppe einen davon trägt
@export var keys: Array[Item] = []:
	set(value):
		keys = value
		queue_redraw()
@export var state := State.LOCKED:
	set(value):
		state = value
		queue_redraw()
## Falle 0 des Originals: Ein misslungener Versuch verletzt die Gruppe (`DoorLock`)
@export var trapped := false
## Merker des Weltzustands: gesetzt, sobald die Falle anderswo entschärft ist (leer = lässt sich nicht entschärfen)
@export var trap_disarmed_flag: StringName = &""
## Kachel (Quelle 0, Atlaskoordinate), die beim Öffnen eingesetzt wird; (−1, −1) = keine
@export var open_tile := Vector2i(-1, -1)

@export_group("Nur per Auslöser")
## Die Tür öffnet sich nur über ein Ereignis (Hebel, Kette, Rätsel …), nie über das Menü
@export var trigger_only := false
## Text beim Versuch, sie zu öffnen (LTX-Datei und Nummer, `NltTexts`); leer = DOOR.LTX 21
@export var trigger_text_file := ""
@export var trigger_text_index := 0

## Die Tür ist aufgegangen (Ereignisse hängen sich hier an, z. B. Kampfhunde hinter Tür 44 in BLUT2)
@warning_ignore("unused_signal")
signal opened(door: Door)

## Zahl der Versuche (Byte 7)
var attempts := 0


func _init() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	# Im Editor gezogen: auf das nächste Feld einrasten
	if what == NOTIFICATION_TRANSFORM_CHANGED and position != Vector2(cell * TILE):
		cell = Vector2i((position / TILE).round())


func is_open() -> bool:
	return state in [State.UNLOCKED, State.OPEN, State.BROKEN]


## Kennzeichen im 2D-Editor: Rahmen (rot = zu, grün = offen), gelber Punkt = braucht Schlüssel,
## blauer = nur per Auslöser. Im Spiel liegt die Kartenszene nicht im Baum, zeichnet also nie.
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var colour := Color(0.3, 0.9, 0.3) if is_open() else Color(0.95, 0.25, 0.2)
	draw_rect(Rect2(Vector2.ONE, Vector2(TILE - 2, TILE - 2)), colour, false, 1.0)
	if not keys.is_empty():
		draw_circle(Vector2(4, 4), 2.0, Color(1, 0.85, 0.1))
	if trigger_only:
		draw_circle(Vector2(TILE - 4, 4), 2.0, Color(0.3, 0.6, 1))
