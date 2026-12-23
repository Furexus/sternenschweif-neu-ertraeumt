class_name WeatherRules
extends RefCounted
## Schnittstelle des Wetters (`Ruleset.weather`, G2.4). Der Zustand liegt im Weltzustand
## (`WorldState.weather_index`/`weather_level`), das Wettersystem `World/Weather` schreibt ihn einmal
## täglich fort. Die Umsetzung für DSA2 ist `WeatherDSA2`.

var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


## Anfangszustand (neues Spiel), danach schon einmal fortgeschrieben
func start(_world: WorldState, _season: CalendarRules.Season) -> void:
	_missing("start")


## Einen Tag fortschreiben
func update(_world: WorldState, _season: CalendarRules.Season) -> void:
	_missing("update")


## Zahl der Wetterzustände (Index 0 bis `index_count() - 1`) und die Wetterstufe 0–4 eines Index
func index_count() -> int:
	_missing("index_count")
	return 1


func level_of(_index: int) -> int:
	_missing("level_of")
	return 0


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
