@tool
class_name MapLayout
extends Node2D
## Layout einer Karte (Fahrplan G3.1, `docs/formate/KARTENSZENEN.md`): die Szene, die man im
## 2D-Editor bemalt. Die Originalkarten erzeugt `tools/karten_godot.py` nach
## `locations/maps/<KARTE>.tscn`; eigene Karten (z. B. `locations/maps/testmap.tscn`) erben davon
## oder malen in eine eigene Ebene.
##
## `Grid` ist die Quelle der Wahrheit: Das TileSet der Karte traegt je Kachel Custom-Data
## (`model`, `rotation`, `walkable`, `has_floor`, `walls`), daraus baut `map_loader.gd` die 3D-Welt
## und die Automap zeigt dieselben Kacheln. `Start` traegt den Startpfeil (Atlasspalte =
## Blickrichtung 0=N 1=O 2=S 3=W, `tools/pfeile.py`), nur Editor-Hilfe.

## Beschriftung je Feld (INF-Datei des Originals), erscheint in der Automap beim Anklicken
@export var labels: Dictionary[Vector2i, String] = {}


func grid() -> TileMapLayer:
	return get_node("Grid")


## Startpfeil oder null
func start_layer() -> TileMapLayer:
	return get_node_or_null("Start")
