extends Node
## Prüfung von Hunger und Durst (`GameState.rules.needs`), Schlaf und Regeneration (`rules.rest`)
## und Traglast (`rules.carrying`), G2.5, mit den Zahlen aus `docs/regeln/RAST_UND_ZEIT.md` und
## `TRAGLAST_BEWEGUNG.md`. Zum Schluss eine Woche mit laufender Uhr: Hunger und Durst mit Essen aus
## dem Gepäck, eine Krankheit, Schlaf jede Nacht. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckNeeds.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const PROVISIONS := 45
const BEER := 23

var _errors := 0
var _needs: NeedsRules
var _rest: RestRules
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_needs = GameState.rules.needs
	_rest = GameState.rules.rest
	_dice = GameState.rules.dice
	_dice.set_seed(5)
	_check_growth()
	_check_eating()
	_check_starving()
	_check_sleep()
	_check_quality()
	_check_camp()
	_check_carrying()
	_check_week()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Held ohne Gepäck
func _hero(file := "TJALF") -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	hero.hunger = 0
	hero.thirst = 0
	return hero


func _hour(hero: Hero, group: Array[Hero], situation := NeedsRules.Situation.new()) -> Array[String]:
	var messages: Array[String] = []
	_needs.hour(hero, group, situation, messages)
	for text in messages:
		print("  | ", text.replace("\n", " / "))
	return messages


## Steht unter den Meldungen der POISON-Text `index` (mit beliebigen eingesetzten Werten)?
func _said(messages: Array[String], index: int) -> bool:
	return _starts(messages, "POISON", index)


func _check_growth() -> void:
	print("Hunger und Durst je Stunde")
	var hero := _hero()
	var group: Array[Hero] = [hero]
	_hour(hero, group)
	_expect(hero.hunger == 2 and hero.thirst == 4, "Hunger +2, Durst +4")
	hero.satiation = 1
	_hour(hero, group)
	_expect(hero.hunger == 3 and hero.thirst == 6, "gesättigt: +1 und +2")
	hero.satiation = 0
	var resting := NeedsRules.Situation.new()
	resting.slowdown = 1
	_hour(hero, group, resting)
	_expect(hero.hunger == 3 and hero.thirst == 7, "Rastbremse: 2/3 = 0 und 4/3 = 1")
	var inn := NeedsRules.Situation.new()
	inn.in_inn = true
	_hour(hero, group, inn)
	_expect(hero.hunger == 3 and hero.thirst == 7, "Herberge: beides ruht")
	var town := NeedsRules.Situation.new()
	town.in_town = true
	_hour(hero, group, town)
	_expect(hero.hunger == 5 and hero.thirst == 0, "Stadt: kein Durst")
	# P18: die Lage kommt aus der Karte der Gruppe (Stadt, Testkarte; nicht Reise und Dungeon)
	_expect(NeedsSystem.is_town("KVIRASIM") and NeedsSystem.is_town("testmap") and NeedsSystem.is_town("Finster")
		and not NeedsSystem.is_town(TravelMode.MAP_NAME) and not NeedsSystem.is_town("BINGE2"),
		"Stadt aus der Karte der Gruppe: Städte und Testkarte ja, Reise und Dungeon nein")
	hero.thirst = 50
	hero.set_slot(Hero.BODY_SLOTS.filter(func(slot: String) -> bool:
		return not slot in Hero.HANDS and Database.item(NeedsDSA2.TRAVIA_AMULET).fits_body_slot(slot))[0], Database.item(NeedsDSA2.TRAVIA_AMULET))
	_hour(hero, group)
	_expect(hero.hunger == 0 and hero.thirst == 0, "Travia-Amulett angelegt: weder Hunger noch Durst")
	var other := _hero("CALDRIN")
	other.add_to_backpack(Database.item(ConsumeDSA2.MAGIC_BREAD_BAG))
	other.hunger = 40
	other.thirst = 40
	group = [other, hero]
	_hour(other, group)
	_expect(other.hunger == 0 and other.thirst == 44, "magischer Brotbeutel in der Gruppe: kein Hunger")


func _check_eating() -> void:
	print("Essen und Trinken aus dem Gepäck")
	var hero := _hero()
	var group: Array[Hero] = [hero]
	hero.hunger = 91
	hero.add_to_backpack(Database.item(PROVISIONS), 2)
	var messages := _hour(hero, group)
	_expect(hero.hunger == 43 and hero.count_at("InventorySlot_0") == 1 and _said(messages, 39),
			"über 90: Proviantpaket −50, dann +2, Meldung „hat gegessen“")
	hero.hunger = 95
	messages = _hour(hero, group)
	_expect(hero.hunger == 47 and _said(messages, 41), "letzte Ration")

	var other := _hero("CALDRIN")
	group = [hero, other]
	other.add_to_backpack(Database.item(PROVISIONS), 3)
	hero.hunger = 95
	messages = _hour(hero, group)
	_expect(hero.hunger == 47 and other.count_at("InventorySlot_0") == 2 and _said(messages, 45)
			and other.character_name in messages[0], "aus dem Gepäck eines anderen")
	hero.add_to_backpack(Database.item(PROVISIONS))
	hero.unconscious = true
	hero.hunger = 95
	_hour(hero, group)
	_expect(hero.hunger == 47 and hero.count_at("InventorySlot_0") == 1 and other.count_at("InventorySlot_0") == 1,
			"bewusstlos: ein anderer füttert aus seinem Gepäck")
	hero.unconscious = false

	hero.thirst = 92
	hero.add_to_backpack(Database.item(ConsumeDSA2.WATERSKIN))
	hero.add_to_backpack(Database.item(BEER))
	messages = _hour(hero, group)
	_expect(hero.drunk and hero.thirst == 56 and _said(messages, 38), "Bier vor dem Wasserschlauch, betrunken")
	GameState.rules.conditions.sober_up(hero)


func _check_starving() -> void:
	print("Hungern und Verdursten")
	var hero := _hero()
	var group: Array[Hero] = [hero]
	hero.life = 10
	hero.hunger = 100
	var messages := _hour(hero, group)
	_expect(hero.life == 9 and _said(messages, 37), "Hunger 100: 1 LE, „am verhungern“")
	hero.thirst = 100
	messages = _hour(hero, group)
	_expect(hero.life == 7 and _said(messages, 36) and not _said(messages, 37), "beides: 2 LE, die Durstmeldung geht vor")
	hero.life = 6
	messages = _hour(hero, group)
	_expect(hero.life == 4 and hero.unconscious and _said(messages, 42), "unter 5 LE ohnmächtig")
	hero.life = 1
	var loss := hero.life_loss
	var diary_before := GameState.world.diary.size()
	messages = _hour(hero, group)
	_expect(not hero.dead and hero.life == 1 and hero.life_loss == loss + 2,
			"stirbt nicht, das LE-Maximum sinkt je Hungern um 1")
	_expect(loss == 0 and messages.has(NeedsDSA2.starving_text(hero)) and GameState.world.diary.size() == diary_before + 1,
			"Hinweis beim ersten dauerhaften Verlust: Meldung und Tagebuch (B-52)")
	messages = _hour(hero, group)
	_expect(not messages.has(NeedsDSA2.starving_text(hero)), "der Hinweis kommt nur beim ersten Verlust")
	# Aufwachen (A79, B-52): LE-Maximum durch Hungern auf 4 gedrückt
	var saved_wake := Settings.rules.starved_never_wake
	var weak := _hero()
	weak.life_loss = weak.max_life - 4
	weak.life = 1
	weak.unconscious = true
	Settings.rules.starved_never_wake = true
	GameState.rules.conditions.heal(weak, 10)
	_expect(weak.life == 4 and weak.unconscious, "A79 DSA2: LE-Maximum 4 – der Held wacht nie auf")
	Settings.rules.starved_never_wake = false
	GameState.rules.conditions.heal(weak, 1)
	_expect(not weak.unconscious and ConditionsDSA2.wake_life(weak) == 2, "A79 modern: wach ab der Hälfte (2 von 4 LE)")
	weak.life_loss = 0
	_expect(ConditionsDSA2.wake_life(weak) == 5, "A79 modern: höchstens 5 LE wie im Original")
	Settings.rules.starved_never_wake = saved_wake
	hero.life = 1
	_hour(hero, group)
	hero.life_loss = loss + 2
	hero.satiation = 1
	_hour(hero, group)
	_expect(hero.life == 1 and hero.life_loss == loss + 2, "gesättigt: kein Schaden")
	hero.satiation = 0
	var travel := NeedsRules.Situation.new()
	travel.travelling = true
	hero.life = 20
	hero.thirst = 0
	_hour(hero, group, travel)
	messages = _hour(hero, group, travel)
	_expect(messages.is_empty() and hero.life == 18, "auf Reisen kommt dieselbe Meldung nicht zweimal")


func _check_sleep() -> void:
	print("Schlaf")
	var messages: Array[String] = []
	var hero := _hero()
	hero.life = 10
	_dice.forced.assign([3, 4])
	_rest.sleep(hero, 2, 0, messages)
	_expect(hero.life == 15 and _starts(messages, "GLOBLTXT", 31), "Krieger: W6 3 + 2 = 5 LE")
	hero.life = 10
	hero.event_states[RestDSA2.RESTLESS] = 1
	_dice.forced.assign([3, 4])
	_rest.sleep(hero, 2, 0, messages)
	_expect(hero.life == 13 and not hero.event_states.has(RestDSA2.RESTLESS), "unruhige Nacht: halb (5 → 3), nur einmal")
	messages.clear()
	var mage := _hero("CALDRIN")
	mage.life = 5
	mage.astral_energy = 0
	messages.clear()
	_dice.forced.assign([2, 5])
	_rest.sleep(mage, 1, 0, messages)
	_expect(mage.life == 11 and mage.astral_energy == 3, "Zauberkundiger nimmt den größeren Wurf für die LE")
	mage.life = 5
	mage.astral_energy = 0
	mage.restful_nights = 3
	_dice.forced.assign([2, 5, 7])
	_rest.sleep(mage, 1, 1, messages)
	_expect(mage.life == 5 + 6 + 7 + 1 and mage.astral_energy == 3 * 2 + 1 and mage.restful_nights == 2,
			"ruhige Nacht: LE + W10, AE doppelt, Zuschlag auf beide")
	mage.restful_nights = 0
	mage.life = 20
	mage.astral_energy = 10
	messages.clear()
	_dice.forced.assign([1, 1])
	_rest.sleep(mage, 0, -10, messages)
	_expect(mage.life == 16 and mage.astral_energy == 7 and _starts(messages, "GLOBLTXT", 388)
			and _starts(messages, "GLOBLTXT", 389), "negativ: −9/2 = −4 LE, −9/3 = −3 AE")
	mage.restful_nights = 1
	_dice.forced.assign([1, 1, 1])
	_rest.sleep(mage, 0, -20, messages)
	_expect(mage.life == 18 and mage.astral_energy == 8, "ruhige Nacht macht aus dem Schaden +2 LE und +1 AE")
	messages.clear()
	GameState.rules.conditions.make_ill(hero, Hero.Disease.WOUND_FEVER)
	hero.life = 10
	_rest.sleep(hero, 4, 0, messages)
	_expect(hero.life == 10 and _starts(messages, "GLOBLTXT", 33), "krank: keine Regeneration")
	hero.diseases.clear()
	hero.regeneration_block_seconds = 3600
	_rest.sleep(hero, 4, 0, messages)
	_expect(hero.life == 10, "Regenerationssperre")
	hero.regeneration_block_seconds = 0
	_dice.forced.assign([9, 6, 6])
	_rest.sleep(hero, 4, 0, messages, true)
	_expect(hero.life == 10, "seekrank (W100 9 < 10)")
	_dice.forced.clear()


func _check_quality() -> void:
	print("Schlafqualität")
	_expect(_rest.inn_quality(2, 5) == 3 and _rest.inn_quality(2, 10) == 2 and _rest.inn_quality(2, 20) == 1,
			"Herberge: Einzelzimmer 2, gute Herberge +1, schlechte −1")
	var hero := _hero()
	var group: Array[Hero] = [hero]
	_expect(_rest.camp_quality(group) == -1, "Lager ohne alles: 1 − 2")
	hero.add_to_backpack(Database.item(RestDSA2.CUTLERY))
	hero.add_to_backpack(Database.item(RestDSA2.COPPER_KETTLE))
	hero.add_to_backpack(Database.item(RestDSA2.FIRE_SOURCES[0]))
	_expect(_rest.camp_quality(group) == 3, "Essbesteck, Kupferkessel, Zunderkästchen: 3")


func _check_camp() -> void:
	print("Lager: Zuschlag je Held (Schlafqualität)")
	var night := RestRules.CampNight.new()
	night.season = CalendarRules.Season.SUMMER
	var hero := _hero()
	hero.max_life = 30
	hero.life = 30
	_expect(_rest.camp_bonus(hero, night) == 0, "ruhige Sommernacht ohne alles: 0")
	# A97 (Z-09): Unwetter ab gespürter Stufe 3 kostet 1, nicht mit A97 DSA2
	night.weather = RestDSA2.STORM_WEATHER
	var saved_extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	_expect(_rest.camp_bonus(hero, night) == -RestDSA2.STORM_PENALTY, "Unwetter: −1")
	Settings.rules.no_extra_probes = true
	_expect(_rest.camp_bonus(hero, night) == 0, "A97 DSA2: Unwetter ohne Malus")
	Settings.rules.no_extra_probes = saved_extra
	night.weather = 0
	hero.add_to_backpack(Database.item(RestDSA2.SLEEPING_BAG))
	_expect(_rest.camp_bonus(hero, night) == 1, "Schlafsack: +1")
	night.season = CalendarRules.Season.WINTER
	_expect(_rest.camp_bonus(hero, night) == 1, "Winter mit Schlafsack: kein Kältemalus")
	var cold := _hero()
	_expect(_rest.camp_bonus(cold, night) == -2, "Winter ohne Schlafsack: −2")
	night.season = CalendarRules.Season.SPRING
	night.terrain = RestDSA2.TERRAIN_MOUNTAINS
	_expect(_rest.camp_bonus(cold, night) == -2, "Gebirge ohne Decke: −2")
	cold.add_to_backpack(Database.item(RestDSA2.BLANKET))
	_expect(_rest.camp_bonus(cold, night) == 1, "Gebirge mit Decke: +1")
	night.season = CalendarRules.Season.WINTER
	_expect(_rest.camp_bonus(hero, night) == -1, "Winter, Schlafsack, Gebirge ohne Decke: +1 −2")
	night.terrain = 0
	night.season = CalendarRules.Season.SUMMER
	hero.hunger = 100
	_expect(_rest.camp_bonus(hero, night) == 1 - 5, "Hunger über 99: −5")
	hero.hunger = 99
	hero.thirst = 100
	_expect(_rest.camp_bonus(hero, night) == 1 - 5, "Durst über 99: −5")
	hero.thirst = 0
	hero.guard_shifts = 2
	hero.camp_herbs_searched = true
	hero.camp_supplies_searched = true
	hero.rest_spent = true
	_expect(_rest.camp_bonus(hero, night) == 1 - 4 - 2 - 1, "zwei Wachen −4, Kräuter −2, Vorräte/Zauber nur einmal −1")
	_expect(hero.guard_shifts == 0 and not hero.camp_herbs_searched and not hero.camp_supplies_searched
			and not hero.rest_spent, "Marken danach gelöscht")
	night.entered = 3
	_expect(_rest.camp_bonus(hero, night) == 1 - 3, "Vorfall in der Nacht: −3")
	night.entered = 0
	night.course = -3
	_expect(_rest.camp_bonus(hero, night) == 1 - 3, "Eilmarsch: −3")
	night.course = RestDSA2.COURSE_FORCED_MARCH_WARNING
	_expect(_rest.camp_bonus(hero, night) == 1, "Eilmarsch trotz Warnung, gesund: 0 (+1 Schlafsack)")
	hero.life = 15
	_dice.forced.assign([4])
	_expect(_rest.camp_bonus(hero, night) == 1 - 4, "Eilmarsch trotz Warnung, halbe LE: −W5")
	_dice.forced.clear()
	night.course = 0
	night.town_or_dungeon = true
	hero.life = 30
	var hours := {3: 1, 4: 1, 5: 2, 6: 2, 7: 3, 8: 3, 9: 3, 10: 4, 12: 4}
	var hours_ok := true
	for count in hours:
		night.entered = count
		hours_ok = hours_ok and _rest.camp_bonus(hero, night) == hours[count]
	_expect(hours_ok, "Stadt- und Dungeonlager: (Stunden − 8) / 2 + 3, höchstens 10 Stunden")
	night.season = CalendarRules.Season.WINTER
	night.entered = 8
	_expect(_rest.camp_bonus(cold, night) == 2 and _rest.camp_bonus(hero, night) == 3,
			"Winter ohne Schlafsack: (Stunden − 10) / 2 + 3")
	var group: Array[Hero] = [_hero(), _hero("CALDRIN")]
	group[0].life = 10
	group[1].life = 10
	group[0].max_life = 30
	group[1].max_life = 30
	group[0].guard_shifts = 1
	night.town_or_dungeon = false
	night.season = CalendarRules.Season.SUMMER
	night.entered = 0
	var messages: Array[String] = []
	_dice.forced.assign([5, 5, 3, 3])
	_rest.camp_night(group, night, messages)
	_expect(group[0].life == 10 + (5 - 1 - 2) and group[1].life == 10 + 3 - 1,
			"camp_night: Qualität −1 (kein Feuer), Wache −2; der Wachhabende schläft trotzdem")
	_dice.forced.clear()


func _check_carrying() -> void:
	print("Traglast")
	var carrying := GameState.rules.carrying
	var hero := _hero()
	var kk := hero.attribute("KK")
	_expect(carrying.max_load(hero) == kk * 100 and hero.movement_points == 8 and carrying.can_take_more(hero),
			"KK × 100 Unzen, 8 BP ohne Last")
	Settings.rules.carrying_dsa2 = false
	_expect(carrying.max_load(hero) == kk * 50, "A30 aus (Regelwerk): KK × 50 Unzen")
	Settings.rules.carrying_dsa2 = true
	var arrow := Database.item(PROVISIONS)
	hero.set_slot("InventorySlot_0", arrow, ceili(kk * 75.0 / arrow.weight_ounces))
	_expect(hero.movement_points == 5, "ab KK × 75: 8 → 7 − 2 = 5 BP (%d)" % hero.movement_points)
	hero.set_slot("InventorySlot_0", arrow, ceili(kk * 100.0 / arrow.weight_ounces))
	_expect(hero.movement_points == 3 and not carrying.can_take_more(hero), "ab KK × 100: 3 BP, nichts mehr aufnehmen")
	hero.set_slot("InventorySlot_0", null)
	hero.set_slot("InventorySlot_1", Database.item(CarryingDSA2.HEAVY_SWORD))
	_expect(hero.movement_points == 7, "Gegenstand 340 im Rucksack: −1 BP (%d)" % hero.movement_points)
	hero.set_slot("InventorySlot_1", null)


## Eine Woche: Uhr läuft, ein Held mit Dumpfschädel, Proviant und magischer Wasserschlauch in der
## Gruppe, jede Nacht Schlaf im Lager. Wer in einer Nacht aktiv krank ist, regeneriert nicht.
func _check_week() -> void:
	print("Eine Woche")
	GameState.new_game()
	World.clock.reset()
	var ill := _hero("DURIN")
	var mate := _hero("CALDRIN")
	GameState.add_hero(ill, 0)
	GameState.add_hero(mate, 0)
	mate.add_to_backpack(Database.item(PROVISIONS), 20)
	mate.add_to_backpack(Database.item(ConsumeDSA2.MAGIC_WATERSKIN))
	GameState.rules.conditions.make_ill(ill, Hero.Disease.NUMBSKULL)
	var shown: Array[String] = []
	var collect := func(text: String) -> void: shown.append(text)
	EventBus.message.connect(collect)
	var start_day := World.clock.elapsed_days
	var nights_ok := true
	var ill_nights := 0
	for night in 7:
		World.clock.advance(16 * 3600)
		var group := GameState.group_of(ill)
		for hero in group:
			var messages: Array[String] = []
			var sick := hero.active_disease() != 0
			var life := hero.life
			_rest.sleep(hero, _rest.camp_quality(group), 0, messages)
			ill_nights += 1 if sick else 0
			if sick != _starts(messages, "GLOBLTXT", 33) or (sick and hero.life != life):
				nights_ok = false
			shown.append_array(messages)
		World.clock.advance(8 * 3600)
	EventBus.message.disconnect(collect)
	var eaten := 20 - mate.count_at("InventorySlot_0")
	print("  | %d Meldungen, %d Proviantpakete gegessen, %d kranke Nächte, Dumpfschädel %s" % [
		shown.size(), eaten, ill_nights, "aktiv" if ill.active_disease() != 0 else "vorbei"])
	_expect(World.clock.elapsed_days == start_day + 7, "sieben Tage vergangen")
	_expect(ill.hunger <= 92 and mate.hunger <= 92 and ill.thirst == 0 and eaten >= 8,
			"niemand hungert, beide essen aus dem Gepäck (%d Pakete)" % eaten)
	_expect(not ill.dead and ill_nights >= 3 and nights_ok, "krank keine Regeneration (GLOBLTXT 33), sonst schon")
	_expect(_starts(shown, "POISON", 13) and _starts(shown, "POISON", 39), "Meldungen zu Krankheit und Essen")
	GameState.new_game()


## Steht unter den Meldungen der Text `index` aus `file` (Platzhalter passen auf alles)?
func _starts(messages: Array[String], file: String, index: int) -> bool:
	var pattern := RegEx.create_from_string("^" + _escape(NltTexts.text(file, index)) + "$")
	return messages.any(func(text: String) -> bool: return pattern.search(text) != null)


## Text als Muster: Sonderzeichen wörtlich, jeder Platzhalter (%s, %d, %ld) passt auf alles
func _escape(text: String) -> String:
	var result := ""
	var placeholder := RegEx.create_from_string("%l?[sd]")
	var position := 0
	for found in placeholder.search_all(text):
		result += _literal(text.substr(position, found.get_start() - position)) + "[\\s\\S]*"
		position = found.get_end()
	return result + _literal(text.substr(position))


func _literal(text: String) -> String:
	var result := ""
	for character in text:
		result += ("\\" + character) if character in "\\^$.|?*+()[]{}" else character
	return result


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
