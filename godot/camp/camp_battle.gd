@tool
class_name CampBattle
extends Resource
## Ein Eintrag der Kampftabelle eines Lagers im Dungeon (`CampZone.fights`): Der W100 der Nacht wählt den
## ersten Eintrag mit W100 ≤ `up_to`. Er hat entweder Gegnergruppen (`groups`; leer = kein Kampf) oder Alternativen,
## von denen eine gleich wahrscheinlich gilt (die „allgemeine“ Auswahl des Originals mit W4).

## Obergrenze des W100 für diesen Eintrag (bei Alternativen ohne Bedeutung)
@export_range(1, 100) var up_to := 100
@export var groups: Array[CampEnemyGroup] = []
@export var alternatives: Array[CampBattle] = []
