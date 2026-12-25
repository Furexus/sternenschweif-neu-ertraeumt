extends Node
## Prüfung der Magie außerhalb des Kampfs (`GameState.rules.magic`, G2.8) gegen
## `docs/regeln/MAGIE.md`: Kosten mit Magierstab (A16), Meditation, Stabzauber (A17), der Ablauf von
## Spruch wirken (Voraussetzungen, Probe, Ergebnis, AE), Wirkungen der Sprüche außerhalb des Kampfs
## (Heilung, Zustände auf Zeit, Gruppenwirkungen, Gegenstände, Automap, Ort), Zaubergegenstände und
## Alchemie. Die Fenster beantwortet ein Double. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckMagic.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const SUCCESS_ROLLS: Array[int] = [1, 1, 1]
const FAILURE_ROLLS: Array[int] = [20, 20, 20]

var _errors := 0
var _windows := Windows.new()
var _magic: MagicDSA2


## Beantwortet die Fenster: `choices` bzw. `numbers` der Reihe nach (dann 0), merkt sich alle Texte
class Windows:
	var texts: Array[String] = []
	var choices: Array[int] = []
	var numbers: Array[int] = []
	var last_maximum := 0

	func animation(_ace: String) -> void:
		pass

	func message(text: String) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return true

	func choose(title: String, _offered: Array) -> int:
		texts.append(title)
		return choices.pop_front() if not choices.is_empty() else 0

	func number(question: String, _minimum: int, maximum: int) -> int:
		texts.append(question)
		last_maximum = maximum
		return numbers.pop_front() if not numbers.is_empty() else 0

	func all() -> String:
		return "\n".join(PackedStringArray(texts))


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "CALDRIN.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_magic = GameState.rules.magic
	GameState.rules.dice.set_seed(5)
	GameState.new_game()
	_check_costs()
	await _check_meditation()
	await _check_staff()
	await _check_cast()
	await _check_comparison_fixes()
	_check_spell_list()
	await _check_effects()
	await _check_item_spells()
	await _check_alchemy()
	await _check_extra_content()
	GameState.rules.dice.forced.clear()
	Settings.rules.apply_preset(RuleOptions.Preset.DSA2)
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Held ohne Gepäck, in Gruppe 1, mit vollen Werten
func _hero(file: String) -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	GameState.add_hero(hero, 0)
	hero.life = hero.max_life
	hero.astral_energy = hero.max_astral
	return hero


func _give(hero: Hero, item_index: int, count := 1) -> String:
	hero.add_to_backpack(Database.item(item_index), count)
	return hero.slot_of(item_index)


func _cast(hero: Hero, number: int, target: Hero = null, rolls: Array[int] = SUCCESS_ROLLS) -> int:
	_windows.texts.clear()
	GameState.rules.dice.forced.assign(rolls)
	var spell := Database.spell_by_number(number)
	hero.spells[spell.spell_name] = maxi(hero.spell_value(spell.spell_name), 10)
	var result := await _magic.cast(hero, spell, target, _windows)
	GameState.rules.dice.forced.clear()
	return result


func _check_costs() -> void:
	print("Kosten")
	GameState.new_game()
	var mage := _hero("CALDRIN")
	var balsam := Database.spell_by_number(33)
	var arcano := Database.spell_by_number(61)
	mage.staff_spell = 1
	_expect(_magic.spell_cost(mage, arcano, MagicRules.SUCCESS) == 7 and _magic.spell_cost(mage, arcano,
			MagicRules.FAILED) == 3 and _magic.spell_cost(mage, balsam, 12) == 12
			and _magic.spell_cost(mage, arcano, MagicRules.FAILED, 9) == 9
			and _magic.spell_cost(mage, arcano, MagicRules.ABORTED) == 0, "Tabelle, Ergebnis, halbe Kosten")
	mage.staff_spell = 4
	_expect(_magic.spell_cost(mage, arcano, MagicRules.SUCCESS) == 5
			and _magic.spell_cost(mage, arcano, MagicRules.FAILED) == 3, "Stab Stufe 4: −2, nicht beim Misslingen")
	Settings.rules.staff_double_discount = true
	var before := mage.astral_energy
	_magic.spend_astral(mage, 5)
	_magic.spend_astral(mage, 1)
	_expect(mage.astral_energy == before - 3, "A16 DSA2: AE-Ausgabe zieht beim Magier noch einmal 2 ab (5 → 3, 1 → 0)")
	Settings.rules.staff_double_discount = false
	before = mage.astral_energy
	_magic.spend_astral(mage, 5)
	_expect(mage.astral_energy == before - 5, "A16 Regelwerk: nur der erste Nachlass")
	Settings.rules.staff_double_discount = true
	var warrior := _hero("ARVA_VON_HARBEN")
	_magic.spend_astral(warrior, 5)
	_expect(warrior.astral_energy == warrior.max_astral, "Wer nicht zaubert, verliert keine AE")
	Settings.rules.witch_saliva_overdraw = true
	_expect(_magic.witch_saliva_allowed(10, 10) and not _magic.witch_saliva_allowed(11, 10), "A18 DSA2: bis AE Punkte")
	Settings.rules.witch_saliva_overdraw = false
	_expect(_magic.witch_saliva_allowed(5, 10) and not _magic.witch_saliva_allowed(6, 10), "A18 Regelwerk: 2 AE je Punkt")
	Settings.rules.witch_saliva_overdraw = true


func _check_meditation() -> void:
	print("Meditation")
	GameState.new_game()
	# Druide aus den CHR-Helden; ohne sie (GOG-Ausgabe, englische Fassung) die Waldelfe aus START.GAM
	var druid := _hero("TAMION" if FileAccess.file_exists(HEROES + "TAMION.tres") else "MELINA")
	druid.astral_energy = 5
	_windows.texts.clear()
	_expect(not await _magic.meditate(druid, _windows) and _windows.all().contains("Thonnies"),
			"Nicht-Magier ohne Thonnysblüte: GLOBL 331")
	var thonnys := _give(druid, MagicDSA2.THONNYS)
	var life := druid.life
	_windows.numbers.assign([10])
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_expect(await _magic.meditate(druid, _windows) and druid.astral_energy == 5 - 1 + 10 and druid.life == life - 13
			and druid.item_at(thonnys) == null, "1 AE, LE −(n + 3), AE +n, Thonnysblüte weg")
	var mage := _hero("CALDRIN")
	mage.astral_energy = 0
	mage.life = 12
	_windows.numbers.assign([20])
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	await _magic.meditate(mage, _windows)
	_expect(mage.life == 5 and mage.astral_energy == 4, "n gekürzt: vor dem Abzug bleiben 8 LE, danach 5 (12 LE, n = 4)")
	mage.astral_energy = mage.max_astral
	_windows.texts.clear()
	_expect(not await _magic.meditate(mage, _windows) and _windows.all().contains(mage.character_name),
			"volle AE: GLOBL 435")
	_windows.texts.clear()
	_windows.choices.assign([2])
	_expect(not await _magic.magic_menu(_hero("TJALF"), _windows), "Magie-Menü nur für Magiebegabte (GLOBL 338)")


func _check_staff() -> void:
	print("Stabzauber")
	GameState.new_game()
	var mage := _hero("CALDRIN")
	mage.staff_spell = 1
	mage.astral_energy = 30
	World.clock.reset()
	var start := World.clock.now()
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_windows.texts.clear()
	_expect(await _magic.enchant_staff(mage, _windows) and mage.staff_spell == 2 and mage.astral_energy == 30 - 23
			and mage.regeneration_block_seconds == 7 * 3600 and World.clock.now() - start == 5 * 3600,
			"Stufe 1 → 2: 23 AE, 12 h ohne Regeneration (nach den 5 Stunden noch 7)")
	mage.astral_energy = 30
	start = World.clock.now()
	GameState.rules.dice.forced.assign(FAILURE_ROLLS)
	await _magic.enchant_staff(mage, _windows)
	_expect(mage.staff_spell == 2 and mage.astral_energy == 30 - 9 and World.clock.now() - start == 2 * 3600,
			"misslungen: halbe Kosten (19 → 9), 2 Stunden")
	mage.astral_energy = 10
	_windows.texts.clear()
	_expect(not await _magic.enchant_staff(mage, _windows), "zu wenig AE: GLOBL 340")
	mage.staff_spell = 4
	_expect(not await _magic.enchant_staff(mage, _windows), "höchstens 4 Stabzauber")
	# A17: die zweite Stufe würfelt KL, KL, KL statt KL, KL, CH – mit CH 20 und KL 1 nur ohne Fehler
	mage.staff_spell = 1
	mage.astral_energy = 30
	mage.attributes["KL"] = 1
	mage.attributes["CH"] = 20
	Settings.rules.staff_probe_bug = false
	GameState.rules.dice.forced.assign([1, 1, 10])
	var fixed := await _magic.enchant_staff(mage, _windows) and mage.staff_spell == 2
	mage.staff_spell = 1
	mage.astral_energy = 30
	Settings.rules.staff_probe_bug = true
	GameState.rules.dice.forced.assign([1, 1, 10])
	await _magic.enchant_staff(mage, _windows)
	_expect(fixed and mage.staff_spell == 1, "A17: DSA2 liest die zweite Eigenschaft doppelt")


func _check_cast() -> void:
	print("Zauber sprechen")
	GameState.new_game()
	var mage := _hero("CALDRIN")
	var friend := _hero("TJALF")
	mage.staff_spell = 1
	friend.life = friend.max_life - 10
	_windows.numbers.assign([10])
	var result := await _cast(mage, 33, friend)
	_expect(result == 10 and friend.life == friend.max_life and mage.astral_energy == mage.max_astral - 10,
			"Balsam 10 LE: 10 AE, eigene Probe")
	friend.life = friend.max_life - 3
	_windows.numbers.assign([3])
	mage.astral_energy = mage.max_astral
	await _cast(mage, 33, friend)
	_expect(friend.life == friend.max_life and mage.astral_energy == mage.max_astral - 7, "Balsam unter 7 LE kostet 7")
	mage.astral_energy = mage.max_astral
	friend.life = friend.max_life - 10
	_windows.numbers.assign([10])
	result = await _cast(mage, 33, friend, FAILURE_ROLLS)
	_expect(result == MagicRules.FAILED and mage.astral_energy == mage.max_astral - 5
			and _windows.all().contains(_magic.spells_text(MagicDSA2.TEXT_FAILED)), "misslungen: halbe Kosten, SPELLS 141")
	mage.astral_energy = mage.max_astral
	mage.spells["Klarum Purum"] = -9
	_windows.texts.clear()
	result = await _magic.cast(mage, Database.spell_by_number(35), friend, _windows)
	_expect(result == MagicRules.ABORTED and mage.astral_energy == mage.max_astral, "ZfW unter −5: SPELLS 183, keine AE")
	mage.astral_energy = 3
	result = await _cast(mage, 36, friend)
	_expect(result == MagicRules.ABORTED and mage.astral_energy == 3, "zu wenig AE: SPELLS 140")
	mage.astral_energy = mage.max_astral
	_windows.texts.clear()
	_windows.choices.assign([0])
	await _magic.cast_menu(friend, _windows)
	_expect(_windows.all().contains(friend.character_name), "Nicht-Zauberer: SPELLS 182")
	result = await _cast(mage, 14)
	_expect(result == MagicRules.FAILED_FREE and mage.astral_energy == mage.max_astral, "Respondami ohne NPC: keine AE")
	result = await _cast(mage, 31)
	_expect(result == MagicRules.ABORTED and _windows.all().contains("Dungeon"), "Transversalis nur im Dungeon")


## A104–A106 (Abgleich mit der Bugfix-Fassung, 21.12.2026)
func _check_comparison_fixes() -> void:
	print("Meditation, Nihilatio, Spurlos (A104–A106)")
	GameState.new_game()
	var rules := Settings.rules
	var saved := [rules.meditation_low_life_loss, rules.weightless_field_overoffer, rules.trackless_no_probe]
	var mage := _hero("CALDRIN")
	for original: bool in [false, true]:
		rules.meditation_low_life_loss = original
		mage.life = 6
		mage.astral_energy = 3
		_windows.numbers.assign([5])
		GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
		await _magic.meditate(mage, _windows)
		GameState.rules.dice.forced.clear()
		_expect(mage.astral_energy == 2 and mage.life == (5 if original else 6),
			"Meditation mit 6 LE (DSA2 %s): 1 AE Einsatz, LE %d" % [original, mage.life])
	mage.level = 3
	mage.astral_energy = 50
	for original: bool in [false, true]:
		rules.weightless_field_overoffer = original
		_windows.numbers.assign([0])
		await _cast(mage, 25)
		_expect(_windows.last_maximum == (10 if original else 3),
			"Nihilatio Stufe 3, 50 AE (DSA2 %s): höchstens %d Schritt" % [original, _windows.last_maximum])
	for original: bool in [false, true]:
		rules.trackless_no_probe = original
		mage.astral_energy = mage.max_astral
		var result := await _cast(mage, MagicDSA2.TRACKLESS, null, FAILURE_ROLLS)
		_expect((result == MagicRules.FAILED) != original,
			"Spurlos mit misslungener Probe (DSA2 %s): Ergebnis %d" % [original, result])
	rules.meditation_low_life_loss = saved[0]
	rules.weightless_field_overoffer = saved[1]
	rules.trackless_no_probe = saved[2]


func _check_effects() -> void:
	print("Wirkungen")
	GameState.new_game()
	World.clock.reset()
	var mage := _hero("CALDRIN")
	var friend := _hero("TJALF")
	await _cast(mage, 82)
	_expect(mage.has_spell_state(TimedEffect.Kind.LIGHT), "Flim Flam: Licht")
	World.clock.advance((mage.level + 3) * 3600)
	_expect(not mage.has_spell_state(TimedEffect.Kind.LIGHT), "nach Stufe + 3 Stunden vorbei")
	mage.astral_energy = mage.max_astral
	var sneak := friend.skill("Schleichen")
	var cost := await _cast(mage, 84)
	_expect(cost == 5 and friend.skill("Schleichen") == sneak + 10 and World.timers.is_running(TimerSystem.SILENTIUM),
			"Silentium: die Gruppe schleicht +10, Zeitgeber")
	await _cast(mage, 84)
	_expect(_windows.all().contains(_magic.spells_text(MagicDSA2.TEXT_ALREADY_SILENTIUM)), "nicht zweimal")
	World.clock.advance(300)
	_expect(friend.skill("Schleichen") == sneak and not World.timers.is_running(TimerSystem.SILENTIUM), "nach 5 Minuten vorbei")
	GameState.rules.conditions.poison(friend, Hero.Poison.SHURIN)
	GameState.rules.conditions.poison(friend, Hero.Poison.ARAX)
	mage.astral_energy = mage.max_astral
	cost = await _cast(mage, 35, friend)
	_expect(cost == 11 and friend.active_poison() == 0 and mage.astral_energy == mage.max_astral - 11,
			"Klarum Purum: Shurin 6 + Arax 5 = 11 AE, alle Gifte geheilt")
	mage.astral_energy = mage.max_astral
	await _cast(mage, 32, null, [1, 1, 1, 1, 1, 1])
	var walkers := GameState.group_of(mage).filter(func(member: Hero) -> bool:
		return member != null and not member.dead and member.has_spell_state(TimedEffect.Kind.ICE_WALK))
	_expect(walkers.size() == GameState.group_of(mage).filter(func(member: Hero) -> bool: return member != null and not member.dead).size()
			and mage.astral_energy == mage.max_astral - 5,
			"Über Eis (D4): alle Helden der Gruppe, Vorab- und eigene Probe, fest 5 AE")
	await _cast(mage, 32)
	_expect(_windows.all().contains(_magic.spells_text(MagicDSA2.TEXT_ALREADY_ICE) % mage.character_name), "Über Eis nicht doppelt")
	var travel := GameState.rules.travel as TravelDSA2
	_expect(travel._has_footwear(friend) and travel._shod(friend), "Über Eis zählt auf der Reise wie Schneeschuhe (Schuhwerk, Frost)")
	GameState.world.set_flag(MagicDSA2.ICE_WALK_FADING, 0)
	World.clock.advance(MagicDSA2.ICE_WALK_SECONDS - 60)
	var still := friend.has_spell_state(TimedEffect.Kind.ICE_WALK)
	World.clock.advance(120)
	_expect(still and not friend.has_spell_state(TimedEffect.Kind.ICE_WALK) and GameState.world.flag(MagicDSA2.ICE_WALK_FADING) == 1,
			"Über Eis wirkt einen Tag, danach der Merker für die Meldung")
	GameState.world.set_flag(MagicDSA2.ICE_WALK_FADING, 0)
	var dagger := _give(mage, 1)
	var magical := _give(mage, 165)
	_windows.choices.assign([0])
	await _cast(mage, 42)
	_expect(_windows.all().contains("nicht magisch"), "Odem Arcanum: nicht magisch")
	_windows.choices.assign([1])
	await _cast(mage, 42)
	_expect(_windows.all().contains("magisch behandelt"), "Odem Arcanum: magisch")
	mage.astral_energy = mage.max_astral
	_windows.choices.assign([0])
	cost = await _cast(mage, 2)
	_expect(mage.item_at(dagger) == null and cost >= 5 and cost <= 50, "Destructibo zerstört, W(5..50)")
	mage.set_slot(magical, null)
	mage.astral_energy = mage.max_astral   # Destructibo kostet bis zu 50 AE
	var berries := _give(mage, MagicDSA2.SPOILED_BERRY, 3)
	await _cast(mage, 76)
	_expect(mage.item_at(berries).item_index == MagicDSA2.GOOD_BERRY and mage.count_at(berries) == 3,
			"Abvenenum: schlechte Einbeeren werden gut")
	mage.astral_energy = mage.max_astral
	cost = await _cast(mage, 76)
	_expect(cost == 2, "ohne schlechte Einbeeren 2 AE")
	var party := GameState.active()
	party.map = "BINGE3"
	party.field = Vector2i(5, 5)
	await _cast(mage, 43)
	var revealed := GameState.location("BINGE3").revealed
	_expect(revealed.has(Vector2i(3, 3)) and revealed.has(Vector2i(7, 7)) and not revealed.has(Vector2i(8, 5)),
			"Penetrizzel: 5 × 5 Felder der Automap")
	var teleported := [false]
	var on_teleport := func() -> void: teleported[0] = true
	EventBus.party_to_entrance.connect(on_teleport)
	mage.astral_energy = mage.max_astral
	await _cast(mage, 31)
	var first: bool = teleported[0] and mage.astral_energy == mage.max_astral - 20
	teleported[0] = false
	mage.astral_energy = mage.max_astral
	party.map = "BINGE2"
	await _cast(mage, 31)
	EventBus.party_to_entrance.disconnect(on_teleport)
	_expect(first and not teleported[0] and mage.astral_energy == mage.max_astral - 20,
			"Transversalis: zurück zum Eingang, 20 AE; in der Binge Ebene 2 ohne Wirkung, aber 20 AE (F12)")
	mage.astral_energy = mage.max_astral
	await _cast(mage, 66, friend)
	var dexterity := friend.attribute("GE")
	await _cast(mage, 66, friend)
	_expect(dexterity == friend.base_attribute("GE") + 2 and friend.attribute("GE") == dexterity
			and mage.astral_energy == mage.max_astral - 14, "GE steigern +2; schon erhöht: nur Meldung, AE trotzdem weg")
	var melina := _hero("MELINA")
	melina.astral_energy = 20
	mage.astral_energy = 10
	_windows.numbers.assign([12])
	await _cast(mage, 13, melina)
	_expect(melina.astral_energy == 8 and mage.astral_energy == 22 - 6, "Magischer Raub: 12 AE, 6 kostet der Spruch")
	GameState.world.set_flag(&"phextempel_poltergeist_state", 1)
	await _cast(mage, 19)
	_expect(GameState.world.flag(&"phextempel_poltergeist_state") == 3, "Geister bannen: Poltergeist gebannt")


func _check_item_spells() -> void:
	print("Zaubergegenstände")
	GameState.new_game()
	var hero := _hero("TJALF")
	var ring := _give(hero, 165, GameState.rules.items.initial_count(Database.item(165)))
	var resistance := hero.total_magic_resistance()
	_windows.texts.clear()
	await GameState.rules.items.use(hero, ring, "", _windows)
	_expect(hero.total_magic_resistance() == resistance + 2 and hero.count_at(ring) == 4 and hero.astral_energy == 0,
			"Ring (rot): Arcano MR +2 für eine Stunde, eine Anwendung, ohne AE (auch für Nicht-Zauberer)")
	World.clock.advance(3600)
	_expect(hero.total_magic_resistance() == resistance, "nach einer Stunde vorbei")
	var amulet := _give(hero, 174, GameState.rules.items.initial_count(Database.item(174)))
	await GameState.rules.items.use(hero, amulet, "", _windows)
	_expect(hero.has_spell_state(TimedEffect.Kind.LIGHT) and hero.count_at(amulet) == 5, "Amulett (grün): Flim Flam")
	var circlet := _give(hero, 171, 3)
	_windows.texts.clear()
	await GameState.rules.items.use(hero, circlet, "", _windows)
	_expect(hero.count_at(circlet) == 3 and _windows.all() == NltTexts.text("USE", 21).replace("^", NltTexts.NO_BREAK_SPACE),
			"Stirnreif außerhalb des Kampfs: USE 21")


func _check_alchemy() -> void:
	print("Alchimie")
	GameState.new_game()
	var witch := _hero("MELINA")
	var lodging := MagicRules.Lodging.new()
	_windows.texts.clear()
	_expect(not await _magic.alchemy(witch, lodging, _windows), "ohne Alchemieset SPELLS 164")
	_give(witch, AlchemyDSA2.ALCHEMY_SET)
	_expect(_magic.recipes(witch).is_empty(), "ohne Rezept nichts zu brauen")
	_give(witch, 186)
	_give(witch, 92)
	_give(witch, 60, 2)
	_expect(_magic.recipes(witch) == [7] and _magic.alchemy_rules.missing_ingredient(witch, 7) == 64,
			"Heiltrank: Rezept da, Zutat 64 fehlt")
	_give(witch, 64)
	witch.skills["Alchimie"] = 10
	witch.astral_energy = 20
	World.clock.reset()
	var start := World.clock.now()
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_expect(await _magic.alchemy(witch, lodging, _windows) and witch.has_item(145) and not witch.has_item(92)
			and not witch.has_item(60) and witch.astral_energy == 15 and witch.regeneration_block_seconds > 0
			and World.clock.now() - start == 8 * 3600, "im Lager gebraut: Heiltrank, Zutaten weg, 5 AE, 8 Stunden")
	var book := _give(witch, ItemCollectionsDSA2.RECIPE_BOOK)
	witch.item_at(book).attached = [204]
	_expect(_magic.recipes(witch).has(4), "Rezept im Rezeptbuch")
	for index in [92, 129, 126, 63, 63]:
		_give(witch, index)
	witch.astral_energy = 30
	_windows.texts.clear()
	_windows.choices.assign([0])
	_expect(not await _magic.alchemy(witch, lodging, _windows), "48 Stunden gehen nur in der Herberge (SPELLS 167)")
	var text := _magic.brew(witch, 4, true)
	_expect(text.contains(witch.character_name) and witch.has_item(92) and not witch.has_item(63),
			"abgebrochen: misslungen, die erste Zutat (Flasche) kommt zurück")
	# eigenes Rezept fürs CH-Elixier (405, A97): Text, Zutaten, Erzeugnis
	GameState.new_game()
	var charmer := _hero("MELINA")
	_give(charmer, 405)
	for index in [92, 129, 126, 123, 60]:
		_give(charmer, index)
	charmer.skills["Alchimie"] = 18
	charmer.astral_energy = 20
	var own := ItemCollectionsDSA2.RECIPES.find(405)
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_magic.brew(charmer, own)
	_expect(AlchemyDSA2.TABLE.size() == ItemCollectionsDSA2.RECIPES.size() and ItemCollectionsDSA2.PRODUCTS.size() == AlchemyDSA2.TABLE.size()
			and charmer.has_item(228) and not charmer.has_item(123) and charmer.astral_energy == 8
			and "Belmart" in GameState.rules.items._recipe_text(405), "Rezept 405: CH-Elixier gebraut, 12 AE, Lesetext")
	await _check_money_shitter()


## Geldscheißer (G20.2, B-69): Gelingt er, läuft der Held der aktiven Gruppe mit der höchsten Goldgier damit davon (auch
## der Brauer); bleibt die Gruppe leer, springt das Spiel zur nächsten Gruppe
func _check_money_shitter() -> void:
	const RECIPE := 13
	GameState.new_game()
	var witch := _hero("MELINA")
	var greedy := _hero("TJALF")
	witch.negative_attributes["GG"] = 2
	greedy.negative_attributes["GG"] = 7
	var purse := 1000
	GameState.active().money_heller = purse
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	witch.skills["Alchimie"] = 18
	var text := _magic.brew(witch, RECIPE)
	_expect(AlchemyDSA2.TABLE.size() > RECIPE and ItemCollectionsDSA2.PRODUCTS[RECIPE] == AlchemyDSA2.MONEY_SHITTER
			and text.contains(greedy.character_name) and not greedy in GameState.active().members
			and witch in GameState.active().members and not witch.has_item(AlchemyDSA2.MONEY_SHITTER)
			and GameState.active().money_heller < purse, "Geldscheißer: der Gierigste (GG 7) läuft mit seinem Anteil davon")
	# Geteilte Gruppe: die Brauerin allein in Gruppe 2, sie ist die Gierigste; in Gruppe 1 bleibt Arva
	_hero("ARVA_VON_HARBEN").negative_attributes["GG"] = 9
	GameState.add_hero(witch, 1)
	GameState.switch_group(1)
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_magic.brew(witch, RECIPE)
	_expect(not GameState.active().has_members() and GameState.used_groups() == [0],
		"Geldscheißer: die Brauerin läuft allein davon, ihre Gruppe ist leer")
	_expect(await GroupChoices.leave_empty_group() and GameState.active_group == 0,
		"leere Gruppe: das Spiel springt zur nächsten Gruppe")


## A97 (Zusätzliche Talent- und Zauberproben): Destructibo gegen Unheiliges (Z-16), Chamaeleoni und Dunkelheit außerhalb
## des Kampfs (Z-22), Abvenenum aus einem Ereignis (Z-21)
func _check_extra_content() -> void:
	print("Zusätzliche Zauberinhalte (A97)")
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	GameState.new_game()
	World.clock.reset()
	var mage := _hero("CALDRIN")
	var friend := _hero("TJALF")
	# Z-16: Kult-Dokument vernichten, Boron geweiht
	var document := _give(mage, 329)
	_expect(GameState.rules.items.examine(mage, mage.item_at(document)).contains("unheilige Macht"),
		"Unheiliges: Hinweis beim Ansehen")
	var ap := mage.adventure_points
	var boron: int = GameState.world.god_favour[TempleDSA2.God.BORON]
	_windows.choices.assign([0, 1])
	var cost := await _cast(mage, 2)
	_expect(mage.item_at(document) == null and mage.adventure_points == ap + MagicDSA2.UNHOLY_AP
		and GameState.world.god_favour[TempleDSA2.God.BORON] == boron + MagicDSA2.UNHOLY_FAVOUR and cost >= 5,
		"Destructibo: Kult-Dokument vernichtet, 75 AP, Boron +200")
	# Die Schwarze Statuette widersteht, solange Tür 175 zu ist; danach geht es (Praios)
	mage.astral_energy = mage.max_astral
	var statuette := _give(mage, MagicDSA2.STATUETTE)
	_windows.choices.assign([0])
	var result := await _cast(mage, 2)
	_expect(mage.item_at(statuette) != null and result == MagicRules.ABORTED and mage.astral_energy == mage.max_astral,
		"Destructibo: Statuette bleibt, solange ihre Tür zu ist (ohne AE)")
	GameState.location(MagicDSA2.STATUETTE_MAP).objects["Door_%d" % MagicDSA2.STATUETTE_DOOR] = {"state": Door.State.OPEN}
	var praios: int = GameState.world.god_favour[TempleDSA2.God.PRAIOS]
	_windows.choices.assign([0, 0])
	await _cast(mage, 2)
	_expect(mage.item_at(statuette) == null and GameState.world.god_favour[TempleDSA2.God.PRAIOS] == praios + MagicDSA2.UNHOLY_FAVOUR,
		"Destructibo: Statuette nach geöffneter Tür vernichtet, Praios +200")
	# Mondsichelamulett zählt nicht dazu; mit A97 DSA2 auch die anderen nicht
	_expect(not MagicDSA2.is_unholy(Database.item(282)), "Mondsichelamulett ist kein Frevelgut")
	Settings.rules.no_extra_probes = true
	_expect(not MagicDSA2.is_unholy(Database.item(329)), "A97 DSA2: kein Frevelgut")
	var spell_45 := Database.spell_by_number(MagicDSA2.CHAMAELEONI)
	_expect(not _magic.usable_outside_fight(spell_45), "A97 DSA2: Chamaeleoni nur im Kampf")
	Settings.rules.no_extra_probes = false
	_expect(_magic.usable_outside_fight(spell_45), "A97: Chamaeleoni auch außerhalb des Kampfs")
	# Z-22
	mage.astral_energy = mage.max_astral
	var hide := mage.skill("Verstecken")
	var sneak := mage.skill("Schleichen")
	cost = await _cast(mage, MagicDSA2.CHAMAELEONI)
	_expect(mage.skill("Verstecken") == hide + 5 and mage.skill("Schleichen") == sneak + 5 and cost == MagicRules.SUCCESS,
		"Chamaeleoni: Schleichen und Verstecken +5")
	World.clock.advance(MagicDSA2.CHAMAELEONI_SECONDS + 1)
	_expect(mage.skill("Verstecken") == hide, "Chamaeleoni: nach 10 Minuten vorbei")
	var friend_sneak := friend.skill("Schleichen")
	GameState.active().map = "GASHOK"
	await _cast(mage, MagicDSA2.DARKNESS)
	_expect(friend.skill("Schleichen") == friend_sneak, "Dunkelheit: in Gashok ohne Wirkung")
	GameState.active().map = "BLUT1"
	await _cast(mage, MagicDSA2.DARKNESS)
	_expect(friend.skill("Schleichen") == friend_sneak + MagicDSA2.DARKNESS_BONUS, "Dunkelheit: in den Blutzinnen Schleichen +3 für die Gruppe")
	# Z-21: aus einem Ereignis reinigt Abvenenum auch ohne schlechte Beeren (keine eigene Meldung)
	mage.astral_energy = mage.max_astral
	_windows.texts.clear()
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	result = await _magic.cast(mage, Database.spell_by_number(76), null, _windows, true)
	GameState.rules.dice.forced.clear()
	_expect(result == MagicRules.SUCCESS and _windows.texts.is_empty(), "Abvenenum im Ereignis: gelungen, ohne Meldung")
	# Z-21: im Sumpf reinigt Abvenenum das Wasser im Lager (Wildnisleben misslingt, der Spruch gelingt)
	mage.astral_energy = mage.max_astral
	var heroes: Array[Hero] = [mage, friend]
	GameState.rules.dice.forced.assign([20, 20, 20, 1, 1, 1, 20, 20, 20])
	var report := GameState.rules.camp.search_supplies(friend, heroes, 0, TravelRoute.Landscape.SWAMP, 0)
	GameState.rules.dice.forced.clear()
	_expect(report.contains("Abvenenum") and mage.astral_energy == mage.max_astral - 5 and friend.thirst == 0,
		"Lager im Sumpf: Abvenenum macht das Wasser trinkbar (5 AE)")
	# Ereigniszauber mit festen Kosten: gelungen die Kosten, misslungen die Hälfte, zu wenig AE ohne Wirkung
	var motoricus := Database.spell_by_number(29)
	mage.spells[motoricus.spell_name] = 10
	mage.astral_energy = 30
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	result = await _magic.cast(mage, motoricus, null, _windows, true, 8)
	_expect(result == 8 and mage.astral_energy == 22, "Ereigniszauber gelungen: feste Kosten 8 AE")
	GameState.rules.dice.forced.assign([20, 20, 20])
	result = await _magic.cast(mage, motoricus, null, _windows, true, 8)
	_expect(result == MagicRules.FAILED and mage.astral_energy == 18, "Ereigniszauber misslungen: die Hälfte (4 AE)")
	mage.astral_energy = 5
	result = await _magic.cast(mage, motoricus, null, _windows, true, 8)
	GameState.rules.dice.forced.clear()
	_expect(result == MagicRules.ABORTED and mage.astral_energy == 5, "Ereigniszauber: zu wenig AE, kein Zauber")
	# Z-17: Odem Arcanum – 10 AP, wenn ein Gegenstand erstmals als magisch erkannt wird (einmal je Gegenstand)
	var magic_index := -1
	for index in range(1, 400):
		var candidate := Database.item(index)
		if candidate != null and candidate.magic and not index in MagicDSA2.OBVIOUSLY_MAGIC:
			magic_index = index
			break
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		mage.set_slot(slot_name, null)
	_give(mage, magic_index)
	mage.astral_energy = mage.max_astral
	ap = mage.adventure_points
	_windows.choices.assign([0])
	await _cast(mage, 42)
	_expect(mage.adventure_points == ap + MagicDSA2.ODEM_AP, "Odem Arcanum: erstmals erkannt, 10 AP")
	_windows.choices.assign([0])
	await _cast(mage, 42)
	_expect(mage.adventure_points == ap + MagicDSA2.ODEM_AP, "Odem Arcanum: derselbe Gegenstand noch einmal, keine AP")
	# Z-09: Sturmgebrüll schützt einen Tag vor dem Wetter (3 AE), die Gruppe spürt Sonnenschein
	World.weather.level()
	GameState.world.weather_level = 4
	mage.astral_energy = mage.max_astral
	result = await _cast(mage, 85)
	_expect(result == MagicDSA2.STORM_SHIELD_COST and mage.astral_energy == mage.max_astral - MagicDSA2.STORM_SHIELD_COST
		and World.weather.felt_level() == 0 and World.weather.level() == 4, "Sturmgebrüll: 3 AE, Wetter wie Sonnenschein")
	Settings.rules.no_extra_probes = true
	_expect(World.weather.felt_level() == 4, "A97 DSA2: Sturmgebrüll ohne Wetterschutz")
	Settings.rules.no_extra_probes = false
	# Z-23: Arcano außerhalb des Kampfs – MR +2 und Selbstbeherrschung +3 für eine Stunde
	var spell_61 := Database.spell_by_number(MagicDSA2.ARCANO)
	_expect(_magic.usable_outside_fight(spell_61), "A97: Arcano auch außerhalb des Kampfs")
	var restraint := friend.skill(MagicDSA2.ARCANO_SKILL)
	mage.astral_energy = mage.max_astral
	await _cast(mage, MagicDSA2.ARCANO, friend)
	_expect(friend.skill(MagicDSA2.ARCANO_SKILL) == restraint + MagicDSA2.ARCANO_SKILL_BONUS,
		"Arcano: Selbstbeherrschung +3 für eine Stunde")
	World.clock.advance(MagicDSA2.HOUR + 60)
	_expect(friend.skill(MagicDSA2.ARCANO_SKILL) == restraint and World.weather.felt_level() == 0,
		"Arcano: nach einer Stunde vorbei, Sturmgebrüll wirkt noch")
	World.clock.advance(MagicDSA2.STORM_SHIELD_SECONDS)
	_expect(not World.timers.is_running(TimerSystem.STORM_ROAR) and World.weather.felt_level() == World.weather.level(),
		"Sturmgebrüll: nach einem Tag vorbei")
	# Z-11: Spurlos wirkt drei Tage (Zeitgeber); mit A97 DSA2 nicht
	mage.astral_energy = mage.max_astral
	await _cast(mage, MagicDSA2.TRACKLESS)
	_expect(MagicDSA2.trackless(), "Spurlos: Zeitgeber läuft")
	World.clock.advance(MagicDSA2.TRACKLESS_SECONDS - 60)
	_expect(MagicDSA2.trackless(), "Spurlos: nach knapp drei Tagen noch wirksam")
	Settings.rules.no_extra_probes = true
	_expect(not MagicDSA2.trackless(), "A97 DSA2: Spurlos ohne Verfolgerschutz")
	Settings.rules.no_extra_probes = false
	World.clock.advance(120)
	_expect(not MagicDSA2.trackless(), "Spurlos: nach drei Tagen vorbei")
	Settings.rules.no_extra_probes = saved
	# Z-12 (A98): Exposami außerhalb des Kampfs – einen Tag, 4 AE; Richtung der Gefangenen
	var spell_41 := Database.spell_by_number(MagicDSA2.EXPOSAMI)
	_expect(_magic.usable_outside_fight(spell_41), "A98: Exposami auch außerhalb des Kampfs")
	Settings.rules.exposami_without_effect = true
	_expect(not _magic.usable_outside_fight(spell_41), "A98 DSA2: Exposami nur im Kampf")
	Settings.rules.exposami_without_effect = false
	# nach den Tagen der Zeitgeber-Prüfungen wach und bei Kräften
	mage.asleep = false
	mage.unconscious = false
	mage.life = maxi(mage.life, 10)
	mage.astral_energy = mage.max_astral
	result = await _cast(mage, MagicDSA2.EXPOSAMI)
	_expect(result == MagicDSA2.EXPOSAMI_COST and mage.astral_energy == mage.max_astral - MagicDSA2.EXPOSAMI_COST
		and ExposamiSense.active(), "Exposami: 4 AE, wirkt")
	_expect(ExposamiSense.direction(Vector2i(28, 1), Vector2i(1, 12)) == I18n.t(ExposamiSense.TEXT_FAR) % I18n.t("Westen")
		and ExposamiSense.direction(Vector2i(19, 29), Vector2i(23, 8)) == I18n.t(ExposamiSense.TEXT_FAR) % I18n.t("Norden")
		and ExposamiSense.direction(Vector2i(1, 14), Vector2i(3, 12)) == I18n.t(ExposamiSense.TEXT_NEAR) % I18n.t("Nordosten")
		and ExposamiSense.direction(Vector2i(10, 10), Vector2i(10, 20)) == I18n.t(ExposamiSense.TEXT_MIDDLE) % I18n.t("Süden"),
		"Exposami: Richtung und Entfernung der Gefangenen")
	GameState.world.set_flag(&"binge3_kobold_met", 0)
	var kobold := ExposamiSense._applies("BINGE3", [&"binge3_kobold_met"])
	GameState.world.set_flag(&"binge3_kobold_met", 1)
	_expect(kobold and not ExposamiSense._applies("BINGE3", [&"binge3_kobold_met"]), "Exposami: Kobold nur, bis er getroffen ist")
	GameState.world.set_flag(&"binge3_kobold_met", 0)
	World.clock.advance(ExposamiSense.SECONDS + 60)
	_expect(not ExposamiSense.active(), "Exposami: nach einem Tag vorbei")
	# Z-05 (A97): Geister rufen – ein Geist je Ort (Sumpf, Gashok, Blutzinnen), nur einmal
	var party := GameState.active()
	var saved_map := party.map
	party.map = "BLUT2"
	GameState.world.set_flag(&"blut3_dwarf_ghost_met", 0)
	var ghost := _magic.ghost_here(mage)
	_expect(ghost.size() == 3 and ghost[1] == "blut3.BZ3-Geist", "Geister rufen: in den Blutzinnen die Seele des Zwerges")
	GameState.world.set_flag(&"blut3_dwarf_ghost_met", 1)
	_expect(_magic.ghost_here(mage).is_empty(), "Geister rufen: der Zwerg erscheint nur einmal")
	GameState.world.set_flag(&"blut3_dwarf_ghost_met", 0)
	party.map = "KVIRASIM"
	_expect(_magic.ghost_here(mage).is_empty(), "Geister rufen: in Kvirasim kein Geist")
	party.map = "NATURE"
	Settings.rules.no_extra_probes = true
	_expect(_magic.ghost_here(mage).is_empty(), "A97 DSA2: Geister rufen ohne Geist")
	Settings.rules.no_extra_probes = saved
	# Z-13 (A97): Illusionen zerstören außerhalb des Kampfs – nur auf Ebene 1 des Namenlosen-Tempels ein Ereignis
	var bane := {"caster": mage, "text": ""}
	_expect(_magic._illusion_bane(bane) == MagicRules.FAILED_FREE and not bane.has("ghost"),
		"Illusionen zerstören: im Sumpf keine Illusion")
	party.map = "FINAL1"
	bane = {"caster": mage, "text": ""}
	_expect(_magic._illusion_bane(bane) == MagicDSA2.ILLUSION_BANE_COST and bane.ghost[1] == "final1.FN1-13-Bann",
		"Illusionen zerstören: auf Ebene 1 bannt ein Ereignis die Illusionswände")
	_expect(_magic.usable_outside_fight(Database.spell_by_number(MagicDSA2.ILLUSION_BANE)),
		"Illusionen zerstören: außerhalb des Kampfs wirkbar")
	# Z-14 (A97): je Gast-NPC einmal ein Geheimnis, AP für den Zaubernden
	var npc := Hero.new()
	npc.npc_id = 3
	# A97 (18.12.2026): mit Praiodan in der Gruppe entlarvt Illusionen zerstören den Vampir, wo es auch ist
	var saved_guest := GameState.guest
	GameState.guest = npc
	party.map = "KVIRASIM"
	bane = {"caster": mage, "text": ""}
	_expect(npc in GameState.active_heroes() and _magic._illusion_bane(bane) == MagicDSA2.ILLUSION_BANE_COST
		and bane.ghost == MagicDSA2.PRAIODAN_UNMASKED, "Illusionen zerstören: Praiodan in der Gruppe wird entlarvt")
	GameState.guest = saved_guest
	var vampire := Database.enemy(200)
	_expect(vampire != null and vampire.display_name == "Vampir" and vampire.life_drain != null and vampire.attack == 15
		and vampire.parry == 11 and vampire.life.modifier == 70, "Gegnerart Vampir (200) mit Lebensraub")
	GameState.world.set_flag(&"npc_praiodan_secret_told", 0)
	var points := mage.adventure_points
	var answer := {"caster": mage, "text": "x"}
	_magic._npc_secret(answer, npc)
	_expect(answer.text == "x" and mage.adventure_points == points, "Geheimnisse der NPCs: verborgener Schalter, aus")
	Settings.rules.npc_secrets_hidden = false
	_magic._npc_secret(answer, npc)
	_expect(answer.text.length() > 1 and mage.adventure_points == points + MagicDSA2.NPC_SECRET_AP
		and GameState.world.flag(&"npc_praiodan_secret_told") == 1, "Respondami/Sensibar: Praiodans Geheimnis, AP")
	answer = {"caster": mage, "text": "x"}
	_magic._npc_secret(answer, npc)
	_expect(answer.text == "x" and mage.adventure_points == points + MagicDSA2.NPC_SECRET_AP, "Geheimnis nur einmal")
	Settings.rules.npc_secrets_hidden = true
	_expect(not &"npc_secrets_hidden" in Settings.rules.option_names(), "verborgener Schalter nicht in der Oberfläche")
	GameState.world.set_flag(&"npc_praiodan_secret_told", 0)
	mage.adventure_points = points
	party.map = saved_map
	# Z-03 (A99): Hagelschlag statt Mutabili – eigene Gruppe, nur Hexen steigern ihn
	var hail := Database.spell_by_number(Hailstorm.NUMBER)
	_expect(hail.school == Hailstorm.SCHOOL and hail.target == Spell.Target.FIELD and hail.ae_cost == Hailstorm.COST
		and SkillListPage.display_name(hail.spell_name, false) == I18n.t(Hailstorm.TEXT_NAME), "A99: Hagelschlag statt Mutabili")
	var increases := mage.spell_increases
	mage.spell_increases = 1
	_expect(not GameState.rules.advancement.can_attempt(mage, hail.spell_name, false), "Hagelschlag: nur Hexen steigern ihn")
	Settings.rules.mutabili_original = true
	_expect(Database.spell_by_number(Hailstorm.NUMBER).school != Hailstorm.SCHOOL
		and GameState.rules.advancement.can_attempt(mage, hail.spell_name, false), "A99 DSA2: Mutabili wie im Original")
	Settings.rules.mutabili_original = false
	mage.spell_increases = increases


## Spruchwahl im Magie-Menü (Nutzerentscheidung 18.12.2026): nur Sprüche mit Wirkung außerhalb des Kampfs, mit Tooltip
func _check_spell_list() -> void:
	print("Spruchliste außerhalb des Kampfs")
	var listed: PackedStringArray = []
	for spell in Database.spells():
		if _magic.listed_outside_fight(spell):
			listed.append(spell.spell_name)
	print("       ", ", ".join(listed))
	var by_number := func(number: int) -> bool: return _magic.listed_outside_fight(Database.spell_by_number(number))
	_expect(by_number.call(33) and by_number.call(42) and by_number.call(70), "Balsam, Odem Arcanum, MU steigern stehen drin")
	_expect(not by_number.call(53) and not by_number.call(29) and not by_number.call(28),
		"Ignifaxius (Kampf), Motoricus und Foramen (nur Ereignisse) fehlen")
	_expect(not Database.spell_description(33).is_empty(), "Beschreibung als Tooltip vorhanden")


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
