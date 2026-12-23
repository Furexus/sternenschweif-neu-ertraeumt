class_name RestDSA2
extends RestRules
## Schlaf und Regeneration nach DSA2 (`docs/regeln/RAST_UND_ZEIT.md` §1):
## - `sleep`: je Held und Nacht.
## - `inn_quality`: Schlaf in der Herberge.
## - `camp_quality`, `camp_bonus`, `camp_night`: Schlafqualität im Lager (Qualität der Gruppe aus
##   der Ausrüstung, Zuschlag je Held aus dem Verlauf der Nacht, Frostschäden); das Lager (G5)
##   liefert nur den Verlauf der Nacht (`CampNight`) und die Marken der Helden.

## GLOBLTXT: „%s regeneriert %d LE-Punkt(e)“, „%s Astralenergie steigt um …“, schlaflose
## Nacht, „%s verliert …“, „%s Astralenergie sinkt um …“,
## „Punkt“/„Punkte“
const TEXT_LIFE_GAINED := 31
const TEXT_ASTRAL_GAINED := 32
const TEXT_SLEEPLESS := 33
const TEXT_LIFE_LOST := 388
const TEXT_ASTRAL_LOST := 389
const TEXT_POINT := 28
const TEXT_POINTS := 29
## Auf einem Schiff wird man mit W100 < 10 (9 %) seekrank und regeneriert in dieser Nacht nicht
const SEASICK_BELOW := 10
## Ruhige Nacht (`Hero.restful_nights`): LE + W10, AE doppelt; ein negatives Ergebnis wird zu
## +2 LE bzw. +1 AE
const RESTFUL_LIFE_DIE := 10
const RESTFUL_MIN_LIFE := 2
const RESTFUL_MIN_ASTRAL := 1
## Herberge: Qualität unter 8 schläft sich besser (+1), über 15 schlechter (−1)
const GOOD_INN_BELOW := 8
const BAD_INN_ABOVE := 15
## Wer so viele Wachschichten hatte, schläft nicht (weniger als 2)
const GROUP_SLEEP_MAX_SHIFTS := 2
## Lager: Essbesteck, Essgeschirr, Kupferkessel; Feuer aus Zunderkästchen, brennender Fackel oder
## brennender Laterne
const CUTLERY := 87
const DISHES := 88
const COPPER_KETTLE := 295
const FIRE_SOURCES: Array[int] = [85, 22, 249]
## Schlafsack und Decke (Zuschlag +1, Schutz vor Kälte und Frostschäden)
const SLEEPING_BAG := 294
const BLANKET := 72
## Landschaften des Lagers, die als kalt gelten
const TERRAIN_MOUNTAINS := 4
const TERRAIN_MOUNTAIN_VALLEY := 5
## Verlauf der Nacht: 99 = Eilmarsch trotz Warnung
const COURSE_FORCED_MARCH_WARNING := 99
## Hunger oder Durst über 99 (also 100) kostet 5
const STARVING_ABOVE := 99
const STARVING_PENALTY := 5
## Zuschläge: Wachschicht, Kräuter gesucht, Vorräte gesucht oder gezaubert, Kälte
const GUARD_SHIFT_PENALTY := 2
const HERBS_PENALTY := 2
const SUPPLIES_PENALTY := 1
const COLD_PENALTY := 2
## Frostschäden im Wildnis-Lager in Prozent: kalte Lage ohne Schlafsack mit Decke bzw. ganz ohne,
## sonst (nicht im Hochsommer) ganz ohne
const FROSTBITE_WITH_BLANKET := 2
const FROSTBITE_COLD := 5
const FROSTBITE_MILD := 2
## A97 (Z-09): Lager in der Wildnis bei Unwetter (gespürte Wetterstufe ab 3) – Erholung −1
const STORM_WEATHER := 3
const STORM_PENALTY := 1
## Stadt- und Dungeonlager: höchstens 10 Stunden zählen; (Stunden − 8) / 2 + 3, im Winter ohne
## Schlafsack (Stunden − 10) / 2 + 3
const LONG_REST_MAX_HOURS := 10
## A90 modern: Kraft der Natur des Druiden im Lager, W3 + 1 AE
const DRUID_NATURE_DIE := 3
## A97: Zustand „unruhige Nacht“ (`EventStatus.SPECIAL`, `Hero.event_states`): die nächste Nacht erholt nur halb
const RESTLESS := &"restless"


## Eine Nacht. Keine Regeneration für Tote, bei laufender Regenerationssperre und mit
## einer aktiven Krankheit oder einem aktiven Gift (dann nur GLOBLTXT 33). Sonst LE und AE je
## W6 + Qualität (nicht unter 0), Zauberkundige nehmen den größeren Wurf für die LE; dazu die ruhige
## Nacht und `bonus`. Ein negatives Ergebnis kostet LE (halbiert) bzw. AE (gedrittelt).
func sleep(hero: Hero, quality: int, bonus: int, messages: Array[String], at_sea := false) -> void:
	# A97: unruhige Nacht (LE-2 Küchendienst, GK-4 der Tote am Weg) - halbe Erholung, gilt für eine Nacht
	var restless: bool = hero.event_states.get(RESTLESS, 0) > 0
	hero.event_states.erase(RESTLESS)
	if hero.dead or hero.regeneration_block_seconds > 0:
		return
	if at_sea and dice.about(I18n.t("%s: seekrank, keine Erholung") % hero.character_name, SEASICK_BELOW - 1).roll(100) < SEASICK_BELOW:
		return
	if hero.active_disease() != 0 or hero.active_poison() != 0:
		messages.append(_globl(TEXT_SLEEPLESS) % hero.character_name)
		return
	var life := maxi(0, dice.about(I18n.t("%s: Erholung LE (Güte %+d)") % [hero.character_name, quality]).roll(6) + quality)
	var astral := maxi(0, dice.about(I18n.t("%s: Erholung AE (Güte %+d)") % [hero.character_name, quality]).roll(6) + quality)
	if hero.is_spellcaster() and life < astral:
		var swap := life
		life = astral
		astral = swap
	if hero.restful_nights > 0:
		life += dice.about(I18n.t("%s: Erholung LE, ruhiger Schlaf") % hero.character_name).roll(RESTFUL_LIFE_DIE)
		astral *= 2
	# Schwierigkeitsgrad (G13.1d): zusätzliche Erholung je Rast
	life += bonus + GameState.difficulty.rest_bonus
	astral += bonus + GameState.difficulty.rest_bonus
	if restless:
		life = _halved(life)
		astral = _halved(astral)
	if life < 0:
		life = _toward_zero(life, 2) if hero.restful_nights == 0 else RESTFUL_MIN_LIFE
	if astral < 0:
		astral = _toward_zero(astral, 3) if hero.restful_nights == 0 else RESTFUL_MIN_ASTRAL
	hero.restful_nights = maxi(0, hero.restful_nights - 1)

	var missing := hero.missing_life()
	if life < 0 and hero.is_available():
		conditions.damage(hero, -life, messages)
		messages.append(_globl(TEXT_LIFE_LOST) % [hero.character_name, -life, _points(-life)])
	elif missing != 0 and life != 0:
		# Ein Bewusstloser mit negativem Ergebnis landet hier: nichts geheilt, die Meldung nennt
		# trotzdem den Betrag (so im Original)
		life = mini(life, missing)
		conditions.heal(hero, life)
		messages.append(_globl(TEXT_LIFE_GAINED) % [hero.character_name, absi(life), _points(absi(life))])

	if not hero.is_spellcaster():
		return
	var missing_astral := hero.max_astral - hero.astral_energy
	if astral < 0:
		hero.change_astral(astral)
		messages.append(_globl(TEXT_ASTRAL_LOST) % [hero.genitive_name(), -astral, _points(-astral)])
	elif missing_astral != 0 and astral != 0:
		astral = mini(astral, missing_astral)
		hero.change_astral(astral)
		messages.append(_globl(TEXT_ASTRAL_GAINED) % [hero.genitive_name(), astral, _points(astral)])


## Halbe Erholung (aufgerundet); ein Verlust bleibt, wie er ist
static func _halved(amount: int) -> int:
	@warning_ignore("integer_division")
	return (amount + 1) / 2 if amount > 0 else amount


## Schlaf der Gruppe: Wer den Stabzauber gewirkt hat oder zwei Wachen hatte,
## schläft diese Nacht nicht. Die Marken bleiben stehen; gelöscht werden sie nur von `reset_rest_marks`
## (G15.1, R3)
func sleep_group(heroes: Array[Hero], quality: int, bonus: int, messages: Array[String]) -> void:
	for hero in heroes:
		if hero == null or hero.rest_spent or hero.guard_shifts >= GROUP_SLEEP_MAX_SHIFTS:
			continue
		sleep(hero, quality, bonus, messages)


## Wachschichten 0, Stabzauber und Suchmarken aus. Aufgerufen nach jeder Nacht in einer gewöhnlichen
## Herberge und am Ende des Lagers für alle Gruppen - nicht im Bordell,
## in der belagerten Herberge, beim Brauen und in der freien Nacht von Lowangen
func reset_rest_marks(heroes: Array[Hero]) -> void:
	for hero in heroes:
		if hero == null:
			continue
		hero.guard_shifts = 0
		hero.rest_spent = false
		hero.camp_supplies_searched = false
		hero.camp_herbs_searched = false


func inn_quality(room: int, quality: int) -> int:
	if quality < GOOD_INN_BELOW:
		return room + 1
	if quality > BAD_INN_ABOVE:
		return room - 1
	return room


## Grundwert 1; mit Essbesteck 2; +1 mit Essgeschirr oder Kupferkessel; −2 ohne Feuer
func camp_quality(companions: Array[Hero]) -> int:
	var quality := 2 if _group_has(companions, CUTLERY) else 1
	if _group_has(companions, DISHES) or _group_has(companions, COPPER_KETTLE):
		quality += 1
	if not FIRE_SOURCES.any(func(item_index: int) -> bool: return _group_has(companions, item_index)):
		quality -= 2
	return quality


## Schlafqualität im Lager für einen Helden, in der Reihenfolge des Originals
func camp_bonus(hero: Hero, night: RestRules.CampNight) -> int:
	var bonus: int
	var winter := night.season == CalendarRules.Season.WINTER
	var has_bag := hero.has_item(SLEEPING_BAG)
	var has_blanket := hero.has_item(BLANKET)
	if night.town_or_dungeon:
		var hours := mini(night.entered, LONG_REST_MAX_HOURS)
		bonus = _toward_zero(hours - (10 if winter and not has_bag else 8), 2) + 3
	else:
		bonus = night.course
		if bonus > 90:
			bonus -= 99
			if hero.life * 2 <= hero.max_life:
				bonus -= dice.about(I18n.t("%s: Abzug nach gestörter Nacht") % hero.character_name).roll(5)
		if night.entered > 0:
			bonus -= night.entered
		if has_bag or has_blanket:
			bonus += 1
		if _is_cold(night, has_bag, has_blanket):
			bonus -= COLD_PENALTY
		# A97 (Z-09): Unwetter (gespürte Wetterstufe 3–4) – alle schlafen schlechter; Sturmgebrüll schützt
		if not Settings.rules.no_extra_probes and night.weather >= STORM_WEATHER:
			bonus -= STORM_PENALTY
	if hero.hunger > STARVING_ABOVE or hero.thirst > STARVING_ABOVE:
		bonus -= STARVING_PENALTY
	bonus -= hero.guard_shifts * GUARD_SHIFT_PENALTY
	hero.guard_shifts = 0
	if hero.camp_herbs_searched:
		bonus -= HERBS_PENALTY
		hero.camp_herbs_searched = false
	if hero.rest_spent or hero.camp_supplies_searched:
		bonus -= SUPPLIES_PENALTY
		hero.rest_spent = false
		hero.camp_supplies_searched = false
	return bonus


## Ruß abwaschen (G20.1c, A51 modern): nach der Nacht, wenn Wasser da ist – jeder rußige Held CH +2 zurück
const TEXT_SOOT_WASHED := "%s wäscht sich den Ruß aus Gesicht und Kleidern."


func wash_soot(heroes: Array[Hero], water: bool, messages: Array[String]) -> void:
	if Settings.rules.soot_stays or not water:
		return
	for hero in heroes:
		if hero == null or hero.dead or int(hero.event_states.get(&"sooty", 0)) == 0:
			continue
		hero.event_states.erase(&"sooty")
		conditions.change_attribute(hero, "CH", 2, messages)
		messages.append(TranslationServer.translate(TEXT_SOOT_WASHED) % hero.character_name)


## Hat die Gruppe Wasser (ein Wasserschlauch, nicht leer)?
static func has_water(heroes: Array[Hero]) -> bool:
	for hero in heroes:
		if hero == null:
			continue
		for slot in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var food := hero.item_at(slot) as Food
			if food != null and food.satiates == Food.Satiation.THIRST and food.fill != Food.Fill.EMPTY:
				return true
	return false


func camp_night(heroes: Array[Hero], night: RestRules.CampNight, messages: Array[String]) -> void:
	var quality := camp_quality(heroes)
	CampLog.line("Nacht: Lagerqualität %d (Ausrüstung), Verlauf %d, Vorfall %d, Jahreszeit %d, Landschaft %d"
		% [quality, night.course, night.entered, night.season, night.terrain])
	for hero in heroes:
		if hero == null:
			continue
		if CampLog.is_active():
			var has_bag := hero.has_item(SLEEPING_BAG)
			var has_blanket := hero.has_item(BLANKET)
			CampLog.line("%s: Schlafsack %s, Decke %s, kalt %s, Hunger/Durst über %d %s, Wachschichten %d, Kräuter gesucht %s, Vorräte/Stabzauber %s"
				% [hero.character_name, has_bag, has_blanket, _is_cold(night, has_bag, has_blanket), STARVING_ABOVE,
				hero.hunger > STARVING_ABOVE or hero.thirst > STARVING_ABOVE, hero.guard_shifts, hero.camp_herbs_searched,
				hero.rest_spent or hero.camp_supplies_searched])
		var life_before := hero.life
		var astral_before := hero.astral_energy
		var bonus := camp_bonus(hero, night) + night.extra_bonus
		if not night.town_or_dungeon:
			_frostbite_test(hero, night)
		sleep(hero, quality, bonus, messages)
		if not night.town_or_dungeon:
			druid_nature(hero, messages)
		CampLog.decision("%s: Bonus %+d, LE %d → %d, AE %d → %d" % [hero.character_name, bonus, life_before, hero.life,
			astral_before, hero.astral_energy])
	wash_soot(heroes, has_water(heroes), messages)


## A90 modern (Forum E-09): Ein Druide schöpft bei einer Nacht im Freien (nicht in Städten und Dungeons) zusätzlich
## W3 + 1 AE aus der Natur – nicht, wenn er nicht regeneriert (tot, Regenerationssperre, krank oder vergiftet)
func druid_nature(hero: Hero, messages: Array[String]) -> void:
	if Settings.rules.druid_original or hero.hero_class != Hero.HeroClass.DRUID or hero.dead \
			or hero.regeneration_block_seconds > 0 or hero.active_disease() != 0 or hero.active_poison() != 0:
		return
	var gain := mini(dice.about(I18n.t("%s: AE aus der Natur") % hero.character_name).sum(1, DRUID_NATURE_DIE, 1), hero.max_astral - hero.astral_energy)
	if gain <= 0:
		return
	hero.change_astral(gain)
	messages.append(I18n.t("%s schöpft in der Nacht unter freiem Himmel Kraft aus der Natur und gewinnt %d AE.")
		% [hero.character_name, gain])


## Winter ohne Schlafsack; sonst (auch Winter mit Schlafsack) Gebirge oder Bergtal ohne Decke
func _is_cold(night: RestRules.CampNight, has_bag: bool, has_blanket: bool) -> bool:
	if night.season == CalendarRules.Season.WINTER and not has_bag:
		return true
	return night.terrain in [TERRAIN_MOUNTAINS, TERRAIN_MOUNTAIN_VALLEY] and not has_blanket


## Der Frostschäden-Wurf im Wildnis-Lager: im Winter oder im Gebirge 5 % (2 % mit Decke, nie mit
## Schlafsack), sonst 2 % ohne Schlafsack und Decke, aber nicht im Sommer außer im Bergtal
func _frostbite_test(hero: Hero, night: RestRules.CampNight) -> void:
	var has_bag := hero.has_item(SLEEPING_BAG)
	var has_blanket := hero.has_item(BLANKET)
	if has_bag:
		return
	if night.season == CalendarRules.Season.WINTER or night.terrain == TERRAIN_MOUNTAINS:
		conditions.disease_test(hero, Hero.Disease.FROSTBITE,
				FROSTBITE_WITH_BLANKET if has_blanket else FROSTBITE_COLD)
	elif (night.season != CalendarRules.Season.SUMMER or night.terrain == TERRAIN_MOUNTAIN_VALLEY) \
			and not has_blanket:
		conditions.disease_test(hero, Hero.Disease.FROSTBITE, FROSTBITE_MILD)


func _group_has(companions: Array[Hero], item_index: int) -> bool:
	return companions.any(func(other: Hero) -> bool: return other != null and other.has_item(item_index))


## Ganzzahlig geteilt, gegen 0 gerundet wie in C
func _toward_zero(value: int, divisor: int) -> int:
	@warning_ignore("integer_division")
	return value / divisor


func _points(amount: int) -> String:
	return _globl(TEXT_POINT if amount < 2 else TEXT_POINTS)


func _globl(index: int) -> String:
	return NltTexts.text("GLOBLTXT", index)
