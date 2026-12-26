extends Node
## Neues Spiel und Charaktererschaffung prüfen (G13.1): Portraitkatalog, Regelvoreinstellungen (Empfohlen,
## eigene speichern/laden), Heldendateien `.d2c` (Rundlauf, halbfertig, eigenes Portrait, vorgefertigte geschützt),
## `HeroCreation` (Würfeln, Tauschen, Werte ändern, Klasse, Neuwahl ohne doppelten Schutzgott, Steigern, was fehlt),
## Startbildschirm (Fragen, DSA, Manuell) und Erschaffungsbildschirm (Würfeln auf den ersten freien Platz, Verschieben
## ohne Lücken, Verlassen erst mit fertigem Helden, Unterseiten, Klassen- und Portraitwahl, gesperrte Gruppenhelden).
## Ohne --headless Bilder nach screens/chargen_*.png.
##
##     Godot --headless --path godot res://tests/CheckCharacterGeneration.tscn

const OUTPUT := "res://../screens/chargen_%s.png"

var _errors := 0
var _shots := DisplayServer.get_name() != "headless"


func _ready() -> void:
	HeroFile.directory_override = "user://test_characters"
	PortraitCatalog.directory_override = "user://test_portraits"
	_clear_dir(HeroFile.directory())
	_clear_dir(PortraitCatalog.directory())
	var saved_rules := RulePresets.current()
	var saved_mode := GameState.game_mode
	GameState.game_mode = GameState.GameMode.ADVANCED

	# Teil: -- --steps (nur Schritt für Schritt)
	if not "--steps" in OS.get_cmdline_user_args():
		_check_catalog()
		_check_presets()
		_check_creation()
		_check_files()
		_check_nearest()
		await _check_setup_screen()
		await _check_generation_screen()
	await _check_step_mode()

	RulePresets.apply(saved_rules)
	GameState.game_mode = saved_mode
	_clear_dir(HeroFile.directory())
	_clear_dir(PortraitCatalog.directory())
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_catalog() -> void:
	_expect(PortraitCatalog.heads(Hero.HeroClass.JESTER, Hero.Gender.MALE) == [0, 1, 2, 3, 4, 5]
		and PortraitCatalog.heads(Hero.HeroClass.JESTER, Hero.Gender.FEMALE) == [6, 7, 8, 9, 10, 11],
		"Portraits Gaukler: männlich 0–5, weiblich 6–11")
	_expect(PortraitCatalog.heads(Hero.HeroClass.DWARF, Hero.Gender.DIVERSE).size() == 12
		and PortraitCatalog.heads(Hero.HeroClass.FIRN_ELF, Hero.Gender.FEMALE) == range(115, 123)
		and PortraitCatalog.heads(Hero.HeroClass.WOOD_ELF, Hero.Gender.MALE) == range(107, 115),
		"Zwerge divers 60–71, die drei Elfen teilen 107–122")
	_expect(PortraitCatalog.class_of(64) == 6 and PortraitCatalog.gender_of(70) == Hero.Gender.FEMALE
		and PortraitCatalog.class_of(123) == 0, "Klasse und Geschlecht eines Bilds (Durin 64 Zwerg)")
	_expect(PortraitCatalog.texture(PortraitCatalog.nlt_source(64)) != null
		and PortraitCatalog.texture(PortraitCatalog.nlt_source(64), true) != null
		and PortraitCatalog.class_picture(0) != null and PortraitCatalog.class_picture(12) != null,
		"Bilder vorhanden: Portrait normal und angeschlagen, Klassenbilder 0 und 12")
	var hero := Hero.new()
	hero.portrait_source = PortraitCatalog.nlt_source(30)
	_expect(hero.portrait != null and hero.portrait_wounded != null and hero.portrait_wounded != hero.portrait
		and hero.portrait_dead != null, "Quelle setzt Portrait, angeschlagenes Bild (CHEADS2) und Totenbild")
	_expect(hero.portrait_large != null and hero.portrait_wounded_large != null
		and hero.portrait_wounded_large != hero.portrait_large
		and hero.portrait_wounded_large.get_width() == 64,
		"groß: normal und angeschlagen (assets/eigen/portraits/neutral, wounded), 64 × 64")
	var saved_hd := Settings.hd_portraits
	Settings.hd_portraits = true
	_expect(hero.portrait_texture(true) == hero.portrait_wounded_large, "Anzeige angeschlagen mit HD-Portraits: großes Bild")
	Settings.hd_portraits = saved_hd
	_expect(hero.is_male() and not hero.is_female(), "männlich: nur Mann")
	hero.gender = Hero.Gender.DIVERSE
	_expect(hero.is_male() and hero.is_female(), "divers: zählt als Mann und als Frau")
	# G13.1b: Bedingungen für beide, Texte und Ton nach der gewählten Anrede
	hero.hero_class = Hero.HeroClass.WARRIOR
	_expect(EventHeroes.matches(null, hero, {"sex": "male"}) and EventHeroes.matches(null, hero, {"sex": "female"}),
		"divers: Ereignisfilter „nur Männer“ und „nur Frauen“ treffen beide")
	_expect(hero.pronoun() == "er" and hero.possessive_pronoun() == "seine" and hero.class_title() == "Krieger",
		"divers mit männlicher Anrede: er, seine, Krieger")
	hero.voice_gender = Hero.Gender.FEMALE
	_expect(hero.pronoun() == "sie" and hero.accusative_pronoun() == "sie" and hero.dative_pronoun() == "ihr"
		and hero.class_title() == "Kriegerin" and hero.uses_female_forms(), "divers mit weiblicher Anrede: sie, ihr, Kriegerin")
	var female := Hero.new()
	female.gender = Hero.Gender.FEMALE
	female.voice_gender = Hero.Gender.MALE
	_expect(female.uses_female_forms() and not female.is_male() and not EventHeroes.matches(null, female, {"sex": "male"}),
		"Frau: Anrede-Feld ohne Wirkung, „nur Männer“ trifft sie nicht")


func _check_presets() -> void:
	var options := RuleOptions.recommended()
	_expect(options.preset() == RuleOptions.Preset.RECOMMENDED and options.hero_attack_bonus
		and not options.guard_without_effect and not options.creation_assign_rolls
		and not options.horseflies_hero_screen, "Empfohlen: Balance wie DSA2 (A1), Fehler behoben (A8), A28 modern, A29 frei")
	_expect(RuleOptions.dsa2().creation_assign_rolls and RuleOptions.dsa2().preset() == RuleOptions.Preset.DSA2,
		"DSA2: Würfe einzeln zuordnen (A29)")
	var dsa := RulePresets.built_in(RulePresets.BuiltIn.DSA)
	_expect(dsa[RulePresets.SKY_KEY] == Settings.SkyStyle.CLASSIC and dsa["rules/hero_attack_bonus"] == true,
		"Voreinstellung DSA: Old-School-Wetter")
	var values := RulePresets.built_in(RulePresets.BuiltIn.RECOMMENDED)
	values["rules/original_ai"] = false
	values["rules/income_percent"] = 40
	var preset_name := "__Prüfung__"
	_expect(RulePresets.save(preset_name, values) == OK and preset_name in RulePresets.names(), "eigene Voreinstellung gespeichert")
	var loaded := RulePresets.load_preset(preset_name)
	_expect(loaded["rules/original_ai"] == false and loaded["rules/income_percent"] == 40
		and loaded[RulePresets.SKY_KEY] == Settings.SkyStyle.MODERN, "eigene Voreinstellung geladen")
	RulePresets.apply(loaded)
	_expect(not Settings.rules.original_ai and Settings.rules.income_percent == 40, "Voreinstellung in Settings übernommen")
	RulePresets.delete(preset_name)
	_expect(not preset_name in RulePresets.names(), "eigene Voreinstellung gelöscht")


## Einen Helden würfeln, bis eine Klasse möglich ist (die Werte sind zufällig)
func _rolled_creation() -> HeroCreation:
	var creation := HeroCreation.new_hero()
	for i in 200:
		creation.roll_all()
		if creation.allowed_classes().size() >= 2:
			break
	return creation


func _check_creation() -> void:
	var creation := HeroCreation.new_hero()
	_expect(not creation.rolled() and not creation.has_class() and creation.missing().size() == 3,
		"neuer Held: Name, Portrait, Eigenschaften fehlen")
	creation = _rolled_creation()
	var hero := creation.hero
	var good_ok := Character.ATTRIBUTES.all(func(a: String) -> bool:
		return hero.base_attribute(a) >= 8 and hero.base_attribute(a) <= 13)
	var bad_ok := Hero.NEGATIVE_ATTRIBUTES.all(func(a: String) -> bool:
		return hero.negative_attributes[a] >= 2 and hero.negative_attributes[a] <= 7)
	_expect(creation.rolled() and good_ok and bad_ok, "gewürfelt: gut 8–13, schlecht 2–7")
	var mu := hero.base_attribute("MU")
	var kl := hero.base_attribute("KL")
	_expect(creation.swap("MU", "KL") and hero.base_attribute("MU") == kl and hero.base_attribute("KL") == mu,
		"freie Verteilung: MU und KL getauscht")
	_expect(not creation.swap("MU", "AG"), "gute und schlechte lassen sich nicht tauschen")
	var raise_abbr := ""
	for abbr in Character.ATTRIBUTES:
		if creation.can_change_attribute(abbr, true) and creation.changeable_negatives(true).size() >= 1:
			raise_abbr = abbr
			break
	if not raise_abbr.is_empty():
		var before := hero.base_attribute(raise_abbr)
		var negative := creation.changeable_negatives(true)[0]
		var neg_before: int = hero.negative_attributes[negative]
		var both := PackedStringArray([negative, negative]) if neg_before <= CreationDSA2.BAD_LIMITS.y - 2 \
			else PackedStringArray([negative, creation.changeable_negatives(true)[-1]])
		var changed := creation.change_attribute(raise_abbr, true, both)
		_expect(not changed or hero.base_attribute(raise_abbr) == before + 1, "Werte ändern: gute Eigenschaft +1")
	while creation.allowed_classes().is_empty():   # Tauschen und Ändern können die letzte Klasse kosten
		creation.roll_all()
	var classes := creation.allowed_classes()
	var first: Hero.HeroClass = classes[0]
	creation.set_class(first)
	_expect(creation.has_class() and hero.height_cm > 0 and hero.body_weight_ounces > 0 and hero.deity != Hero.Deity.NONE
		and hero.max_life > 0 and hero.skill_increases > 0, "Klasse: Größe, Gewicht, Schutzgott, LE, Talentversuche")
	_expect(not creation.swap("MU", "KL"), "mit Klasse kein Tauschen mehr")
	var base_mu: int = creation.hero.creation.base.attributes["MU"]
	for i in 30:
		creation.set_class(first)
		if hero.deity == Hero.Deity.PRAIOS:
			break
	_expect(hero.deity != Hero.Deity.PRAIOS or hero.base_attribute("MU") == mini(base_mu + 1, 20),
		"neue Klassenwahl: Praios-Bonus zählt nur einmal")
	_expect(creation.hero.creation.has("base") and int(creation.hero.creation.base.attributes["MU"]) == base_mu,
		"Werte vor der Klassenwahl bleiben erhalten")
	# Steigern
	var talent := ""
	for key: String in hero.skills:
		if creation.can_increase(key, true):
			talent = key
			break
	var left := hero.skill_increases
	var result := creation.increase(talent, true)
	_expect(hero.skill_increases == left - 1 and result in [AdvancementRules.Result.INCREASED, AdvancementRules.Result.FAILED],
		"ein Steigerungsversuch kostet einen Versuch")
	_expect(not creation.skills_done() and creation.missing().has("Talente (%d Steigerungsversuche übrig)" % hero.skill_increases),
		"was fehlt: Talente mit übrigen Versuchen")
	creation.distribute(true)
	if hero.is_spellcaster():
		creation.distribute(false)
	hero.skill_increases = 0
	hero.spell_increases = 0
	creation.confirm_weapons()
	hero.character_name = "Prüfling"
	hero.portrait_source = PortraitCatalog.nlt_source(PortraitCatalog.heads(hero.hero_class, hero.gender)[0])
	_expect(creation.missing().is_empty() and not creation.values_missing(), "alles verteilt: nichts fehlt")
	creation.clear_class()
	_expect(not creation.has_class() and creation.rolled() and hero.skills.is_empty() and hero.character_name == "Prüfling",
		"Klasse zurückgenommen: Werte bleiben, Talente weg")


func _check_files() -> void:
	var premade := HeroFile.list().filter(func(e: Dictionary) -> bool: return e.premade)
	# zwölf mit den CHR-Helden, sechs ohne (nur START.GAM: GOG-Ausgabe, englische Fassung)
	var expected := 12 if FileAccess.file_exists("res://assets/nlt/characters/pre-made/heroes/ARBOSH.tres") else 6
	_expect(premade.size() == expected and premade.all(func(e: Dictionary) -> bool: return e.complete and not e.broken),
		"%d vorgefertigte Helden als .d2c" % expected)
	var durin := HeroFile.load_file(HeroFile.PREMADE_DIR + "DURIN.d2c")
	_expect(durin != null and durin.character_name.to_upper() == "DURIN" and durin.hero_class == Hero.HeroClass.DWARF
		and durin.portrait_source == PortraitCatalog.nlt_source(64) and durin.portrait != null
		and not durin.backpack.is_empty(), "Durin geladen: Klasse, Portrait 64, Gepäck")
	var purse := 0
	for file in GameContent.active().start_hero_files():
		purse += HeroFile.load_file(HeroFile.PREMADE_DIR + file + ".d2c").money_heller
	_expect(purse > 13000 and purse <= 13100, "Startgruppe aus Heldendateien: zusammen eine Startkasse (%d Heller)" % purse)
	_expect(HeroFile.save(durin, "durin.d2c") == ERR_INVALID_PARAMETER, "vorgefertigte Namen lassen sich nicht überschreiben")
	# halbfertig, mit eigenem Portrait
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.8, 0.2, 0.2))
	var source_path := ProjectSettings.globalize_path("user://test_portrait_source.png")
	image.save_png(source_path)
	var file_name := PortraitCatalog.import_file(source_path)
	var bruised := PortraitCatalog.import_file(source_path, file_name)
	_expect(file_name == "test_portrait_source.png" and bruised == "test_portrait_source_bruised.png"
		and PortraitCatalog.custom_files() == PackedStringArray([file_name])
		and PortraitCatalog.custom_files(true) == PackedStringArray([bruised]), "eigenes Portrait mit _bruised übernommen")
	var creation := _rolled_creation()
	creation.hero.character_name = "Halbfertig"
	creation.hero.gender = Hero.Gender.DIVERSE
	creation.hero.portrait_source = PortraitCatalog.custom_source(file_name)
	_expect(creation.hero.portrait != null and creation.hero.portrait_wounded != null
		and PortraitCatalog.default_wounded(creation.hero.portrait_source) == PortraitCatalog.custom_source(bruised),
		"eigenes Portrait: angeschlagen = _bruised-Datei")
	creation.set_class(creation.allowed_classes()[0])
	var data := HeroFile.encode(creation.hero)
	_expect(not (data.hero as Dictionary).has("portrait") and not data.complete, "Datei: eigenes Portrait nur als Quelle, unfertig")
	_expect(HeroFile.save(creation.hero, "halbfertig.d2c") == OK, "halbfertigen Helden gesichert")
	var loaded := HeroFile.load_file(HeroFile.directory().path_join("halbfertig.d2c"))
	var again := HeroCreation.new(loaded) if loaded != null else null
	_expect(loaded != null and loaded.gender == Hero.Gender.DIVERSE and loaded.hero_class == creation.hero.hero_class
		and loaded.portrait != null and again.rolled() and again.has_class() and not again.is_finished()
		and loaded.skills == creation.hero.skills, "halbfertiger Held geladen: Zwischenstand, divers, Portrait")
	PortraitCatalog.delete_custom(file_name)
	_expect(PortraitCatalog.custom_files().is_empty() and PortraitCatalog.custom_files(true).is_empty(),
		"eigenes Portrait mit _bruised gelöscht")


func _check_setup_screen() -> void:
	var setup: NewGameSetup = load("res://ui/new_game/NewGameSetup.tscn").instantiate()
	add_child(setup)
	await _frames(3)
	_expect(setup.get_node("%StartGroup").selected == NewGameSetup.Group.NEW
		and not setup.get_node("%StartGroup").is_item_disabled(NewGameSetup.Group.DSA1_IMPORT)
		and not setup.get_node("%Automatic").button_pressed and not setup.get_node("%Manual").visible
		and (setup.get_node("%Difficulty") as DifficultyEditor).difficulty.level == Difficulty.Level.NORMAL,
		"Startbildschirm: Voreinstellungen (Schwierigkeit Mittel), DSA-1-Import wählbar")
	_expect(setup.values() == RulePresets.built_in(RulePresets.BuiltIn.RECOMMENDED), "Regeln: Empfohlen")
	await _shot("setup")
	setup.get_node("%RulesChoice").select(NewGameSetup.RulesChoice.MANUAL)
	setup._on_rules_choice(NewGameSetup.RulesChoice.MANUAL)
	await _frames(3)
	var events: Node = setup.get_node("%EventList")
	# Ereignisse, dann Überschrift und Sammelschalter der Sackgassen (G20.3) mit ihren Einzelschaltern
	_expect(setup.get_node("%Manual").visible
		and events.get_child_count() == RuleOptions.EVENT_OPTIONS.size() + 2 + RuleOptions.DEAD_END_OPTIONS.size()
		and setup._checks.size() == RuleOptions.new().option_names().size()
		and setup._choices.size() == RuleOptions.CHOICES.size(),
		"Manuell: Regeln und Ereignisse getrennt")
	var dead_end_key := Settings.RULES_SECTION + "/" + RuleOptions.DEAD_END_OPTIONS[0]
	_expect(not setup._dead_ends.is_dsa2() and not setup.values()[dead_end_key], "Sackgassen: Standard modern")
	setup._dead_ends.toggle()
	_expect(RuleOptions.DEAD_END_OPTIONS.all(func(option: StringName) -> bool:
		return setup.values()[Settings.RULES_SECTION + "/" + option]), "Sackgassen: Sammelschalter setzt alle auf DSA2")
	for switch: RuleSwitch in setup._checks:
		if switch.option == RuleOptions.DEAD_END_OPTIONS[0]:
			switch.toggle()
	_expect(not setup._dead_ends.is_dsa2() and not setup.values()[dead_end_key]
		and setup.values()[Settings.RULES_SECTION + "/" + RuleOptions.DEAD_END_OPTIONS[1]],
		"Sackgassen: ein Einzelschalter modern, Sammelschalter zeigt modern, die übrigen bleiben")
	setup._dead_ends.toggle()
	setup._dead_ends.toggle()
	_expect(not RuleOptions.DEAD_END_OPTIONS.any(func(option: StringName) -> bool:
		return setup.values()[Settings.RULES_SECTION + "/" + option]), "Sackgassen: Sammelschalter zurück auf modern")
	# Themen und Unterthemen (RuleOptions.CATEGORIES): erste Zeile ein Thema, dann ein Unterthema, dann ein Häkchen
	var rule_list: Node = setup.get_node("%RuleList")
	_expect(rule_list.get_child(0).get_child(0) is Label and rule_list.get_child(1).get_child(0) is Label
		and rule_list.get_child(2).get_child(0) is RuleSwitch, "Regeln nach Themen gegliedert")
	_expect(setup.get_node("%Weather").is_visible_in_tree(), "Wettersystem auch außerhalb von „Manuell“ sichtbar")
	var check: RuleSwitch = setup._checks[0]
	check.toggle()
	_expect(setup.get_node("%PresetChoice").selected == setup.get_node("%PresetChoice").item_count - 1,
		"geänderter Schalter: Voreinstellung „geändert“")
	await _shot("setup_manual")
	setup.get_node("%Scroll").scroll_vertical = 10000
	await _frames(2)
	await _shot("setup_manual_end")
	var finished := []
	setup.finished.connect(func(result: Dictionary) -> void: finished.append(result))
	setup.get_node("%Automatic").button_pressed = true
	# Neue Gruppe: zuletzt die Frage nach dem Stil der Erschaffung; Esc bleibt auf dem Bildschirm
	setup.get_node("%Start").pressed.emit()
	await _frames(3)
	_expect(_popup() != null and finished.is_empty(), "Weiter: Frage nach dem Stil der Erschaffung")
	await _shot("setup_style")
	_popup().chosen.emit(-1)
	await _frames(3)
	_expect(finished.is_empty(), "Esc: zurück auf den Startbildschirm")
	setup.get_node("%Start").pressed.emit()
	await _frames(3)
	_popup().chosen.emit(1)
	await _frames(3)
	_expect(Settings.rules.creation_assign_rolls, "Stil DSA2: Schritt für Schritt")
	_expect(finished.size() == 1 and finished[0].group == NewGameSetup.Group.NEW and finished[0].automatic
		and Settings.rules.get(check.get_meta(&"key").get_slice("/", 1)) == check.is_dsa2(),
		"Weiter: Ergebnis und Regeln übernommen")
	setup.queue_free()


func _check_generation_screen() -> void:
	Settings.rules.creation_assign_rolls = false
	var generation: CharacterGeneration = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	add_child(generation)
	await generation.setup([])
	await _frames(3)
	_expect(generation.get_node("%ExitButton").disabled and generation.get_node("%ClassCaption").text == "Würfle zuerst"
		and generation.current() == null, "leer: Verlassen gesperrt, „Würfle zuerst“")
	await _shot("empty")
	generation._on_slot_input(_click(true), 5)
	generation._on_dice()
	await _frames(2)
	_expect(generation._slots[0] != null and generation._current == 0 and generation.current().rolled(),
		"Platz 6 gewählt, gewürfelt: der Held steht auf Platz 1")
	var first := generation.current()
	# Für die Bilder am liebsten ein Zauberkundiger ohne Magierschule (die fragt im Fenster); sonst irgendeine Klasse
	for i in 2000:
		if first.allowed_classes().any(func(c: int) -> bool: return c >= Hero.HeroClass.WITCH and c != Hero.HeroClass.MAGE):
			break
		first.roll_all()
	while first.allowed_classes().filter(func(c: int) -> bool: return c != Hero.HeroClass.MAGE).is_empty():
		first.roll_all()
	generation._refresh()
	_expect(generation.get_node("%ClassLabel").text == "Klasse festlegen" and generation.get_node("%ClassCaption").text == "Klasse wählen",
		"gewürfelt: „Klasse festlegen“")
	_expect(not generation.get_node("%ExitButton").disabled == false, "noch kein fertiger Held: Verlassen gesperrt")
	# freie Verteilung (A34 aus): Minus legt einen Punkt in den Vorrat, Plus nimmt ihn wieder
	Settings.rules.creation_exchange_only = false
	var top := "MU"
	for abbr in Character.ATTRIBUTES:
		if first.hero.base_attribute(abbr) > first.hero.base_attribute(top):
			top = abbr
	var top_value := first.hero.base_attribute(top)
	generation._change_attribute(top, false)
	await _frames(2)
	_expect(first.free_points() == 1 and generation.get_node("%FreePoints").visible
		and generation.get_node("%FreePoints").text == "Noch verfügbare Punkte: 1"
		and generation.get_node("%ClassLabel").text == "Erst alle Punkte verteilen", "Minus: „Noch verfügbare Punkte: 1“")
	await _shot("free_points")
	generation._change_attribute(top, true)
	await _frames(1)
	_expect(first.free_points() == 0 and first.hero.base_attribute(top) == top_value
		and generation.get_node("%ClassLabel").text == "Klasse festlegen", "Plus: Punkt verteilt, Klassenwahl wieder frei")
	await _check_drag_swap(generation, first)
	# Klick (echte Maus) auf „Klasse festlegen“ öffnet dieselbe Klassenwahl wie das Bild
	var label_at := (generation.get_node("%ClassLabel") as Control).get_global_rect().get_center()
	for pressed in [true, false]:
		var click := _click(pressed)
		click.position = label_at
		click.global_position = label_at
		get_viewport().push_input(click, true)
	await _frames(3)
	_expect(generation.get_node("%ClassPicker").visible, "Klick auf „Klasse festlegen“ öffnet die Klassenwahl")
	generation.get_node("%ClassPicker").hide()
	# Der Zustand der Prüfung kam teils an der Oberfläche vorbei: Rückgängig und Vorwärts nur für zwei echte Schritte
	var before := HeroFile.encode(first.hero)
	generation._change_attribute(top, false)
	var after := HeroFile.encode(first.hero)
	generation._move_history(-1)
	_expect(HeroFile.encode(generation.current().hero) == before, "Rückgängig: Minus zurückgenommen")
	generation._move_history(1)
	_expect(HeroFile.encode(generation.current().hero) == after and generation.current().free_points() == 1, "Vorwärts: Minus wieder da")
	generation._move_history(-1)
	first = generation.current()
	generation._open_classes()
	await _frames(3)
	_expect(generation.get_node("%ClassPicker").visible
		and generation.get_node("%ClassPicker/Lines/Scroll/Pictures").get_child_count() == first.nearest_classes().size(),
		"Klassenwahl: alle Klassen, die noch nicht erlaubten abgedunkelt dahinter")
	await _shot("classes")
	generation.get_node("%ClassPicker/Lines/Scroll").scroll_horizontal = 100000
	await _frames(2)
	await _shot("classes_end")
	var chosen: int = first.allowed_classes()[0]
	if chosen == Hero.HeroClass.MAGE and first.allowed_classes().size() > 1:
		chosen = first.allowed_classes()[1]
	for hero_class in first.allowed_classes():   # für die Bilder lieber ein Zauberkundiger (ohne Magierschule)
		if hero_class >= Hero.HeroClass.WITCH and hero_class != Hero.HeroClass.MAGE:
			chosen = hero_class
	generation._on_class_chosen(chosen)
	await _frames(2)
	_expect(first.has_class() and not generation.get_node("%ClassPicker").visible
		and generation.get_node("%ClassLabel").text == first.hero.class_title(), "Klasse gewählt")
	generation._open_portraits()
	await _frames(3)
	var picker: PortraitPicker = generation.get_node("%PortraitPicker")
	var sources := picker.sources()
	var expected := PackedStringArray(Array(PortraitCatalog.heads(first.hero.hero_class, first.hero.gender)).map(
		func(i: int) -> String: return PortraitCatalog.nlt_source(i)))
	_expect(picker.visible and sources == expected, "Portraitwahl: Bilder der Klasse und des Geschlechts")
	var columns: int = picker.get_node("%Grid").columns
	var fillers := picker.get_node("%Grid").get_children().filter(func(node: Node) -> bool:
		return node is ColorRect and not node.is_queued_for_deletion()).size()
	_expect(fillers == (columns - sources.size() % columns) % columns and picker.offset_bottom < picker._full_bottom,
		"nur so hoch wie die Bilder, die letzte Reihe schwarz aufgefüllt (%d Felder)" % fillers)
	await _shot("portraits")
	# „Angeschlagen“: große angeschlagene Bilder, die alten nur bei ausgeschalteter Option HD-Portraits
	var saved_hd := Settings.hd_portraits
	var first_cell := func() -> TextureRect:
		return picker.get_node("%Grid").get_children().filter(func(node: Node) -> bool:
			return node is TextureRect and not node.is_queued_for_deletion())[0]
	Settings.hd_portraits = true
	picker.get_node("%Wounded").button_pressed = true
	await _frames(2)
	_expect(first_cell.call().texture == PortraitCatalog.texture(sources[0], true, true)
		and first_cell.call().texture.get_width() == 64, "Angeschlagen mit HD-Portraits: große Bilder")
	await _shot("portraits_wounded")
	Settings.hd_portraits = false
	picker._rebuild()
	await _frames(2)
	_expect(first_cell.call().texture == PortraitCatalog.texture(sources[0], true),
		"Angeschlagen ohne HD-Portraits: Originalbilder")
	Settings.hd_portraits = saved_hd
	picker.get_node("%Wounded").button_pressed = false
	await _frames(2)
	picker.get_node("%ShowAll").button_pressed = true
	await _frames(2)
	_expect(picker.sources().size() == PortraitCatalog.SKULL, "alle Portraits: 123 Bilder")
	_expect(is_equal_approx(picker.offset_bottom, picker._full_bottom), "alle Portraits: volle Höhe wie bisher")
	await _shot("portraits_all")
	picker.pick(sources[0])
	await _frames(2)
	_expect(not picker.visible and first.hero.portrait_source == sources[0], "Portrait gewählt")
	await _check_figures(generation, first)
	generation.get_node("%NameEdit").text = "Alrik"
	generation._on_name_changed("Alrik")
	var name_edit: LineEdit = generation.get_node("%NameEdit")
	name_edit.grab_focus()
	name_edit.text_submitted.emit("Alrik")
	_expect(not name_edit.has_focus(), "Return beendet die Namenseingabe (kein Fokus mehr)")
	await _frames(1)
	_expect(first.values_missing() and generation._slot_nodes[0].note.visible == false
		and generation._slot_nodes[0].remove.visible, "aktueller Held: „Entfernen“ statt „Werte fehlen noch“")
	await _shot("attributes")
	await generation.show_page(&"skills")
	await _frames(3)
	var page: CreationListPage = generation.get_node("%SubPage")
	_expect(page.visible and page.page_count() >= 1 and page.kind == CreationListPage.Kind.SKILLS, "Unterseite Talente")
	await _shot("skills")
	var left := first.hero.skill_increases
	for target in page.targets():
		var key: String = target.key
		if key.begins_with("skill:") and first.can_increase(key.get_slice(":", 1), true):
			page.attempt(key.get_slice(":", 1))
			break
	_expect(first.hero.skill_increases == left - 1, "Klick auf ein Talent: ein Versuch")
	await generation.show_page(&"combat")
	await _frames(3)
	await _shot("combat")
	first.distribute(true)
	first.hero.skill_increases = 0
	if first.hero.is_spellcaster():
		await generation.show_page(&"spells")
		await _frames(3)
		await _shot("spells")
		first.distribute(false)
		first.hero.spell_increases = 0
	await generation.show_page(&"attributes")
	await _frames(2)
	_expect(first.missing().is_empty() and not generation.get_node("%ExitButton").disabled,
		"erster Held fertig: Verlassen frei")
	# zweiter und dritter Held: neue kommen nach vorne; Verschieben nur zwischen belegten Plätzen
	generation._on_slot_input(_click(true), 4)
	generation._on_dice()
	generation._on_slot_input(_click(true), 5)
	generation._on_dice()
	await _frames(2)
	_expect(generation._slots[1] != null and generation._slots[2] != null and generation._slots[3] == null,
		"zweiter und dritter Held auf Platz 2 und 3")
	# „Typus frei wählen“: ohne Würfeln
	var free := generation._new_hero_in(3)
	generation._open_free_classes()
	await _frames(2)
	_expect(generation.get_node("%ClassPicker").visible and generation.get_node("%ClassPicker/Lines/Scroll/Pictures")
		.get_child_count() == 12, "Klasse frei wählen: alle zwölf Klassen")
	generation._on_class_chosen(Hero.HeroClass.DWARF)
	await _frames(2)
	_expect(free.rolled() and free.hero.hero_class == Hero.HeroClass.DWARF and generation._slots[3] == free,
		"Zwerg ohne Würfeln, Werte vom Computer")
	await _shot("free_class")
	generation._slots[3] = null
	generation._current = 0
	generation._refresh()
	var third: HeroCreation = generation._slots[2]
	_expect(not generation.move_hero(2, 4) and generation.move_hero(2, 0) and generation._slots[0] == third
		and generation._slots[1] == first, "Verschieben: nicht in eine Lücke, nach vorne schon")
	await _shot("bar")
	# Übrige AT/PA-Punkte: Rückfrage erst beim Fertigstellen; „Zurück“ bricht ab
	first.hero.open_weapon_points["Schwerter"] = 2
	var answers := []
	var asking := func() -> void: answers.append(await generation._confirm_open_weapon_points())
	asking.call()
	await _frames(3)
	var question := ""
	for child in Ui.get_children():
		if child is PopupList:
			question = (child as PopupList).title_text()
			await _shot("open_weapon_points")
			(child as PopupList).chosen.emit(1)
	await _frames(2)
	_expect(question.contains("AT/PA") and question.contains(first.hero.character_name.strip_edges())
		and answers == [false], "übrige AT/PA-Punkte: Rückfrage beim Fertigstellen, „Zurück“ bleibt")
	first.hero.open_weapon_points.clear()
	var result := generation.finish()
	_expect(result.size() == 1 and result[0] == first.hero and first.is_finished(), "Abschluss: nur der fertige Held")
	generation.queue_free()
	await _frames(2)

	await _check_remove_and_esc()

	# Tempel: die Gruppe steht gesperrt vorne
	var existing: Array[Hero] = [durin_copy()]
	var temple: CharacterGeneration = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	add_child(temple)
	await temple.setup(existing, false)
	await _frames(2)
	_expect(temple._locked[0] and temple._current == 1 and not temple.move_hero(0, 1), "Tempel: Gruppenheld gesperrt vorne")
	_expect(not temple.get_node("%ExitButton").disabled, "Tempel: ein fertiger Gruppenheld genügt zum Verlassen")
	var none_new := []
	temple.finished.connect(func(heroes: Array) -> void: none_new.append(heroes))
	temple._on_exit()
	await _frames(2)
	_expect(none_new.size() == 1 and none_new[0].is_empty() and Ui.open_windows == 0,
		"Tempel: Verlassen ohne Rückfrage nach sechs Helden, keine neuen")
	temple._on_dice()
	await _frames(2)
	_expect(temple._slots[1] != null and temple._slots[0].hero == existing[0], "Tempel: neuer Held hinter der Gruppe")
	await _shot("temple")
	temple.queue_free()
	await _frames(2)


## Entfernen (19.12.2026): vorgefertigte ohne Rückfrage und ohne Speichern, eigene mit Rückfrage; Esc: Menü mit Optionen
func _check_remove_and_esc() -> void:
	# wie im Spiel als Fenster über `Ui.run_scene` (zählt selbst in `Ui.open_windows`)
	var generation: CharacterGeneration = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	generation.setup([])
	Ui.run_scene(generation)
	await _frames(2)
	var own_files := Array(DirAccess.get_files_at(HeroFile.directory())) if DirAccess.dir_exists_absolute(HeroFile.directory()) else []
	generation._slots[0] = HeroCreation.new(durin_copy())
	generation._slots[0].set_meta(CharacterGeneration.SOURCE_META, HeroFile.PREMADE_DIR + "DURIN.d2c")
	generation._slots[1] = _rolled_creation()
	generation._current = 0
	generation._refresh()
	generation._on_remove()
	await _frames(3)
	_expect(_popup() == null and generation._slots[0] != null and generation._slots[0].hero.hero_class != Hero.HeroClass.DWARF,
		"vorgefertigter Held: ohne Rückfrage entfernt, der nächste rückt nach")
	var after := Array(DirAccess.get_files_at(HeroFile.directory())) if DirAccess.dir_exists_absolute(HeroFile.directory()) else []
	_expect(after == own_files, "vorgefertigter Held: nichts gespeichert")
	generation._current = 0
	generation._on_remove()
	await _frames(3)
	var popup := _popup()
	_expect(popup != null and popup.title_text().contains("gespeichert"), "eigener Held: Rückfrage, ob gespeichert werden soll")
	if popup != null:
		await _shot("remove_question")
		popup.chosen.emit(1)
	await _frames(3)
	after = Array(DirAccess.get_files_at(HeroFile.directory())) if DirAccess.dir_exists_absolute(HeroFile.directory()) else []
	_expect(generation._slots[0] == null and after == own_files, "„Nicht speichern“: entfernt, keine Datei")
	# Esc auf der Hauptseite: Menü, „Optionen“ öffnet den Optionsbildschirm, Esc schließt ihn wieder
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	get_viewport().push_input(esc)
	await _frames(3)
	popup = _popup()
	_expect(popup != null and popup.title_text() == "Was möchtet ihr tun?", "Esc: Menü der Erschaffung")
	if popup != null:
		await _shot("esc_menu")
		popup.chosen.emit(2)
	await _frames(4)
	var overlay: OptionsOverlay = null
	for child in Ui.get_children():
		if child is OptionsOverlay:
			overlay = child
	_expect(overlay != null, "„Optionen“: Optionsbildschirm über der Erschaffung")
	await _shot("esc_options")
	get_viewport().push_input(esc)
	await _frames(4)
	_expect(not is_instance_valid(overlay) or overlay.is_queued_for_deletion() or not overlay.is_inside_tree(),
		"Esc schließt die Optionen wieder")
	_expect(not generation._busy and generation.is_inside_tree(), "zurück in der Erschaffung")
	# Rechtsklick: Kontextmenü; „Voraussetzungen der Klassen“ mit dem gewürfelten Helden (grün/rot)
	generation._slots[0] = _rolled_creation()
	generation._current = 0
	generation._refresh()
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = Vector2(400, 200)
	get_viewport().push_input(right)
	await _frames(3)
	popup = _popup()
	_expect(popup != null and popup.get_child_count() > 0, "Rechtsklick: Kontextmenü")
	if popup != null:
		await _shot("context_menu")
		popup.chosen.emit(0)
	await _frames(4)
	var requirements: ClassRequirements = null
	for child in Ui.get_children():
		if child is ClassRequirements:
			requirements = child
	var table := (requirements.get_node("%Table") as RichTextLabel).get_parsed_text() if requirements != null else ""
	_expect(requirements != null and table.contains("MU 11") and table.contains("AG 6")
		and (requirements.get_node("%Table") as RichTextLabel).text.contains(ClassRequirements.RED),
		"Voraussetzungen: alle Klassen, Werte gefärbt")
	await _shot("class_requirements")
	if requirements != null:
		requirements.finished.emit()
	await _frames(3)
	_expect(not generation._busy, "Voraussetzungen geschlossen")
	# „Zurück zum Hauptmenü“ meldet sich bei NewGameFlow
	var main_menu := []
	generation.finished.connect(func(heroes: Array) -> void: main_menu.append(heroes))
	generation._to_main_menu()
	await _frames(3)
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			(child as PopupQuestion).answered.emit(true)
	await _frames(3)
	_expect(CharacterGeneration.main_menu_requested and main_menu == [[]], "„Zurück zum Hauptmenü“: Erschaffung endet")
	CharacterGeneration.main_menu_requested = false
	await _frames(2)
	# Startbildschirm wie im Spiel als Fenster: Esc führt zurück ins Hauptmenü (vorher blieb Esc dort stumm)
	var setup: NewGameSetup = load("res://ui/new_game/NewGameSetup.tscn").instantiate()
	var setup_result := []
	var run_setup := func() -> void: setup_result.append(await Ui.run_scene(setup))
	run_setup.call()
	await _frames(3)
	get_viewport().push_input(esc)
	await _frames(3)
	_expect(setup_result.size() == 1 and setup_result[0] == {}, "Startbildschirm als Fenster: Esc führt zurück")
	await _frames(2)


## Keine Klasse wählbar: was am nächsten dran ist, was allein durch Tauschen ginge (Nutzerwunsch 26.12.2026)
func _check_nearest() -> void:
	for i in 40:
		var creation := _rolled_creation()
		var allowed := creation.allowed_classes()
		var swapped := creation.classes_by_swapping()
		var nearest := creation.nearest_classes(3)
		var fits := allowed.all(func(c: Hero.HeroClass) -> bool: return creation.class_gap(c).is_empty() and c in swapped)
		if not fits or nearest.size() != 3 or creation.class_gap(nearest[0]).is_empty() == allowed.is_empty():
			_expect(false, "nächste Klassen, Wurf %d" % i)
			return
		if allowed.is_empty():
			# genau die genannten Änderungen machen die Klasse wählbar
			var gap := creation.class_gap(nearest[0])
			for abbr in gap:
				var table: Dictionary = creation.hero.attributes if abbr in Character.ATTRIBUTES else creation.hero.negative_attributes
				table[abbr] += gap[abbr]
			if not nearest[0] in creation.allowed_classes():
				_expect(false, "nächste Klasse mit den genannten Änderungen wählbar, Wurf %d" % i)
				return
	_expect(true, "nächste Klassen und Tauschen: 40 Würfe")


## Steht dieser eigene Text (in der laufenden Sprache, mit beliebigen Werten in den Platzhaltern) in `text`?
func _says(text: String, template: String) -> bool:
	for part in I18n.t(template).replace("%d", "%s").split("%s", false):
		if not text.contains(part):
			return false
	return true


## Fenster mit einem Grund: Text prüfen und schließen
func _expect_reason(part: String, what: String) -> void:
	await _frames(3)
	_expect(_popup() != null and _says(_popup().title_text(), part), "%s: %s" % [what, _popup().title_text() if _popup() != null else "kein Fenster"])
	if _popup() != null:
		await _shot("reason_" + what.to_snake_case())
		_popup().chosen.emit(0)
	await _frames(2)


## Schritt für Schritt (A29, Nutzerwunsch 26.12.2026): Start, Würfe einzeln, Rückgängig mitten im Zuordnen, „Weiter“ bis zum
## fertigen Helden, dann alles zurück bis zum Anfang und wieder vor
func _check_step_mode() -> void:
	Settings.rules.creation_assign_rolls = true
	GameState.rules.dice.set_seed(4711)
	var generation: CharacterGeneration = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	add_child(generation)
	await generation.setup([])
	await _frames(3)
	_expect(generation.get_node("%StartPanel").visible and not generation.get_node("%Columns").visible and not generation.get_node("%PortraitRow").visible
		and not generation.get_node("%CombatButton").visible and generation.get_node("%LoadHero").is_visible_in_tree(), "Start: nur Klassenbild, Laden, „Start“")
	await _shot("step_start")
	generation.get_node("%Start").pressed.emit()
	await _frames(3)
	var popup := _popup()
	_expect(popup != null, "Start: erster Wurf")
	await _shot("step_roll")
	popup.chosen.emit(0)
	await _frames(3)
	var question := _roll_text()
	_popup().chosen.emit(2)
	await _frames(3)
	await _shot("step_roll_3")
	_popup().chosen.emit(5)   # Rückgängig: fünf freie Eigenschaften, dann der Knopf
	await _frames(3)
	_expect(_roll_text() == question and generation.current().hero.attributes.values().filter(func(v: int) -> bool: return v > 0).size() == 1,
		"Rückgängig beim Zuordnen: derselbe Wurf kommt wieder")
	_popup().chosen.emit(-1)
	await _frames(3)
	_expect(_popup() == null and generation.get_node("%Dice").visible and generation._partly_rolled(generation.current()), "Esc unterbricht das Würfeln")
	await _shot("step_paused")
	generation._on_next()
	await _frames(3)
	for i in 13:
		_popup().chosen.emit(0)
		await _frames(2)
	_expect(generation.current().rolled() and generation._open_step(generation.current()) == &"class", "alle 14 Würfe zugeordnet: Klasse")
	await _shot("step_class")
	_expect(generation.current().allowed_classes().is_empty() and _says(generation.get_node("%ClassLabel").text, CharacterGeneration.TEXT_NEAREST_LABEL),
		"keine Klasse wählbar: " + generation.get_node("%ClassLabel").text)
	# der längste Fall: niedrigste gute, höchste schlechte Werte; die Zeile bleibt einzeilig und in ihrem Platz
	var kept := HeroFile.encode(generation.current().hero)
	var hero := generation.current().hero
	for abbr in Character.ATTRIBUTES:
		hero.attributes[abbr] = 8
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		hero.negative_attributes[abbr] = 8
	generation._refresh()
	await _frames(2)
	var line: Label = generation.get_node("%ClassLabel")
	var font := line.get_theme_font(&"font")
	_expect(font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= line.size.x and line.size.x < 460.0 and line.get_line_count() == 1,
		"schlechteste Werte passen in eine Zeile: %s (%d px)" % [line.text, line.size.x])
	await _shot("step_class_worst")
	generation._history.move(-1)
	generation._slots[generation._current] = HeroCreation.new(HeroFile.decode(kept))
	generation._refresh()
	generation._open_classes()
	await _frames(3)
	var class_picker: ClassPicker = generation.get_node("%ClassPicker")
	_expect(class_picker.visible and class_picker.get_node("%Free").visible, "keine Klasse wählbar: Klassenwahl mit „Klasse frei wählen“")
	await _shot("classes_none")
	# echter Klick auf die erste, noch gesperrte Klasse erklärt, was fehlt
	for pressed in [true, false]:
		var click := _click(pressed)
		click.position = Vector2(200, 100)
		click.global_position = click.position
		get_viewport().push_input(click, true)
	await _expect_reason(CharacterGeneration.TEXT_REDISTRIBUTE, "Klasse")
	_expect(not class_picker.visible and not generation.current().has_class(), "„Werte ändern“ schließt die Klassenwahl")
	generation.current().hero.attributes["MU"] = 13
	generation._refresh()
	var raise: TextureButton = generation.get_node("%GoodGrid").get_node("Raise_MU")
	_expect(raise.modulate.a == 1.0 and raise.texture_normal == CreationListPage.grey(CharacterGeneration.PLUS), "Mut 13: Plus grau")
	raise.pressed.emit()
	await _expect_reason(HeroCreation.TEXT_WHY_HIGHEST, "Eigenschaft")
	_expect(_says(generation.tooltip_for("change:Raise_MU"), HeroCreation.TEXT_WHY_HIGHEST), "Tooltip am grauen Plus")
	generation._on_class_chosen(Hero.HeroClass.DRUID)
	await _frames(3)
	_expect(generation._open_step(generation.current()) == &"combat" and generation._steps(generation.current()).size() == 7, "Klasse: weiter mit Kampfwerten (7 Schritte)")
	for page: StringName in [&"combat", &"skills", &"spells"]:
		generation._on_next()
		await _answer_first()
		_expect(generation._page == page, "Weiter: Seite %s" % page)
		await _shot("step_" + page)
		if page == &"combat":
			var list: CreationListPage = generation.get_node("%SubPage")
			generation.current().session.skill_counters["Aexte"] = Vector2i(0, generation.current().limit("Aexte", true))
			list.refresh()
			list.attempt("Aexte")
			await _expect_reason(HeroCreation.TEXT_WHY_LIMIT_ONE, "Waffe")
			generation.current().session.skill_counters["Aexte"] = Vector2i(3, 0)
			_expect(_says(generation.tooltip_for("skill:Aexte"), HeroCreation.TEXT_WHY_FAILED), "Tooltip: drei Fehlversuche")
			for target in list.targets():
				if target.key == "to_attack:Aexte":
					(target.control as TextureButton).pressed.emit()
			await _expect_reason(HeroCreation.TEXT_WHY_SHIFT_VALUE, "Verschieben")
			generation.current().session.skill_counters.erase("Aexte")
			list.refresh()
		if page == &"skills":
			# mehr Versuche, als die Liste der Klasse aufnimmt: „verteilen und weiter“ darf nicht hängen bleiben
			generation.current().hero.spell_increases += 60
		if page != &"spells":
			continue
		generation._on_next()
		await _answer_first()
	_expect(generation._page == &"attributes" and generation._open_step(generation.current()) == &"portrait", "Weiter: Portrait (%s, %s, %d übrig)" % [
		generation._page, generation._open_step(generation.current()), generation.current().hero.spell_increases])
	generation.current().hero.portrait_source = "NVF_CHEADS/000"
	generation._refresh()
	generation.get_node("%NameEdit").text = "Alrik"
	for part: String in ["A", "Al", "Alrik"]:
		generation._on_name_changed(part)
	_expect(generation._open_step(generation.current()).is_empty() and generation.get_node("%CombatButton").visible, "Held fertig: Seitenknöpfe wieder da")
	var done := HeroFile.encode(generation.current().hero)
	generation._move_history(-1)
	_expect(generation.current().hero.character_name.is_empty(), "Rückgängig: der ganze Name ist ein Schritt")
	var steps := 1
	while generation._history.can_undo():
		generation._move_history(-1)
		steps += 1
	_expect(generation.current() == null and steps > 17, "Rückgängig bis zum Anfang (%d Schritte)" % steps)
	while generation._history.can_redo():
		generation._move_history(1)
	_expect(HeroFile.encode(generation.current().hero) == done, "Vorwärts bis zum Ende: derselbe Held")
	generation.queue_free()
	Settings.rules.creation_assign_rolls = false
	await _frames(2)


func _roll_text() -> String:
	return _popup().title_text()


## Offene Rückfragen mit der ersten Antwort schließen
func _answer_first() -> void:
	for i in 4:
		await _frames(4)
		if _popup() != null:
			_popup().chosen.emit(0)


## Ziehen tauscht (Playtest 20.12.2026): Griff sichtbar, während des Ziehens zeigen die Zahlen schon den Tausch,
## Loslassen tauscht. Echte Mausereignisse; Bild nach screens/chargen_drag_swap.png
func _check_drag_swap(generation: CharacterGeneration, creation: HeroCreation) -> void:
	var hero := creation.hero
	var saved := [hero.negative_attributes["AG"], hero.negative_attributes["JZ"]]
	hero.negative_attributes["AG"] = 3
	hero.negative_attributes["JZ"] = 7
	generation._refresh()
	await _frames(2)
	var grid: Control = generation.get_node("%BadGrid")
	var centers := {}
	for child in grid.get_children():
		if child.has_meta(&"key"):
			centers[child.get_meta(&"key")] = (child as Control).get_global_rect().get_center()
			if child.get_meta(&"key") == "AG":
				_expect((child.get_node("Grip") as Control).visible, "Griff vor den Eigenschaften sichtbar")
	var send := func(event: InputEventMouse, at: Vector2) -> void:
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
	var press := _click(true)
	send.call(press, centers["AG"])
	await _frames(1)
	var steps := 8
	for i in range(1, steps + 1):
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		var at: Vector2 = centers["AG"].lerp(centers["JZ"], float(i) / steps)
		motion.relative = (centers["JZ"] - centers["AG"]) / steps
		send.call(motion, at)
		await _frames(1)
	var value := func(key: String) -> String: return (grid.get_node("Value_" + key) as Label).text
	var moving: bool = generation._drag_attribute == "AG" and generation._drag_over == "JZ" \
		and value.call("AG") == "7" and value.call("JZ") == "3" and hero.negative_attributes["AG"] == 3
	print("  | Ziehen: über %s, Anzeige AG %s, JZ %s" % [generation._drag_over, value.call("AG"), value.call("JZ")])
	_expect(moving, "Ziehen: die Zahlen wandern mit, getauscht ist noch nichts")
	await _shot("drag_swap")
	send.call(_click(false), centers["JZ"])
	await _frames(3)
	_expect(hero.negative_attributes["AG"] == 7 and hero.negative_attributes["JZ"] == 3 and generation._drag_attribute.is_empty()
		and value.call("AG") == "7", "Loslassen tauscht AG und JZ")
	var tip := generation.tooltip_for("attr:AG")
	_expect("Ziehen" in tip, "Tooltip nennt das Ziehen")
	_expect(not generation.tooltip_for("change:Raise_AG").is_empty(), "Tooltip am Plus einer schlechten Eigenschaft")
	hero.negative_attributes["AG"] = saved[0]
	hero.negative_attributes["JZ"] = saved[1]
	generation._refresh()


func _popup() -> PopupList:
	for child in Ui.get_children():
		if child is PopupList and not child.is_queued_for_deletion():
			return child
	return null


func durin_copy() -> Hero:
	return HeroFile.load_file(HeroFile.PREMADE_DIR + "DURIN.d2c")


func _click(pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _clear_dir(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))


func _shot(name_part: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1


## Kampffigur: Vorschau neben dem Geschlecht, Wahl nach Klasse oder aus allen, Mitwechseln bei Klasse und Geschlecht, Speichern
func _check_figures(generation: CharacterGeneration, creation: HeroCreation) -> void:
	var hero := creation.hero
	var group := PortraitCatalog.group(hero.hero_class)
	var view: FigureView = generation.get_node("%FigureImage")
	_expect(hero.figure == null and view.figure == hero.class_figure(), "Kampffigur: Vorschau zeigt die Figur der Klasse")
	generation._open_figures()
	await _frames(3)
	var picker: FigurePicker = generation.get_node("%FigurePicker")
	var shown := picker.figure_names()
	_expect(picker.visible and shown == FigureCatalog.names(group, hero.gender) and shown.size() == 3,
		"Kampffigur: zwei passende zur Wahl (%s)" % ", ".join(shown))
	await _shot("figures")
	picker.get_node("%ShowAll").button_pressed = true
	await _frames(2)
	_expect(picker.figure_names().size() == 60, "Kampffigur: alle 60 zur Wahl (%d)" % picker.figure_names().size())
	await _shot("figures_all")
	picker.pick(FigureCatalog.name_for(group, hero.uses_female_forms(), 1))
	await _frames(2)
	_expect(not picker.visible and view.figure == hero.figure and FigureCatalog.name_of(hero.figure).ends_with("_2"), "Kampffigur gewählt")
	await _shot("figure_chosen")
	var copy := HeroFile.decode(JSON.parse_string(JSON.stringify(HeroFile.encode(hero))))
	_expect(copy.figure == hero.figure, "Kampffigur in der Heldendatei")
	var gender := hero.gender
	generation._set_gender(Hero.Gender.FEMALE)
	_expect(FigureCatalog.name_of(hero.figure) == FigureCatalog.name_for(group, true, 1), "Kampffigur wechselt mit dem Geschlecht")
	generation._set_gender(Hero.Gender.MALE)
	_expect(FigureCatalog.name_of(hero.figure) == FigureCatalog.name_for(group, false, 1), "… und zurück")
	var other := FigureCatalog.name_for(1 if group != 1 else 2, true)
	hero.figure = FigureCatalog.load_figure(other)
	generation._set_gender(Hero.Gender.FEMALE)
	_expect(FigureCatalog.name_of(hero.figure) == other, "Figur einer anderen Klasse bleibt")
	generation._set_gender(gender)
	hero.figure = FigureCatalog.load_figure(FigureCatalog.name_for(group, hero.uses_female_forms(), 1))
	generation._refresh()
	# Gleiche Animationen wie die Figur des Originals: Namen, Bildzahlen, Bildmarken
	for figure_name in FigureCatalog.names(0, Hero.Gender.DIVERSE):
		if not FigureCatalog.is_own(figure_name):
			continue
		var own := FigureCatalog.load_figure(figure_name)
		var original := FigureCatalog.load_figure(FigureCatalog.original_of(figure_name))
		var same := own.get_animation_names() == original.get_animation_names() and own.markers == original.markers
		for animation in original.get_animation_names():
			same = same and own.has_animation(animation) and own.get_frame_count(animation) == original.get_frame_count(animation)
		_expect(same, "%s: Animationen wie das Original" % figure_name)
