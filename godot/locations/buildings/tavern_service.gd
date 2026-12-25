class_name TavernService
extends BuildingService
## Die Dienste in der Taverne (Fahrplan G7.4, Tavernenmenü, `docs/regeln/GEBAEUDE.md` 4):
## Regeln, Preise und Texte in `GameState.rules.tavern`, der laufende Besuch in `visit`.
##
## - Hinein: Öffnungszeiten (Schild an der Tür), Hausverbot (der Wirt jagt die Gruppe mit dem Knüppel
##   hinaus, je 1 LE), Taverne 3 bedient keine Zwerge.
## - Gleich nach dem Betreten: Sitzplatz wählen (Theke, freier Tisch, ab zwei Gästen ein
##   besetzter Tisch) und die erste Bestellung: Bier, Essen oder eine Runde. Wer nichts will, fliegt.
## - Menü: Unterhalten, Essen und Trinken, Talent anwenden, Platz wechseln, ab zwei Gästen eine
##   Runde ausgeben (nicht in Lowangen), Verlassen (die Zeche wird fällig).
## - Nach jeder Aktion: Sperrstunde um 3 Uhr.
##
## - Der ungeduldige Wirt: Wer an der Tür nicht binnen 10 Sekunden klickt, hört TAVERN 41–43
##   (je nach Klasse der Taverne), danach erscheint die Platzwahl.
## - Reisende am Tisch: Sitzt die Gruppe an einem freien Tisch, kommen nach jeder Stunde mit
##   dem Reisendenanteil der Taverne (TAVERN.DAT +5) Reisende und bitten um einen Platz (TAVERN 100–104).
##
## - Ereignisse einzelner Tavernen (`TAVERN_EVENTS`, Gavron in Lowangen LW24) nach jeder Aktion.
##
## - Unterhalten (`BuildingTalk.talk_in_tavern`): nach dem Sitzplatz der Wirt, niemand oder die Gäste am Tisch.
##
## Die Bestellung in den Tavernen von Gashok (Milch, Tee, Wasser)
## ist nur aus den Texten erschlossen.

const TEXTS := "TAVERN"
## Icons (ICONS.NVF)
const ICON_TALK := 21
const ICON_DRINK := 13
const ICON_SKILL := 25
const ICON_SEAT := 57
## Merker aus K1: die Gruppe sitzt nach dem Vorspann schon in der Taverne
const AFTER_INTRO_FLAG := &"kvirasim_tavern_no_greeting_after_intro"
const ICON_ROUND := 58
## Eigenes Symbol (Faust): Streit suchen (A126)
const ICON_BRAWL := 900
const BASE_ICONS: Array[int] = [21, 13, 25, 57]
## Ereignisse einzelner Tavernen (TAVERN.DAT-Nummer → Datei, Kennung): Gavron in „Orkentod“ (Lowangen)
const TAVERN_EVENTS := {14: ["res://data/dsa/events/stadt_lowangen.devt", "lowangen.LW24-Taverne"]}
## TAVERN.LTX
const TEXT_BANNED := 13
const TEXT_SEATED := 14       # + Platz
const TEXT_LEAVING := 70
const TEXT_HOST := 127        # der Wirt / die Wirtin; + 2: großgeschrieben
const TEXT_WHERE_TO_SIT := 6
const TEXT_FAR_AWAY := 7
const TEXT_COUNTER := 8
const TEXT_SKILL_HERO := 21
const TEXT_ROUND_CALL := 22
const TEXT_ROUND_OFFER := 23
const TEXT_ROUND_SMALL := 25
const TEXT_ROUND_PAY := 26
const TEXT_ROUND_TOAST := 27
const TEXT_ROUND_BACKING_OUT := 29
const TEXT_ROUND_FLEE := 30
const TEXT_MEAL_OFFER := 36
const TEXT_ORDER := 45        # + Klasse der Taverne (0 fein, 1 mittel, 2 einfach)
const TEXT_ONE_BEER := 48
const TEXT_SOMETHING_TO_EAT := 49
const TEXT_ROUND_FOR_ALL := 50
const TEXT_THROWN_OUT := 52   # + Klasse
const TEXT_WOULD_YOU := 59
const TEXT_A_BEER := 60
const TEXT_SPIES := 55
const TEXT_SIEGE_OFFER := 125
const TEXT_NO_ALCOHOL := 134
const TEXT_MILK_OPTION := 135
const TEXT_MILK := 138
const TEXT_ROUND_SMALL_MILK := 143
const TEXT_BEERS := 148
const TEXT_SOME_BEER := 150
const TEXT_ROUND_SMALL_GROUP := 151
const TEXT_ROUND_SMALL_MILK_GROUP := 152
const TEXT_SOME_MILK := 153
## A97 (T-05): Antwort im Menü „Essen und Trinken“ und Frage nach dem Helden
const TEXT_CHARM_OPTION := "Versuchen, mit Betörung eine Runde zu erschnorren"
const TEXT_CHARM_WHO := "Wer soll es versuchen?"
## Zeitbedarf: erste Bestellung 10, Talent 30 Minuten
const ORDER_SECONDS := 10 * 60
const SKILL_SECONDS := 30 * 60
## Gashok: Hat der Wirt schon gesagt, dass es keinen Alkohol gibt?
const NO_ALCOHOL_TOLD := &"gashok_tavern_no_alcohol_told"
## Der Wirt wird ungeduldig, wenn die Gruppe so lange an der Tür steht (Sekunden; Original 180 Ticks)
const DOOR_WAIT_SECONDS := 10.0
const TEXT_IMPATIENT := 41    # + Klasse der Taverne
const TEXT_TRAVELLERS := 100
const TEXT_TRAVELLERS_WELCOME := 101
const TEXT_TRAVELLERS_REFUSE := 102
const TEXT_TRAVELLERS_THANKS := 103
const TEXT_TRAVELLERS_GRUMBLE := 104
## Prüfszenen schalten das Warten an der Tür ab
static var door_wait := true
## Zeitpunkt (`Clock.now`) der letzten Reisendenprobe
var _last_travellers_check := 0

var visit: TavernRules.Visit


func _init(building: BuildingData) -> void:
	super(building)
	visit = TavernRules.Visit.new(building as TavernData)


func save_state() -> Dictionary:
	return {"seat": int(visit.seat), "rounds": visit.rounds, "seat_changes": visit.seat_changes,
		"rounds_paid": visit.rounds_paid, "bill": visit.bill, "crowd": visit.crowd, "over": visit.over,
		"travellers_check": _last_travellers_check}


func restore(state: Dictionary) -> void:
	visit.seat = int(state.get("seat", 0)) as TavernRules.Seat
	visit.rounds = int(state.get("rounds", 0))
	visit.seat_changes = int(state.get("seat_changes", 0))
	visit.rounds_paid = int(state.get("rounds_paid", 0))
	visit.bill = int(state.get("bill", 0))
	visit.crowd = int(state.get("crowd", 1))
	visit.over = bool(state.get("over", false))
	_last_travellers_check = int(state.get("travellers_check", World.clock.now()))


## Nach dem Laden: Wirts- bzw. Tischgespräch (Zeche, Zeit) und Ereignis der Taverne melden zurück, danach wie nach jeder
## Aktion
func after_resumed(tag: Dictionary, runner: EventRunner) -> void:
	match str(tag.get("kind", "")):
		"tavern_chat":
			apply_event(runner)
			if runner is DialogRunner and (runner as DialogRunner).talked():
				World.clock.advance(int(tag.get("seconds", 0)))
			await _after_action()
		"tavern_event":
			apply_event(runner)
			await _closing()
		_:
			await super(tag, runner)


func may_enter() -> bool:
	var rules := _rules()
	var closed := rules.closed_text(visit.tavern, World.clock.hour())
	if closed >= 0:
		await Ui.message(_text(closed))
		return false
	if TavernBrawl.banned_today(visit.tavern):
		await Ui.message(TavernBrawl.ban_text(visit.tavern))
		return false
	var refusal := rules.refusal_text(visit.tavern, GameState.active())
	if refusal >= 0:
		await Ui.message(rules.text(visit, refusal))
		if refusal == TEXT_BANNED:
			_beaten(1)
		return false
	return true


func entered() -> void:
	var rules := _rules()
	visit.crowd = rules.crowd(visit.tavern, World.clock.time_seconds)
	_last_travellers_check = World.clock.now()
	# Nach dem Vorspann (K1) sitzt die Gruppe schon an einem freien Tisch: keine Platzfrage, keine Bestellung. Nur, solange K1 sie
	# hineinführt: In älteren Spielständen steht der Merker noch und gälte sonst für die nächste Taverne
	var after_intro := GameState.world.flag(AFTER_INTRO_FLAG) != 0
	GameState.world.set_flag(AFTER_INTRO_FLAG, 0)
	if after_intro and EventRunner.is_any_running():
		visit.seat = TavernRules.Seat.FREE_TABLE
		await _after_action()
		return
	await _wait_at_door()
	var seats := [_text(TEXT_COUNTER), _text(TEXT_COUNTER + 1)]
	if visit.crowd >= 2:
		seats.append(_text(TEXT_COUNTER + 2))
	seats.append(_text(TEXT_FAR_AWAY))
	var choice := await Ui.choose(_text(TEXT_WHERE_TO_SIT), seats)
	if choice < 0 or choice == seats.size() - 1:
		wants_leave = true
		return
	visit.seat = (choice + 1) as TavernRules.Seat
	await Ui.message(_text(TEXT_SEATED + visit.seat))
	await _first_order()
	if not visit.over:
		World.clock.advance(ORDER_SECONDS)
	await _after_action()


## An der Tür warten: ein Klick oder Tastendruck bringt die Platzwahl; nach 10 Sekunden ohne
## Eingabe spricht der Wirt (TAVERN 41–43) und die Platzwahl folgt
func _wait_at_door() -> void:
	if not door_wait:
		return
	var tree := Ui.get_tree()
	while Input.is_anything_pressed():
		await tree.process_frame
	var waited := 0.0
	while waited < DOOR_WAIT_SECONDS:
		await tree.process_frame
		if Input.is_anything_pressed():
			return
		waited += tree.root.get_process_delta_time()
	await Ui.message(_rules().text(visit, TEXT_IMPATIENT + _class()))


func icons() -> Array[int]:
	var result: Array[int] = []
	result.assign(BASE_ICONS)
	if visit.crowd >= 2 and not _rules().is_siege(visit.tavern):
		result.append(ICON_ROUND)
	if visit.crowd >= 2 and TavernBrawl.is_active():
		result.append(ICON_BRAWL)
	result.append(BuildingScreen.ICON_EXIT)
	return result


func on_icon(icon: int) -> bool:
	match icon:
		ICON_TALK:
			await BuildingTalk.talk_in_tavern(self)
		ICON_DRINK:
			await drink_menu()
		ICON_SKILL:
			await _use_skill()
		ICON_SEAT:
			await _change_seat()
		ICON_ROUND:
			await Ui.message(_text(TEXT_ROUND_CALL) % _first_marching().character_name)
			await _round()
		ICON_BRAWL:
			await _provoke()
		_:
			return false
	await _after_action()
	return true


## Gehen: die Zeche zahlen bzw. ein Gruß des Wirts
func can_leave() -> bool:
	var rules := _rules()
	var messages: Array[String] = []
	if visit.bill == 0:
		messages.append(rules.text(visit, TEXT_LEAVING))
	else:
		rules.pay_bill(visit, GameState.active(), messages)
	await _show(messages)
	return true


# --- Bestellen -----------------------------------------------------------------------------------

func _first_order() -> void:
	var rules := _rules()
	if rules.is_teetotal(visit.tavern):
		await _teetotal_order()
		return
	if rules.is_siege(visit.tavern):
		if not await siege_wine():
			await _thrown_out()
		return
	var party := GameState.active()
	var marching := _marching()
	var options := [_text(TEXT_ONE_BEER) if marching < 2 else _text(TEXT_BEERS) % marching,
		_text(TEXT_SOMETHING_TO_EAT)]
	if visit.crowd >= 2:
		options.append(_text(TEXT_ROUND_FOR_ALL))
	match await Ui.choose(rules.text(visit, TEXT_ORDER + _class()), options):
		0:
			var messages: Array[String] = []
			rules.serve_at_door(visit, party, messages)
			await _show(messages)
		1:
			if not await _offer_meal():
				await _thrown_out()
		2:
			await _round()
		_:
			await _thrown_out()


## „Essen und Trinken“ (auch aus dem Wirtsgespräch, Engine-Funktion `tavern_meal`)
func drink_menu() -> void:
	var rules := _rules()
	if rules.is_teetotal(visit.tavern):
		await _teetotal_order()
		return
	if rules.is_siege(visit.tavern):
		await siege_wine()
		return
	var marching := _marching()
	var options := [_text(TEXT_A_BEER) if marching < 2 else _text(TEXT_SOME_BEER) % marching,
		_text(TEXT_A_BEER + 1), _text(TEXT_A_BEER + 2)]
	if rules.can_charm_round(visit):
		options.append(I18n.t(TEXT_CHARM_OPTION))
	match await Ui.choose(_text(TEXT_WOULD_YOU), options):
		0:
			await _serve(TavernRules.Drink.BEER)
		1:
			await _serve(TavernRules.Drink.WINE)
		2:
			await _offer_meal()
		3:
			await _charm_round()


## A97 (T-05): ein gewählter Held versucht, mit Betören eine Runde zu erschnorren (`TavernRules.charm_round`)
func _charm_round() -> void:
	var hero := await choose_hero(I18n.t(TEXT_CHARM_WHO))
	if hero == null:
		return
	var messages: Array[String] = []
	var host := StringName(BuildingTalk.dialog_id(BuildingTalk.host_number(visit.tavern.index)))
	_rules().charm_round(visit, GameState.active(), hero, host, messages)
	await _show(messages)


func _serve(drink: TavernRules.Drink) -> void:
	var messages: Array[String] = []
	_rules().serve(visit, GameState.active(), drink, messages)
	await _show(messages)


## Essen anbieten (TAVERN 36); false, wenn die Gruppe ablehnt
func _offer_meal() -> bool:
	var rules := _rules()
	var party := GameState.active()
	var question := _text(TEXT_MEAL_OFFER) % [rules.meal_price(party, visit.tavern), _host()]
	if not await Ui.confirm(question):
		return false
	var messages: Array[String] = []
	rules.eat(visit, party, messages)
	await _show(messages)
	return true


## Lowangen: nur verdünnter Wein (TAVERN 125; auch aus dem Wirtsgespräch, Engine-Funktion `tavern_refresh`)
func siege_wine() -> bool:
	if not await Ui.confirm(_text(TEXT_SIEGE_OFFER)):
		return false
	await _serve(TavernRules.Drink.WINE)
	return true


## Gashok: kein Alkohol. Beim ersten Mal Bier oder Wein bestellt, sagt es der Wirt (TAVERN 134);
## danach Milch, Tee, Wasser oder Essen (Vermutung nach den Texten 135–140)
func _teetotal_order() -> void:
	var world := GameState.world
	var marching := _marching()
	if not world.is_set(NO_ALCOHOL_TOLD):
		world.set_flag(NO_ALCOHOL_TOLD, 1)
		var first := await Ui.choose(_text(TEXT_WOULD_YOU), [_text(TEXT_A_BEER) if marching < 2
			else _text(TEXT_SOME_BEER) % marching, _text(TEXT_A_BEER + 1), _text(TEXT_A_BEER + 2)])
		if first == 2:
			await _offer_meal()
			return
		if first < 0:
			return
		await Ui.message(_rules().text(visit, TEXT_NO_ALCOHOL))
	var options := [_text(TEXT_MILK_OPTION) if marching < 2 else _text(TEXT_SOME_MILK) % marching,
		_text(TEXT_MILK_OPTION + 1), _text(TEXT_MILK_OPTION + 2), _text(TEXT_A_BEER + 2)]
	var choice := await Ui.choose(_text(TEXT_WOULD_YOU), options)
	if choice < 0:
		return
	if choice == 3:
		await _offer_meal()
		return
	await Ui.message(_rules().text(visit, TEXT_MILK + choice))
	if choice < 2:
		await _serve(TavernRules.Drink.MILK)


# --- Runde, Platz --------------------------------------------------------------------------------

## Eine Runde ausgeben: Preis W20 + 20 · Gäste − 10 Silber; wer sich drückt, bekommt Ärger
func _round() -> void:
	var rules := _rules()
	var party := GameState.active()
	var price := rules.round_price(visit)
	var affordable := party.money_heller >= price * 10
	var marching := _marching()
	var teetotal := rules.is_teetotal(visit.tavern)
	var small := _text(TEXT_ROUND_SMALL_MILK if teetotal else TEXT_ROUND_SMALL) if marching < 2 \
		else _text(TEXT_ROUND_SMALL_MILK_GROUP if teetotal else TEXT_ROUND_SMALL_GROUP) % marching
	var offer := _text(TEXT_ROUND_OFFER) % [_host(true), price, _host()]
	var options := [small]
	if affordable:
		options.append_array([_text(TEXT_ROUND_PAY), _text(TEXT_ROUND_TOAST)])
	var choice := -1
	while choice < 0:
		choice = await Ui.choose(offer, options)
	var messages: Array[String] = []
	if choice > 0:
		rules.pay_round(visit, party, price, messages)
		await _show(messages)
		return
	var ways := [_text(TEXT_ROUND_FLEE), _text(TEXT_ROUND_FLEE + 1)]
	if affordable:
		ways.append(_text(TEXT_ROUND_FLEE + 2))
	var way := -1
	while way < 0:
		way = await Ui.choose(_text(TEXT_ROUND_BACKING_OUT), ways)
	if way == 2:
		rules.pay_round_late(visit, party, price, messages)
	else:
		messages.append(rules.refuse_text(way == 0))
		rules.refuse_round(visit, party, way == 0)
	await _show(messages)


func _change_seat() -> void:
	var options := [_text(TEXT_COUNTER), _text(TEXT_COUNTER + 1)]
	if visit.crowd >= 2:
		options.append(_text(TEXT_COUNTER + 2))
	var choice := await Ui.choose(_text(TEXT_WHERE_TO_SIT), options)
	if choice < 0:
		return
	var result := _rules().change_seat(visit, choice + 1, GameState.active())
	await Ui.message(_text(result) % _first_marching().character_name if result == TEXT_SPIES else _text(result))


## Talent anwenden: Wer beim Falschspielen oder Taschendiebstahl erwischt wird, fliegt
## und hat Hausverbot
func _use_skill() -> void:
	var hero := await choose_hero(_text(TEXT_SKILL_HERO))
	if hero == null:
		return
	var place := SkillUse.Place.new()
	place.building = BuildingEntrance.Type.TAVERN
	place.crowd = visit.crowd
	var result := await SkillUse.use(hero, place)
	if result == SkillUse.CAUGHT:
		_rules().ban(visit.tavern)
		visit.over = true
		if SkillUse.last_skill == SkillUse.CHEATING and TavernBrawl.follows(TavernBrawl.Cause.CHEATING):
			_brawl(TavernBrawl.Cause.CHEATING, hero)
	elif result == SkillUse.FAILED and FLOPS.has(SkillUse.last_skill) and TavernBrawl.follows(FLOPS[SkillUse.last_skill]):
		_brawl(FLOPS[SkillUse.last_skill], hero)
	World.clock.advance(SKILL_SECONDS)


# --- Rauferei (A126) ------------------------------------------------------------------------------

const TEXT_PROVOKE_WHO := "Wer soll Streit suchen?"
const FLOPS := {SkillUse.MUSIC: TavernBrawl.Cause.MUSIC, SkillUse.DANCING: TavernBrawl.Cause.DANCING,
	SkillUse.ACROBATICS: TavernBrawl.Cause.ACROBATICS}


## Streit suchen: meist gibt es eine Rauferei, sonst nur einen Rauswurf
func _provoke() -> void:
	var hero := await choose_hero(I18n.t(TEXT_PROVOKE_WHO))
	if hero == null:
		return
	if TavernBrawl.follows(TavernBrawl.Cause.PROVOKED):
		_brawl(TavernBrawl.Cause.PROVOKED, hero)
		return
	await Ui.message(I18n.t((TavernBrawl.CAUSES[TavernBrawl.Cause.PROVOKED] as Array).pick_random()).format({"hero": hero.character_name}))
	await Ui.message(TavernBrawl.thrown_out_text(hero))
	TavernBrawl.ban_thrown_out(visit.tavern)
	visit.over = true


## Der Besuch ist vorbei; sobald die Gruppe draußen ist, beginnt die Rauferei. Die Zeche geht im Durcheinander unter.
func _brawl(cause: TavernBrawl.Cause, hero: Hero) -> void:
	visit.bill = 0
	visit.over = true
	_start_brawl(visit.tavern, cause, hero)


static func _start_brawl(tavern: TavernData, cause: TavernBrawl.Cause, hero: Hero) -> void:
	while BuildingScreen.current != null:
		await Ui.get_tree().process_frame
	await TavernBrawl.run(tavern, cause, hero)


# --- Hilfen --------------------------------------------------------------------------------------

## Sperrstunde; ist der Besuch vorbei, geht die Gruppe
func _after_action() -> void:
	await _travellers()
	await _tavern_event()
	if not visit.over and TavernBrawl.breaks_out(visit.crowd):
		_brawl(TavernBrawl.Cause.NONE, null)
	await _closing()


## Sperrstunde; ist der Besuch vorbei, geht die Gruppe
func _closing() -> void:
	var rules := _rules()
	if not visit.over and rules.closing_time(visit.tavern, World.clock.hour()):
		var messages: Array[String] = []
		rules.close(visit, GameState.active(), messages)
		await _show(messages)
	if visit.over:
		wants_leave = true


## Ereignis dieser Taverne nach jeder Aktion (Gavron in „Orkentod“, LW24; die Bedingungen prüft das Ereignis)
func _tavern_event() -> void:
	if visit.over or not TAVERN_EVENTS.has(visit.tavern.index):
		return
	var file: Variant = load(TAVERN_EVENTS[visit.tavern.index][0])
	if not file is EditorFile:
		return
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(file, TAVERN_EVENTS[visit.tavern.index][1], heroes[0] if not heroes.is_empty() else null)
	prepare_event(runner)
	runner.after = {"kind": "tavern_event"}
	await runner.run()
	apply_event(runner)


## Was ein Ereignis oder Wirtsgespräch in der Taverne über den Besuch weiß: Formelwert `tavern_bill` (die Zeche),
## Zähler `tmp_tavern_rounds_paid` (bezahlte Runden)
func prepare_event(runner: EventRunner) -> void:
	runner.extra_values["tavern_bill"] = visit.bill
	runner.set_counter("tmp_tavern_rounds_paid", visit.rounds_paid)


## Was es zurückmeldet: `tmp_tavern_paid` (Zeche bezahlt, die Gruppe geht), `tmp_tavern_banned` (Hausverbot, sie
## fliegt hinaus), `tmp_tavern_leave` (der Besuch ist vorbei – z. B. nach der Nacht bei Erolfone in Tjolmar)
func apply_event(runner: EventRunner) -> void:
	if runner.counter("tmp_tavern_paid") != 0:
		visit.bill = 0
		visit.over = true
	if runner.counter("tmp_tavern_banned") != 0:
		_rules().ban(visit.tavern)
		visit.bill = 0
		visit.over = true
	if runner.counter("tmp_tavern_leave") != 0:
		visit.over = true


## Reisende: einmal je volle Stunde seit der letzten Probe; am freien Tisch fragen sie nach einem Platz.
## Wer zustimmt, sitzt nun am besetzten Tisch; wer ablehnt, zählt einen Platzwechsel mehr.
func _travellers() -> void:
	if visit.over or World.clock.now() - _last_travellers_check < Clock.HOUR_SECONDS:
		return
	_last_travellers_check = World.clock.now()
	if not _rules().travellers_arrive(visit):
		return
	if await Ui.choose(_text(TEXT_TRAVELLERS), [_text(TEXT_TRAVELLERS_WELCOME), _text(TEXT_TRAVELLERS_REFUSE)]) == 0:
		visit.seat = TavernRules.Seat.OCCUPIED_TABLE
		await Ui.message(_text(TEXT_TRAVELLERS_THANKS))
	else:
		await Ui.message(_text(TEXT_TRAVELLERS_GRUMBLE))
		visit.seat_changes += 1


func _thrown_out() -> void:
	await Ui.message(_rules().text(visit, TEXT_THROWN_OUT + _class()))
	visit.over = true


## Je Held `amount` LE
func _beaten(amount: int) -> void:
	var messages: Array[String] = []
	for hero in GameState.active().members:
		GameState.rules.conditions.damage(hero, amount, messages)


## Klasse der Taverne für die Texte des Wirts: Qualität < 6 fein, < 16 mittel, sonst einfach
func _class() -> int:
	return 0 if visit.tavern.quality < 6 else (1 if visit.tavern.quality < 16 else 2)


func _marching() -> int:
	return GameState.active().members.filter(func(hero: Hero) -> bool: return hero.can_act()).size()


func _first_marching() -> Hero:
	for hero in GameState.active().members:
		if hero.can_act():
			return hero
	return GameState.active().members[0]


func _host(capital := false) -> String:
	var female := visit.tavern.owner_gender == BuildingData.OwnerGender.FEMALE
	return _text(TEXT_HOST + (2 if capital else 0) + (1 if female else 0))


func _show(messages: Array[String]) -> void:
	for text in messages:
		await Ui.message(text)


func _rules() -> TavernRules:
	return GameState.rules.tavern


func _text(index: int) -> String:
	return NltTexts.text(TEXTS, index)
