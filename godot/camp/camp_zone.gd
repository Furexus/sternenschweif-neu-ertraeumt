@tool
class_name CampZone
extends TileMapLayer
## Was nachts im Lager einer Stadt oder eines Dungeons geschehen kann (G5.7, `docs/regeln/REISE.md` §8 „Lager in Stadt
## und Dungeon“). Je Regel eine Ebene unter `Camp` in der Kartenszene, wie die Ereignisauslöser (`EventTrigger`) in einer
## von 32 Farben mit 40 % Deckkraft. Das Original kennt je Karte eine Regel (`whole_map`); gemalte Felder einer anderen
## Ebene gehen auf diesen Feldern vor (Erweiterung des Ports, z. B. ein ruhiger Raum im Dungeon).
##
## Ein Vorfall kommt einmal je Nacht mit W100 ≤ `chance` ohne bzw. `guarded_chance` mit Wache; was er ist,
## sagt `incident`. Vorbefüllt mit `tools/lager_godot.py` (Dieb in den Städten, Kampftabelle je Dungeon).

enum Incident {
	NONE,    ## nichts
	THIEF,   ## ein Dieb nimmt einem Helden einen Gegenstand (Stadt)
	FIGHT,   ## Lagerkampf nach `fights` (Dungeon)
}

@export var incident := Incident.NONE
## Vorfallchance je Nacht in Prozent ohne Wache (Original 25)
@export_range(0, 100) var chance := 25
## … mit Wache in der ersten Schicht (Original 15)
@export_range(0, 100) var guarded_chance := 15
## Gilt auf der ganzen Karte (gemalte Felder anderer Ebenen gehen vor)
@export var whole_map := true
## Kampftabelle (`incident == FIGHT`): der erste Eintrag mit W100 ≤ `up_to`
@export var fights: Array[CampBattle] = []
## Farbe im Editor (Index in `EventTrigger.PALETTE`)
@export_range(0, 31) var color_index := 0:
	set(value):
		color_index = value
		_apply_color()


func _ready() -> void:
	_apply_color()
	if not Engine.is_editor_hint():
		visible = false


func _apply_color() -> void:
	var color := EventTrigger.PALETTE[posmod(color_index, EventTrigger.PALETTE.size())]
	color.a = EventTrigger.OPACITY
	self_modulate = color


## Gilt die Ebene auf `field`? (gemalt oder ganze Karte)
func covers(field: Vector2i) -> bool:
	return get_cell_source_id(field) != -1


## Die Gegnergruppen eines Lagerkampfs: W100 wählt den Eintrag, Alternativen mit gleicher Wahrscheinlichkeit, dann je
## Gruppe ihre Chance (fehlt eine, fehlen die folgenden). Leer = kein Kampf. `dice` liefert `roll(n)` (W n).
func pick_groups(dice: Object) -> Array[CampEnemyGroup]:
	var result: Array[CampEnemyGroup] = []
	if dice is Dice:
		dice.about(I18n.t("Lagerkampf: welche Gegner"))
	var w100: int = dice.roll(100)
	var entry: CampBattle = null
	for fight in fights:
		if fight != null and w100 <= fight.up_to:
			entry = fight
			break
	while entry != null and not entry.alternatives.is_empty():
		if dice is Dice:
			dice.about(I18n.t("Lagerkampf: welche Gegner"))
		entry = entry.alternatives[dice.roll(entry.alternatives.size()) - 1]
	if entry == null:
		return result
	for group in entry.groups:
		# Original W10 ≤ 5; Zehnerchancen mit dem W10, sonst W100
		if group.chance < 100:
			if dice is Dice:
				dice.about(I18n.t("Lagerkampf: weitere Gegnergruppe"))
			@warning_ignore("integer_division")
			var missed: bool = dice.roll(10) > group.chance / 10 if group.chance % 10 == 0 else dice.roll(100) > group.chance
			if missed:
				break
		result.append(group)
	return result
