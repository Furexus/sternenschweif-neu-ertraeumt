class_name ItemCollectionsDSA2
extends RefCounted
## Schlüsselbund und Rezeptbuch nach DSA2, Teil von `ItemsDSA2` (`docs/regeln/USE_BEDINGUNGEN.md`
## „Benutzen nach DSA2“): Beide sammeln Gegenstände in sich (`Item.attached`, im Original ein Bitfeld
## im Inventarplatz). Ohne eigenen Zustand; `items` ist das Regelteil, das ruft (gespeichert würde
## es einen Kreisbezug bilden, den RefCounted nie freigibt).
## - Schlüsselbund (Handler 17): Schlüssel anhängen und abnehmen; Türen und Truhen erkennen
##   angehängte Schlüssel.
## - Rezeptbuch: Rezepte mit Schreibzeug abschreiben (Handler 14), anschauen (Handler 15).

const KEYRING := 325
const RECIPE_BOOK := 191
const EMPTY_BOOK := 29
const WRITING_KIT := 36
## Schlüssel des Schlüsselbunds. Anhängen und Abnehmen lesen einen 27. Eintrag mit, den
## Kurzbogen (Regelvariante A15); Türen, Truhen und das Anschauen zählen nur die 26 Schlüssel.
const KEYS: Array[int] = [187, 194, 195, 201, 208, 209, 210, 211, 212, 219, 222, 254, 259, 266, 273,
	281, 300, 301, 302, 303, 304, 305, 306, 307, 308, 347]
const SHORT_BOW := 9
## Rezepte und ihre Erzeugnisse, nach denen die Auswahl sie benennt; das letzte (CH-Elixier) ist ein eigenes des Ports (A97)
const RECIPES: Array[int] = [167, 169, 202, 203, 204, 205, 206, 186, 240, 242, 243, 244, 241, 338, 405]
const PRODUCTS: Array[int] = [166, 168, 180, 239, 153, 147, 154, 145, 146, 237, 155, 238, 236, 339, 228]

## USE.LTX
const TEXT_USED_UP := 2
const TEXT_NO_SCROLL := 55
const TEXT_WHICH_COPY := 56
const TEXT_WHICH_READ := 57
const TEXT_COPIED := 58
const TEXT_NO_RECIPE := 59
const TEXT_NO_WRITING_KIT := 61
const TEXT_BOOK_EMPTY := 73
const TEXT_ALREADY_COPIED := 88
const TEXT_NO_KEYRING := 101
const TEXT_WHICH_ATTACH := 102
const TEXT_NO_KEY := 103
const TEXT_ALREADY_ATTACHED := 104
const TEXT_ALL_COPIED := 105
const TEXT_WHICH_DETACH := 110
## ITEM.LTX: „Er enthält %d Schlüssel.“, „Es enthält %d Rezepte.“
const ITEM_KEYS := 0
const ITEM_RECIPES := 1
## F84: Niemand hat Platz für den abgenommenen Schlüssel
const TEXT_KEY_NO_ROOM := "Niemand in der Gruppe hat Platz für %s. Der Schlüssel bleibt am Schlüsselbund."

## Zeile beim Anschauen, "" bei allem anderen oder leer
func contents_text(item: Item) -> String:
	var count := 0
	var text := 0
	if item.item_index == KEYRING:
		count = item.attached.filter(func(key: int) -> bool: return key in KEYS).size()
		text = ITEM_KEYS
	elif item.item_index == RECIPE_BOOK:
		count = item.attached.size()
		text = ITEM_RECIPES
	return NltTexts.text("ITEM", text) % count if count > 0 else ""


## Hängt der Schlüssel `item_index` am (ersten) Schlüsselbund des Helden?
func on_keyring(_items: ItemsDSA2, hero: Hero, item_index: int) -> bool:
	var ring: String = hero.slot_of(KEYRING)
	return item_index in KEYS and not ring.is_empty() and item_index in hero.item_at(ring).attached


## Schlüsselbund (Handler 17): ein Schlüssel wird angehängt, der Schlüsselbund allein nimmt einen ab,
## der Schlüsselbund an einem Ziel hängt an
func keyring(items: ItemsDSA2, hero: Hero, slot_name: String, target_slot: String) -> void:
	var item := hero.item_at(slot_name)
	var target := hero.item_at(target_slot) if not target_slot.is_empty() else null
	var ring: String = slot_name if item.item_index == KEYRING \
		else (target_slot if target != null and target.item_index == KEYRING else hero.slot_of(KEYRING))
	if ring.is_empty():
		await items._say(_use(TEXT_NO_KEYRING, [hero.character_name]))
		return
	if item.item_index == KEYRING and target == null:
		await _detach(items, hero, ring)
		return
	var key := item.item_index if item.item_index != KEYRING else (target.item_index if target != null else 0)
	if key in _keys():
		if key in hero.item_at(ring).attached:
			await items._say(_use(TEXT_ALREADY_ATTACHED))
			return
		_attach(items, hero, ring, key)
		return
	var loose := _keys().filter(func(each: int) -> bool:
		return not hero.slot_of(each).is_empty() and each not in hero.item_at(ring).attached)
	if loose.is_empty():
		await items._say(_use(TEXT_NO_KEY, [hero.character_name]))
		return
	var index := 0 if loose.size() == 1 else await _choose(items, TEXT_WHICH_ATTACH, loose)
	if index >= 0:
		_attach(items, hero, ring, loose[index])


func _detach(items: ItemsDSA2, hero: Hero, ring: String) -> void:
	var on_ring := _keys().filter(func(key_index: int) -> bool: return key_index in hero.item_at(ring).attached)
	if on_ring.is_empty():
		return
	var index := 0 if on_ring.size() == 1 else await _choose(items, TEXT_WHICH_DETACH, on_ring)
	if index < 0:
		return
	# F84: erst Platz suchen, dann abnehmen. Im Original ist der Schlüssel weg, wenn niemand Platz hat.
	var key := Database.item(on_ring[index])
	for other in [hero] + GameState.group_of(hero):
		if other != null and other.add_to_backpack(key, items.initial_count(key)):
			items.own(hero, ring).attached.erase(on_ring[index])
			return
	await items._say(TranslationServer.translate(I18n.t(TEXT_KEY_NO_ROOM)) % key.with_article(Item.Case.ACCUSATIVE, true))


func _attach(items: ItemsDSA2, hero: Hero, ring: String, key: int) -> void:
	items.own(hero, ring).attached.append(key)
	hero.remove_one(hero.slot_of(key))


func _keys() -> Array[int]:
	var keys := KEYS.duplicate()
	if Settings.rules.keyring_bow_bug:
		keys.append(SHORT_BOW)
	return keys


## Rezept abschreiben (Handler 14): braucht Schreibzeug und das Rezeptbuch oder ein leeres Buch
func copy_recipe(items: ItemsDSA2, hero: Hero, slot_name: String, target_slot: String) -> void:
	var item := hero.item_at(slot_name)
	if item.item_index == RECIPE_BOOK and target_slot.is_empty():
		await read_recipe_book(items, hero, slot_name)
		return
	var name := hero.character_name
	var kit: String = hero.slot_of(WRITING_KIT)
	if kit.is_empty():
		await items._say(_use(TEXT_NO_WRITING_KIT, [name]))
		return
	if hero.count_at(kit) < 1:
		await items._say(_use(TEXT_USED_UP, [hero.item_at(kit).with_article(Item.Case.NOMINATIVE, true)]))
		return
	var book: String = hero.slot_of(RECIPE_BOOK)
	if book.is_empty():
		book = hero.slot_of(EMPTY_BOOK)
	if book.is_empty():
		await items._say(_use(TEXT_NO_SCROLL, [name]))
		return
	var in_book: Array[int] = []
	if hero.item_at(book).item_index == RECIPE_BOOK:
		in_book = hero.item_at(book).attached
	# Das benutzte bzw. angeklickte Rezept; steht es schon im Buch, sagt das Spiel es und bietet die
	# übrigen an
	var recipe := 0
	for candidate: Item in [item, hero.item_at(target_slot) if not target_slot.is_empty() else null]:
		if recipe == 0 and candidate != null and candidate.item_index in RECIPES:
			if candidate.item_index in in_book:
				await items._say(_use(TEXT_ALREADY_COPIED))
			else:
				recipe = candidate.item_index
	if recipe == 0:
		var carried := RECIPES.filter(func(each: int) -> bool: return not hero.slot_of(each).is_empty())
		var new := carried.filter(func(each: int) -> bool: return each not in in_book)
		if new.is_empty():
			await items._say(_use(TEXT_ALL_COPIED) if not carried.is_empty() else _use(TEXT_NO_RECIPE, [name]))
			return
		var index := 0 if new.size() == 1 else await _choose(items, TEXT_WHICH_COPY, new)
		if index < 0:
			return
		recipe = new[index]
	if hero.item_at(book).item_index != RECIPE_BOOK:
		hero.set_slot(book, Database.item(RECIPE_BOOK), hero.count_at(book))
	items.own(hero, book).attached.append(recipe)
	var product := Database.item(PRODUCTS[RECIPES.find(recipe)])
	if await items._ui().confirm(_use(TEXT_COPIED, [product.item_name])):
		hero.remove_one(hero.slot_of(recipe))
	hero.set_slot(kit, hero.item_at(kit), hero.count_at(kit) - 1)


## Rezeptbuch anschauen (Handler 15): Auswahl, bis abgebrochen wird; bei einem Rezept einmal
func read_recipe_book(items: ItemsDSA2, hero: Hero, slot_name: String) -> void:
	var recipes := RECIPES.filter(func(each: int) -> bool: return each in hero.item_at(slot_name).attached)
	if recipes.is_empty():
		await items._say(_use(TEXT_BOOK_EMPTY))
		return
	if recipes.size() == 1:
		await items._say(items._recipe_text(recipes[0]))
		return
	while true:
		var index := await _choose(items, TEXT_WHICH_READ, recipes)
		if index < 0:
			return
		await items._say(items._recipe_text(recipes[index]))


## Auswahl unter Schlüsseln bzw. Rezepten (Rezepte heißen nach ihrem Erzeugnis); -1 = Abbruch
func _choose(items: ItemsDSA2, title: int, choices: Array) -> int:
	var names: Array = choices.map(func(each: int) -> String:
		var named := PRODUCTS[RECIPES.find(each)] if each in RECIPES else each
		return Database.item(named).item_name)
	return await items._ui().choose(_use(title), names)


func _use(index: int, values: Array = []) -> String:
	var text := NltTexts.text("USE", index).replace("^", NltTexts.NO_BREAK_SPACE)
	return text % values if not values.is_empty() else text
