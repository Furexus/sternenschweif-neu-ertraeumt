extends Node
## Prüfung der Tavernen (`GameState.rules.tavern`, G7.4) gegen `docs/regeln/GEBAEUDE.md` 4:
## Öffnungszeiten, Gäste, Bier und Wein auf die Zeche, Zechen-Probe und Rausch, Essen, Zechpreller,
## Zeche zahlen, Runde, Platzwechsel bis zum Hinauswurf, keine Zwerge in Taverne 3, Sperrstunde;
## „Talent anwenden“ mit den Talenten der Taverne (Akrobatik, Taschendieb), Menü je Ort.
## Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckTavern.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _tavern: TavernDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_tavern = GameState.rules.tavern
	_dice = GameState.rules.dice
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	GameState.active().building = BuildingEntrance.Type.TAVERN
	_check_hours()
	_check_drinks()
	_check_meal()
	_check_bill()
	_check_seats()
	_check_travellers()
	_check_charm_round()
	await _check_skills()
	_dice.forced.clear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _au() -> TavernData:
	return Database.building("tavern", 1) as TavernData


func _visit() -> TavernRules.Visit:
	return TavernRules.Visit.new(_au())


func _check_hours() -> void:
	print("Öffnungszeiten und Gäste")
	var au := _au()
	_expect(au.quality == 5 and _tavern.closed_text(au, 14) == TavernDSA2.TEXT_CLOSED and _tavern.closed_text(au, 20) == -1
		and _tavern.closed_text(au, 1) == -1 and _tavern.closing_time(au, 3), "Liebliche Au: 16 bis 3 Uhr")
	var fine := Database.building("tavern", 3) as TavernData
	_expect(_tavern.closed_text(fine, 12) == -1 and _tavern.closed_text(fine, 10) == TavernDSA2.TEXT_CLOSED_FINE,
		"Svellt-Taler (Qualität 6): ab 11 Uhr")
	_dice.forced.assign([1])
	var many := _tavern.crowd(au, 12 * 3600)
	_dice.forced.assign([99])
	var few := _tavern.crowd(au, 12 * 3600)
	_dice.forced.clear()
	_expect(many == 3 and few == 1, "Gäste mittags: W99 + Qualität klein = voll (3), groß = leer (1)")
	_expect(_tavern.refusal_text(fine, GameState.active()) == TavernDSA2.TEXT_NO_DWARVES
		and _tavern.refusal_text(au, GameState.active()) == -1, "Taverne 3 bedient keine Zwerge (Durin)")


func _check_travellers() -> void:
	print("Reisende am Tisch")
	var visit := _visit()
	var au := visit.tavern
	var saved := au.travellers_percent
	au.travellers_percent = 30
	visit.seat = TavernRules.Seat.FREE_TABLE
	_dice.forced.assign([30])
	_expect(_tavern.travellers_arrive(visit), "W 30 bei 30 %: Reisende kommen (≤)")
	_dice.forced.assign([31])
	_expect(not _tavern.travellers_arrive(visit), "W 31 bei 30 %: keine")
	visit.seat = TavernRules.Seat.COUNTER
	_dice.forced.assign([0])
	_expect(not _tavern.travellers_arrive(visit), "an der Theke setzt sich niemand dazu")
	visit.seat = TavernRules.Seat.OCCUPIED_TABLE
	_expect(not _tavern.travellers_arrive(visit), "am besetzten Tisch ebenso")
	_dice.forced.clear()
	au.travellers_percent = saved


## A97 (T-05): eine Runde erschnorren – einmal am Tag je Taverne, Ärger beim Wirt vergessen, CH ±1 für einen Tag
func _check_charm_round() -> void:
	print("Runde erschnorren")
	var party := GameState.active()
	var visit := _visit()
	var hero := party.members[0]
	var charisma := hero.attribute("CH")
	var host := BuildingTalk.dialog_id(BuildingTalk.host_number(visit.tavern.index))
	if not host.is_empty():
		GameState.world.dialog_anger[StringName(host)] = 3
	var messages: Array[String] = []
	_expect(_tavern.can_charm_round(visit), "Runde erschnorren angeboten")
	_dice.forced.assign([1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	var success := _tavern.charm_round(visit, party, hero, StringName(host), messages)
	_dice.forced.clear()
	_expect(success and hero.attribute("CH") == charisma + 1 and visit.bill == 0 and visit.rounds == 1
		and (host.is_empty() or not GameState.world.dialog_anger.has(StringName(host))),
		"gelungen: Runde ohne Zeche, CH +1, Ärger beim Wirt vergessen")
	_expect(not _tavern.can_charm_round(visit), "am selben Tag nicht noch einmal")
	var other := TavernRules.Visit.new(Database.building("tavern", 2) as TavernData)
	_expect(_tavern.can_charm_round(other), "in einer anderen Taverne schon")
	GameState.rules.conditions.elapse_time(hero, 24 * 3600, messages)
	_expect(hero.attribute("CH") == charisma, "nach einem Tag ist CH wieder wie vorher")
	var gashok := TavernRules.Visit.new(Database.building("tavern", 3) as TavernData)
	_expect(not _tavern.can_charm_round(gashok), "nicht in Gashok (kein Alkohol)")
	_dice.forced.assign([20, 20, 20, 20, 20, 20])
	_expect(not _tavern.charm_round(other, party, hero, &"", messages) and hero.attribute("CH") == charisma - 1,
		"misslungen: keine Runde, CH −1")
	_dice.forced.clear()
	GameState.rules.conditions.elapse_time(hero, 24 * 3600, messages)
	for member in party.members:
		GameState.rules.conditions.sober_up(member)
	World.timers.start_timer(&"tavern_charm_1", 0)
	World.timers.start_timer(&"tavern_charm_2", 0)
	# Texte nach Geschlecht (Nutzertexte 18.12.2026): kein Text für das andere Geschlecht, {other} immer ersetzt
	var gender := hero.gender
	var wrong := 0
	for sex in [Hero.Gender.MALE, Hero.Gender.FEMALE]:
		hero.gender = sex
		for attempt in 60:
			var text := _tavern.charm_text(party, hero)
			var female_only := text.contains("holde Maid") or text.contains("Burschen") or text.contains("Adligen")
			var male_only := text.contains("Witwe") or text.contains("Schneiderin")
			if text.contains("{") or (sex == Hero.Gender.MALE and female_only) or (sex == Hero.Gender.FEMALE and male_only):
				wrong += 1
	hero.gender = gender
	_expect(wrong == 0, "Texte passen zum Geschlecht, Platzhalter ersetzt")


func _check_drinks() -> void:
	print("Bier und Wein")
	var party := GameState.active()
	var visit := _visit()
	var messages: Array[String] = []
	# erster Held fällt durch die Zechen-Probe, die übrigen schaffen sie
	var rolls: Array[int] = [20, 20, 20]
	for i in (party.members.size() - 1) * 3:
		rolls.append(1)
	_dice.forced.assign(rolls)
	_tavern.serve(visit, party, TavernRules.Drink.BEER, messages)
	_dice.forced.clear()
	var first := party.members[0]
	_expect(visit.bill == 5 and visit.rounds == 1 and first.drunk and messages.size() == 2
		and messages[1] == NltTexts.text("TAVERN", TavernDSA2.TEXT_TOO_MUCH) % first.character_name,
		"Bier: (6 + 1) H abzüglich 30 Prozent = 5 H auf die Zeche, " + first.character_name + " betrunken")
	_dice.forced.assign([1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	_tavern.serve(visit, party, TavernRules.Drink.WINE, messages)
	_dice.forced.clear()
	_expect(visit.bill == 5 + 15 and visit.rounds == 3, "Wein: dreifach (15 H), zählt doppelt")
	# alle betrunken: der Wirt setzt die Gruppe vor die Tür und kassiert
	for hero in party.members:
		GameState.rules.conditions.get_drunk(hero)
	messages.clear()
	var money := party.money_heller
	_tavern.drink_round(visit, party, messages)
	_expect(visit.over and visit.bill == 0 and party.money_heller == money - 20, "alle betrunken: vor die Tür, Zeche bezahlt")
	for hero in party.members:
		GameState.rules.conditions.sober_up(hero)


func _check_meal() -> void:
	print("Essen")
	var party := GameState.active()
	var visit := _visit()
	visit.rounds = 3
	for hero in party.members:
		hero.hunger = 90
	var money := party.money_heller
	var messages: Array[String] = []
	_expect(_tavern.meal_price(party, _au()) == 21, "6 · (6 − 5/4) = 30 Silber, −30 % = 21")
	_tavern.eat(visit, party, messages)
	_expect(party.money_heller == money - 210 and visit.rounds == 2 and party.members[0].hunger < 10
		and messages[0] == NltTexts.text("TAVERN", TavernDSA2.TEXT_MEAL_GOOD),
		"gegessen: 210 H, satt, eine Runde weniger (%d H, Runden %d, Hunger %d)" % [money - party.money_heller,
		visit.rounds, party.members[0].hunger])
	party.money_heller = 50
	_tavern.eat(visit, party, messages)
	_expect(visit.over and party.money_heller == 0 and GameState.world.banned_taverns.has(1)
		and _tavern.refusal_text(_au(), party) == TavernDSA2.TEXT_BANNED, "Zechpreller: Geld weg, Hausverbot")
	GameState.world.banned_taverns.clear()
	party.money_heller = money


func _check_bill() -> void:
	print("Zeche und Runde")
	var party := GameState.active()
	var visit := _visit()
	visit.bill = 40
	var money := party.money_heller
	var messages: Array[String] = []
	_expect(_tavern.pay_bill(visit, party, messages) and party.money_heller == money - 40 and visit.bill == 0
		and messages[0].contains(GameState.rules.trade.money_text(40)), "Zeche 40 H bezahlt")
	visit.crowd = 2
	_dice.forced.assign([20])
	_expect(_tavern.round_price(visit) == 20 + 40 - 10, "Runde: W20 + 20 · 2 Gäste − 10 = 50 Silber")
	_dice.forced.clear()
	var paid_visit := _visit()
	_tavern.pay_round(paid_visit, party, 1, messages)
	_tavern.pay_round(paid_visit, party, 1, messages)
	var late_visit := _visit()
	_tavern.pay_round_late(late_visit, party, 1, messages)
	var after_first := late_visit.rounds_paid
	_tavern.pay_round_late(late_visit, party, 1, messages)
	_expect(paid_visit.rounds_paid == 2 and after_first == -1 and late_visit.rounds_paid == -3,
		"bezahlte Runden: je +1; erst gedrückt −1, dann −2 (%d, %d, %d)" % [paid_visit.rounds_paid, after_first,
		late_visit.rounds_paid])
	party.money_heller = money
	messages.clear()
	visit.bill = 30
	party.money_heller = 10
	messages.clear()
	_expect(not _tavern.pay_bill(visit, party, messages) and visit.over and GameState.world.banned_taverns.has(1),
		"zu wenig Geld: Zechpreller")
	GameState.world.banned_taverns.clear()
	visit = _visit()
	messages.clear()
	_tavern.close(visit, party, messages)
	_expect(visit.over and messages.size() == 1, "Sperrstunde ohne Zeche: der Wirt schiebt Euch hinaus")
	party.money_heller = money


func _check_seats() -> void:
	print("Platz wechseln")
	var party := GameState.active()
	var visit := _visit()
	visit.crowd = 2
	visit.seat = TavernRules.Seat.COUNTER
	var texts: Array[int] = []
	for seat in [TavernRules.Seat.FREE_TABLE, TavernRules.Seat.COUNTER, TavernRules.Seat.FREE_TABLE,
			TavernRules.Seat.OCCUPIED_TABLE, TavernRules.Seat.OCCUPIED_TABLE]:
		texts.append(_tavern.change_seat(visit, seat, party))
	_expect(texts == [16, 15, TavernDSA2.TEXT_LOOKS, TavernDSA2.TEXT_WHISPERS, TavernDSA2.TEXT_SPIES]
		and visit.over and GameState.world.banned_taverns.has(1), "dritter Wechsel Blicke, vierter Getuschel, fünfter: Spione! (%s)" % [texts])
	GameState.world.banned_taverns.clear()
	visit = _visit()
	visit.crowd = 1
	visit.seat = TavernRules.Seat.COUNTER
	_expect(_tavern.change_seat(visit, TavernRules.Seat.COUNTER, party) == 18 and visit.seat_changes == 0,
		"leeres Lokal: Wechsel zählen nicht, „Ihr bleibt an der Theke“")


func _check_skills() -> void:
	print("Talent anwenden")
	var party := GameState.active()
	var hero := party.members[0]
	var place := SkillUse.Place.new()
	place.building = BuildingEntrance.Type.TAVERN
	place.crowd = 1
	_expect(await _menu_size(hero, place) == 3, "leere Taverne: nur die drei Heiltalente")
	place.crowd = 2
	_expect(await _menu_size(hero, place) == 8, "volle Taverne: dazu Akrobatik, Falschspielen, Taschendieb, Musizieren, Tanzen")
	var inn := SkillUse.Place.new()
	inn.building = BuildingEntrance.Type.INN
	_expect(await _menu_size(hero, inn) == 4, "Herberge: dazu Alchemie")
	# Akrobatik gelingt: 3 × W20 = 1, das Publikum gibt 50 Heller
	var money := party.money_heller
	_dice.forced.assign([1, 1, 1, 50])
	var result := await _use(hero, place, 3)
	_dice.forced.clear()
	_expect(result == SkillUse.DONE and party.money_heller == money + 50
		and World.timers.is_running(SkillUse.TIMERS[SkillUse.ACROBATICS]), "Akrobatik: 50 Heller, 8 Stunden Pause")
	_expect(await _use(hero, place, 3) == SkillUse.DONE and party.money_heller == money + 50, "gleich noch einmal: nicht schon wieder")
	# Falschspielen gelingt: 800 Heller wie im Original, ohne A26 ein Viertel
	var rules := Settings.rules
	rules.income_percent = 25
	_dice.forced.assign([1, 1, 1, 800])
	result = await _use(hero, place, 4)
	_expect(result == SkillUse.DONE and party.money_heller == money + 850, "Falschspielen: 800 Heller (A26)")
	rules.full_skill_income = false
	_dice.forced.assign([1, 1, 1, 800])
	result = await _use(hero, place, 4)
	rules.full_skill_income = true
	_dice.forced.clear()
	_expect(result == SkillUse.DONE and party.money_heller == money + 1050, "ohne A26: 25 % = 200 Heller")
	_dice.forced.assign([20, 20, 20])
	result = await _use(hero, place, 5)
	_dice.forced.clear()
	_expect(result == SkillUse.CAUGHT and party.money_heller == 0, "Taschendieb erwischt: alles Geld weg, −2")
	hero.unconscious = true
	_expect(await SkillUse.use(hero, place) == SkillUse.FAILED, "bewusstlos: −1 ohne Menü")
	hero.unconscious = false
	party.money_heller = money


## Startet „Talent anwenden“, liest die Zahl der Talente im Menü und bricht ab
func _menu_size(hero: Hero, place: SkillUse.Place) -> int:
	SkillUse.use(hero, place)
	var popup := await _popup()
	var count := popup.get_node("%Entries").get_child_count() if popup != null else -1
	if popup != null:
		popup.chosen.emit(-1)
	await get_tree().process_frame
	return count


## „Talent anwenden“ mit dem Talent an Stelle `index`; schließt alle Meldungen danach
func _use(hero: Hero, place: SkillUse.Place, index: int) -> int:
	var state := {"result": 0, "done": false}
	var run := func() -> void:
		state.result = await SkillUse.use(hero, place)
		state.done = true
	run.call()
	var popup := await _popup()
	if popup != null:
		popup.chosen.emit(index)
	while not state.done:
		var message := await _popup()
		if message != null:
			message.chosen.emit(-1)
	return state.result


func _popup() -> PopupList:
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupList and child.waiting:
				return child
	return null


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
