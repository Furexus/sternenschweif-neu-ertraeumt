class_name EventConditions
extends RefCounted
## Bedingungen der Editor-Dateien (README „Bedingung“): `if`-Knoten und Voraussetzungen der Antworten
## (`{"combine": "and"|"or", "conditions": […]}`). Weltwerte (Tageszeit, Wetter, Jahreszeit, Monat,
## Ort, Uhrzeit), Merker und Zähler, Heldenwerte, Zustände, Gegenstände, Geld, Gruppengröße,
## Heldentyp, Begleiter, Götterstimmung, Gesprächsthemen, ausgerüstete Waffe; Reiseteil, Herkunft,
## Marschrichtung und Landschaft aus dem laufenden Reisemodus (`TravelMode.active`, G10.8; ohne Reise
## falsch, die Landschaft dann aus der Reiselage der Gruppe); Engine-Abfragen über `EventEngine`.

const TIMES_OF_DAY := [["night", 22, 6], ["morning", 6, 10], ["noon", 10, 14], ["afternoon", 14, 18],
	["evening", 18, 22]]
const SEASONS: PackedStringArray = ["winter", "spring", "summer", "autumn"]

## Nur Prüfläufe (Pfadläufer G15.12, `EventPathDriver`): Reiselage ohne laufenden Reisemodus, Schlüssel `phases`
## (Liste), `from` (Kreuzung als Text), `heading`, `landscape`; leer = wie im Spiel
static var travel_override := {}


## Ein Bedingungsblock; null bzw. leer = wahr
static func test(runner: EventRunner, block: Variant) -> bool:
	if not block is Dictionary or block.get("conditions", []).is_empty():
		return true
	var any: bool = block.get("combine", "and") == "or"
	for condition: Dictionary in block.conditions:
		if condition_holds(runner, condition) == any:
			return any
	return not any


static func condition_holds(runner: EventRunner, c: Dictionary) -> bool:
	var world := GameState.world
	var party := GameState.active()
	match c.get("kind", ""):
		"flag":
			return world.is_set(StringName(c.flag)) == bool(c.get("value", true))
		"counter":
			return compare(runner.counter(c.counter), c.op, EventFormula.evaluate(runner, c.value))
		"money":
			return compare(party.money_heller, c.op, EventFormula.evaluate(runner, c.value))
		"party_size":
			return compare(runner.available_heroes().size(), c.op, EventFormula.evaluate(runner, c.value))
		"party_mark":
			return party.marks.get(StringName(str(c.get("mark", ""))), false) == bool(c.get("value", true))
		"location":
			return MapLoader.place_of(party.map) in c.get("values", []).map(func(v: String) -> String: return v.to_upper())
		"clock":
			return _in_clock(World.clock.time_seconds, str(c.from), str(c.to))
		"time_of_day":
			return time_of_day(World.clock.hour()) in c.get("values", [])
		"season":
			return SEASONS[GameState.rules.calendar.season(World.clock)] in c.get("values", [])
		"month":
			return World.clock.month in c.get("values", []).map(func(v: Variant) -> int: return int(v))
		"weather":
			return World.weather.felt_level() in c.get("values", []).map(func(v: Variant) -> int: return int(v))
		"item":
			return _has_items(runner, c.query, runner.hero_of(c.get("ref"))) == bool(c.get("value", true))
		"stat":
			return _stat(runner, c)
		"status":
			return _status(runner, c)
		"class":
			var in_party := runner.available_heroes().any(func(hero: Hero) -> bool:
				return int(hero.hero_class) in c.get("values", []))
			return in_party == bool(c.get("value", true))
		"companion":
			return _companion(c) == bool(c.get("value", true))
		"timer":
			return World.timers.is_running(StringName(str(c.get("timer", "")))) == bool(c.get("value", true))
		"field":
			return _field(runner) in fields(str(c.get("fields", "")))
		"rule_option":
			var option := StringName(str(c.get("option", "")))
			# Stufenschalter (`RuleOptions.CHOICES`): Vergleich der Stufe mit `equals`
			if c.has("equals") and option in RuleOptions.CHOICES:
				return int(Settings.rules.get(option)) == int(c.get("equals"))
			if not option in Settings.rules.option_names():
				runner.note("Regelvariante %s gibt es nicht" % option)
				return false
			return bool(Settings.rules.get(option)) == bool(c.get("value", true))
		"forced_march":
			var mode := TravelMode.active
			return (mode != null and mode.controller.position().forced_march) == bool(c.get("value", true))
		"movement":
			return ("backward" if party.last_step_backward else "forward") in c.get("values", [])
		"given_item":
			return _given_item(runner, c) == bool(c.get("value", true))
		"container":
			return _container(c) == bool(c.get("value", true))
		"check_result":
			return _check_result(runner, c) == bool(c.get("value", true))
		"god_favor":
			return compare(world.god_favour[int(c.god)], c.op, EventFormula.evaluate(runner, c.value))
		"topic":
			return world.known_topics.has(StringName(c.topic)) == bool(c.get("value", true))
		"equipped":
			return _equipped(runner, c)
		"travel_phase", "travel_from", "travel_heading", "landscape":
			return _travel(c)
		"engine":
			return EventEngine.query(runner, c) == bool(c.get("value", true))
	runner.note("unbekannte Bedingung %s" % c.get("kind"))
	return false


## Reisebedingungen: Phase des Abschnitts bzw. Prüfpunkt, Herkunftskreuzung, Marschrichtung, Landschaft
static func _travel(c: Dictionary) -> bool:
	var values: Array = c.get("values", [])
	if not travel_override.is_empty() and TravelMode.active == null:
		match c.kind:
			"travel_phase":
				return Array(travel_override.get("phases", [])).any(func(phase: String) -> bool: return phase in values)
			"travel_from":
				return str(travel_override.get("from", "")) in values.map(func(v: Variant) -> String: return str(v))
			"travel_heading":
				return travel_override.get("heading", "") in values
		return str(travel_override.get("landscape", "")) in values
	var mode := TravelMode.active
	match c.kind:
		"travel_phase":
			return mode != null and Array(mode.travel_phases()).any(func(phase: String) -> bool: return phase in values)
		"travel_from":
			return mode != null and str(mode.travel_from()) in values.map(func(v: Variant) -> String: return str(v))
		"travel_heading":
			return mode != null and mode.travel_heading() in values
	return travel_landscape() in values


## Landschaft der Reise („steppe“ …): im Reisemodus die des Abschnitts, sonst die der Reiselage
static func travel_landscape() -> String:
	if TravelMode.active == null and travel_override.has("landscape"):
		return travel_override.landscape
	if TravelMode.active != null:
		return TravelMode.active.travel_landscape()
	var travel := GameState.active().travel
	return TravelRoute.LANDSCAPE_IDS[travel.landscape] if travel != null else ""


static func compare(left: int, op: String, right: int) -> bool:
	match op:
		">=":
			return left >= right
		"<=":
			return left <= right
		">":
			return left > right
		"<":
			return left < right
		"==":
			return left == right
		"!=":
			return left != right
	return false


## Tageszeit des Ereignisformats zu einer Stunde
static func time_of_day(hour: int) -> String:
	for entry: Array in TIMES_OF_DAY:
		var from: int = entry[1]
		var to: int = entry[2]
		if (from < to and hour >= from and hour < to) or (from > to and (hour >= from or hour < to)):
			return entry[0]
	return "night"


## Gegenstandsabfrage `{op: any|all, terms: [{item|group|type, count}]}` in der Gruppe bzw. bei `hero`
static func _has_items(runner: EventRunner, query: Dictionary, hero: Hero) -> bool:
	var carriers: Array[Hero] = runner.available_heroes()
	if hero != null:
		carriers = [hero]
	var all: bool = query.get("op", "any") == "all"
	for term: Dictionary in query.get("terms", []):
		var found := count_items(carriers, term) >= EventFormula.evaluate(runner, term.get("count", 1))
		if found != all:
			return found
	return all


## Zahl der Gegenstände eines Abfrageteils bei `carriers`: `item` (Nummer), `type` (mit `subtype`) bzw. `group` nach der
## Einteilung des Editors (`ITEM_CLASSES`), nur `magic` (`true`: nur magische, `false`: nur nicht magische; allein = jeder
## Gegenstand mit dieser Eigenschaft); `where: backpack` = nur im Rucksack,
## `where: effect` = Gegenstände, die gerade wirken (`Hero.has_effect_of`, A116: Schmuck nur angelegt)
static func count_items(carriers: Array[Hero], term: Dictionary) -> int:
	var total := 0
	for hero in carriers:
		if term.get("where", "all") == "effect" and not hero.has_effect_of(int(term.get("item", -1))):
			continue
		var lists: Array = [[hero.backpack, hero.backpack_counts]]
		if term.get("where", "all") != "backpack":
			lists.push_front([hero.body, hero.body_counts])
		for slots: Array in lists:
			for slot: String in slots[0]:
				var item: Item = slots[0][slot]
				if item != null and item_matches(item, term):
					total += maxi(slots[1].get(slot, 1), 1)
	return total


## Einteilung der Gegenstände (Typ, Untertyp, Gruppen) aus `tools/ereignis_editor/vocab/dsa/items.json`
const ITEM_CLASSES := "res://data/dsa/item_classes.json"
static var _classes := {}


## Passt der Gegenstand zu einem Abfrageteil (ohne Anzahl)?
static func item_matches(item: Item, term: Dictionary) -> bool:
	if term.has("magic") and term.magic != null and item.magic != bool(term.magic):
		return false
	if term.get("item") != null:
		return item.item_index == int(term.item)
	var info := item_class(item.item_index)
	if term.get("type") != null:
		if term.type == "weapon" and info.is_empty():
			return item is Weapon
		return info.get("type") == term.type and (term.get("subtype") == null or info.get("subtype") == term.subtype)
	if term.get("group") != null:
		return term.group in info.get("groups", [])
	return term.has("magic")


## Typ, Untertyp und Gruppen eines Gegenstands (leer = unbekannt)
static func item_class(item_index: int) -> Dictionary:
	if _classes.is_empty():
		var text := FileAccess.get_file_as_string(ITEM_CLASSES)
		var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
		_classes = data.get("items", {}) if data is Dictionary else {"": {}}
	return _classes.get(str(item_index), {})


static func _stat(runner: EventRunner, c: Dictionary) -> bool:
	var stat: Dictionary = c.get("stat", {})
	var wanted := EventFormula.evaluate(runner, c.value)
	var heroes: Array[Hero] = runner.available_heroes()
	if c.get("who") == "ref":
		var hero := runner.hero_of(c.get("ref"))
		heroes.clear()
		if hero != null:
			heroes.append(hero)
	elif c.get("who") == "refs":
		# Summe der Helden aus mehreren Knoten (z. B. KK zweier Helden, die gemeinsam heben)
		heroes.clear()
		for node_id: Variant in c.get("refs", []):
			var hero := runner.hero_of(node_id)
			if hero != null:
				heroes.append(hero)
	if heroes.is_empty():
		return false
	var scores: Array = heroes.map(func(hero: Hero) -> int: return EventHeroes.score(runner, hero, stat))
	match c.get("who", "any"):
		"best":
			return compare(scores.max(), c.op, wanted)
		"worst":
			return compare(scores.min(), c.op, wanted)
		"all":
			return scores.all(func(score: int) -> bool: return compare(score, c.op, wanted))
		"sum", "average", "refs":
			var total: int = scores.reduce(func(sum: int, score: int) -> int: return sum + score, 0)
			@warning_ignore("integer_division")
			return compare(total / scores.size() if c.who == "average" else total, c.op, wanted)
	return scores.any(func(score: int) -> bool: return compare(score, c.op, wanted))


static func _status(runner: EventRunner, c: Dictionary) -> bool:
	var heroes: Array[Hero] = runner.available_heroes()
	if c.status in EventStatus.FIELDS:
		heroes.assign(GameState.active_heroes())
	if c.get("who") == "ref":
		var hero := runner.hero_of(c.get("ref"))
		heroes.clear()
		if hero != null:
			heroes.append(hero)
	var holds: Callable = func(hero: Hero) -> bool: return EventStatus.has(runner, hero, c.status)
	var result := heroes.all(holds) if c.get("who") == "all" and not heroes.is_empty() else heroes.any(holds)
	return result == bool(c.get("value", true))


static func _equipped(runner: EventRunner, c: Dictionary) -> bool:
	var check := func(hero: Hero) -> bool:
		var weapon := hero.item_at(Hero.HANDS[0])
		match c.get("mode", "item"):
			"talent":
				return weapon is Weapon and int((weapon as Weapon).weapon_skill) == int(c.value)
			"item":
				return weapon != null and weapon.item_index == int(c.value)
		runner.note("Waffengruppe %s ist unbekannt" % c.get("value"))
		return false
	var heroes := runner.available_heroes()
	return heroes.all(check) if c.get("who") == "all" else heroes.any(check)


## „HH:MM“ bis „HH:MM“, über Mitternacht erlaubt
static func _in_clock(seconds: int, from: String, to: String) -> bool:
	var start := _seconds(from)
	var stop := _seconds(to)
	return seconds >= start and seconds < stop if start <= stop else seconds >= start or seconds < stop


static func _seconds(text: String) -> int:
	var parts := text.split(":")
	return int(parts[0]) * 3600 + (int(parts[1]) * 60 if parts.size() > 1 else 0)


## Begleiter (`companion`: Kennung oder „any“, `except`: diese nicht) im Zustand `state`: present (dabei), available
## (verfügbar), alive (lebt), unavailable (dabei, aber nicht verfügbar)
static func _companion(c: Dictionary) -> bool:
	var excluded: Array = c.get("except", [])
	for hero in GameState.active_heroes():
		var id := EventHeroes.companion_id(hero)
		if id.is_empty() or id in excluded or (c.get("companion", "any") != "any" and id != c.companion):
			continue
		match c.get("state", "present"):
			"available":
				return hero.is_available()
			"alive":
				return not hero.dead
			"unavailable":
				return not hero.is_available()
		return true
	return false


## „10,0; 10,3“, Bereiche wie „3-5,7“ (wie `move_groups.from`)
static func fields(spec: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for part in spec.split(";", false):
		result.append_array(EventGroups.fields(part.strip_edges()))
	return result


## Das Feld, das das Ereignis ausgelöst hat (`tmp_field_x`/`tmp_field_y`), sonst das der Gruppe
static func _field(runner: EventRunner) -> Vector2i:
	if runner.temp.has("tmp_field_x"):
		return Vector2i(runner.counter("tmp_field_x"), runner.counter("tmp_field_y"))
	return GameState.active().field


## Der Gegenstand eines `item_handover`-Knotens (`ref`): genau dieser (`item`) bzw. sein Wert in Heller (`op`, `price`)
static func _given_item(runner: EventRunner, c: Dictionary) -> bool:
	var item: Item = runner.items.get(c.get("ref"))
	if item == null:
		return false
	if c.get("item") != null:
		return item.item_index == int(c.item)
	if c.get("table_index") != null:
		return item.table_index() == int(c.table_index)
	return compare(item.price * int(item.price_unit), str(c.get("op", ">")), EventFormula.evaluate(runner, c.get("price", 0)))


## Inhalt einer Truhe (`container: chest`, `id`: Nummer) bzw. eines Vorrats (`stock`, `id`) auf der geladenen Karte:
## `items` alle da (`op: all`) bzw. mindestens eines fehlt (`op: any_missing`)
static func _container(c: Dictionary) -> bool:
	var present := func(item_index: int) -> bool: return EventItems.container_has(str(c.get("container", "stock")),
		str(c.get("id", "")), item_index)
	var items: Array = c.get("items", [])
	if c.get("op", "all") == "any_missing":
		return items.any(func(item_index: Variant) -> bool: return not present.call(int(item_index)))
	return items.all(func(item_index: Variant) -> bool: return present.call(int(item_index)))


## Ergebnis eines Probenknotens (`ref`): all_failed (keiner geschafft), any_failed, all_passed
static func _check_result(runner: EventRunner, c: Dictionary) -> bool:
	var result: Dictionary = runner.check_results.get(c.get("ref"), {})
	if result.is_empty():
		return false
	var passed: Array = result.passed
	var failed: Array = result.failed
	match c.get("what", "all_failed"):
		"any_failed":
			return not failed.is_empty()
		"all_passed":
			return failed.is_empty()
	return passed.is_empty()
