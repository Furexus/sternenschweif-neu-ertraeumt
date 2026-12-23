class_name ShopSellDeal
extends ShopDeal
## Verkaufen im Laden (G7.2, `docs/regeln/HANDEL.md`, Abschluss): Wer verkauft
## (SHOP 23)? Seine Plätze mit dem Ankaufpreis (was der Laden nicht kauft, grau), Stapel fragen nach
## der Zahl (SHOP 25), anderer Held (Icon 28). Feilschen wie beim Kaufen, dann abgeben und kassieren
## (SHOP 26/27). Der Korb: „Held/Platz“ → Stück.

const TEXT_WHO_SELLS := 23
const TEXT_HOW_MANY_SELL := 25
const TEXT_NO_SURCHARGE := 26
const TEXT_SURCHARGE := 27

var shop: ShopData
var seller: Hero = null


func _init(shop_data: ShopData) -> void:
	shop = shop_data


func start() -> bool:
	return await other_hero()


func title() -> String:
	return seller.character_name if seller != null else ""


func item(index: int) -> Item:
	if index < 0 or index >= goods.size():
		return null
	return (goods[index].hero as Hero).item_at(goods[index].slot)


func key(index: int) -> Variant:
	return "%s/%s" % [goods[index].hero.character_name, goods[index].slot] if index < goods.size() else ""


## Ankaufpreis; 0 = kauft der Laden nicht
func price(index: int) -> int:
	var entry := item(index)
	var trade := GameState.rules.trade
	return trade.sell_price(entry, shop) if entry != null and trade.buys(entry, shop) else 0


func label(index: int) -> String:
	return price_text(item(index), price(index)) if price(index) > 0 else "—"


func selectable(index: int) -> bool:
	return price(index) > 0


func stock(index: int) -> int:
	var entry := item(index)
	if entry == null:
		return 0
	return (goods[index].hero as Hero).count_at(goods[index].slot) if entry.stackable else 1


func how_many_text(index: int) -> String:
	return NltTexts.text(SHOP, TEXT_HOW_MANY_SELL) % [item(index).with_article(Item.Case.ACCUSATIVE, false, true),
		(goods[index].hero as Hero).character_name]


func summary(cart: Dictionary) -> String:
	return "%s  %s %d" % [GameState.rules.trade.money_text(_total(cart)), NltTexts.text(SHOP, TEXT_ITEMS), pieces(cart)]


func has_other_hero() -> bool:
	return true


func other_hero() -> bool:
	var hero := await choose_able(NltTexts.text(SHOP, TEXT_WHO_SELLS))
	if hero == null:
		return false
	return switch_hero(hero)


func current_hero() -> Hero:
	return seller


func switch_hero(hero: Hero) -> bool:
	if hero == null or not hero.can_act() or hero not in group():
		return false
	seller = hero
	goods.clear()
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		if seller.item_at(slot_name) != null:
			goods.append({"hero": seller, "slot": slot_name})
	return true


func conclude(cart: Dictionary) -> Result:
	if cart.is_empty():
		await Ui.message(NltTexts.text(SHOP, ShopBuyDeal.TEXT_NOTHING_CHOSEN))
		return Result.OPEN
	var hero := await choose_able(NltTexts.text(SHOP, ShopBuyDeal.TEXT_WHO_HAGGLES))
	if hero == null:
		return Result.OPEN
	var trade := GameState.rules.trade
	var total := _total(cart)
	var percent := trade.haggle(hero, cart.size(), total, shop)
	if percent == trade.haggle_failed():
		await ShopBuyDeal.offended(shop, hero)
		return Result.THROWN_OUT
	for cart_key: String in cart:
		var parts := cart_key.split("/")
		var owner := hero_named(parts[0])
		if owner == null or owner.item_at(parts[1]) == null:
			continue
		var entry := owner.item_at(parts[1])
		var count: int = cart[cart_key]
		if entry.stackable and owner.count_at(parts[1]) > count:
			owner.set_slot(parts[1], entry, owner.count_at(parts[1]) - count)
		else:
			owner.set_slot(parts[1], null)
		trade.record_trade(entry, -count)
	var gain := trade.sell_total(total, percent)
	trade.receive(GameState.active(), gain)
	var text := NltTexts.text(SHOP, TEXT_SURCHARGE if percent > 0 else TEXT_NO_SURCHARGE)
	await Ui.message(text % ([hero.character_name, percent, trade.money_text(gain)] if percent > 0
		else [hero.character_name, trade.money_text(gain)]))
	return Result.DONE


func cart_total(cart: Dictionary) -> int:
	return _total(cart)


## Platz des Eintrags `index` beim Verkäufer
func slot_of(index: int) -> String:
	return goods[index].slot if index >= 0 and index < goods.size() else ""


## Der Erlös des Korbs; der Korb kann Plätze mehrerer Helden enthalten
func _total(cart: Dictionary) -> int:
	var total := 0
	var trade := GameState.rules.trade
	for cart_key: String in cart:
		var parts := cart_key.split("/")
		var owner := hero_named(parts[0])
		var entry := owner.item_at(parts[1]) if owner != null else null
		if entry != null:
			total += trade.sell_price(entry, shop) * int(cart[cart_key])
	return total
