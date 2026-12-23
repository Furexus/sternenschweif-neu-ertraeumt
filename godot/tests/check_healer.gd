extends Node
## Prüfung der Heiler (`GameState.rules.healer`, G7.5) gegen `docs/regeln/GEBAEUDE.md` 1: Nachtzuschlag,
## Preise mit Aufschlag, Wunden samt dauerhaftem LE-Verlust, Krankheit und Gift mit Erkennen und
## Erfolgswurf je Heiler, Entsteinern. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckHealer.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _healer: HealerDSA2
var _dice: Dice


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_healer = GameState.rules.healer
	_dice = GameState.rules.dice
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	_check_late()
	_check_wounds()
	_check_disease()
	_check_poison()
	_check_petrification()
	_check_lasting_damage()
	_dice.forced.clear()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Heiler 1: −50 %, 1 % Fehlschlag, entsteinert; Heiler 2: +50 %, 12 %
func _healer_data(index: int) -> HealerData:
	return Database.building("healer", index) as HealerData


func _check_late() -> void:
	print("Nachtzuschlag")
	var hour := Clock.HOUR_SECONDS
	_expect(not _healer.is_late(21 * hour) and _healer.is_late(21 * hour + 1), "ab 21 Uhr")
	_expect(_healer.is_late(6 * hour - 1) and not _healer.is_late(6 * hour), "bis 6 Uhr")


func _check_wounds() -> void:
	print("Wunden")
	var cheap := _healer_data(1)
	_expect(cheap.price_percent == -50 and cheap.failure_percent == 1 and cheap.cures_petrification,
		"Heiler 1: −50 %, 1 %, entsteinert")
	var hero: Hero = GameState.active().members[0]
	hero.max_life = 40
	hero.life_loss = 0
	hero.life = 40
	_expect(_healer.wound_price(cheap, hero, false) == 0, "gesund: nichts zu tun")
	hero.life = 30
	hero.life_loss = 2
	_expect(_healer.wound_price(cheap, hero, false) == 750, "(40 − 30) · 5 + 2 · 50 = 150 S, halber Preis 75 S")
	_expect(_healer.wound_price(cheap, hero, true) == 1500, "nachts doppelt")
	_expect(_healer.heal_wounds(hero) == 8 * 60 and hero.life == 40 and hero.life_loss == 0,
		"geheilt samt Verlust, 8 Minuten für 8 fehlende LE")


func _check_disease() -> void:
	print("Krankheit")
	var hero: Hero = GameState.active().members[1]
	_expect(_healer.disease_price(_healer_data(2), hero, false) == 0, "gesund: nichts zu tun")
	GameState.rules.conditions.make_ill(hero, Hero.Disease.WOUND_FEVER)
	_expect(_healer.disease_price(_healer_data(2), hero, false) == 900
		and hero.diseases[Hero.Disease.WOUND_FEVER].diagnosed, "Wundfieber 6 · 10 S + 50 % = 90 S, erkannt")
	_expect(not _healer.treat_disease(_healer_data(2), hero) and hero.active_disease() == Hero.Disease.WOUND_FEVER,
		"Heiler 2: 120 − 120 − 10 < 1, misslingt immer")
	_dice.forced.assign([100])
	_expect(_healer.treat_disease(_healer_data(1), hero) and hero.active_disease() == 0,
		"Heiler 1: W100 100 ≤ 120 − 10 − 10, geheilt")
	_expect(_healer.failed_price(901) == 450, "misslungen: halber Preis")


func _check_poison() -> void:
	print("Gift")
	var hero: Hero = GameState.active().members[2]
	var cheap := _healer_data(1)
	GameState.rules.conditions.poison(hero, Hero.Poison.ARAX)
	_expect(_healer.poison_price(cheap, hero, false) == 500 and hero.poisons[Hero.Poison.ARAX].diagnosed,
		"Arax 5 · 20 S − 50 % = 50 S, erkannt")
	_dice.forced.assign([91])
	_expect(not _healer.treat_poison(cheap, hero), "W100 91 > 120 − 5 − 25")
	_dice.forced.assign([90])
	_expect(_healer.treat_poison(cheap, hero) and hero.active_poison() == 0, "W100 90: entgiftet")


func _check_petrification() -> void:
	print("Versteinerung")
	var hero: Hero = GameState.active().members[3]
	var cheap := _healer_data(1)
	_expect(_healer.petrification_price(cheap, false) == 2500, "5000 H − 50 %")
	hero.petrified = true
	_dice.forced.assign([1])
	_expect(not _healer.treat_petrification(cheap, hero) and hero.petrified, "W20 1: misslungen")
	_dice.forced.assign([2])
	_expect(_healer.treat_petrification(cheap, hero) and not hero.petrified, "W20 2: entsteinert")


## A74 (G21.1, Forum B-55): Frostschäden merken den bleibenden GE-Verlust; modern heilt der Heiler ihn für 100 D
func _check_lasting_damage() -> void:
	print("Bleibende Krankheitsschäden")
	var hero: Hero = GameState.active().members[4]
	var saved: bool = Settings.rules.disease_damage_lasting
	var ge: int = hero.attributes["GE"]
	var max_life := hero.max_life
	GameState.rules.conditions.make_ill(hero, Hero.Disease.FROSTBITE)
	hero.diseases[Hero.Disease.FROSTBITE].counter = 20
	var messages: Array[String] = []
	GameState.rules.conditions.daily(hero, [], messages)
	GameState.rules.conditions.heal_disease(hero)
	_expect(hero.disease_damage.get("GE", 0) == 1 and hero.attributes["GE"] == ge - 1, "Frostschaden: GE −1 gemerkt")
	hero.disease_damage["LE"] = 3
	hero.max_life -= 3
	var cheap := _healer_data(1)
	Settings.rules.disease_damage_lasting = true
	_expect(_healer.lasting_damage_price(cheap, hero, false) == 0, "DSA2: kein Angebot")
	Settings.rules.disease_damage_lasting = false
	_expect(_healer.lasting_damage_price(cheap, hero, false) == 5000, "modern: 100 D − 50 % = 5000 H")
	_healer.heal_lasting_damage(hero)
	_expect(hero.attributes["GE"] == ge and hero.max_life == max_life and hero.disease_damage.is_empty()
		and _healer.lasting_damage_price(cheap, hero, false) == 0, "geheilt: GE und LE-Maximum zurück")
	Settings.rules.disease_damage_lasting = saved


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("ok     " + label)
	else:
		_errors += 1
		print("FEHLER " + label)
