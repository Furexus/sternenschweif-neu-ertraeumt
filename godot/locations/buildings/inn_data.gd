@tool
class_name InnData
extends BuildingData
## Herberge (INN.DAT, `docs/regeln/RAST_UND_ZEIT.md` §1, `GEBAEUDE.md`).

@export var price_percent := 0
## Herbergsqualitaet: niedriger ist besser (< 8 verbessert, > 15 verschlechtert die Zimmerwahl)
@export var quality := 0
## Wahrscheinlichkeit, dass ein Zimmer frei ist, in Prozent
@export var room_chance_percent := 0
