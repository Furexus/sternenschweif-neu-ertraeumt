class_name ConditionRules
extends RefCounted
## Schnittstelle der Zustände am Helden (`Ruleset.conditions`, G2.5): Schaden und Heilung außerhalb
## des Kampfs mit Bewusstlosigkeit und Tod, Eigenschaftsänderungen, Gifte, Krankheiten,
## Zeitwirkungen, Trunkenheit. `World/Conditions` treibt den Verlauf mit der Uhr; Gegenstände,
## Heiltalente, Ereignisse und der Kampf rufen die einzelnen Bausteine. Alle Funktionen hängen ihre
## Meldungen (Originaltexte) an `messages` an. Die Umsetzung für DSA2 ist `ConditionsDSA2`.

var dice: Dice


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


# --- Schaden, Heilung, Eigenschaften -------------------------------------------------------------

## Schaden außerhalb des Kampfs; bewusstlos bzw. tot nach den Regeln, Meldung beim Tod
func damage(_hero: Hero, _amount: int, _messages: Array[String]) -> void:
	_missing("damage")


## Jeder Held von `heroes` nimmt `range.x`–`range.y` Schaden, jeder mit eigenem Wurf (Prügel,
## Fallen)
func damage_group(_heroes: Array[Hero], _range: Vector2i, _messages: Array[String]) -> void:
	_missing("damage_group")


## LE heilen (höchstens bis zum Maximum); weckt Bewusstlose, wenn es reicht
func heal(_hero: Hero, _amount: int) -> void:
	_missing("heal")


## Aktuellen Wert einer Eigenschaft ändern (Kürzel aus `Character.ATTRIBUTES` oder
## `Hero.NEGATIVE_ATTRIBUTES`), mit Meldung
func change_attribute(_hero: Hero, _key: String, _delta: int, _messages: Array[String]) -> void:
	_missing("change_attribute")


## Grundwert dauerhaft ändern, der aktuelle Wert folgt
func change_attribute_permanent(_hero: Hero, _key: String, _delta: int,
		_messages: Array[String]) -> void:
	_missing("change_attribute_permanent")


## LE-Maximum dauerhaft senken
func reduce_max_life(_hero: Hero, _amount: int) -> void:
	_missing("reduce_max_life")


# --- Gifte ---------------------------------------------------------------------------------------

func poison(_hero: Hero, _kind: Hero.Poison) -> void:
	_missing("poison")


## Ein Gift heilen (in die Genesung schicken); liefert, ob es eins gab
func cure_poison(_hero: Hero) -> bool:
	_missing("cure_poison")
	return false


## Abstand der Giftschritte in Spielsekunden
func poison_step_seconds() -> int:
	_missing("poison_step_seconds")
	return 300


## Ein Schritt aller Gifte eines Helden
func poison_tick(_hero: Hero, _messages: Array[String]) -> void:
	_missing("poison_tick")


# --- Krankheiten ---------------------------------------------------------------------------------

func make_ill(_hero: Hero, _kind: Hero.Disease) -> void:
	_missing("make_ill")


## Nach jedem Kampf: Ansteckung der Helden, die gekämpft haben; liefert den Erkrankten oder null
func after_fight(_heroes: Array[Hero]) -> Hero:
	return null


## Ansteckungswurf mit `percent` %
func disease_test(_hero: Hero, _kind: Hero.Disease, _percent: int) -> void:
	_missing("disease_test")


## Eine Krankheit heilen (in die Genesung schicken); liefert, ob es eine gab
func heal_disease(_hero: Hero) -> bool:
	_missing("heal_disease")
	return false


## Tageswechsel: Verlauf aller Krankheiten; `companions` ist die Gruppe des Helden (Ansteckung)
func daily(_hero: Hero, _companions: Array[Hero], _messages: Array[String]) -> void:
	_missing("daily")


# --- Stündliches, Zeitwirkungen, Trunkenheit -----------------------------------------------------

## Volle Stunde `hour` (0–23): was je Stunde am Helden geschieht (außer Hunger und Durst, die
## `Ruleset.needs` rechnet)
func hourly(_hero: Hero, _hour: int, _messages: Array[String]) -> void:
	_missing("hourly")


## Zeitwirkung eintragen und sofort anwenden
func add_effect(_hero: Hero, _kind: TimedEffect.Kind, _key: String, _value: int, _seconds: int,
		_messages: Array[String]) -> void:
	_missing("add_effect")


## Zeit für Zeitwirkungen und Sperren vergehen lassen
func elapse_time(_hero: Hero, _seconds: int, _messages: Array[String]) -> void:
	_missing("elapse_time")


func get_drunk(_hero: Hero) -> void:
	_missing("get_drunk")


func sober_up(_hero: Hero) -> void:
	_missing("sober_up")


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
