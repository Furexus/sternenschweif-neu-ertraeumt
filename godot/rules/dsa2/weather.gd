class_name WeatherDSA2
extends WeatherRules
## Wetter nach DSA2 (`docs/regeln/KRANKHEITEN.md` §3): ein Index 0–9 wandert täglich um W5 − 2
## (Sommer −1, Winter +1, im Kreis), die Wetterstufe 0–4 steht in einer Tabelle zum Index.
## Startwert und tägliche Fortschreibung wie im Original.

## Wetterstufe je Index (0 = kein schlechtes Wetter, 4 = schwerstes Unwetter)
const LEVELS := [2, 3, 4, 3, 2, 2, 0, 1, 0, 2]
const MAX_LEVEL := 4


## Index W10 (1–10; die 10 wird bei der ersten Fortschreibung zur 0), dann gleich einmal fortgeschrieben
func start(world: WorldState, season: CalendarRules.Season) -> void:
	world.weather_index = dice.about(I18n.t("Wetter zu Beginn")).roll(LEVELS.size())
	update(world, season)


func index_count() -> int:
	return LEVELS.size()


func level_of(index: int) -> int:
	return clampi(LEVELS[posmod(index, LEVELS.size())], 0, MAX_LEVEL)


func update(world: WorldState, season: CalendarRules.Season) -> void:
	var index := world.weather_index + dice.about(I18n.t("Wetterwechsel")).roll(5) - 2
	if season == CalendarRules.Season.SUMMER:
		index -= 1
	elif season == CalendarRules.Season.WINTER:
		index += 1
	world.weather_index = posmod(index, LEVELS.size())
	world.weather_level = level_of(world.weather_index)
