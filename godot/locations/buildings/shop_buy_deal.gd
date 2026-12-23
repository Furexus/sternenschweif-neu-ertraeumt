class_name ShopBuyDeal
extends ShopDeal
## Kaufen im Laden (G7.2, `docs/regeln/HANDEL.md`, Abschluss): die Waren des Ladens
## mit Stückpreis (`GameState.rules.trade`), Stapelware fragt nach der Zahl (SHOP 14); reicht das
## Geld nicht (SHOP 15) oder passt es nicht ins Gepäck (SHOP 16), bleibt es liegen. Feilschen: Wer
## feilscht (SHOP 20)? Patzer (SHOP 22) und Sperre; sonst die Ware verteilen (`items.give_group`)
## und zahlen (SHOP 17/18), zu viel gekauft SHOP 19 (Regelvariante A19). Der Korb: Gegenstandsnummer
## → Stück. Sonderläden (`ShopData.basket_limit`, G7.7): Liegt im Korb samt dem schon Gekauften die Höchstzahl an
## Rucksackplätzen, kommt nichts mehr dazu (SHOP 60); ist sie nach dem Kauf erreicht, ist der Besuch vorbei.

const TEXT_HOW_MANY_BUY := 14
const TEXT_NO_MONEY := 15
const TEXT_TOO_HEAVY := 16
const TEXT_NO_DISCOUNT := 17
const TEXT_DISCOUNT := 18
const TEXT_BOUGHT_TOO_MUCH := 19
const TEXT_WHO_HAGGLES := 20
const TEXT_NOTHING_CHOSEN := 21
const TEXT_OFFENDED := 22
const TEXT_MERCHANT := 53
const TEXT_MERCHANT_FEMALE := 54
const TEXT_ENOUGH := 60

var shop: ShopData


func _init(shop_data: ShopData) -> void:
	shop = shop_data
	goods.assign(GameState.rules.trade.offers(shop))


func item(index: int) -> Item:
	return goods[index] if index >= 0 and index < goods.size() else null


func key(index: int) -> Variant:
	return (goods[index] as Item).item_index if index < goods.size() else -1


func price(index: int) -> int:
	return GameState.rules.trade.buy_price(item(index), shop)


func label(index: int) -> String:
	return price_text(item(index), price(index))


func stock(_index: int) -> int:
	return MAX_COUNT


func amount_to_add(index: int, cart: Dictionary) -> int:
	var entry := item(index)
	if shop.basket_limit > 0 and shop.visit_slots + _slots(cart) >= shop.basket_limit:
		await Ui.message(NltTexts.text(SHOP, TEXT_ENOUGH))
		return 0
	var amount := 1
	if entry.stackable:
		amount = await ask(how_many_text(index), MAX_COUNT)
	if amount <= 0:
		return 0
	var block := add_block(index, cart, amount)
	if not block.is_empty():
		await Ui.message(block)
		return 0
	return amount


## „Wie viele … kaufen?“ (SHOP 14)
func how_many_text(index: int) -> String:
	return NltTexts.text(SHOP, TEXT_HOW_MANY_BUY) % item(index).with_article(Item.Case.ACCUSATIVE, false, true)


## Warum `amount` weitere Stück von Ware `index` nicht in den Korb dürfen (Meldung des Originals), "" = sie dürfen:
## Höchstzahl des Sonderladens (SHOP 60), Geld (SHOP 15), Platz im Gepäck (SHOP 16)
func add_block(index: int, cart: Dictionary, amount: int) -> String:
	var entry := item(index)
	if shop.basket_limit > 0 and shop.visit_slots + _slots(cart) >= shop.basket_limit:
		return NltTexts.text(SHOP, TEXT_ENOUGH)
	if _total(cart) + price(index) * amount > GameState.active().money_heller:
		return NltTexts.text(SHOP, TEXT_NO_MONEY)
	if not _fits(cart, entry, int(cart.get(entry.item_index, 0)) + amount):
		return NltTexts.text(SHOP, TEXT_TOO_HEAVY)
	return ""


## Preis des ganzen Korbs in Heller (ohne Feilschen)
func cart_total(cart: Dictionary) -> int:
	return _total(cart)


## Gewicht des ganzen Korbs in Unzen
func cart_weight(cart: Dictionary) -> int:
	return _weight(cart)


func summary(cart: Dictionary) -> String:
	return "%s  %s %d  %s %s" % [GameState.rules.trade.money_text(_total(cart)), NltTexts.text(SHOP, TEXT_ITEMS),
		pieces(cart), NltTexts.text(SHOP, TEXT_WEIGHT), NltTexts.text(SHOP, TEXT_OUNCES) % _weight(cart)]


func conclude(cart: Dictionary) -> Result:
	if cart.is_empty():
		await Ui.message(NltTexts.text(SHOP, TEXT_NOTHING_CHOSEN))
		return Result.OPEN
	var hero := await choose_able(NltTexts.text(SHOP, TEXT_WHO_HAGGLES))
	if hero == null:
		return Result.OPEN
	var trade := GameState.rules.trade
	var total := _total(cart)
	var percent := trade.haggle(hero, cart.size(), total, shop)
	if percent == trade.haggle_failed():
		await offended(shop, hero)
		return Result.THROWN_OUT
	# Die Ware geht der Reihe nach an die Gruppe; was keiner mehr tragen kann, bleibt liegen. DSA2
	# kassiert trotzdem den ganzen Korb (Regelvariante A19).
	var delivered := 0
	var too_much := false
	for index: int in cart:
		var entry := Database.item(index)
		var given := GameState.rules.items.give_group(group(), entry, cart[index])
		trade.record_trade(entry, given)
		delivered += trade.buy_price(entry, shop) * given
		if given < cart[index]:
			too_much = true
			break
	var paid := trade.buy_total(total if Settings.rules.shop_pays_undelivered else delivered, percent)
	trade.pay(GameState.active(), paid)
	var text := NltTexts.text(SHOP, TEXT_DISCOUNT if percent > 0 else TEXT_NO_DISCOUNT)
	await Ui.message(text % ([hero.character_name, percent, trade.money_text(paid)] if percent > 0
		else [hero.character_name, trade.money_text(paid)]))
	if too_much:
		await Ui.message(NltTexts.text(SHOP, TEXT_BOUGHT_TOO_MUCH))
	shop.visit_slots += _slots(cart)
	if shop.basket_limit > 0 and shop.visit_slots >= shop.basket_limit:
		return Result.THROWN_OUT   # Besuch vorbei (der Händler rückt nichts mehr heraus)
	return Result.DONE


## Patzer beim Feilschen: SHOP 22, der Laden handelt heute nicht mehr
static func offended(shop_data: ShopData, hero: Hero) -> void:
	var merchant := NltTexts.text(SHOP, TEXT_MERCHANT_FEMALE
		if shop_data.owner_gender == BuildingData.OwnerGender.FEMALE else TEXT_MERCHANT)
	await Ui.message(NltTexts.text(SHOP, TEXT_OFFENDED) % [hero.character_name, merchant])
	GameState.rules.trade.ban(shop_data)


func _total(cart: Dictionary) -> int:
	var total := 0
	for index: int in cart:
		total += GameState.rules.trade.buy_price(Database.item(index), shop) * int(cart[index])
	return total


func _weight(cart: Dictionary) -> int:
	var weight := 0
	for index: int in cart:
		weight += Database.item(index).weight_ounces * int(cart[index])
	return weight


## Passt `count` Stück (der ganze Korb mit dieser Menge) noch in die freien Rucksackplätze der Gruppe?
func _fits(cart: Dictionary, entry: Item, count: int) -> bool:
	var free := 0
	for hero in group():
		for slot_name in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot_name) == null:
				free += 1
	var needed := 0
	for index: int in cart:
		if index != entry.item_index:
			needed += _slots_for(Database.item(index), cart[index])
	return needed + _slots_for(entry, count) <= free


## Rucksackplätze des ganzen Korbs
func _slots(cart: Dictionary) -> int:
	var slots := 0
	for index: int in cart:
		slots += _slots_for(Database.item(index), cart[index])
	return slots


func _slots_for(entry: Item, count: int) -> int:
	@warning_ignore("integer_division")
	return (count + MAX_COUNT - 1) / MAX_COUNT if entry.stackable else count
