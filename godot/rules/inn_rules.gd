class_name InnRules
extends RefCounted
## Schnittstelle der Herbergen (`Ruleset.inn`, G7.4): Essen, Zimmer mieten, Nächte schlafen und der
## Tageswechsel der Zimmer. Das Menü baut `InnService` darauf. Die Umsetzung für DSA2 ist `InnDSA2`.

## Zimmerarten (`lowangen_inn_room_rented`): keins, Schlafsaal, Einzelzimmer, Suite
enum Room { NONE, DORMITORY, SINGLE, SUITE }

var dice: Dice
var rest: RestRules
var trade: TradeRules


func _init(ruleset_dice: Dice, ruleset_rest: RestRules, ruleset_trade: TradeRules) -> void:
	dice = ruleset_dice
	rest = ruleset_rest
	trade = ruleset_trade


## Höchstens so viele Tage lässt sich ein Zimmer mieten
func max_days() -> int:
	_missing("max_days")
	return 0


## Eine Herberge mit Sonderregeln wie die belagerten in Lowangen (nur Wein, Schlafsaal für eine
## Nacht, Diebe)?
func is_siege_inn(_inn: InnData) -> bool:
	return false


## Hat eine solche Herberge heute Betten?
func has_beds(_inn: InnData) -> bool:
	return true


## Diebe in der Nacht bzw. am Morgen nach Wurf `roll` (W100); liefert die Meldung, leer = nichts
func night_theft(_party: Party, _roll: int) -> String:
	return ""


func morning_theft(_party: Party, _roll: int) -> String:
	return ""


## Was eine Mahlzeit für die Gruppe kostet (Heller)
func meal_price(_party: Party, _inn: InnData) -> int:
	_missing("meal_price")
	return 0


## Die Gruppe isst: Hunger und Durst sinken, Zeit vergeht; liefert die Meldung danach
func eat(_party: Party, _inn: InnData) -> String:
	_missing("eat")
	return ""


## Preis eines Zimmers je Person und Tag (Heller)
func room_price(_room: Room, _inn: InnData) -> int:
	_missing("room_price")
	return 0


## Hat die Gruppe in dieser Herberge ein Zimmer?
func booked_here(_inn: InnData) -> bool:
	_missing("booked_here")
	return false


## Zimmer für `days` Tage mieten; false, wenn das Geld nicht reicht
func book(_party: Party, _inn: InnData, _room: Room, _days: int) -> bool:
	_missing("book")
	return false


## Ein gebuchtes Zimmer aufgeben (`refund`: der bezahlte Preis kommt zurück)
func cancel(_party: Party, _refund: bool) -> void:
	_missing("cancel")


## Schlafqualität des gebuchten Zimmers
func sleep_quality(_inn: InnData) -> int:
	_missing("sleep_quality")
	return 0


## Eine Nacht für die Gruppe: jeder schläft (`RestRules.sleep_group`) mit `bonus`; Meldungen nach `messages`;
## `reset`: danach die Rastmarken zurücksetzen (gewöhnliche Herberge, nicht die belagerte)
func night(_party: Party, _inn: InnData, _bonus: int, _messages: Array[String], _reset := true) -> void:
	_missing("night")


## Tageswechsel: gebuchte Tage zählen herunter, freie Betten werden neu gewürfelt
func daily(_world: WorldState) -> void:
	_missing("daily")


## Ein gebuchter Tag ist verbraucht (auch durch eine Nacht, die erst nach Mitternacht begann)
func use_up_day(_world: WorldState) -> void:
	_missing("use_up_day")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
