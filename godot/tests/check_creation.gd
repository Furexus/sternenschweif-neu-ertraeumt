extends Node
## Prüfung der Charaktererschaffung (G2.3, `GameState.rules.creation`): Würfe, „Werte ändern“,
## Klassenwahl, Klasse festlegen (Startwerte, LE/AE, Größe, Gewicht, Geld, Schutzgott, AT/PA),
## Magierschule, AE-Tausch, AT/PA verschieben, Startsteigerungen, Zufallsheld und die
## Regelvarianten A11–A13, A33 (Steigerungswurf) und A34 (freie Verteilung). Zahlen nach CHARAKTERERSCHAFFUNG.md Abschnitt 1. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckCreation.tscn

var _errors := 0
var _rules: CreationDSA2
var _dice: Dice


func _ready() -> void:
	if Database.spell_by_number(1) == null:
		print("Keine Zauber exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var saved_options := Settings.rules
	var saved_mode := GameState.game_mode
	Settings.rules = RuleOptions.dsa2()
	GameState.game_mode = GameState.GameMode.ADVANCED
	_rules = GameState.rules.creation
	_dice = GameState.rules.dice
	_dice.set_seed(5)
	_check_rolls()
	_check_change()
	_check_classes()
	_check_warrior()
	_check_mage()
	_check_increases()
	_check_automatic()
	_check_random_hero()
	_check_increase_roll()
	_check_free_points()
	_check_starting_gear()
	Settings.rules = saved_options
	GameState.game_mode = saved_mode
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_rolls() -> void:
	print("Würfe")
	var good := range(200).map(func(_i: int) -> int: return _rules.roll_attribute())
	var bad := range(200).map(func(_i: int) -> int: return _rules.roll_negative())
	_expect(good.min() == 8 and good.max() == 13 and bad.min() == 2 and bad.max() == 7, "gut 8–13, schlecht 2–7")


func _check_change() -> void:
	print("Werte ändern")
	var session := _session({"MU": 12, "KL": 13}, {"AG": 7, "HA": 7, "RA": 3, "GG": 8, "TA": 8, "NG": 8, "JZ": 8})
	var hero := session.hero
	_expect(not _rules.can_change_attribute(session, "KL", true), "13 lässt sich nicht heben")
	_expect(_rules.change_attribute(session, "MU", true, PackedStringArray(["AG", "HA"]))
			and hero.base_attribute("MU") == 13 and hero.negative_attributes["AG"] == 8 and hero.negative_attributes["HA"] == 8,
			"MU +1 kostet AG +1 und HA +1")
	_expect(not _rules.change_attribute(session, "KL", false, PackedStringArray(["AG", "AG"])),
			"Senken bringt keine schon gehobene schlechte Eigenschaft zurück")
	_expect(_rules.change_attribute(session, "KL", false, PackedStringArray(["RA", "TA"]))
			and hero.base_attribute("KL") == 12 and hero.negative_attributes["RA"] == 2, "KL −1 gibt RA −1 und TA −1")
	_expect(not _rules.can_change_attribute(session, "KL", true), "KL ist gesenkt: nicht mehr heben")
	_expect(not _rules.change_attribute(session, "MU", true, PackedStringArray(["GG", "NG"])), "MU 13: nicht weiter")


func _check_classes() -> void:
	print("Klassenwahl")
	var session := _session({"MU": 10, "KL": 13, "CH": 12, "FF": 10, "GE": 10, "IN": 13, "KK": 10},
			{"AG": 3, "HA": 3, "RA": 3, "GG": 3, "TA": 3, "NG": 3, "JZ": 3})
	var allowed := _rules.allowed_classes(session.hero)
	var mage := Database.hero_class(Hero.HeroClass.MAGE)
	var fits := mage.min_attributes.keys().all(func(abbr: String) -> bool:
		return session.hero.base_attribute(abbr) >= mage.min_attributes[abbr])
	_expect((Hero.HeroClass.MAGE in allowed) == fits and not Hero.HeroClass.NONE in allowed, "Magier nach NEEDS.DAT")
	var limit: int = mage.max_negative_attributes.values()[0] if not mage.max_negative_attributes.is_empty() else 0
	if limit > 0:
		session.hero.negative_attributes[mage.max_negative_attributes.keys()[0]] = limit
		_expect(not Hero.HeroClass.MAGE in _rules.allowed_classes(session.hero), "schlechte Eigenschaft auf der Grenze: ausgeschlossen")


func _check_warrior() -> void:
	print("Klasse festlegen: Krieger")
	var session := _session({"MU": 13, "KL": 10, "CH": 10, "FF": 10, "GE": 12, "IN": 10, "KK": 13},
			{"AG": 4, "HA": 4, "RA": 4, "GG": 4, "TA": 4, "NG": 4, "JZ": 4})
	var hero := session.hero
	# Größe 180, Geld: W20 5 → Zeile bis 7 (50 Silber), Schutzgott 2 = Rondra
	_dice.forced.assign([180, 5, 50, 2])
	_rules.set_class(session, Hero.HeroClass.WARRIOR)
	var data := Database.hero_class(Hero.HeroClass.WARRIOR)
	_expect(hero.max_life == 30 and hero.life == 30 and hero.max_astral == 0, "LE 30, keine AE")
	_expect(hero.height_cm == 180 and hero.body_weight_ounces == (180 - 100) * 40, "Größe 180, Gewicht (180 − 100) · 40")
	_expect(hero.money_heller == 500, "Startgeld 50 Silber = 500 Heller")
	_expect(hero.deity == Hero.Deity.RONDRA and hero.skills["Schwerter"] == data.start_skills["Schwerter"] + 1,
			"Rondra: Schwerter +1")
	_expect(hero.skill_increases == 20 and hero.spell_increases == 0, "20 Talentversuche")
	var swords: int = hero.skills["Schwerter"]
	_expect(Vector2i(hero.attack_values["Schwerter"], hero.parry_values["Schwerter"])
			== Vector2i(hero.attack_base, hero.parry_base) and hero.open_weapon_points.get("Schwerter", 0) == swords,
			"Schwerter %d: selbst verteilen, alle Punkte übrig, AT/PA auf dem Grundwert" % swords)
	_rules.assign_open_weapon_points(hero)
	@warning_ignore("integer_division")
	var expected := Vector2i(hero.attack_base + swords / 2 + swords % 2, hero.parry_base + swords / 2)
	_expect(Vector2i(hero.attack_values["Schwerter"], hero.parry_values["Schwerter"]) == expected
			and hero.open_weapon_total() == 0, "Computer verteilt die übrigen: halb auf AT und PA, Rest auf die AT")
	hero.skills["Zweihaender"] = -3
	_rules._distribute_weapon_values(hero)
	_rules.assign_open_weapon_points(hero)
	_expect(hero.attack_values["Zweihaender"] == hero.attack_base - 1 and hero.parry_values["Zweihaender"] == hero.parry_base - 2,
			"Zweihänder −3: AT −1, PA −2 (Rest von der PA)")
	var mr := hero.magic_resistance
	GameState.rules.advancement.update_magic_resistance(hero)
	_expect(hero.magic_resistance == mr, "MR nach der Formel des Aufstiegs (Stufe 1)")
	var attack: int = hero.attack_values["Schwerter"]
	_expect(_rules.shift_weapon_point(hero, Hero.WeaponType.SWORDS, true) and hero.attack_values["Schwerter"] == attack + 1,
			"AT/PA verschieben: PA → AT")
	_rules.open_weapon_point(hero, Hero.WeaponType.SWORDS)
	var parry: int = hero.parry_values["Schwerter"]
	_expect(hero.attack_values["Schwerter"] == attack and hero.open_weapon_points.get("Schwerter", 0) == 1
			and _rules.shift_weapon_point(hero, Hero.WeaponType.SWORDS, false) and hero.parry_values["Schwerter"] == parry + 1
			and hero.attack_values["Schwerter"] == attack and hero.open_weapon_total() == 0,
			"neuer Punkt wird übrig; Plus legt ihn auf die PA, ohne von der AT zu nehmen")
	_expect(not _rules.shift_weapon_point(hero, Hero.WeaponType.TWO_HANDED, true), "nicht bei negativem Talentwert")
	_expect(_rules.transferable_increases(session) == 0 and not _rules.can_trade_for_astral(session), "kein Zauber: nichts zu tauschen")


func _check_mage() -> void:
	print("Klasse festlegen: Magier")
	var session := _session({"MU": 12, "KL": 13, "CH": 12, "FF": 10, "GE": 10, "IN": 13, "KK": 10},
			{"AG": 3, "HA": 3, "RA": 3, "GG": 3, "TA": 3, "NG": 3, "JZ": 3})
	var hero := session.hero
	var data := Database.hero_class(Hero.HeroClass.MAGE)
	var school := Database.magic_school(6)
	_rules.set_class(session, Hero.HeroClass.MAGE, 6)
	var bonus := school.school_bonus[0]
	var first := Database.spell_by_number(school.school_spells[0]).spell_name
	_expect(hero.staff_spell == 1 and hero.magic_school == 6 and hero.spells[first] == data.start_spells[first] + bonus,
			"Kampfschule: Stabzauber 1, %s +%d" % [first, bonus])
	_expect(hero.max_astral == 30 and hero.max_life == 25 and hero.skill_increases == 15 and hero.spell_increases == 40,
			"Magier: LE 25, AE 30, 15 Talent-, 40 Zauberversuche")
	_expect(_rules.transferable_increases(session) == 5 and _rules.can_trade_for_astral(session), "Profi-Modus: 5 umwandeln, AE-Tausch")
	_dice.forced.assign([3])
	GameState.rules.advancement.trade_for_astral(hero)
	_expect(hero.max_astral == 33 and hero.spell_increases == 30, "AE-Tausch: −10 Zauberversuche, AE + 3")
	var list := _rules._creation_spell_list(hero)
	var school_count := school.school_spells.size()
	_expect(list.slice(school_count, school_count + 7) == range(38, 45), "A12 DSA2: Kampfschule bekommt das Feld Hellsicht (38–44)")
	Settings.rules.creation_mage_field_bug = false
	list = _rules._creation_spell_list(hero)
	_expect(list.slice(school_count, school_count + 9) == range(49, 58) and list.size() == CreationDSA2.MAGE_LIST_LENGTH,
			"Korrektur: Schulgebiet 49–57, 45 Einträge")
	Settings.rules.creation_mage_field_bug = true


func _check_increases() -> void:
	print("Startsteigerungen")
	var session := _session({"MU": 12}, {})
	var hero := session.hero
	_rules.set_class(session, Hero.HeroClass.HUNTER)
	hero.skills["Sinnesschaerfe"] = 12
	_dice.forced.assign([13])
	_expect(_rules.increase_skill(session, "Sinnesschaerfe") == AdvancementRules.Result.FAILED, "A13 DSA2: TaW 12, Wurf 2–12 → misslingt immer")
	Settings.rules.creation_skill_low_roll = false
	session.skill_counters.clear()
	_dice.forced.assign([13])
	_expect(_rules.increase_skill(session, "Sinnesschaerfe") == AdvancementRules.Result.INCREASED, "Korrektur: Wurf 3–18, 13 > 12")
	Settings.rules.creation_skill_low_roll = true
	_expect(_rules.increase_skill(session, "Sinnesschaerfe") == AdvancementRules.Result.LIMIT_REACHED, "Grenze je Talent wie beim Aufstieg")


func _check_automatic() -> void:
	print("Computerverteilung (Anfängermodus)")
	GameState.game_mode = GameState.GameMode.BEGINNER
	var problems: Array[String] = []
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		if hero_class == Hero.HeroClass.NONE:
			continue
		var class_session := _session({}, {})
		_rules.random_hero(class_session, hero_class, 3)
		var hero := class_session.hero
		if hero.skill_increases > 3 or (hero.is_spellcaster() and hero.spell_increases > 3):
			problems.append("%d: %d/%d übrig" % [hero_class, hero.skill_increases, hero.spell_increases])
	_expect(problems.is_empty(), "jede Klasse verteilt ihre Versuche (höchstens 3 bleiben am Listenende)%s" % (
			"" if problems.is_empty() else " (%s)" % ", ".join(problems)))
	GameState.game_mode = GameState.GameMode.ADVANCED
	var session := _session({}, {})
	_rules.random_hero(session, Hero.HeroClass.HUNTER)
	var start := session.hero.skills.duplicate()
	session.hero.skill_increases = 20
	_rules.distribute_increases(session)
	var raised := session.hero.skills.keys().filter(func(skill_name: String) -> bool:
		return session.hero.skills[skill_name] - start[skill_name] > Database.talent(skill_name).max_increase_per_level)
	Settings.rules.auto_increase_counter_bug = false
	session = _session({}, {})
	_rules.random_hero(session, Hero.HeroClass.HUNTER)
	start = session.hero.skills.duplicate()
	session.hero.skill_increases = 20
	_rules.distribute_increases(session)
	var over := session.hero.skills.keys().filter(func(skill_name: String) -> bool:
		return session.hero.skills[skill_name] - start[skill_name] > Database.talent(skill_name).max_increase_per_level)
	Settings.rules.auto_increase_counter_bug = true
	_expect(over.is_empty(), "A11 Korrektur: kein Talent über seine Grenze (DSA2 hier: %s)" % ", ".join(raised))


func _check_random_hero() -> void:
	print("Zufallsheld")
	var wrong: Array[String] = []
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		if hero_class == Hero.HeroClass.NONE:
			continue
		var session := _session({}, {})
		_rules.random_hero(session, hero_class, 0)
		var hero := session.hero
		var data := Database.hero_class(hero_class)
		var ok := hero.hero_class == hero_class
		for abbr in Character.ATTRIBUTES:
			var value := hero.base_attribute(abbr)
			var deity_bonus := 1 if CreationDSA2.DEITY_ATTRIBUTES.get(hero.deity, "") == abbr else 0
			ok = ok and value >= 8 and value <= maxi(12, data.min_attributes.get(abbr, 0)) + deity_bonus
		for abbr in Hero.NEGATIVE_ATTRIBUTES:
			var value: int = hero.negative_attributes[abbr]
			ok = ok and value <= 7 and value >= mini(3, data.max_negative_attributes.get(abbr, 3))
		for abbr: String in data.min_attributes:
			ok = ok and hero.base_attribute(abbr) >= data.min_attributes[abbr]
		for abbr: String in data.max_negative_attributes:
			ok = ok and hero.negative_attributes[abbr] <= data.max_negative_attributes[abbr]
		if not ok:
			wrong.append(str(hero_class))
	_expect(wrong.is_empty(), "jede Klasse: Werte 8–12 bzw. 3–7, an die Klassengrenzen angepasst%s" % (
			"" if wrong.is_empty() else " (falsch: %s)" % ", ".join(wrong)))


## A33: gleichverteilt 2–12 bzw. 3–18 (DSA2) oder 2W6 bzw. 3W6 (Regelwerk)
func _check_increase_roll() -> void:
	print("Steigerungswurf (A33)")
	var advancement := GameState.rules.advancement as AdvancementDSA2
	for uniform in [true, false]:
		Settings.rules.increase_roll_uniform = uniform
		var low := {}
		var high := {}
		for i in 4000:
			var a := advancement._roll(5)
			var b := advancement._roll(12)
			low[a] = low.get(a, 0) + 1
			high[b] = high.get(b, 0) + 1
		var range_ok: bool = low.keys().min() >= 2 and low.keys().max() <= 12 and high.keys().min() >= 3 \
			and high.keys().max() <= 18
		# gleichverteilt: die 2 so oft wie die 7 (je etwa 364); 2W6: die 7 sechsmal so oft wie die 2 (667 zu 111)
		var ratio := float(low.get(7, 0)) / maxf(1.0, low.get(2, 0))
		var high_ratio := float(high.get(10, 0) + high.get(11, 0)) / maxf(1.0, high.get(3, 0) + high.get(18, 0))
		if uniform:
			_expect(range_ok and ratio < 1.4 and high_ratio < 1.4, "DSA2: gleichverteilt 2–12 und 3–18 (7:2 = %.2f)" % ratio)
		else:
			_expect(range_ok and ratio > 4.0 and high_ratio > 10.0, "Regelwerk: 2W6 und 3W6 (7:2 = %.2f, 10/11:3/18 = %.1f)"
				% [ratio, high_ratio])
	Settings.rules.increase_roll_uniform = true


## A34: freie Verteilung mit Vorrat; daneben „Werte ändern“ gegen zwei schlechte; Zufallsheld über HeroCreation
func _check_free_points() -> void:
	print("Freie Verteilung (A34) und „Typus frei wählen“")
	Settings.rules.creation_exchange_only = false
	var creation := HeroCreation.new_hero()
	creation.hero.character_name = "Prüfling"
	creation.roll_all()
	for abbr in Character.ATTRIBUTES:
		creation.hero.attributes[abbr] = 10
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		creation.hero.negative_attributes[abbr] = 4
	_expect(not creation.can_free_change("MU", true) and creation.can_free_change("MU", false), "Vorrat leer: nur senken frei")
	creation.free_change("MU", false)
	creation.free_change("MU", false)
	_expect(creation.hero.base_attribute("MU") == 8 and creation.free_points() == 2 and not creation.can_free_change("MU", false),
		"MU zweimal gesenkt: 8, Vorrat 2, nicht unter 8")
	_expect(creation.missing().has("Eigenschaften (2 Punkte zu verteilen)"), "offener Vorrat steht in „fehlt noch“")
	creation.free_change("KK", true)
	creation.free_change("KK", true)
	_expect(creation.hero.base_attribute("KK") == 12 and creation.free_points() == 0
		and creation.hero.negative_attributes["AG"] == 4, "KK zweimal gehoben: 12, Vorrat 0, schlechte unberührt")
	_expect(creation.change_attribute("KK", true, PackedStringArray(["AG", "AG"])) and creation.hero.base_attribute("KK") == 13
		and creation.hero.negative_attributes["AG"] == 6, "daneben wie im Original: KK +1 gegen AG +2")
	# Schlechte Eigenschaft mit einem freien Punkt senken (19.12.2026), zurück nur so weit
	creation.free_change("CH", false)
	_expect(creation.can_free_change("RA", true) and creation.can_free_change("RA", false),
		"schlechte: senken mit freiem Punkt, heben für den Vorrat")
	_expect(creation.free_change("RA", false) and creation.hero.negative_attributes["RA"] == 3 and creation.free_points() == 0
		and creation.half_point() and creation.can_free_change("TA", false),
		"RA gesenkt: 3, Vorrat 0, der Punkt reicht noch für eine zweite (20.12.2026: ein Punkt senkt zwei)")
	_expect(creation.free_change("TA", false) and creation.hero.negative_attributes["TA"] == 3 and not creation.half_point()
		and not creation.can_free_change("AG", false), "TA gesenkt: der Punkt ist ganz verbraucht, keine dritte ohne Punkt")
	var reloaded := HeroCreation.new(creation.hero)
	_expect(reloaded.can_free_change("RA", true), "gesenkte schlechte Eigenschaft wird im Helden gesichert (.d2c)")
	_expect(creation.free_change("TA", true) and creation.free_points() == 0 and creation.half_point(),
		"TA zurück: der halbe Punkt bleibt angebrochen")
	_expect(creation.free_change("RA", true) and creation.hero.negative_attributes["RA"] == 4 and creation.free_points() == 1
		and creation.session.lowered_negatives.is_empty(), "RA zurück: 4, Punkt wieder im Vorrat")
	# Zwei schlechte heben gibt einen Punkt für die guten, wie „Werte ändern“ im Original (Playtest 20.12.2026)
	_expect(creation.free_change("RA", true) and creation.free_points() == 1 and creation.half_point(),
		"RA +1: ein halber Punkt")
	var reloaded_half := HeroCreation.new(creation.hero)
	_expect(reloaded_half.half_point(), "halber Punkt wird im Helden gesichert (.d2c)")
	_expect(creation.free_change("TA", true) and creation.free_points() == 2 and not creation.half_point(),
		"TA +1: zusammen ein Punkt im Vorrat")
	_expect(creation.can_free_change("RA", false) and creation.free_change("RA", false) and creation.free_points() == 1
		and creation.half_point() and creation.hero.negative_attributes["RA"] == 4, "RA zurück: der Punkt geht, halb bleibt")
	creation.free_change("TA", false)
	_expect(creation.free_points() == 1 and not creation.half_point() and creation.session.raised_negatives.is_empty()
		and creation.hero.negative_attributes["TA"] == 4, "TA zurück: wie vorher")
	creation.free_change("RA", true)
	creation.free_change("TA", true)
	creation.free_change("CH", true)
	creation.free_change("CH", true)
	_expect(creation.free_points() == 0 and not creation.can_free_change("RA", false),
		"Punkt aus dem Paar verteilt: das Heben lässt sich nicht mehr zurücknehmen")
	creation.swap("RA", "AG")
	_expect(creation.session.raised_negatives.has("AG") and not creation.session.raised_negatives.has("RA"),
		"Tauschen: die Markierung wandert mit")
	creation.swap("RA", "AG")
	creation.free_change("CH", false)
	creation.free_change("CH", false)
	creation.free_change("RA", false)
	creation.free_change("TA", false)
	_expect(creation.free_points() == 1 and creation.session.raised_negatives.is_empty(), "alles zurück")
	creation.hero.negative_attributes["JZ"] = 8
	_expect(not creation.can_free_change("JZ", true), "schlechte nicht über 8")
	creation.hero.negative_attributes["JZ"] = 4
	for i in 3:
		creation.free_change("MU", true)
	creation.free_change("IN", false)
	creation.free_change("IN", false)
	creation.free_change("NG", false)
	creation.free_change("NG", false)
	_expect(creation.hero.negative_attributes["NG"] == 2 and creation.free_points() == 1
		and not creation.can_free_change("NG", false), "schlechte nicht unter 2; zwei Senkungen kosten einen Punkt")
	creation.free_change("NG", true)
	creation.free_change("NG", true)
	creation.free_change("IN", true)
	creation.free_change("IN", true)
	creation.free_change("MU", false)
	creation.free_change("MU", false)
	reloaded = HeroCreation.new(creation.hero)
	_expect(reloaded.free_points() == 1, "Vorrat wird im Helden gesichert (.d2c)")
	Settings.rules.creation_exchange_only = true
	_expect(not reloaded.can_free_change("IN", false) and reloaded.can_free_change("CH", true),
		"A34 DSA2: kein freies Senken mehr, ein übriger Punkt lässt sich noch verteilen")
	Settings.rules.creation_exchange_only = false
	var free := HeroCreation.new_hero()
	free.hero.character_name = "Prüfling"
	free.random_hero(Hero.HeroClass.DWARF)
	_expect(free.rolled() and free.has_class() and free.hero.hero_class == Hero.HeroClass.DWARF
		and free.hero.base_attribute("KK") >= Database.hero_class(Hero.HeroClass.DWARF).min_attributes.get("KK", 0)
		and free.hero.creation.has("base"), "„Typus frei wählen“: Zwerg ohne Würfeln, Werte passend zur Klasse")


func _session(attributes: Dictionary, negatives: Dictionary) -> CreationRules.Session:
	var hero := Hero.new()
	hero.character_name = "Prüfling"
	var session := _rules.begin(hero)
	for abbr in Character.ATTRIBUTES:
		hero.attributes[abbr] = attributes.get(abbr, 10)
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		hero.negative_attributes[abbr] = negatives.get(abbr, 4)
	return session


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1


## Startausrüstung: Kopien der START.GAM-Helden ohne Inventar müssen genau ihr Inventar aus dem Original bekommen
## (das Original hat sie mit derselben Regel ausgerüstet); einmal je Held; wer etwas trägt, bekommt nichts
func _check_starting_gear() -> void:
	print("Startausrüstung")
	var content := GameContent.active()
	var compared := 0
	for file in content.start_hero_files():
		var original := GameState.load_hero(content.start_heroes_dir.path_join(file + ".tres"))
		if original == null:
			continue
		var fresh := Hero.new()
		fresh.character_name = original.character_name
		fresh.hero_class = original.hero_class
		fresh.gender = original.gender
		for abbr in Character.ATTRIBUTES:
			fresh.attributes[abbr] = 13
		GameState.rules.creation.give_starting_gear(fresh)
		var expected := _inventory(original)
		var got := _inventory(fresh)
		_expect(expected == got, "%s: wie im Original (%s, erwartet %s)" % [original.character_name, got, expected])
		compared += 1
	_expect(compared == 6, "sechs Helden aus START.GAM verglichen")
	var hunter := Hero.new()
	hunter.hero_class = Hero.HeroClass.HUNTER
	for abbr in Character.ATTRIBUTES:
		hunter.attributes[abbr] = 13
	GameState.rules.creation.give_starting_gear(hunter)
	_expect(hunter.item_at("11_HandLSlot") != null and hunter.item_at("11_HandLSlot").item_index == 10
		and hunter.count_at("11_HandLSlot") == 20, "Jäger: 20 Pfeile in der linken Hand")
	var before := _inventory(hunter)
	hunter.starting_gear = false
	GameState.rules.creation.give_starting_gear(hunter)
	_expect(_inventory(hunter) == before and hunter.starting_gear, "wer schon etwas trägt, bekommt nichts")
	# Kampffigur nach Klasse und Geschlecht (P2: neue Helden kämpften als Platzhalter)
	var dwarf := HeroCreation.new_hero()
	dwarf.hero.character_name = "Prüfling"
	dwarf.hero.gender = Hero.Gender.FEMALE
	dwarf.random_hero(Hero.HeroClass.DWARF)
	dwarf.finish()
	var figure_path := dwarf.hero.figure.resource_path if dwarf.hero.figure != null else ""
	_expect(figure_path.ends_with("w_dwarf/w_dwarf.tres") or not ResourceLoader.exists(Hero.FIGURE_PATH % ["w_dwarf", "w_dwarf"]),
		"neue Zwergin kämpft als Zwergin (%s)" % figure_path)


## Inventar als Platz → [Gegenstandsnummer, Stückzahl] (Rucksack in Reihenfolge)
func _inventory(hero: Hero) -> Dictionary:
	var result := {}
	for slot in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot)
		if item != null:
			result[slot] = [item.item_index, hero.count_at(slot) if item.stackable else 1]
	return result
