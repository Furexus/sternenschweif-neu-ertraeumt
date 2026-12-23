class_name DepositDeal
extends ShopDeal
## Einlagern im Lagerhaus (G7.5, `docs/regeln/GEBAEUDE.md` 6): Wer lagert ein (DEPOT 9)?
## Seine Plätze; Stapel fragen nach der Zahl (DEPOT 11). Mehr Posten als das Haus fasst: DEPOT 18.
## Anderer Held (28) behält, was schon gewählt ist. Oben rechts die Lagerkosten je Tag für den
## Bestand samt Auswahl. „Den Handel perfekt machen“ (23): `GameState.rules.depot.deposit`, DEPOT 19.
## Der Korb: „Held/Platz“ → Stück.

const DEPOT := "DEPOT"
const TEXT_WHO := 9
const TEXT_HOW_MANY := 11
const TEXT_FULL := 18
const TEXT_SLIP := 19

var number := 0
var hero: Hero = null


func _init(depot_number: int) -> void:
	number = depot_number


func start() -> bool:
	return await other_hero()


func title() -> String:
	return hero.character_name if hero != null else ""


func item(index: int) -> Item:
	if index < 0 or index >= goods.size():
		return null
	return (goods[index].hero as Hero).item_at(goods[index].slot)


func key(index: int) -> Variant:
	return "%s/%s" % [goods[index].hero.character_name, goods[index].slot] if index < goods.size() else ""


## Wie viele der Held davon hat
func label(index: int) -> String:
	var count := stock(index)
	return str(count) if count > 1 else ""


func stock(index: int) -> int:
	var entry := item(index)
	if entry == null:
		return 0
	return (goods[index].hero as Hero).count_at(goods[index].slot) if entry.stackable else 1


func amount_to_add(index: int, cart: Dictionary) -> int:
	var block := add_block(index, cart, 1)
	if not block.is_empty():
		await Ui.message(block)
		return 0
	return await super(index, cart)


## Mehr Posten als das Haus fasst: DEPOT 18
func add_block(index: int, cart: Dictionary, _amount: int) -> String:
	var rules := GameState.rules.depot
	if not cart.has(key(index)) and rules.stock(number).item_ids.size() + cart.size() >= rules.max_lots():
		return _text(TEXT_FULL)
	return ""


func how_many_text(index: int) -> String:
	return NltTexts.format(_text(TEXT_HOW_MANY), [item(index).with_article(Item.Case.ACCUSATIVE, false, true),
		(goods[index].hero as Hero).character_name])


## Lagerkosten je Tag für Bestand und Auswahl
func summary(cart: Dictionary) -> String:
	var rules := GameState.rules.depot
	var total := rules.value(number)
	for lot: Array in _lots(cart):
		total += rules.item_value((lot[0] as Hero).item_at(lot[1]).item_index, lot[2])
	return GameState.rules.trade.money_text(rules.daily_fee(total))


func has_other_hero() -> bool:
	return true


func other_hero() -> bool:
	var chosen := await choose_from(_text(TEXT_WHO), group())
	if chosen == null:
		return false
	hero = chosen
	goods.clear()
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) != null:
			goods.append({"hero": hero, "slot": slot_name})
	return true


func conclude(cart: Dictionary) -> Result:
	if not cart.is_empty():
		GameState.rules.depot.deposit(number, GameState.active(), _lots(cart))
		await Ui.message(_text(TEXT_SLIP))
	return Result.DONE


## Die Auswahl als [Held, Platz, Stück]
func _lots(cart: Dictionary) -> Array:
	var result := []
	for cart_key: String in cart:
		var parts := cart_key.split("/")
		var owner := hero_named(parts[0])
		if owner != null and owner.item_at(parts[1]) != null:
			result.append([owner, parts[1], int(cart[cart_key])])
	return result


func _text(index: int) -> String:
	return NltTexts.text(DEPOT, index)
