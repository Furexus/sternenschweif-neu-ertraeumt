class_name AlchemyDSA2
extends RefCounted
## Alchemie nach DSA2, Teil von `MagicDSA2` (`docs/regeln/MAGIE.md` 6). Ohne eigenen Zustand; `magic`
## ist das Regelteil, das ruft (gespeichert würde es einen Kreisbezug bilden, den RefCounted nie
## freigibt).
## - Talent Alchemie anwenden (über „Talent anwenden“; angeboten in der Herberge und im
##   Lager): Alchemieset nötig; Rezept wählen (als Rezeptrolle dabei oder im Rezeptbuch), Zutaten und
##   AE prüfen; in der Herberge nur mit Zimmer, lange Versuche (ab 9 Stunden) nur dort und nur für so
##   viele gebuchte Tage. Dann vergeht die Brauzeit, und es wird gebraut.
## - Brauen: Zutaten verbrauchen (überzählige Flaschen kommen leer zurück), AE, Probe auf
##   Alchemie mit dem Zuschlag des Rezepts. Gelungen: das Erzeugnis; mit dem Geldscheißer läuft
##   der Held der Gruppe mit der höchsten Goldgier davon (G20.2, B-69). Misslungen: die erste Zutat (meist die Flasche) kommt zurück.

const ALCHEMY_SET := 47
const SKILL := "Alchimie"   # interner Talentschlüssel wie in den Spielständen; angezeigt wird „Alchemie“ (PT16)
## Rezepte (Reihenfolge wie `ItemCollectionsDSA2.RECIPES`): Zutaten,
## AE, Zuschlag der Probe, Brauzeit in Stunden
const TABLE := [
	{"ingredients": [42, 89, 122, 122, 126, 126], "ae": 0, "handicap": 8, "hours": 48},
	{"ingredients": [41, 122, 126], "ae": 0, "handicap": 5, "hours": 8},
	{"ingredients": [92, 125, 125, 126, 122], "ae": 10, "handicap": 5, "hours": 24},
	{"ingredients": [92, 92, 89, 41, 41], "ae": 0, "handicap": 5, "hours": 8},
	{"ingredients": [92, 129, 126, 63, 63], "ae": 15, "handicap": 8, "hours": 48},
	{"ingredients": [92, 129, 126, 124, 128], "ae": 12, "handicap": 7, "hours": 48},
	{"ingredients": [92, 126, 126, 157, 157, 131], "ae": 7, "handicap": 8, "hours": 48},
	{"ingredients": [92, 60, 60, 64], "ae": 5, "handicap": 2, "hours": 8},
	{"ingredients": [42, 61, 61, 64, 92, 126], "ae": 12, "handicap": 5, "hours": 24},
	{"ingredients": [91, 63, 64], "ae": 2, "handicap": 2, "hours": 8},
	{"ingredients": [92, 126, 126, 126, 157, 157, 157, 131], "ae": 15, "handicap": 12, "hours": 120},
	{"ingredients": [92, 157, 128, 122, 126], "ae": 0, "handicap": 6, "hours": 48},
	{"ingredients": [92, 61, 61, 124, 123, 126, 130], "ae": 25, "handicap": 10, "hours": 72},
	{"ingredients": [295, 225, 181, 107, 70, 315], "ae": 40, "handicap": 15, "hours": 150},
	# eigenes Rezept des Ports (Gegenstand 405, CH-Elixier, A97)
	{"ingredients": [92, 129, 126, 123, 60], "ae": 12, "handicap": 7, "hours": 48},
]
## Ab so vielen Stunden nur in der Herberge
const LONG_HOURS := 9
const HOURS_PER_DAY := 24
## Im Lager: danach 24 Stunden keine Regeneration im Schlaf
const CAMP_REGENERATION_BLOCK := 24 * 3600
## Flaschen: Glasflasche, Bronzeflasche; Wein- und Schnapsflasche (Glas), Öl (Bronze). Eine Flasche
## bleibt für den Trank, jede weitere kommt leer zurück.
const GLASS_BOTTLE := 31
const BRONZE_BOTTLE := 42
const GLASS_FILLED: Array[int] = [91, 92]
const OIL := 41
## Mit dem Geldscheißer läuft der Held mit der höchsten Goldgier davon (beste Eigenschaft 10 =
## GG über die sieben Plätze der aktiven Gruppe, auch der Brauer selbst und der Gast; bis G20.2 als „NPC 10“ gelesen)
const MONEY_SHITTER := 339
const GREED := "GG"

## SPELLS.LTX
const TEXT_NO_SET := 164
const TEXT_WHICH_RECIPE := 165
const TEXT_TAKE_ROOM := 166
const TEXT_TOO_LONG := 167
const TEXT_TAKES_HOURS := 168
const TEXT_WAIT := 170
const TEXT_DONT := 171
const TEXT_MISSING := 172
const TEXT_NO_RECIPES := 173
## GLOBLTXT
const GLOBL_BREWED := 34
const GLOBL_NOT_BREWED := 35
const GLOBL_NO_ASTRAL := 340
const GLOBL_GREEDY_RUNS := 441


## Rezeptnummern (Index in `TABLE`), nach denen `hero` brauen kann: die Rolle dabei oder das Rezept
## im Rezeptbuch
func recipes(hero: Hero) -> Array[int]:
	var book := hero.slot_of(ItemCollectionsDSA2.RECIPE_BOOK)
	var result: Array[int] = []
	for index in TABLE.size():
		var recipe: int = ItemCollectionsDSA2.RECIPES[index]
		if hero.has_item(recipe) or (not book.is_empty() and recipe in hero.item_at(book).attached):
			result.append(index)
	return result


## Erste fehlende Zutat (Gegenstandsnummer), 0 = alles da (zählt mehrfache Zutaten)
func missing_ingredient(hero: Hero, index: int) -> int:
	var needed := {}
	for ingredient: int in TABLE[index].ingredients:
		needed[ingredient] = needed.get(ingredient, 0) + 1
		if _carried(hero, ingredient) < needed[ingredient]:
			return ingredient
	return 0


func alchemy(magic: MagicDSA2, hero: Hero, lodging: MagicRules.Lodging) -> bool:
	if not hero.has_item(ALCHEMY_SET):
		await magic.say(magic.spells_text(TEXT_NO_SET))
		return false
	var available := recipes(hero)
	if available.is_empty():
		await magic.say(magic.spells_text(TEXT_NO_RECIPES) % hero.character_name)
		return false
	var names: Array = available.map(func(recipe: int) -> String:
		return Database.item(ItemCollectionsDSA2.PRODUCTS[recipe]).item_name)
	var choice: int = await magic.windows().choose(magic.spells_text(TEXT_WHICH_RECIPE), names)
	if choice < 0:
		return false
	var index := available[choice]
	var entry: Dictionary = TABLE[index]
	var missing := missing_ingredient(hero, index)
	if missing != 0:
		await magic.say(magic.spells_text(TEXT_MISSING) % Database.item(missing).item_name)
		return false
	if hero.astral_energy < entry.ae:
		await magic.say(NltTexts.text("GLOBLTXT", GLOBL_NO_ASTRAL) % hero.character_name)
		return false
	if lodging.inn and lodging.days < 0:
		await magic.say(magic.spells_text(TEXT_TAKE_ROOM))
		return false
	var hours: int = entry.hours
	if hours >= LONG_HOURS:
		@warning_ignore("integer_division")
		if not lodging.inn or hours / HOURS_PER_DAY > lodging.days:
			await magic.say(magic.spells_text(TEXT_TOO_LONG) % hours)
			return false
		var wait: int = await magic.windows().choose(magic.spells_text(TEXT_TAKES_HOURS) % hours,
			[magic.spells_text(TEXT_WAIT), magic.spells_text(TEXT_DONT)])
		if wait != 0:
			return false
	World.clock.advance(hours * 3600)
	var messages: Array[String] = []
	if lodging.inn:
		# Die Gruppe schläft die Brauzeit in der Herberge (mit der Zimmerart, ohne Zurücksetzen)
		var group: Array[Hero] = []
		group.assign(GameState.group_of(hero))
		GameState.rules.rest.sleep_group(group, lodging.quality, 0, messages)
	else:
		hero.regeneration_block_seconds = CAMP_REGENERATION_BLOCK
	messages.append(brew(magic, hero, index))
	await magic.say("\n".join(PackedStringArray(messages)))
	return true


## Brauen; `aborted`: abgebrochen, gilt als misslungen
func brew(magic: MagicDSA2, hero: Hero, index: int, aborted := false) -> String:
	var entry: Dictionary = TABLE[index]
	var product := Database.item(ItemCollectionsDSA2.PRODUCTS[index])
	_use_ingredients(hero, entry.ingredients)
	magic.spend_astral(hero, entry.ae)
	var result := magic.checks.skill(hero, SKILL, entry.handicap)
	if result > 0 and not aborted:
		if product.item_index == MONEY_SHITTER:
			var runaway := magic.checks.hero_with_best_attribute(GameState.active_heroes(), GREED)
			if runaway != null:
				# Argumente wie im Original (beide Sprachen): Brauer, Ausreißer, Pronomen des Ausreißers (Dativ)
				var text := NltTexts.fill("GLOBLTXT", GLOBL_GREEDY_RUNS, [hero.character_name,
					runaway.character_name, runaway.dative_pronoun()], {1: hero, 2: runaway, 3: runaway})
				# Held verlässt die Gruppe: Er nimmt seinen Anteil an der Kasse mit und ist fort. Wird die aktive
				# Gruppe dabei leer, springt `SkillUse` zur nächsten Gruppe (`GroupChoices.leave_empty_group`)
				if runaway == GameState.guest:
					GameState.leave_npc()
				else:
					GameState.remove_hero(runaway)
				return text
		hero.add_to_backpack(product)
		return NltTexts.text("GLOBLTXT", GLOBL_BREWED) % [hero.character_name,
			product.with_article(Item.Case.ACCUSATIVE)]
	hero.add_to_backpack(Database.item(entry.ingredients[0]))
	return NltTexts.text("GLOBLTXT", GLOBL_NOT_BREWED) % [hero.character_name,
		product.with_article(Item.Case.ACCUSATIVE)]


## Zutaten wegnehmen: die erste Flasche bleibt für den Trank, jede weitere Wein- oder
## Schnapsflasche kommt als Glasflasche, jedes weitere Öl als Bronzeflasche zurück
func _use_ingredients(hero: Hero, ingredients: Array) -> void:
	var bottle := false
	for ingredient: int in ingredients:
		var slot := hero.slot_of(ingredient)
		if not slot.is_empty():
			hero.remove_one(slot)
		if ingredient in [GLASS_BOTTLE, BRONZE_BOTTLE]:
			bottle = true
		elif ingredient in GLASS_FILLED or ingredient == OIL:
			if bottle:
				hero.add_to_backpack(Database.item(GLASS_BOTTLE if ingredient != OIL else BRONZE_BOTTLE))
			bottle = true


func _carried(hero: Hero, item_index: int) -> int:
	var count := 0
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot_name)
		if item != null and item.item_index == item_index:
			count += hero.count_at(slot_name) if item.stackable else 1
	return count

