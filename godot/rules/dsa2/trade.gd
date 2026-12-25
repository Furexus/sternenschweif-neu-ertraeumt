class_name TradeDSA2
extends TradeRules
## Geld, Preise und Feilschen nach DSA2 (`docs/regeln/HANDEL.md`), wie in den Läden des Originals
## (SHOP.DAT: Kaufliste, Verkaufsliste, Kaufen/Verkaufen, Feilschprobe, Gruppenkasse, Tageswechsel):
## - Die Gruppe hat eine Kasse; wer beitritt, bringt sein Geld mit, wer austritt, nimmt
##   Kasse / Heldenzahl mit.
## - Ein Laden führt jeden Gegenstand seiner Art mit Verfügbarkeit (`Item.shop_category`, als Byte
##   mit Vorzeichen) ab seiner Schwelle, dazu bis zu drei feste Waren; die Läden 8–12 Nahrung nur an
##   Liefertagen.
## - Kauf: Grundpreis plus Aufschlag des Ladens (Nahrung eigener), mal Preiseinheit. Verkauf: die
##   Hälfte davon; beschädigte Ware 1 Heller, persönliche Gegenstände gar nicht.
## - Feilschen (Talent Feilschen) gibt beim Kauf Rabatt und beim Verkauf Aufschlag, 0–30 %; die
##   Erschwernis hängt an der Zahl der verschiedenen Waren und am Gesamtpreis. Ein Patzer verärgert
##   den Händler bis zum nächsten Tag.
## - Je 10 gekaufte Stück eines Gegenstands steigt sein Grundpreis um 10 %, je 10 verkaufte fällt er
##   (nur im Speicher wie im Original: nach einem Neustart gelten wieder die Preise aus ITEMS.DAT).

const HAGGLE_SKILL := "Feilschen"
## A97 (HB-1): Rat der Hexe am Straßenrand – Zeitgeber bis Mitternacht und Nummer des Ladens
const WITCH_BARGAIN := &"strasse_witch_bargain"
const WITCH_BARGAIN_SHOP := &"strasse_witch_bargain_shop"
const WITCH_BARGAIN_BONUS := 3
const MAX_PERCENT := 30
## A97 (T-08): Was der Hehler ankauft (Orknasen, Orkwaffen und -rüstungen, Orkschmuck; Silber- und Goldschmuck, Schmuck,
## Edelsteine, Brosche) und zu wie viel Prozent des üblichen Verkaufspreises (Hehler für Waren und für Waffen)
const FENCE_GOODS: Array[int] = [136, 159, 274, 275, 276, 283, 285, 317, 39, 74, 215, 221, 247, 250, 253, 287, 320]
const FENCE_PERCENT := 150
## A97 (T-10, Nutzerentscheidung 15.12.2026): Edelsteine (250, 287, 320), Schmuck (39, 74, 215, 221, 247) und Brosche (253):
## je Exemplar beim Erhalt eine Probe Schätzen des Besten (Nutzerentscheidung 18.12.2026: das einzelne Stück, nicht die
## Gegenstandsart); gelingt sie, steht der Wert im Tagebuch und der Laden zahlt für dieses Stück 20 % mehr
const APPRAISAL_ITEMS: Array[int] = [250, 287, 320, 39, 74, 215, 221, 247, 253]
const APPRAISAL_SKILL := "Schaetzen"
const APPRAISAL_PERCENT := 120
const TEXT_APPRAISED := "%s hat %s genau begutachtet: Das ist gut %s wert. Ein Händler wird mehr zahlen müssen als sonst."
## Je so viele Stück ändert sich der Grundpreis um so viel Prozent
const TRADE_STEP := 10
const PRICE_CHANGE_PERCENT := 10
## Läden mit Liefertagen für Nahrung (SHOP.DAT 8–12, Lowangen): Merker des Tageswurfs
const FOOD_DELIVERY := {8: &"lowangen_shop_8_daily_roll", 9: &"lowangen_shop_9_daily_roll",
	10: &"lowangen_shop_10_daily_roll", 11: &"lowangen_shop_11_daily_roll",
	12: &"lowangen_shop_12_daily_roll"}
## Liefertag mit W100 ≤ 20
const FOOD_DELIVERY_BELOW := 21
## Unterkünfte über Dragan (Lowangen 22 und 24): Merker und Chance in %, dass heute ein Platz frei ist
const FREE_LODGINGS := {&"lowangen_lodging_22_free_today": 60, &"lowangen_lodging_24_free_today": 50}
## Märkte: Grundschwelle (Kvirasim 5, Gashok 8), höchste Schwelle 20, drei Stände, als
## SHOP-Satz 24 ohne Aufschlag; am 16. Rahja 17 Hal (Markttag nach Spielbeginn) Schwelle 3
const MARKET_BASE := {1: 5, 2: 8}
const MARKET_MAX := 20
const MARKET_STALLS := 3
const MARKET_SHOP := 24
const MARKET_FIRST_DAY := Vector3i(16, 12, 17)
const MARKET_FIRST_THRESHOLD := 3
## Verkäuferin, wenn W100 > 49
const FEMALE_SELLER_ABOVE := 49

## Gehandelte Stück je Gegenstand und geänderte Grundpreise stehen im Weltzustand
## (`WorldState.traded_items`, `item_prices`; im Original nur im Speicher, im Port im Spielstand)


# --- Geld ----------------------------------------------------------------------------------------

func money_text(heller: int) -> String:
	@warning_ignore("integer_division")
	var ducats := heller / 100
	@warning_ignore("integer_division")
	var silver := (heller % 100) / 10
	return "%dD %02dS %dH" % [ducats, silver, heller % 10]


## Beitritt: ein regulärer Held bringt sein Geld in die Kasse, ein NPC behält seins.
## Original-Fehler (behoben, F56; Forum B-13): das Original bucht das Geld als Einnahme, die einem NPC
## der Gruppe seinen Einnahmeanteil gibt – beim Vereinen geteilter Gruppen wandert so ein Teil der Kasse zum NPC. Der
## Port bucht es ohne Anteil.
func join(party: Party, hero: Hero) -> void:
	if hero.npc_id != 0:
		return
	party.money_heller += hero.money_heller
	hero.money_heller = 0


## Austritt: der Held nimmt Kasse / Heldenzahl mit (vor dem Austritt gezählt)
func leave(party: Party, hero: Hero) -> void:
	if hero.npc_id != 0 or party.members.is_empty():
		return
	@warning_ignore("integer_division")
	var share := party.money_heller / party.members.size()
	party.money_heller -= share
	hero.money_heller += share


func pay(party: Party, heller: int) -> bool:
	if heller > party.money_heller:
		return false
	party.money_heller -= heller
	return true


## Einnahme. Im Original zweigt ein NPC in der Gruppe davon seinen Anteil ab (in
## Prozent); die NPCs kommen mit ihren Daten erst später (G10).
func receive(party: Party, heller: int) -> void:
	# Einnahme: ein NPC der Gruppe bekommt zuerst seinen Anteil (in Prozent) in sein eigenes Geld
	var npc := _npc_of(party)
	if npc != null:
		@warning_ignore("integer_division")
		var share := heller * npc.income_share / 100
		heller -= share
		npc.money_heller += share
	party.money_heller += heller


## Der NPC, der mit `party` reist (Gast der aktiven Gruppe mit Gruppe 0 oder mit ihrer Nummer), sonst null
static func _npc_of(party: Party) -> Hero:
	var guest := GameState.guest
	if guest == null or guest.npc_id == 0:
		return null
	var number := GameState.groups.find(party) + 1
	if guest.group == number or (guest.group == 0 and party == GameState.active()):
		return guest
	return null


# --- Läden ---------------------------------------------------------------------------------------

func appraise(world: WorldState, heroes: Array[Hero], item_index: int) -> void:
	if Settings.rules.no_extra_probes or not world.game_started or item_index not in APPRAISAL_ITEMS:
		return
	var appraiser := checks.hero_for_skill(GameState.active_heroes(), APPRAISAL_SKILL, true)
	if appraiser == null:
		return
	for hero in heroes:
		if hero == null:
			continue
		for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item == null or item.item_index != item_index or item.appraisal != 0:
				continue
			# eigenes Exemplar, damit die Schätzung an diesem Stück hängt (`ItemsDSA2.own`)
			item = GameState.rules.items.own(hero, slot_name)
			var success := checks.succeeded(checks.skill(appraiser, APPRAISAL_SKILL, 0))
			item.appraisal = 1 if success else -1
			if success:
				world.add_diary(I18n.t(TEXT_APPRAISED) % [appraiser.character_name, NltTexts.noun(item.item_name),
					money_text(list_price(item) * item.price_unit)])


## Kaufliste: jeder Gegenstand der Art mit Verfügbarkeit ≥ Schwelle (als Byte mit
## Vorzeichen: 255 heißt −1, also nie), die Läden 8–12 Nahrung nur am Liefertag, dazu die festen Waren
func offers(shop: ShopData) -> Array[Item]:
	var result: Array[Item] = []
	if shop.fence != ShopData.Fence.NONE:
		result.assign(shop.extra_items.filter(func(item: Item) -> bool: return item != null))
		return result
	var delivery: StringName = FOOD_DELIVERY.get(shop.index, &"")
	for index in range(1, Database.item_count()):
		var item := Database.item(index)
		if item == null or _availability(item) < shop.assortment_threshold or _kind(item) != shop.kind:
			continue
		if item is Food and not delivery.is_empty() and GameState.world.flag(delivery) == 0:
			continue
		result.append(item)
	for extra in shop.extra_items:
		if extra != null:
			result.append(extra)
	return result


## Verkaufsliste: passende Art, nichts Persönliches
func buys(item: Item, shop: ShopData) -> bool:
	if item == null or item.personal:
		return false
	match shop.fence:
		ShopData.Fence.GOODS:
			return item.item_index in FENCE_GOODS
		ShopData.Fence.WEAPONS:
			return item is Weapon
		ShopData.Fence.FOOD:
			return item is Food
	return _kind(item) == shop.kind


## Grundpreis plus Aufschlag, mindestens 1, mal Preiseinheit; dazu der Schwierigkeitsgrad (G13.1d).
## Feste Preise und Nachlass eines Ereignisses (`ShopData.fixed_prices`, `discount_percent`) gehen vor.
func buy_price(item: Item, shop: ShopData) -> int:
	if shop.fixed_prices.has(item.item_index):
		return shop.fixed_prices[item.item_index]
	var price := maxi(1, Difficulty.scaled(_marked_up(item, shop), GameState.difficulty.price_percent)) * item.price_unit
	if shop.discount_percent > 0:
		price = maxi(1, roundi(price * (100 - shop.discount_percent) / 100.0))
	return price


## Halber Kaufpreis, mindestens 1, mal Preiseinheit; zerbrochene Ware und Rüstung mit gemindertem
## Schutz (Platz +7) 1 Heller
func sell_price(item: Item, shop: ShopData) -> int:
	if shop.fence == ShopData.Fence.FOOD:
		return shop.fence_food_price
	if (item is Weapon and (item as Weapon).broken) or (item is Armour and ((item as Armour).broken
			or (item as Armour).wear > 0)):
		return 1
	var price := maxi(1, _marked_up(item, shop) >> 1) * item.price_unit
	if shop.fence != ShopData.Fence.NONE:
		price = roundi(price * FENCE_PERCENT / 100.0)
	if item.appraisal > 0:
		price = roundi(price * APPRAISAL_PERCENT / 100.0)
	return price


## Feilschprobe: Talent Feilschen, erschwert um die Zahl der Waren (1: +2, 2: +1,
## 3–4: 0, 5–8: −1, ab 9: −2), den Gesamtpreis (unter 100: +2, unter 500: +1, unter 1000: 0, unter
## 2000: −1, sonst −2) und 1; übrige Punkte = Prozent, höchstens 30. A97 (HB-1): Hat die Hexe am Straßenrand den Laden
## genannt, ist die Probe dort bis Mitternacht um 3 leichter
func haggle(hero: Hero, articles: int, total: int, shop: ShopData = null) -> int:
	var handicap := _articles_factor(articles) + _price_factor(total) + 1
	if shop != null and not Settings.rules.no_extra_probes and World.timers.is_running(WITCH_BARGAIN) \
			and GameState.world.flag(WITCH_BARGAIN_SHOP) == shop.index:
		handicap -= WITCH_BARGAIN_BONUS
	var result := checks.skill(hero, HAGGLE_SKILL, handicap)
	if result == haggle_failed():
		return result
	return clampi(result, 0, MAX_PERCENT)


func buy_total(total: int, percent: int) -> int:
	@warning_ignore("integer_division")
	return total - total * percent / 100


func sell_total(total: int, percent: int) -> int:
	@warning_ignore("integer_division")
	return total + total * percent / 100


func ban(shop: ShopData) -> void:
	GameState.world.banned_shops[shop.index] = true


func is_banned(shop: ShopData) -> bool:
	return GameState.world.banned_shops.has(shop.index)


## `count` > 0 gekauft, < 0 verkauft. Erreicht der Zähler +10 bzw. −10, fängt er von vorn an, und
## der Grundpreis ändert sich um ±10 % (in der Rechnung des Originals mit Preiseinheit:
## kleine Preise ändern sich nicht)
func record_trade(item: Item, count: int) -> void:
	var traded: int = GameState.world.traded_items.get(item.item_index, 0) + count
	var step := 0
	if traded >= TRADE_STEP:
		step = PRICE_CHANGE_PERCENT
	elif traded <= -TRADE_STEP:
		step = -PRICE_CHANGE_PERCENT
	if step == 0:
		GameState.world.traded_items[item.item_index] = traded
		return
	GameState.world.traded_items[item.item_index] = 0
	var price := list_price(item)
	@warning_ignore("integer_division")
	GameState.world.item_prices[item.item_index] = price + (price * item.price_unit / 100) * step / item.price_unit


## Marktstand: SHOP-Satz 24 mit der Tagesschwelle des Markts, ohne Aufschlag und feste Waren
func market_stall(market: int, stall: int, kind: ShopData.Kind) -> ShopData:
	var shop := ShopData.new()
	shop.index = MARKET_SHOP
	shop.kind = kind
	shop.assortment_threshold = GameState.world.market_thresholds.get(market, MARKET_BASE.get(market, MARKET_MAX))
	var female := GameState.world.market_female_sellers.get(Vector2i(market, stall), false) as bool
	shop.owner_gender = BuildingData.OwnerGender.FEMALE if female else BuildingData.OwnerGender.MALE
	return shop


## Tageswechsel (Handelsteil): Verärgerungen vorbei, Liefertage, freie Unterkünfte und Märkte neu
func daily(world: WorldState, clock: Clock) -> void:
	world.banned_shops.clear()
	for shop: int in FOOD_DELIVERY:
		world.set_flag(FOOD_DELIVERY[shop], 1 if dice.about(I18n.t("Lebensmittel geliefert"), FOOD_DELIVERY_BELOW - 1).roll(100) < FOOD_DELIVERY_BELOW else 0)
	for lodging: StringName in FREE_LODGINGS:
		world.set_flag(lodging, 1 if dice.about(I18n.t("Platz in der Unterkunft frei"), FREE_LODGINGS[lodging]).roll(100) <= FREE_LODGINGS[lodging] else 0)
	var first_day := Vector3i(clock.day, clock.month, clock.year) == MARKET_FIRST_DAY
	for market: int in MARKET_BASE:
		world.market_thresholds[market] = MARKET_FIRST_THRESHOLD if first_day \
			else dice.about(I18n.t("Markt: Schwelle für besetzte Stände")).between(MARKET_BASE[market], MARKET_MAX)
		for stall in MARKET_STALLS:
			world.market_female_sellers[Vector2i(market, stall)] = dice.about(I18n.t("Markt: Verkäuferin am Stand"), -1, FEMALE_SELLER_ABOVE + 1).roll(100) > FEMALE_SELLER_ABOVE


# --- Hilfen --------------------------------------------------------------------------------------

## Art des Ladens, der den Gegenstand führt: Waffen und Rüstungen, Kräuter/Tränke/Gifte, Gemischtes
func _kind(item: Item) -> ShopData.Kind:
	if item is Weapon or item is Armour:
		return ShopData.Kind.WEAPONS
	if item is Consumable:
		return ShopData.Kind.HERBS
	return ShopData.Kind.GENERAL


## Verfügbarkeit als Byte mit Vorzeichen
func _availability(item: Item) -> int:
	return item.shop_category - 256 if item.shop_category > 127 else item.shop_category


func list_price(item: Item) -> int:
	var base := item.price
	if item.item_index == ANTI_DISEASE_ELIXIR and not Settings.rules.healing_arts_original:
		base = ANTI_DISEASE_ELIXIR_PRICE
	return GameState.world.item_prices.get(item.item_index, base)


## A89 modern (Forum E-10): Das Anti-Krankheitselixier heilt alle Krankheiten und kostet statt 10 dann 30 D
## (Preiseinheit des Gegenstands: Dukaten), damit Heiler und Heilkunde Krankheiten nicht überflüssig werden
const ANTI_DISEASE_ELIXIR := 223
const ANTI_DISEASE_ELIXIR_PRICE := 30


## Grundpreis plus Aufschlag des Ladens (Nahrung eigener)
func _marked_up(item: Item, shop: ShopData) -> int:
	var price := list_price(item)
	var markup := shop.food_markup_percent if item is Food else shop.markup_percent
	@warning_ignore("integer_division")
	return price + price * markup / 100


func _articles_factor(articles: int) -> int:
	if articles == 1:
		return 2
	if articles == 2:
		return 1
	if articles < 5:
		return 0
	return -1 if articles < 9 else -2


func _price_factor(total: int) -> int:
	if total < 100:
		return 2
	if total < 500:
		return 1
	if total < 1000:
		return 0
	return -1 if total < 2000 else -2


func market_shop() -> int:
	return MARKET_SHOP
