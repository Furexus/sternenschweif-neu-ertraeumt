extends Node
## Prüfung von Geld, Preisen und Feilschen (`GameState.rules.trade`, G2.7) gegen
## `docs/regeln/HANDEL.md`: Gruppenkasse bei Beitritt und Austritt, Angebot echter Läden (SHOP.DAT)
## mit Schwelle, festen Waren und Liefertagen, Kauf- und Verkaufspreise, Feilschen mit Erschwernis,
## Patzer und Grenzen, Preisänderung nach je 10 Stück, Tageswechsel der Märkte. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckTrade.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _trade: TradeDSA2


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_trade = GameState.rules.trade
	GameState.rules.dice.set_seed(4)
	GameState.new_game()
	_check_money()
	_check_offers()
	_check_prices()
	_check_haggling()
	_check_drift()
	_check_daily()
	_check_fence()
	_check_appraisal()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_money() -> void:
	print("Gruppenkasse")
	GameState.fill_demo_group()
	var party := GameState.active()
	var hero := party.members[0]
	_expect(party.money_heller == 13100 and GameState.money_of(hero) == 13100 and hero.money_heller == 0,
			"START.GAM: eine Kasse mit 13100 Heller, die Helden tragen nur die Kopie")
	_expect(_trade.money_text(13100) == "131D 00S 0H" and _trade.money_text(1234) == "12D 03S 4H", "Anzeige D/S/H")
	GameState.add_hero(hero, 1)
	@warning_ignore("integer_division")
	_expect(party.money_heller == 13100 - 13100 / 6 and GameState.groups[1].money_heller == 13100 / 6
			and GameState.money_of(hero) == 13100 / 6, "Gruppe teilen: der Held nimmt Kasse / 6 mit")
	# ein Held von außerhalb der Gruppe: ARBOSH (CHR); ohne CHR-Helden ein zweites Exemplar eines START.GAM-Helden
	var newcomer := GameState.load_hero(HEROES + ("ARBOSH.tres" if FileAccess.file_exists(HEROES + "ARBOSH.tres") else "MELINA.tres"))
	newcomer.money_heller = 700
	GameState.add_hero(newcomer, 1)
	@warning_ignore("integer_division")
	_expect(GameState.groups[1].money_heller == 13100 / 6 + 700 and newcomer.money_heller == 0,
			"Beitritt: sein Geld geht in die Kasse")
	@warning_ignore("integer_division")
	_expect(not _trade.pay(party, 1000000) and _trade.pay(party, 100) and party.money_heller == 13100 - 13100 / 6 - 100,
			"zahlen nur, wenn es reicht")
	# Einnahme: ein NPC der Gruppe bekommt seinen Anteil in sein eigenes Geld
	var npc := Hero.new()
	npc.npc_id = 4
	npc.income_share = 10
	GameState.guest = npc
	var before := party.money_heller
	_trade.receive(party, 1000)
	_expect(npc.money_heller == 100 and party.money_heller == before + 900, "Einnahme: 10 % für den NPC, der Rest in die Kasse")
	_trade.receive(GameState.groups[1], 1000)
	_expect(npc.money_heller == 100, "Einnahme einer anderen Gruppe: der NPC reist nicht mit ihr")
	# F56 (Forum B-13): Geld eines zurückkehrenden Helden ist keine Einnahme, der NPC bekommt davon nichts
	var returning := Hero.new()
	returning.money_heller = 500
	before = party.money_heller
	_trade.join(party, returning)
	_expect(npc.money_heller == 100 and party.money_heller == before + 500 and returning.money_heller == 0,
			"Beitritt mit NPC in der Gruppe: das ganze Geld in die Kasse, kein Anteil für den NPC (F56)")
	GameState.guest = null


func _check_offers() -> void:
	print("Angebot")
	var general := Database.building("shop", 1) as ShopData
	var offers := _trade.offers(general)
	_expect(offers.all(func(item: Item) -> bool: return item.shop_category >= 10 or item in general.extra_items)
			and offers.any(func(item: Item) -> bool: return item.item_index == 45)
			and not offers.any(func(item: Item) -> bool: return item is Weapon or item is Consumable),
			"Krämer Kvirasim: nur Gemischtes ab Verfügbarkeit 10, dazu feste Waren (%d)" % offers.size())
	_expect(not offers.any(func(item: Item) -> bool: return item.shop_category == 255), "Verfügbarkeit 255 nie")
	var lowangen := Database.building("shop", 8) as ShopData
	GameState.world.set_flag(&"lowangen_shop_8_daily_roll", 0)
	var without := _trade.offers(lowangen).filter(func(item: Item) -> bool: return item is Food)
	GameState.world.set_flag(&"lowangen_shop_8_daily_roll", 1)
	var with := _trade.offers(lowangen).filter(func(item: Item) -> bool: return item is Food)
	_expect(with.size() > without.size(), "Laden 8: Nahrung nur am Liefertag (%d / %d)" % [without.size(), with.size()])
	var herbs := Database.building("shop", 2) as ShopData
	_expect(_trade.buys(Database.item(145), herbs) and not _trade.buys(Database.item(1), herbs)
			and not _trade.buys(Database.item(133), Database.building("shop", 3) as ShopData),
			"ankaufen: nur die eigene Art, nichts Persönliches")


func _check_prices() -> void:
	print("Preise")
	var general := Database.building("shop", 1) as ShopData
	var provisions := Database.item(45)
	@warning_ignore("integer_division")
	_expect(_trade.buy_price(provisions, general) == (3 - 3 * 20 / 100) * 10, "Proviant beim Krämer (−20 %): 3 Silber → 30 Heller")
	var herbs := Database.building("shop", 2) as ShopData
	var potion := Database.item(145)
	_expect(_trade.buy_price(potion, herbs) == 12 * 100 and _trade.sell_price(potion, herbs) == 6 * 100,
			"Heiltrank beim Kräuterhändler (+20 %): 12 Dukaten, Ankauf die Hälfte")
	# A97 (Z-02): Gerlanje für eine Hexe – zusätzliche Kräuter, Elixier 10 D fest, sonst 20 % Nachlass
	var gerlanje := Database.building("shop", 6) as ShopData
	var bonus := EventPartyNodes._shop_bonus(gerlanje, {"extra_items": [126, 131, 132], "discount": 20, "prices": {"223": 1000}})
	var offered := _trade.offers(bonus).map(func(item: Item) -> int: return item.item_index)
	_expect(not _trade.offers(gerlanje).any(func(item: Item) -> bool: return item.item_index == 126)
		and offered.has(126) and offered.has(131) and offered.has(132) and gerlanje.extra_items.size() == 3,
		"Gerlanje als Schwester: Alraune, Thonnys, Lotos zusätzlich (Ladendaten unverändert)")
	_expect(_trade.buy_price(Database.item(223), bonus) == 1000
		and _trade.buy_price(potion, bonus) == roundi(_trade.buy_price(potion, gerlanje) * 0.8),
		"Gerlanje als Schwester: Elixier 10 D, Heiltrank ein Fünftel billiger")
	var weapons := Database.building("shop", 4) as ShopData
	if weapons == null or weapons.kind != ShopData.Kind.WEAPONS:
		for index in 30:
			var candidate := Database.building("shop", index) as ShopData
			if candidate != null and candidate.kind == ShopData.Kind.WEAPONS:
				weapons = candidate
				break
	var sword := Database.item(1).duplicate() as Weapon
	sword.broken = true
	_expect(_trade.sell_price(sword, weapons) == 1, "zerbrochenes Schwert: 1 Heller")


func _check_haggling() -> void:
	print("Feilschen")
	var hero := GameState.active().members[1]
	var skill := hero.skill("Feilschen")
	_expect(_trade._articles_factor(1) == 2 and _trade._articles_factor(4) == 0 and _trade._articles_factor(9) == -2
			and _trade._price_factor(99) == 2 and _trade._price_factor(1500) == -1 and _trade._price_factor(2000) == -2,
			"Erschwernis nach Zahl der Waren und Gesamtpreis")
	GameState.rules.dice.forced.assign([1, 1, 1])
	var percent := _trade.haggle(hero, 9, 5000)
	_expect(percent >= 0 and percent <= 30, "Ergebnis 0–30 %% (%d, TaW %d)" % [percent, skill])
	# A97 (HB-1): Der Rat der Hexe erleichtert das Feilschen um 3, nur in diesem Laden und bis Mitternacht
	var advised := Database.building("shop", 1) as ShopData
	var results: Array[int] = []
	for shop: ShopData in [null, advised, Database.building("shop", 2) as ShopData]:
		GameState.world.set_flag(TradeDSA2.WITCH_BARGAIN_SHOP, advised.index)
		World.timers.start_timer(TradeDSA2.WITCH_BARGAIN, 1000)
		GameState.rules.dice.forced.assign([5, 5, 5])
		results.append(_trade.haggle(hero, 4, 500, shop))
	World.timers.start_timer(TradeDSA2.WITCH_BARGAIN, 0)
	GameState.world.set_flag(TradeDSA2.WITCH_BARGAIN_SHOP, 0)
	_expect(results[1] == results[0] + 3 and results[2] == results[0], "Rat der Hexe: +3 nur im genannten Laden (%s)" % [results])
	GameState.rules.dice.forced.assign([20, 20, 1])
	var failed := _trade.haggle(hero, 1, 50)
	_expect(failed == _trade.haggle_failed(), "zwei Zwanziger: Patzer")
	GameState.rules.dice.forced.clear()
	_expect(_trade.buy_total(1000, 15) == 850 and _trade.sell_total(1000, 15) == 1150, "Kauf billiger, Verkauf teurer")
	var shop := Database.building("shop", 2) as ShopData
	_trade.ban(shop)
	_expect(_trade.is_banned(shop), "nach dem Patzer handelt der Laden heute nicht mehr")


func _check_drift() -> void:
	print("Preisänderung")
	var herbs := Database.building("shop", 2) as ShopData
	var potion := Database.item(145)
	var before := _trade.buy_price(potion, herbs)
	_trade.record_trade(potion, 9)
	_expect(_trade.buy_price(potion, herbs) == before, "9 Stück: noch gleich")
	_trade.record_trade(potion, 1)
	_expect(_trade.list_price(potion) == 11, "10 Stück gekauft: Grundpreis 10 → 11 Dukaten")
	_trade.record_trade(potion, -10)
	_expect(_trade.list_price(potion) == 10, "10 verkauft: −10 % (11 → 10)")
	var provisions := Database.item(45)
	_trade.record_trade(provisions, 10)
	_expect(_trade.list_price(provisions) == 3, "kleine Preise ändern sich nicht (3 Silber)")
	_expect(potion.price == 10, "die Vorlage bleibt unverändert")


func _check_daily() -> void:
	print("Tageswechsel")
	var world := GameState.world
	var shop := Database.building("shop", 2) as ShopData
	World.clock.reset()
	World.clock.advance(Clock.DAY_SECONDS)
	_expect(not _trade.is_banned(shop) and world.market_thresholds.get(1) == 3 and world.market_thresholds.get(2) == 3,
			"16. Rahja 17 Hal: Verärgerung vorbei, beide Märkte Schwelle 3")
	World.clock.advance(Clock.DAY_SECONDS)
	_expect(world.market_thresholds[1] >= 5 and world.market_thresholds[2] >= 8 and world.market_thresholds[2] <= 20,
			"danach Kvirasim 5–20, Gashok 8–20")
	var free := {&"lowangen_lodging_22_free_today": 0, &"lowangen_lodging_24_free_today": 0}
	for day in 400:
		_trade.daily(world, World.clock)
		for lodging: StringName in free:
			free[lodging] += world.flag(lodging)
	_expect(absi(free[&"lowangen_lodging_22_free_today"] - 240) < 50 and absi(free[&"lowangen_lodging_24_free_today"] - 200) < 50,
			"Unterkünfte 22 und 24 an etwa 60 %% bzw. 50 %% der Tage frei (%s von 400)" % [free.values()])
	var stall := _trade.market_stall(1, 0, ShopData.Kind.HERBS)
	_expect(stall.index == 24 and stall.assortment_threshold == world.market_thresholds[1] and stall.markup_percent == 0,
			"Marktstand: Satz 24, Tagesschwelle, kein Aufschlag")


## A97 (T-08): Hehler für Waren, Waffen, Essen (Ereignisknoten „custom“ mit `fence`)
func _check_fence() -> void:
	print("Hehler")
	var plain := Database.building("shop", 1) as ShopData
	var goods := ShopData.new()
	goods.kind = ShopData.Kind.GENERAL
	goods.fence = ShopData.Fence.GOODS
	var jewelry := Database.item(74)
	var orc := Database.item(275)
	var normal := ShopData.new()
	normal.kind = ShopData.Kind.GENERAL
	_expect(_trade.offers(goods).is_empty() and _trade.buys(jewelry, goods) and _trade.buys(orc, goods)
		and not _trade.buys(Database.item(45), goods), "Hehler: verkauft nichts, kauft Schmuck und Orkwaren, keinen Proviant")
	_expect(_trade.sell_price(jewelry, goods) == roundi(_trade.sell_price(jewelry, normal) * 1.5),
		"Hehler: Goldschmuck zum 1,5-fachen Preis")
	var arms := ShopData.new()
	arms.kind = ShopData.Kind.WEAPONS
	arms.fence = ShopData.Fence.WEAPONS
	_expect(_trade.buys(Database.item(1), arms) and not _trade.buys(jewelry, arms), "Waffenhehler: kauft Waffen, keinen Schmuck")
	var food := EventPartyNodes._shop_bonus(goods, {"extra_items": [45], "prices": {"45": 200}})
	food.fence = ShopData.Fence.FOOD
	food.fence_food_price = 100
	var offered := _trade.offers(food)
	_expect(offered.size() == 1 and offered[0].item_index == 45 and _trade.buy_price(Database.item(45), food) == 200
		and _trade.sell_price(Database.item(45), food) == 100 and not _trade.buys(jewelry, food),
		"Essenshändlerin: Proviant für 2 D, kauft Nahrung für 1 D, sonst nichts")
	var copied := EventPartyNodes._shop_bonus(goods, {"discount": 0})
	_expect(copied.fence == ShopData.Fence.GOODS and plain.fence == ShopData.Fence.NONE, "Hehler bleibt beim Kopieren erhalten")


## A97 (T-10): Schätzen je Exemplar beim Erhalt; gelungen +20 % beim Verkauf dieses Stücks
func _check_appraisal() -> void:
	print("Schätzen")
	var world := GameState.world
	world.game_started = true
	var shop := ShopData.new()
	shop.kind = ShopData.Kind.GENERAL
	var hero := GameState.active_heroes()[0]
	var heroes: Array[Hero] = [hero]
	var plain := Database.item(250)
	var before := _trade.sell_price(plain, shop)
	var diary := world.diary.size()
	hero.set_slot("InventorySlot_13", plain)
	GameState.rules.dice.forced.assign([1, 1, 1, 1, 1, 1])
	_trade.appraise(world, heroes, 250)
	GameState.rules.dice.forced.clear()
	var first := hero.item_at("InventorySlot_13")
	_expect(first != plain and first.appraisal == 1 and world.diary.size() == diary + 1
		and _trade.sell_price(first, shop) == roundi(before * 1.2) and _trade.sell_price(plain, shop) == before,
		"Edelsteine geschätzt: eigenes Exemplar, Tagebuch, Laden zahlt nur für dieses Stück 20 % mehr")
	hero.set_slot("InventorySlot_14", plain)
	GameState.rules.dice.forced.assign([20, 20, 20, 20, 20, 20])
	_trade.appraise(world, heroes, 250)
	GameState.rules.dice.forced.clear()
	var second := hero.item_at("InventorySlot_14")
	_expect(second.appraisal == -1 and first.appraisal == 1 and world.diary.size() == diary + 1
		and _trade.sell_price(second, shop) == before, "zweites Stück eigene Probe: misslungen, kein Aufschlag")
	GameState.rules.dice.forced.assign([1, 1, 1, 1, 1, 1])
	_trade.appraise(world, heroes, 250)
	GameState.rules.dice.forced.clear()
	_expect(second.appraisal == -1 and world.diary.size() == diary + 1, "kein zweiter Versuch am selben Stück")
	hero.set_slot("InventorySlot_15", Database.item(45))
	_trade.appraise(world, heroes, 45)
	_expect(hero.item_at("InventorySlot_15").appraisal == 0, "Proviant wird nicht geschätzt")
	for slot_name in ["InventorySlot_13", "InventorySlot_14", "InventorySlot_15"]:
		hero.set_slot(slot_name, null)
	world.game_started = false


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
