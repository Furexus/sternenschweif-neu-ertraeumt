class_name TempleRules
extends RefCounted
## Schnittstelle der Tempel (`Ruleset.temple`, G7.3): Opfer an den Gott des Tempels und Wunder
## erbitten. Das Menü des Tempels (Helden aufnehmen und entlassen, Disk-Menü) baut `TempleService`
## darauf. Die Umsetzung für DSA2 ist `TempleDSA2`.

var dice: Dice
var conditions: ConditionRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions


## Höchstens so viele Silberstücke kann die Gruppe auf einmal opfern
func max_donation(_party: Party) -> int:
	_missing("max_donation")
	return 0


## Vor dem Opfer (A97, T-36): der Held, der gerade gewusst hat, wie man dem Gott `god` opfert, sonst null
func offering_insight(_party: Party, _god: int) -> Hero:
	return null


## `silver` Silberstücke dem Gott `god` opfern: die Gruppe zahlt, das Spendenkonto des Gottes
## (`WorldState.god_favour`) wächst
func donate(_party: Party, _god: int, _silver: int) -> void:
	_missing("donate")


## Den Gott `god` um ein Wunder bitten. Liefert, was der Geweihte dazu sagt (erhört oder nicht).
func pray(_party: Party, _god: int) -> String:
	_missing("pray")
	return ""


## Wirkende Gaben der Götter für das Lager (Lagerprotokoll; S4, G18.9): Name → läuft
func camp_blessings() -> Dictionary:
	return {}


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
