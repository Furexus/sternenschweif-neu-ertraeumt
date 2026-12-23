class_name DepotDSA2
extends DepotRules
## Lagerhäuser nach DSA2 (`docs/regeln/GEBAEUDE.md` 6, Lagerhausmenü):
## - Offen von 8 bis 18 Uhr.
## - Unglücke: Liegt die Unglücksuhr mehr als 30 Tage zurück, würfelt das Haus beim Besuch
##   W50: 1 abgebrannt (DEPOT 5, in 6 Monaten wieder aufgebaut), 2 geplündert (DEPOT 6, in 3 Monaten neu
##   eröffnet), alles ist weg; sonst stellt es die Uhr einen Monat vor. Bis dahin DEPOT 25 bzw. 26,
##   danach DEPOT 7.
## - Lagerkosten: Tage seit dem letzten Einlagern bzw. Abholen · (Warenwert/300 + 1)
##   Heller. Reicht das Geld nicht, DEPOT 17; sonst DEPOT 37 – bezahlt wird im Original nie (A24).
## - Einlagern: 1 Dukat Gebühr, höchstens 255 Posten, der Depotschein des Hauses.
## - Abholen: nur mit Depotschein und 1 Dukat in der Kasse (bezahlt wird er nicht). Nach
##   mehr als 465 Tagen ist alles verkauft (DEPOT 20), nach mehr als 365 Tagen jeder Posten verkauft
##   bei W100 > Tage − 365 (A25); dazu je Posten W(3000/Tage) = 1 zerbrochen oder unauffindbar. Beides
##   gilt nur für diesen Besuch, die Posten bleiben im Lager.
## - Abgeholt werden im Original neue Stücke (F18); der Port gibt das eingelagerte Stück mit Zustand und
##   Anwendungen zurück (F57, Forum B-02). Ist das Lager leer, nimmt der Verwalter den Schein.

const OPENS := 8 * Clock.HOUR_SECONDS
const CLOSES := 18 * Clock.HOUR_SECONDS
const MONTH := 30 * Clock.DAY_SECONDS
const QUIET_DAYS := 30
const DISASTER_DIE := 50
const REBUILD_MONTHS := 6
const REOPEN_MONTHS := 3
const FEE_VALUE := 300
const HANDLING_FEE := 100
const MAX_LOTS := 255
const SLIPS := {1: 164, 2: 170, 3: 176}
const SOLD_AFTER_DAYS := 465
const OVERDUE_AFTER_DAYS := 365
const LOSS_DAYS := 3000


func is_open(time_seconds: int) -> bool:
	return time_seconds >= OPENS and time_seconds <= CLOSES


func stock(number: int) -> DepotStock:
	var depots := GameState.world.depots
	if not depots.has(number):
		depots[number] = DepotStock.new()
	return depots[number]


func visit(number: int) -> Visit:
	var depot := stock(number)
	var now: int = World.clock.now()
	if depot.state != DepotStock.State.OPEN:
		if now < depot.event_at:
			return Visit.RUINS if depot.state == DepotStock.State.BURNED else Visit.CLOSED_DOWN
		depot.state = DepotStock.State.OPEN
		return Visit.REOPENED
	# F85: Beim ersten Besuch wird nicht gewürfelt, die ruhigen Tage beginnen jetzt. Im Original zählt der erste Besuch,
	# als lägen die ruhigen Tage schon hinter dem Lager (zu 4 % sofort abgebrannt oder geplündert)
	if depot.event_at == 0:
		depot.event_at = now
		return Visit.OPEN
	if now - depot.event_at <= QUIET_DAYS * Clock.DAY_SECONDS:
		return Visit.OPEN
	var roll := dice.about(I18n.t("Lagerhaus: Unglück (1 Brand, 2 Plünderung)")).roll(DISASTER_DIE)
	if roll > 2:
		depot.event_at = now + MONTH
		return Visit.OPEN
	depot.state = DepotStock.State.BURNED if roll == 1 else DepotStock.State.PLUNDERED
	depot.event_at = now + MONTH * (REBUILD_MONTHS if roll == 1 else REOPEN_MONTHS)
	depot.since = 0
	depot.clear()
	return Visit.BURNED if roll == 1 else Visit.PLUNDERED


func fees(number: int) -> int:
	var depot := stock(number)
	if depot.is_empty():
		return 0
	@warning_ignore("integer_division")
	var days: int = (World.clock.now() - maxi(depot.since, depot.paid_until)) / Clock.DAY_SECONDS
	return days * daily_fee(value(number))


func settle_fees(number: int, party: Party) -> void:
	if Settings.rules.depot_fees_unpaid:
		return
	trade.pay(party, fees(number))
	stock(number).paid_until = World.clock.now()


func daily_fee(goods_value: int) -> int:
	@warning_ignore("integer_division")
	return goods_value / FEE_VALUE + 1


func value(number: int) -> int:
	var depot := stock(number)
	var total := 0
	for i in depot.item_ids.size():
		total += item_value(depot.item_ids[i], depot.counts[i])
	return total


func item_value(item_id: int, count: int) -> int:
	var item := Database.item(item_id)
	return trade.list_price(item) * item.price_unit * count if item != null else 0


func handling_fee() -> int:
	return HANDLING_FEE


func max_lots() -> int:
	return MAX_LOTS


func slip(number: int) -> int:
	return SLIPS.get(number, 0)


func deposit(number: int, party: Party, lots: Array) -> void:
	var depot := stock(number)
	trade.pay(party, HANDLING_FEE)
	for lot: Array in lots:
		var hero: Hero = lot[0]
		var slot_name: String = lot[1]
		var count: int = lot[2]
		var item := hero.item_at(slot_name)
		if item == null:
			continue
		# F57: das Stück selbst mit seinen Anwendungen (Posten aus älteren Spielständen ohne Stück auffüllen)
		while depot.items.size() < depot.item_ids.size():
			depot.items.append(null)
		while depot.charges.size() < depot.item_ids.size():
			depot.charges.append(-1)
		depot.item_ids.append(item.item_index)
		depot.counts.append(count)
		depot.items.append(item)
		depot.charges.append(-1 if item.stackable else hero.count_at(slot_name))
		var left := hero.count_at(slot_name) - count
		hero.set_slot(slot_name, item if left > 0 and item.stackable else null, left)
	depot.since = World.clock.now()
	if _slip_slot(party, number).is_empty():
		items.give_group(party.members, Database.item(slip(number)), 1)


func pickup(number: int, party: Party) -> Pickup:
	var result := Pickup.new()
	var depot := stock(number)
	if _slip_slot(party, number).is_empty():
		result.refused = Refusal.NO_SLIP
		return result
	if party.money_heller < HANDLING_FEE:
		result.refused = Refusal.NO_FEE
		return result
	@warning_ignore("integer_division")
	var days: int = maxi(1, (World.clock.now() - depot.since) / Clock.DAY_SECONDS)
	if days > SOLD_AFTER_DAYS:
		result.refused = Refusal.ALL_SOLD
		return result
	if days > OVERDUE_AFTER_DAYS:
		for i in depot.item_ids.size():
			var roll := dice.about(I18n.t("Lagerhaus: überfälliges Stück verkauft (%d Tage zu spät)") % (days - OVERDUE_AFTER_DAYS)).roll(100)
			var overdue := days - OVERDUE_AFTER_DAYS
			var sold := (roll > overdue) if Settings.rules.depot_overdue_inverted else (roll <= overdue)
			if sold:
				result.sold.append(i)
	@warning_ignore("integer_division")
	var sides := LOSS_DAYS / days
	for i in depot.item_ids.size():
		if dice.about(I18n.t("Lagerhaus: eingelagertes Stück verloren"), 1).roll(sides) == 1 and i not in result.sold:
			result.lost.append(i)
	return result


func withdraw(number: int, party: Party, take: Dictionary) -> void:
	var depot := stock(number)
	for index: int in take:
		var item := depot.item_of(index)
		var given := 0
		if item.stackable or depot.charges_of(index) < 0:
			given = items.give_group(party.members, item, take[index])
		else:
			# F57: das eingelagerte Stück mit seinem Zustand und seinen Anwendungen zurück
			for i in take[index]:
				if not items.give_instance(party.members, item, depot.charges_of(index)):
					break
				given += 1
		depot.counts[index] -= given
	for i in range(depot.item_ids.size() - 1, -1, -1):
		if depot.counts[i] <= 0:
			depot.remove_lot(i)
	depot.since = World.clock.now()
	if depot.is_empty():
		var slot := _slip_slot(party, number)
		if not slot.is_empty():
			slot[0].set_slot(slot[1], null)


## Wo der Depotschein steckt: [Held, Platz] oder []
func _slip_slot(party: Party, number: int) -> Array:
	for hero in party.members:
		if hero == null:
			continue
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == slip(number):
				return [hero, slot_name]
	return []
