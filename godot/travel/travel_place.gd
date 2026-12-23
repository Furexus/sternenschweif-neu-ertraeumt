@tool
class_name TravelPlace
extends Marker2D
## Ein Ort auf der Weltkarte: Stadt, Dorf oder Dungeon mit seinen Kreuzungen. Mehrere Tore eines
## Ortes gelten bei der Zielwahl als ein Ziel (Ortsgruppen des Originals, `REISE.md` §3).
## Wohin die Gruppe beim Erreichen einer Kreuzung kommt, steht an der Kreuzung (`TravelJunction`).

enum Kind { TOWN, VILLAGE, DUNGEON }

@export var display_name := ""
## Kürzel für die Beschriftung der Debug-Ansicht
@export var abbreviation := ""
@export var kind := Kind.TOWN
## Kreuzungs-IDs des Ortes (Tore)
@export var junctions := PackedInt32Array()
