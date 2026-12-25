class_name ChecksDSA2
extends CheckRules
## Proben nach DSA2 (`docs/charaktere/WUERFELMECHANIK.md`, `tools/daten/proben.json`), wie im
## Original:
##
## - `attribute`: ein W20 auf eine gute oder schlechte Eigenschaft
## - `trio`/`trio_result`: drei W20, Summenvariante
## - `skill`: Kampftalente (Engine-Index 0-6) werden nicht gewürfelt,
##   Schuss- und Wurfwaffen (7, 8) mit einem W20 (`single_target`/`single_result`)
## - `spell`: MR des Ziels bei Sprüchen gegen die Magieresistenz
## - `hero_for_skill`: bester bzw. schlechtester Held für ein Talent,
##   `hero_with_best_attribute`: Held mit der besten Eigenschaft
##
## Regelvarianten (`Settings.rules`): A4 zwei Einsen bei drei W20, A9 eine Eins bei einem W20, A10
## Ergebnis 0 als Erfolg an einzelnen Stellen.

## Engine-Index der Talente, die mit einem W20 gewürfelt werden (Schuss-, Wurfwaffen)
const SINGLE_ROLL_SKILLS := [7, 8]
## Ihr Zielwert: (KL + GE + KK) / 4 + TaW − Erschwernis
const SINGLE_ROLL_ATTRIBUTES := ["KL", "GE", "KK"]
const SINGLE_ROLL_DIVISOR := 4
## Rückgaben der Probe mit einem W20 bei einer 1 bzw. einer 20
const SINGLE_CRITICAL := 99
const SINGLE_FUMBLE := -1
## Rückgabe der Zauberprobe, solange keine Magie wirkt
const SPELL_BLOCKED := -1

## Würfe der letzten Probe auf drei Eigenschaften (für `report`)
var _last_rolls: Array[int] = []


## Zeitgeber „keine Magie“ läuft (gilt auch für Gegner)
func magic_blocked() -> bool:
	return World.timers.is_running(TimerSystem.NO_MAGIC)


## Gelungen ab 1; wo das Original ≥ 0 prüft (`at_zero`: Schloss knacken, Phiole lesen, Analüs, rund 35 Proben der
## Ereignisse), mit A10 schon ab 0. Die Proben
## liefern Überschuss + 1, dort gilt also ein um einen Punkt verfehlter Wurf als gelungen.
func succeeded(result: int, at_zero := false) -> bool:
	return result >= 0 if at_zero and Settings.rules.zero_result_success else result > 0


## W20: eine 20 misslingt immer (−99), sonst Wert − (Wurf + Zuschlag) + 1. Eine 1 ist in DSA2 kein
## Sonderfall; nach Regelwerk (A9 aus) gelingt sie immer.
func attribute(character: Character, abbr: String, handicap: int) -> int:
	var roll := dice.roll(20)
	var result := FAILED
	if roll != 20:
		result = _value(character, abbr) - (roll + handicap) + 1
		if roll == 1 and not Settings.rules.no_single_one_success:
			result = maxi(result, 1)
	report("%s: %s %d" % [character.character_name, NltTexts.attribute_name(abbr), _value(character, abbr)], [roll], result)
	return result


## Alle 20 Würfe durchgezählt (wie `attribute`, mit den Regelvarianten)
func attribute_chance(character: Character, abbr: String, handicap: int) -> float:
	var hits := 0
	for roll in range(1, 20):
		var result := _value(character, abbr) - (roll + handicap) + 1
		if result > 0 or roll == 1 and not Settings.rules.no_single_one_success:
			hits += 1
	return hits / 20.0


## Alle 8000 Wurfkombinationen durchgezählt (wie `skill`); Kampftalente gelten als sicher (sie werden nicht
## gewürfelt), Schuss- und Wurfwaffen über einen W20
func skill_chance(hero: Hero, skill_name: String, difficulty: int) -> float:
	var talent := Database.talent(skill_name)
	if talent == null:
		return 0.0
	if talent.engine_index in SINGLE_ROLL_SKILLS:
		var target := single_target(hero.attribute, hero.skill(skill_name), difficulty)
		return range(1, 21).filter(func(roll: int) -> bool: return single_result(target, roll) > 0).size() / 20.0
	if talent.trio.is_empty():
		return 1.0
	var attribute_sum := 0
	for abbr in talent.trio:
		attribute_sum += _value(hero, abbr)
	var hits := 0
	var rolls: Array[int] = [0, 0, 0]
	for a in range(1, 21):
		for b in range(1, 21):
			for c in range(1, 21):
				rolls[0] = a
				rolls[1] = b
				rolls[2] = c
				if trio_result(attribute_sum, rolls, difficulty - hero.skill(skill_name)) > 0:
					hits += 1
	return hits / 8000.0


func trio(character: Character, attributes: PackedStringArray, handicap: int) -> int:
	var rolls: Array[int] = [dice.roll(20), dice.roll(20), dice.roll(20)]
	_last_rolls = rolls
	var attribute_sum := 0
	for abbr in attributes:
		attribute_sum += _value(character, abbr)
	return trio_result(attribute_sum, rolls, handicap)


## Eigenschaftssumme − (Wurfsumme + Zuschlag) + 1; zwei 20er misslingen immer (−99). Zwei Einsen
## gelingen nur nach Regelwerk (A4 aus), dann mindestens mit 1.
func trio_result(attribute_sum: int, rolls: Array[int], handicap: int) -> int:
	if rolls.count(20) >= 2:
		return FAILED
	var result := attribute_sum - (rolls[0] + rolls[1] + rolls[2] + handicap) + 1
	if rolls.count(1) >= 2 and not Settings.rules.no_double_one_success:
		result = maxi(result, 1)
	return result


## Zuschlag = Erschwernis − TaW. Kampftalente: 0 (sie werden als AT/PA gewürfelt); Schuss- und
## Wurfwaffen: ein W20 (`single_result`).
func skill(hero: Hero, skill_name: String, difficulty: int) -> int:
	var talent := Database.talent(skill_name)
	if talent == null:
		push_error("ChecksDSA2: unbekanntes Talent '%s'" % skill_name)
		return FAILED
	var title := "%s: %s %d" % [hero.character_name, NltTexts.skill_name(talent.engine_index), hero.skill(skill_name)]
	if talent.engine_index in SINGLE_ROLL_SKILLS:
		var roll := dice.roll(20)
		var single := single_result(single_target(hero.attribute, hero.skill(skill_name), difficulty), roll)
		report(title, [roll], single)
		return single
	if talent.trio.is_empty():
		return 0
	var result := trio(hero, talent.trio, difficulty - hero.skill(skill_name))
	report(title, _last_rolls, result)
	return result


func single_target(attribute_of: Callable, skill_value: int, handicap: int) -> int:
	var attribute_sum := 0
	for abbr: String in SINGLE_ROLL_ATTRIBUTES:
		attribute_sum += attribute_of.call(abbr)
	@warning_ignore("integer_division")
	return attribute_sum / SINGLE_ROLL_DIVISOR + skill_value - handicap


## 20: misslungen (−1), 1: gelungen (99), sonst gelungen bei Wurf ≤ Zielwert (Zielwert − Wurf + 1),
## misslungen 0
func single_result(target: int, roll: int) -> int:
	if roll == 20:
		return SINGLE_FUMBLE
	if roll == 1:
		return SINGLE_CRITICAL
	return target - roll + 1 if roll <= target else 0


func spell_handicap(spell_data: Spell, spell_value: int, target_mr: int, modifier: int) -> int:
	return modifier - spell_value + (target_mr if spell_data.uses_mr else 0)


## Drei W20 auf das Trio des Spruchs. Läuft der Zeitgeber „keine Magie“ (Rondra-Wunder),
## misslingt jede Zauberprobe ohne Wurf (−1).
func spell(caster: Hero, spell_data: Spell, modifier := 0, target_mr := 0) -> int:
	if magic_blocked():
		return SPELL_BLOCKED
	var result := trio(caster, spell_data.trio,
			spell_handicap(spell_data, caster.spell_value(spell_data.spell_name), target_mr, modifier))
	report("%s: %s %d" % [caster.character_name, NltTexts.spell_name(spell_data.number), caster.spell_value(spell_data.spell_name)],
		_last_rolls, result)
	return result


## Eigenschaftssumme des Trios + TaW; bei Gleichstand der erste in der Gruppe. Keiner verfügbar:
## der erste handlungsfähige.
func hero_for_skill(heroes: Array[Hero], skill_name: String, best: bool) -> Hero:
	var talent := Database.talent(skill_name)
	return _pick(heroes, func(hero: Hero) -> int:
		var total := hero.skill(skill_name)
		for abbr in (talent.trio if talent != null else PackedStringArray()):
			total += hero.attribute(abbr)
		return total if best else -total)


## Wie im Original nur der Wert ohne vorübergehende Änderungen; auch für die negativen Eigenschaften
## (z. B. GG beim Geldscheißer)
func hero_with_best_attribute(heroes: Array[Hero], abbr: String) -> Hero:
	if abbr in Hero.NEGATIVE_ATTRIBUTES:
		return _pick(heroes, func(hero: Hero) -> int: return hero.negative_attributes.get(abbr, 0))
	return _pick(heroes, func(hero: Hero) -> int: return hero.base_attribute(abbr))


## Verfügbarer Held mit dem höchsten `score` (der erste bei Gleichstand)
func _pick(heroes: Array[Hero], score: Callable) -> Hero:
	var chosen: Hero = null
	var best := 0
	for hero in heroes:
		if hero == null or not hero.is_available():
			continue
		var value: int = score.call(hero)
		if chosen == null or value > best:
			chosen = hero
			best = value
	if chosen == null:
		for hero in heroes:
			if hero != null and hero.can_act():
				return hero
	return chosen


func _value(character: Character, abbr: String) -> int:
	if abbr in Hero.NEGATIVE_ATTRIBUTES:
		return (character as Hero).negative_attribute(abbr)
	return character.attribute(abbr)
