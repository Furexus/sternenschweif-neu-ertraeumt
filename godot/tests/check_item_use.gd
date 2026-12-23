extends Node
## Prüfung von „Gegenstand benutzen“ (`GameState.rules.items`, G2.6) gegen `item_effect` und seine
## Handler (`docs/regeln/USE_BEDINGUNGEN.md` „Benutzen nach DSA2“): Vorprüfungen und Anwendungen,
## Trinken oder Benutzen, Waffengift, Gift auf einen Helden, Rezepte, Dokumente, Fackel, Licht und
## Abbrennen, Rezeptbuch, Schlüsselbund (mit A15) und Türen, Heidekraut, Schleifstein, Anschauen.
## Die Fenster beantwortet ein Double. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckItemUse.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _windows := Windows.new()
var _items: ItemsDSA2


## Beantwortet die Fenster: `choices` bzw. `answers` der Reihe nach (dann 0 bzw. ja), merkt sich
## alle Texte
class Windows:
	var texts: Array[String] = []
	var options: Array = []
	var choices: Array[int] = []
	var answers: Array[bool] = []

	var documents := 0

	func message(text: String) -> void:
		texts.append(text)

	func document(_image: Texture2D) -> void:
		documents += 1

	func confirm(text: String) -> bool:
		texts.append(text)
		return answers.pop_front() if not answers.is_empty() else true

	func choose(title: String, offered: Array) -> int:
		texts.append(title)
		options.append_array(offered)
		return choices.pop_front() if not choices.is_empty() else 0


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_items = GameState.rules.items
	GameState.rules.dice.set_seed(3)
	GameState.new_game()
	await _check_basics()
	await _check_poisons()
	await _check_texts()
	await _check_light()
	await _check_recipes()
	await _check_keyring()
	await _check_misc()
	_check_forum_fixes()
	_check_examine_state()
	_check_crescent_amulet()
	_check_praios_amulet()
	await _check_power_belt()
	await _check_simple_tools()
	_check_item_hints()
	_check_god_favour()
	_check_forum_e_items()
	await _check_documents()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Mondsichelamulett (A78, Forum B-07): am Hals MR +1, Hexen und Druiden AE-Maximum +5; Beschreibung beim Ansehen
func _check_crescent_amulet() -> void:
	print("Mondsichelamulett")
	var saved := Settings.rules.crescent_amulet_without_effect
	var hero := _hero()
	hero.hero_class = Hero.HeroClass.WITCH
	hero.max_astral = 20
	hero.astral_energy = 20
	var mr := hero.total_magic_resistance()
	var amulet := Database.item(Hero.CRESCENT_AMULET)
	Settings.rules.crescent_amulet_without_effect = true
	hero.set_slot("07_NeckSlot", amulet)
	_expect(hero.total_magic_resistance() == mr and hero.max_astral == 20, "A78 DSA2: ohne Wirkung")
	hero.set_slot("07_NeckSlot", null)
	Settings.rules.crescent_amulet_without_effect = false
	_give(hero, Hero.CRESCENT_AMULET, 1)
	_expect(hero.total_magic_resistance() == mr and hero.max_astral == 20, "A78 modern: im Rucksack ohne Wirkung")
	hero.set_slot(hero.slot_of(Hero.CRESCENT_AMULET), null)
	hero.set_slot("07_NeckSlot", amulet)
	_expect(hero.total_magic_resistance() == mr + 1 and hero.max_astral == 25 and hero.astral_energy == 20,
		"A78 modern: getragen MR +1, Hexe AE-Maximum +5")
	hero.astral_energy = 25
	hero.set_slot("07_NeckSlot", null)
	_expect(hero.total_magic_resistance() == mr and hero.max_astral == 20 and hero.astral_energy == 20,
		"A78: abgelegt wieder MR und AE-Maximum wie vorher (AE höchstens das Maximum)")
	var mage := _hero("CALDRIN")
	var astral := mage.max_astral
	mage.set_slot("07_NeckSlot", amulet)
	_expect(mage.max_astral == astral and mage.crescent_astral == 0, "A78: Magier bekommt keine AE")
	_expect(_items.examine(mage, amulet).contains("Satinav") and _items.examine(mage, amulet).contains("MR +1"),
		"Beschreibung beim Ansehen, mit Wirkung")
	Settings.rules.crescent_amulet_without_effect = true
	_expect(_items.examine(mage, amulet).contains("Satinav") and not _items.examine(mage, amulet).contains("MR +1"),
		"Beschreibung auch ohne Wirkung, ohne Werte")
	Settings.rules.crescent_amulet_without_effect = saved


## Praios-Amulett (A97, T-12): am Hals MU +1, abgelegt oder im Rucksack nicht; A97 an (wie im Original) ohne Bonus
func _check_praios_amulet() -> void:
	print("Praios-Amulett")
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var hero := _hero()
	var mu := hero.attribute("MU")
	var amulet := Database.item(Hero.PRAIOS_AMULET)
	hero.set_slot(Hero.PRAIOS_AMULET_SLOT, amulet)
	_expect(hero.attribute("MU") == mu + 1, "am Hals MU +1")
	hero.set_slot(Hero.PRAIOS_AMULET_SLOT, null)
	hero.set_slot("InventorySlot_15", amulet)
	_expect(hero.attribute("MU") == mu, "im Rucksack kein Bonus")
	hero.set_slot(Hero.PRAIOS_AMULET_SLOT, amulet)
	Settings.rules.no_extra_probes = true
	hero.update_praios_amulet()
	_expect(hero.attribute("MU") == mu, "A97 an: kein Bonus")
	hero.set_slot(Hero.PRAIOS_AMULET_SLOT, null)
	hero.set_slot("InventorySlot_15", null)
	Settings.rules.no_extra_probes = saved
	hero.update_praios_amulet()
	_expect(hero.attribute("MU") == mu and hero.praios_amulet_mu == 0, "abgelegt wieder wie vorher")
	# Armreif des Sterndeuters (eigener Gegenstand 404): an einem Handgelenk KL +1, auch mit zweien nur einmal
	Settings.rules.no_extra_probes = false
	var kl := hero.attribute("KL")
	var bracelet := Database.item(Hero.STAR_BRACELET)
	_expect(bracelet != null and bracelet.magic, "Armreif des Sterndeuters (404) vorhanden")
	hero.set_slot(Hero.STAR_BRACELET_SLOTS[1], bracelet)
	_expect(hero.attribute("KL") == kl + 1, "Armreif links: KL +1")
	hero.set_slot(Hero.STAR_BRACELET_SLOTS[0], bracelet.duplicate())
	_expect(hero.attribute("KL") == kl + 1, "zwei Armreifen: weiterhin KL +1")
	Settings.rules.no_extra_probes = true
	hero.update_star_bracelet()
	_expect(hero.attribute("KL") == kl, "Armreif mit A97 an: kein Bonus")
	hero.set_slot(Hero.STAR_BRACELET_SLOTS[0], null)
	hero.set_slot(Hero.STAR_BRACELET_SLOTS[1], null)
	Settings.rules.no_extra_probes = saved
	hero.update_star_bracelet()
	_expect(hero.attribute("KL") == kl and hero.star_bracelet_kl == 0, "Armreifen abgelegt: KL wie vorher")
	# Magischer Schmuck 406–410: am Hals je eine Eigenschaft +1, im Rucksack und mit A97 an nichts
	for index: int in Hero.ATTRIBUTE_JEWELLERY:
		var key := Hero.ATTRIBUTE_JEWELLERY[index]
		var jewel := Database.item(index)
		var before := hero.attribute(key)
		Settings.rules.no_extra_probes = false
		_expect(jewel != null and jewel.magic and jewel.icon != null and jewel.fits_body_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT)
			and not jewel.fits_body_slot("02_WristRSlot"), "Schmuck %d vorhanden, passt nur an den Hals" % index)
		hero.set_slot("InventorySlot_15", jewel)
		_expect(hero.attribute(key) == before, "%s im Rucksack: kein Bonus" % jewel.item_name)
		hero.set_slot("InventorySlot_15", null)
		hero.set_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT, jewel)
		_expect(hero.attribute(key) == before + 1, "%s am Hals: %s +1" % [jewel.item_name, key])
		var copy := Hero.new()
		SaveCodec.decode_into(copy, SaveCodec.encode_object(hero))
		copy.update_attribute_jewellery()
		_expect(copy.attribute(key) == before + 1, "nach dem Laden weiterhin nur +1")
		Settings.rules.no_extra_probes = true
		hero.update_attribute_jewellery()
		_expect(hero.attribute(key) == before, "A97 an: kein Bonus")
		Settings.rules.no_extra_probes = false
		hero.update_attribute_jewellery()
		hero.set_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT, null)
		_expect(hero.attribute(key) == before and hero.jewellery_attribute.is_empty(), "abgelegt wie vorher")
	hero.set_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT, Database.item(406))
	hero.set_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT, Database.item(409))
	_expect(hero.jewellery_attribute == "KK", "ausgetauscht: nur das getragene Stück zählt")
	hero.set_slot(Hero.ATTRIBUTE_JEWELLERY_SLOT, null)
	Settings.rules.no_extra_probes = saved


## Kraftgürtel (A86, Forum E-01): DSA2 dauerhaft KK +5; modern erst nach dem Aktivieren, bis zum Kampfende, fünfmal
func _check_power_belt() -> void:
	print("Kraftgürtel")
	var saved := Settings.rules.power_belt_permanent
	var hero := _hero()
	var kk := hero.attribute_mods.get("KK", 0) as int
	Settings.rules.power_belt_permanent = true
	hero.set_slot("14_BellySlot", Database.item(Hero.POWER_BELT))
	hero.update_power_belt()
	_expect(hero.attribute_mods.get("KK", 0) == kk + 5, "A86 DSA2: angelegt KK +5")
	Settings.rules.power_belt_permanent = false
	hero.update_power_belt()
	_expect(hero.attribute_mods.get("KK", 0) == kk, "A86 modern: angelegt ohne Aktivierung kein Bonus")
	_expect(_items.examine(hero, hero.item_at("14_BellySlot")).contains("(noch 5 Mal)"), "Ansehen: noch 5 Mal")
	await _use(hero, "14_BellySlot", "", true)
	_expect(hero.attribute_mods.get("KK", 0) == kk and not hero.power_belt_active, "im Kampf nicht aktivierbar")
	await _use(hero, "14_BellySlot")
	_expect(hero.attribute_mods.get("KK", 0) == kk + 5 and hero.power_belt_active
			and hero.item_at("14_BellySlot").activations_used == 1, "aktiviert: KK +5")
	await _use(hero, "14_BellySlot")
	_expect(hero.item_at("14_BellySlot").activations_used == 1, "zweimal aktivieren zählt nicht")
	hero.end_power_belt()
	_expect(hero.attribute_mods.get("KK", 0) == kk and not hero.power_belt_active, "nach dem Kampf vorbei")
	for i in 4:
		await _use(hero, "14_BellySlot")
		hero.end_power_belt()
	_expect(hero.item_at("14_BellySlot").activations_used == 5, "fünf Aktivierungen")
	await _use(hero, "14_BellySlot")
	_expect(not hero.power_belt_active and hero.attribute_mods.get("KK", 0) == kk, "danach erschöpft")
	_expect(Database.item(Hero.POWER_BELT).activations_used == 0, "die Vorlage bleibt unverbraucht")
	Settings.rules.power_belt_permanent = true
	hero.update_power_belt()
	_expect(hero.attribute_mods.get("KK", 0) == kk + 5, "A86 zurück auf DSA2: wieder dauerhaft")
	hero.set_slot("14_BellySlot", null)
	_expect(hero.attribute_mods.get("KK", 0) == kk, "abgelegt: kein Bonus")
	Settings.rules.power_belt_permanent = saved


## Einfache Gegenstände mit Nutzen (A97): Wurfhaken mit Seil, Trinkhorn, Messingspiegel
func _check_simple_tools() -> void:
	print("Wurfhaken, Trinkhorn, Messingspiegel")
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var hero := _hero()
	var slot_a := "InventorySlot_15"
	var slot_b := "InventorySlot_14"
	hero.set_slot(slot_a, null)
	hero.set_slot(slot_b, null)
	var climbing := hero.skill("Klettern")
	var drinking := hero.skill("Zechen")
	hero.set_slot(slot_a, Database.item(Hero.GRAPPLING_HOOK))
	hero.set_slot(slot_b, Database.item(Hero.ROPE))
	_expect(hero.has_grappling_hook() and hero.skill("Klettern") == climbing + 3, "Wurfhaken mit Seil: Klettern +3")
	Settings.rules.no_extra_probes = true
	_expect(hero.skill("Klettern") == climbing, "A97 DSA2: kein Bonus")
	Settings.rules.no_extra_probes = false
	hero.set_slot(slot_b, null)
	hero.set_slot(slot_a, Database.item(Hero.DRINKING_HORN))
	_expect(hero.skill("Zechen") == drinking + 2, "Trinkhorn: Zechen +2")
	hero.set_slot(slot_a, Database.item(ItemsDSA2.MIRROR))
	var charisma := hero.attribute("CH")
	var charm := hero.skill("Betoeren")
	_expect(_items.groom(hero, true) != "" and hero.attribute("CH") == charisma, "Messingspiegel im Kampf: nichts")
	_items.groom(hero)
	_items.groom(hero)
	_expect(hero.attribute("CH") == charisma + 1 and hero.skill("Betoeren") == charm + 1, "Messingspiegel: CH +1, Betören +1, nicht doppelt")
	var messages: Array[String] = []
	GameState.rules.conditions.elapse_time(hero, 3600, messages)
	_expect(hero.attribute("CH") == charisma and hero.skill("Betoeren") == charm + 1, "nach einer Stunde nur noch Betören")
	GameState.rules.conditions.elapse_time(hero, 5 * 3600, messages)
	_expect(hero.skill("Betoeren") == charm, "nach sechs Stunden vorbei")
	hero.set_slot(slot_a, null)
	Settings.rules.no_extra_probes = saved


## Hinweise beim Ansehen (A85, Forum D-15)
func _check_item_hints() -> void:
	print("Hinweise beim Ansehen")
	var saved := Settings.rules.item_purpose_hidden
	var hero := _hero()
	var powder := Database.item(315)
	var hint := I18n.t(ItemHints.HINTS[315])
	Settings.rules.item_purpose_hidden = false
	_expect(_items.examine(hero, powder).contains(hint), "A85 modern: Feuerpulver mit Hinweis")
	Settings.rules.item_purpose_hidden = true
	_expect(not _items.examine(hero, powder).contains(hint), "A85 DSA2: ohne Hinweis")
	for index: int in ItemHints.HINTS:
		_expect(Database.item(index) != null, "Hinweis für vorhandenen Gegenstand %d" % index)
	_check_magic_effects()
	Settings.rules.item_purpose_hidden = saved


## Wirkung erkannter Zaubergegenstände (A87, Forum D-20, E-15): vorher Aussehen (A85), danach Wirkung
func _check_magic_effects() -> void:
	var saved := Settings.rules.magic_effect_hidden
	var hero := _hero()
	var ring := Database.item(220).duplicate() as Item
	var look := I18n.t(ItemHints.HINTS[220])
	var effect := I18n.t(ItemHints.WORN_EFFECTS[220])
	Settings.rules.item_purpose_hidden = false
	Settings.rules.magic_effect_hidden = false
	var text := _items.examine(hero, ring)
	_expect(text.contains(look) and not text.contains(effect), "A87 modern, nicht erkannt: nur das Aussehen")
	ring.magic_known = true
	_expect(_items.examine(hero, ring).contains(look), "A87 modern, nur als magisch erkannt (Odem): noch das Aussehen")
	_expect(not MagicDSA2.reveals_effect(ring, 4) and MagicDSA2.reveals_effect(ring, 5), "Analüs ab 5 Punkten")
	ring.effect_known = true
	text = _items.examine(hero, ring)
	_expect(text.contains(effect) and not text.contains(look), "A87 modern, erkannt: die Wirkung statt des Aussehens")
	Settings.rules.magic_effect_hidden = true
	text = _items.examine(hero, ring)
	_expect(not text.contains(effect) and text.contains(look), "A87 DSA2: auch erkannt keine Wirkung")
	Settings.rules.magic_effect_hidden = false
	var weapon := Database.item(298).duplicate() as Weapon
	weapon.magic = true
	weapon.effect_known = true
	_expect(ItemHints.effect(weapon).contains(I18n.t("Sie ist unzerbrechlich.")), "erkannte magische Waffe: unzerbrechlich")
	for index: int in ItemHints.EFFECTS:
		var item := Database.item(index)
		_expect(item != null and (MagicDSA2.ANALYSIS.has(index) or MagicDSA2.OWN_ANALYSIS.has(index)),
				"Wirkung für Gegenstand %d, den Analüs kennt" % index)
	# eigene Gegenstände (A97, T-13): geladen aus GameContent.own_items_dir, magisch, Analüs erkennt die Wirkung
	var rapier := Database.item(400) as Weapon
	var axe := Database.item(401) as Weapon
	_expect(rapier != null and rapier.magic and rapier.damage_bonus == 5 and rapier.item_name == I18n.t(OwnItemTexts.TEXT_RAPIER)
			and axe != null and axe.magic and axe.attack_mod == 0 and axe.parry_mod == -3, "eigene Zauberwaffen 400 und 401")
	_expect(MagicDSA2.reveals_effect(rapier, 3) and not MagicDSA2.reveals_effect(axe, 3), "Analüs: Punkte der eigenen Waffen")
	Settings.rules.magic_effect_hidden = saved


## A89–A92 (Forum E-09, E-10, E-15): Klarum Purum nach Giftstufe, Elixierpreis, Druide im Lager und mit dem
## Vulkanglasdolch, Gegenstände mit Analüs-Wirkung (Zwergengoldschlüssel, rotes Amulett, Hinweistexte)
func _check_forum_e_items() -> void:
	print("Forum E-09, E-10, E-15 (A89–A92)")
	var rules := Settings.rules
	var saved := [rules.healing_arts_original, rules.druid_original, rules.analysis_items_without_effect]
	GameState.new_game()
	var hero := _hero()
	# A89 Klarum Purum und Elixier
	rules.healing_arts_original = false
	_expect(MagicDSA2.poison_cure_handicap(hero) == 0, "A89: ohne Gift keine Erschwernis")
	GameState.rules.conditions.poison(hero, Hero.Poison.KUKRIS)
	GameState.rules.conditions.poison(hero, Hero.Poison.FEAR)
	_expect(MagicDSA2.poison_cure_handicap(hero) == 12, "A89 modern: Kukris und Angstgift erschweren um 12")
	rules.healing_arts_original = true
	_expect(MagicDSA2.poison_cure_handicap(hero) == 0, "A89 DSA2: keine Erschwernis")
	hero.poisons.clear()
	var elixir := Database.item(TradeDSA2.ANTI_DISEASE_ELIXIR)
	_expect(GameState.rules.trade.list_price(elixir) == 10, "A89 DSA2: Elixier 10 D")
	rules.healing_arts_original = false
	_expect(GameState.rules.trade.list_price(elixir) == 30, "A89 modern: Elixier 30 D")
	# A90 Druide
	hero.hero_class = Hero.HeroClass.DRUID
	hero.max_astral = maxi(hero.max_astral, 30)
	hero.astral_energy = 0
	var messages: Array[String] = []
	rules.druid_original = false
	GameState.rules.rest.druid_nature(hero, messages)
	_expect(hero.astral_energy >= 2 and hero.astral_energy <= 4 and messages.size() == 1, "A90 modern: W3 + 1 AE im Freien")
	rules.druid_original = true
	hero.astral_energy = 0
	GameState.rules.rest.druid_nature(hero, messages)
	_expect(hero.astral_energy == 0, "A90 DSA2: keine AE aus der Natur")
	var dagger := Database.item(Hero.VOLCANIC_GLASS_DAGGER).duplicate() as Weapon
	hero.set_slot(Hero.RIGHT_HAND_SLOT, dagger)
	var attack_original := hero.ready_attack()
	var parry_original := hero.ready_parry()
	rules.druid_original = false
	_expect(hero.druid_dagger_bonus() == 1 and hero.ready_attack() == attack_original + 1
			and hero.ready_parry() == parry_original + 1, "A90 modern: Ritualdolch AT und PA +1")
	# A100 (PT45): Dolch und Sichel für Druiden nur modern, andere Verbote bleiben
	var blades_saved := rules.druid_no_blades
	rules.druid_no_blades = true
	var dsa2_blocked := not hero.can_use_item(Database.item(14)) and not hero.can_use_item(Database.item(99))
	rules.druid_no_blades = false
	_expect(dsa2_blocked and hero.can_use_item(Database.item(14)) and hero.can_use_item(Database.item(99))
			and hero.can_use_item(Database.item(161)) and not hero.can_use_item(Database.item(1)),
		"A100: Dolch und Sichel für Druiden nur modern, Schwert bleibt verboten")
	rules.druid_no_blades = blades_saved
	# Grundart (20.12.2026): Magischer Rapier und Magische Streitaxt haben die Verbote von Rapier und Streitaxt,
	# auch als gespeicherte Kopie ohne das Feld
	var rapier := Database.item(400)
	var axe := Database.item(401).duplicate() as Item
	axe.base_item = -1
	var allowed := {}
	for id in [Hero.HeroClass.MAGE, Hero.HeroClass.JESTER, Hero.HeroClass.WARRIOR]:
		hero.hero_class = id
		allowed[id] = [hero.can_use_item(rapier), hero.can_use_item(axe)]
	_expect(allowed[Hero.HeroClass.MAGE] == [false, false] and allowed[Hero.HeroClass.JESTER] == [true, false]
			and allowed[Hero.HeroClass.WARRIOR] == [true, true],
		"Grundart: Magier weder Rapier noch Axt, Gaukler nur Rapier, Krieger beide (%s)" % allowed)
	hero.hero_class = Hero.HeroClass.WARRIOR
	_expect(hero.druid_dagger_bonus() == 0, "A90 modern: nur in der Hand eines Druiden")
	hero.set_slot(Hero.RIGHT_HAND_SLOT, null)
	# A92 Gegenstände
	var door := Door.new()
	door.keys.clear()
	_give(hero, DoorLock.DWARF_GOLD_KEY)
	rules.analysis_items_without_effect = true
	_expect(DoorLock.key_holder(door, [hero]) == null, "A92 DSA2: Zwergengoldschlüssel öffnet nichts")
	rules.analysis_items_without_effect = false
	_expect(DoorLock.key_holder(door, [hero]) == hero, "A92 modern: Zwergengoldschlüssel öffnet jede Tür")
	door.free()
	_give(hero, FightHeroSlot.FIRE_WARD_AMULET)
	_expect(not hero.has_promised_item(FightHeroSlot.FIRE_WARD_AMULET), "A116 modern: rotes Amulett im Rucksack wirkt nicht")
	rules.jewellery_works_in_pack = true
	_expect(hero.has_promised_item(FightHeroSlot.FIRE_WARD_AMULET), "A92 modern, A116 DSA2: rotes Amulett wirkt im Rucksack")
	rules.analysis_items_without_effect = true
	_expect(not hero.has_promised_item(FightHeroSlot.FIRE_WARD_AMULET), "A92 DSA2: rotes Amulett wirkt nicht")
	rules.magic_effect_hidden = false
	for index: int in ItemHints.PROMISED_EFFECTS:
		var item := Database.item(index).duplicate() as Item
		item.effect_known = true
		_expect(MagicDSA2.ANALYSIS.has(index), "A92: Analüs kennt Gegenstand %d" % index)
		rules.analysis_items_without_effect = true
		var hidden := ItemHints.effect(item)
		rules.analysis_items_without_effect = false
		_expect(not hidden.contains(I18n.t(ItemHints.PROMISED_EFFECTS[index]))
				and ItemHints.effect(item).contains(I18n.t(ItemHints.PROMISED_EFFECTS[index])), "A92: Wirkungstext %d" % index)
	rules.jewellery_works_in_pack = false
	rules.healing_arts_original = saved[0]
	rules.druid_original = saved[1]
	rules.analysis_items_without_effect = saved[2]


## Gunst der Götter im Tempelgespräch (A84, Forum D-15): Stufen und Text
func _check_god_favour() -> void:
	print("Gunst der Götter")
	_expect(GodFavourText.step(-5000) == 0 and GodFavourText.step(-1) == 2 and GodFavourText.step(0) == 3
			and GodFavourText.step(49) == 3 and GodFavourText.step(50) == 4 and GodFavourText.step(5000) == 7,
			"Stufen der Gunst")
	GameState.world.god_favour[9] = 600
	_expect(GodFavourText.describe(9).contains(GameState.god_name(9)) and GodFavourText.describe(9).contains("große Stücke"),
			"Beschreibung mit dem Gott des Tempels")
	GameState.world.god_favour[9] = 0
	var temple := TempleData.new()
	temple.index = 2
	var id := BuildingTalk.dialog_id(BuildingTalk.dialog_number(BuildingEntrance.Type.TEMPLE, temple))
	var runner := DialogRunner.new(DialogRunner.find_file(id), id)
	var saved := Settings.rules.god_favour_hidden
	Settings.rules.god_favour_hidden = false
	_expect(runner.menu_entries({}).all(func(e: Dictionary) -> bool: return e.id != DialogRunner.GOD_FAVOUR_TOPIC),
			"außerhalb eines Tempels kein Stichwort Gunst")
	runner.temple_god = 9
	var entries := runner.menu_entries({})
	_expect(entries.any(func(e: Dictionary) -> bool:
			return e.id == DialogRunner.GOD_FAVOUR_TOPIC and e.text == I18n.t("Gunst von %s") % GameState.god_name(9)),
			"A84 modern: Stichwort „Gunst von Phex“ im Tempel (%s)" % id)
	Settings.rules.god_favour_hidden = true
	_expect(runner.menu_entries({}).all(func(e: Dictionary) -> bool: return e.id != DialogRunner.GOD_FAVOUR_TOPIC),
			"A84 DSA2: kein Stichwort Gunst")
	Settings.rules.god_favour_hidden = saved


## Held ohne Gepäck, in Gruppe 1
func _hero(file := "TJALF") -> Hero:
	var hero := GameState.load_hero(HEROES + file + ".tres")
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	GameState.add_hero(hero, 0)
	return hero


## Gegenstand in den Rucksack, mit den Anwendungen eines neuen Exemplars; liefert den Platz
func _give(hero: Hero, item_index: int, count := -1) -> String:
	var item := Database.item(item_index)
	hero.add_to_backpack(item, count if count >= 0 else _items.initial_count(item))
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == item:
			return slot_name
	return ""


func _use(hero: Hero, slot_name: String, target := "", in_fight := false) -> void:
	_windows.texts.clear()
	_windows.options.clear()
	await _items.use(hero, slot_name, target, _windows, in_fight)
	for text in _windows.texts:
		print("  | ", text.replace("\n", " / "))


## Kam der USE-Text `index` (Platzhalter passen auf alles)?
func _said(index: int, file := "USE") -> bool:
	var parts := NltTexts.text(file, index).replace("^", NltTexts.NO_BREAK_SPACE).split("%")
	var tail := parts[-1].substr(1) if parts.size() > 1 else parts[-1]
	return _windows.texts.any(func(text: String) -> bool:
		return text.begins_with(parts[0]) and text.ends_with(tail))


## G20.1c: Gepäck-Boni (blaues Amulett MR +5, Sichel Pflanzenkunde +3, Kristallkugel Gefahrensinn +2, je Stück, auch
## angelegt), MR-Kräuter (A52), Ruß nach der Rast mit Wasser (A51)
func _check_forum_fixes() -> void:
	print("Forum-Fehler G20.1c")
	var hero := _hero()
	var mr := hero.total_magic_resistance()
	var plants := hero.skill("Pflanzenkunde")
	var danger := hero.skill("Gefahrensinn")
	_give(hero, 163, 1)
	_give(hero, 163, 1)
	_give(hero, 161, 1)
	_give(hero, 70, 1)
	Settings.rules.jewellery_works_in_pack = true
	_expect(hero.total_magic_resistance() == mr + 10 and hero.skill("Pflanzenkunde") == plants + 3
		and hero.skill("Gefahrensinn") == danger + 2, "Gepäck: zwei blaue Amulette MR +10, Sichel +3, Kristallkugel +2 (A116 DSA2)")
	Settings.rules.jewellery_works_in_pack = false
	_expect(hero.total_magic_resistance() == mr and hero.skill("Pflanzenkunde") == plants + 3,
		"A116 modern: Amulette im Rucksack ohne Wirkung, Sichel wirkt weiter")
	for slot_name in Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	_expect(hero.total_magic_resistance() == mr and hero.skill("Pflanzenkunde") == plants, "abgegeben: Boni weg")
	# MR-Kräuter: DSA2 zählen zwei Menchal zusammen (+4), modern nur einer (+2), die zweite Einnahme verlängert
	var saved := Settings.rules.mr_herbs_stack
	var gains: Array[int] = []
	for stack: bool in [true, false]:
		Settings.rules.mr_herbs_stack = stack
		var eater := _hero("TJALF")
		var before := eater.total_magic_resistance()
		for i in 2:
			var slot := _give(eater, 125, 1)
			GameState.rules.items.consume(eater, slot)
		gains.append(eater.total_magic_resistance() - before)
	Settings.rules.mr_herbs_stack = saved
	_expect(gains == [4, 2], "Menchal zweimal: DSA2 +4, modern +2 (%s)" % [gains])
	# Ruß: modern bei der Rast mit Wasser ab (CH +2 zurück), ohne Wasser bleibt er, DSA2 bleibt er
	var saved_soot := Settings.rules.soot_stays
	var washed: Array[bool] = []
	for case: Array in [[false, true], [false, false], [true, true]]:
		Settings.rules.soot_stays = case[0]
		var sooty := _hero("TJALF")
		sooty.event_states[&"sooty"] = 1
		GameState.rules.conditions.change_attribute(sooty, "CH", -2, [])
		var heroes: Array[Hero] = [sooty]
		var messages: Array[String] = []
		(GameState.rules.rest as RestDSA2).wash_soot(heroes, case[1], messages)
		washed.append(not sooty.event_states.has(&"sooty"))
	Settings.rules.soot_stays = saved_soot
	_expect(washed == [true, false, false], "Ruß: modern mit Wasser ab, ohne Wasser nicht, DSA2 nicht (%s)" % [washed])


func _check_basics() -> void:
	print("Vorprüfungen und Anwendungen")
	GameState.new_game()
	var hero := _hero()
	_expect(_items.initial_count(Database.item(36)) == 10 and _items.initial_count(Database.item(165)) == 5
			and _items.initial_count(Database.item(1)) == 1, "Anwendungen: Schreibzeug 10, Ring rot 5")
	await _use(hero, _give(hero, 1))
	_expect(_said(1), "Schwert: USE 1 „kann nicht benutzt werden“")
	var paper := _give(hero, 314, 0)
	await _use(hero, paper)
	_expect(_said(2), "keine Anwendung mehr: USE 2")
	hero.asleep = true
	await _use(hero, paper)
	hero.asleep = false
	_expect(_said(95), "schläft: USE 95")
	await _use(hero, _give(hero, 171))
	_expect(_said(21), "Stirnreif außerhalb des Kampfs: USE 21")


func _check_poisons() -> void:
	print("Gifte")
	GameState.new_game()
	var hero := _hero()
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(1))
	var poison := _give(hero, 55)
	_windows.choices.assign([1])
	await _use(hero, poison)
	var sword := hero.item_at(FightHeroSlot.RIGHT_HAND) as Weapon
	_expect(_said(85) and sword.poison_type == 1 and sword.poison_doses == 5
			and hero.item_at(poison).item_index == ConsumeDSA2.GLASS_BOTTLE and _said(19),
			"Trinken oder Benutzen → Benutzen: Schwert 5 Dosen, Glasflasche auf dem Platz")
	_expect(Database.item(1).poison_type == 0, "die Vorlage bleibt unvergiftet")
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(10), 30)
	await _use(hero, _give(hero, 166))
	var arrows := hero.item_at(FightHeroSlot.RIGHT_HAND) as Weapon
	_expect(arrows.poison_type == 10 and arrows.poison_doses == 10 and _said(90), "30 Pfeile: 10 Dosen, Plural")
	await _use(hero, _give(hero, 166))
	arrows = hero.item_at(FightHeroSlot.RIGHT_HAND) as Weapon
	_expect(arrows.poison_doses == 20 and hero.has_item(ConsumeDSA2.BRONZE_BOTTLE), "dasselbe Gift: 10 + 10, Bronzeflasche")
	hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(9))
	_windows.choices.assign([1])
	await _use(hero, _give(hero, 57))
	_expect(_said(20), "Bogen lässt sich nicht vergiften: USE 20")

	var mate := _hero("CALDRIN")
	var life := mate.life
	_windows.choices.assign([1])
	await _use(hero, _give(hero, 59))
	_expect(_said(75) and _said(76) and mate.active_poison() == Hero.Poison.GOLD_PASTE and mate.life < life
			and hero.has_item(ConsumeDSA2.GLASS_BOTTLE), "Goldleim auf den Gefährten: Gift, Schaden, Glasflasche")
	var astral := mate.astral_energy
	_windows.choices.assign([1])
	await _use(hero, _give(hero, 143))
	_expect(_said(78) and mate.astral_energy < astral, "Bannstaub senkt die AE des Magiers")
	_windows.choices.assign([0])
	await _use(hero, _give(hero, 143))
	_expect(_said(79), "Bannstaub auf den Krieger: USE 79")


func _check_texts() -> void:
	print("Rezepte, Dokumente, Buch")
	GameState.new_game()
	var hero := _hero()
	await _use(hero, _give(hero, 167))
	_expect(_said(17) and _windows.texts[0].contains(NltTexts.text("USE", 4).left(10)), "Rezept: USE 17 mit dem Erzeugnis")
	await _use(hero, _give(hero, 314))
	_expect(_said(115) and _said(118) and GameState.world.flag(&"binge7_parchment_read") == 1,
			"Pergamente: vier Seiten, Merker")
	await _use(hero, _give(hero, 190))
	_expect(_said(18), "übriges Dokument: USE 18")
	var rune := _give(hero, 299)
	_items.own(hero, rune).undeciphered = true
	var before := World.clock.now()
	GameState.rules.dice.forced.assign([1, 1, 1])
	await _use(hero, rune)
	_expect(_said(107) and World.clock.now() - before == 1800 and _said(108) and _said(106)
			and not hero.item_at(rune).undeciphered and GameState.world.flag(_items.RUNE_FLAG) == 1,
			"Runendokument entziffert: 30 Minuten, Übersetzung")
	_expect(not Database.item(299).undeciphered, "die Vorlage bleibt unberührt")
	# Dokument des Bannstrahlordens: verwischte Seite mit dem Rezept für Miasthmaticum (A97, T-34)
	var saved_probes := Settings.rules.no_extra_probes
	GameState.world.set_flag(ItemsDSA2.FADED_FLAG, 0)
	var reader := _hero("CALDRIN")
	var paper := _give(reader, ItemsDSA2.FADED_DOCUMENT)
	var recipe := func() -> bool: return not reader.slot_of(ItemsDSA2.FADED_RECIPE).is_empty()
	var asked := func() -> bool: return _windows.texts.any(func(text: String) -> bool: return text.contains(reader.character_name))
	Settings.rules.no_extra_probes = true
	_windows.texts.clear()
	await _use(reader, paper)
	_expect(not asked.call() and not recipe.call(), "Bannstrahler-Dokument mit A97 DSA2: keine weitere Seite")
	Settings.rules.no_extra_probes = false
	var points := reader.adventure_points
	before = World.clock.now()
	GameState.rules.dice.forced.assign([20, 20, 20])
	await _use(reader, paper)
	_expect(not recipe.call() and World.clock.now() - before == 1800 and not GameState.world.is_set(ItemsDSA2.FADED_FLAG),
			"verwischte Seite, Lesen misslungen: 30 Minuten, später noch einmal")
	GameState.rules.dice.forced.assign([1, 1, 1])
	await _use(reader, paper)
	_expect(recipe.call() and reader.adventure_points == points + ItemsDSA2.FADED_AP and GameState.world.is_set(ItemsDSA2.FADED_FLAG),
			"Lesen gelungen: Rezept für Miasthmaticum, 10 AP")
	before = World.clock.now()
	await _use(reader, paper)
	_expect(World.clock.now() == before and reader.adventure_points == points + ItemsDSA2.FADED_AP, "danach nicht noch einmal")
	Settings.rules.no_extra_probes = saved_probes
	var npc := _hero("CALDRIN")
	npc.npc_id = ItemsDSA2.TRANSLATOR_NPC
	await _use(npc, _give(npc, 297))
	_expect(_said(125), "der Vinsalter liest nicht umsonst")
	var mage := _hero("CALDRIN")
	var heptagon: int = mage.spells.get("Heptagon", 0)
	var book := _give(mage, 246)
	await _use(mage, book)
	_expect(_said(22) and mage.spells["Heptagon"] == heptagon + 2 and mage.item_at(book) == null, "Buch 246: Heptagon +2")


func _check_light() -> void:
	print("Licht")
	GameState.new_game()
	var hero := _hero()
	var torch := _give(hero, ItemsDSA2.TORCH)
	await _use(hero, torch)
	_expect(_said(25), "ohne Zunderkästchen: USE 25")
	_give(hero, ItemsDSA2.TINDERBOX)
	await _use(hero, torch)
	_expect(_said(27) and hero.item_at(torch).item_index == ItemsDSA2.BURNING_TORCH
			and hero.item_at(torch).burn_quarters == 10, "Fackel brennt 10 Viertelstunden")
	var lantern := _give(hero, ItemsDSA2.LANTERN)
	await _use(hero, lantern)
	_expect(_said(24), "Laterne ohne Öl: USE 24")
	var oil := _give(hero, ItemsDSA2.OIL)
	await _use(hero, lantern)
	_expect(_said(23) and hero.item_at(lantern).item_index == ItemsDSA2.BURNING_LANTERN
			and hero.item_at(lantern).burn_quarters == 100 and hero.item_at(oil).item_index == ItemsDSA2.BRONZE_BOTTLE,
			"Laterne mit Öl: 100 Viertelstunden, Bronzeflasche")
	var hero2 := _hero("YAZINDA")
	_give(hero2, ItemsDSA2.TINDERBOX)
	_give(hero2, ItemsDSA2.LANTERN)
	_give(hero2, ItemsDSA2.OIL)
	await _use(hero2, _hero_slot(hero2, ItemsDSA2.TINDERBOX))
	_expect(_said(29), "Zunderkästchen allein findet die unangezündete Laterne nicht (USE 29)")
	World.clock.advance(9 * 900)
	_expect(hero.item_at(torch).burn_quarters == 1 and hero.item_at(lantern).burn_quarters == 91,
			"nach 9 Viertelstunden: Fackel 1, Laterne 91")
	World.clock.advance(900)
	_expect(hero.item_at(torch) == null and hero.item_at(lantern).item_index == ItemsDSA2.BURNING_LANTERN,
			"die Fackel ist abgebrannt")
	World.clock.advance(91 * 900)
	_expect(hero.item_at(lantern).item_index == ItemsDSA2.LANTERN, "die Laterne ist aus")
	var hylailer := _give(hero, 239)
	var burning := _give(hero, ItemsDSA2.BURNING_TORCH)
	var life := hero.life
	await _use(hero, burning, hylailer)
	_expect(_said(65) and hero.life < life and hero.item_at(hylailer) == null, "brennende Fackel: Hylailer Feuer explodiert")
	await _use(hero, burning, _give(hero, 1))
	_expect(_said(63), "alles andere: „keine sinnige Idee“")


func _hero_slot(hero: Hero, item_index: int) -> String:
	return hero.slot_of(item_index)


func _check_recipes() -> void:
	print("Rezeptbuch")
	GameState.new_game()
	var hero := _hero()
	var recipe := _give(hero, 167)
	await _use(hero, _give(hero, ItemCollectionsDSA2.EMPTY_BOOK))
	_expect(_said(61), "ohne Schreibzeug: USE 61")
	var kit := _give(hero, ItemCollectionsDSA2.WRITING_KIT)
	var book := _hero_slot(hero, ItemCollectionsDSA2.EMPTY_BOOK)
	_windows.answers.assign([true])
	await _use(hero, kit, recipe)
	_expect(_said(58) and hero.item_at(book).item_index == ItemCollectionsDSA2.RECIPE_BOOK
			and hero.item_at(book).attached == [167] and hero.item_at(recipe) == null and hero.count_at(kit) == 9,
			"abgeschrieben: das leere Buch wird Rezeptbuch, Original weg, Schreibzeug 9")
	_expect(Database.item(ItemCollectionsDSA2.RECIPE_BOOK).attached.is_empty(), "die Vorlage bleibt leer")
	_give(hero, 202)
	_give(hero, 167)
	_windows.answers.assign([false])
	await _use(hero, kit)
	_expect(hero.item_at(book).attached == [167, 202] and hero.has_item(202), "nur das neue Rezept, Original behalten")
	await _use(hero, kit)
	_expect(_said(105), "alles schon übertragen: USE 105")
	_windows.choices.assign([1, -1])
	await _use(hero, book)
	_expect(_said(57) and _said(17), "Rezeptbuch anschauen")
	await _use(hero, _give(hero, 167))
	_expect(_said(17), "ein Rezept lesen")
	_expect(_items.examine(hero, hero.item_at(book)).contains(NltTexts.text("ITEM", 1) % 2), "Anschauen: enthält 2 Rezepte")


func _check_keyring() -> void:
	print("Schlüsselbund")
	GameState.new_game()
	var hero := _hero()
	var key := _give(hero, 187)
	await _use(hero, key)
	_expect(_said(101), "ohne Schlüsselbund: USE 101")
	var ring := _give(hero, ItemCollectionsDSA2.KEYRING)
	await _use(hero, key)
	_expect(hero.item_at(ring).attached == [187] and not hero.has_item(187) and _items.carries(hero, 187),
			"Schlüssel angehängt, zählt für Türen")
	_expect(Database.item(ItemCollectionsDSA2.KEYRING).attached.is_empty(), "die Vorlage bleibt leer")
	_give(hero, 187)
	await _use(hero, _hero_slot(hero, 187))
	_expect(_said(104), "derselbe Schlüssel noch einmal: USE 104")
	_give(hero, 9)
	_give(hero, 194)
	var other := _give(hero, 1)
	var bow := Database.item(9).item_name
	Settings.rules.keyring_bow_bug = true
	_windows.choices.assign([-1])
	await _use(hero, ring, other)
	_expect(_said(102) and bow in _windows.options, "A15: der Kurzbogen steht in der Auswahl")
	Settings.rules.keyring_bow_bug = false
	await _use(hero, ring, other)
	_expect(bow not in _windows.options and 194 in hero.item_at(ring).attached, "korrigiert: nur der Schlüssel, gleich angehängt")
	Settings.rules.keyring_bow_bug = true
	_windows.choices.assign([0])
	await _use(hero, ring)
	_expect(_said(110) and hero.has_item(187) and 187 not in hero.item_at(ring).attached, "abgenommen")
	_expect(_items.examine(hero, hero.item_at(ring)).contains(NltTexts.text("ITEM", 0) % 1), "Anschauen: enthält 1 Schlüssel")
	# F84: Niemand hat Platz – der Schlüssel bleibt am Bund
	for each: Hero in [hero] + GameState.group_of(hero):
		if each != null:
			for slot_name in Hero.BACKPACK_SLOTS:
				if not each.backpack.has(slot_name):
					each.set_slot(slot_name, Database.item(1), 1)
	_windows.choices.assign([0])
	await _use(hero, ring)
	_expect(194 in hero.item_at(ring).attached and not hero.has_item(194)
		and _windows.texts.any(func(text: String) -> bool: return "Schlüsselbund" in text and "Platz" in text),
		"F84: ohne Platz bleibt der Schlüssel am Bund, mit Meldung")


## Anschauen: abgenutzte Rüstung „(beschädigt)“, erkannte Magie „(magisch)“, Schuhe am Fuß
func _check_examine_state() -> void:
	print("Anschauen: Zustand")
	GameState.new_game()
	var hero := _hero()
	var armour: Armour = null
	var magical: Item = null
	for i in 353:
		var item := Database.item(i)
		if armour == null and item is Armour and not item.item_index in ItemsDSA2.NOT_WORN:
			armour = item
		if magical == null and item.magic and not item is Armour:
			magical = item
	var slot := _give(hero, armour.item_index)
	_expect(not _items.examine(hero, hero.item_at(slot)).contains(NltTexts.text("ITEM", 15)), "heile Rüstung: kein „(beschädigt)“")
	(_items.own(hero, slot) as Armour).wear = 2
	_expect(_items.examine(hero, hero.item_at(slot)).contains(NltTexts.text("ITEM", 15)), "abgenutzte Rüstung: „(beschädigt)“")
	var slot_magic := _give(hero, magical.item_index)
	_expect(not _items.examine(hero, hero.item_at(slot_magic)).contains(NltTexts.text("ITEM", 14)), "unerkannt: kein „(magisch)“")
	_items.own(hero, slot_magic).magic_known = true
	_expect(_items.examine(hero, hero.item_at(slot_magic)).contains(NltTexts.text("ITEM", 14)), "erkannt: „(magisch)“")
	_expect(_items.examine(hero, armour, 1, "13_FootSlot").contains(NltTexts.text("ITEM", 31).strip_edges()), "Fußplatz: in bestem Zustand")
	_expect(not _items.examine(hero, armour).contains(NltTexts.text("ITEM", 31).strip_edges()), "anderer Platz: kein Zustand der Schuhe")


## Dokumente: Bild bzw. Seiten stehen im Gegenstand selbst (`document_image`, `document_pages`)
func _check_documents() -> void:
	print("Dokumente")
	GameState.new_game()
	var hero := _hero()
	_windows.texts.clear()
	var shown: int = _windows.documents
	await _use(hero, _give(hero, 319))
	_expect(_windows.documents == shown + 1, "Magistratsdokument: ganzes Bild aus dem Gegenstand")
	await _use(hero, _give(hero, 333))
	_expect(_windows.documents == shown + 2 and GameState.world.flag(&"suempfe_rantzen_field_unlocked") == 1,
			"Sumpfrantzen-Schriftrolle: Bild, Rantzenfeld freigeschaltet")
	var sheet := Database.item(331)
	_expect(not sheet.document_pages.is_empty() and sheet.document_image == null, "Dokument 331: Seiten im Gegenstand")
	_windows.texts.clear()
	await _use(hero, _give(hero, 331))
	_expect(_windows.texts.has(sheet.document_pages[0]), "Dokument 331: die Seite aus dem Gegenstand erscheint")


func _check_misc() -> void:
	print("Heidekraut, Schleifstein, Feuerpulver")
	GameState.new_game()
	var hero := _hero()
	var heather := _give(hero, 334)
	await _use(hero, heather)
	_expect(_said(120), "ohne Sumpfrantze: USE 120")
	var mate := _hero("CALDRIN")
	_give(mate, 326)
	await _use(hero, heather)
	_expect(_said(114), "Noctrux-Dokument nicht gelesen: USE 114")
	var noctrux := _give(hero, 336)
	await _use(hero, noctrux)
	await _use(hero, heather)
	_expect(not hero.has_item(334) and not mate.has_item(326) and not hero.has_item(336),
			"Heidekraut 334: Sumpfrantze, Heidekraut und Dokument verschwinden")
	if ResourceLoader.exists(GameContent.active().npc_dir + "AGDAN.tres"):
		_expect(_said(ItemsDSA2.TEXT_AGDAN_CHANGES) and _said(ItemsDSA2.TEXT_AGDAN_DESCRIPTION) and GameState.guest != null
			and GameState.guest.npc_id == ItemsDSA2.AGDAN, "danach: USE 99/100, Agdan schließt sich an")
	var sword := Database.item(1).duplicate() as Weapon
	sword.break_counter = sword.break_factor + 3
	hero.set_slot(FightHeroSlot.RIGHT_HAND, sword)
	await _use(hero, _give(hero, 86))
	_expect(_said(111) and (hero.item_at(FightHeroSlot.RIGHT_HAND) as Weapon).break_counter == sword.break_factor + 2,
			"Schleifstein: Bruchzähler −1")
	await _use(hero, _give(hero, 315))
	_expect(_said(71), "Feuerpulver: USE 71")


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
