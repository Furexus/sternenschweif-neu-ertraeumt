class_name LocationState
extends Resource
## Was sich an einem Ort (einer Karte) gegenüber der Kartenszene geändert hat, für den Spielstand
## (`GameState.location`, G1.5). Gespeichert wird, was `@export` ist (`SaveCodec`).
##
## - `revealed`: aufgedeckte Felder der Automap (Original `AMAPWTCH.DAT` im `TEMP`-Block); die
##   Automap schreibt direkt hinein.
## - `tiles`, `walkable`: dauerhafte Kartenänderungen aus Ereignissen.
## - `objects`: Zustand der Feldobjekte (Knoten unter `Fields` der Kartenszene, z. B. `Door`), je
##   Knotenname die Felder, die das Objekt in `PERSISTENT` nennt. `MapLoader` schreibt sie beim
##   Verlassen der Karte und beim Speichern hinein und setzt sie beim Laden der Karte wieder ein.

@export var revealed: Dictionary[Vector2i, bool] = {}
## Kartenänderungen der Ereignisse (Knoten `map_change`): Feld → Kachelnummer der Kartenszene, −1 =
## Kachel entfernt; Feld → begehbar ja/nein (`walkable`/`blocked`). `MapLoader` setzt sie beim Laden ein.
@export var tiles: Dictionary[Vector2i, int] = {}
@export var walkable: Dictionary[Vector2i, bool] = {}
@export var objects: Dictionary[String, Dictionary] = {}
