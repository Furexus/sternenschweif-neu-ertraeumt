@tool
class_name DragonEnemy
extends FightEnemy
## Arkandor im Endkampf 0x493 (Monster 51, KAMPF.md 16.5): ein Gegner ohne eigene Figur – der Drache wird aus den
## Teilen von DR_PARTS.ACE gezeichnet (`Dragon`). Sein Leib bedeckt die Brettfelder mit dem Wert 0xFD:
## Wer eines davon anklickt, greift den Drachen an (das Original setzt die Marke des Drachen dorthin).
## Er sperrt keine Sichtlinie (Feldwert 10 ist frei, wenn es Arkandor ist; 0xFD sperrt nie).

## Brettfelder des Leibs (x = Spalte, y = Zeile)
@export var body_fields: Array[Vector2i] = []

## Ablauf und Darstellung des Kampfs (`Dragon`); ohne ihn bleibt der Drache unsichtbar und reglos
var controller: Dragon


func occupied_fields() -> Array[Vector2i]:
	var fields: Array[Vector2i] = [cell]
	for field in body_fields:
		if field != cell:
			fields.append(field)
	return fields


func prepare() -> void:
	super.prepare()
	# Gegnerblatt füllen: Arkandor hat mindestens 500 LE
	if max_life < Dragon.MIN_LIFE:
		max_life = Dragon.MIN_LIFE
		life = max_life


func blocks_sight() -> bool:
	return false


## Der Drache dreht sich nicht als Ganzes
func face_towards(_field: Vector2i, _turn_time: float) -> void:
	pass


## Treffer im Nahkampf (Parade-Folge: der Hals fährt in eine zufällige Stellung) und
## Zaubertreffer; alles andere zeigt der Drache nicht
func perform(base: String, _fps: float) -> void:
	if controller == null:
		return
	match base:
		"parry":
			await controller.flinch()
		"magic_hit":
			await controller.spell_hit()

