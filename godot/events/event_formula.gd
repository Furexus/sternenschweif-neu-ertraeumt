class_name EventFormula
extends RefCounted
## Formeln der Editor-Dateien (README „Formeln (DSA)“): Zahlen, Würfel (`1W6`, `2W6+2`), `+ - * / ( )`,
## Zähler und Merker (`tmp_offering`, `binge2_altar_coins_heller`), `party_size`, `party` (dasselbe),
## `money` (Heller), `party_x`/`party_y` (Feld der Gruppe), `now_minutes` (Spielzeit in Minuten), Heldenwerte des Zielhelden (`le`, `ae`, `strength`, `rs`,
## `staff_level` …), in Gesprächen
## `tolerance` und `dialog_anger`, dazu `min`, `max`, `abs`, `rnd(n)` und `count_class(n)`. Die Kennung eines früheren Knotens
## steht für seinen Wert (Probe: Ergebnis des Helden, Auswirkung: tatsächliche Menge, Item entfernen: Stückzahl);
## `items(n)` = Stück von Gegenstand n bei den verfügbaren Helden, `backpack_items(n)` nur in den Rucksäcken,
## `backpack_weapons()` = Waffen in den Rucksäcken (`visible_backpack_weapons()` ohne getarnte Helden), `hero_items(n)` = Stück beim Helden der Formel (Knoten mit Held). `%` (Rest) und `&` (Bits) wie in GDScript.
##
## Auswirkungen (`amount`): „=15“ setzt, „+3“/„-1W6“ ändern, ohne Zeichen ändern sie ebenfalls.

const FUNCTIONS: PackedStringArray = ["min", "max", "abs", "rnd", "count_class", "dice", "items", "backpack_items", "backpack_weapons", "visible_backpack_weapons",
	"hero_items"]
## Eigenschaften im Ereignisformat → Kürzel (`Character.ATTRIBUTES`, `Hero.NEGATIVE_ATTRIBUTES`)
const ATTRIBUTES := {"courage": "MU", "cleverness": "KL", "charisma": "CH", "dexterity": "FF",
	"agility": "GE", "intuition": "IN", "strength": "KK", "superstition": "AG", "acrophobia": "HA",
	"claustrophobia": "RA", "avarice": "GG", "necrophobia": "TA", "curiosity": "NG", "temper": "JZ"}

static var _dice := RegEx.create_from_string("\\b(\\d*)W(\\d+)\\b")
static var _names := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")

var _runner: EventRunner
var _hero: Hero


func _init(runner: EventRunner, hero: Hero = null) -> void:
	_runner = runner
	_hero = hero


## Wert der Formel (eine Zahl, ein Text oder leer = 0); Fehler geben 0 und eine Notiz
static func evaluate(runner: EventRunner, formula: Variant, hero: Hero = null) -> int:
	if formula == null:
		return 0
	if formula is int or formula is float:
		return int(formula)
	var text := str(formula).strip_edges()
	if text.is_empty():
		return 0
	if text.is_valid_int():
		return text.to_int()
	return EventFormula.new(runner, hero)._run(text)


## Neuer Wert nach einer Auswirkung `amount` auf den Wert `current`
static func apply(runner: EventRunner, amount: Variant, current: int, hero: Hero = null) -> int:
	var text := str(amount).strip_edges() if amount != null else "0"
	if text.begins_with("="):
		return evaluate(runner, text.substr(1), hero)
	return current + evaluate(runner, text, hero)


## Änderung einer Auswirkung ohne „=“ (für Geld, Zeit, Stimmung)
static func delta(runner: EventRunner, amount: Variant, hero: Hero = null) -> int:
	return apply(runner, amount, 0, hero)


func _run(text: String) -> int:
	var source := _dice.sub(text.trim_prefix("+"), "dice($1,$2)", true).replace("dice(,", "dice(1,")
	var names := PackedStringArray()
	var inputs := []
	for found in _names.search_all(source):
		var identifier := found.get_string()
		if identifier in FUNCTIONS or identifier in names:
			continue
		names.append(identifier)
		inputs.append(_value(identifier))
	var expression := Expression.new()
	if expression.parse(source, names) != OK:
		_runner.note("Formel „%s“ nicht lesbar: %s" % [text, expression.get_error_text()])
		return 0
	var result: Variant = expression.execute(inputs, self)
	if expression.has_execute_failed() or not (result is int or result is float):
		_runner.note("Formel „%s“ nicht berechenbar" % text)
		return 0
	return int(result)


func _value(identifier: String) -> int:
	var party := GameState.active()
	match identifier:
		"party_size", "party":
			return _runner.available_heroes().size()
		"money":
			return party.money_heller
		"party_x":
			return party.field.x
		"party_y":
			return party.field.y
		"now_minutes":
			@warning_ignore("integer_division")
			return World.clock.now() / 60
	if _runner.extra_values.has(identifier):
		return _runner.extra_values[identifier]
	if _runner.values.has(identifier):
		return int(_runner.values[identifier])
	if _runner.counts.has(identifier):
		return int(_runner.counts[identifier])
	if _hero != null:
		var of_hero: Variant = EventFormula.hero_value(_hero, identifier)
		if of_hero != null:
			return of_hero
	return _runner.counter(identifier)


## Heldenwert für Formeln und Bedingungen (`vocab/dsa/character.json`, Eigenschaften); null = unbekannt
static func hero_value(hero: Hero, identifier: String) -> Variant:
	if ATTRIBUTES.has(identifier):
		var abbr: String = ATTRIBUTES[identifier]
		return hero.negative_attribute(abbr) if abbr in Hero.NEGATIVE_ATTRIBUTES else hero.attribute(abbr)
	match identifier:
		"le":
			return hero.life
		"le_max":
			return hero.max_life
		"ae":
			return hero.astral_energy
		"ae_max":
			return hero.max_astral
		"ap":
			return hero.adventure_points
		"level":
			return hero.level
		"mr":
			return hero.total_magic_resistance()
		"at":
			return hero.attack_base
		"pa":
			return hero.parry_base
		"hunger":
			return hero.hunger
		"thirst":
			return hero.thirst
		"rs":
			return hero.armour
		"be":
			return hero.encumbrance
		"staff_level":
			return hero.staff_spell
	return null


# --- Funktionen der Formeln (über `Expression.execute` mit diesem Objekt) ---------------------------

## Beschriftung fürs Würfelprotokoll
func _label() -> String:
	return I18n.t("Ereignis %s") % RollLog.event_name(_runner.flow) if _runner != null else ""


func dice(count: int, sides: int) -> int:
	return GameState.rules.dice.about(_label()).sum(count, sides)


func rnd(n: int) -> int:
	return GameState.rules.dice.about(_label()).between(1, maxi(n, 1))


func count_class(hero_class: int) -> int:
	return _runner.available_heroes().filter(func(hero: Hero) -> bool: return int(hero.hero_class) == hero_class).size()


func items(item_index: int) -> int:
	return EventConditions.count_items(_runner.available_heroes(), {"item": item_index})


func backpack_items(item_index: int) -> int:
	return EventConditions.count_items(_runner.available_heroes(), {"item": item_index, "where": "backpack"})


func backpack_weapons() -> int:
	return EventConditions.count_items(_runner.available_heroes(), {"type": "weapon", "where": "backpack"})


## A97 (Z-18): Waffen in den Rucksäcken der nicht getarnten Helden (Harmlos, Adler/Wolf, Visibili)
func visible_backpack_weapons() -> int:
	var heroes: Array[Hero] = []
	for hero: Hero in _runner.available_heroes():
		if not EventStatus.disguised(hero):
			heroes.append(hero)
	return EventConditions.count_items(heroes, {"type": "weapon", "where": "backpack"})


func hero_items(item_index: int) -> int:
	if _hero == null:
		return 0
	var heroes: Array[Hero] = [_hero]
	return EventConditions.count_items(heroes, {"item": item_index})
