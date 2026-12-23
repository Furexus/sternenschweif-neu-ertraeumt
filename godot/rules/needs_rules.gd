class_name NeedsRules
extends RefCounted
## Schnittstelle der Bedürfnisse (`Ruleset.needs`, G2.5): Hunger und Durst je Stunde, Essen und
## Trinken aus dem Gepäck, Folgen des Hungerns und Verdurstens. `World/Needs` ruft `hour` zu jeder
## vollen Stunde für jeden Helden. Die Umsetzung für DSA2 ist `NeedsDSA2`.


## Wo die Gruppe gerade ist. Setzt, wer die Lage kennt: die Ortsszene (Stadt), das Lager und die
## Herberge beim Rasten (G3/G5/G7); ohne Angabe gilt „unterwegs in der Wildnis, ohne Rast“.
class Situation:
	## in einem Gebäude oder Lager
	var in_building := false
	## in einer Herberge (Gebäudetyp 3): Hunger und Durst ruhen ganz
	var in_inn := false
	## in einer Stadt oder einem Dorf: Wasser gibt es überall
	var in_town := false
	## Bremse beim Rasten (Lager und Herberge setzen 1): der Zuwachs wird durch 2 · n + 1
	## geteilt, Hungern schadet nicht
	var slowdown := 0
	## auf Reisen: dieselbe Meldung kommt nicht zweimal hintereinander
	var travelling := false


## Eine Stunde für `hero` (`companions`: seine Gruppe, aus deren Gepäck er notfalls isst und trinkt)
func hour(_hero: Hero, _companions: Array[Hero], _situation: Situation,
		_messages: Array[String]) -> void:
	_missing("hour")


## Hunger und Durst jedes lebenden Helden von `heroes` senken (Mahlzeit in Herberge, Taverne, Bordell)
func feed_group(_heroes: Array[Hero], _hunger: int, _thirst: int) -> void:
	_missing("feed_group")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
