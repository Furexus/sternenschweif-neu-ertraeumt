class_name RestRules
extends RefCounted
## Schnittstelle von Schlaf und Regeneration (`Ruleset.rest`, G2.5): was eine Nacht einem Helden
## bringt und wie gut man im Lager bzw. in der Herberge schläft. Lager (G5) und Herberge (G7)
## rufen das für jede Nacht auf. Die Umsetzung für DSA2 ist `RestDSA2`.

var dice: Dice
var conditions: ConditionRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions


## Eine Nacht Schlaf: LE und AE regenerieren nach `quality`; `bonus` ist der Zuschlag aus dem
## Verlauf der Nacht für diesen Helden (Lager: Wache, Kälte, Hunger …), `at_sea` eine Nacht auf
## einem Schiff
func sleep(_hero: Hero, _quality: int, _bonus: int, _messages: Array[String],
		_at_sea := false) -> void:
	_missing("sleep")


## Die Nacht einer Gruppe: jeder schläft nach `sleep`, außer wer in dieser Rast schon den Stabzauber
## gewirkt hat (`Hero.rest_spent`)
func sleep_group(_heroes: Array[Hero], _quality: int, _bonus: int, _messages: Array[String]) -> void:
	_missing("sleep_group")


## Die Rastmarken zurücksetzen (Wachschichten, Stabzauber gewirkt, Vorräte und Kräuter gesucht)
func reset_rest_marks(_heroes: Array[Hero]) -> void:
	_missing("reset_rest_marks")


## Schlafqualität in der Herberge: `room` 1 Schlafsaal, 2 Einzelzimmer, 3 Suite; `inn_quality`
## aus den Herbergsdaten (`InnData.quality`, kleiner = besser)
func inn_quality(_room: int, _inn_quality: int) -> int:
	_missing("inn_quality")
	return 0


## Schlafqualität im Lager aus der Ausrüstung der Gruppe
func camp_quality(_companions: Array[Hero]) -> int:
	_missing("camp_quality")
	return 0


## Lage einer Nacht im Lager: die Eingaben, die nicht am Helden
## hängen
class CampNight extends RefCounted:
	## Verlauf der Nacht (`game_sleep_quality_modifier`, vorzeichenbehaftet): 0 neutral, −2 Zwangslager aus Erschöpfung,
	## −3 Eilmarsch, 99 Eilmarsch-Warnung („trotzdem versuchen“): dann 0, aber Geschwächte würfeln −W5
	var course := 0
	## Die „Zahleneingabe“ des Lagers: in der Wildnis 3 nach einem nächtlichen Vorfall, sonst 0; im
	## Lager in Stadt und Dungeon die gewählten Schlafstunden
	var entered := 0
	## Lager in Stadt oder Dungeon (Lagermodus 1 und 2) statt in der Wildnis
	var town_or_dungeon := false
	var season: CalendarRules.Season = CalendarRules.Season.SUMMER
	## Landschaft des Lagers: 4 Gebirge und 5 Bergtal sind kalt
	var terrain := 0
	## Schlafbonus eines Ereignisses für jeden Helden (Merker `camp_sleep_bonus`, FK3 Schuppen in Finsterkoppen: +2)
	var extra_bonus := 0
	## Gespürte Wetterstufe der Nacht (`Weather.felt_level`, Sturmgebrüll schützt); A97 (Z-09): ab 3 schläft man schlechter
	var weather := 0


## Schlafzuschlag eines Helden im Lager: Verlauf der Nacht,
## Verwundung, Schlafsack und Decke, Kälte, Hunger und Durst, Wachen, Kräuter, Vorräte, Zauber. Setzt
## die Marken des Helden (Wachschichten, Kräuter, Vorräte, Stabzauber) zurück.
func camp_bonus(_hero: Hero, _night: CampNight) -> int:
	_missing("camp_bonus")
	return 0


## Eine Nacht im Lager für die ganze Gruppe: Qualität aus der Ausrüstung, Zuschlag und Frostschäden-Wurf
## (nur Wildnis) je Held, dann `sleep` für jeden – ohne den Überspringer von `sleep_group`
func camp_night(_heroes: Array[Hero], _night: CampNight, _messages: Array[String]) -> void:
	_missing("camp_night")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
