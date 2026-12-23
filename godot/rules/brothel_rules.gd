class_name BrothelRules
extends RefCounted
## Schnittstelle der Bordelle (`Ruleset.brothel`, G7.5): Preis, ein Stündchen, eine Nacht, Zeche
## prellen. Das Menü baut `BrothelService` darauf. Die Umsetzung für DSA2 ist `BrothelDSA2`.

var dice: Dice
var conditions: ConditionRules
var needs: NeedsRules
var rest: RestRules
var trade: TradeRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules, ruleset_needs: NeedsRules,
		ruleset_rest: RestRules, ruleset_trade: TradeRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions
	needs = ruleset_needs
	rest = ruleset_rest
	trade = ruleset_trade


## Was die Puffmutter je Kopf nennt (Dukaten)
func price_per_head(_brothel: BrothelData) -> int:
	_missing("price_per_head")
	return 0


## Was die Gruppe zahlt (Heller), `overnight`: mit Übernachtung
func price(_brothel: BrothelData, _party: Party, _overnight: bool) -> int:
	_missing("price")
	return 0


## Ein Stündchen: die Wirkung auf die Gruppe; liefert die Dauer in Sekunden
func amuse(_party: Party) -> int:
	_missing("amuse")
	return 0


## Zu Bett, bevor die Zeit bis zum Morgen vergeht
func go_to_bed(_party: Party) -> void:
	_missing("go_to_bed")


## Die Nacht, wenn es Morgen ist: Schlaf und Sättigung. `hour`: Stunde beim Schlafengehen.
func night(_brothel: BrothelData, _party: Party, _hour: int, _messages: Array[String]) -> void:
	_missing("night")


## Schlafqualität der Nacht, wenn die Gruppe zur Stunde `hour` zu Bett geht
func sleep_quality(_brothel: BrothelData, _hour: int) -> int:
	_missing("sleep_quality")
	return 0


## Bis zu dieser Stunde schläft die Gruppe
func wake_hour() -> int:
	_missing("wake_hour")
	return 8


## Bezahlen; liefert false, wenn das Geld nicht reicht: dann Prügel und Hausverbot
func pay(_brothel: BrothelData, _party: Party, _price: int, _messages: Array[String]) -> bool:
	_missing("pay")
	return false


func is_banned(_brothel: BrothelData) -> bool:
	_missing("is_banned")
	return false


## Wer Hausverbot hat und doch wiederkommt
func thrown_out(_party: Party, _messages: Array[String]) -> void:
	_missing("thrown_out")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
