class_name LeftItems
extends RefCounted
## Voller Rucksack bei allen Helden (Forum B-35, Nutzerentscheidung 12.12.2026, fest): Gibt ein Ereignis etwas, für das
## in keinem Gepäck mehr Platz ist, fragt ein Fenster, was geschehen soll – jetzt nehmen, einen anderen Gegenstand
## wegwerfen, das Gepäck ordnen oder es liegen lassen (Schalter A42; im Original verfällt der Rest ohne Meldung).
##
## Questrelevante Gegenstände gehen nie verloren, auch nicht mit A42 im Original: Was das Spiel später verlangt
## (`res://data/dsa/quest_items.json`, erzeugt von `tools/dsa_ereignisse/questgegenstaende.py`) und kein Laden führt,
## bleibt liegen, wo die Gruppe steht – auf dem Feld der Karte bzw. an der Kreuzung der Reise. Kommt die Gruppe wieder
## dorthin, bietet das Spiel es an (`offer_here`). Wer einen solchen Gegenstand wegwirft, lässt ihn ebenso dort liegen.

const QUEST_ITEMS := "res://data/dsa/quest_items.json"
const TEXT_FULL := "Für %s ist in keinem Gepäck mehr Platz."
const TEXT_FULL_TAKE := "Jetzt nehmen"
const TEXT_FULL_DROP := "Etwas wegwerfen"
const TEXT_FULL_SORT := "Gepäck ordnen"
const TEXT_FULL_LEAVE := "Liegen lassen"
const TEXT_FULL_WHO := "Wessen Gepäck?"
const TEXT_FULL_STILL := "Es passt immer noch nicht."
const TEXT_DROP_WHAT := "Was soll %s wegwerfen?"
const TEXT_DROP_BACK := "Nichts"
const TEXT_KEPT := "Was nicht mehr ins Gepäck passt, bleibt hier liegen: %s. Ihr könnt später zurückkommen und es holen."
const TEXT_LYING_HERE := "Hier liegt noch, was Ihr zurückgelassen habt: %s. Wollt Ihr es mitnehmen?"
## GLOBLTXT „Ja“/„Nein“
const TEXT_YES := 446
const TEXT_NO := 447
## Kartenname der Reise (wie `TravelMode.MAP_NAME`; nicht darüber, sonst entsteht ein Ladezyklus)
const TRAVEL_MAP := "OVERLAND"
## Höchstens so viele Runden im Fenster (Prüfläufe mit festen Antworten)
const FULL_ROUNDS := 20

static var _needed := {}


## Verlangt das Spiel den Gegenstand später, und führt ihn kein Laden?
static func is_quest_item(item: Item) -> bool:
	if item == null or item.shop_category != 0:
		return false
	if _needed.is_empty() and FileAccess.file_exists(QUEST_ITEMS):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUEST_ITEMS))
		if data is Dictionary:
			_needed = (data as Dictionary).get("items", {})
	return _needed.has(str(item.item_index))


## Ort der Gruppe für Liegengelassenes: Karte und Feld, auf der Reise die Kreuzung
static func place_key() -> String:
	var party := GameState.active()
	if party.map == TRAVEL_MAP:
		# an der Kreuzung bzw. mitten im Abschnitt an der, von der die Gruppe aufgebrochen ist
		var junction := party.travel.junction if party.travel != null else -1
		return "%s:%d" % [TRAVEL_MAP, junction]
	return "%s:%d,%d" % [party.map, party.field.x, party.field.y]


## Liegt hier etwas, das die Gruppe zurückgelassen hat?
static func any_here() -> bool:
	return GameState.world.left_items.has(place_key())


## `count` × `item` am Ort der Gruppe liegen lassen
static func leave(item: Item, count: int) -> void:
	if item == null or count <= 0:
		return
	var key := place_key()
	var lying: Array = GameState.world.left_items.get(key, [])
	for entry: Dictionary in lying:
		if int(entry.item) == item.item_index:
			entry.count = int(entry.count) + count
			GameState.world.left_items[key] = lying
			return
	lying.append({"item": item.item_index, "count": count})
	GameState.world.left_items[key] = lying


## `count` × `item` an `heroes` geben; passt nicht alles, das Fenster bei vollem Gepäck. Questrelevantes, das
## danach übrig ist, bleibt hier liegen (mit Hinweis). `ask`: false = ohne Fenster (A42 im Original). Liefert, wie viele
## keinen Platz fanden.
static func give(ui: EventUi, heroes: Array[Hero], item: Item, count: int, ask := true) -> int:
	var left := give_to(heroes, item, count)
	var take_blocked := false
	var rounds := 0
	while left > 0 and ask and rounds < FULL_ROUNDS:
		rounds += 1
		var what := "%d × %s" % [left, item.item_name] if left > 1 else item.item_name
		var options := [{"text": I18n.t(TEXT_FULL_TAKE), "disabled": take_blocked}, {"text": I18n.t(TEXT_FULL_DROP)},
			{"text": I18n.t(TEXT_FULL_SORT)}, {"text": I18n.t(TEXT_FULL_LEAVE)}]
		var chosen: int = await ui.show_text("", I18n.t(TEXT_FULL) % what, {}, options, false)
		if chosen == 0 and take_blocked:
			break   # gesperrt (feste Antworten der Prüfläufe): kein Endlosfenster
		elif chosen == 0:
			var before := left
			left = give_to(heroes, item, left)
			if left == before:
				take_blocked = true
				await ui.show_text("", I18n.t(TEXT_FULL_STILL), {}, [], false)
		elif chosen == 1:
			if await _drop_something(ui, heroes):
				left = give_to(heroes, item, left)
				take_blocked = false
		elif chosen == 2:
			var hero: Array[Hero] = await ui.choose_heroes(I18n.t(TEXT_FULL_WHO), heroes, 1)
			if not hero.is_empty():
				await ui.hero_screen(hero[0])
			take_blocked = false
		elif chosen == 3:
			break
	if left > 0 and is_quest_item(item):
		leave(item, left)
		var what := "%d × %s" % [left, item.item_name] if left > 1 else item.item_name
		await ui.show_text("", I18n.t(TEXT_KEPT) % what, {}, [], false)
	return left


## `count` Stück an die Helden der Reihe nach (`ItemRules.give`: auf vorhandene Stapel bis 99, Höchstlast; meldet
## den Erhalt selbst). Liefert, wie viele keinen Platz fanden.
static func give_to(heroes: Array[Hero], item: Item, count: int) -> int:
	var left := count
	for hero in heroes:
		if left <= 0:
			break
		left -= GameState.rules.items.give(hero, item, left)
	return left


## Einen Gegenstand wegwerfen: Held wählen, dann den Gegenstand (Rucksack und Körper). Questrelevantes bleibt hier
## liegen. Liefert, ob etwas weggeworfen wurde.
static func _drop_something(ui: EventUi, heroes: Array[Hero]) -> bool:
	var chosen: Array[Hero] = await ui.choose_heroes(I18n.t(TEXT_FULL_WHO), heroes, 1)
	if chosen.is_empty():
		return false
	var hero := chosen[0]
	var slots: Array[String] = []
	var options := []
	for slot in Hero.BACKPACK_SLOTS + Hero.BODY_SLOTS:
		var item := hero.item_at(slot)
		if item != null:
			slots.append(slot)
			var count := hero.count_at(slot)
			options.append({"text": "%d × %s" % [count, item.item_name] if count > 1 and item.stackable else item.item_name})
	if slots.is_empty():
		return false
	options.append({"text": I18n.t(TEXT_DROP_BACK)})
	var index: int = await ui.show_text("", I18n.t(TEXT_DROP_WHAT) % hero.character_name, {}, options, true)
	if index < 0 or index >= slots.size():
		return false
	var dropped := hero.item_at(slots[index])
	var dropped_count := hero.count_at(slots[index]) if dropped.stackable else 1
	hero.set_slot(slots[index], null)
	if is_quest_item(dropped):
		leave(dropped, dropped_count)
	return true


## Was hier liegt, der Reihe nach anbieten (Ja: aufnehmen, bei vollem Gepäck wieder mit dem Fenster)
static func offer_here(ui: EventUi) -> void:
	var key := place_key()
	var lying: Array = GameState.world.left_items.get(key, [])
	if lying.is_empty():
		return
	GameState.world.left_items.erase(key)
	var heroes := GameState.active_heroes().filter(func(hero: Hero) -> bool: return hero.is_available())
	var available: Array[Hero] = []
	available.assign(heroes)
	for entry: Dictionary in lying:
		var item := Database.item(int(entry.item))
		var count := int(entry.count)
		if item == null or count <= 0:
			continue
		var what := "%d × %s" % [count, item.item_name] if count > 1 else item.item_name
		var answer: int = await ui.show_text("", I18n.t(TEXT_LYING_HERE) % what, {}, [
			{"text": NltTexts.text("GLOBLTXT", TEXT_YES)}, {"text": NltTexts.text("GLOBLTXT", TEXT_NO)}], false)
		if answer == 0 and not available.is_empty():
			# übrig Gebliebenes legt `give` selbst wieder hierher
			await give(ui, available, item, count)
		else:
			leave(item, count)
