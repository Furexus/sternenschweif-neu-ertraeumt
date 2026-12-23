class_name RepairDeal
extends ShopDeal
## Reparatur beim Schmied im Ladenbildschirm (G7.5, `docs/regeln/GEBAEUDE.md` 3): die
## reparaturbedürftigen Stücke eines Helden mit Preis (`GameState.rules.smith`); anderer Held (28)
## nur, wenn mehrere etwas haben. Ein Stück wählen, dann „Feilschen“: Preis nennen und wer feilscht
## (SMITH 9), Patzer SMITH 12 mit Hausverbot, zu wenig Geld SMITH 18, sonst SMITH 19/20; der Schmied
## behält das Stück (SMITH 37 in Lowangen, SMITH 11 bzw. nach 14 Uhr 10) und das Geld.

const SMITH := "SMITH"
const TEXT_WHO := 7
const TEXT_ALL_FINE := 8
const TEXT_REPAIR_PRICE := 9
const TEXT_TOMORROW := 10
const TEXT_AT_WORK := 11
const TEXT_OFFENDED := 12
const TEXT_NO_MONEY := 18
const TEXT_DISCOUNT := 19
const TEXT_NO_DISCOUNT := 20
const TEXT_SCARCE := 37
const TEXT_SMITH := 38
const TEXT_SMITH_CAPITAL := 40
## In Lowangen (Stadt 4) ist Material knapp
const SCARCE_TOWN := "LOWANGEN"

var smith: SmithData
var hero: Hero = null


func _init(smith_data: SmithData) -> void:
	smith = smith_data


## Wer etwas reparieren lassen will; hat keiner etwas, SMITH 8
func start() -> bool:
	if candidates().is_empty():
		await Ui.message(_text(TEXT_ALL_FINE))
		return false
	return await other_hero()


## Helden mit mindestens einem Stück, das der Schmied repariert
func candidates() -> Array[Hero]:
	var result: Array[Hero] = []
	for member in group():
		if not _repairable(member).is_empty():
			result.append(member)
	return result


func title() -> String:
	return hero.character_name if hero != null else ""


func item(index: int) -> Item:
	return hero.item_at(goods[index]) if hero != null and index >= 0 and index < goods.size() else null


func key(index: int) -> Variant:
	return goods[index] if index >= 0 and index < goods.size() else ""


func label(index: int) -> String:
	return price_text(item(index), price(index))


func price(index: int) -> int:
	return GameState.rules.smith.repair_price(smith, item(index)) if item(index) != null else 0


func cart_total(cart: Dictionary) -> int:
	return GameState.rules.smith.repair_price(smith, hero.item_at(cart.keys()[0])) \
		if not cart.is_empty() and hero != null and hero.item_at(cart.keys()[0]) != null else 0


func single() -> bool:
	return true


func summary(cart: Dictionary) -> String:
	if cart.is_empty():
		return ""
	var entry := hero.item_at(cart.keys()[0])
	return GameState.rules.trade.money_text(GameState.rules.smith.repair_price(smith, entry)) if entry != null else ""


func has_other_hero() -> bool:
	return candidates().size() > 1


func other_hero() -> bool:
	var heroes := candidates()
	var chosen: Hero = heroes[0] if heroes.size() == 1 else await choose_from(_text(TEXT_WHO), heroes)
	if chosen == null:
		return false
	hero = chosen
	goods.assign(_repairable(hero))
	return true


func conclude(cart: Dictionary) -> Result:
	if cart.is_empty():
		return Result.OPEN
	var slot_name: String = cart.keys()[0]
	var entry := hero.item_at(slot_name)
	if entry == null:
		return Result.OPEN
	var rules := GameState.rules
	var cost := rules.smith.repair_price(smith, entry)
	var question := NltTexts.format(_text(TEXT_REPAIR_PRICE), [entry.with_article(Item.Case.ACCUSATIVE, true),
		rules.trade.money_text(cost), _smith(TEXT_SMITH), _pronoun()])
	var haggler := await choose_able(question)
	if haggler == null:
		return Result.OPEN
	var percent := rules.trade.haggle(haggler, 1, cost)
	if percent == rules.trade.haggle_failed():
		await Ui.message(_text(TEXT_OFFENDED))
		rules.smith.ban(smith)
		return Result.THROWN_OUT
	cost = rules.trade.buy_total(cost, percent)
	if cost > GameState.active().money_heller:
		await Ui.message(NltTexts.format(_text(TEXT_NO_MONEY), [_smith(TEXT_SMITH)]))
		return Result.OPEN
	await Ui.message(NltTexts.format(_text(TEXT_DISCOUNT), [haggler.character_name, percent, rules.trade.money_text(cost)])
		if percent > 0 else NltTexts.format(_text(TEXT_NO_DISCOUNT), [haggler.character_name]))
	rules.smith.hand_over(smith, entry, hero.count_at(slot_name))
	var text := _text(TEXT_SCARCE) if GameState.active().map == SCARCE_TOWN else ""
	if rules.smith.done_tomorrow(World.clock.time_seconds):
		text += NltTexts.format(_text(TEXT_TOMORROW), [_smith(TEXT_SMITH), _possessive()])
	else:
		text += NltTexts.format(_text(TEXT_AT_WORK), [_smith(TEXT_SMITH_CAPITAL)])
	await Ui.message(text)
	hero.set_slot(slot_name, null)
	rules.trade.pay(GameState.active(), cost)
	return Result.DONE


## Plätze des Helden mit Stücken, die der Schmied repariert
func _repairable(member: Hero) -> Array[String]:
	var result: Array[String] = []
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var entry := member.item_at(slot_name)
		if entry != null and GameState.rules.smith.needs_repair(entry):
			result.append(slot_name)
	return result


## „der Schmied“/„die Schmiedin“ (SMITH 38/39), groß SMITH 40/41
func _smith(base: int) -> String:
	return _text(base + (1 if smith.owner_gender == BuildingData.OwnerGender.FEMALE else 0))


func _pronoun() -> String:
	return "sie" if smith.owner_gender == BuildingData.OwnerGender.FEMALE else "er"


func _possessive() -> String:
	return "ihre" if smith.owner_gender == BuildingData.OwnerGender.FEMALE else "seine"


func _text(index: int) -> String:
	return NltTexts.text(SMITH, index)
