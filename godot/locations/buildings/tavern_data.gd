@tool
class_name TavernData
extends BuildingData
## Taverne (TAVERN.DAT, `GEBAEUDE.md`). Das letzte Byte des Datensatzes ist ungeklaert.

@export var price_percent := 0
@export var quality := 0
## Anteil in Prozent, mit dem stündlich Reisende an den Tisch kommen (TAVERN.DAT +5, 0–50)
@export var travellers_percent := 0
