extends Node
## Prüfung des Stufenaufstiegs (G2.2, `GameState.rules.advancement`): AP-Grenzen, MR-Formel gegen die
## Originalhelden, Eigenschaften, LE/AE, Steigerungsversuche mit festgelegten Würfeln, Grenzen je
## Stufe (Talente, Zauber der Magierschule), Regelvariante A11 und ganze Computer-Aufstiege für
## jede Klasse. Zahlen nach CHARAKTERERSCHAFFUNG.md Abschnitt 2. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckAdvancement.tscn

const HEROES_DIR := "res://assets/nlt/characters/pre-made/heroes/"
const START_HEROES := ["YAZINDA", "DURIN", "ARVA_VON_HARBEN", "TJALF", "MELINA", "CALDRIN"]

var _errors := 0
var _rules: AdvancementDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES_DIR + "CALDRIN.tres"):
		print("Keine Helden exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var saved_options := Settings.rules
	Settings.rules = RuleOptions.dsa2()
	_rules = GameState.rules.advancement
	_dice = GameState.rules.dice
	_dice.set_seed(11)
	_check_ap()
	_check_magic_resistance()
	_check_attributes()
	_check_life_astral()
	_check_increases()
	_check_spell_limits()
	_check_counter_bug()
	_check_partial()
	_check_automatic()
	_check_open_steps()
	_check_two_levels()
	Settings.rules = saved_options
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_ap() -> void:
	print("AP-Grenzen")
	_expect([2, 3, 4, 5, 21].map(_rules.ap_threshold) == [100, 300, 600, 1000, 21000], "50 · n · (n − 1)")
	var hero := _hero("TJALF")
	hero.adventure_points = 299
	hero.level = 2
	_expect(not _rules.level_due(hero), "299 AP: keine Stufe 3")
	hero.adventure_points = 300
	_expect(_rules.level_due(hero), "300 AP: Stufe 3")
	hero.level = 21
	hero.adventure_points = 99999
	_expect(not _rules.level_due(hero), "höchstens Stufe 21")


func _check_magic_resistance() -> void:
	print("MR (KL + MU + Stufe) / 3 − 2 · AG + Klasse")
	var wrong: Array[String] = []
	for file in START_HEROES:
		var hero := _hero(file)
		var stored := hero.magic_resistance
		_rules.update_magic_resistance(hero)
		if hero.magic_resistance != stored:
			wrong.append("%s %d → %d" % [file, stored, hero.magic_resistance])
	_expect(wrong.is_empty(), "MR der sechs START.GAM-Helden nachgerechnet%s" % (
			"" if wrong.is_empty() else " (abweichend: %s)" % ", ".join(wrong)))
	var caldrin := _hero("CALDRIN")
	caldrin.magic_resistance_bonus = 2
	_rules.update_magic_resistance(caldrin)
	_expect(caldrin.total_magic_resistance() == caldrin.magic_resistance + 2, "Bonus aus Gegenständen bleibt erhalten")


func _check_attributes() -> void:
	print("Eigenschaften")
	var hero := _hero("TJALF")
	hero.attributes["KK"] = 20
	_expect(not "KK" in _rules.raisable_attributes(hero), "Grundwert 20 steigt nicht mehr")
	hero.attributes["IN"] = 14
	hero.attributes["GE"] = 15
	hero.attributes["KK"] = 18
	hero.update_parry_base()
	var parry := hero.parry(Hero.WeaponType.SWORDS)
	_rules.raise_attribute(hero, "GE")
	_expect(hero.base_attribute("GE") == 16 and hero.parry(Hero.WeaponType.SWORDS) == parry + 1,
			"GE +1: (IN + GE + KK) 47 → 48 hebt den PA-Grundwert (Rest ab 3 aufgerundet), Parade +1")
	hero.negative_attributes["JZ"] = 6
	_dice.forced.assign([7, 9, 6])
	_expect(_rules.lower_negative(hero, "JZ") and hero.negative_attributes["JZ"] == 5, "JZ 6: ein Wurf ≤ 6 → 5")
	_dice.forced.assign([6, 7, 20])
	_expect(not _rules.lower_negative(hero, "JZ") and hero.negative_attributes["JZ"] == 5, "JZ 5: Würfe 6, 7, 20 → bleibt")
	hero.negative_attributes["AG"] = 2
	_expect(not "AG" in _rules.lowerable_negatives(hero), "schlechte Eigenschaft 2 sinkt nicht mehr")
	var mage := _hero("CALDRIN")
	_dice.forced.assign([80, 74])
	_expect(_rules.choose_attribute(mage) == "CH", "Vorzugsliste Magier: KL bei 80 nicht, CH bei 74 genommen")


func _check_life_astral() -> void:
	print("LE und AE")
	var warrior := _hero("ARVA_VON_HARBEN")
	var life := warrior.max_life
	_expect(_rules.gain_life_astral(warrior, 5) == Vector2i(5, 0) and warrior.max_life == life + 5, "ohne Zauber: LE + Wurf")
	var mage := _hero("CALDRIN")
	var astral := mage.max_astral
	life = mage.max_life
	_expect(_rules.gain_life_astral(mage, 5) == Vector2i(3, 4) and mage.max_astral == astral + 4 and mage.max_life == life + 3,
			"zauberkundig, Computer: 5 + 2 = 7 → LE 3, AE 4")
	_expect(_rules.gain_life_astral(mage, 5, 1) == Vector2i(1, 6), "selbst verteilt: LE 1, AE 6")
	GameState.game_mode = GameState.GameMode.ADVANCED
	var session := _rules.begin(mage, false)
	mage.spell_increases = 0
	_dice.forced.assign([8])
	_expect(_rules.can_trade_for_astral(session) and _rules.trade_for_astral(mage) == 8 and mage.spell_increases == -10,
			"Magier, Profi-Modus: 10 Zauberversuche gegen AE + 3–8 (vor den neuen Versuchen der Stufe)")
	_expect(not _rules.can_trade_for_astral(_rules.begin(mage, true)), "nicht im Computermodus")


func _check_increases() -> void:
	print("Steigerungsversuche")
	var hero := _hero("TJALF")
	var session := _rules.begin(hero, false)
	hero.skill_increases = 10
	hero.skills["Sinnesschaerfe"] = 5
	_dice.forced.assign([6])
	_expect(_rules.increase_skill(session, "Sinnesschaerfe") == AdvancementRules.Result.INCREASED and hero.skills["Sinnesschaerfe"] == 6
			and hero.skill_increases == 9, "TaW 5 < Wurf 6 (2–12): +1, ein Versuch weniger")
	_expect(_rules.increase_skill(session, "Sinnesschaerfe") == AdvancementRules.Result.LIMIT_REACHED and hero.skill_increases == 9,
			"Sinnesschärfe steigt höchstens einmal je Stufe, gesperrt kostet nichts")
	hero.skills["Zechen"] = 12
	_dice.forced.assign([12, 3, 11])
	var results := [_rules.increase_skill(session, "Zechen"), _rules.increase_skill(session, "Zechen"),
			_rules.increase_skill(session, "Zechen"), _rules.increase_skill(session, "Zechen")]
	_expect(results == [AdvancementRules.Result.FAILED, AdvancementRules.Result.FAILED, AdvancementRules.Result.FAILED,
			AdvancementRules.Result.TOO_MANY_FAILURES] and hero.skills["Zechen"] == 12,
			"TaW 12 (Wurf 3–18): 12, 3, 11 sind nicht größer → drei Fehlversuche, dann gesperrt")
	var sword := hero.attack(Hero.WeaponType.SWORDS)
	hero.skills["Schwerter"] = 4
	_dice.forced.assign([9])
	_rules.increase_skill(session, "Schwerter")
	_expect(hero.attack(Hero.WeaponType.SWORDS) == sword + 1, "Kampftalent +1 geht auf die Attacke")
	hero.skill_increases = 0
	_expect(_rules.increase_skill(session, "Schleichen") == AdvancementRules.Result.NO_INCREASES, "ohne Versuche keine Steigerung")


func _check_spell_limits() -> void:
	print("Zauber: Grenzen je Stufe")
	var mage := _hero("CALDRIN")
	var school := Database.magic_school(mage.magic_school)
	_expect(school.school_name == "Kampf", "Caldrin: Kampfschule")
	var school_spell := Database.spell_by_number(school.school_spells[0])
	var in_range := Database.spell_by_number(55)
	var foreign: Spell = null
	for spell in Database.spells():
		var outside := spell.number < school.spell_range.x or spell.number > school.spell_range.y
		if foreign == null and spell.origin != Hero.HeroClass.MAGE and not spell.number in school.school_spells and outside:
			foreign = spell
	_expect(_rules.spell_limit(mage, school_spell) == 3 and _rules.spell_limit(mage, in_range) == 2
			and _rules.spell_limit(mage, foreign) == 1, "Schulzauber 3, Schulgebiet 2, fremder Spruch 1")
	var elf := _hero("MELINA")
	var elven: Spell = Database.spells().filter(func(spell: Spell) -> bool:
		return spell.origin == Hero.HeroClass.FIRN_ELF)[0]
	_expect(_rules.spell_limit(elf, elven) == 2, "Elfen: jeder Elfenspruch 2")


func _check_counter_bug() -> void:
	print("A11: Zählerfehler der Talent-Computerverteilung")
	var hero := _hero("TJALF")
	hero.skills["Sinnesschaerfe"] = 5
	hero.skill_increases = 10
	var session := _rules.begin(hero, true)
	_dice.forced.assign([12, 12])
	_rules._auto_skill(session, "Sinnesschaerfe")
	_rules._auto_skill(session, "Sinnesschaerfe")
	_expect(hero.skills["Sinnesschaerfe"] == 7, "DSA2: Sinnesschärfe (höchstens 1 je Stufe) steigt zweimal")
	Settings.rules.auto_increase_counter_bug = false
	hero.skills["Sinnesschaerfe"] = 5
	session = _rules.begin(hero, true)
	_dice.forced.assign([12, 12])
	_rules._auto_skill(session, "Sinnesschaerfe")
	_rules._auto_skill(session, "Sinnesschaerfe")
	_dice.forced.clear()
	_expect(hero.skills["Sinnesschaerfe"] == 6, "Korrektur: nur einmal")
	Settings.rules.auto_increase_counter_bug = true
	_check_weapon_point(hero)


## A43 (Forum B-50): Ein Kampftalentpunkt geht im Original immer auf die AT; modern wechselt die Computerverteilung ab
## (gerader Wert → PA)
func _check_weapon_point(hero: Hero) -> void:
	print("A43: Kampftalent beim Aufstieg")
	for always_attack: bool in [true, false]:
		Settings.rules.level_up_always_attack = always_attack
		hero.skills["Schwerter"] = 5
		hero.attack_values["Schwerter"] = 10
		hero.parry_values["Schwerter"] = 10
		hero.skill_increases = 10
		var gains := Vector2i.ZERO
		for i in 2:
			var session := _rules.begin(hero, true)
			_dice.forced.assign([12])
			var attack: int = hero.attack_values["Schwerter"]
			var parry: int = hero.parry_values["Schwerter"]
			_rules._auto_skill(session, "Schwerter")
			gains += Vector2i(hero.attack_values["Schwerter"] - attack, hero.parry_values["Schwerter"] - parry)
		_dice.forced.clear()
		var expected := Vector2i(2, 0) if always_attack else Vector2i(1, 1)
		_expect(hero.skills["Schwerter"] == 7 and gains == expected,
			"%s: zwei Steigerungen → AT +%d, PA +%d" % ["DSA2" if always_attack else "Modern", gains.x, gains.y])
	Settings.rules.level_up_always_attack = true


## Nutzerwunsch 25.12.2026: der Computer verteilt nur das Gewählte; selbst Verteiltes zählt als verbraucht. Umlegbar sind nur Punkte aus
## dem laufenden Aufstieg, nach dessen Ende keine mehr
func _check_partial() -> void:
	print("Computer verteilt nur das Gewählte")
	GameState.game_mode = GameState.GameMode.ADVANCED
	Settings.rules.level_up_always_attack = false
	var hero := _hero("TJALF")
	hero.adventure_points = _rules.ap_threshold(hero.level + 1)
	_rules.advance(hero)
	var attempts := hero.skill_increases
	_rules.complete_automatically(hero, true, false, false)
	_expect(hero.open_attribute_raises == 0 and hero.open_life_astral == 0 and hero.skill_increases == attempts and attempts > 0,
		"nur Eigenschaften, %d Versuche bleiben" % attempts)
	var weapon := Hero.WeaponType.AXES
	var type_name := Hero.WEAPON_TYPE_NAMES[weapon]
	var sum: int = hero.attack_values[type_name] + hero.parry_values[type_name]
	hero.attack_values[type_name] += 2
	GameState.rules.creation.open_weapon_point(hero, weapon)
	GameState.rules.creation.open_weapon_point(hero, weapon)
	_expect(hero.open_weapon_points.get(type_name, 0) == 2 and not _rules.can_take_weapon_point(hero, weapon, true), "zwei Punkte übrig, nichts Altes umlegbar")
	_rules.place_weapon_point(hero, weapon, true)
	_rules.place_weapon_point(hero, weapon, false)
	_rules.take_weapon_point(hero, weapon, true)
	_rules.place_weapon_point(hero, weapon, false)
	_expect(hero.movable_weapon_points.get(type_name) == Vector2i(0, 2) and not _rules.take_weapon_point(hero, weapon, true)
		and hero.attack_values[type_name] + hero.parry_values[type_name] == sum + 2, "beide Punkte auf die Parade umgelegt")
	_rules.complete_automatically(hero, false, true, false)
	_expect(hero.skill_increases == 0 and hero.open_weapon_total() == 0, "danach die Talente")
	var consistent := true
	for name: String in Hero.WEAPON_TYPE_NAMES:
		var placed: Vector2i = hero.movable_weapon_points.get(name, Vector2i.ZERO)
		consistent = consistent and placed.x >= 0 and placed.y >= 0
	_expect(consistent, "umlegbare Punkte nie negativ: %s" % hero.movable_weapon_points)
	_rules.settle_weapon_points(hero)
	_expect(hero.movable_weapon_points.is_empty(), "nach dem Ende nichts mehr umlegbar")
	Settings.rules.level_up_always_attack = true


func _check_automatic() -> void:
	print("Computer-Aufstieg je Klasse")
	GameState.game_mode = GameState.GameMode.ADVANCED
	var problems: Array[String] = []
	for file in DirAccess.get_files_at(HEROES_DIR):
		if not file.ends_with(".tres"):
			continue
		var hero := _hero(file.get_basename())
		var level := hero.level
		var life := hero.max_life
		_rules.advance_automatically(hero)
		var data := Database.hero_class(hero.hero_class)
		if hero.level != level + 1 or hero.max_life <= life:
			problems.append("%s: Stufe/LE" % file)
		if hero.skill_increases != 0 or (hero.is_spellcaster() and hero.spell_increases != 0):
			problems.append("%s: Versuche übrig (%d/%d)" % [file, hero.skill_increases, hero.spell_increases])
		if Character.ATTRIBUTES.any(func(abbr: String) -> bool: return hero.base_attribute(abbr) > 20):
			problems.append("%s: Eigenschaft über 20" % file)
		if data.auto_skills.is_empty():
			problems.append("%s: keine BSKILLS-Liste" % file)
	_expect(problems.is_empty(), "alle zwölf Helden steigen auf, alle Versuche verteilt%s" % (
			"" if problems.is_empty() else " (%s)" % ", ".join(problems)))
	# Kein Hänger, wenn kein Talent mehr steigen kann (im Original eine Endlosschleife)
	var stuck := _hero("TJALF")
	var session := _rules.begin(stuck, true)
	for skill_name: String in stuck.skills:
		session.skill_counters[skill_name] = Vector2i(AdvancementDSA2.MAX_FAILURES, 0)
	stuck.skill_increases = 5
	_rules.distribute_increases(session)
	_expect(stuck.skill_increases == 5, "alle Talente gesperrt: Verteilung endet, Versuche bleiben")
	# A107: Hexe und Druide gehen ihre Zauberlisten modern dreimal durch, DSA2 zweimal
	var witch := _hero("TJALF")
	witch.hero_class = Hero.HeroClass.WITCH
	var saved: bool = Settings.rules.auto_spells_two_passes
	for original: bool in [false, true]:
		Settings.rules.auto_spells_two_passes = original
		var passes: int = _rules._spell_lists(witch).size()
		_expect(passes == (2 if original else 3), "Hexe: %d Durchgänge durch die Zauber (DSA2 %s)" % [passes, original])
	Settings.rules.auto_spells_two_passes = saved


## Inventar (11.11.2026): `advance` steigt sofort auf und lässt die Schritte offen, mehrere Stufen auf einmal;
## `complete_automatically` verteilt alles; im Anfängermodus gleich beim Aufstieg
func _check_open_steps() -> void:
	print("Offene Schritte")
	GameState.game_mode = GameState.GameMode.ADVANCED
	var hero := _hero("TJALF")
	hero.level = 1
	hero.adventure_points = 300
	var life := hero.max_life
	var skills := hero.skill_increases
	_expect(_rules.advance(hero) == 2 and hero.level == 3 and hero.open_attribute_raises == 2
		and hero.open_life_astral == 2 and hero.max_life == life and hero.skill_increases > skills
		and _rules.has_open_steps(hero), "300 AP auf Stufe 1: zwei Stufen, Schritte offen, LE noch gleich")
	_rules.complete_automatically(hero)
	_expect(hero.open_attribute_raises == 0 and hero.open_negative_lowers == 0 and hero.open_life_astral == 0
		and hero.max_life > life, "Computer verteilt alles Offene")
	GameState.game_mode = GameState.GameMode.BEGINNER
	var beginner := _hero("DURIN")
	beginner.level = 1
	beginner.adventure_points = 100
	_rules.advance(beginner)
	_expect(beginner.level == 2 and not _rules.has_open_steps(beginner), "Anfängermodus: der Computer verteilt sofort")
	GameState.game_mode = GameState.GameMode.ADVANCED


## Zwei Stufen auf einmal (PT6): die Grenze „Steigerungen je Stufe“ gilt zweimal, ein Fehlversuch ändert daran
## nichts; wer nach Versuchen die nächste Stufe erreicht, beginnt neu (je Aufstieg wie im Original)
func _check_two_levels() -> void:
	print("Zwei Stufen auf einmal")
	GameState.game_mode = GameState.GameMode.ADVANCED
	var hero := _hero("ARVA_VON_HARBEN")
	hero.level = 1
	hero.adventure_points = 300
	_rules.advance(hero)
	var key := "Zweihaender"
	hero.skills[key] = 5
	_expect(hero.level == 3 and hero.level_counter_levels == 2, "300 AP: zwei Aufstiege teilen die Zähler")
	hero.level_skill_counters[key] = Vector2i(1, 1)   # ein Fehlversuch, dann eine Steigerung
	_expect(_rules.can_attempt(hero, key, true), "Zweihänder (1 je Stufe): nach Fehlversuch und Steigerung noch einmal")
	hero.level_skill_counters[key] = Vector2i(0, 2)
	_expect(not _rules.can_attempt(hero, key, true), "nach zwei Steigerungen gesperrt")
	hero.adventure_points = 600
	_rules.advance(hero)
	_expect(hero.level_counter_levels == 1 and hero.level_skill_counters.is_empty(),
		"nächster Aufstieg nach Versuchen: Zähler neu, eine Stufe")


func _hero(file: String) -> Hero:
	return GameState.load_hero(HEROES_DIR + file + ".tres")


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
