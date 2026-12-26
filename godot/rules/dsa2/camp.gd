class_name CampDSA2
extends CampRules
## Lager nach DSA2 (`docs/regeln/REISE.md` §8, `RAST_UND_ZEIT.md` §1.7 und §3):
## - `arrival_meal`: wer Hunger über 60 bzw. Durst über 70 hat, isst bzw. trinkt aus den
##   Vorräten der Gruppe, außer mit dem magischen Brotbeutel bzw. Wasserschlauch in der Gruppe oder dem
##   Travia-Amulett am Helden (CAMP 109–111).
## - `incident`: 25 % ohne, 15 % mit Wache (in Stadt und Dungeon die Werte der `CampZone`), nie unter dem
##   Travia-Wunder „sicherer Schlaf“.
## - `theft`, `theft_text`: Stadtlager: ein zufälliger Held, ein zufälliger seiner 31 Plätze; liegt dort ein
##   nicht persönlicher Gegenstand, ist einer davon weg (CAMP 33/34, Pluralnamen 121/122).
## - `dungeon_fight_count`: Höchstzahl · 10 / (W11 + 9), mindestens 1, für die erste Gruppe, sonst
##   Höchstzahl · 10 / (W10 + 10), in den Blutzinnen Ebene 2 halbiert.
## - `incident_is_fight`, `camp_battle`: 70 % Kampf, je Landschaft eins von fünf Lagergefechten.
## - `wakes_up`: bei einem Vorfall in einer bewachten Schicht weckt die Wache jeden anderen
##   marschfähigen Helden mit 30 % (W100 ≥ 71); modern (A70 aus) jeden.
## Jede Entscheidung steht mit Chance und Wurf im Lagerprotokoll (`CampLog`).
## - `guard_falls_asleep`: Probe auf KK mit dem Zuschlag je Schichtzahl.
## - `search_supplies`: Wildnisleben und Fährtensuchen mit Jahreszeit und Landschaft.
## - `search_herbs`: zwölf Kräuter (wie DSA1) mit Pflanzenkunde.
## - `exhausted`: Erschöpfung nach CAMP 112.

## Wer Hunger bzw. Durst über diesen Werten hat, isst bzw. trinkt beim Lagerbeginn
const MEAL_HUNGER := 60
const MEAL_THIRST := 70
const MAGIC_BREAD_BAG := 184
const MAGIC_WATERSKIN := 185
const TRAVIA_AMULET := 175
## CAMP.LTX: gegessen und getrunken, nur gegessen, nur getrunken
const TEXT_ATE_AND_DRANK := 109
const TEXT_ATE := 110
const TEXT_DRANK := 111
## Vorfall: ohne bzw. mit Wache (W100 ≤); Kampf in 70 %
const INCIDENT_UNGUARDED := 25
const INCIDENT_GUARDED := 15
const INCIDENT_FIGHT := 70
## Dieb im Stadtlager (CAMP): je eine Meldung für wache und schlafende Wachen
## (Bestohlener, Beute)
const TEXT_THEFT_SEEN := 33
const TEXT_THEFT := 34
const TEXT_THEFT_SEEN_PLURAL := 121
const TEXT_THEFT_PLURAL := 122
## Gegenstände, deren Name ohne Artikel steht (Lakritze, Bonbons, Kräuter …)
const NO_ARTICLE_ITEMS: Array[int] = [89, 90, 55, 56, 57, 58, 59, 141, 142, 143, 144, 41, 166, 168, 180, 189, 82, 84, 83,
	238, 239, 39, 74, 275, 314, 315, 322, 247]
## Wecken: Ein Held schläft weiter bei W100 < 71
const WAKE_BELOW := 71
## Lagergefechte je Landschaft (W5): Steppe; Wald, Flussaue, Sumpf; Gebirge, Bergtal
const FIGHTS_STEPPE: Array[int] = [7, 13, 20, 28, 16]
const FIGHTS_FOREST: Array[int] = [5, 6, 18, 25, 14]
const FIGHTS_MOUNTAINS: Array[int] = [37, 39, 33, 22, 35]
## Höchstzahl n der Gegner je Lagergefecht und der Anteil, um den W(n) sie senkt (Gegnerzahl
## = n − W(n) · 6/7 in der Steppe, 4/5 in Wald, Flussaue und Sumpf, 5/6 im Gebirge)
const FIGHT_ENEMIES := {7: 6, 13: 17, 20: 6, 28: 8, 16: 6, 5: 4, 6: 8, 18: 10, 25: 8, 14: 6, 37: 8, 39: 5,
	33: 5, 22: 6, 35: 5}
const ENEMY_SHARE_STEPPE := Vector2i(6, 7)
const ENEMY_SHARE_FOREST := Vector2i(4, 5)
const ENEMY_SHARE_MOUNTAINS := Vector2i(5, 6)
## Flucht aus dem Lagergefecht: 70 Durchgänge; bis 50 ein Proviantpaket, bis 60 eines der
## Kräuter 60–64, bis 70 eines der Kräuter 122–131; fehlt es, springt der Zähler um (Zähler + 13) / 10
## weiter. Dazu ein Hundertstel des Gelds.
const FLIGHT_STEPS := 70
const FLIGHT_FOOD_STEPS := 50
const FLIGHT_HERB_STEPS := 60
const FLIGHT_FOOD := 45
const FLIGHT_HERBS_A := Vector2i(60, 64)
const FLIGHT_HERBS_B := Vector2i(122, 131)
## Kräutersuche: höchstens die Stunden bis 8 Uhr weniger 5, zwischen 1 und 6
const HERB_MORNING := 8
const HERB_HOURS_SPARE := 5
const HERB_HOURS := Vector2i(1, 6)
## Wache: Zuschlag auf die KK-Probe je Schichtzahl und Schicht
const GUARD_HANDICAPS := {1: [-8], 2: [-8, 0], 3: [-7, 0, 8]}
## Schlafen bis 8 Uhr
const WAKE_HOUR := 8
## Vorräte: Grunderschwernis, Jahreszeit (Winter … Herbst) und Landschaft (Steppe … Fähre)
const SUPPLIES_BASE := 5
const WATER_SEASON: Array[int] = [-9, 3, 10, 3]
const WATER_LANDSCAPE: Array[int] = [-2, -2, -15, 5, 0, -3, -2, 0]
const HUNT_SEASON: Array[int] = [10, 5, 10, 5]
const HUNT_LANDSCAPE: Array[int] = [-2, 0, -7, 5, 6, 2, 5, 2]
const HERB_SEASON: Array[int] = [20, 5, 12, 10]
const HERB_LANDSCAPE: Array[int] = [5, 2, 0, 10, 8, 5, 37, 100]
## Talente (Nummern im Original): Fährtensuchen, Pflanzenkunde, Wildnisleben
const SKILL_TRACKING := 26
const SKILL_HERBS := 29
const SKILL_WILDERNESS := 31
const SKILL_SELF_CONTROL := 15
## Regen: Wasser immer, der Sucher bekommt mit 8 % Dumpfschädel
const RAIN_LEVELS: Array[int] = [3, 4]
const RAIN_NUMBSKULL := 8
## Jagd: W4 Proviantpakete
const PROVISIONS := 45
const PROVISIONS_DIE := 4
## Kräuter: Gegenstand, Chance in %, Höchstmenge, Erschwernis
const HERBS: Array[Array] = [[126, 5, 1, 15], [123, 12, 3, 8], [124, 10, 2, 9], [63, 15, 3, 8], [130, 15, 1, 10],
	[157, 1, 1, 18], [122, 12, 2, 8], [64, 45, 5, 4], [131, 3, 1, 15], [60, 40, 4, 8], [61, 30, 2, 4], [62, 20, 2, 4]]
## CAMP.LTX: Wasser gefunden/nicht, „ und kann “, „ und kann auch “, „, kann aber “, Jagd ja/nein;
## Kräuter gefunden („%s findet “) bzw. nicht
const TEXT_WATER := 16
const TEXT_NO_WATER := 17
const TEXT_AND := 41
const TEXT_AND_ALSO := 42
const TEXT_BUT := 43
const TEXT_GAME := 18
const TEXT_NO_GAME := 19
const TEXT_HERBS_FOUND := 24
const TEXT_NO_HERBS := 25


func arrival_meal(heroes: Array[Hero], messages: Array[String]) -> void:
	var ate := false
	var drank := false
	for hero in heroes:
		if hero == null or not hero.is_available() or hero.has_effect_of(TRAVIA_AMULET):
			continue
		if hero.hunger > MEAL_HUNGER and not _group_has(heroes, MAGIC_BREAD_BAG) \
				and _consume_from(heroes, hero, Food.Satiation.HUNGER):
			ate = true
		if hero.thirst > MEAL_THIRST and not _group_has(heroes, MAGIC_WATERSKIN) \
				and _consume_from(heroes, hero, Food.Satiation.THIRST):
			drank = true
	if ate or drank:
		messages.append(NltTexts.text("CAMP", TEXT_ATE_AND_DRANK if ate and drank else (TEXT_ATE if ate else TEXT_DRANK)))


## G16.1 (Schalter A50, modern): so viele Prozent der Vorfälle im Stadtlager sind ein Überfall statt des Diebs
const TOWN_RAID_SHARE := 34


## Kampf eines Überfalls (G16.1) aus der Angabe `camp_battle` des Ereignisses: die Aufstellung nach der Durchschnittsstufe
## der Helden (`tiers`, je `from_level`), die Anzahl je Gruppe gewürfelt (min–max) und bei weniger als sechs Helden
## anteilig verringert (mindestens ein Gegner insgesamt); Beute je Gegenstand mit seiner Chance, Geld gewürfelt.
## Liefert {"groups": [{monster, count}], "loot": [Gegenstand], "money": Heller, "level": Durchschnitt}.
func town_raid_fight(spec: Dictionary, heroes: Array) -> Dictionary:
	var levels := heroes.filter(func(hero: Hero) -> bool: return hero != null and not hero.dead).map(
		func(hero: Hero) -> int: return hero.level)
	var level := roundi(levels.reduce(func(sum: int, value: int) -> int: return sum + value, 0) / float(maxi(levels.size(), 1)))
	var tier: Dictionary = {}
	for candidate: Dictionary in spec.get("tiers", []):
		if level >= int(candidate.get("from_level", 1)):
			tier = candidate
	var share := clampf(levels.size() / 6.0, 0.0, 1.0)
	var groups: Array = []
	var total := 0
	for group: Dictionary in tier.get("groups", spec.get("groups", [])):
		var count := roundi(dice.about(I18n.t("Überfall: Anzahl der Gegner")).between(int(group.get("min", 1)), int(group.get("max", group.get("min", 1)))) * share)
		if count > 0:
			groups.append({"monster": int(group.monster), "count": count})
			total += count
	if total == 0 and not tier.get("groups", []).is_empty():
		groups.append({"monster": int(tier.groups[0].monster), "count": 1})
	var loot: Array[int] = []
	for entry: Dictionary in spec.get("loot", []):
		if dice.about(I18n.t("Überfall: Beute %s") % Database.item(int(entry.item)).item_name, int(entry.get("chance", 100))).roll(100) <= int(entry.get("chance", 100)):
			loot.append(int(entry.item))
	var money_range: Array = spec.get("money", [0, 0])
	var money := dice.about(I18n.t("Überfall: Geld der Gegner")).between(int(money_range[0]), int(money_range[1])) if int(money_range[1]) > 0 else 0
	return {"groups": groups, "loot": loot, "money": money, "level": level}


## A121 modern (Nutzerwunsch 22.12.2026): Kommt der Nachtalp? Danach lässt er sich zwei Wochen nicht blicken
const NIGHTMARE_CHANCE := 12
const NIGHTMARE_TIMER := &"camp_nightmare"
const NIGHTMARE_REST_DAYS := 14


func nightmare() -> bool:
	if Settings.rules.no_new_monsters or World.timers.is_running(NIGHTMARE_TIMER):
		return false
	var result := dice.about(I18n.t("Lager: Nachtalp"), NIGHTMARE_CHANCE).roll(100) <= NIGHTMARE_CHANCE
	CampLog.decision("Nachtalp (W100 ≤ %d, A121): %s" % [NIGHTMARE_CHANCE, "ja" if result else "nein"], NIGHTMARE_CHANCE / 100.0)
	return result


## Wird der Vorfall im Stadtlager ein Überfall (G16.1, A50 modern) statt des Diebs?
func town_raid() -> bool:
	if Settings.rules.town_camp_thief_only:
		return false
	var result := dice.about(I18n.t("Lager: Überfall statt Dieb"), TOWN_RAID_SHARE).roll(100) <= TOWN_RAID_SHARE
	CampLog.decision("Überfall statt Dieb (W100 ≤ %d, A50): %s" % [TOWN_RAID_SHARE, "ja" if result else "nein"],
		TOWN_RAID_SHARE / 100.0)
	return result


func incident(guarded: bool, zone: CampZone = null) -> bool:
	if World.timers.is_running(TempleDSA2.NIGHT_PROTECTION):
		CampLog.decision("Vorfall: keiner (Travia-Wunder „sicherer Schlaf“ läuft)", 0.0)
		return false
	var limit := INCIDENT_GUARDED if guarded else INCIDENT_UNGUARDED
	if zone != null:
		limit = zone.guarded_chance if guarded else zone.chance
	# A97 (S-03): besonders schöne Musik am Lagerfeuer senkt die Chance um ein Viertel
	if SkillUse.camp_music_calms():
		@warning_ignore("integer_division")
		limit = limit * 3 / 4
	var result := dice.about(I18n.t("Lager: Es geschieht etwas in der Nacht"), limit).roll(100) <= limit
	CampLog.decision("Vorfall (W100 ≤ %d, %s Wache): %s" % [limit, "mit" if guarded else "ohne", "ja" if result else "nein"],
		limit / 100.0)
	return result


func incident_shift(hours: int) -> int:
	var shift := 0 if hours < 3 else dice.about(I18n.t("Lager: Wache, in der es geschieht")).between(1, 3) - 1
	CampLog.decision("Schicht des Vorfalls: %d" % (shift + 1), 1.0 if hours < 3 else 1.0 / 3.0)
	return shift


func incident_is_fight() -> bool:
	var result := dice.about(I18n.t("Lager: Kampf statt eines anderen Ereignisses"), INCIDENT_FIGHT).roll(100) <= INCIDENT_FIGHT
	CampLog.decision("Kampf statt Nachtereignis (W100 ≤ %d): %s" % [INCIDENT_FIGHT, "ja" if result else "nein"],
		INCIDENT_FIGHT / 100.0)
	return result


func wakes_up(hero: Hero) -> bool:
	# A70 modern (G21.1, Forum B-68): eine Wache, die nicht eingeschlafen ist, weckt jeden marschfähigen Helden
	if not Settings.rules.camp_guard_wakes_few:
		CampLog.decision("%s wird geweckt (Wache weckt alle, marschfähig): %s" % [hero.character_name,
			"ja" if hero.can_act() else "nein"], 1.0 if hero.can_act() else 0.0)
		return hero.can_act()
	var roll := dice.about(I18n.t("%s: wird geweckt") % hero.character_name, -1, WAKE_BELOW).roll(100)
	var result := roll >= WAKE_BELOW and hero.can_act()
	CampLog.decision("%s wird geweckt (W100 ≥ %d, marschfähig): %s" % [hero.character_name, WAKE_BELOW,
		"ja" if result else "nein"], (101 - WAKE_BELOW) / 100.0 if hero.can_act() else 0.0)
	return result


func camp_battle(landscape: int) -> int:
	var table: Array[int]
	match landscape:
		TravelRoute.Landscape.STEPPE:
			table = FIGHTS_STEPPE
		TravelRoute.Landscape.FOREST, TravelRoute.Landscape.RIVER_MEADOW, TravelRoute.Landscape.SWAMP:
			table = FIGHTS_FOREST
		TravelRoute.Landscape.MOUNTAINS, TravelRoute.Landscape.MOUNTAIN_VALLEY:
			table = FIGHTS_MOUNTAINS
		_:
			return -1
	var fight := table[dice.about(I18n.t("Lager: welcher Kampf")).between(1, 5) - 1]
	CampLog.decision("Lagergefecht (W5, Landschaft %d): Kampf %d" % [landscape, fight], 0.2)
	return fight


func camp_battle_enemies(fight: int) -> int:
	var most: int = FIGHT_ENEMIES.get(fight, 0)
	if most <= 0:
		return 0
	var share := ENEMY_SHARE_STEPPE
	if fight in FIGHTS_FOREST:
		share = ENEMY_SHARE_FOREST
	elif fight in FIGHTS_MOUNTAINS:
		share = ENEMY_SHARE_MOUNTAINS
	@warning_ignore("integer_division")
	var count := most - dice.about(I18n.t("Lager: um so viel weniger Gegner")).between(1, most) * share.x / share.y
	CampLog.decision("Gegnerzahl n − W(n) · %d/%d mit n = %d: %d" % [share.x, share.y, most, count])
	return count


func flight_losses(party: Party) -> void:
	var step := 0
	while step < FLIGHT_STEPS:
		var item_index := FLIGHT_FOOD
		if step >= FLIGHT_HERB_STEPS:
			item_index = dice.about(I18n.t("Flucht: verlorenes Kraut")).between(FLIGHT_HERBS_B.x, FLIGHT_HERBS_B.y)
		elif step >= FLIGHT_FOOD_STEPS:
			item_index = dice.about(I18n.t("Flucht: verlorenes Kraut")).between(FLIGHT_HERBS_A.x, FLIGHT_HERBS_A.y)
		var taken := false
		for hero in party.members:
			var slot := hero.slot_of(item_index) if hero != null else ""
			if not slot.is_empty():
				hero.remove_one(slot)
				taken = true
				break
		if not taken:
			@warning_ignore("integer_division")
			step += (step + 13) / 10
		step += 1
	@warning_ignore("integer_division")
	party.money_heller -= party.money_heller / 100


func herb_max_hours(hour: int) -> int:
	var until_morning := HERB_MORNING - hour if hour < HERB_MORNING else 24 + HERB_MORNING - hour
	return clampi(until_morning - HERB_HOURS_SPARE, HERB_HOURS.x, HERB_HOURS.y)


## A97 (S-04, Nutzerentscheidung 22.12.2026): Erschwernis der Wache nach einem Marschtag bzw. im Eilmarsch
const MARCH_HANDICAPS := {March.NONE: 0, March.DAY: 2, March.FORCED: 4}


func guard_falls_asleep(hero: Hero, shift: int, shifts: int, march := March.NONE) -> bool:
	var handicaps: Array = GUARD_HANDICAPS.get(clampi(shifts, 1, 3))
	var handicap: int = handicaps[clampi(shift, 0, handicaps.size() - 1)]
	# A97 (SB-5, Nutzerentscheidung 18.12.2026): modern hält Selbstbeherrschung die Wache wach (statt KK), gleicher Zuschlag
	if not Settings.rules.no_extra_probes:
		var awake := _skill(hero, SKILL_SELF_CONTROL, handicap + int(MARCH_HANDICAPS[march]))
		CampLog.decision("Wache %s, %d. Schicht von %d: %s" % [hero.character_name, shift + 1, shifts,
			"bleibt wach" if awake else "eingeschlafen"])
		return not awake
	var chance := checks.attribute_chance(hero, "KK", handicap)
	var asleep := not checks.succeeded(checks.attribute(hero, "KK", handicap))
	CampLog.decision("Wache %s, %d. Schicht von %d: KK-Probe %+d (KK %d) – %s" % [hero.character_name, shift + 1, shifts,
		handicap, hero.attribute("KK"), "eingeschlafen" if asleep else "bleibt wach"], chance)
	return asleep


## Praiodan, der Vampir (Gast 3): In einer ruhigen Nacht holt er sich Punkt für Punkt LE vom Helden mit den meisten, bis er
## selbst voll ist oder der Held höchstens `VAMPIRE_LEAVES` hat. Niemand bemerkt es.
const VAMPIRE_LEAVES := 6
const VAMPIRE_NPC := 3


func vampire_feeds(guest: Hero, heroes: Array[Hero]) -> void:
	if guest == null or guest.npc_id != VAMPIRE_NPC or guest.dead:
		return
	var drained := 0
	while guest.life < guest.max_life:
		var victim: Hero = null
		for hero in heroes:
			if hero != null and hero != guest and not hero.dead and (victim == null or hero.life > victim.life):
				victim = hero
		if victim == null or victim.life <= VAMPIRE_LEAVES:
			break
		victim.change_life(-1)   # ohne Geräusch und Meldung, er weckt niemanden
		guest.change_life(1)
		drained += 1
	if drained > 0:
		CampLog.line("%s saugt %d LE" % [guest.character_name, drained])  # NO_TRANSLATE (Lagerprotokoll)


func sleep_hours(hour: int) -> int:
	return WAKE_HOUR - hour if hour < WAKE_HOUR else 32 - hour


func search_supplies(hero: Hero, heroes: Array[Hero], season: int, landscape: int, weather_level: int) -> String:
	hero.camp_supplies_searched = true
	last_handover = {}
	var name := hero.character_name
	var rain := weather_level in RAIN_LEVELS
	# Die Probe wird immer gewürfelt, Wunder und Regen danach
	var water_found := _skill(hero, SKILL_WILDERNESS,
		SUPPLIES_BASE + WATER_SEASON[season] + WATER_LANDSCAPE[clampi(landscape, 0, 7)])
	var water: bool = water_found or World.timers.is_running(TempleDSA2.WATER_FINDING) or rain
	# A97 (Z-21): im Sumpf macht Abvenenum das brackige Wasser trinkbar
	var purified := ""
	if not water and not Settings.rules.no_extra_probes and landscape == TravelRoute.Landscape.SWAMP:
		purified = _purify_swamp_water(heroes)
		water = not purified.is_empty()
	if water:
		travel.refill_waterskins(heroes)
		for member in heroes:
			if member != null and member.is_available():
				member.thirst = 0
		if rain:
			conditions.disease_test(hero, Hero.Disease.NUMBSKULL, RAIN_NUMBSKULL)
	var game_found := _skill(hero, SKILL_TRACKING,
		SUPPLIES_BASE + HUNT_SEASON[season] + HUNT_LANDSCAPE[clampi(landscape, 0, 7)])
	var game: bool = game_found or World.timers.is_running(TempleDSA2.HUNTING_LUCK)
	if game:
		for member in heroes:
			if member != null and member.is_available():
				member.hunger = 0
		# Den Proviant bekommt der Jäger, was er nicht trägt, die Gefährten der Reihe nach (PT39)
		var count := dice.about(I18n.t("Jagd: Proviantpakete")).roll(PROVISIONS_DIE)
		var handed: Dictionary = items.give_finder(hero, heroes, Database.item(PROVISIONS), count)
		last_handover = {"passed": handed.passed, "left": {}}
		if handed.given < count:
			last_handover.left[PROVISIONS] = count - int(handed.given)
	var text := NltTexts.format(_camp(TEXT_WATER if water else TEXT_NO_WATER), [name])
	if water == game:
		text += _camp(TEXT_AND if water else TEXT_AND_ALSO)
	else:
		text += _camp(TEXT_BUT)
	text += _camp(TEXT_GAME if game else TEXT_NO_GAME)
	return text if purified.is_empty() else text + " " + purified


## A97 (Z-21): Abvenenum im Sumpf – der erste, der ihn kann (handlungsfähig, genug AE, ZfW ab −5), versucht es einmal;
## gelungen 5 AE und trinkbares Wasser (Text), misslungen die Hälfte und nichts (leer)
func _purify_swamp_water(heroes: Array[Hero]) -> String:
	var spell := Database.spell_by_number(ABVENENUM)
	if spell == null:
		return ""
	for member in heroes:
		if member == null or not member.is_spellcaster() or not member.can_act() or member.astral_energy < spell.cost() \
				or member.spell_value(spell.spell_name) < MagicDSA2.MIN_SPELL_VALUE:
			continue
		var ok := checks.spell(member, spell) > 0
		@warning_ignore("integer_division")
		member.change_astral(-(spell.cost() if ok else spell.cost() / 2))
		CampLog.decision("Abvenenum im Sumpf: %s – %s" % [member.character_name, "gelungen" if ok else "misslungen"], -1.0)
		if not ok:
			return ""
		return TranslationServer.translate(I18n.t(TEXT_SWAMP_WATER)) % member.character_name
	return ""


const ABVENENUM := 76
const TEXT_SWAMP_WATER := "Das Wasser des Sumpfs ist brackig und faulig, doch %s zieht mit einem Abvenenum alles Schädliche heraus – nun ist es trinkbar."


func search_herbs(hero: Hero, hours: int, season: int, landscape: int) -> Dictionary:
	hero.camp_herbs_searched = true
	var found := {}
	for herb in HERBS:
		var name := Database.item(int(herb[0])).item_name
		if dice.about(I18n.t("Kräutersuche: %s wächst hier") % name, int(herb[1])).roll(100) > int(herb[1]):
			CampLog.decision("Kraut %s (W100 ≤ %d): nicht da" % [name, herb[1]], int(herb[1]) / 100.0)
			continue
		var handicap := int(herb[3]) - hours + HERB_SEASON[season] + HERB_LANDSCAPE[clampi(landscape, 0, 7)]
		if _skill(hero, SKILL_HERBS, handicap):
			found[int(herb[0])] = dice.about(I18n.t("Kräutersuche: Menge %s") % name).roll(int(herb[2]))
			CampLog.decision("  gefunden: %d (W%d)" % [found[int(herb[0])], herb[2]])
	return found


## Text der Kräutersuche: „X findet 2 Belmart Blatt, 1 …“ bzw. „X entdeckt leider keine Kräuter.“
func herbs_text(hero: Hero, found: Dictionary) -> String:
	if found.is_empty():
		return NltTexts.format(_camp(TEXT_NO_HERBS), [hero.character_name])
	var parts := PackedStringArray()
	for item_index: int in found:
		var item := Database.item(item_index)
		parts.append("%d %s" % [found[item_index], item.item_name_plural if found[item_index] > 1
			and not item.item_name_plural.is_empty() else item.item_name])
	return NltTexts.format(_camp(TEXT_HERBS_FOUND), [hero.character_name]) + ", ".join(parts) + "."


func exhausted(heroes: Array[Hero]) -> bool:
	var size := 0
	var burden := 0
	var out := 0
	var life := 0
	var max_life := 0
	for hero in heroes:
		if hero == null:
			continue
		size += 1
		if hero.petrified:
			burden += 2
			out += 1
		elif hero.dead or hero.unconscious:
			burden += 1
			out += 1
		life += hero.life
		max_life += hero.max_life
	return size - out < burden or (burden * 3 > size and life * 4 < max_life)


func _skill(hero: Hero, engine_index: int, handicap: int) -> bool:
	var talent := Database.talent_by_index(engine_index)
	if talent == null:
		return false
	var chance := checks.skill_chance(hero, talent.talent_name, handicap) if CampLog.is_active() else -1.0
	var result := checks.succeeded(checks.skill(hero, talent.talent_name, handicap))
	CampLog.decision("%s: %s-Probe %+d (TaW %d) – %s" % [hero.character_name, talent.talent_name, handicap,
		hero.skill(talent.talent_name), "gelungen" if result else "misslungen"], chance)
	return result


## Erstes passendes Essen bzw. Getränk aus dem Gepäck der Gruppe für `hero`
func _consume_from(heroes: Array[Hero], hero: Hero, kind: Food.Satiation) -> bool:
	for owner in heroes:
		if owner == null:
			continue
		for slot: String in owner.backpack.keys():
			var food := owner.item_at(slot) as Food
			if food != null and food.satiates == kind and food.fill != Food.Fill.EMPTY:
				items.consume(hero, slot, owner)
				return true
	return false


func _group_has(heroes: Array[Hero], item_index: int) -> bool:
	return heroes.any(func(hero: Hero) -> bool: return hero != null and hero.has_item(item_index))


## Der Dieb: W(Gruppe) wählt den Helden (auch den Gast), W31 den Platz; persönliche Gegenstände
## nimmt er nicht. Er nimmt einen davon (bei Stapeln einen).
func theft(heroes: Array[Hero]) -> Dictionary:
	if heroes.is_empty():
		return {}
	var hero := heroes[dice.about(I18n.t("Dieb: welcher Held")).roll(heroes.size()) - 1]
	var slots: Array[String] = []
	slots.assign(Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS)
	var slot := slots[dice.about(I18n.t("Dieb: welcher Platz")).roll(slots.size()) - 1]
	var item := hero.item_at(slot)
	CampLog.decision("Dieb: %s, Platz %s: %s" % [hero.character_name, slot, item.item_name if item != null else "leer"])
	if item == null or item.personal:
		return {}
	hero.remove_one(slot)
	return {"hero": hero, "slot": slot, "item": item}


func theft_text(stolen: Dictionary) -> String:
	var hero: Hero = stolen.hero
	var item: Item = stolen.item
	var plural := item.is_plural_name()
	# Ohne Artikel: Pluralnamen und Stoffnamen, sonst „ein Schwert“
	var name := item.item_name if plural or item.item_index in NO_ARTICLE_ITEMS else item.with_article(Item.Case.NOMINATIVE)
	var awake := hero.can_act()
	var text := TEXT_THEFT_SEEN_PLURAL if plural and awake else TEXT_THEFT_SEEN if awake \
		else TEXT_THEFT_PLURAL if plural else TEXT_THEFT
	return NltTexts.format(_camp(text), [hero.character_name, name])


func dungeon_fight_count(group: CampEnemyGroup, first: bool) -> int:
	if first:
		@warning_ignore("integer_division")
		var count := group.max_count * 10 / (dice.about(I18n.t("Lagerkampf: Anzahl der Gegner")).roll(11) + 9)
		if count <= 1:
			return 1
		# A112: im Original bestimmt ein zweiter W11 die Anzahl; modern gilt der erste Wurf (Bugfix-Fassung 191)
		if not Settings.rules.camp_dungeon_count_two_rolls:
			return count
		@warning_ignore("integer_division")
		return group.max_count * 10 / (dice.about(I18n.t("Lagerkampf: Anzahl der Gegner")).roll(11) + 9)
	@warning_ignore("integer_division")
	var result := group.max_count * 10 / (dice.about(I18n.t("Lagerkampf: Anzahl der Gegner")).roll(10) + 10)
	if group.halved:
		@warning_ignore("integer_division")
		result = result / 2
	return result


func _camp(index: int) -> String:
	return NltTexts.text("CAMP", index)
