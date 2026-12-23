class_name TravelRules
extends RefCounted
## Schnittstelle der Überlandreise (`Ruleset.travel`, G10.2): Tempo je Takt aus Weg, Wetter und
## Gruppe, Bootsfahrt, Tempostufe der Pferdeanzeige, Eilmarsch. Bewegung und Takte führt der
## `TravelController`. Die Umsetzung für DSA2 ist `TravelDSA2`.

## Ein Takt der Reise in Spielsekunden (10 Minuten, `REISE.md` §4)
const TICK_SECONDS := 600
## Wegeinheiten je Längeneinheit eines Abschnitts (SECTION Byte 6 × 1000)
const LENGTH_UNIT := 1000

var dice: Dice
var conditions: ConditionRules
var items: ItemRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules, ruleset_items: ItemRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions
	items = ruleset_items


## Fortschritt je Takt auf `route` bei Wetterstufe `weather_level` mit den Helden der Gruppe;
## `forced_march`: Eilmarsch
func speed(_route: TravelRoute, _weather_level: int, _heroes: Array[Hero], _forced_march: bool) -> int:
	_missing("speed")
	return 0


## Fortschritt je Takt auf dem Boot von Kreuzung `start` in Richtung `target`
func boat_speed(_start: int, _target: int) -> int:
	_missing("boat_speed")
	return 0


## Tempostufe 0–4 der Pferdeanzeige zum Fortschritt je Takt
func speed_stage(_progress_per_tick: int) -> int:
	_missing("speed_stage")
	return 0


## Helden, die nicht selbst laufen können: Mit ihnen ist kein Eilmarsch möglich
func forced_march_blockers(_heroes: Array[Hero]) -> Array[Hero]:
	_missing("forced_march_blockers")
	return []


## Helden, die den Eilmarsch vielleicht nicht durchstehen (Warnung, Schaden unterwegs)
func forced_march_weak(_heroes: Array[Hero]) -> Array[Hero]:
	_missing("forced_march_weak")
	return []


## Eilmarsch-Schaden an einem Prüfpunkt des Abschnitts (`fraction`: 1/30, 1/2, 29/30); die Meldung
## kommt nach `messages`
func forced_march_toll(_heroes: Array[Hero], _fraction: float, _messages: Array[String]) -> void:
	_missing("forced_march_toll")


## Schuhwerk an einem Prüfpunkt: Verschleiß, kaputte Schuhe; mit `barefoot_damage` (bei 1/30
## und 29/30) Schaden für barfüßige Helden
func footwear(_heroes: Array[Hero], _barefoot_damage: bool, _messages: Array[String]) -> void:
	_missing("footwear")


## Wetter beim Mittagshalt: Krankheiten nach Wetter, Jahreszeit, Landschaft und Kleidung;
## Hitze im Wintermantel. `season` 0 Winter … 3 Herbst
func noon_weather(_heroes: Array[Hero], _weather_level: int, _season: int, _landscape: int,
		_messages: Array[String]) -> void:
	_missing("noon_weather")


## Liegt am Abschnitt eine Wasserpause (Flussufer)?
func water_pause_at(_section: int) -> bool:
	_missing("water_pause_at")
	return false


## Schläuche der Gruppe füllen; false = niemand hat einen
func refill_waterskins(_heroes: Array[Hero]) -> bool:
	_missing("refill_waterskins")
	return false


## Kampf der Verfolger für die Richtung, in der die Gruppe den Abschnitt betreten hat
func pursuer_fight(_direction: int) -> int:
	_missing("pursuer_fight")
	return -1


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
