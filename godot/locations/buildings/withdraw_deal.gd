class_name WithdrawDeal
extends ShopDeal
## Abholen im Lagerhaus (G7.5, `docs/regeln/GEBAEUDE.md` 6): Vorher prüft
## `GameState.rules.depot.pickup` Depotschein (DEPOT 27), Gebühr in der Kasse (8) und Lagerdauer (20);
## was nach einem Jahr verkauft (21/23) oder zerbrochen bzw. unauffindbar ist (22/24), fehlt in dieser
## Liste. Stapel fragen nach der Zahl (DEPOT 12). Abschließen (23) gibt die Stücke an die Gruppe. Der
## Korb: Posten → Stück.

const DEPOT := "DEPOT"
const TEXT_NO_FEE := 8
const TEXT_HOW_MANY := 12
const TEXT_ALL_SOLD := 20
const TEXT_ONE_SOLD := 21
const TEXT_ONE_LOST := 22
const TEXT_SOLD := 23
const TEXT_LOST := 24
const TEXT_NOTHING_STORED := 27

var number := 0


func _init(depot_number: int) -> void:
	number = depot_number


func start() -> bool:
	var rules := GameState.rules.depot
	var pickup := rules.pickup(number, GameState.active())
	match pickup.refused:
		DepotRules.Refusal.NO_SLIP:
			await Ui.message(_text(TEXT_NOTHING_STORED))
			return false
		DepotRules.Refusal.NO_FEE:
			await Ui.message(_text(TEXT_NO_FEE))
			return false
		DepotRules.Refusal.ALL_SOLD:
			await Ui.message(_text(TEXT_ALL_SOLD))
			return false
	await _report(pickup.sold.size(), TEXT_ONE_SOLD, TEXT_SOLD)
	await _report(pickup.lost.size(), TEXT_ONE_LOST, TEXT_LOST)
	goods.clear()
	for i in rules.stock(number).item_ids.size():
		if i not in pickup.sold and i not in pickup.lost:
			goods.append(i)
	return true


func item(index: int) -> Item:
	if index < 0 or index >= goods.size():
		return null
	return Database.item(GameState.rules.depot.stock(number).item_ids[goods[index]])


func key(index: int) -> Variant:
	return goods[index] if index >= 0 and index < goods.size() else -1


func label(index: int) -> String:
	var count := stock(index)
	return str(count) if count > 1 else ""


func stock(index: int) -> int:
	return GameState.rules.depot.stock(number).counts[goods[index]] if index >= 0 and index < goods.size() else 0


func how_many_text(index: int) -> String:
	return NltTexts.format(_text(TEXT_HOW_MANY), [item(index).with_article(Item.Case.ACCUSATIVE, false, true)])


func summary(cart: Dictionary) -> String:
	return "%s %d" % [NltTexts.text(SHOP, TEXT_ITEMS), pieces(cart)]


func conclude(cart: Dictionary) -> Result:
	if not cart.is_empty():
		GameState.rules.depot.withdraw(number, GameState.active(), cart)
	return Result.DONE


func _report(count: int, one: int, many: int) -> void:
	if count == 1:
		await Ui.message(_text(one))
	elif count > 1:
		await Ui.message(NltTexts.format(_text(many), [count]))


func _text(index: int) -> String:
	return NltTexts.text(DEPOT, index)
