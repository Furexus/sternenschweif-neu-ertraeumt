class_name DepotRules
extends RefCounted
## Schnittstelle der Lagerhäuser (`Ruleset.depot`, G7.5): Öffnungszeit, Unglücke, Lagerkosten,
## Einlagern mit Depotschein, Abholen mit Verlusten. Menü und Bildschirme bauen `DepotService`,
## `DepositDeal` und `WithdrawDeal` darauf. Die Umsetzung für DSA2 ist `DepotDSA2`.

## Was beim Hereinkommen los ist
enum Visit {
	## alles gut
	OPEN,
	## eben abgebrannt bzw. geplündert worden: alles weg
	BURNED,
	PLUNDERED,
	## liegt noch in Trümmern bzw. ist noch geschlossen
	RUINS,
	CLOSED_DOWN,
	## wieder offen
	REOPENED,
}

## Warum Abholen nicht geht
enum Refusal {
	NONE,
	## kein Depotschein in der Gruppe
	NO_SLIP,
	## nicht einmal die Bearbeitungsgebühr in der Kasse
	NO_FEE,
	## zu lange gelagert: alles verkauft
	ALL_SOLD,
}


## Was beim Abholen fehlt
class Pickup:
	var refused := Refusal.NONE
	## verkauft (nach einem Jahr) bzw. zerbrochen oder unauffindbar, je Posten
	var sold: Array[int] = []
	var lost: Array[int] = []


var dice: Dice
var trade: TradeRules
var items: ItemRules


func _init(ruleset_dice: Dice, ruleset_trade: TradeRules, ruleset_items: ItemRules) -> void:
	dice = ruleset_dice
	trade = ruleset_trade
	items = ruleset_items


func is_open(_time_seconds: int) -> bool:
	_missing("is_open")
	return true


## Der Bestand des Lagerhauses `number` (legt ihn an)
func stock(_number: int) -> DepotStock:
	_missing("stock")
	return null


## Beim Hereinkommen: Unglücke würfeln, wieder öffnen
func visit(_number: int) -> Visit:
	_missing("visit")
	return Visit.OPEN


## Die aufgelaufenen Lagerkosten (Heller); 0 = nichts zu zahlen
func fees(_number: int) -> int:
	_missing("fees")
	return 0


## Lagerkosten begleichen (wenn das Regelwerk sie wirklich kassiert)
func settle_fees(_number: int, _party: Party) -> void:
	_missing("settle_fees")


## Lagerkosten je Tag für einen Warenwert (Heller)
func daily_fee(_value: int) -> int:
	_missing("daily_fee")
	return 0


## Warenwert des Bestands bzw. eines Postens (Listenpreis · Stück)
func value(_number: int) -> int:
	_missing("value")
	return 0


func item_value(_item_id: int, _count: int) -> int:
	_missing("item_value")
	return 0


## Die Bearbeitungsgebühr (Heller)
func handling_fee() -> int:
	_missing("handling_fee")
	return 0


## Höchstens so viele Posten in einem Lagerhaus
func max_lots() -> int:
	_missing("max_lots")
	return 0


## Der Depotschein des Lagerhauses (Gegenstandsnummer)
func slip(_number: int) -> int:
	_missing("slip")
	return 0


## Einlagern: `lots` sind [Held, Platz, Stück]; die Gruppe zahlt die Gebühr, bekommt den Schein
func deposit(_number: int, _party: Party, _lots: Array) -> void:
	_missing("deposit")


## Vor dem Abholen: darf die Gruppe, und was fehlt diesmal?
func pickup(_number: int, _party: Party) -> Pickup:
	_missing("pickup")
	return Pickup.new()


## Abholen: `take` ist Posten → Stück; was keiner tragen kann, bleibt liegen
func withdraw(_number: int, _party: Party, _take: Dictionary) -> void:
	_missing("withdraw")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
