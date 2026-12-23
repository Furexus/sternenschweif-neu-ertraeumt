extends Node
## Prüfung der Proben (G2.1) mit festgelegten Würfeln (`Dice.forced`): Eigenschaftsprobe mit einem
## W20 (gute und schlechte Eigenschaften), drei W20, Talentprobe (Kampftalente, Schuss-/Wurfwaffen
## mit einem W20), Zauberprobe mit MR, bester/schlechtester Held, die Regelvarianten A4 und A9 und
## dass `RulesetDSA2` die ganze Schnittstelle `CheckRules` umsetzt. Zahlen nach proben.json.
## Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckProbes.tscn

var _errors := 0
var _rules: Ruleset
var _checks: CheckRules


func _ready() -> void:
	var saved_options := Settings.rules
	Settings.rules = RuleOptions.dsa2()
	_rules = RulesetDSA2.new()
	_checks = _rules.checks
	_check_interface()
	_check_attribute()
	_check_trio()
	_check_skill()
	_check_spell()
	_check_heroes()
	Settings.rules = saved_options
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_interface() -> void:
	print("Schnittstelle")
	_expect(GameState.rules is RulesetDSA2 and GameState.rules.checks is ChecksDSA2, "GameState.rules ist DSA2")
	var own := (ChecksDSA2 as Script).get_script_method_list().map(func(method: Dictionary) -> String: return method.name)
	var missing := (CheckRules as Script).get_script_method_list() \
			.map(func(method: Dictionary) -> String: return method.name) \
			.filter(func(member: String) -> bool: return not member.begins_with("_") and not member in own)
	_expect(missing.is_empty(), "ChecksDSA2 setzt jede Probe von CheckRules um%s" % (
			"" if missing.is_empty() else " (fehlt: %s)" % ", ".join(missing)))


func _check_attribute() -> void:
	print("Eigenschaftsprobe (1W20)")
	var hero := _hero({"MU": 12, "KL": 3}, {}, 0)
	hero.negative_attributes["JZ"] = 6
	_expect(_roll([5], func() -> int: return _checks.attribute(hero, "MU", 2)) == 6, "MU 12, Wurf 5, +2: 12 − 7 + 1 = 6")
	_expect(_roll([10], func() -> int: return _checks.attribute(hero, "MU", 2)) == 1, "Wurf = Wert − Zuschlag gelingt knapp (1)")
	_expect(_roll([20], func() -> int: return _checks.attribute(hero, "MU", -30)) == CheckRules.FAILED, "eine 20 misslingt immer")
	_expect(_roll([1], func() -> int: return _checks.attribute(hero, "KL", 5)) == -2, "A9 DSA2: eine 1 ist kein Erfolg (3 − 6 + 1)")
	Settings.rules.no_single_one_success = false
	_expect(_roll([1], func() -> int: return _checks.attribute(hero, "KL", 5)) == 1, "A9 Regelwerk: eine 1 gelingt immer")
	Settings.rules.no_single_one_success = true
	_expect(_roll([4], func() -> int: return _checks.attribute(hero, "JZ", -2)) == 5, "schlechte Eigenschaft JZ 6, Wurf 4, −2: 5")


func _check_trio() -> void:
	print("Drei W20 (Summe)")
	var hero := _hero({"MU": 12, "KL": 11, "CH": 10}, {}, 0)
	var trio := PackedStringArray(["MU", "KL", "CH"])
	_expect(_roll([10, 10, 10], func() -> int: return _checks.trio(hero, trio, 0)) == 4, "33 − 30 + 1 = 4")
	_expect(_roll([20, 1, 20], func() -> int: return _checks.trio(hero, trio, -40)) == CheckRules.FAILED, "zwei 20er misslingen immer")
	_expect(not _checks.succeeded(0) and _checks.succeeded(1) and _checks.succeeded(0, true),
			"gelungen ab 1; A10 DSA2: an den ≥-0-Stellen schon ab 0")
	Settings.rules.zero_result_success = false
	_expect(not _checks.succeeded(0, true), "A10 Korrektur: auch dort erst ab 1")
	Settings.rules.zero_result_success = true
	_expect(_roll([1, 1, 20], func() -> int: return _checks.trio(hero, trio, 20)) == -8, "A4 DSA2: zwei Einsen kein Erfolg (33 − 42 + 1)")
	Settings.rules.no_double_one_success = false
	_expect(_roll([1, 1, 20], func() -> int: return _checks.trio(hero, trio, 20)) == 1, "A4 Regelwerk: zwei Einsen gelingen")
	Settings.rules.no_double_one_success = true


func _check_skill() -> void:
	print("Talentprobe")
	var hero := _hero({"MU": 12, "KL": 12, "CH": 12, "GE": 13, "KK": 14, "IN": 11}, {"Feilschen": 5, "Schusswaffen": 4, "Schwerter": 7}, 0)
	var trio := Database.talent("Feilschen").trio
	var attribute_sum := 0
	for abbr in trio:
		attribute_sum += hero.attribute(abbr)
	_expect(_roll([10, 10, 10], func() -> int: return _checks.skill(hero, "Feilschen", 3)) == attribute_sum - 30 - (3 - 5) + 1,
			"Zuschlag = Erschwernis − TaW")
	_rules.dice.forced.assign([7])
	_expect(_checks.skill(hero, "Schwerter", 0) == 0 and _rules.dice.forced.size() == 1, "Kampftalent: keine Probe (0, kein Wurf)")
	_rules.dice.forced.clear()
	# (KL 12 + GE 13 + KK 14) / 4 = 9, + TaW 4 − 2 = 11
	_expect(_checks.single_target(hero.attribute, 4, 2) == 11, "Schusswaffen-Zielwert (KL + GE + KK) / 4 + TaW − Erschwernis")
	_expect(_roll([11], func() -> int: return _checks.skill(hero, "Schusswaffen", 2)) == 1, "Wurf 11 ≤ 11: 1")
	_expect(_roll([12], func() -> int: return _checks.skill(hero, "Schusswaffen", 2)) == 0, "Wurf 12 > 11: 0")
	_expect(_roll([1], func() -> int: return _checks.skill(hero, "Schusswaffen", 40)) == 99, "eine 1 trifft immer (99)")
	_expect(_roll([20], func() -> int: return _checks.skill(hero, "Schusswaffen", -40)) == -1, "eine 20 nie (−1)")


func _check_spell() -> void:
	print("Zauberprobe")
	var hero := _hero({"KL": 13, "IN": 12, "CH": 11}, {}, 0)
	var spell := Spell.new()
	spell.spell_name = "Probe"
	spell.trio = PackedStringArray(["KL", "IN", "CH"])
	hero.spells["Probe"] = 6
	_expect(_checks.spell_handicap(spell, 6, 9, 2) == -4, "ohne MR: 2 − 6")
	spell.uses_mr = true
	_expect(_checks.spell_handicap(spell, 6, 9, 2) == 5, "gegen MR 9: 2 − 6 + 9")
	_expect(_roll([12, 12, 12], func() -> int: return _checks.spell(hero, spell, 2, 9)) == 36 - 41 + 1, "Probe mit MR misslingt (−4)")


func _check_heroes() -> void:
	print("Bester und schlechtester Held")
	var trio := Database.talent("Pflanzenkunde").trio
	var values := {}
	for abbr in trio:
		values[abbr] = 10
	var first := _hero(values, {"Pflanzenkunde": 5}, 1)
	var tie := _hero(values, {"Pflanzenkunde": 5}, 2)
	var best := _hero(values, {"Pflanzenkunde": 9}, 3)
	var worst := _hero(values, {"Pflanzenkunde": 1}, 4)
	var out := _hero(values, {"Pflanzenkunde": 15}, 5)
	out.unconscious = true
	var heroes: Array[Hero] = [first, tie, best, worst, out]
	_expect(_checks.hero_for_skill(heroes, "Pflanzenkunde", true) == best, "bester: höchste Summe, Bewusstlose zählen nicht")
	_expect(_checks.hero_for_skill(heroes, "Pflanzenkunde", false) == worst, "schlechtester: niedrigste Summe")
	heroes = [first, tie]
	_expect(_checks.hero_for_skill(heroes, "Pflanzenkunde", true) == first, "Gleichstand: der erste")
	first.attributes["MU"] = 14
	first.attribute_mods["MU"] = -5
	tie.attributes["MU"] = 13
	_expect(_checks.hero_with_best_attribute(heroes, "MU") == first, "beste Eigenschaft ohne vorübergehende Änderung")
	var nobody: Array[Hero] = [out]
	_expect(_checks.hero_for_skill(nobody, "Pflanzenkunde", true) == null, "keiner verfügbar: null")


func _hero(attributes: Dictionary, skills: Dictionary, number: int) -> Hero:
	var hero := Hero.new()
	hero.character_name = "Held %d" % number
	for abbr: String in attributes:
		hero.attributes[abbr] = attributes[abbr]
	for skill_name: String in skills:
		hero.skills[skill_name] = skills[skill_name]
	return hero


## Probe mit festgelegten Würfeln; alle müssen verbraucht sein
func _roll(rolls: Array, check: Callable) -> int:
	_rules.dice.forced.assign(rolls)
	var result: int = check.call()
	if not _rules.dice.forced.is_empty():
		_expect(false, "Würfel übrig: %s" % [_rules.dice.forced])
		_rules.dice.forced.clear()
	return result


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
