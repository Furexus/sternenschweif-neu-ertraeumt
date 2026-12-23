@tool
extends Item
class_name Armour
## Rüstungsgegenstand (`ITEMS.DAT` Bit "Rüstung" gesetzt).

## Rüstungsart, `ITEMS.DAT` Byte 4 bei Rüstungen
## (Sternenschweif-Werte - andere Werte als in Schicksalsklinge/
## Schatten über Riva). Lücken in der Nummerierung sind original.
enum ArmourType {
	HELMET = 0x00,
	BRACERS = 0x01,
	LEGGINGS = 0x05,
	SHIELD = 0x09,
	BODY_ARMOUR = 0x0A,
	FOOTWEAR = 0x0E,
}

@export_group("Rüstung")
## Spielzustand: die Rüstung ist zerbrochen. Kaputte Gegenstände lassen
## sich laut `docs/regeln/GEGENSTAENDE.md` nur noch in
## die Hand legen. Wird von `tools/items.py` nicht gesetzt (Start immer heil).
@export var broken: bool = false
## Spielzustand: Abnutzung, mindert den Rüstungsschutz; entsteht nur durch
## Ignifaxius auf einen Helden (`ItemRules.wear_armour`), der Schmied repariert sie.
@export var wear: int = 0
## Spielzustand der Schuhe: steigt unterwegs, bei 10 sind sie hin
@export var shoe_wear: int = 0
@export var armour_type: ArmourType = ArmourType.BODY_ARMOUR
## Index in die Rüstungstabelle des Originals (Rohindex aus `ITEMS.DAT`
## Byte 5). Die aufgelösten Werte darunter stammen aus dieser Tabelle
## (`tools/daten/ruestungstabelle.json`).
@export var armour_table_index: int = 0

@export_subgroup("Schutzwerte")
## Rüstungsschutz (RS): reduziert erlittenen Schaden.
@export var protection: int = 0
## Behinderung (BE): erschwert Aktionen.
@export var encumbrance: int = 0
