extends Node
## Prüfung des Imports aus der Schicksalsklinge (G13.1c, `Dsa1Import`, `docs/regeln/IMPORT_DSA1.md`):
##
## - ein künstlicher DSA1-Spielstand (immer): Auswahl der Gruppe, Namen, Zeitgeber, Inventarplätze, Löschliste,
##   Mengen, Magierstab bei vollem Gepäck, verbotene Ausrüstung, Gürtel aus der Hand, MR ohne DSA1-Boni, Geld (A68),
##   AT/PA-Verteilung, altes Portrait im Ordner `portraits`, Kampffigur;
## - die echten Stände in `gamedata_dsa1/GAMES/` (nur wenn vorhanden, nicht im Repo): Namen, Köpfe über HSUMS wie im
##   Original, Grimring gelöscht, Gruppenkasse, AT/PA passen zu den Talenten.
##
## - der Bildschirm `Dsa1ImportScreen`: Zeilen, Geschlecht mit Kampffigur, alte Portraits an und aus, Ergebnis; ohne
##   `--headless` Bild nach `screens/dsa1_import.png`.
##
##     Godot --headless --path godot res://tests/CheckDsa1Import.tscn

const REAL_DIR := "../gamedata_dsa1/GAMES/"
const TEST_PORTRAITS := "user://test_portraits_dsa1"
## Erwartete Köpfe (nachgerechnet, IMPORT_DSA1.md 2.)
const REAL_HEADS := {
	"FERTIG__.GAM": {"Arbosch": 60, "Hjaldis": 55, "Rhenaya": 30, "Sternenschw": 107, "Talimee": 117, "Yarano": 96},
	"SCHWEIF_.GAM": {"Bodo": 60, "Celine": 7, "Kalten": 97, "Lilly": 116, "Thor": 50, "Toma": 26},
}

var _errors := 0


func _ready() -> void:
	PortraitCatalog.directory_override = TEST_PORTRAITS
	_clear_portraits()
	var cap := Settings.rules.dsa1_import_money_cap
	_check_synthetic()
	_check_real()
	await _check_screen()
	Settings.rules.dsa1_import_money_cap = cap
	_clear_portraits()
	PortraitCatalog.directory_override = ""
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _expect(condition: bool, text: String) -> void:
	if condition:
		print("  ok   ", text)
	else:
		_errors += 1
		printerr("  FEHLER ", text)


func _clear_portraits() -> void:
	if DirAccess.dir_exists_absolute(TEST_PORTRAITS):
		for file in DirAccess.get_files_at(TEST_PORTRAITS):
			DirAccess.remove_absolute(TEST_PORTRAITS.path_join(file))


## --- Künstlicher Spielstand ------------------------------------------------------------------------

const SIZE := 0x6DA
const START := 0x2000


func _save(records: Array[PackedByteArray], timers: PackedByteArray = PackedByteArray()) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(START)
	var header := Dsa1Import.HEADER.to_ascii_buffer()
	for i in header.size():
		data[i] = header[i]
	data[0x0C] = 1
	data[0x0D] = 1
	data[0x0E] = 3
	data[0x0F] = 1
	data.encode_u32(Dsa1Import.HEROES_POINTER, START)
	for i in timers.size():
		data[Dsa1Import.TIMERS + i] = timers[i]
	for record in records:
		data.append_array(record)
	return data


func _hero(display_name: String, type: int, female: bool, position: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	var text := display_name.to_ascii_buffer()
	for i in text.size():
		b[i] = text[i]
		b[Dsa1Import.NAME + i] = text[i]
	b[Dsa1Import.TYPE] = type
	b[Dsa1Import.GENDER] = 1 if female else 0
	b[0x27] = 7
	b.encode_u32(0x28, 3000)
	b.encode_s32(Dsa1Import.MONEY, 73757)
	for i in 7:
		b[Dsa1Import.ATTRIBUTES + 3 * i] = 12
		b[Dsa1Import.ATTRIBUTES + 3 * i + 1] = 12
		b[Dsa1Import.NEGATIVE + 3 * i] = 4
		b[Dsa1Import.NEGATIVE + 3 * i + 1] = 4
	b.encode_s16(0x5E, 40)
	b.encode_s16(0x60, 35)
	b.encode_s16(0x62, 30)
	b.encode_s16(0x64, 30)
	b[Dsa1Import.MR] = 6
	b[Dsa1Import.ATPA_BASE] = 7
	# Schwerter (Waffengattung 3): Talent 6, verteilt 4 auf AT, 2 auf PA
	b[Dsa1Import.SKILLS + 3] = 6
	b[Dsa1Import.AT + 3] = 7 + 4
	b[Dsa1Import.PA + 3] = 7 + 2
	b[Dsa1Import.GROUP_POS] = position
	b[0x79] = 2   # Kampfart aggressiv (B-51)
	# Portrait: Farben 0x20–0x3F
	for i in 1024:
		b[Dsa1Import.PORTRAIT + i] = 0x20 + i % 32
	return b


func _put(b: PackedByteArray, slot: int, item_index: int, count := 1, flags := 0) -> void:
	var o := Dsa1Import.INVENTORY + slot * Dsa1Import.SLOT_SIZE
	b.encode_s16(o, item_index)
	b.encode_s16(o + 2, count)
	b[o + 4] = flags


func _check_synthetic() -> void:
	print("Künstlicher Spielstand")
	_expect(Dsa1Import.read_bytes(PackedByteArray([1, 2, 3])).error != "", "kein Spielstand wird abgelehnt")
	var warrior := _hero("THORWULF", Hero.HeroClass.WARRIOR, false, 1)
	_put(warrior, 3, 181)            # Grimring, rechte Hand: gelöscht
	_put(warrior, 4, 183)            # Kraftgürtel, linke Hand: an den Gürtel, KK +5
	_put(warrior, 2, 80)             # Körper → Torso
	_put(warrior, 7, 191)            # DSA1-Dokument (Rezeptbuch in DSA2): gelöscht
	_put(warrior, 8, 36, 3)          # Schreibzeug: 10
	_put(warrior, 9, 165)            # roter Ring im Gepäck
	_put(warrior, 10, 163)           # blaues Amulett im Gepäck (DSA1-MR +5 eingerechnet)
	warrior[Dsa1Import.MR] = 6 + 5
	_put(warrior, 11, 255)           # ungültig
	var mage := _hero("MAGUS", Hero.HeroClass.MAGE, true, 2)
	_put(mage, 2, 80)                # Kettenhemd? Magier dürfen es nicht → Rucksack
	for slot in range(7, 23):
		_put(mage, slot, 45)         # Rucksack voll (Proviant)
	_put(mage, 7, 133)               # alter Zauberstab: gelöscht
	mage[0x7B] = 5                   # Zeitgeber-Kennung
	var outsider := _hero("FREMDER", Hero.HeroClass.ROGUE, false, 0)
	var npc := _hero("ARDORA", Hero.HeroClass.WARRIOR, true, 3)
	npc[Dsa1Import.NPC_ID] = 2
	# Ein Zeitgeber für MAGUS: MU +2 (Feld 0x35), wird zurückgenommen
	var timers := PackedByteArray()
	timers.resize(16)
	timers.encode_s32(0, 100)
	timers.encode_u16(4, 0x35)
	timers[6] = 5
	timers[7] = 2
	mage[0x35] = 14
	Settings.rules.dsa1_import_money_cap = true
	# Kraftgürtel wie im Original (A86 DSA2: wirkt angelegt immer), unabhängig von der settings.cfg des Nutzers
	var belt_rule := Settings.rules.power_belt_permanent
	Settings.rules.power_belt_permanent = true
	var result := Dsa1Import.read_bytes(_save([warrior, outsider, mage, npc], timers))
	_expect(result.error.is_empty(), "lesbar (%s)" % result.error)
	_expect(result.entries.size() == 2, "nur Gruppenhelden ohne NPC: %d" % result.entries.size())
	if result.entries.size() != 2:
		Settings.rules.power_belt_permanent = belt_rule
		return
	var w := result.entries[0].hero
	var m := result.entries[1].hero
	_expect(w.character_name == "Thorwulf", "Name: %s" % w.character_name)
	_expect(result.purse == 2000, "Kasse begrenzt: %d" % result.purse)
	_expect(not w.has_item(181) and "Grimring" in result.entries[0].removed, "Grimring gelöscht")
	_expect(not w.has_item(191), "191 gelöscht (Fehler des Originals)")
	_expect(not w.has_item(255), "ungültige Nummer gelöscht")
	_expect(w.item_at("14_BellySlot") != null and w.item_at("14_BellySlot").item_index == 183, "Kraftgürtel am Gürtel")
	_expect(w.attribute("KK") == 17, "KK mit Kraftgürtel: %d" % w.attribute("KK"))
	Settings.rules.power_belt_permanent = false
	w.update_power_belt()
	_expect(w.attribute("KK") == 12, "KK mit Kraftgürtel (modern, nicht aktiviert): %d" % w.attribute("KK"))
	Settings.rules.power_belt_permanent = belt_rule
	w.update_power_belt()
	_expect(w.item_at("09_TorsoSlot") != null and w.item_at("09_TorsoSlot").item_index == 80, "Körper → Torso")
	_expect(w.count_at(w.slot_of(36)) == 10, "Schreibzeug 10")
	_expect(w.magic_resistance == 6, "MR-Grundwert ohne DSA1-Amulett: %d" % w.magic_resistance)
	# A116: das blaue Amulett liegt im Rucksack und wirkt dort nur nach DSA2
	var pack_rule := Settings.rules.jewellery_works_in_pack
	Settings.rules.jewellery_works_in_pack = true
	_expect(w.total_magic_resistance() == 11, "MR gesamt mit Amulett: %d" % w.total_magic_resistance())
	Settings.rules.jewellery_works_in_pack = false
	_expect(w.total_magic_resistance() == 6, "MR gesamt, Amulett nur im Rucksack: %d" % w.total_magic_resistance())
	Settings.rules.jewellery_works_in_pack = pack_rule
	_expect(w.attack_style == Hero.AttackStyle.NORMAL, "Kampfart normal (B-51)")
	var sword := Hero.WeaponType.SWORDS
	_expect(w.attack_values[Hero.WEAPON_TYPE_NAMES[sword]] - w.attack_base == 4
		and w.parry_values[Hero.WEAPON_TYPE_NAMES[sword]] - w.parry_base == 2, "AT/PA-Verteilung bleibt 4/2")
	_expect(w.figure != null, "Kampffigur")
	_expect(result.entries[0].matched_head < 0 and w.portrait_source.is_empty(), "unbekanntes Bild: kein Kopf")
	_expect(m.item_at(Hero.RIGHT_HAND_SLOT) != null and m.item_at(Hero.RIGHT_HAND_SLOT).item_index == 133,
		"Magierin: neuer Zauberstab in der rechten Hand")
	_expect(m.attributes["MU"] == 12, "Zeitgeber zurückgenommen: MU %d" % m.attributes["MU"])
	_expect(m.item_at("09_TorsoSlot") == null, "verbotene Rüstung nicht am Körper")
	_expect(m.gender == Hero.Gender.FEMALE, "Geschlecht")
	Settings.rules.dsa1_import_money_cap = false
	result = Dsa1Import.read_bytes(_save([warrior, mage]))
	_expect(result.purse == 73757, "Kasse ohne Begrenzung (A68 aus): %d" % result.purse)
	# Altes Portrait: Datei im Ordner, danach wählbar
	var entry := result.entries[0]
	Dsa1Import.use_old_portrait(entry)
	_expect(PortraitCatalog.is_custom(entry.hero.portrait_source) and entry.hero.portrait != null,
		"altes Portrait: %s" % entry.hero.portrait_source)
	_expect("dsa1_thorwulf.png" in PortraitCatalog.custom_files(), "Bild bleibt im Ordner portraits")
	Dsa1Import.use_old_portrait(entry)
	_expect(PortraitCatalog.custom_files().size() == 1, "gleiches Bild nicht doppelt")
	var color := entry.portrait_image.get_pixel(3, 0)
	_expect(color.is_equal_approx(Color8(0x3c * 255 / 63, 0x30 * 255 / 63, 0x28 * 255 / 63)), "Palette 0x23: %s" % color)


## --- Echte Spielstände -----------------------------------------------------------------------------

func _check_real() -> void:
	var directory := ProjectSettings.globalize_path("res://").path_join(REAL_DIR)
	if not DirAccess.dir_exists_absolute(directory):
		print("Keine echten Spielstände in %s – übersprungen" % directory)
		return
	Settings.rules.dsa1_import_money_cap = true
	for file: String in REAL_HEADS:
		var path := directory.path_join(file)
		if not FileAccess.file_exists(path):
			print("%s fehlt – übersprungen" % file)
			continue
		print(file)
		var result := Dsa1Import.read_file(path)
		_expect(result.error.is_empty() and result.entries.size() == 6, "6 Helden (%s)" % result.error)
		_expect(result.purse == 6000, "Kasse 6 × 1000 Heller: %d" % result.purse)
		var heads: Dictionary = REAL_HEADS[file]
		for entry in result.entries:
			var hero := entry.hero
			_expect(heads.get(hero.character_name, -2) == entry.matched_head,
				"%s: Kopf %d" % [hero.character_name, entry.matched_head])
			_expect(not hero.has_item(181), "%s ohne Grimring" % hero.character_name)
			for i in Hero.WEAPON_TYPE_NAMES.size():
				var type_name: String = Hero.WEAPON_TYPE_NAMES[i]
				var spread: int = hero.attack_values.get(type_name, 0) - hero.attack_base \
					+ hero.parry_values.get(type_name, 0) - hero.parry_base
				if spread != hero.skills.get(type_name, 0):
					_expect(false, "%s %s: AT/PA %d ≠ Talent %d" % [hero.character_name, type_name, spread,
						hero.skills.get(type_name, 0)])
			_expect(hero.figure != null and hero.portrait != null, "%s: Figur und Portrait" % hero.character_name)
			print("    %s: %s, Stufe %d, MR %d (%d), entfernt: %s" % [hero.character_name, hero.class_title(),
				hero.level, hero.magic_resistance, hero.total_magic_resistance(), ", ".join(entry.removed)])


## --- Bildschirm ------------------------------------------------------------------------------------

const SCREEN := "res://ui/new_game/Dsa1ImportScreen.tscn"
const TEST_SAVE := "user://test_dsa1.gam"


func _check_screen() -> void:
	print("Bildschirm")
	Settings.rules.dsa1_import_money_cap = true
	var path := TEST_SAVE
	var real := ProjectSettings.globalize_path("res://").path_join(REAL_DIR).path_join("SCHWEIF_.GAM")
	if FileAccess.file_exists(real):
		path = real
	else:
		var out := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
		out.store_buffer(_save([_hero("THORWULF", Hero.HeroClass.WARRIOR, false, 1),
			_hero("MAGUS", Hero.HeroClass.MAGE, true, 2)]))
		out.close()
	var screen: Dsa1ImportScreen = load(SCREEN).instantiate()
	add_child(screen)
	await get_tree().process_frame
	_expect(screen.get_node("%Start").disabled and not screen.get_node("%OldPortraits").visible, "ohne Datei: kein Start")
	screen.load_file(path)
	await get_tree().process_frame
	var heroes := screen.heroes()
	_expect(screen.get_node("%HeroList").get_child_count() == heroes.size() and not heroes.is_empty(),
		"je Held eine Zeile: %d" % heroes.size())
	_expect(heroes.all(func(hero: Hero) -> bool: return hero.money_heller == 0), "Geld nur in der Kasse")
	var first := heroes[0]
	var was_female := first.uses_female_forms()
	screen._set_gender(Hero.Gender.MALE if was_female else Hero.Gender.FEMALE, first)
	var figure_name := first.figure.resource_path.get_file() if first.figure != null else ""
	_expect(first.uses_female_forms() != was_female and figure_name.begins_with("w_" if not was_female else "m_"),
		"Geschlecht gewechselt, Figur %s" % figure_name)
	screen.get_node("%OldPortraits").button_pressed = true
	_expect(heroes.all(func(hero: Hero) -> bool: return PortraitCatalog.is_custom(hero.portrait_source)),
		"alte Portraits an")
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await get_tree().process_frame
		var image := get_viewport().get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path("res://").path_join("../screens/dsa1_import.png"))
	screen.get_node("%OldPortraits").button_pressed = false
	var matched := screen.entries().filter(func(entry: Dsa1Import.Entry) -> bool: return entry.matched_head >= 0)
	_expect(matched.all(func(entry: Dsa1Import.Entry) -> bool:
		return entry.hero.portrait_source == PortraitCatalog.nlt_source(entry.matched_head)), "alte Portraits aus")
	var state := {"result": null}
	screen.finished.connect(func(result: Dictionary) -> void: state.result = result)
	screen._confirm()
	_expect(state.result is Dictionary and state.result.heroes.size() == heroes.size()
		and int(state.result.purse) == heroes.size() * 1000, "Ergebnis: Helden und Kasse")
	screen.queue_free()
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
