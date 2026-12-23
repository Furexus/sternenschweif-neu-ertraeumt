class_name TavernDSA2
extends TavernRules
## Tavernen nach DSA2 (`docs/regeln/GEBAEUDE.md` 4, Tavernenmenü):
## - Öffnungszeiten: Qualität 6–13 von 11 bis 3 Uhr, sonst von 16 bis 3 Uhr; um 3 Uhr
##   Sperrstunde, die Zeche wird fällig.
## - Gäste: W99 + Qualität gegen Schwellen je Tageszeit, 1–3 Gäste. Ab zwei Gästen gibt
##   es besetzte Tische und „Eine Runde ausgeben“.
## - Bier und Wein kommen auf die Zeche: (Marschfähige + 1) Heller mit Preisaufschlag,
##   Wein dreifach. Durst sinkt um 30 · (21 − Qualität), Hunger um 5 bzw. 4. Jede Runde eine
##   Zechen-Probe für jeden nüchternen verfügbaren Helden, erschwert um 5 · Runden − 20;
##   misslingt sie, ist er betrunken. Sind alle betrunken, setzt der Wirt die Gruppe vor die Tür.
## - Essen wird gleich bezahlt: (6 − Qualität/4) Silber je lebendem Held mit Aufschlag,
##   Hunger −20 · f, Durst −30 · f (f = 21 − Qualität, mindestens 1), eine Stunde, eine Runde weniger.
## - Eine Runde ausgeben: W20 + 20 · Gäste − 10 Silber.
## - Platz wechseln: ab zwei Gästen zählt jeder Wechsel; beim fünften halten die Gäste die
##   Gruppe für Spione der Orks.
## - Wer die Zeche nicht zahlen kann, ist Zechpreller: Hausverbot, Prügel, alles
##   Geld weg.
## - Die Tavernen 3–5 (Gashok) schenken keinen Alkohol aus, die Tavernen 9–18 (Lowangen, Belagerung)
##   nur verdünnten Wein; Taverne 3 bedient keine Zwerge.

const TEXTS := "TAVERN"
## A97 (T-05, Nutzerentscheidung 15.12.2026): eine Runde erschnorren – Betören +2 des gewählten Helden, einmal am Tag je
## Taverne (Zeitgeber bis Mitternacht). Gelungen: jeder Held trinkt ein Bier auf fremde Kosten (Durst, Zechen-Probe, nicht
## auf die Zeche), der Ärger im Gespräch mit dem Wirt ist vergessen, der Held hat einen Tag CH +1; misslungen CH −1 bis
## Mitternacht (abgeblitzt)
const CHARM_SKILL := "Betoeren"
const CHARM_DIFFICULTY := 2
const CHARM_SECONDS := 24 * 3600
const CHARM_TIMER_PREFIX := "tavern_charm_"
## Texte der gelungenen Probe (Nutzertexte 18.12.2026); {hero} = wer es versucht, {other} = ein anderer Held der Gruppe
const TEXT_CHARM_1 := "{hero} lehnt sich an die Theke, lächelt einem rundlichen Händler mit dem dicksten Geldbeutel zu und lobt seinen buschigen, prächtigen Bart. Dieser lässt sich leicht um den Finger wickeln. Der ruft: „Eine Runde für alle – auf meine Kosten!“"
const TEXT_CHARM_2 := "{hero} nutzt die etwas ruhigere Stimmung und spinnt mit weit aufgerissenen Augen großes Seemannsgarn über die Gefahren der Reise im Nordland. Eine reiche Schneiderin seufzt – man weiß nicht genau, ob sie genervt ist oder die Geschichte genießt. Sie schnippt dem Wirt eine Münze zu: „Gebt diesen grandiosen Helden zu trinken!“ Auch hier weiß man nicht, wie sarkastisch sie es meint."
const TEXT_CHARM_3 := "{hero} klimpert mit den Wimpern und macht dem Wirt schöne Augen, dann lächelt {hero} ihm vielsagend zu. Der Wirt läuft knallrot an und brummt: „Na gut, Euer Wein und der Eurer Gefährten geht aufs Haus, holde Maid.“"
const TEXT_CHARM_4 := "{hero} fordert einen bulligen Fuhrmann aus dem Kosch zum Armdrücken heraus. Obgleich der Fuhrmann Kraft hat, ist er eigentlich keine Konkurrenz für Euch. Trotzdem verliert Ihr absichtlich und schmeichelt ihm so lange, bis er stolz eine Runde ausgibt."
const TEXT_CHARM_5 := "{hero} gesellt sich zu einem alten Zwerg am Ecktisch, und Ihr redet eine Weile über die guten alten Zeiten. Dafür, dass Ihr Euch den kompletten Stammbaum seines Clans ohne Murren angehört habt, gewinnt Ihr den Zwerg für Euch. Anschließend besteht er darauf, eine Runde für Euch und Eure Gefährten zu bestellen."
const TEXT_CHARM_6 := "{hero} macht einem jungen Burschen, vermutlich einem Handwerker auf der Walz, schöne Augen. Der stottert, wird knallrot und zahlt aus lauter Verlegenheit die ganze Runde."
const TEXT_CHARM_7 := "{hero} verwickelt einen eitlen, aber naiven Junker in ein Gespräch über seine Heldentaten. Der lauscht Euren Schilderungen mit offenem Mund. „Wirklich? – Das gibt's ja nicht! – Die Zwölfe müssen Euch fürwahr gesegnet haben!“ Nach der dritten erfundenen Drachenjagd lässt er großzügig auffahren und bestellt eine Runde für alle."
const TEXT_CHARM_8 := "{hero} schwört einer Witwe, sie sehe aus wie die Rahja-Statue im Tempel. Sie kichert geschmeichelt und spendiert dem ganzen Tisch einen Krug."
const TEXT_CHARM_9 := "{hero} wettet mit einem Großbauern, ihn zum Lachen zu bringen. Weder der Witz vom Ork und den zehn Boron-Geweihten noch der über die Koboldfrau in Seidengewändern entlockt ihm eine Regung. Ihr fahrt die schwersten Geschütze auf, aber er lässt sich nicht in seiner stoischen Miene beirren. Es wird immer peinlicher, da er keine Reaktion zeigt, aber am Ende sagt er zu Euch, ohne das Gesicht zu verziehen: „Ja, das war sehr amüsant. Trinket wohl!“ Anschließend gibt er eine Runde aus."
const TEXT_CHARM_10 := "{hero} macht einem zufällig in diese Taverne geratenen niederen Adligen den Hof. Weder Liebesgedichte noch der Auszug aus einem Epos können sein Herz erweichen; gelangweilt stochert er in seinem Essen herum und verdreht die Augen. Doch als {other} anschließend zum Scherz sein Bier über dem Kopf von {hero} ausleert, ist der feine Herr hin und weg. Er bestellt sofort eine Runde für alle und bittet um eine Wiederholung – wovon Ihr ihn aber glücklicherweise abbringen könnt."
## Texte mit Geschlecht des Helden (m: nur männliche, f: nur weibliche, "": alle; divers zählt bei beiden) und ob ein
## zweiter Held nötig ist ({other})
const TEXT_CHARM_SUCCESS: Array[Dictionary] = [
	{"text": TEXT_CHARM_1, "sex": ""}, {"text": TEXT_CHARM_2, "sex": "m"}, {"text": TEXT_CHARM_3, "sex": "f"},
	{"text": TEXT_CHARM_4, "sex": ""}, {"text": TEXT_CHARM_5, "sex": ""}, {"text": TEXT_CHARM_6, "sex": "f"},
	{"text": TEXT_CHARM_7, "sex": ""}, {"text": TEXT_CHARM_8, "sex": "m"}, {"text": TEXT_CHARM_9, "sex": ""},
	{"text": TEXT_CHARM_10, "sex": "f", "other": true}]
const TEXT_CHARM_FAILED := "%s versucht es mit Charme, doch die Gäste drehen sich weg, und irgendwer kichert hämisch. Heute klappt es nicht – Ihr kommt Euch ziemlich töricht vor."
## Öffnungszeiten
const FINE := Vector2i(6, 13)
const CLOSES := 3
const OPENS_FINE := 11
const OPENS := 16
const TEXT_CLOSED_FINE := 11
const TEXT_CLOSED := 12
## Sondertavernen
const TEETOTAL := Vector2i(3, 5)
const SIEGE := Vector2i(9, 18)
const NO_DWARVES := 3
## TAVERN.LTX
const TEXT_BANNED := 13
const TEXT_CLOSING := 14
const TEXT_NO_DWARVES := 24
const TEXT_ROUND_PAID := 28
const TEXT_ROUND_FLEE := 33
const TEXT_ROUND_TALK := 34
const TEXT_ROUND_PAID_LATE := 35
const TEXT_MEAL_FINE := 37
const TEXT_MEAL_GOOD := 38
const TEXT_MEAL_BAD := 39
const TEXT_MEAL_CHEATER := 40
const TEXT_BEER := 51
const TEXT_BEER_GROUP := 149
const TEXT_SPIES := 55
const TEXT_WHISPERS := 56
const TEXT_LOOKS := 57
const TEXT_DRUNK_OUT := 58
const TEXT_WINE := 63
const TEXT_PAY_CLOSING := 64
const TEXT_PAY_DRUNK := 66
const TEXT_PAY_LEAVING := 68
const TEXT_LEAVING := 70
const TEXT_TOO_MUCH := 97
const TEXT_SIEGE_WINE := 126
const TEXT_HOST := 127        # der Wirt / die Wirtin
const TEXT_HOST_CAPITAL := 129
const TEXT_HOST_PRONOUN := 131
const TEXT_IN_THE_DIRT := 133
const TEXT_MILK := 138
const TEXT_TEA := 139
const TEXT_WATER := 140
const TEXT_MEAL_FINE_GASHOK := 141
const TEXT_MEAL_BAD_GASHOK := 142
## Platz gewechselt bzw. geblieben (+ Platz), Sitzplatz gewählt (+ Platz)
const TEXT_SEAT_SAME := 17
const TEXT_SEAT_NEW := 14
## Texte, die mit „Der Wirt“/„Die Wirtin“ beginnen
const CAPITAL_HOST: Array[int] = [TEXT_BANNED, TEXT_ROUND_PAID, TEXT_ROUND_PAID_LATE, TEXT_WINE, TEXT_LEAVING,
	TEXT_SIEGE_WINE, TEXT_TEA, TEXT_WATER]
## Zeitbedarf
const DRINK_SECONDS := 30 * 60
const MEAL_SECONDS := 3600
const ROUND_SECONDS := 3600
const SEAT_CHANGES_SPIES := 5
const SEAT_CHANGES_WHISPERS := 4
const SEAT_CHANGES_LOOKS := 3
const DRINKING_SKILL := "Zechen"


func is_teetotal(tavern: TavernData) -> bool:
	return tavern != null and tavern.index >= TEETOTAL.x and tavern.index <= TEETOTAL.y


func is_siege(tavern: TavernData) -> bool:
	return tavern != null and tavern.index >= SIEGE.x and tavern.index <= SIEGE.y


## Sitzt die Gruppe an einem freien Tisch, kommen mit W100 − 1 ≤ dem Reisendenanteil der Taverne
## (TAVERN.DAT +5, 0–50 %) Reisende und fragen, ob sie sich dazusetzen dürfen
func travellers_arrive(visit: TavernRules.Visit) -> bool:
	return visit.seat == TavernRules.Seat.FREE_TABLE and dice.about(I18n.t("Reisende setzen sich dazu"), visit.tavern.travellers_percent).between(0, 99) <= visit.tavern.travellers_percent


func closed_text(tavern: TavernData, hour: int) -> int:
	var fine := tavern != null and tavern.quality >= FINE.x and tavern.quality <= FINE.y
	if hour >= CLOSES and hour < (OPENS_FINE if fine else OPENS):
		return TEXT_CLOSED_FINE if fine else TEXT_CLOSED
	return -1


func closing_time(tavern: TavernData, hour: int) -> bool:
	return closed_text(tavern, hour) != -1


## Schwellen für W99 + Qualität: darunter 3 Gäste, unter der zweiten 2, sonst 1 (die Zeiten
## stehen im Original in Ticks seit Mitternacht)
func crowd(tavern: TavernData, seconds: int) -> int:
	var hour := seconds / 3600.0
	var fine := tavern.quality >= FINE.x and tavern.quality <= FINE.y
	var limits := Vector2i(11, 21)
	if fine:
		if hour < 12.0 or (hour > 2.0 and hour < 3.0):
			limits = Vector2i(11, 21)
		elif hour < 15.0 or hour > 23.0:
			limits = Vector2i(21, 101)
		else:
			limits = Vector2i(101, 111)
	elif hour > 17.0 and (hour < 2.0 or hour > 3.0):
		limits = Vector2i(21, 101) if hour < 19.0 else Vector2i(101, 111)
	var roll := dice.about(I18n.t("Gäste in der Taverne (Güte %+d)") % tavern.quality).roll(99) + tavern.quality
	if roll < limits.x:
		return 3
	return 2 if roll < limits.y else 1


func refusal_text(tavern: TavernData, party: Party) -> int:
	if tavern == null:
		return -1
	if GameState.world.banned_taverns.has(tavern.index):
		return TEXT_BANNED
	if tavern.index == NO_DWARVES and party.members.any(
			func(hero: Hero) -> bool: return hero.hero_class == Hero.HeroClass.DWARF):
		return TEXT_NO_DWARVES
	return -1


func ban(tavern: TavernData) -> void:
	GameState.world.banned_taverns[tavern.index] = true


# --- Trinken -------------------------------------------------------------------------------------

func serve(visit: Visit, party: Party, drink: Drink, messages: Array[String]) -> void:
	var thirst := (21 - visit.tavern.quality) * 30
	match drink:
		Drink.BEER:
			needs.feed_group(party.members, 5, thirst)
			messages.append(text(visit, TEXT_BEER if party.able_members().size() < 2 else TEXT_BEER_GROUP))
		Drink.WINE when is_siege(visit.tavern):
			needs.feed_group(party.members, 2, thirst)   # verdünnter Wein
			messages.append(text(visit, TEXT_SIEGE_WINE))
		Drink.WINE:
			needs.feed_group(party.members, 4, thirst)
			messages.append(text(visit, TEXT_WINE))
			visit.rounds += 1
		Drink.MILK:
			needs.feed_group(party.members, 0, thirst)
	World.clock.advance(DRINK_SECONDS)
	add_to_bill(visit, party, drink)
	if not is_teetotal(visit.tavern):
		drink_round(visit, party, messages)


## Das erste Bier gleich an der Tür: nur Zeche und Zechen
func serve_at_door(visit: Visit, party: Party, messages: Array[String]) -> void:
	messages.append(text(visit, TEXT_BEER if party.able_members().size() < 2 else TEXT_BEER_GROUP))
	add_to_bill(visit, party, Drink.BEER)
	drink_round(visit, party, messages)


## Zeche: (Marschfähige + 1) Heller mit Aufschlag, Wein · 3, Milch / 2
func add_to_bill(visit: Visit, party: Party, drink: Drink) -> void:
	var guests := party.able_members().size() + 1
	@warning_ignore("integer_division")
	var price := guests + guests * visit.tavern.price_percent / 100
	if drink == Drink.WINE:
		price *= 3
	elif drink == Drink.MILK:
		@warning_ignore("integer_division")
		price /= 2
	visit.bill += price


## Eine Runde mehr; jeder nüchterne verfügbare Held legt die Zechen-Probe ab
func drink_round(visit: Visit, party: Party, messages: Array[String]) -> void:
	visit.rounds += 1
	var sober := false
	for hero in party.members:
		if hero.is_available() and not hero.drunk:
			if not checks.succeeded(checks.skill(hero, DRINKING_SKILL, 5 * visit.rounds - 20)):
				messages.append(_fmt(_text(TEXT_TOO_MUCH), [hero.character_name]))
				conditions.get_drunk(hero)
		if not hero.drunk:
			sober = true
	if sober:
		return
	visit.over = true
	if visit.bill == 0:
		messages.append(text(visit, TEXT_DRUNK_OUT))
	else:
		pay_bill_with(visit, party, TEXT_PAY_DRUNK, messages)


# --- A97 (T-05): eine Runde erschnorren ---------------------------------------------------------------

func can_charm_round(visit: Visit) -> bool:
	return not Settings.rules.no_extra_probes and not is_teetotal(visit.tavern) and not is_siege(visit.tavern) \
		and not World.timers.is_running(_charm_timer(visit))


func charm_round(visit: Visit, party: Party, hero: Hero, host_dialog: StringName, messages: Array[String]) -> bool:
	World.timers.start_timer(_charm_timer(visit), Clock.ticks(Clock.DAY_SECONDS - World.clock.time_seconds))
	var message_list: Array[String] = []
	if not checks.succeeded(checks.skill(hero, CHARM_SKILL, CHARM_DIFFICULTY)):
		messages.append(I18n.t(TEXT_CHARM_FAILED) % hero.character_name)
		conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, "CH", -1, Clock.DAY_SECONDS - World.clock.time_seconds,
			message_list)
		return false
	messages.append(charm_text(party, hero))
	conditions.add_effect(hero, TimedEffect.Kind.ATTRIBUTE, "CH", 1, CHARM_SECONDS, message_list)
	GameState.world.dialog_anger.erase(host_dialog)
	needs.feed_group(party.members, 5, (21 - visit.tavern.quality) * 30)
	World.clock.advance(DRINK_SECONDS)
	drink_round(visit, party, messages)
	return true


## Ein zufälliger Text der gelungenen Probe, passend zum Geschlecht des Helden; {other} nur, wenn noch jemand dabei ist
func charm_text(party: Party, hero: Hero) -> String:
	var others := party.members.filter(func(member: Hero) -> bool: return member != hero and not member.dead)
	var fitting := TEXT_CHARM_SUCCESS.filter(func(entry: Dictionary) -> bool:
		return (entry.sex != "m" or hero.is_male()) and (entry.sex != "f" or hero.is_female()) \
			and (not entry.get("other", false) or not others.is_empty()))
	var entry: Dictionary = fitting[dice.about(Dice.UNLOGGED).roll(fitting.size()) - 1]
	var other: String = others[dice.about(Dice.UNLOGGED).roll(others.size()) - 1].character_name if not others.is_empty() else ""
	return I18n.t(entry.text).format({"hero": hero.character_name, "other": other})


func _charm_timer(visit: Visit) -> StringName:
	return StringName(CHARM_TIMER_PREFIX + str(visit.tavern.index))


# --- Essen ---------------------------------------------------------------------------------------

func meal_price(party: Party, tavern: TavernData) -> int:
	var living := party.members.filter(func(hero: Hero) -> bool: return not hero.dead).size()
	var silver := living * (6 - (tavern.quality >> 2))
	@warning_ignore("integer_division")
	return silver + silver * tavern.price_percent / 100


func eat(visit: Visit, party: Party, messages: Array[String]) -> void:
	var tavern := visit.tavern
	var factor := maxi(1, 21 - tavern.quality)
	var price := meal_price(party, tavern) * 10
	needs.feed_group(party.members, factor * 20, factor * 30)
	var gashok := is_teetotal(tavern)
	if tavern.quality < 5:
		messages.append(_text(TEXT_MEAL_FINE_GASHOK if gashok else TEXT_MEAL_FINE))
	elif tavern.quality < 15:
		messages.append(_text(TEXT_MEAL_GOOD))
	else:
		messages.append(_text(TEXT_MEAL_BAD_GASHOK if gashok else TEXT_MEAL_BAD))
	World.clock.advance(MEAL_SECONDS)
	if visit.rounds < 6:
		visit.rounds = maxi(0, visit.rounds - 1)
	if party.money_heller < price:
		messages.append(text(visit, TEXT_MEAL_CHEATER))
		_cheated(visit, party, Vector2i(1, 3))
		return
	trade.pay(party, price)


# --- Runde ---------------------------------------------------------------------------------------

func round_price(visit: Visit) -> int:
	return dice.about(I18n.t("Preis der Runde")).roll(20) + 20 * visit.crowd - 10


func pay_round(visit: Visit, party: Party, silver: int, messages: Array[String]) -> void:
	trade.pay(party, mini(party.money_heller, silver * 10))
	visit.rounds_paid += 1
	visit.seat_changes = maxi(0, visit.seat_changes - 1)
	messages.append(text(visit, TEXT_ROUND_PAID))
	if not is_teetotal(visit.tavern):
		drink_round(visit, party, messages)
	World.clock.advance(ROUND_SECONDS)


## Doch noch gezahlt, nachdem es still wurde (TAVERN 35)
func pay_round_late(visit: Visit, party: Party, silver: int, messages: Array[String]) -> void:
	messages.append(text(visit, TEXT_ROUND_PAID_LATE))
	trade.pay(party, mini(party.money_heller, silver * 10))
	# Wer sich erst drückt, zählt negativ (−1, danach je −2 weiter)
	visit.rounds_paid = visit.rounds_paid - 2 if visit.rounds_paid < 0 else -1
	if not is_teetotal(visit.tavern):
		drink_round(visit, party, messages)
	World.clock.advance(ROUND_SECONDS)


func refuse_round(visit: Visit, party: Party, flee: bool) -> void:
	if flee:
		conditions.damage_group(party.members, Vector2i(1, 1), [])
	else:
		conditions.damage_group(party.members, Vector2i(1, 4), [])
	ban(visit.tavern)
	visit.over = true


func refuse_text(flee: bool) -> String:
	return _text(TEXT_ROUND_FLEE if flee else TEXT_ROUND_TALK)


# --- Platz und Zeche -----------------------------------------------------------------------------

func change_seat(visit: Visit, seat: Seat, party: Party) -> int:
	var old := visit.seat
	visit.seat = seat
	if not (old == Seat.COUNTER and seat == Seat.COUNTER) and visit.crowd > 1:
		visit.seat_changes += 1
	match visit.seat_changes:
		SEAT_CHANGES_LOOKS:
			return TEXT_LOOKS
		SEAT_CHANGES_WHISPERS:
			return TEXT_WHISPERS
		SEAT_CHANGES_SPIES:
			ban(visit.tavern)
			conditions.damage_group(party.members, Vector2i(1, 1), [])
			visit.over = true
			return TEXT_SPIES
	return TEXT_SEAT_SAME + seat if seat == old else TEXT_SEAT_NEW + seat


func pay_bill(visit: Visit, party: Party, messages: Array[String]) -> bool:
	return pay_bill_with(visit, party, TEXT_PAY_LEAVING, messages)


## Zeche zahlen mit der Meldung `text_index` (gezahlt) bzw. der folgenden (Zechpreller)
func pay_bill_with(visit: Visit, party: Party, text_index: int, messages: Array[String]) -> bool:
	if visit.bill == 0:
		return true
	if party.money_heller < visit.bill:
		messages.append(_fmt(_text(text_index + 1), [_host(visit), _text(TEXT_IN_THE_DIRT)]))
		_cheated(visit, party, Vector2i(2, 4))
		return false
	messages.append(_fmt(_text(text_index), [_host(visit), trade.money_text(visit.bill)]))
	trade.pay(party, visit.bill)
	visit.bill = 0
	return true


## Sperrstunde: der Wirt schließt; offene Zeche wird bezahlt
func close(visit: Visit, party: Party, messages: Array[String]) -> void:
	visit.over = true
	if visit.bill == 0:
		messages.append(_fmt(_text(TEXT_CLOSING), [_host(visit), _pronoun(visit), _pronoun(visit)]))
	else:
		pay_bill_with(visit, party, TEXT_PAY_CLOSING, messages)


# --- Hilfen --------------------------------------------------------------------------------------

## Zechpreller: Hausverbot, Prügel, alles Geld weg
func _cheated(visit: Visit, party: Party, damage: Vector2i) -> void:
	ban(visit.tavern)
	trade.pay(party, party.money_heller)
	conditions.damage_group(party.members, damage, [])
	visit.over = true


## Ein Text mit dem Wirt bzw. der Wirtin, wo er Platzhalter hat
func text(visit: Visit, index: int) -> String:
	var female := visit.tavern.owner_gender == BuildingData.OwnerGender.FEMALE
	var host := _text(TEXT_HOST_CAPITAL + (1 if female else 0)) if index in CAPITAL_HOST else _host(visit)
	var second := host if index == TEXT_MEAL_CHEATER else _pronoun(visit)
	return _fmt(_text(index), [host, second, host])


func _host(visit: Visit) -> String:
	return _text(TEXT_HOST + (1 if visit.tavern.owner_gender == BuildingData.OwnerGender.FEMALE else 0))


func _pronoun(visit: Visit) -> String:
	return _text(TEXT_HOST_PRONOUN + (1 if visit.tavern.owner_gender == BuildingData.OwnerGender.FEMALE else 0))


## Setzt so viele Werte ein, wie der Text Platzhalter hat (%s, %d)
static func _fmt(template: String, values: Array) -> String:
	var count := template.count("%s") + template.count("%d")
	return template % values.slice(0, count) if count > 0 else template


func _text(index: int) -> String:
	return NltTexts.text(TEXTS, index)
