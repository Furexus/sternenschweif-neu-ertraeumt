class_name TravelPosition
extends Resource
## Wo eine Gruppe auf der Weltkarte steht (wie im Original,
## `docs/regeln/REISE.md` §7): an einer Kreuzung oder mitten in einem Abschnitt, mit dem geplanten
## Weg und dem Eilmarsch. Gehört zur Gruppe (`Party.travel`) und damit in den Spielstand.

## Kreuzung, an der die Gruppe steht bzw. von der sie in den Abschnitt aufgebrochen ist
@export var junction := 0
## Abschnitt, in dem sie unterwegs ist (−1 = sie steht an `junction`)
@export var section := -1
## Läuft sie den Abschnitt vom Ende zum Anfang?
@export var backwards := false
## Fortschritt im Abschnitt in Wegeinheiten (0 bis Länge × 1000)
@export var progress := 0
## Weitere Abschnitte des laufenden Wegs bis zum Halt bzw. Ziel, der Reihe nach
@export var plan := PackedInt32Array()
## Ziel des geplanten Wegs (Kreuzung, −1 = nur bis zum nächsten Halt)
@export var target := -1
## Eilmarsch
@export var forced_march := false
## Bootsfahrt mit festem Tempo
@export var boat := false
## Landschaft des laufenden bzw. zuletzt gelaufenen Abschnitts (für Lagergefecht, Kälte, Vorräte)
@export var landscape := 0
## Die Abendfrage („Es wird schon dunkel …“) kam schon in diesem Abschnitt
@export var evening_asked := false
## Kreuzung, an der der laufende Weg begann, und die Abschnitte, die schon hinter der Gruppe liegen
## (rote Wegline bis zum Halt); −1 nach dem Umdrehen mitten im Abschnitt
@export var trip_start := 0
@export var walked := PackedInt32Array()


func is_at_junction() -> bool:
	return section < 0


## An einer Kreuzung stehen bleiben
func stop_at(junction_id: int) -> void:
	junction = junction_id
	section = -1
	backwards = false
	progress = 0
