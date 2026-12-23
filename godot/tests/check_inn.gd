extends Node
## Prüfung der Herbergen (`GameState.rules.inn`, G7.4) gegen `docs/regeln/GEBAEUDE.md` 5: Essen mit
## Preis, Hunger, Durst und Zeit; Zimmerpreise mit Aufschlag, Buchen, Erstatten, Tageswechsel;
## Schlafqualität und eine Nacht; die belagerten Herbergen von Lowangen (Wein, Schlafsaal, Betten nach
## Tageswurf, Diebe). Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckInn.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0


## Fenster ohne Anzeige: Hinweise sofort weiter, Fragen mit Ja
class QuietUi extends Dialogs:
	## Gesperrte Einträge der letzten Auswahl
	var last_disabled: Array = []

	func message(_text: String, _timeout := 0.0) -> void:
		pass

	func confirm(_text: String) -> bool:
		return true

	func choose(_title: String, _options: Array, disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		last_disabled = disabled
		return 0

	func number(_question: String, minimum: int, _maximum: int) -> int:
		return minimum

var _inn: InnDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_inn = GameState.rules.inn
	_dice = GameState.rules.dice
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	GameState.active().map = "KVIRASIM"
	_check_meal()
	_check_rooms()
	_check_night()
	_check_siege()
	_check_midnight()
	await _check_night_after_midnight()
	_dice.forced.clear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Mitternacht in den Gashoker Herbergen: Lynchmob vor Ritual, sonst der Traum; Ritual anmelden beim Mieten
func _check_midnight() -> void:
	print("Mitternacht in Gashok")
	var world := GameState.world
	var gashok := InnService.new(Database.building("inn", 2))
	var einkehr := InnService.new(_einkehr())
	world.set_flag(InnService.MURDER_PURSUIT, 1)
	world.set_flag(InnService.RITUAL, 1)
	var lynch := gashok._midnight_event()
	world.set_flag(InnService.MURDER_PURSUIT, 0)
	var ritual := gashok._midnight_event()
	world.set_flag(InnService.DEREGORN, 0xFF)
	var dead := gashok._midnight_event()
	_expect(lynch == "gashok.G17" and ritual == "gashok.G16" and dead.is_empty() and einkehr._midnight_event().is_empty(),
		"Gashok: Lynchmob vor Ritual, ohne Deregorn kein Ritual, andere Herbergen nichts (%s, %s, %s)" % [lynch, ritual, dead])
	world.set_flag(InnService.DEREGORN, 0)
	world.set_flag(InnService.RITUAL, 0)


## Zimmer für einen Tag erst nach Mitternacht gemietet (PT14): Die Nacht bis 8 Uhr verbraucht den Tag, eine zweite
## Nacht geht nicht mehr
func _check_night_after_midnight() -> void:
	print("Nacht nach Mitternacht")
	var saved := Ui.dialogs
	Ui.dialogs = QuietUi.new()
	var world := GameState.world
	world.set_flag(InnService.DREAM_SEEN_2, 1)
	var clock: Clock = World.clock
	clock.advance(posmod(2 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var inn := _einkehr()
	var service := InnService.new(inn)
	var party := GameState.active()
	party.money_heller = 100000
	var booked := _inn.book(party, inn, InnRules.Room.SINGLE, 1)
	await service._sleep_nights(1)
	_expect(booked and clock.hour() == 8 and not _inn.booked_here(inn),
		"um 2 Uhr gemietet, bis 8 Uhr geschlafen: der Tag ist verbraucht, kein Zimmer mehr")
	clock.advance(14 * Clock.HOUR_SECONDS)   # 22 Uhr: Zimmer für einen Tag, die Nacht über Mitternacht zählt einmal
	_inn.book(party, inn, InnRules.Room.SINGLE, 1)
	await service._sleep_nights(1)
	_expect(clock.hour() == 8 and not _inn.booked_here(inn) and world.inn_days == 0,
		"um 22 Uhr gemietet: die Nacht über Mitternacht verbraucht den einen Tag (nicht zwei)")
	# Magie anwenden: Nicht-Zauberkundige gesperrt (Playtest 21.12.2026)
	var quiet := Ui.dialogs as QuietUi
	await service.spell_action()
	var not_casters: Array = []
	for i in party.members.size():
		if party.members[i] != null and not party.members[i].is_spellcaster():
			not_casters.append(i)
	_expect(not not_casters.is_empty() and quiet.last_disabled == not_casters,
		"Herberge, Magie: Nicht-Zauberkundige gesperrt %s" % [quiet.last_disabled])
	Ui.dialogs = saved


func _einkehr() -> InnData:
	return Database.building("inn", 1) as InnData


func _check_meal() -> void:
	print("Essen")
	var party := GameState.active()
	var inn := _einkehr()
	_expect(inn.quality == 4 and inn.price_percent == -30, "Einkehr: Qualität 4, Preis −30 %")
	_expect(_inn.meal_price(party, inn) == 210, "(6 − 4/4) · 6 Helden = 30 Silber, abzüglich 30 Prozent 21 Silber")
	party.building = BuildingEntrance.Type.INN   # in der Herberge ruhen Hunger und Durst
	for hero in party.members:
		hero.hunger = 80
		hero.thirst = 90
	var money := party.money_heller
	var before := World.clock.now()
	var text := _inn.eat(party, inn)
	_expect(text == NltTexts.text("INN", InnDSA2.TEXT_MEAL_FINE) and party.money_heller == money - 210
		and World.clock.now() - before == InnDSA2.MEAL_SECONDS
		and party.members.all(func(hero: Hero) -> bool: return hero.hunger == 0 and hero.thirst == 0),
		"satt, erlesen, 210 H, eine Stunde")
	party.building = 0


func _check_rooms() -> void:
	print("Zimmer")
	var party := GameState.active()
	var inn := _einkehr()
	_expect(_inn.room_price(InnRules.Room.DORMITORY, inn) == 4 and _inn.room_price(InnRules.Room.SINGLE, inn) == 21
		and _inn.room_price(InnRules.Room.SUITE, inn) == 70, "Schlafsaal 5, Einzelzimmer 30, Suite 100 H, je −30 %")
	var money := party.money_heller
	_expect(_inn.book(party, inn, InnRules.Room.SINGLE, 2) and party.money_heller == money - 21 * 6 * 2
		and _inn.booked_here(inn) and not _inn.booked_here(Database.building("inn", 2) as InnData),
		"Einzelzimmer, 2 Tage, 6 Helden: 252 H")
	_expect(_inn.sleep_quality(inn) == 3, "Schlafqualität Einzelzimmer 2 + 1 (gute Herberge)")
	_inn.cancel(party, true)
	_expect(party.money_heller == money and not _inn.booked_here(inn), "aufgegeben: Geld zurück")
	_inn.book(party, inn, InnRules.Room.DORMITORY, 2)
	_inn.daily(GameState.world)
	_expect(_inn.booked_here(inn) and GameState.world.inn_days == 1, "Tageswechsel: noch ein Tag")
	_inn.daily(GameState.world)
	_expect(not _inn.booked_here(inn) and GameState.world.inn_lodging == InnRules.Room.NONE, "zweiter Tageswechsel: Zimmer weg")
	party.money_heller = 10
	_expect(not _inn.book(party, inn, InnRules.Room.SUITE, 1) and GameState.world.inn_lodging == InnRules.Room.NONE,
		"zu wenig Geld: kein Zimmer")
	party.money_heller = money


func _check_night() -> void:
	print("Nacht")
	var party := GameState.active()
	var inn := _einkehr()
	_inn.book(party, inn, InnRules.Room.SUITE, 1)
	var hero := party.members[0]
	var tired := party.members[1]
	for other in party.members:
		other.life = other.max_life - other.life_loss - 8
	tired.rest_spent = true
	var tired_life := tired.life
	var messages: Array[String] = []
	_dice.forced.assign([1, 1])   # W6 für LE und AE des ersten Helden
	_inn.night(party, inn, 0, messages)
	_dice.forced.clear()
	_expect(hero.missing_life() == 8 - 5 and tired.life == tired_life and not tired.rest_spent and not messages.is_empty(),
		"Suite + gute Herberge = Qualität 4: 1 + 4 LE; wer gezaubert hat, schläft nicht")
	# Ohne Zurücksetzen (belagerte Herberge) bleibt die Marke stehen; zwei Wachen schlafen auch nicht
	tired.rest_spent = true
	hero.guard_shifts = 2
	var hero_life := hero.life
	tired_life = tired.life
	messages.clear()
	_inn.night(party, inn, 0, messages, false)
	_expect(tired.rest_spent and tired.life == tired_life and hero.life == hero_life and hero.guard_shifts == 2,
		"ohne Zurücksetzen: Marken bleiben, zwei Wachen schlafen nicht")
	_inn.night(party, inn, 0, messages)
	_expect(not tired.rest_spent and hero.guard_shifts == 0, "gewöhnliche Herberge setzt die Marken zurück")
	_inn.cancel(party, false)


func _check_siege() -> void:
	print("Lowangen")
	var party := GameState.active()
	var siege := Database.building("inn", 5) as InnData
	_expect(_inn.is_siege_inn(siege) and not _inn.is_siege_inn(_einkehr()), "INN 5 ist belagert, die Einkehr nicht")
	@warning_ignore("integer_division")
	_expect(_inn.meal_price(party, siege) == (7 + 7 * -70 / 100) * 3, "Wein: (Marschfähige + 1) mit Aufschlag · 3 H")
	_dice.forced.assign([10, 100, 100, 100, 100, 100, 100, 100, 100])
	_inn.daily(GameState.world)
	_dice.forced.clear()
	_expect(GameState.world.inn_beds.get(4, false) and not _inn.has_beds(siege), "Betten: W100 ≤ Zimmerchance (INN 4 10 %: 10 ja)")
	var money := party.money_heller
	party.map = "LOWANGEN"
	_expect(_inn.book(party, siege, InnRules.Room.SUITE, 5) and GameState.world.inn_lodging == InnRules.Room.DORMITORY
		and GameState.world.inn_days == 1 and party.money_heller == money - 12 and _inn.booked_here(siege),
		"nur Schlafsaal für eine Nacht, 2 H je Held")
	# Nachts: niemand wacht auf (6 × 100), dann jeder Rucksackplatz 100 (nichts weg), Geld W180 = 80
	var rolls: Array[int] = []
	rolls.assign([100, 100, 100, 100, 100, 100])
	for i in party.members.size() * Hero.BACKPACK_SLOTS.size():
		rolls.append(100)
	rolls.append(80)
	_dice.forced.assign(rolls)
	money = party.money_heller
	var text := _inn.night_theft(party, 5)
	_dice.forced.clear()
	_expect(text == NltTexts.text("INN", InnDSA2.TEXT_ROBBED_NIGHT) and party.money_heller == money - 1000,
		"Diebe nachts: (80 + 20) · 10 H weg")
	_dice.forced.assign([1])
	text = _inn.night_theft(party, 5)
	_dice.forced.clear()
	_expect(text == NltTexts.text("INN", InnDSA2.TEXT_THIEF_NOTICED) % [party.members[0].character_name,
		party.members[0].character_name], "jemand wacht auf: der Dieb flieht")
	var provisions := _count(InnDSA2.PROVISIONS)
	text = _inn.morning_theft(party, 30)
	_expect(text == NltTexts.text("INN", InnDSA2.TEXT_ROBBED_MORNING)
		and (_count(InnDSA2.PROVISIONS) == provisions - 1 or provisions == 0), "morgens: ein Proviantpaket weg")
	_expect(_inn.morning_theft(party, 60).is_empty() and _inn.night_theft(party, 30).is_empty(), "W100 über 50: nichts")
	_inn.cancel(party, false)
	party.map = "KVIRASIM"


func _count(item_index: int) -> int:
	var total := 0
	for hero in GameState.active().members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				total += hero.count_at(slot_name)
	return total


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
