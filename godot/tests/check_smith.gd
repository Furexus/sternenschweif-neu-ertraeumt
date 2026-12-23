extends Node
## Prüfung der Schmieden (`GameState.rules.smith`, G7.5) gegen `docs/regeln/GEBAEUDE.md` 3:
## Öffnungszeit, keine Elfen bei Rowena, was repariert wird und was es kostet, die Werkstatt mit 6
## Stunden Arbeit; dazu die Abnutzung der Rüstung (`ItemRules.wear_armour`, Ignifaxius) mit RS und
## Verkaufspreis. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckSmith.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const GOLDEN_SHIELD := 234
const SWORD := 1
const THROWING_STAR := 17
const CHAIN_SHIRT := 80
const TORSO := "09_TorsoSlot"

var _errors := 0
var _smith: SmithDSA2


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_smith = GameState.rules.smith
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	_check_hours()
	_check_repairs()
	_check_workshop()
	_check_armour_wear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Schmiede 1: Rowena (Gashok), +20 %; Schmiede 2: Xagula, −20 %
func _data(index: int) -> SmithData:
	return Database.building("smith", index) as SmithData


func _check_hours() -> void:
	print("Öffnungszeit und Kundschaft")
	var hour := Clock.HOUR_SECONDS
	_expect(not _smith.is_open(6 * hour - 1) and _smith.is_open(6 * hour) and _smith.is_open(20 * hour)
		and not _smith.is_open(20 * hour + 1), "6 bis 20 Uhr")
	var party := GameState.active()
	var classes: Array = party.members.map(func(member: Hero) -> Hero.HeroClass: return member.hero_class)
	for member in party.members:
		member.hero_class = Hero.HeroClass.WARRIOR
	_expect(not _smith.refuses(_data(1), party), "ohne Elfen: Rowena bedient")
	var hero := party.members[0]
	hero.hero_class = Hero.HeroClass.WOOD_ELF
	_expect(_smith.refuses(_data(1), party) and not _smith.refuses(_data(2), party), "Waldelf: nur Rowena nicht")
	hero.unconscious = true
	_expect(not _smith.refuses(_data(1), party), "bewusstloser Elf zählt nicht")
	hero.unconscious = false
	hero.spell_states[TimedEffect.Kind.DOG_FORM] = 1
	_expect(not _smith.refuses(_data(1), party), "verwandelter Elf (Adler/Wolf) fällt nicht auf")
	hero.spell_states.erase(TimedEffect.Kind.DOG_FORM)
	for i in party.members.size():
		party.members[i].hero_class = classes[i]
	_smith.ban(_data(2))
	_expect(_smith.is_banned(_data(2)) and not _smith.is_banned(_data(1)), "Hausverbot je Schmiede")
	GameState.world.banned_smiths.clear()


func _check_repairs() -> void:
	print("Reparatur")
	var sword := Database.item(SWORD).duplicate() as Weapon
	_expect(not _smith.needs_repair(sword), "heiles Schwert: nichts zu tun")
	sword.broken = true
	_expect(_smith.needs_repair(sword) and _smith.repair_price(_data(2), sword) == 340,
		"zerbrochen: (85 S − 20 %)/2 = 34 S")
	sword.broken = false
	sword.break_counter = sword.break_factor + 1
	_expect(_smith.needs_repair(sword) and _smith.repair_price(_data(2), sword) == 170,
		"Bruchzähler über dem Bruchfaktor: noch einmal halb, 17 S")
	sword.break_counter = -99
	_expect(not _smith.needs_repair(sword), "unzerbrechlich: nichts zu tun")
	var star := Database.item(THROWING_STAR).duplicate() as Weapon
	star.broken = true
	_expect(star.stackable and not _smith.needs_repair(star), "stapelbare Waffe (Wurfstern): nicht")
	var shirt := Database.item(CHAIN_SHIRT).duplicate() as Armour
	_expect(not _smith.needs_repair(shirt), "heile Rüstung: nichts zu tun")
	shirt.wear = 1
	_expect(_smith.needs_repair(shirt) and _smith.repair_price(_data(2), shirt) == 400,
		"abgenutztes Kettenhemd: (200 S − 20 %)/2/2 = 40 S")
	_expect(_smith.done_tomorrow(14 * Clock.HOUR_SECONDS + 1) and not _smith.done_tomorrow(14 * Clock.HOUR_SECONDS),
		"nach 14 Uhr erst morgen fertig")


func _check_workshop() -> void:
	print("Werkstatt")
	var party := GameState.active()
	var smith := _data(2)
	var sword := Database.item(SWORD).duplicate() as Weapon
	sword.broken = true
	sword.magic = true
	sword.poison_type = 1
	sword.poison_doses = 3
	_expect(not _smith.has_work(smith), "leere Werkstatt")
	_smith.hand_over(smith, sword)
	_expect(_smith.has_work(smith) and not _smith.is_ready(smith) and not _smith.has_work(_data(1)),
		"in Arbeit, noch nicht fertig")
	World.clock.advance(6 * Clock.HOUR_SECONDS)
	_expect(not _smith.is_ready(smith), "genau 6 Stunden: noch nicht")
	World.clock.advance(60)
	_expect(_smith.is_ready(smith), "danach fertig")
	var before := _count(party, SWORD)
	var back := _smith.take_back(smith, party)
	_expect(back != null and back is Weapon and not (back as Weapon).broken and _count(party, SWORD) == before + 1
		and not _smith.has_work(smith), "ein heiles Schwert zurück in die Gruppe")
	_expect(back.magic and (back as Weapon).poison_doses == 3 and (back as Weapon).break_counter == 0,
		"F59: dasselbe Stück (magisch, vergiftet), nur heil")
	# F59: auch ein zerbrochener Schild (der goldene, Forum B-04)
	var shield := Database.item(GOLDEN_SHIELD).duplicate() as Armour
	_expect(not _smith.needs_repair(shield), "heiler goldener Schild: nichts zu tun")
	shield.broken = true
	var refuses := Settings.rules.smith_refuses_broken_armour
	Settings.rules.smith_refuses_broken_armour = true
	_expect(not _smith.needs_repair(shield), "A44 DSA2: zerbrochener Schild wird nicht angenommen")
	Settings.rules.smith_refuses_broken_armour = false
	_expect(_smith.needs_repair(shield), "A44 modern: zerbrochener goldener Schild wird angenommen")
	Settings.rules.smith_refuses_broken_armour = refuses
	_smith.hand_over(smith, shield)
	World.clock.advance(6 * Clock.HOUR_SECONDS + 60)
	var mended := _smith.take_back(smith, party) as Armour
	_expect(mended != null and mended.item_index == GOLDEN_SHIELD and not mended.broken, "goldener Schild heil zurück")


func _check_armour_wear() -> void:
	print("Abnutzung der Rüstung")
	var hero := GameState.active().members[1]
	hero.set_slot(TORSO, null)
	var armour := hero.armour
	hero.set_slot(TORSO, Database.item(CHAIN_SHIRT))
	_expect(hero.armour == armour + 4, "Kettenhemd am Leib: RS + 4")
	GameState.rules.items.wear_armour(hero, TORSO, 3)
	var shirt := hero.item_at(TORSO) as Armour
	_expect(shirt.wear == 3 and hero.armour == armour + 1 and (Database.item(CHAIN_SHIRT) as Armour).wear == 0,
		"Ignifaxius 30 Schaden: Abnutzung 3, RS + 1, die Vorlage bleibt heil")
	GameState.rules.items.wear_armour(hero, TORSO, 5)
	_expect(shirt.wear == 4 and hero.armour == armour, "höchstens bis Schutz 0")
	var shop := Database.building("shop", 1) as ShopData
	_expect(GameState.rules.trade.sell_price(shirt, shop) == 1, "abgenutzt: der Laden zahlt 1 Heller")
	hero.set_slot(TORSO, null)
	_expect(hero.armour == armour, "abgelegt: RS wie vorher")


func _count(party: Party, item_index: int) -> int:
	var total := 0
	for hero in party.members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				total += 1
	return total


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("ok     " + label)
	else:
		_errors += 1
		print("FEHLER " + label)
