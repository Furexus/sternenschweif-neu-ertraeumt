class_name SmithRules
extends RefCounted
## Schnittstelle der Schmieden (`Ruleset.smith`, G7.5): Öffnungszeit, wen der Schmied nicht bedient,
## was er repariert und was es kostet, die Werkstatt (je Schmiede ein Stück in Arbeit). Menü und
## Reparaturbildschirm bauen `SmithService` und `RepairDeal` darauf. Die Umsetzung für DSA2 ist
## `SmithDSA2`.

var dice: Dice
var trade: TradeRules
var items: ItemRules


func _init(ruleset_dice: Dice, ruleset_trade: TradeRules, ruleset_items: ItemRules) -> void:
	dice = ruleset_dice
	trade = ruleset_trade
	items = ruleset_items


## Hat die Schmiede zu dieser Uhrzeit (Sekunden seit Mitternacht) offen?
func is_open(_time_seconds: int) -> bool:
	_missing("is_open")
	return true


## Bedient der Schmied diese Gruppe nicht (etwa keine Elfen)?
func refuses(_smith: SmithData, _party: Party) -> bool:
	_missing("refuses")
	return false


func is_banned(_smith: SmithData) -> bool:
	_missing("is_banned")
	return false


func ban(_smith: SmithData) -> void:
	_missing("ban")


## Muss der Gegenstand repariert werden, und repariert der Schmied ihn?
func needs_repair(_item: Item) -> bool:
	_missing("needs_repair")
	return false


## Der Preis der Reparatur in Hellern
func repair_price(_smith: SmithData, _item: Item) -> int:
	_missing("repair_price")
	return 0


## Wird es heute nicht mehr fertig (zu spät am Tag angefangen)?
func done_tomorrow(_time_seconds: int) -> bool:
	_missing("done_tomorrow")
	return false


## Der Schmied nimmt `item` in Arbeit (`count`: Anwendungen des Stücks)
func hand_over(_smith: SmithData, _item: Item, _count := 1) -> void:
	_missing("hand_over")


## Hat der Schmied etwas in Arbeit?
func has_work(_smith: SmithData) -> bool:
	_missing("has_work")
	return false


## Ist es fertig?
func is_ready(_smith: SmithData) -> bool:
	_missing("is_ready")
	return false


## Das reparierte Stück an die Gruppe zurück; null, wenn es keiner tragen kann (bleibt beim Schmied)
func take_back(_smith: SmithData, _party: Party) -> Item:
	_missing("take_back")
	return null


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
