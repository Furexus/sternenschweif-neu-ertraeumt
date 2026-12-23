@tool
class_name CampEnemyGroup
extends Resource
## Eine Gegnergruppe eines Lagerkampfs im Dungeon (`CampBattle`): Monster, Höchstzahl, Runde, in der
## sie aufs Brett kommt, und die Chance, dass sie überhaupt dabei ist (Original: W10 ≤ 5 = 50 %). Kommt eine Gruppe
## nicht, fehlen auch alle folgenden derselben Auswahl.

## Monster (Nummer in MONSTER.DAT)
@export var monster := 0
## Höchstzahl; gezählt wird Höchstzahl · 10 / (W11 + 9) für die erste Gruppe (mindestens 1), sonst
## Höchstzahl · 10 / (W10 + 10) (`CampRules.dungeon_fight_count`)
@export_range(1, 20) var max_count := 1
## Erscheinungsrunde (0 = gleich zu Beginn)
@export_range(0, 20) var appear_round := 0
## Chance in Prozent, dass die Gruppe dabei ist
@export_range(1, 100) var chance := 100
## Zahl halbieren (Blutzinnen Ebene 2, nur für die zweite und dritte Gruppe)
@export var halved := false
