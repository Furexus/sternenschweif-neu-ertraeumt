class_name CarryingRules
extends RefCounted
## Schnittstelle von Traglast und Bewegung (`Ruleset.carrying`, G2.5): wie viel ein Held tragen
## kann und wie weit er im Kampf je Runde kommt. Das getragene Gewicht rechnet der Held selbst
## (`Hero.carried_weight`). Die Umsetzung für DSA2 ist `CarryingDSA2`.


## Höchstlast in Unzen
func max_load(_hero: Hero) -> int:
	_missing("max_load")
	return 0


## Darf der Held noch etwas aufnehmen (Kauf, Beute, Fund)?
func can_take_more(_hero: Hero) -> bool:
	_missing("can_take_more")
	return true


## Bewegungspunkte je Kampfrunde aus Last und KK (ohne Zauber wie Axxeleratus)
func movement_points(_hero: Hero) -> int:
	_missing("movement_points")
	return 8


## Laststufen für Anzeigen (Inventar-Tooltips): je Stufe Vector2i(Last in Unzen, ab der sie gilt, BP)
func movement_steps(_hero: Hero) -> Array[Vector2i]:
	return []


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
