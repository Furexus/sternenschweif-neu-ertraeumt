class_name NeedsDSA2
extends NeedsRules
## Hunger und Durst nach DSA2: die Stundenverarbeitung des Originals
## (`docs/regeln/RAST_UND_ZEIT.md` §2). Je Stunde und Held:
## - Hunger +2, Durst +4 (gesättigt +1/+2), geteilt durch die Rastbremse, höchstens 100.
## - Über 90 isst bzw. trinkt der Held selbst aus dem Gepäck, sonst ein anderer Held der Gruppe
##   für ihn (`ItemRules.consume`, ohne die Meldungen des Essens).
## - Bei 100 verliert er je 1 LE für Hunger und für Durst: unter 5 LE bewusstlos, nie tot, statt
##   zu sterben sinkt das LE-Maximum.
## - Travia-Amulett am Helden, magischer Brotbeutel bzw. Wasserschlauch in der Gruppe oder (nur
##   Durst) eine Stadt halten den Wert auf 0; in der Herberge ruht beides.
## Meldungen: POISON.LTX 36–46.

const HUNGER_PER_HOUR := 2
const THIRST_PER_HOUR := 4
## Ab hier isst bzw. trinkt der Held aus dem Gepäck
const EAT_ABOVE := 90
const FULL := 100
const TRAVIA_AMULET := 175
## Getränke in dieser Reihenfolge: Bier, Wasserschlauch (nicht leer), Schnapsflasche,
## Weinflasche, Wein; danach jedes andere Getränk außer dem Wasserschlauch
const DRINK_ORDER: Array[int] = [23, ConsumeDSA2.WATERSKIN, 92, 91, ConsumeDSA2.WINE]

## Anlass der Meldung, Nummern wie im Original; der Durst geht dem Hunger vor
enum Report { NONE, THIRST_DAMAGE, HUNGER_DAMAGE, DRANK, ATE, LAST_DRINK, LAST_FOOD, FOOD_FROM_OTHER,
	DRINK_FROM_OTHER }
## POISON.LTX je Anlass
const REPORT_TEXTS := {Report.THIRST_DAMAGE: 36, Report.HUNGER_DAMAGE: 37, Report.DRANK: 38,
	Report.ATE: 39, Report.LAST_DRINK: 40, Report.LAST_FOOD: 41, Report.FOOD_FROM_OTHER: 45,
	Report.DRINK_FROM_OTHER: 46}
## POISON 42 „%s ist ohnmächtig geworden.“
const TEXT_UNCONSCIOUS := 42


func hour(hero: Hero, companions: Array[Hero], situation: Situation,
		messages: Array[String]) -> void:
	if hero.dead or hero.petrified:
		return
	var was_unconscious := hero.unconscious
	var loss_before := hero.life_loss
	var report := Report.NONE
	var feeder: Hero = null
	if not situation.in_inn:
		var protected := hero.has_effect_of(TRAVIA_AMULET)
		if protected or _group_has(companions, ConsumeDSA2.MAGIC_BREAD_BAG):
			hero.hunger = 0
		else:
			var result := _need(hero, companions, situation, true)
			report = result[0]
			feeder = result[1]
		if protected or situation.in_town or _group_has(companions, ConsumeDSA2.MAGIC_WATERSKIN):
			hero.thirst = 0
		else:
			var result := _need(hero, companions, situation, false)
			if result[0] != Report.NONE:
				report = result[0]
				feeder = result[1]
	if report != Report.NONE and not (situation.in_building and situation.slowdown > 0) \
			and (not situation.travelling or hero.needs_report != report):
		messages.append(_report_text(hero, report, feeder))
		hero.needs_report = report
	if hero.unconscious and not was_unconscious:
		messages.append(NltTexts.text("POISON", TEXT_UNCONSCIOUS) % hero.character_name)
	# Hinweis (Forum B-52, Nutzerentscheidung 12.12.2026): das Original sagt nie, dass das LE-Maximum beim Hungern
	# dauerhaft sinkt und nur ein Heiler es zurückgibt – beim ersten Verlust eine Meldung und ein Tagebucheintrag
	if loss_before == 0 and hero.life_loss > 0:
		messages.append(starving_text(hero))
		GameState.world.add_diary(I18n.t("%s ist von Hunger und Durst so ausgezehrt, dass die Lebenskraft dauerhaft schwindet. Nur ein Heiler kann sie zurückgeben.") % hero.character_name)


## Meldung beim ersten dauerhaften LE-Verlust durch Hunger oder Durst
static func starving_text(hero: Hero) -> String:
	return I18n.t("%s hungert sich zu Tode: Die Lebenskraft schwindet dauerhaft (LE-Maximum sinkt). Nur ein Heiler kann sie zurückgeben.") % hero.character_name


## Hunger (`hunger`) bzw. Durst: über 90 essen/trinken, dann wachsen, bei 100 hungern. Liefert
## [Report, wer das Essen hergab].
func _need(hero: Hero, companions: Array[Hero], situation: Situation, hunger: bool) -> Array:
	var report := Report.NONE
	var feeder: Hero = null
	if _value(hero, hunger) > EAT_ABOVE:
		var found := _find_source(hero, companions, hunger)
		if not found.is_empty():
			feeder = found[0]
			GameState.rules.items.consume(hero, found[1], feeder)
			if feeder != hero:
				report = Report.FOOD_FROM_OTHER if hunger else Report.DRINK_FROM_OTHER
			elif _slot_with(hero, hunger).is_empty():
				report = Report.LAST_FOOD if hunger else Report.LAST_DRINK
			elif _value(hero, hunger) < FULL:
				report = Report.ATE if hunger else Report.DRANK
	if _value(hero, hunger) < FULL:
		@warning_ignore("integer_division")
		var gain := ((HUNGER_PER_HOUR if hunger else THIRST_PER_HOUR) / (2 if hero.satiation > 0 else 1)) \
				/ (situation.slowdown * 2 + 1)
		gain = Difficulty.scaled_random(gain, GameState.difficulty.needs_percent, GameState.rules.dice)
		_set_value(hero, hunger, clampi(_value(hero, hunger) + gain, 0, FULL))
	elif hero.satiation <= 0:
		if situation.slowdown == 0:
			starve(hero)
		report = Report.HUNGER_DAMAGE if hunger else Report.THIRST_DAMAGE
	return [report, feeder]


## Hungern bzw. Verdursten: 1 LE; unter 5 LE bewusstlos. Bei 0 LE stirbt der Held nicht,
## er behält 1 LE, und das LE-Maximum sinkt um 1 (dauerhafter Verlust, `Character.life_loss`).
func starve(hero: Hero) -> void:
	if hero.dead:
		return
	hero.life -= 1
	# Schrei des Helden (Klang 0xA9 Mann, 0xA6 Frau, wie bei kleinem Schaden), nicht im Kampf
	if not InputManager.is_open(InputManager.Context.FIGHT):
		Audio.play_fx(Fx.HURT_FEMALE if hero.uses_female_forms() else Fx.HURT_MALE, true)
	if hero.life < ConditionsDSA2.CONSCIOUS_LIFE:
		hero.unconscious = true
	if hero.life < 1:
		hero.life = 1
		if hero.max_life - hero.life_loss > 1:
			hero.life_loss += 1


## Hunger und Durst um höchstens 100 senken, Tote ausgenommen
func feed_group(heroes: Array[Hero], hunger: int, thirst: int) -> void:
	for hero in heroes:
		if hero != null and not hero.dead:
			hero.hunger = maxi(0, hero.hunger - mini(hunger, FULL))
			hero.thirst = maxi(0, hero.thirst - mini(thirst, FULL))


## Wer gibt das Essen bzw. Trinken her: erst der Held selbst (bewusstlos nicht),
## dann die anderen der Gruppe in ihrer Reihenfolge. Liefert [Held, Platz] oder [].
func _find_source(hero: Hero, companions: Array[Hero], hunger: bool) -> Array:
	if not hero.unconscious:
		var slot := _slot_with(hero, hunger)
		if not slot.is_empty():
			return [hero, slot]
	for other in companions:
		if other != null and other != hero:
			var slot := _slot_with(other, hunger)
			if not slot.is_empty():
				return [other, slot]
	return []


## Erster Platz mit Nahrung bzw. einem Getränk, in der Reihenfolge der Plätze
## im Original (Körper 0–14, dann Rucksack)
func _slot_with(hero: Hero, hunger: bool) -> String:
	var slots := Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS
	if hunger:
		for slot_name in slots:
			var food := hero.item_at(slot_name) as Food
			if food != null and food.satiates == Food.Satiation.HUNGER:
				return slot_name
		return ""
	for item_index in DRINK_ORDER:
		for slot_name in slots:
			var drink := hero.item_at(slot_name) as Food
			if drink != null and drink.item_index == item_index \
					and not (item_index == ConsumeDSA2.WATERSKIN and drink.fill == Food.Fill.EMPTY):
				return slot_name
	for slot_name in slots:
		var drink := hero.item_at(slot_name) as Food
		if drink != null and drink.satiates == Food.Satiation.THIRST \
				and drink.item_index != ConsumeDSA2.WATERSKIN:
			return slot_name
	return ""


## Hat ein Held der Gruppe den Gegenstand?
func _group_has(companions: Array[Hero], item_index: int) -> bool:
	return companions.any(func(other: Hero) -> bool: return other != null and other.has_item(item_index))


func _value(hero: Hero, hunger: bool) -> int:
	return hero.hunger if hunger else hero.thirst


func _set_value(hero: Hero, hunger: bool, value: int) -> void:
	if hunger:
		hero.hunger = value
	else:
		hero.thirst = value


## Meldung: Name; „letzte Ration“ mit „seine/ihre“; von einem anderen zusätzlich dessen Name
func _report_text(hero: Hero, report: Report, feeder: Hero) -> String:
	var text := NltTexts.text("POISON", REPORT_TEXTS[report])
	match report:
		Report.LAST_FOOD, Report.LAST_DRINK:
			return text % [hero.character_name, hero.possessive_pronoun()]
		Report.FOOD_FROM_OTHER, Report.DRINK_FROM_OTHER:
			return text % [hero.character_name, hero.possessive_pronoun(), feeder.character_name]
	return text % hero.character_name
