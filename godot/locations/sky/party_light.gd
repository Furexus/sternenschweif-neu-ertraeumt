class_name PartyLight
extends RefCounted
## Lichtquelle der Gruppe für die Lichttabelle der Dungeons (G5.4, `docs/regeln/HIMMEL_UND_LICHT.md` §3):
## Das Original zählt die Lichtwerte der Helden zusammen, höchstens 5; leuchtet einer „Dunkelheit“
## (−5), ist es −5. Lichtwert eines Helden:
## - Dunkelheit (Zustand 19): −5;
## - Flim Flam (Zustand 18): 5;
## - sonst je Platz am Körper und im Rucksack: brennende Laterne +3, Zauberstab ab Stabzauber 2 +3,
##   brennende Fackel +2; höchstens 5.
## In Binge 2–4 zählt das Licht nicht, solange die Fackeln am Relief brennen (`binge2_relief_torches_burning`, B2-11, `SkyState`).

const MAX_LIGHT := 5
const DARKNESS := -5
const BURNING_LANTERN := 249
const BURNING_TORCH := 22
const MAGIC_STAFF := 133
const LANTERN_LIGHT := 3
const STAFF_LIGHT := 3
const TORCH_LIGHT := 2
## Ab diesem Stabzauber leuchtet der Zauberstab
const STAFF_SPELL_LIGHT := 2
## Karten, in denen die brennenden Relieffackeln das Licht der Gruppe ersetzen, und ihr Merker
const RELIEF_MAPS := ["BINGE2", "BINGE3", "BINGE4"]
const RELIEF_FLAG := &"binge2_relief_torches_burning"


## Licht der Gruppe (−5 … 5)
static func level(members: Array) -> int:
	var total := 0
	for hero: Hero in members:
		if hero == null:
			continue
		var light := of_hero(hero)
		if light == DARKNESS:
			return DARKNESS
		total += light
	return mini(total, MAX_LIGHT)


## Lichtwert eines Helden (−5 … 5)
static func of_hero(hero: Hero) -> int:
	if hero.has_spell_state(TimedEffect.Kind.DARKNESS):
		return DARKNESS
	if hero.has_spell_state(TimedEffect.Kind.LIGHT):
		return MAX_LIGHT
	var light := 0
	for slot in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := hero.item_at(slot)
		if item == null:
			continue
		match item.item_index:
			BURNING_LANTERN:
				light += LANTERN_LIGHT
			MAGIC_STAFF:
				if hero.staff_spell >= STAFF_SPELL_LIGHT:
					light += STAFF_LIGHT
			BURNING_TORCH:
				light += TORCH_LIGHT
	return mini(light, MAX_LIGHT)


## Lichtquellen der Gruppe für das moderne Dungeonlicht (`DungeonLights`): Art → Anzahl (Flim Flam je Held mit dem
## Zustand, sonst je Platz brennende Fackel, Laterne, Zauberstab ab Stabzauber 2). Anders als `level` zählen hier alle
## Quellen (auch Gegenstände neben Flim Flam). Leuchtet einer „Dunkelheit“, gibt es keine.
static func sources(members: Array) -> Dictionary:
	var result := {}
	for hero: Hero in members:
		if hero == null or hero.dead:
			continue
		if hero.has_spell_state(TimedEffect.Kind.DARKNESS):
			return {}
		if hero.has_spell_state(TimedEffect.Kind.LIGHT):
			result[DungeonLights.FLIM_FLAM] = int(result.get(DungeonLights.FLIM_FLAM, 0)) + 1
		for slot in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot)
			if item == null:
				continue
			var kind := &""
			match item.item_index:
				BURNING_TORCH:
					kind = DungeonLights.TORCH
				BURNING_LANTERN:
					kind = DungeonLights.LANTERN
				MAGIC_STAFF:
					if hero.staff_spell >= STAFF_SPELL_LIGHT:
						kind = DungeonLights.STAFF
			if kind != &"":
				result[kind] = int(result.get(kind, 0)) + 1
	return result


## Brennen auf dieser Karte die Fackeln am Relief (Binge 2–4, `binge2_relief_torches_burning`)?
static func relief_burning(map_name: String) -> bool:
	return map_name in RELIEF_MAPS and GameState.world.is_set(RELIEF_FLAG)


## Licht, das für die Karte zählt (ohne Licht in Binge 2–4, solange die Relieffackeln brennen)
static func for_map(map_name: String, members: Array) -> int:
	if relief_burning(map_name):
		return 0
	return level(members)
