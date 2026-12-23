extends Node
## Headless-Pruefung des Charakter-Datenmodells.
##
## Laedt alle aus `tools/chr.py export` erzeugten Helden-Ressourcen, prueft
## die Regelzusammenhaenge nach und legt eine Testgruppe in `GameState` an.
## Beendet sich mit Exitcode 0 (alles in Ordnung) oder 1 (Abweichung).
##
##     Godot --headless --path godot res://tests/CheckCharacters.tscn

const HEROES_DIR := "res://assets/nlt/characters/pre-made/heroes"

var _errors: int = 0


func _ready() -> void:
	var paths := _hero_paths()
	if paths.is_empty():
		print("Keine Helden in %s - erst 'python tools/chr.py export ...' "
			% HEROES_DIR + "laufen lassen. Pruefung uebersprungen.")
		get_tree().quit(0)
		return

	print("%d Helden gefunden." % paths.size())
	var loaded: Array[Hero] = []
	for path in paths:
		var hero := GameState.load_hero(path)
		if hero == null:
			_complain("%s laedt nicht als Held." % path)
			continue
		loaded.append(hero)
		_check_hero(hero)

	_check_groups(loaded)
	if not loaded.is_empty():
		_check_inventory(loaded[0].duplicate(true) as Hero)
	print("Pruefung beendet, %d Abweichung(en)." % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _complain(text: String) -> void:
	_errors += 1
	printerr("FEHLER: " + text)


func _hero_paths() -> PackedStringArray:
	var result := PackedStringArray()
	var directory := DirAccess.open(HEROES_DIR)
	if directory == null:
		return result
	for file in directory.get_files():
		# Im Export liegen .tres neben .png; ausserhalb des Editors haengt
		# an importierten Dateien zusaetzlich ".remap" bzw. ".import".
		var file_name := file.trim_suffix(".remap")
		if file_name.ends_with(".tres"):
			result.append(HEROES_DIR.path_join(file_name))
	result.sort()
	return result


func _check_hero(hero: Hero) -> void:
	var caption := hero.character_name

	if hero.attributes.size() != 7 or hero.negative_attributes.size() != 7:
		_complain("%s: Eigenschaftsfelder haben nicht 7 Eintraege." % caption)
	if hero.skills.size() != 52:
		_complain("%s: %d Talente statt 52." % [caption, hero.skills.size()])
	if hero.spells.size() != 85:
		_complain("%s: %d Zauber statt 85." % [caption, hero.spells.size()])
	if hero.portrait == null:
		# Erwartet bei aus .GAM exportierten Helden: der CHAR-Block eines
		# Spielstands enthaelt kein Portrait (siehe docs/formate/CHR_GAM.md
		# Abschnitt 3), nur .CHR-Dateien tragen eins mit.
		print("  Hinweis: %s hat kein Portraet (aus .GAM exportiert)." % caption)
	else:
		_check_portrait(caption, "bild", hero.portrait)
		if hero.portrait_wounded == null:
			_complain("%s: kein Krank-/Verwundet-Portraet verknuepft." % caption)
		else:
			_check_portrait(caption, "bild_verwundet", hero.portrait_wounded)
		if hero.portrait_dead == null:
			_complain("%s: kein Tot-Portraet verknuepft." % caption)
		else:
			_check_portrait(caption, "bild_tot", hero.portrait_dead)

	# Angriff- und Parade-Grundwert muessen den *richtigen*, getrennten
	# Pen-&-Paper-Formeln folgen (MU+GE+KK)/5 bzw. (IN+GE+KK)/5 - siehe
	# character.gd fuer die bewusste Abweichung vom Original-Bug.
	var expected_attack := hero.compute_attack_base()
	if hero.attack_base != expected_attack:
		_complain("%s: Angriff-Basis %d, Formel ergibt %d."
			% [caption, hero.attack_base, expected_attack])
	var expected_parry := hero.compute_parry_base()
	if hero.parry_base != expected_parry:
		_complain("%s: Parade-Basis %d, Formel ergibt %d."
			% [caption, hero.parry_base, expected_parry])

	# Die auf Attacke und Parade verteilten Punkte muessen zusammen genau
	# den Waffentalentwert ergeben.
	for skill_name in Hero.WEAPON_TYPE_NAMES:
		if not hero.skills.has(skill_name):
			_complain("%s: Waffentalent '%s' fehlt." % [caption, skill_name])
			continue
		if not (hero.attack_values.has(skill_name) and hero.parry_values.has(skill_name)):
			_complain("%s: '%s' fehlt in Attacke/Parade." % [caption, skill_name])
			continue
		var distributed := (hero.attack_values[skill_name] - hero.attack_base) \
			+ (hero.parry_values[skill_name] - hero.parry_base)
		if distributed != hero.skill(skill_name):
			_complain("%s/%s: verteilt %d, Talentwert %d."
				% [caption, skill_name, distributed, hero.skill(skill_name)])

	# Magiebegabte muessen Astralenergie haben, Nichtmagier keine.
	if hero.is_spellcaster() and hero.max_astral <= 0:
		_complain("%s: magische Klasse ohne Astralenergie." % caption)
	if not hero.is_spellcaster() and hero.max_astral > 0:
		_complain("%s: nichtmagische Klasse mit Astralenergie." % caption)

	print("  %-16s %-10s LE %d  AE %d  Angriff-Basis %d  Parade-Basis %d"
		% [caption, Hero.HeroClass.keys()[hero.hero_class], hero.life,
			hero.astral_energy, hero.attack_base, hero.parry_base])


func _check_portrait(caption: String, field_name: String, portrait: Texture2D) -> void:
	if portrait.get_width() != 32 or portrait.get_height() != 32:
		_complain("%s: %s ist %dx%d statt 32x32."
			% [caption, field_name, portrait.get_width(), portrait.get_height()])


func _check_groups(heroes: Array[Hero]) -> void:
	GameState.new_game()
	if GameState.groups.size() != GameState.GROUP_COUNT:
		_complain("GameState hat %d Gruppen statt %d."
			% [GameState.groups.size(), GameState.GROUP_COUNT])

	for i in mini(heroes.size(), Party.MAX_MEMBERS):
		if not GameState.add_hero(heroes[i], 0):
			_complain("Held %d liess sich nicht in Gruppe 1 aufnehmen." % i)
	if GameState.active().members.size() != mini(heroes.size(), 6):
		_complain("Gruppe 1 hat %d Mitglieder." % GameState.active().members.size())

	# Eine volle Gruppe nimmt keinen siebten Helden mehr auf.
	if heroes.size() >= 6:
		var seventh := heroes[0].duplicate(true) as Hero
		if GameState.add_hero(seventh, 0):
			_complain("Gruppe 1 nahm einen siebten Helden auf.")

	# Aufteilen: den letzten Helden in Gruppe 2 umsetzen.
	if not GameState.active().members.is_empty():
		var wanderer: Hero = GameState.active().members.back()
		GameState.move_hero(wanderer, 1)
		if wanderer.group != 2 or not GameState.groups[1].members.has(wanderer):
			_complain("%s steht nach dem Umsetzen nicht in Gruppe 2."
				% wanderer.character_name)
		if GameState.groups[0].members.has(wanderer):
			_complain("%s steht nach dem Umsetzen noch in Gruppe 1."
				% wanderer.character_name)
		if wanderer.group_position != 1:
			_complain("%s hat in Gruppe 2 Platz %d statt 1."
				% [wanderer.character_name, wanderer.group_position])

	# Geladene Helden muessen eigene Kopien sein, keine geteilte Ressource.
	if heroes.size() >= 2:
		var before := heroes[1].life
		heroes[0].change_life(-5)
		if heroes[1].life != before:
			_complain("Helden teilen sich ihre Lebensenergie.")

	print("  GameState: Gruppe 1 = %d, Gruppe 2 = %d, Uhrzeit %s"
		% [GameState.groups[0].members.size(),
			GameState.groups[1].members.size(), World.clock.clock_text()])


## Inventar-API (G1.2): jede Aenderung meldet `EventBus.inventory_changed` und berechnet die
## Bewegungspunkte neu; Stapel zaehlen beim Gewicht mit.
func _check_inventory(hero: Hero) -> void:
	for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	var changes := [0]
	var on_change := func(changed: Hero) -> void:
		if changed == hero:
			changes[0] += 1
	EventBus.inventory_changed.connect(on_change)
	if hero.carried_weight() != 0 or hero.movement_points != 8:
		_complain("Leeres Inventar: Last %d, BP %d (erwartet 0, 8)" % [hero.carried_weight(),
			hero.movement_points])
	var arrow := Database.item(10)   # Pfeil, stapelbar, 4 Unzen
	hero.set_slot("InventorySlot_0", arrow, 12)
	if hero.count_at("InventorySlot_0") != 12 or hero.carried_weight() != 12 * arrow.weight_ounces:
		_complain("Stapel: %d Stueck, Last %d" % [hero.count_at("InventorySlot_0"), hero.carried_weight()])
	hero.remove_one("InventorySlot_0")
	if hero.count_at("InventorySlot_0") != 11:
		_complain("remove_one: %d statt 11 Pfeile" % hero.count_at("InventorySlot_0"))
	# Schwert dazu (80 U.), dann so viele Pfeile, dass die Last ueber KK x 110 liegt: 1 BP
	hero.add_to_backpack(Database.item(1))
	if hero.item_at("InventorySlot_1") == null:
		_complain("add_to_backpack: Schwert nicht im ersten freien Platz")
	@warning_ignore("integer_division")
	hero.set_slot("InventorySlot_0", arrow, hero.attribute("KK") * 110 / arrow.weight_ounces)
	if hero.movement_points != 1:
		_complain("Ueberladen (%d/%d U.): BP %d statt 1" % [hero.carried_weight(),
			GameState.rules.carrying.max_load(hero), hero.movement_points])
	if changes[0] < 3:
		_complain("inventory_changed kam nur %d-mal" % changes[0])
	EventBus.inventory_changed.disconnect(on_change)
