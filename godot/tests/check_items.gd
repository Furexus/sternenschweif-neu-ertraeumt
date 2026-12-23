extends Node
## Headless-Pruefung der Gegenstands-Ressourcen.
##
## Laedt alle aus `tools/items.py export` erzeugten Item-Ressourcen, prueft
## Anzahl, Klassenzuordnung und Icons nach. Beendet sich mit Exitcode 0
## (alles in Ordnung) oder 1 (Abweichung).
##
##     Godot --headless --path godot res://tests/CheckItems.tscn

const ITEMS_DIR := "res://assets/nlt/items"
## 353 aus ITEMS.DAT (0–352); die eigenen Gegenstände des Ports liegen in res://items/own/ ab Item.OWN_FIRST
const EXPECTED_COUNT := 353
const OWN_DIR := "res://items/own"
const OWN_EXPECTED: Array[int] = [400, 401, 402, 403]
## Diese beiden Eintraege haben laut ITEMS.DAT kein Icon (siehe item.gd).
const WITHOUT_ICON := [0, 352]

var _errors: int = 0


func _ready() -> void:
	var paths := _item_paths()
	if paths.is_empty():
		print("Keine Items in %s - erst 'python tools/items.py export ...' "
			% ITEMS_DIR + "laufen lassen. Pruefung uebersprungen.")
		get_tree().quit(0)
		return

	print("%d Item-Ressourcen gefunden." % paths.size())
	if paths.size() != EXPECTED_COUNT:
		_complain("%d Ressourcen gefunden, erwartet %d." % [paths.size(), EXPECTED_COUNT])

	var per_class := {}
	var seen_indices := {}
	for path in paths:
		var item := load(path) as Item
		if item == null:
			_complain("%s laedt nicht als Item." % path)
			continue
		_check_item(item)
		per_class[item.get_script().get_global_name()] = \
			per_class.get(item.get_script().get_global_name(), 0) + 1
		if seen_indices.has(item.item_index):
			_complain("item_index %d kommt mehrfach vor." % item.item_index)
		seen_indices[item.item_index] = true

	for i in EXPECTED_COUNT:
		if not seen_indices.has(i):
			_complain("item_index %d fehlt." % i)

	# Eigene Gegenstände: Nummer im Dateinamen = item_index, ab Item.OWN_FIRST, über die Datenbank erreichbar
	var own := {}
	for file_name in DirAccess.get_files_at(OWN_DIR):
		if not file_name.ends_with(".tres"):
			continue
		var own_item := load(OWN_DIR.path_join(file_name)) as Item
		if own_item == null or own_item.item_index != file_name.left(3).to_int() or own_item.item_index < Item.OWN_FIRST:
			_complain("eigener Gegenstand %s: Nummer passt nicht." % file_name)
		elif Database.item(own_item.item_index) == null:
			_complain("eigener Gegenstand %d nicht in der Datenbank." % own_item.item_index)
		else:
			own[own_item.item_index] = true
	for i in OWN_EXPECTED:
		if not own.has(i):
			_complain("eigener Gegenstand %d fehlt." % i)
	print("  Aufteilung: %s" % per_class)
	print("Pruefung beendet, %d Abweichung(en)." % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _complain(text: String) -> void:
	_errors += 1
	printerr("FEHLER: " + text)


func _item_paths() -> PackedStringArray:
	var result := PackedStringArray()
	var directory := DirAccess.open(ITEMS_DIR)
	if directory == null:
		return result
	for file in directory.get_files():
		# Im Export liegen .tres neben .png; ausserhalb des Editors haengt
		# an importierten Dateien zusaetzlich ".remap" bzw. ".import".
		var file_name := file.trim_suffix(".remap")
		if file_name.ends_with(".tres"):
			result.append(ITEMS_DIR.path_join(file_name))
	result.sort()
	return result


func _check_item(item: Item) -> void:
	var caption := "%03d %s" % [item.item_index, item.item_name]

	if item.item_name.is_empty():
		_complain("%s: item_name ist leer." % caption)

	if item.item_index in WITHOUT_ICON:
		if item.icon != null:
			_complain("%s: sollte laut Sonderfall kein Icon haben." % caption)
	elif item.icon == null:
		_complain("%s: kein Icon verknuepft." % caption)

	# use_effect_index ist nur bei "benutzbar" belegt (siehe item.gd) -
	# ausser bei den beiden Sonderfaellen ist er sonst immer 0.
	if not item.usable and item.use_effect_index != 0 \
			and not item.item_index in WITHOUT_ICON:
		_complain("%s: use_effect_index gesetzt, obwohl nicht benutzbar." % caption)

	if item.use_text_indices.size() != item.use_texts.size():
		_complain("%s: use_text_indices (%d) und use_texts (%d) unterschiedlich lang."
			% [caption, item.use_text_indices.size(), item.use_texts.size()])
	for text in item.use_texts:
		if text.is_empty():
			_complain("%s: leerer Eintrag in use_texts." % caption)

	if item is Weapon:
		var w := item as Weapon
		if w.weapon_skill < 0 or w.weapon_skill > Weapon.WeaponSkill.THROWN:
			_complain("%s: weapon_skill %d ausserhalb des gueltigen Bereichs."
				% [caption, w.weapon_skill])
	elif item is Armour:
		var r := item as Armour
		if not Armour.ArmourType.values().has(r.armour_type):
			_complain("%s: armour_type %d ist kein bekannter Wert."
				% [caption, r.armour_type])
	elif item is Food:
		var n := item as Food
		if n.effectiveness_percent < 0 or n.effectiveness_percent > 100:
			_complain("%s: effectiveness_percent %d ausserhalb 0-100."
				% [caption, n.effectiveness_percent])
	elif item is Consumable:
		var c := item as Consumable
		if c.kind < 0 or c.kind > Consumable.ConsumableKind.POTION:
			_complain("%s: kind %d ausserhalb des gueltigen Bereichs."
				% [caption, c.kind])
