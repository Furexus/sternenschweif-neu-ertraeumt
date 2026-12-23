class_name TravelDSA2
extends TravelRules
## Überlandreise nach DSA2 (`docs/regeln/REISE.md` §2, §4–§6):
## - `speed`: mit Wegfaktor, Wetterfaktor, Gruppenfaktor
##   (Fortschritt je Takt = Weg × Wetter × Gruppe / 4), Eilmarsch × 13/10.
## - `boat_speed`: (Bootsfahrt, Vermutung laut REISE.md §4).
## - `speed_stage`: Pferdeanzeige.
## - Eilmarsch: Sperre und Warnung (FEATURE 40–47), Schaden (FEATURE 67–70).
## - `footwear`: Schuhverschleiß und Barfußschaden (FEATURE 38, 66).
## - `noon_weather`: Dumpfschädel, Frost und Hitze beim Mittagshalt (KRANKHEITEN.md).
## - `water_pause_at`: Liste der Abschnitte; `pursuer_fight`: Verfolger (REISE.md §5).
## Das Tempo ist aus dem Code abgeleitet und nie im laufenden Spiel gemessen (`OFFENE_PUNKTE.md` R10).

## Wegfaktor je Straßentyp 0–8 (Fluss 6, mit dem Boot 15)
const STREET_FACTORS: Array[int] = [14, 13, 12, 11, 10, 9, 8, 7, 6]
const BOAT_STREET_FACTOR := 15
## Wetterfaktor je Wetterstufe 0–4
const WEATHER_FACTORS: Array[int] = [10, 12, 11, 9, 7]
## Gruppenfaktor: Grundwert, geschwächt, gut beisammen
const PARTY_FACTOR := 12
const PARTY_FACTOR_WEAK := 9
const PARTY_FACTOR_STRONG := 13
## Eilmarsch: Tempo × 13 / 10 (16 Bit); geschwächt ist, wer höchstens die Hälfte seiner LE und
## weniger als 15 LE hat oder höchstens ein Drittel seiner LE; Schaden 1 bei 1/30, 2 bei 1/2, 1 bei
## 29/30 des Abschnitts
const FORCED_MARCH_NUMERATOR := 13
const FORCED_MARCH_DENOMINATOR := 10
const WEAK_LIFE_BELOW := 15
const FORCED_MARCH_DAMAGE_HALF := 2
const FORCED_MARCH_DAMAGE := 1
## Schuhwerk auf dem Fußplatz (Schuhe, Stiefel, Lederstiefel); wer barfuß marschiert, senkt den
## Gruppenfaktor um 1 (Schaden und Verschleiß kommen mit G10.6)
const FOOTWEAR: Array[int] = [50, 51, 312]
const FOOT_SLOT := "13_FootSlot"
## Bootsfahrt: Tempo je Takt ab Kreuzung 28 und ab 30 Richtung 31 schnell, sonst langsam
const BOAT_FAST := 600
const BOAT_SLOW := 350
## Tempostufen der Pferdeanzeige: Obergrenzen der Stufen 0–3, darüber Stufe 4
const SPEED_STAGE_LIMITS: Array[int] = [50, 200, 330, 450]
## Schuhverschleiß je Prüfung: 1 zu 80 (Schuhe), 1 zu 120 (Stiefel, Lederstiefel); ab 10 sind sie hin
const SHOES := 50
const SHOE_WEAR_DIE := 80
const BOOT_WEAR_DIE := 120
const SHOE_WEAR_LIMIT := 10
## Mittagshalt: Kopf, Umhang (Engine-Platz 9), Wintermantel
const HEAD_SLOT := "00_HeadSlot"
const CLOAK_SLOT := "08_ShoulderSlot"
const WINTER_COAT := 96
## Dumpfschädel in Prozent je Wetterstufe 4 bzw. 3: [nichts an, eins von beiden, beides]
const NUMBSKULL_STORM: Array[int] = [6, 3, 1]
const NUMBSKULL_RAIN: Array[int] = [3, 1, 0]
## Frost: weder Wintermantel noch Schuhe 3 %, eins von beiden 1 %; auf der zweiten Landschaft nur ohne beides 1 %
const FROST_NONE := 3
const FROST_ONE := 1
const SEASON_COLD := 0
const SEASON_WARM := 2
## Wasserpause an diesen Abschnitten (alle Flussaue)
const WATER_SECTIONS: Array[int] = [14, 15, 16, 17, 19, 20, 21, 22, 24, 56, 57, 58, 59, 60, 61, 62, 63, 65, 66,
	94, 95, 96, 153, 154, 174, 175, 176, 177, 178, 179, 186, 218, 219, 220, 221, 222, 243, 244, 245, 246, 248, 254]
const WATERSKIN := 30
## Verfolgerkämpfe nach Quadrant 1–8: N/NO 1, S/SW 2, O/SO 3, W/NW 4, mit W10 > 5 + 4
const PURSUER_QUADRANTS: Array[int] = [1, 1, 3, 3, 2, 2, 4, 4]
const PURSUER_FIGHTS := {1: 97, 2: 96, 3: 92, 4: 90, 5: 91, 6: 98, 7: 93, 8: 95}
## FEATURE.LTX: Schuhe hin, barfuß, Hitze im Wintermantel („ Gesicht“, „ Gesichtern“, „ deutlich zeigt.“)
const TEXT_SHOES_GONE := 38
const TEXT_BAREFOOT := 66
const TEXT_HEAT := 50
const TEXT_HEAT_FACE := 71
const TEXT_HEAT_FACES := 72
const TEXT_HEAT_END := 73
## FEATURE.LTX: „Der Eilmarsch zehrt an “, „, “, „ und “, „ Kräften.“
const TEXT_TOLL := 67
const TEXT_TOLL_COMMA := 68
const TEXT_TOLL_AND := 69
const TEXT_TOLL_END := 70


func speed(route: TravelRoute, weather_level: int, heroes: Array[Hero], forced_march: bool) -> int:
	var street := STREET_FACTORS[clampi(route.street, 0, STREET_FACTORS.size() - 1)]
	if route.street == TravelRoute.Street.RIVER and route.landscape == TravelRoute.Landscape.WATER_BOAT:
		street = BOAT_STREET_FACTOR
	@warning_ignore("integer_division")
	var result := street * WEATHER_FACTORS[clampi(weather_level, 0, WEATHER_FACTORS.size() - 1)] \
		* party_factor(heroes) / 4
	if forced_march:
		@warning_ignore("integer_division")
		result = (result * FORCED_MARCH_NUMERATOR & 0xFFFF) / FORCED_MARCH_DENOMINATOR
	return result


## Gruppenfaktor: Beeinträchtigte zählen (tot oder bewusstlos 1, versteinert 2), dazu die
## LE-Summen der Gruppe; −1, wenn ein marschfähiger Held barfuß läuft
func party_factor(heroes: Array[Hero]) -> int:
	var members := 0
	var impaired := 0
	var life := 0
	var max_life := 0
	var barefoot := false
	for hero in heroes:
		if hero == null:
			continue
		members += 1
		if hero.petrified:
			impaired += 2
		elif hero.dead or hero.unconscious:
			impaired += 1
		life += hero.life
		max_life += hero.max_life
		if hero.can_act() and not _has_footwear(hero):
			barefoot = true
	var factor := PARTY_FACTOR
	if members < 3 * impaired or (members < 4 * impaired and 3 * life < max_life) or 8 * life < max_life:
		factor = PARTY_FACTOR_WEAK
	elif (impaired == 0 and 2 * life > max_life) or (impaired == 1 and 4 * life > 3 * max_life):
		factor = PARTY_FACTOR_STRONG
	return factor - (1 if barefoot else 0)


func boat_speed(start: int, target: int) -> int:
	if start == 28 or (start == 30 and target == 31):
		return BOAT_FAST
	return BOAT_SLOW


func speed_stage(progress_per_tick: int) -> int:
	for stage in SPEED_STAGE_LIMITS.size():
		if progress_per_tick <= SPEED_STAGE_LIMITS[stage]:
			return stage
	return SPEED_STAGE_LIMITS.size()


## Wer nicht selbst laufen kann (tot, bewusstlos, versteinert)
## Eilmarsch: Tote und Bewusstlose zählen 1, Versteinerte 2; unmöglich erst, wenn 3 × diese Summe die Mitgliederzahl
## erreicht – sonst kommen die Betroffenen mit. Liefert dann alle, die nicht laufen können, sonst nichts.
func forced_march_blockers(heroes: Array[Hero]) -> Array[Hero]:
	var result: Array[Hero] = []
	var weight := 0
	var members := 0
	for hero in heroes:
		if hero == null:
			continue
		members += 1
		if hero.dead or hero.unconscious:
			weight += 1
			result.append(hero)
		elif hero.petrified:
			weight += 2
			result.append(hero)
	if 3 * weight < members:
		result.clear()
	return result


func forced_march_weak(heroes: Array[Hero]) -> Array[Hero]:
	var result: Array[Hero] = []
	for hero in heroes:
		if hero != null and hero.is_available() and ((2 * hero.life <= hero.max_life and hero.life < WEAK_LIFE_BELOW)
				or 3 * hero.life <= hero.max_life):
			result.append(hero)
	return result


func forced_march_toll(heroes: Array[Hero], fraction: float, messages: Array[String]) -> void:
	var weak := forced_march_weak(heroes)
	if weak.is_empty():
		return
	messages.append(NltTexts.text("FEATURE", TEXT_TOLL) + _joined(weak.map(func(hero: Hero) -> String:
		return hero.genitive_name())) + NltTexts.text("FEATURE", TEXT_TOLL_END))
	var amount := FORCED_MARCH_DAMAGE_HALF if is_equal_approx(fraction, 0.5) else FORCED_MARCH_DAMAGE
	for hero in weak:
		conditions.damage(hero, amount, messages)


func footwear(heroes: Array[Hero], barefoot_damage: bool, messages: Array[String]) -> void:
	var barefoot: Array[Hero] = []
	for hero in heroes:
		if hero == null or not hero.is_available():
			continue
		if not _has_footwear(hero):
			if barefoot_damage and hero.can_act():
				barefoot.append(hero)
			continue
		var shoes := hero.item_at(FOOT_SLOT) as Armour
		if shoes == null or not shoes.item_index in FOOTWEAR:
			continue   # nur Über Eis (D4): nichts nutzt sich ab
		if shoes.shoe_wear >= SHOE_WEAR_LIMIT:
			messages.append(NltTexts.format(NltTexts.text("FEATURE", TEXT_SHOES_GONE), [hero.genitive_name()]))
			hero.set_slot(FOOT_SLOT, null)
		elif dice.about(I18n.t("%s: Schuhe nutzen sich ab") % hero.character_name, 1).between(1, SHOE_WEAR_DIE if shoes.item_index == SHOES else BOOT_WEAR_DIE) == 1:
			(items.own(hero, FOOT_SLOT) as Armour).shoe_wear += 1
	if barefoot.is_empty():
		return
	var names: Array = barefoot.map(func(hero: Hero) -> String: return hero.character_name)
	messages.append(NltTexts.text("FEATURE", TEXT_BAREFOOT).replace("@", " ") + _joined(names) + ".")
	for hero in barefoot:
		conditions.damage(hero, 1, messages)


func noon_weather(heroes: Array[Hero], weather_level: int, season: int, landscape: int,
		messages: Array[String]) -> void:
	var hot: Array[Hero] = []
	for hero in heroes:
		if hero == null or not hero.is_available():
			continue
		var covered := int(hero.item_at(HEAD_SLOT) != null) + int(hero.item_at(CLOAK_SLOT) != null)
		var numbskull := 0
		if weather_level == 4:
			numbskull = NUMBSKULL_STORM[covered]
		elif weather_level == 3:
			numbskull = NUMBSKULL_RAIN[covered]
		if numbskull > 0:
			conditions.disease_test(hero, Hero.Disease.NUMBSKULL, numbskull)
		var coat := hero.item_at(CLOAK_SLOT) != null and hero.item_at(CLOAK_SLOT).item_index == WINTER_COAT
		var shod := _shod(hero)
		var cold_land := landscape == TravelRoute.Landscape.MOUNTAINS
		if weather_level != 0 and (season == SEASON_COLD or (season != SEASON_WARM and cold_land)):
			if not coat and not shod:
				conditions.disease_test(hero, Hero.Disease.FROSTBITE, FROST_NONE)
			elif not (coat and shod):
				conditions.disease_test(hero, Hero.Disease.FROSTBITE, FROST_ONE)
		if weather_level != 0 and ((season == SEASON_WARM and cold_land)
				or (season != SEASON_WARM and landscape == TravelRoute.Landscape.MOUNTAIN_VALLEY)):
			if not coat and not shod:
				conditions.disease_test(hero, Hero.Disease.FROSTBITE, FROST_ONE)
		var hot_day := (season == SEASON_WARM and weather_level not in [3, 4]) or (season != SEASON_COLD and weather_level == 0)
		if hot_day and coat:
			hot.append(hero)
	if hot.is_empty():
		return
	var face := NltTexts.text("FEATURE", TEXT_HEAT_FACE if hot.size() == 1 else TEXT_HEAT_FACES)
	var heat := NltTexts.text("FEATURE", TEXT_HEAT)
	if "%s" in heat:
		# englische Fassung: „… sweat on %s of “ mit „the face(s)“, dann die Namen (nicht im Genitiv)
		var plain: Array = hot.map(func(hero: Hero) -> String: return hero.character_name)
		messages.append(NltTexts.format(heat, [face]) + _joined(plain) + NltTexts.text("FEATURE", TEXT_HEAT_END))
	else:
		var names: Array = hot.map(func(hero: Hero) -> String: return hero.genitive_name())
		messages.append(heat + _joined(names) + face + NltTexts.text("FEATURE", TEXT_HEAT_END))
	for hero in hot:
		var loss := dice.about(I18n.t("%s: LE-Verlust durch die Hitze, um 1 verringert") % hero.character_name).between(1, 2) - 1
		if loss > 0:
			conditions.damage(hero, loss, messages)


func water_pause_at(section: int) -> bool:
	return section in WATER_SECTIONS


func refill_waterskins(heroes: Array[Hero]) -> bool:
	var found := false
	for hero in heroes:
		if hero == null:
			continue
		for slot: String in hero.body.keys() + hero.backpack.keys():
			var skin := hero.item_at(slot) as Food
			if skin != null and skin.item_index == WATERSKIN:
				found = true
				if skin.fill != Food.Fill.FULL:
					(items.own(hero, slot) as Food).fill = Food.Fill.FULL
	return found


func pursuer_fight(direction: int) -> int:
	var quadrant := PURSUER_QUADRANTS[clampi(direction, 0, 7)]
	if dice.about(I18n.t("Verfolger: stärkere Gruppe"), -1, 6).between(1, 10) > 5:
		quadrant += 4
	return PURSUER_FIGHTS[quadrant]


## „A, B und C“ mit den Bausteinen FEATURE 68 („, “) und 69 („ und “)
func _joined(names: Array) -> String:
	var text := ""
	for i in names.size():
		if i > 0:
			text += NltTexts.text("FEATURE", TEXT_TOLL_AND if i == names.size() - 1 else TEXT_TOLL_COMMA)
		text += str(names[i])
	return text


func _has_footwear(hero: Hero) -> bool:
	var worn := hero.item_at(FOOT_SLOT)
	return (worn != null and worn.item_index in FOOTWEAR) or hero.has_spell_state(TimedEffect.Kind.ICE_WALK)


## Schuhwerk am Fuß oder Über Eis (Port, D4: wirkt wie Schneeschuhe)
func _shod(hero: Hero) -> bool:
	return hero.item_at(FOOT_SLOT) != null or hero.has_spell_state(TimedEffect.Kind.ICE_WALK)
