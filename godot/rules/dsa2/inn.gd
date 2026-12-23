class_name InnDSA2
extends InnRules
## Herbergen nach DSA2 (`docs/regeln/GEBAEUDE.md` 5, Herbergsmenü):
## - Essen: (6 − Qualität/4) Silber je lebendem Held, mit dem Preisaufschlag der Herberge;
##   Hunger sinkt um 20 · f, Durst um 30 · f (f = 21 − Qualität, mindestens 1, je höchstens 100),
##   eine Stunde.
## - Zimmer: Schlafsaal 5, Einzelzimmer 30, Suite 100 Heller je Person und Tag (mit
##   Aufschlag), für 1–99 Tage, eine halbe Stunde. Gebucht wird für Herberge und Stadt; jeder
##   Tageswechsel zählt die Tage herunter.
## - Schlafqualität: Zimmerart ± Herbergsqualität (`RestRules.inn_quality`). Wer bei dieser Rast schon
##   den Stabzauber gewirkt hat, schläft nicht.
## - Die neun Herbergen von Lowangen (INN 4–12, Belagerung, `ORTE_UND_EREIGNISSE.md` LW25): nur
##   verdünnter Wein statt Essen, nur der Schlafsaal für eine Nacht (2 Heller je lebendem Held), Betten
##   nur an Tagen, an denen W100 ≤ Zimmerchance; nachts stehlen Diebe.

## Grundpreise der Zimmer in Heller (Schlafsaal, Einzelzimmer, Suite)
const ROOM_PRICES := {Room.DORMITORY: 5, Room.SINGLE: 30, Room.SUITE: 100}
const MAX_DAYS := 99
## Belagerte Herbergen in Lowangen
const SIEGE_INNS := Vector2i(4, 12)
const SIEGE_ROOM_PRICE := 2
const SIEGE_TOWN := "LOWANGEN"
## Zeitbedarf: Essen eine Stunde, Wein und Zimmer eine halbe, Zimmer in der Belagerung 10 Minuten
const MEAL_SECONDS := 3600
const WINE_SECONDS := 30 * 60
const ROOM_SECONDS := 30 * 60
const SIEGE_ROOM_SECONDS := 10 * 60
## INN.LTX: nach dem Essen (erlesen, gut, schal), in den Herbergen 2 und 3 eigene Texte
const TEXT_MEAL_FINE := 20
const TEXT_MEAL_GOOD := 21
const TEXT_MEAL_BAD := 22
const TEXT_MEAL_FINE_GASHOK := 68
const TEXT_MEAL_BAD_GASHOK := 69
const GASHOK_INNS := Vector2i(2, 3)
const TEXT_WINE := 47
const TEXT_THIEF_NOTICED := 50
const TEXT_ROBBED_NIGHT := 51
const TEXT_ROBBED_MORNING := 52
## Diebstahl in der Belagerung: W100 ≤ 20 nachts, ≤ 50 morgens; jemand wacht mit 20 % auf; jeder
## Rucksackgegenstand mit 10 %
const NIGHT_THEFT_BELOW := 21
const MORNING_THEFT_BELOW := 51
const WAKE_PERCENT := 20
const STEAL_PERCENT := 10
const PROVISIONS := 45
const FIRST_BACKPACK_SLOT := 15

var conditions: ConditionRules
var needs: NeedsRules


func _init(ruleset_dice: Dice, ruleset_rest: RestRules, ruleset_trade: TradeRules,
		ruleset_conditions: ConditionRules, ruleset_needs: NeedsRules) -> void:
	super(ruleset_dice, ruleset_rest, ruleset_trade)
	conditions = ruleset_conditions
	needs = ruleset_needs


func max_days() -> int:
	return MAX_DAYS


## Eine der belagerten Herbergen von Lowangen?
func is_siege_inn(inn: InnData) -> bool:
	return inn != null and inn.index >= SIEGE_INNS.x and inn.index <= SIEGE_INNS.y


## Hat die belagerte Herberge heute Betten?
func has_beds(inn: InnData) -> bool:
	return GameState.world.inn_beds.get(inn.index, false)


# --- Essen ---------------------------------------------------------------------------------------

func meal_price(party: Party, inn: InnData) -> int:
	if is_siege_inn(inn):
		var guests := _marching(party) + 1
		@warning_ignore("integer_division")
		return (guests + guests * inn.price_percent / 100) * 3
	@warning_ignore("integer_division")
	var silver := (6 - (inn.quality >> 2)) * _living(party).size()
	@warning_ignore("integer_division")
	silver += silver * inn.price_percent / 100
	return 1 if silver * 10 < 0 else silver * 10


func eat(party: Party, inn: InnData) -> String:
	var factor := 21 - inn.quality
	if is_siege_inn(inn):
		needs.feed_group(party.members, 2, factor * 30)
		trade.pay(party, meal_price(party, inn))
		World.clock.advance(WINE_SECONDS)
		return _text(TEXT_WINE)
	factor = maxi(1, factor)
	var price := meal_price(party, inn)
	var gashok := inn.index >= GASHOK_INNS.x and inn.index <= GASHOK_INNS.y
	var text := TEXT_MEAL_BAD_GASHOK if gashok else TEXT_MEAL_BAD
	if inn.quality < 5:
		text = TEXT_MEAL_FINE_GASHOK if gashok else TEXT_MEAL_FINE
	elif inn.quality < 15:
		text = TEXT_MEAL_GOOD
	needs.feed_group(party.members, factor * 20, factor * 30)
	trade.pay(party, price)
	World.clock.advance(MEAL_SECONDS)
	return _text(text)


# --- Zimmer --------------------------------------------------------------------------------------

func room_price(room: Room, inn: InnData) -> int:
	var base: int = ROOM_PRICES.get(room, 0)
	@warning_ignore("integer_division")
	return base + inn.price_percent * base / 100


func booked_here(inn: InnData) -> bool:
	var world := GameState.world
	return world.inn_lodging != Room.NONE and world.inn_days > 0 and inn != null \
		and world.inn_index == inn.index and world.inn_map == GameState.active().map


## Gesamtpreis: Zimmerpreis · lebende Helden · Tage, mindestens 1 Heller; in der Belagerung 2 Heller
## je lebendem Held für eine Nacht
func booking_price(party: Party, inn: InnData, room: Room, days: int) -> int:
	if is_siege_inn(inn):
		return SIEGE_ROOM_PRICE * _living(party).size()
	return maxi(1, room_price(room, inn) * _living(party).size() * days)


func book(party: Party, inn: InnData, room: Room, days: int) -> bool:
	var siege := is_siege_inn(inn)
	if siege:
		room = Room.DORMITORY
		days = 1
	var price := booking_price(party, inn, room, days)
	if not trade.pay(party, price):
		return false
	var world := GameState.world
	world.inn_lodging = room
	world.inn_days = days
	world.inn_index = inn.index
	world.inn_map = SIEGE_TOWN if siege else party.map
	world.inn_paid = price
	World.clock.advance(SIEGE_ROOM_SECONDS if siege else ROOM_SECONDS)
	return true


func cancel(party: Party, refund: bool) -> void:
	var world := GameState.world
	if refund:
		trade.receive(party, world.inn_paid)
	world.inn_lodging = Room.NONE
	world.inn_days = 0
	world.inn_index = 0
	world.inn_map = ""
	world.inn_paid = 0


func sleep_quality(inn: InnData) -> int:
	return rest.inn_quality(GameState.world.inn_lodging, inn.quality)


# --- Schlafen ------------------------------------------------------------------------------------

## Schlaf in der Herberge: je Nacht der Schlaf der Gruppe, danach in der gewöhnlichen Herberge die Rastmarken zurück
func night(party: Party, inn: InnData, bonus: int, messages: Array[String], reset := true) -> void:
	rest.sleep_group(party.members, sleep_quality(inn), bonus, messages)
	var members: Array[Hero] = []
	members.assign(party.members)
	rest.wash_soot(members, true, messages)   # G20.1c, A51
	if reset:
		rest.reset_rest_marks(party.members)


## Diebe in einer belagerten Herberge, nachts (W100 ≤ 20): Wacht ein verfügbarer Held auf
## (je 20 %), flieht der Dieb (INN 50); sonst fehlen Rucksackgegenstände, Proviant und Geld (INN 51).
## Liefert die Meldung, leer = kein Dieb.
func night_theft(party: Party, roll: int) -> String:
	if roll >= NIGHT_THEFT_BELOW:
		return ""
	for hero in party.members:
		if hero.is_available() and dice.about(I18n.t("%s bemerkt den Dieb") % hero.character_name, WAKE_PERCENT).roll(100) <= WAKE_PERCENT:
			return _text(TEXT_THIEF_NOTICED) % [hero.character_name, hero.character_name]
	for hero in party.members:
		for slot_name in Hero.BACKPACK_SLOTS:
			if dice.about(I18n.t("%s: Diebstahl je Rucksackplatz") % hero.character_name, STEAL_PERCENT).roll(100) <= STEAL_PERCENT:
				var item := hero.item_at(slot_name)
				if item != null and not item.personal:
					hero.set_slot(slot_name, null, 0)
	for i in party.members.size() * 2:
		_take_provisions(party)
	if party.money_heller > 0:
		trade.pay(party, mini(party.money_heller, (dice.about(I18n.t("Gestohlenes Geld")).roll(180) + 20) * 10))
	return _text(TEXT_ROBBED_NIGHT)


## Diebe morgens (W100 21–50): ein Proviantpaket, sonst Geld, sonst ein Rucksackgegenstand
func morning_theft(party: Party, roll: int) -> String:
	if roll < NIGHT_THEFT_BELOW or roll >= MORNING_THEFT_BELOW:
		return ""
	if _take_provisions(party):
		return _text(TEXT_ROBBED_MORNING)
	if party.money_heller > 0:
		trade.pay(party, mini(party.money_heller, (dice.about(I18n.t("Gestohlenes Geld")).roll(90) + 10) * 10))
		return _text(TEXT_ROBBED_MORNING)
	var hero: Hero = dice.about(I18n.t("Bestohlener Held")).pick(party.members)
	var slot_name: String = Hero.BACKPACK_SLOTS[dice.about(I18n.t("Bestohlener Rucksackplatz")).between(0, Hero.BACKPACK_SLOTS.size() - 1)]
	var item := hero.item_at(slot_name) if hero != null else null
	if item == null or item.personal:
		return ""
	hero.set_slot(slot_name, null, 0)
	return _text(TEXT_ROBBED_MORNING)


func _take_provisions(party: Party) -> bool:
	for hero in party.members:
		var slot := hero.slot_of(PROVISIONS)
		if not slot.is_empty():
			hero.remove_one(slot)
			return true
	return false


# --- Tageswechsel --------------------------------------------------------------------------------

func daily(world: WorldState) -> void:
	use_up_day(world)
	# Betten der belagerten Herbergen: W100 ≤ Zimmerchance
	for index in range(SIEGE_INNS.x, SIEGE_INNS.y + 1):
		var inn := Database.building("inn", index) as InnData
		world.inn_beds[index] = inn != null and dice.about(I18n.t("Freies Zimmer in einer belagerten Herberge"), inn.room_chance_percent).roll(100) <= inn.room_chance_percent


## Ein Tag des Zimmers ist verbraucht (Tageswechsel bzw. eine Nacht ohne Mitternacht); bei 0 ist das Zimmer weg
func use_up_day(world: WorldState) -> void:
	if world.inn_days > 0:
		world.inn_days -= 1
		if world.inn_days == 0:
			world.inn_lodging = Room.NONE
			world.inn_index = 0
			world.inn_map = ""


# --- Hilfen --------------------------------------------------------------------------------------

func _living(party: Party) -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in party.members:
		if not hero.dead:
			result.append(hero)
	return result


func _marching(party: Party) -> int:
	return party.members.filter(func(hero: Hero) -> bool: return hero.can_act()).size()


func _text(index: int) -> String:
	return NltTexts.text("INN", index)
