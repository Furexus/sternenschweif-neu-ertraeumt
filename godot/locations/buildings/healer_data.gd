@tool
class_name HealerData
extends BuildingData
## Heiler (HEALER.DAT, `GEBAEUDE.md`).

@export var price_percent := 0
## Wahrscheinlichkeit eines Fehlschlags in Prozent
@export var failure_percent := 0
## Kann Versteinerung aufheben
@export var cures_petrification := false
