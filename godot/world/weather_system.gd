class_name WeatherSystem
extends Node
## Wetter (Teil des Autoloads `World`, G2.4): schreibt die Wetterstufe einmal täglich fort, nach den
## Regeln von `GameState.rules.weather`. Der Zustand liegt im Weltzustand und steht damit im
## Spielstand (das Original würfelt ihn nach dem Laden neu aus). Gelesen wird `level()` – von den
## Krankheiten unterwegs und dem Landschaftsbild der Reise (G5).


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).day_passed.connect(_on_day_passed)


## Wetterstufe 0–4 (0 = kein schlechtes Wetter); beim ersten Abruf eines neuen Spiels angelegt
func level() -> int:
	_ensure_started()
	return GameState.world.weather_level



## Wetterstufe, die die Gruppe spürt (Reise, Mittag, Lager, Ereignisse): unter Sturmgebrüll (A97, Z-09, Zeitgeber
## `storm_roar`) wie Sonnenschein (0)
func felt_level() -> int:
	if not Settings.rules.no_extra_probes and World.timers.is_running(TimerSystem.STORM_ROAR):
		return 0
	return level()


func _on_day_passed() -> void:
	if GameState.world.weather_index < 0:
		_ensure_started()
		return
	GameState.rules.weather.update(GameState.world, _season())


func _ensure_started() -> void:
	if GameState.world.weather_index < 0:
		GameState.rules.weather.start(GameState.world, _season())


func _season() -> CalendarRules.Season:
	return GameState.rules.calendar.season(get_parent().get_node("Clock"))
