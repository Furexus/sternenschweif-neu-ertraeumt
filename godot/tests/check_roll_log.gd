extends Node
## Prüfung des Würfelprotokolls (`RollLog`, A117) und des angelegten Schmucks (A116): Mit „DSA2“ schreibt es nichts;
## modern stehen Proben (auch stille), Krankheiten samt verfehlter Ansteckung, Wetter, Lager, Rast, Handel, Tempel und
## Göttergunst darin, jeder Wurf mit Beschriftung; gleiche verfehlte Zufälle zählen in einer Zeile. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckRollLog.tscn

const MONTH_DAYS := 20

var _errors := 0
var _log: Array[Dictionary]


func _ready() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members():
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	GameState.active().map = "KVIRASIM"
	_check_jewellery()
	_check_off()
	Settings.rules.rolls_not_logged = false
	_check_lines()
	_check_month()
	_check_cap()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_jewellery() -> void:
	print("Schmuck (A116)")
	var hero: Hero = GameState.active().members[0]
	var pack: String = Hero.BACKPACK_SLOTS[0]
	for index in Hero.WORN_JEWELLERY:
		hero.set_slot(pack, Database.item(index))
		Settings.rules.jewellery_works_in_pack = true
		var original := hero.has_effect_of(index)
		Settings.rules.jewellery_works_in_pack = false
		var packed := hero.has_effect_of(index)
		hero.set_slot(pack, null)
		var hand_before := hero.item_at(Hero.HANDS[1])
		hero.set_slot(Hero.HANDS[1], Database.item(index))
		var in_hand := hero.has_effect_of(index)
		hero.set_slot(Hero.HANDS[1], hand_before)
		var slot: String = Hero.BODY_SLOTS.filter(func(s: String) -> bool:
			return not s in Hero.HANDS and Database.item(index).fits_body_slot(s))[0]
		var before := hero.item_at(slot)
		hero.set_slot(slot, Database.item(index))
		var worn := hero.has_effect_of(index)
		if index == 163:
			_expect(hero.carried_bonus("MR") == 5, "Amulett (blau) angelegt: MR +5")
		hero.set_slot(slot, before)
		_expect(original and not packed and not in_hand and worn, "%s: DSA2 im Rucksack, modern nur angelegt (%s)"
			% [Database.item(index).item_name, slot])
	hero.set_slot(pack, Database.item(163))
	_expect(hero.carried_bonus("MR") == 0, "Amulett (blau) im Rucksack: keine MR")
	hero.set_slot(pack, null)


func _check_off() -> void:
	print("DSA2: kein Protokoll")
	Settings.rules.rolls_not_logged = true
	GameState.rules.checks.attribute(GameState.active().members[0], "MU", 0)
	GameState.rules.dice.roll(6)
	RollLog.flush()
	_expect(GameState.world.roll_log.is_empty(), "nichts geschrieben")


func _check_lines() -> void:
	print("Zeilen")
	var hero: Hero = GameState.active().members[0]
	var dice := GameState.rules.dice
	var checks := GameState.rules.checks
	checks.quiet += 1
	dice.forced.assign([3])
	checks.attribute(hero, "MU", 0)
	checks.quiet -= 1
	_expect(_last().ends_with("%s: Mut %d: W20 3 – gelungen" % [hero.character_name, hero.attribute("MU")]), "stille Probe: " + _last())
	dice.forced.assign([20, 20, 5])
	checks.skill(hero, "Klettern", 0)
	_expect(_last().contains("Klettern") and _last().ends_with("W20 20, 20, 5 – misslungen"), "Talentprobe: " + _last())
	hero.diseases.clear()
	dice.forced.assign([57])
	GameState.rules.conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 5)
	_expect(_last().contains("Ansteckung: W100 = 57 (trifft bis 5) – nein") and not hero.diseases.has(Hero.Disease.NUMBSKULL),
		"verfehlte Ansteckung: " + _last())
	var count := GameState.world.roll_log.size()
	dice.forced.assign([58, 59])
	GameState.rules.conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 5)
	GameState.rules.conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 5)
	_expect(GameState.world.roll_log.size() == count and _last().contains("3-mal W100 (trifft bis 5) – immer nein"),
		"dreimal verfehlt in einer Zeile: " + _last())
	dice.forced.assign([2])
	GameState.rules.conditions.disease_test(hero, Hero.Disease.NUMBSKULL, 5)
	_expect(GameState.world.roll_log.size() == count + 1 and _last().ends_with("W100 = 2 (trifft bis 5) – ja"), "getroffen: " + _last())
	hero.diseases.clear()
	dice.forced.assign([3, 5])
	dice.about("Test").sum(2, 6, -3)
	_expect(_last().ends_with("Test: 2W6 − 3 = 3 + 5 − 3 = 5"), "Menge: " + _last())
	GameState.world.change_favour(1, 25)
	_expect(_last().ends_with("Gunst von Praios: +25, jetzt %d" % GameState.world.god_favour[1]), "Göttergunst: " + _last())
	dice.about(Dice.UNLOGGED).roll(6)
	_expect(_last().contains("Praios"), "ausgenommener Wurf fehlt")
	# Runde über den Spielstand
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.world.roll_log))
	_expect(saved is Array and saved.size() == GameState.world.roll_log.size() and Diary.needs_header(saved, 0)
		and not Diary.needs_header(saved, 1), "als JSON lesbar")


## Zeit vergeht mit Kranken und Vergifteten, Lager, Tempel, Taverne und Aufstieg: kein Wurf ohne Beschriftung
func _check_month() -> void:
	print("%d Tage" % MONTH_DAYS)
	GameState.rules.dice.set_seed(11)
	var heroes := GameState.active_heroes()
	var messages: Array[String] = []
	var started := Time.get_ticks_msec()
	for day in MONTH_DAYS:
		for hero in heroes:
			hero.dead = false
			hero.life = hero.max_life
			hero.hunger = 0
			hero.thirst = 0
			hero.poisons.clear()
		var sick := heroes[day % heroes.size()]
		sick.diseases.clear()
		GameState.rules.conditions.make_ill(sick, (day % 7 + 1) as Hero.Disease)
		var poisoned := heroes[(day + 1) % heroes.size()]
		GameState.rules.conditions.poison(poisoned, (day % 9 + 1) as Hero.Poison)
		World.clock.advance(3600)
		poisoned.poisons.clear()
		GameState.rules.temple.pray(GameState.active(), day % 12 + 1)
		GameState.rules.rest.sleep(heroes[2], 0, 0, messages)
		GameState.rules.camp.incident(false)
		GameState.rules.camp.search_herbs(heroes[1], 2, 1, 1)
		World.clock.advance(23 * 3600)
	RollLog.flush()
	_log = GameState.world.roll_log
	print("       %d Einträge, %d ms" % [_log.size(), Time.get_ticks_msec() - started])
	var unnamed := _log.filter(func(entry: Dictionary) -> bool: return str(entry.text).contains(" Wurf: "))
	_expect(unnamed.is_empty(), "jeder Wurf beschriftet (%d ohne: %s)" % [unnamed.size(), unnamed.slice(0, 3)])
	for word: String in ["Wetterwechsel", "Ansteckung", "LE-Verlust", "Lebensmittel geliefert", "erhört das Gebet", "Kräutersuche",
			"Erholung LE", "Es geschieht etwas in der Nacht"]:
		_expect(_log.any(func(entry: Dictionary) -> bool: return str(entry.text).contains(word)), "enthält „%s“" % word)
	for i in mini(12, _log.size()):
		@warning_ignore("integer_division")
		print("       ", _log[_log.size() / 2 + i].text)


func _check_cap() -> void:
	for i in RollLog.MAX_ENTRIES + 5:
		GameState.rules.dice.about("Test %d" % i).roll(6)
	_expect(GameState.world.roll_log.size() == RollLog.MAX_ENTRIES and _last().contains("Test %d:" % (RollLog.MAX_ENTRIES + 4)),
		"höchstens %d Einträge" % RollLog.MAX_ENTRIES)


func _last() -> String:
	RollLog.flush()
	return str(GameState.world.roll_log.back().text) if not GameState.world.roll_log.is_empty() else ""


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
