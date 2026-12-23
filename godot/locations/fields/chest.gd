@tool
class_name Chest
extends Node2D
## Truhe als Feldobjekt einer Kartenszene (`MapLayout`, Knoten `Fields`), wie die Tür (`Door`): Inhalt, Geld,
## Schloss, Schlüssel und Falle stehen im Inspector. Beim Ziehen im 2D-Editor rastet sie auf das Feld ein.
## Die Originaltruhen schreibt `tools/truhen_godot.py` aus CHEST.DAT in die Kartenszenen.
##
## Schaut die Gruppe auf das Feld (`LocationEvents`), öffnet und leert `ChestLock.open` sie (Ablauf wie im
## Original, `docs/regeln/DUNGEONS.md` §2). Truhen mit eigener Ereignislogik (z. B. PT16 Phexenhelm) stehen auf
## „nur per Auslöser“; ihr Ereignis öffnet sie mit der Engine-Funktion `chest(n)` (`chest_number`).

## Sonderöffnung (CHEST.DAT Byte 6): Gußeisenschlüssel bzw. Ordensburg-Auftrag
enum Special { NONE = -1, CAST_IRON_KEY = 0, ORDER_QUEST = 1 }
## Falle bei einem misslungenen Versuch (Byte 7)
enum Trap { NONE = -1, LIGHT_INJURY = 0, GAS = 1, POISON_THORN = 2, IGNIFAXIUS = 3, BANE_DUST = 4 }

## Kantenlänge einer Kachel der Layout-Ebene in Pixeln
const TILE := 16
## Felder, die der Spielstand je Truhe festhält (`MapLoader.store_fields`, `LocationState`)
const PERSISTENT: PackedStringArray = ["locked", "attempts", "message", "money_silver", "contents"]

## Feld der Truhe
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		position = Vector2(value * TILE)
		queue_redraw()
## Satz in CHEST.DAT (Herkunft; Ereignisse öffnen die Truhe über diese Nummer), −1 = eigene Truhe
@export var chest_number := -1
## Inhalt: Gegenstände mit Anzahl
@export var contents: Array[ItemStack] = []:
	set(value):
		contents = value
		queue_redraw()
## Geld in Silberstücken
@export var money_silver := 0
@export var locked := true:
	set(value):
		locked = value
		queue_redraw()
## Schlosstyp 0–15: Schwellen für Gewalt, Schloss knacken und Foramen (`ChestLock.DIFFICULTY`); 15 geht auch
## unverschlossen nur mit Sonderöffnung auf
@export_range(0, 15) var lock_type := 0
## Gegenstände, die eine Truhe mit Schlosstyp 11 oder 13 öffnen, wenn ein Held der Gruppe einen davon trägt
@export var keys: Array[Item] = []
@export var special := Special.NONE
@export var trap := Trap.NONE
## Hinweis „Kriegskasse“ beim ersten Öffnen (CH17, Byte 11)
@export var message := false

@export_group("Nur per Auslöser")
## Die Truhe öffnet nur ihr Ereignis (`chest(n)`), nie der Blick allein
@export var trigger_only := false

## Zahl der Versuche
var attempts := 0


func _init() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	# Im Editor gezogen: auf das nächste Feld einrasten
	if what == NOTIFICATION_TRANSFORM_CHANGED and position != Vector2(cell * TILE):
		cell = Vector2i((position / TILE).round())


## Kennzeichen im 2D-Editor: brauner Kasten (Rahmen rot = verschlossen, grün = offen), gelber Punkt = Inhalt
## oder Geld, blauer = nur per Auslöser. Im Spiel liegt die Kartenszene nicht im Baum, zeichnet also nie.
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_rect(Rect2(Vector2(3, 5), Vector2(TILE - 6, TILE - 9)), Color(0.55, 0.33, 0.12))
	draw_rect(Rect2(Vector2(3, 5), Vector2(TILE - 6, TILE - 9)),
		Color(0.95, 0.25, 0.2) if locked else Color(0.3, 0.9, 0.3), false, 1.0)
	if not contents.is_empty() or money_silver > 0:
		draw_circle(Vector2(4, 3), 2.0, Color(1, 0.85, 0.1))
	if trigger_only:
		draw_circle(Vector2(TILE - 4, 3), 2.0, Color(0.3, 0.6, 1))
