@tool
class_name TempleData
extends BuildingData
## Tempel (TEMPLE.DAT, `GEBAEUDE.md`): die Datei fuehrt nur das Geschlecht der Tempeldiener. Den Gott
## liest `tools/referenz_godot.py` aus der Tabelle des Originals.

## Der Gott des Tempels (1–14 wie `GameState.god_name`): Opfer und Wunder gelten ihm
@export_range(1, 14) var god := 1
