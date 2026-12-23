extends Node
## Headless-Pruefung von Schaden und Bewusstlosigkeit, Giften, Krankheiten mit dem Tollwutanfall,
## Zeiteffekten sowie Essen und Trinken (`GameState.rules.conditions`, `RabiesAttack`,
## `ItemRules.consume`, `World.clock.advance`). Beendet sich mit
## Exitcode 0 (alles in Ordnung) oder 1 (Abweichung) und gibt die Meldungen der Originaltexte aus.
##
##     Godot --headless --path godot res://tests/CheckConditions.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _dialogs := ScriptedDialogs.new()


## Beantwortet die Fenster ohne Bildschirm: `choices` der Reihe nach (dann 0), merkt sich die Texte
class ScriptedDialogs extends Dialogs:
	var texts: Array[String] = []
	var choices: Array[int] = []

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return false

	func choose(title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		return choices.pop_front() if not choices.is_empty() else 0

	func number(question: String, minimum: int, _maximum: int) -> int:
		texts.append(question)
		return minimum


func _ready() -> void:
	GameState.rules.dice.set_seed(1)
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	_check_poisons()
	_check_comparison_fixes()
	_check_diseases()
	_check_herbs_and_elixirs()
	_check_food()
	_check_potions()
	_check_time()
	_check_damage()
	_check_after_fight()
	await _check_rabies()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _hero(file := "TJALF") -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	hero.backpack.clear()
	hero.backpack_counts.clear()
	return hero


func _fail(text: String) -> void:
	_errors += 1
	push_error(text)
	print("FEHLER: ", text)


func _show(messages: Array[String]) -> void:
	for text in messages:
		print("  | ", text)
	messages.clear()


func _ticks(hero: Hero, count: int, messages: Array[String]) -> void:
	for i in count:
		GameState.rules.conditions.poison_tick(hero, messages)


## A102, A103 (Abgleich mit der Bugfix-Fassung, 21.12.2026)
func _check_comparison_fixes() -> void:
	print("Shurinknolle und Dumpfschädel (A102, A103)")
	var rules := Settings.rules
	var saved := [rules.shurin_recovery_original, rules.disease_spread_original]
	var messages: Array[String] = []
	var conditions := GameState.rules.conditions
	for original: bool in [false, true]:
		rules.shurin_recovery_original = original
		for again: bool in [false, true]:
			var hero := _hero()
			hero.life = 200
			var kk := hero.attribute("KK")
			conditions.poison(hero, Hero.Poison.SHURIN)
			_ticks(hero, 8, messages)
			var taken: int = hero.poisons[Hero.Poison.SHURIN].taken_kk
			conditions.cure_poison(hero)
			if again:
				# erneut genommen während der Genesung: modern neu vergiftet, die ausstehenden Punkte bleiben
				_ticks(hero, 1, messages)
				conditions.poison(hero, Hero.Poison.SHURIN)
				var entry: Affliction = hero.poisons.get(Hero.Poison.SHURIN)
				if entry == null or entry.active() == original or entry.taken_kk != taken - 1:
					_fail("Shurin erneut genommen (DSA2 %s): %s" % [original, "kein Eintrag" if entry == null else
						"aktiv %s, ausstehend %d" % [entry.active(), entry.taken_kk]])
				continue
			_ticks(hero, 1 + 2 * ConditionsDSA2.SHURIN_RECOVERY_STEPS, messages)
			var missing := kk - hero.attribute("KK")
			if taken < 2 or missing != (taken - 1 if original else 0):
				_fail("Shurin-Genesung (DSA2 %s): %d abgezogen, nach 25 Schritten fehlen %d" % [original, taken, missing])
	messages.clear()
	for original: bool in [false, true]:
		rules.disease_spread_original = original
		var hero := _hero()
		conditions.make_ill(hero, Hero.Disease.NUMBSKULL)
		GameState.rules.dice.forced.assign([5])
		conditions.daily(hero, [hero] as Array[Hero], messages)
		GameState.rules.dice.forced.clear()
		var cough := hero.diseases.has(Hero.Disease.BLUE_COUGH)
		if cough == original:
			_fail("Dumpfschädel bei W100 = 5 (DSA2 %s): Blaue Keuche %s" % [original, cough])
	rules.shurin_recovery_original = saved[0]
	rules.disease_spread_original = saved[1]


func _check_poisons() -> void:
	print("Gifte")
	var messages: Array[String] = []
	var hero := _hero()
	var kk := hero.attribute("KK")
	var life := hero.life

	# Shurinknolle: 1W6 LE je Schritt, ab Schritt 6 KK/GE -1
	GameState.rules.conditions.poison(hero, Hero.Poison.SHURIN)
	_ticks(hero, 7, messages)
	_show(messages)
	var entry: Affliction = hero.poisons[Hero.Poison.SHURIN]
	if hero.life > life - 7 or entry.taken_kk != 1 or hero.attribute("KK") != kk - 1:
		_fail("Shurinknolle: LE %d→%d, KK %d→%d" % [life, hero.life, kk, hero.attribute("KK")])
	# Gegengift → Genesung, beim ersten Schritt (Zaehler 0) ein Punkt zurueck, dann gesund
	GameState.rules.conditions.cure_poison(hero)
	_ticks(hero, 2, messages)
	_show(messages)
	if hero.poisons.has(Hero.Poison.SHURIN) or hero.attribute("KK") != kk:
		_fail("Shurinknolle-Genesung: KK %d, Eintrag %s" % [hero.attribute("KK"), hero.poisons.keys()])

	# Arax: ab Schritt 2 KK/GE -2 mit Meldung, nach 120 Schritten vorbei
	GameState.rules.conditions.poison(hero, Hero.Poison.ARAX)
	_ticks(hero, 3, messages)
	if hero.attribute("KK") != kk - 2 or messages.is_empty():
		_fail("Arax: KK %d" % hero.attribute("KK"))
	hero.poisons[Hero.Poison.ARAX].counter = 120
	_ticks(hero, 2, messages)
	_show(messages)
	if hero.poisons.has(Hero.Poison.ARAX) or hero.attribute("KK") != kk:
		_fail("Arax-Ende: KK %d" % hero.attribute("KK"))

	# Schlafgift: schlaeft sofort, nach 20 Schritten wach
	GameState.rules.conditions.poison(hero, Hero.Poison.SLEEP)
	_ticks(hero, 1, messages)
	if not hero.asleep:
		_fail("Schlafgift: schlaeft nicht")
	_ticks(hero, 21, messages)
	_show(messages)
	if hero.asleep or hero.poisons.has(Hero.Poison.SLEEP):
		_fail("Schlafgift: wacht nicht auf")

	# Bannstaub wirkt nur auf Zauberkundige
	GameState.rules.conditions.poison(hero, Hero.Poison.BANEDUST)
	if hero.poisons.has(Hero.Poison.BANEDUST):
		_fail("Bannstaub auf Nichtzauberer")
	var mage := _hero("CALDRIN")
	var astral := mage.astral_energy
	GameState.rules.conditions.poison(mage, Hero.Poison.BANEDUST)
	_ticks(mage, 1, messages)
	_show(messages)
	if mage.astral_energy >= astral:
		_fail("Bannstaub: AE %d→%d" % [astral, mage.astral_energy])

	# Kukris toetet
	GameState.rules.conditions.poison(hero, Hero.Poison.KUKRIS)
	_ticks(hero, 1, messages)
	_show(messages)
	if not hero.dead:
		_fail("Kukris: Held lebt noch (LE %d)" % hero.life)


## R31: nach jedem Kampf Schlachtfeldfieber mit 4 % für den lebenden Helden mit den wenigsten LE, nicht bei voller LE
func _check_after_fight() -> void:
	print("Schlachtfeldfieber nach dem Kampf")
	var rules := GameState.rules.conditions
	var strong := _hero()
	var weak := _hero("CALDRIN")
	var dead := _hero("DURIN")
	strong.life = strong.max_life - 1
	weak.life = 3
	dead.life = 0
	dead.dead = true
	var fought: Array[Hero] = [strong, weak, dead]
	GameState.rules.dice.forced.assign([4])
	var ill := rules.after_fight(fought)
	if not (ill == weak and weak.diseases.has(Hero.Disease.BATTLEFIELD_FEVER)
		and not strong.diseases.has(Hero.Disease.BATTLEFIELD_FEVER)):
		_fail("Wurf 4: der am stärksten verwundete Held erkrankt")
	var lucky := _hero("CALDRIN")
	lucky.life = 3
	var second: Array[Hero] = [lucky]
	GameState.rules.dice.forced.assign([5])
	if not (rules.after_fight(second) == null and lucky.diseases.is_empty()):
		_fail("Wurf 5: keine Ansteckung (4 %)")
	var healthy := _hero()
	var third: Array[Hero] = [healthy]
	GameState.rules.dice.forced.assign([1])
	if not (rules.after_fight(third) == null and healthy.diseases.is_empty()):
		_fail("volle LE: keine Ansteckung")
	GameState.rules.dice.forced.clear()


func _check_diseases() -> void:
	print("Krankheiten")
	var messages: Array[String] = []
	var hero := _hero()
	var group: Array[Hero] = [hero]
	var kk := hero.attribute("KK")
	var life := hero.life

	# Wundfieber: LE 2W6+1-t und KK -1 je Tag; nach 14 Tagen Genesung, KK kommt zurueck
	GameState.rules.conditions.make_ill(hero, Hero.Disease.WOUND_FEVER)
	GameState.rules.conditions.daily(hero, group, messages)
	if hero.life >= life or hero.attribute("KK") != kk - 1 or hero.active_disease() != Hero.Disease.WOUND_FEVER:
		_fail("Wundfieber Tag 1: LE %d, KK %d" % [hero.life, hero.attribute("KK")])
	hero.life = hero.max_life
	hero.diseases[Hero.Disease.WOUND_FEVER].counter = 14
	GameState.rules.conditions.daily(hero, group, messages)
	GameState.rules.conditions.daily(hero, group, messages)
	GameState.rules.conditions.daily(hero, group, messages)
	_show(messages)
	if hero.diseases.has(Hero.Disease.WOUND_FEVER) or hero.attribute("KK") != kk:
		_fail("Wundfieber-Genesung: KK %d" % hero.attribute("KK"))

	# Dumpfschaedel: einmalig GE -2, KK -5 mit Meldungen
	GameState.rules.conditions.make_ill(hero, Hero.Disease.NUMBSKULL)
	GameState.rules.conditions.daily(hero, group, messages)
	_show(messages)
	if hero.active_disease() == Hero.Disease.NUMBSKULL and hero.attribute("KK") != kk - 5:
		_fail("Dumpfschaedel: KK %d" % hero.attribute("KK"))
	# Anti-Krankheitselixier heilt alles
	hero.backpack["InventorySlot_0"] = Database.item(223)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	for i in 2:
		GameState.rules.conditions.daily(hero, group, messages)
	_show(messages)
	if not hero.diseases.is_empty() or hero.attribute("KK") != kk:
		_fail("Anti-Krankheitselixier: %s, KK %d" % [hero.diseases.keys(), hero.attribute("KK")])

	# Paralyse bis unter KK 1: alle Abzuege zurueck, der Held stirbt
	GameState.rules.conditions.make_ill(hero, Hero.Disease.PARALYSIS)
	hero.attribute_mods["KK"] = 1 - hero.attributes["KK"]
	GameState.rules.conditions.daily(hero, group, messages)
	_show(messages)
	if not hero.dead or hero.attribute("KK") != 1:
		_fail("Paralyse: tot %s, KK %d" % [hero.dead, hero.attribute("KK")])


func _check_herbs_and_elixirs() -> void:
	print("Kraeuter und Elixiere")
	var messages: Array[String] = []
	var hero := _hero()
	var kk := hero.attribute("KK")
	hero.life -= 10
	var life := hero.life
	hero.backpack["InventorySlot_0"] = Database.item(63)
	hero.backpack_counts["InventorySlot_0"] = 2
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.attribute("KK") != kk + 2 or hero.life != life + 2 or hero.timed_effects.size() != 1:
		_fail("Gulmond: KK %d, LE %d" % [hero.attribute("KK"), hero.life])
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.attribute("KK") != kk + 2 or hero.backpack.has("InventorySlot_0"):
		_fail("Gulmond zweimal: KK %d" % hero.attribute("KK"))
	GameState.rules.conditions.elapse_time(hero, 12 * 3600, messages)
	_show(messages)
	if hero.attribute("KK") != kk or not hero.timed_effects.is_empty():
		_fail("Gulmond nach 12 Stunden: KK %d" % hero.attribute("KK"))

	# Atmonbluete: Koerpertalente +2 fuer 5 Stunden
	var acrobatics := hero.skill("Akrobatik")
	hero.backpack["InventorySlot_0"] = Database.item(127)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.skill("Akrobatik") != acrobatics + 2 or hero.timed_effects.size() != 10:
		_fail("Atmonbluete: Akrobatik %d" % hero.skill("Akrobatik"))
	GameState.rules.conditions.elapse_time(hero, 5 * 3600, messages)
	if hero.skill("Akrobatik") != acrobatics:
		_fail("Atmonbluete nach 5 Stunden: Akrobatik %d" % hero.skill("Akrobatik"))

	# MU-Elixier: +5 fuer eine Stunde, ein zweites wirkt nicht und bleibt im Rucksack
	var courage := hero.attribute("MU")
	hero.backpack["InventorySlot_0"] = Database.item(147)
	hero.backpack["InventorySlot_1"] = Database.item(147)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	if hero.attribute("MU") != courage + 5 or hero.backpack["InventorySlot_0"].item_index != ConsumeDSA2.GLASS_BOTTLE \
			or hero.backpack["InventorySlot_1"].item_index != 147:
		_fail("MU-Elixier: MU %d" % hero.attribute("MU"))

	# Menchal heilt jedes Gift, MR +2
	var resistance := hero.total_magic_resistance()
	GameState.rules.conditions.poison(hero, Hero.Poison.LOTUS)
	hero.backpack["InventorySlot_2"] = Database.item(125)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_2"))
	if hero.active_poison() != 0 or hero.total_magic_resistance() != resistance + 2:
		_fail("Menchal: Gift %d, MR %d" % [hero.active_poison(), hero.total_magic_resistance()])

	# KL +3 rechnet die MR neu und meldet sie (GLOBLTXT 403)
	var mr_before := hero.magic_resistance
	var mr_messages: Array[String] = []
	GameState.rules.conditions.change_attribute(hero, "KL", 3, mr_messages)
	@warning_ignore("integer_division")
	var mr_expected: int = (hero.level + hero.attribute("KL") + hero.attribute("MU")) / 3 \
		- 2 * hero.negative_attribute("AG") + Database.hero_class(hero.hero_class).mr_bonus
	if hero.magic_resistance != mr_expected or (mr_expected != mr_before and not mr_messages.any(
			func(text: String) -> bool: return "Magieresistenz" in text)):
		_fail("KL +3: MR %d statt %d, Meldungen %s" % [hero.magic_resistance, mr_expected, mr_messages])
	GameState.rules.conditions.change_attribute(hero, "KL", -3, mr_messages)


func _check_food() -> void:
	print("Essen und Trinken")
	var hero := _hero()
	hero.hunger = 60
	hero.thirst = 80
	hero.backpack["InventorySlot_0"] = Database.item(45)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.hunger != 10 or hero.backpack.has("InventorySlot_0"):
		_fail("Proviantpaket: Hunger %d" % hero.hunger)

	hero.backpack["InventorySlot_1"] = Database.item(30)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	var skin := hero.backpack["InventorySlot_1"] as Food
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	if hero.thirst != 0 or skin.fill != Food.Fill.EMPTY or Database.item(30).fill != Food.Fill.FULL:
		_fail("Wasserschlauch: Durst %d, Fuellstand %d" % [hero.thirst, skin.fill])

	var courage := hero.attribute("MU")
	hero.backpack["InventorySlot_2"] = Database.item(23)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_2"))
	if not hero.drunk or hero.attribute("MU") != courage + 1 \
			or hero.backpack["InventorySlot_2"].item_index != ConsumeDSA2.GLASS_BOTTLE:
		_fail("Bier: betrunken %s, MU %d" % [hero.drunk, hero.attribute("MU")])
	GameState.rules.conditions.sober_up(hero)
	if hero.drunk or hero.attribute("MU") != courage:
		_fail("Rausch vorbei: MU %d" % hero.attribute("MU"))

	hero.backpack["InventorySlot_3"] = Database.item(1)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_3"))


func _check_potions() -> void:
	print("Traenke")
	var hero := _hero()
	var messages: Array[String] = []
	hero.backpack["InventorySlot_0"] = Database.item(180)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	GameState.rules.conditions.poison(hero, Hero.Poison.ARAX)
	hero.backpack["InventorySlot_0"] = Database.item(180)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.active_poison() != 0:
		_fail("Gegengift gegen Arax wirkt nicht")
	GameState.rules.conditions.poison_tick(hero, messages)
	GameState.rules.conditions.poison(hero, Hero.Poison.KUKRIS)
	hero.backpack["InventorySlot_1"] = Database.item(180)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	if hero.active_poison() != Hero.Poison.KUKRIS:
		_fail("Gegengift gegen Kukris wirkt")

	hero = _hero()
	hero.life_loss = 3
	hero.life = 10
	GameState.rules.conditions.make_ill(hero, Hero.Disease.NUMBSKULL)
	GameState.rules.conditions.poison(hero, Hero.Poison.ARAX)
	hero.backpack["InventorySlot_0"] = Database.item(236)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_0"))
	if hero.life != hero.max_life or hero.active_disease() != 0 or hero.active_poison() != 0:
		_fail("Wunderkur: LE %d/%d" % [hero.life, hero.max_life])

	hero.max_life = 60
	hero.life = 60
	var life := hero.life
	hero.backpack["InventorySlot_1"] = Database.item(268)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_1"))
	if hero.life != life - 30 or hero.backpack["InventorySlot_1"].item_index != ConsumeDSA2.BRONZE_BOTTLE:
		_fail("Klare Fluessigkeit: LE %d" % hero.life)

	hero.backpack["InventorySlot_2"] = Database.item(154)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_2"))
	hero.backpack["InventorySlot_3"] = Database.item(56)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_3"))
	hero.poisons.clear()
	hero.backpack["InventorySlot_3"] = Database.item(56)
	print("  > ", GameState.rules.items.consume(hero, "InventorySlot_3"))
	if hero.active_poison() != Hero.Poison.ARAX or hero.backpack["InventorySlot_3"].item_index != ConsumeDSA2.GLASS_BOTTLE:
		_fail("Arax getrunken: Gift %d" % hero.active_poison())


func _check_time() -> void:
	print("Zeit")
	GameState.new_game()
	var hero := _hero()
	GameState.add_hero(hero, 0)
	var shown: Array[String] = []
	EventBus.message.connect(func(text: String) -> void: shown.append(text))
	World.clock.time_seconds = 9 * 3600 + 30 * 60
	hero.hunger = 0
	hero.thirst = 0
	GameState.rules.conditions.get_drunk(hero)
	GameState.rules.conditions.poison(hero, Hero.Poison.TOADSTOOL)
	var life := hero.life
	World.clock.advance(3600)
	_show(shown)
	if hero.hunger != 2 or hero.thirst != 4 or hero.drunk or hero.life >= life:
		_fail("Eine Stunde: Hunger %d, Durst %d, betrunken %s, LE %d" % [hero.hunger, hero.thirst,
			hero.drunk, hero.life])
	GameState.rules.conditions.make_ill(hero, Hero.Disease.FROSTBITE)
	life = hero.life
	World.clock.advance(24 * 3600)
	_show(shown)
	if hero.life >= life:
		_fail("Ein Tag Frostschaeden: LE %d" % hero.life)


func _check_damage() -> void:
	print("Schaden, Bewusstlosigkeit, Tod")
	var rules := GameState.rules.conditions
	var messages: Array[String] = []
	var hero := _hero()
	hero.life = 6
	hero.asleep = true
	rules.damage(hero, 2, messages)
	if hero.life != 4 or not hero.unconscious or hero.asleep:
		_fail("6 → 4 LE: bewusstlos %s, schlaeft %s" % [hero.unconscious, hero.asleep])
	rules.heal(hero, 1)
	if hero.life != 5 or hero.unconscious:
		_fail("Heilung auf 5 LE weckt nicht: bewusstlos %s" % hero.unconscious)
	rules.make_ill(hero, Hero.Disease.FROSTBITE)
	rules.poison(hero, Hero.Poison.LOTUS)
	rules.damage(hero, 10, messages)
	_show(messages)
	if not hero.dead or hero.unconscious or hero.diseases[Hero.Disease.FROSTBITE].active() \
			or hero.poisons[Hero.Poison.LOTUS].active():
		_fail("Tod: tot %s, Leiden noch aktiv" % hero.dead)

	hero = _hero()
	var life := hero.life
	hero.set_slot(ConditionsDSA2.TORSO_SLOT, Database.item(ConditionsDSA2.HURTING_CHAIN_MAIL))
	rules.get_drunk(hero)
	rules.hourly(hero, 9, messages)
	rules.hourly(hero, ConditionsDSA2.SOBER_HOUR, messages)
	if hero.life != life - 2 or hero.drunk:
		_fail("Kettenhemd 197: LE %d statt %d, betrunken %s" % [hero.life, life - 2, hero.drunk])


## Tollwutanfall: allein, niederschlagen, beruhigen (A14), Sanftmut, Abbruch; und der
## Anstoss aus dem Tagesverlauf
func _check_rabies() -> void:
	print("Tollwutanfall")
	Ui.dialogs = _dialogs
	Ui.dialogs = _dialogs
	GameState.new_game()
	var sick := _hero()
	GameState.add_hero(sick, 0)
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	if not _dialogs.texts.back().begins_with(sick.character_name) or _dialogs.texts.size() != 1:
		_fail("allein: nur POISON 34")
	var mage := _hero("CALDRIN")
	var third := _hero("YAZINDA")
	GameState.add_hero(mage, 0)
	GameState.add_hero(third, 0)
	var group: Array[Hero] = [sick, mage, third]

	sick.life = 20
	_dialogs.choices.assign([0, 0])
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	_show_dialogs()
	if sick.life != 10 or not _dialogs_said(RabiesAttack.TEXT_WHO_HEALS):
		_fail("niederschlagen: LE %d statt 10, danach Heilerwahl" % sick.life)

	var lives := group.map(func(hero: Hero) -> int: return hero.life)
	Settings.rules.rabies_calm_bug = true
	_dialogs.choices.assign([1])
	GameState.rules.dice.forced.assign([1, 1, 1, 3])
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	_show_dialogs()
	var hit := group.all(func(hero: Hero) -> bool: return hero.life == lives[group.find(hero)] - 5)
	if not _dialogs_said(RabiesAttack.TEXT_NOT_CALMED) or not hit:
		_fail("beruhigen mit A14: alle CH-Proben gelungen → nicht beruhigt, jeder 1W6+2 = 5 LE")
	Settings.rules.rabies_calm_bug = false
	_dialogs.choices.assign([1, -1])
	GameState.rules.dice.forced.assign([1, 1, 1])
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	_show_dialogs()
	if not _dialogs_said(RabiesAttack.TEXT_CALMED):
		_fail("beruhigen korrigiert: alle gelungen → beruhigt")
	Settings.rules.rabies_calm_bug = true

	mage.astral_energy = 20
	_dialogs.choices.assign([2, 0, -1])
	GameState.rules.dice.forced.assign([1, 1, 1])
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	_show_dialogs()
	if mage.astral_energy != 5 or not _dialogs_said(RabiesAttack.TEXT_SPELL_CALMS):
		_fail("Sanftmut: AE %d statt 5" % mage.astral_energy)
	mage.astral_energy = 10
	_dialogs.choices.assign([2, 0])
	_dialogs.texts.clear()
	await RabiesAttack.run(sick)
	_show_dialogs()
	if not _dialogs_said(RabiesAttack.TEXT_TOO_LITTLE_ASTRAL) or not _dialogs_said(RabiesAttack.TEXT_RAGES):
		_fail("Sanftmut mit 10 AE: zu wenig, dann Raserei")
	GameState.rules.dice.forced.clear()

	sick = _hero("DURIN")
	GameState.add_hero(sick, 0)
	group = [sick, mage, third]
	var attacks: Array[Hero] = []
	var count := func(hero: Hero) -> void: attacks.append(hero)
	EventBus.rabies_attack.connect(count)
	_dialogs.choices.assign([-1, -1, -1, -1])
	GameState.rules.conditions.make_ill(sick, Hero.Disease.RABIES)
	var messages: Array[String] = []
	for day in 4:
		GameState.rules.conditions.daily(sick, group, messages)
	EventBus.rabies_attack.disconnect(count)
	if attacks.size() != 1:
		_fail("Tollwut: Anfall erst ab dem vierten Tag, kam %d-mal" % attacks.size())
	Ui.dialogs = Dialogs.new()
	Ui.dialogs = Dialogs.new()
	GameState.new_game()


func _dialogs_said(index: int) -> bool:
	var parts := NltTexts.text("POISON", index).split("%")
	var tail := parts[-1].substr(1) if parts.size() > 1 else parts[-1]
	return _dialogs.texts.any(func(text: String) -> bool:
		return text.begins_with(parts[0]) and text.ends_with(tail))


func _show_dialogs() -> void:
	for text in _dialogs.texts:
		print("  | ", text.replace("\n", " / "))
