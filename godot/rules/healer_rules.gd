class_name HealerRules
extends RefCounted
## Schnittstelle der Heiler (`Ruleset.healer`, G7.5): Preise und Behandlungen. Das Menü des Heilers
## (wen behandeln, Rückfrage, Texte, Zeit) baut `HealerService` darauf. Die Umsetzung für DSA2 ist
## `HealerDSA2`.

var dice: Dice
var conditions: ConditionRules


func _init(ruleset_dice: Dice, ruleset_conditions: ConditionRules) -> void:
	dice = ruleset_dice
	conditions = ruleset_conditions


## Kommt die Gruppe zu dieser Uhrzeit (Sekunden seit Mitternacht), kostet der ganze Besuch mehr
func is_late(_time_seconds: int) -> bool:
	_missing("is_late")
	return false


## Die Preise in Hellern, `late`: Nachtzuschlag. 0: nichts zu behandeln.
func wound_price(_healer: HealerData, _hero: Hero, _late: bool) -> int:
	_missing("wound_price")
	return 0


## Erkennt dabei die Krankheit (`Affliction.diagnosed`)
func disease_price(_healer: HealerData, _hero: Hero, _late: bool) -> int:
	_missing("disease_price")
	return 0


## Erkennt dabei das Gift
func poison_price(_healer: HealerData, _hero: Hero, _late: bool) -> int:
	_missing("poison_price")
	return 0


func petrification_price(_healer: HealerData, _late: bool) -> int:
	_missing("petrification_price")
	return 0


## Bleibende Krankheitsschäden (A74): Preis in Hellern, 0 = kein Angebot
func lasting_damage_price(_healer: HealerData, _hero: Hero, _late: bool) -> int:
	_missing("lasting_damage_price")
	return 0


func heal_lasting_damage(_hero: Hero) -> void:
	_missing("heal_lasting_damage")


## Wunden versorgen; liefert die Dauer in Sekunden
func heal_wounds(_hero: Hero) -> int:
	_missing("heal_wounds")
	return 0


## Die Behandlungen; liefern, ob sie gelungen sind
func treat_disease(_healer: HealerData, _hero: Hero) -> bool:
	_missing("treat_disease")
	return false


func treat_poison(_healer: HealerData, _hero: Hero) -> bool:
	_missing("treat_poison")
	return false


func treat_petrification(_healer: HealerData, _hero: Hero) -> bool:
	_missing("treat_petrification")
	return false


## Was eine misslungene Behandlung kostet
func failed_price(_price: int) -> int:
	_missing("failed_price")
	return 0


## Dauer einer Behandlung von Krankheit, Gift oder Versteinerung in Sekunden
func treatment_seconds() -> int:
	_missing("treatment_seconds")
	return 0


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
