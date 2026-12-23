@tool
extends Item
class_name Food
## Nahrungsmittel (`ITEMS.DAT` Bit "Nahrung" gesetzt).

## Was der Gegenstand stillt, `ITEMS.DAT` Byte 4 bei Nahrung.
enum Satiation { THIRST, HUNGER }
## Fuellstand eines Getraenks (Inventarplatz Byte 4, Bit 1 halb leer, Bit 2 leer). Nur der
## Wasserschlauch wird stufenweise leer (`ItemRules.consume`); er bekommt dafuer ein eigenes Exemplar.
enum Fill { FULL, HALF, EMPTY }

@export_group("Nahrung")
@export var satiates: Satiation = Satiation.HUNGER
## `ITEMS.DAT` Byte 5 bei Nahrung: Wirksamkeit in Prozent.
@export_range(0, 100) var effectiveness_percent: int = 0
@export var fill: Fill = Fill.FULL
