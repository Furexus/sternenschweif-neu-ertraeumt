class_name TradeRules
extends RefCounted
## Schnittstelle von Geld, Preisen und Feilschen (`Ruleset.trade`, G2.7): Gruppenkasse (Beitritt,
## Austritt, Zahlen), was ein Laden anbietet und ankauft, Kauf- und Verkaufspreise, Feilschen,
## Preise, die sich mit dem Handel ändern, und der Tageswechsel der Läden und Märkte. Den
## Ladenbildschirm baut G7 darauf. Die Umsetzung für DSA2 ist `TradeDSA2`.

var dice: Dice
var checks: CheckRules


func _init(ruleset_dice: Dice, ruleset_checks: CheckRules) -> void:
	dice = ruleset_dice
	checks = ruleset_checks


# --- Geld ----------------------------------------------------------------------------------------

## Geldbetrag als Text (Dukaten, Silber, Heller)
func money_text(_heller: int) -> String:
	_missing("money_text")
	return ""


## Ein Held tritt der Gruppe bei bzw. verlässt sie: was mit seinem Geld geschieht
func join(_party: Party, _hero: Hero) -> void:
	_missing("join")


func leave(_party: Party, _hero: Hero) -> void:
	_missing("leave")


## Die Gruppe zahlt; false (und nichts bezahlt), wenn das Geld nicht reicht
func pay(_party: Party, _heller: int) -> bool:
	_missing("pay")
	return false


## Die Gruppe nimmt Geld ein
func receive(_party: Party, _heller: int) -> void:
	_missing("receive")


# --- Läden ---------------------------------------------------------------------------------------

## A97 (T-10): Nach dem Erhalt eines Edelsteins oder Schmuckstücks prüft der Beste in Schätzen den Wert jedes noch
## ungeprüften Exemplars bei `heroes` (`Item.appraisal`)
func appraise(_world: WorldState, _heroes: Array[Hero], _item_index: int) -> void:
	pass


## Was der Laden heute anbietet
func offers(_shop: ShopData) -> Array[Item]:
	_missing("offers")
	return []


## Kauft der Laden den Gegenstand an?
func buys(_item: Item, _shop: ShopData) -> bool:
	_missing("buys")
	return false


## Preis eines Stücks in Hellern, wenn die Gruppe kauft bzw. verkauft
## Der Listenpreis eines Gegenstands in seiner Preiseinheit, wie ihn der Handel gerade verändert hat
## (ohne Aufschlag eines Ladens)
func list_price(_item: Item) -> int:
	_missing("list_price")
	return 0


func buy_price(_item: Item, _shop: ShopData) -> int:
	_missing("buy_price")
	return 0


func sell_price(_item: Item, _shop: ShopData) -> int:
	_missing("sell_price")
	return 0


## Feilschen: `articles` verschiedene Waren für zusammen `total` Heller. Liefert den Rabatt (Kauf)
## bzw. Aufschlag (Verkauf) in Prozent, `haggle_failed()` bei einem Patzer
func haggle(_hero: Hero, _articles: int, _total: int, _shop: ShopData = null) -> int:
	_missing("haggle")
	return 0


func haggle_failed() -> int:
	return CheckRules.FAILED


## Endbetrag nach dem Feilschen
func buy_total(_total: int, _percent: int) -> int:
	_missing("buy_total")
	return 0


func sell_total(_total: int, _percent: int) -> int:
	_missing("sell_total")
	return 0


## Nach einem Patzer handelt der Laden heute nicht mehr
func ban(_shop: ShopData) -> void:
	_missing("ban")


func is_banned(_shop: ShopData) -> bool:
	_missing("is_banned")
	return false


## Gekauft bzw. verkauft: Preise können sich danach ändern
func record_trade(_item: Item, _count: int) -> void:
	_missing("record_trade")


## Der Stand `stall` eines Markts mit Waren der Art `kind`, mit dem heutigen Angebot
func market_stall(_market: int, _stall: int, _kind: ShopData.Kind) -> ShopData:
	_missing("market_stall")
	return null


## Tageswechsel der Läden und Märkte
func daily(_world: WorldState, _clock: Clock) -> void:
	_missing("daily")


## Ladennummer des Markts (Marktstände; S4, G18.9), −1 = keiner
func market_shop() -> int:
	return -1


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
