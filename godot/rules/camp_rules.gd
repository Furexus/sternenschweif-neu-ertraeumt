class_name CampRules
extends RefCounted
## Schnittstelle des Lagers (`Ruleset.camp`, G10.7, `docs/regeln/REISE.md` §8, `RAST_UND_ZEIT.md` §1 und
## §3): Essen beim Lagerbeginn, nächtlicher Vorfall, Wachen, Lagergefecht, Vorräte und Jagd, Kräuter,
## Schlafdauer, Erschöpfung. Den Ablauf mit Menüs führt `CampMode`; die Schlafnacht selbst
## `Ruleset.rest.camp_night`. Die Umsetzung für DSA2 ist `CampDSA2`.

## Was der Tag vor dem Lager gekostet hat (A97, S-04)
enum March { NONE, DAY, FORCED }

var dice: Dice
var checks: CheckRules
var conditions: ConditionRules
var items: ItemRules
var travel: TravelRules


func _init(ruleset_dice: Dice, ruleset_checks: CheckRules, ruleset_conditions: ConditionRules,
		ruleset_items: ItemRules, ruleset_travel: TravelRules) -> void:
	dice = ruleset_dice
	checks = ruleset_checks
	conditions = ruleset_conditions
	items = ruleset_items
	travel = ruleset_travel


## Beim Lagerbeginn essen und trinken, wer hungrig bzw. durstig ist
func arrival_meal(_heroes: Array[Hero], _messages: Array[String]) -> void:
	_missing("arrival_meal")


## Gibt es heute Nacht einen Vorfall? `guarded`: die erste Wache ist eingeteilt; `zone`: die Lagerregel der Karte
## (Stadt, Dungeon: ihre Chancen), null = Wildnis
## G16.1: Wird der Vorfall im Stadtlager ein Überfall statt des Diebs?
func town_raid() -> bool:
	_missing("town_raid")
	return false


## A121: Kommt bei diesem Vorfall in der Wildnis der Nachtalp?
func nightmare() -> bool:
	_missing("nightmare")
	return false


## G16.1: Gegner (nach der Stufe der Gruppe), Beute und Geld eines Überfalls aus seiner Angabe `camp_battle`
func town_raid_fight(_spec: Dictionary, _heroes: Array) -> Dictionary:
	_missing("town_raid_fight")
	return {"groups": [], "loot": [], "money": 0, "level": 0}


func incident(_guarded: bool, _zone: CampZone = null) -> bool:
	_missing("incident")
	return false


## Der Dieb im Stadtlager: {hero, slot, item} des gestohlenen Gegenstands, leer = nichts gestohlen
func theft(_heroes: Array[Hero]) -> Dictionary:
	_missing("theft")
	return {}


## Meldung zum Diebstahl `stolen` (`theft`); `noticed`: der bestohlene Held ist wach (marschfähig)
func theft_text(_stolen: Dictionary) -> String:
	_missing("theft_text")
	return ""


## Zahl der Gegner einer Gruppe im Dungeon-Lagerkampf; `first`: die erste Gruppe der Auswahl
func dungeon_fight_count(_group: CampEnemyGroup, _first: bool) -> int:
	_missing("dungeon_fight_count")
	return 0


## Schicht (0–2) des Vorfalls bei `hours` Stunden Schlaf
func incident_shift(_hours: int) -> int:
	_missing("incident_shift")
	return 0


## Wird der Vorfall ein Kampf (sonst ein anderes Nachtereignis)?
func incident_is_fight() -> bool:
	_missing("incident_is_fight")
	return false


## Weckt die Wache bei einem Vorfall diesen (nicht wachenden) Helden?
func wakes_up(_hero: Hero) -> bool:
	_missing("wakes_up")
	return false


## Lagergefecht für die Landschaft (`TravelRoute.Landscape`), −1 = keins (Wasser)
func camp_battle(_landscape: int) -> int:
	_missing("camp_battle")
	return -1


## Gegnerzahl des Lagergefechts `fight`: es kämpfen die ersten so vielen Gegner der Liste
func camp_battle_enemies(_fight: int) -> int:
	_missing("camp_battle_enemies")
	return 0


## Nach der Flucht aus dem Lagergefecht ist das Gepäck durchwühlt: was der Gruppe fehlt (Vorräte, Kräuter,
## Geld)
func flight_losses(_party: Party) -> void:
	_missing("flight_losses")


## Höchstdauer der Kräutersuche in Stunden, wenn sie um `hour` Uhr beginnt
func herb_max_hours(_hour: int) -> int:
	_missing("herb_max_hours")
	return 1


## Schläft die Wache in ihrer `shift`-ten Schicht (von `shifts` eigenen) ein?
func guard_falls_asleep(_hero: Hero, _shift: int, _shifts: int, _march := March.NONE) -> bool:
	_missing("guard_falls_asleep")
	return false


## In einer ruhigen Nacht stillt ein Vampir als Gast seinen Hunger an den Helden
func vampire_feeds(_guest: Hero, _heroes: Array[Hero]) -> void:
	_missing("vampire_feeds")


## Schlafstunden bis zum Morgen ab Stunde `hour`
func sleep_hours(_hour: int) -> int:
	_missing("sleep_hours")
	return 0


## Übergabe des letzten Funds der Jagd (`search_supplies`): {"passed": an Gefährten übergeben, "left": {Gegenstand:
## Anzahl ohne Platz}} – die Meldungen und das Wegwerfen übernimmt das Lager (PT39)
var last_handover := {}


## Vorräte auffüllen: Wasser und Jagd für `hero` (eine Stunde); Text der Meldung
func search_supplies(_hero: Hero, _heroes: Array[Hero], _season: int, _landscape: int, _weather_level: int) -> String:
	_missing("search_supplies")
	return ""


## Kräuter suchen: `hours` Stunden (Dauer + 1); Gegenstandsnummer → Anzahl
func search_herbs(_hero: Hero, _hours: int, _season: int, _landscape: int) -> Dictionary:
	_missing("search_herbs")
	return {}


## Meldung der Kräutersuche (gefunden bzw. nichts)
func herbs_text(_hero: Hero, _found: Dictionary) -> String:
	_missing("herbs_text")
	return ""


## Kann die Gruppe so nicht weiterreisen? (Erschöpfung, REISE.md §8 c)
func exhausted(_heroes: Array[Hero]) -> bool:
	_missing("exhausted")
	return false


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
