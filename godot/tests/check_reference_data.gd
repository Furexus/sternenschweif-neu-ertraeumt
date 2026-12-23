extends Node
## Headless-Pruefung der Referenzdaten (G1.1): laedt alle Talente, Heldenklassen und Gebaeude
## ueber `Database`, prueft Stichproben und die Slot-Regeln (`Item.fits_body_slot`).
## Exitcode 0 = alles in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckReferenceData.tscn

const BUILDING_COUNTS := {"shop": 25, "inn": 28, "tavern": 27, "healer": 10, "smith": 13,
	"temple": 29, "brothel": 5}

var _errors := 0


func _ready() -> void:
	_check_talents()
	_check_hero_classes()
	_check_buildings()
	_check_slot_rules()
	print("Referenzdaten: %d Fehler" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _fail(text: String) -> void:
	_errors += 1
	push_error(text)


func _check_talents() -> void:
	var total := 0
	for category in Talent.Category.values():
		total += Database.talents(category).size()
	if total != 52:
		_fail("Talente: %d statt 52" % total)
	if Database.talents(Talent.Category.BODY).size() != 10:
		_fail("Koerpertalente: %d statt 10" % Database.talents(Talent.Category.BODY).size())
	var self_control := Database.talent("Selbstbeherrschung")
	if self_control == null or self_control.trio != PackedStringArray(["MU", "KK", "KK"]):
		_fail("Selbstbeherrschung: %s" % (str(self_control.trio) if self_control else "fehlt"))
	if not Database.talent("Schwerter").melee or Database.talent("Schwerter").trio.size() != 0:
		_fail("Schwerter: kein Nahkampftalent ohne Probe")


func _check_hero_classes() -> void:
	for id in Hero.HeroClass.values():
		if Database.hero_class(id) == null:
			_fail("Heldenklasse %d fehlt" % id)
	var mage := Database.hero_class(Hero.HeroClass.MAGE)
	if not mage.spellcaster or mage.spell_increases != 40 or mage.display_name(Hero.Gender.FEMALE) != "Magierin":
		_fail("Magier: falsche Werte")
	if Database.hero_class(Hero.HeroClass.WARRIOR).spellcaster:
		_fail("Krieger zauberkundig")
	var yazinda := GameState.load_hero("res://assets/nlt/characters/pre-made/heroes/YAZINDA.tres")
	if yazinda.class_title() != "Streunerin":
		_fail("Yazinda: %s statt Streunerin" % yazinda.class_title())


func _check_buildings() -> void:
	for kind in BUILDING_COUNTS:
		for index in BUILDING_COUNTS[kind]:
			if Database.building(kind, index) == null:
				_fail("Gebaeude %s %d fehlt" % [kind, index])
	var shop := Database.building("shop", 3) as ShopData
	if shop == null or shop.kind != ShopData.Kind.GENERAL or shop.extra_items.size() != 3 \
			or shop.extra_items[0].item_index != 49:
		_fail("Laden 3: Art oder Zusatzgegenstaende falsch")
	var healer := Database.building("healer", 3) as HealerData
	if healer == null or healer.failure_percent != 9:
		_fail("Heiler 3: Fehlschlag falsch")


func _check_slot_rules() -> void:
	# [Gegenstand, Platz, passt]
	var cases := [
		[1, "03_HandRSlot", true], [1, "11_HandLSlot", true], [1, "09_TorsoSlot", false],
		[53, "09_TorsoSlot", true], [53, "00_HeadSlot", false], [53, "11_HandLSlot", true],
		[196, "00_HeadSlot", true], [49, "05_LegsSlot", true], [50, "13_FootSlot", true],
		[165, "04_FingerRSlot", true], [165, "12_FingerLSlot", true], [165, "07_NeckSlot", false],
		[182, "14_BellySlot", true], [215, "07_NeckSlot", true], [323, "02_WristRSlot", true],
		[323, "10_WristLSlot", true], [217, "00_HeadSlot", true], [75, "08_ShoulderSlot", true],
		[1, "InventorySlot_3", true],
	]
	for case in cases:
		var item := Database.item(case[0])
		if item.fits_body_slot(case[1]) != case[2]:
			_fail("%s auf %s: %s erwartet" % [item.item_name, case[1], case[2]])
