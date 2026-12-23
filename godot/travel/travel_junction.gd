@tool
class_name TravelJunction
extends Marker2D
## Eine Kreuzung des Wegenetzes (POINT.DAT, `docs/regeln/REISE.md` §2–§3). Ihre Richtungen ergeben
## sich aus den angrenzenden `TravelRoute`s (`JunctionGraph`). Führt sie in einen Ort, stehen Karte,
## Feld und Blick der Ankunft hier (wie im Original bei der
## Ankunft in einer Stadt bzw. an einem besonderen Ort).

## Kreuzungs-ID (POINT Byte 0, darauf verweisen die Routen); eigene Kreuzungen ab 1000
@export var id := 0
## Zu Spielbeginn bekannte Richtungen (POINT Byte 1, Bit = 1 << Richtung 0 = N … 7 = NW)
@export_flags("N", "NO", "O", "SO", "S", "SW", "W", "NW") var known_directions_at_start := 0
@export_group("Ankunft")
## Karte, die die Gruppe beim Erreichen der Kreuzung betritt (leer = keine)
@export var arrival_map := ""
@export var arrival_field := Vector2i.ZERO
## Blickrichtung 0 = N, 1 = O, 2 = S, 3 = W
@export_range(0, 3) var arrival_facing := 0


func leads_to_location() -> bool:
	return not arrival_map.is_empty()
