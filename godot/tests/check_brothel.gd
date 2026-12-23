extends Node
## Prüfung der Bordelle (`GameState.rules.brothel`, G7.5) gegen `docs/regeln/GEBAEUDE.md` 7: Preis je
## Kopf und für die Gruppe (A22), Sättigung, Schlafqualität der Nacht (A23), Zahlen und Hausverbot.
## Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckBrothel.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"

var _errors := 0
var _brothel: BrothelDSA2


func _ready() -> void:
	if not FileAccess.file_exists(HEROES + "TJALF.tres"):
		print("Keine Helden exportiert - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_brothel = GameState.rules.brothel
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	_check_price()
	_check_night()
	_check_unpaid()
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Bordell 1: Regeneration +2, Preis +100 %; Bordell 2: +16, −30 %
func _data(index: int) -> BrothelData:
	return Database.building("brothel", index) as BrothelData


func _check_price() -> void:
	print("Preis")
	var party := GameState.active()
	_expect(_brothel.price_per_head(_data(1)) == 20 and _brothel.price_per_head(_data(2)) == 7,
		"10 D + 100 % = 20 D, 10 D − 30 % = 7 D je Kopf")
	_expect(party.able_members().size() == 6, "sechs Marschfähige")
	_expect(_brothel.price(_data(2), party, true) == 4200, "Übernachtung: 7 D · 6 = 42 D")
	_expect(_brothel.price(_data(2), party, false) == 420, "Amüsieren (A22, DSA2): ein Zehntel")
	Settings.rules.brothel_amuse_tenth = false
	_expect(_brothel.price(_data(2), party, false) == 4200, "Amüsieren, Korrektur: der genannte Preis")
	Settings.rules.brothel_amuse_tenth = true


func _check_night() -> void:
	print("Nacht")
	var party := GameState.active()
	for hero in party.members:
		hero.hunger = 70
		hero.thirst = 80
	_expect(_brothel.amuse(party) == Clock.HOUR_SECONDS
		and party.members.all(func(hero: Hero) -> bool: return hero.hunger == 0 and hero.thirst == 0),
		"ein Stündchen: satt, eine Stunde")
	_expect(_brothel.sleep_quality(_data(2), 22) == 11, "22 Uhr: 10 Stunden + 16 % = 11")
	_expect(_brothel.sleep_quality(_data(2), 2) == 34, "2 Uhr (A23, DSA2): 30 Stunden + 16 % = 34")
	Settings.rules.brothel_hours_after_midnight = false
	_expect(_brothel.sleep_quality(_data(2), 2) == 6, "2 Uhr, Korrektur: 6 Stunden")
	_expect(_brothel.sleep_quality(_data(1), 20) == 12, "20 Uhr: 12 Stunden + 2 % = 12")
	Settings.rules.brothel_hours_after_midnight = true


func _check_unpaid() -> void:
	print("Zahlen")
	var party := GameState.active()
	var brothel := _data(1)
	party.money_heller = 5000
	var messages: Array[String] = []
	_expect(_brothel.pay(brothel, party, 4200, messages) and party.money_heller == 800, "bezahlt")
	var life: Array = party.members.map(func(hero: Hero) -> int: return hero.life)
	_expect(not _brothel.pay(brothel, party, 4200, messages) and _brothel.is_banned(brothel)
		and party.money_heller == 800, "zu wenig Geld: Hausverbot")
	var beaten := true
	for i in party.members.size():
		var lost: int = life[i] - party.members[i].life
		beaten = beaten and lost >= 2 and lost <= 4
	_expect(beaten, "jeder 2–4 LE Prügel")
	_expect(not _brothel.is_banned(_data(2)), "nur dieses Bordell")


func _expect(condition: bool, label: String) -> void:
	if condition:
		print("ok     " + label)
	else:
		_errors += 1
		print("FEHLER " + label)
