extends Node
## Prüfung der Lagerhäuser (`GameState.rules.depot`, G7.5) gegen `docs/regeln/GEBAEUDE.md` 6:
## Öffnungszeit, Unglücke mit Wiederaufbau, Einlagern mit Gebühr und Depotschein, Lagerkosten (A24),
## Abholen mit Schein, Gebühr in der Kasse, Verkauf nach einem Jahr (A25) und Verlusten, neue Stücke
## beim Abholen (F18 im Original, im Port das eingelagerte Stück mit Zustand, F57). Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckDepot.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const DEPOT := 2
const SWORD := 1
const BOOTS := 51
const ARROW := 10
const DAY := Clock.DAY_SECONDS

var _errors := 0
var _depot: DepotDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_depot = GameState.rules.depot
	_dice = GameState.rules.dice
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	_check_hours()
	_check_disasters()
	_check_deposit()
	_check_fees()
	_check_pickup()
	_check_withdraw()
	_check_worn_shoes()
	_dice.forced.clear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_hours() -> void:
	print("Öffnungszeit")
	var hour := Clock.HOUR_SECONDS
	_expect(not _depot.is_open(8 * hour - 1) and _depot.is_open(8 * hour) and _depot.is_open(18 * hour)
		and not _depot.is_open(18 * hour + 1), "8 bis 18 Uhr")
	_expect(_depot.slip(1) == 164 and _depot.slip(2) == 170 and _depot.slip(3) == 176, "Depotscheine 164, 170, 176")


func _check_disasters() -> void:
	print("Unglücke")
	var stock := _depot.stock(DEPOT)
	var now: int = World.clock.now()
	_dice.forced.assign([1])
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.OPEN and stock.event_at == now,
		"erster Besuch: offen, kein Wurf, die 30 ruhigen Tage beginnen (F85)")
	_dice.forced.clear()
	stock.event_at = now - 31 * DAY
	_dice.forced.assign([3])
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.OPEN and stock.event_at == now + DepotDSA2.MONTH,
		"nach 30 Tagen W50 3: nichts, nächster Wurf frühestens in zwei Monaten")
	stock.item_ids.assign([SWORD])
	stock.counts.assign([1])
	stock.event_at = now - 31 * DAY
	_dice.forced.assign([1])
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.BURNED and stock.is_empty()
		and stock.state == DepotStock.State.BURNED, "W50 1: abgebrannt, alles weg")
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.RUINS, "danach Trümmer")
	_expect(stock.event_at == now + 6 * DepotDSA2.MONTH, "Wiederaufbau in 6 Monaten")
	stock.event_at = now
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.REOPENED and stock.state == DepotStock.State.OPEN,
		"danach neu eröffnet")
	stock.event_at = now - 31 * DAY
	_dice.forced.assign([2])
	_expect(_depot.visit(DEPOT) == DepotRules.Visit.PLUNDERED and _depot.visit(DEPOT) == DepotRules.Visit.CLOSED_DOWN
		and stock.event_at == now + 3 * DepotDSA2.MONTH, "W50 2: geplündert, 3 Monate geschlossen")
	stock.state = DepotStock.State.OPEN
	stock.event_at = now


func _check_deposit() -> void:
	print("Einlagern")
	var party := GameState.active()
	var hero := party.members[0]
	var slots := _free_slots(hero, 2)
	var sword := Database.item(SWORD).duplicate() as Weapon
	sword.broken = true
	hero.set_slot(slots[0], sword)
	hero.set_slot(slots[1], Database.item(ARROW), 20)
	var money := party.money_heller
	_depot.deposit(DEPOT, party, [[hero, slots[0], 1], [hero, slots[1], 5]])
	var stock := _depot.stock(DEPOT)
	_expect(party.money_heller == money - 100 and stock.item_ids == [SWORD, ARROW] and stock.counts == [1, 5],
		"1 Dukat Gebühr, zwei Posten")
	_expect(hero.item_at(slots[0]) != sword and hero.count_at(slots[1]) == 15, "Schwert weg, 15 Pfeile bleiben")
	_expect(_count(party, _depot.slip(DEPOT)) == 1 and stock.since == World.clock.now(), "Depotschein, Lagerbeginn")
	_depot.deposit(DEPOT, party, [[hero, slots[1], 15]])
	_expect(_count(party, _depot.slip(DEPOT)) == 1 and hero.item_at(slots[1]) == null and stock.counts == [1, 5, 15],
		"noch ein Posten, kein zweiter Schein")
	# durch den Spielstand (JSON) und zurück, samt Werkstatt der Schmiede
	GameState.rules.smith.hand_over(Database.building("smith", 2) as SmithData, sword)
	var saved := JSON.parse_string(JSON.stringify(SaveCodec.encode_object(GameState.world))) as Dictionary
	var loaded := WorldState.new()
	SaveCodec.decode_into(loaded, saved)
	var copy: DepotStock = loaded.depots.get(DEPOT)
	_expect(copy != null and copy.item_ids == stock.item_ids and copy.counts == stock.counts and copy.since == stock.since,
		"Spielstand: Lagerbestand bleibt")
	_expect(copy != null and copy.items.size() == 3 and copy.items[0] is Weapon and (copy.items[0] as Weapon).broken,
		"Spielstand: das eingelagerte Stück behält seinen Zustand (F57)")
	_expect(int(loaded.smith_repairs[2].item) == SWORD, "Spielstand: Werkstatt der Schmiede bleibt")
	GameState.world.smith_repairs.clear()


func _check_fees() -> void:
	print("Lagerkosten")
	var party := GameState.active()
	var stock := _depot.stock(DEPOT)
	var value := 85 * 10 + _depot.item_value(ARROW, 20)
	_expect(_depot.value(DEPOT) == value, "Warenwert %d H" % value)
	stock.since = World.clock.now() - 10 * DAY
	stock.paid_until = stock.since
	@warning_ignore("integer_division")
	_expect(_depot.fees(DEPOT) == 10 * (value / 300 + 1), "10 Tage · (Wert/300 + 1)")
	var money := party.money_heller
	_depot.settle_fees(DEPOT, party)
	_expect(party.money_heller == money and _depot.fees(DEPOT) > 0, "A24 (DSA2): nur gemeldet, nicht bezahlt")
	Settings.rules.depot_fees_unpaid = false
	_depot.settle_fees(DEPOT, party)
	@warning_ignore("integer_division")
	_expect(party.money_heller == money - 10 * (value / 300 + 1) and _depot.fees(DEPOT) == 0, "Korrektur: bezahlt")
	Settings.rules.depot_fees_unpaid = true
	stock.paid_until = 0


func _check_pickup() -> void:
	print("Abholen: Prüfungen")
	var party := GameState.active()
	var stock := _depot.stock(DEPOT)
	var money := party.money_heller
	party.money_heller = 99
	_expect(_depot.pickup(DEPOT, party).refused == DepotRules.Refusal.NO_FEE, "unter 1 Dukat: DEPOT 8")
	party.money_heller = money
	_expect(_depot.pickup(1, party).refused == DepotRules.Refusal.NO_SLIP, "ohne Schein des Hauses: DEPOT 27")
	stock.since = World.clock.now() - 466 * DAY
	_expect(_depot.pickup(DEPOT, party).refused == DepotRules.Refusal.ALL_SOLD, "466 Tage: alles verkauft")
	stock.since = World.clock.now() - 400 * DAY
	_dice.forced.assign([50, 10, 36, 2, 1, 1])
	var pickup := _depot.pickup(DEPOT, party)
	_expect(pickup.sold == [0, 2] and pickup.lost == [1], "400 Tage (A25, DSA2): W100 > 35 verkauft, W7 = 1 verloren")
	Settings.rules.depot_overdue_inverted = false
	_dice.forced.assign([50, 10, 35, 2, 2, 2])
	pickup = _depot.pickup(DEPOT, party)
	_expect(pickup.sold == [1, 2] and pickup.lost.is_empty(), "Korrektur: W100 ≤ 35 verkauft")
	Settings.rules.depot_overdue_inverted = true
	_expect(stock.counts == [1, 5, 15], "Verkauftes und Verlorenes bleibt im Lager")
	_dice.forced.clear()


func _check_withdraw() -> void:
	print("Abholen")
	var party := GameState.active()
	var stock := _depot.stock(DEPOT)
	stock.since = World.clock.now() - DAY
	var swords := _count(party, SWORD)
	var arrows := _count(party, ARROW)
	_depot.withdraw(DEPOT, party, {1: 3})
	_expect(stock.counts == [1, 2, 15] and _count(party, ARROW) == arrows + 3 and stock.since == World.clock.now(),
		"3 von 5 Pfeilen, neuer Lagerbeginn")
	_depot.withdraw(DEPOT, party, {0: 1, 1: 2, 2: 15})
	_expect(stock.is_empty() and _count(party, SWORD) == swords + 1 and _count(party, _depot.slip(DEPOT)) == 0,
		"alles abgeholt, Schein zurück")
	var broken_back := false
	for hero in party.members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name) as Weapon
			broken_back = broken_back or item != null and item.item_index == SWORD and item.broken
	_expect(broken_back, "F57 (statt F18): das eingelagerte Schwert kommt mit seinem Zustand zurück (zerbrochen)")


## Forum Teil F („Pfandhaus repariert Schuhe“): abgetragene Stiefel kommen genau so abgetragen zurück (F57)
func _check_worn_shoes() -> void:
	print("Abgetragene Stiefel")
	var party := GameState.active()
	var hero := party.members[0]
	var slot := _free_slots(hero, 1)[0]
	var boots := Database.item(BOOTS).duplicate() as Armour
	boots.shoe_wear = 2
	hero.set_slot(slot, boots)
	_depot.deposit(DEPOT, party, [[hero, slot, 1]])
	_depot.stock(DEPOT).since = World.clock.now() - DAY
	_depot.withdraw(DEPOT, party, {0: 1})
	var worn_back := false
	for member in party.members:
		for slot_name in Hero.BACKPACK_SLOTS:
			var item := member.item_at(slot_name) as Armour
			worn_back = worn_back or item != null and item.item_index == BOOTS and item.shoe_wear == 2
	_expect(worn_back and _depot.stock(DEPOT).is_empty(), "Stiefel kommen mit ihrem Verschleiß zurück, nicht neu")


func _free_slots(hero: Hero, count: int) -> Array[String]:
	var result: Array[String] = []
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == null and result.size() < count:
			result.append(slot_name)
	return result


func _count(party: Party, item_index: int) -> int:
	var total := 0
	for hero in party.members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				total += hero.count_at(slot_name)
	return total


func _find(party: Party, item_index: int) -> Weapon:
	for hero in party.members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				return item as Weapon
	return null


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("ok     " + label)
	else:
		_errors += 1
		print("FEHLER " + label)
