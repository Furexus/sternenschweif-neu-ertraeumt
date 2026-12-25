class_name FightDoors
extends RefCounted
## Türen der eigenen Mauern (A122, `FightDecor`), die sich im Kampf öffnen lassen (Nutzerwunsch 22.12.2026): Wer beim
## Bewegen eine geschlossene Tür anklickt, läuft hin und öffnet sie für `BP` Bewegungspunkte. Dahinter geht es hinaus –
## wie über den Brettrand, auch für fliehende Gegner – oder, wenn dort noch Brett ist, in den nächsten Raum.
##
## Eine Tür besteht aus vier Mauerstücken nebeneinander: `<stil>/<high|low><T|U><0–3>`, offen `O` statt `T` und `Q` statt
## `U`. Die mittleren zwei sind der Durchgang. Der Zustand steht damit in `decor_placements` und im Spielstand.

const BP := 2
const OPENED := {"T": "O", "U": "Q"}
const TEXT_OPENS := "%s öffnet die Tür."
const TEXT_LOCKED := "Die Tür ist von außen verriegelt."


## Buchstabe des Mauerstücks (T, U = zu, O, Q = offen), leer für alles andere
static func letter(entry: Dictionary) -> String:
	var piece := (entry.name as String).get_slice("/", 1)
	if not "/" in entry.name or piece.length() < 5:
		return ""
	var form := piece[piece.length() - 2]
	return form if form in "TUOQ" else ""


static func _part(entry: Dictionary) -> int:
	return int((entry.name as String).right(1))


## Richtung, in der die Stücke nebeneinander liegen, und Seite, zu der die Tür aufgeht
static func _along(form: String) -> Vector2i:
	return Vector2i(1, 0) if form in "TO" else Vector2i(0, 1)


static func front(entry: Dictionary) -> Vector2i:
	return Vector2i(0, -1) if letter(entry) in "TO" else Vector2i(1, 0)


## Die Stücke der geschlossenen Tür auf `field`; leer, wenn dort keine ist
static func closed_at(scene: FightScene, field: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found := {}
	for entry: Dictionary in scene.decor_placements:
		if letter(entry) in ["T", "U"]:
			found[Vector2i(int(entry.x), int(entry.y))] = entry
	if not found.has(field):
		return out
	var form := letter(found[field])
	var first := field - _along(form) * _part(found[field])
	for i in FightDecor.WALL_PERIOD:
		var part: Dictionary = found.get(first + _along(form) * i, {})
		if not part.is_empty() and letter(part) == form and _part(part) == i:
			out.append(part)
	return out


## Felder vor dem Durchgang der Tür
static func fields_before(door: Array[Dictionary]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for entry in door:
		if _part(entry) in [1, 2]:
			out.append(Vector2i(int(entry.x), int(entry.y)) + front(entry))
	return out


## Durchgang der geschlossenen Tür, soweit er auf dem Brett weiterführt
static func openings(scene: FightScene, door: Array[Dictionary]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for entry in door:
		var field := Vector2i(int(entry.x), int(entry.y))
		if _part(entry) in [1, 2] and scene._leads_on(field):
			out.append(field)
	return out


static func open(scene: FightScene, door: Array[Dictionary]) -> void:
	for entry in door:
		FightDecor.erase(scene, entry)
		var piece: String = entry.name
		entry.name = piece.left(-2) + OPENED[letter(entry)] + piece.right(1)
		FightDecor.draw(scene, entry)
	Audio.play_fx(Fx.DOOR_OPEN)


## Durchgänge aller offenen Türen
static func passages(scene: FightScene) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for entry: Dictionary in scene.decor_placements:
		if letter(entry) in ["O", "Q"] and _part(entry) in [1, 2]:
			out.append(Vector2i(int(entry.x), int(entry.y)))
	return out
