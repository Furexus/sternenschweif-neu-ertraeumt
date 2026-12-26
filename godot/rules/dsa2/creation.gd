class_name CreationDSA2
extends CreationRules
## Charaktererschaffung nach DSA2 (`docs/regeln/CHARAKTERERSCHAFFUNG.md` Abschnitt 1), wie
## im Original:
##
## - Eigenschaften würfeln und zuordnen, „Werte ändern“, Zufallsheld
## - Klasse festlegen, AT/PA verteilen, AT/PA verschieben
## - Startsteigerungen selbst (Talent bzw. Zauber) oder vom Computer
##
## Tabellen je Klasse in `HeroClassData` (Startwerte, LE/AE, Größe, Gewicht, Geld, GBSPELL), je
## Magierschule in `MagicSchoolData`. Regelvarianten (`Settings.rules`): A11 Grenzen der
## Computerverteilung, A12 Zauberliste des Magiers, A13 Wurf beim Talentsteigern.

const GOOD_ROLL := Vector2i(8, 13)
const BAD_ROLL := Vector2i(2, 7)
## „Werte ändern“: gute Eigenschaften bleiben 8–13, schlechte 2–8, je Punkt gut zwei Punkte schlecht
const GOOD_LIMITS := Vector2i(8, 13)
const BAD_LIMITS := Vector2i(2, 8)
const CHANGE_COST := 2
const WEIGHT_FACTOR := 40
const SILVER := 10
## Schutzgott (W12) und sein Bonus: Eigenschaft (dauerhaft) bzw. Talente je +1
const DEITY_ATTRIBUTES := {Hero.Deity.PRAIOS: "MU", Hero.Deity.TSA: "CH"}
const DEITY_SKILLS := {
	Hero.Deity.RONDRA: ["Schwerter"],
	Hero.Deity.EFFERD: ["Schwimmen"],
	Hero.Deity.TRAVIA: ["Gift heilen"],
	Hero.Deity.BORON: ["Menschenkenntnis"],
	Hero.Deity.HESINDE: ["Alchimie"],
	Hero.Deity.FIRUN: ["Faehrtensuchen", "Schusswaffen"],
	Hero.Deity.PHEX: ["Taschendieb", "Schleichen"],
	Hero.Deity.PERAINE: ["Krankheit heilen", "Wunden heilen"],
	Hero.Deity.INGERIMM: ["Kriegskunst"],
	Hero.Deity.RAHJA: ["Betoeren", "Tanzen", "Musizieren"],
}
## Zauberliste des Magiers für die Computerverteilung: nach Schulzaubern und Schulgebiet
## diese festen Sprüche, dann zweimal die Schulzauber, Rest zufällig bis 45 Einträge
const MAGE_FIXED_SPELLS := [82, 49, 53, 33, 79]
const MAGE_LIST_LENGTH := 45

var advancement: AdvancementDSA2


func _init(ruleset_dice: Dice, ruleset_advancement: AdvancementDSA2) -> void:
	super(ruleset_dice)
	advancement = ruleset_advancement


func begin(hero: Hero) -> Session:
	hero.level = 1
	hero.hero_class = Hero.HeroClass.NONE
	return Session.new(hero)


func roll_attribute() -> int:
	return dice.about(Dice.UNLOGGED).between(GOOD_ROLL.x, GOOD_ROLL.y)


func roll_negative() -> int:
	return dice.about(Dice.UNLOGGED).between(BAD_ROLL.x, BAD_ROLL.y)


func set_attribute(session: Session, abbr: String, value: int) -> void:
	if abbr in Hero.NEGATIVE_ATTRIBUTES:
		session.hero.negative_attributes[abbr] = value
	else:
		session.hero.attributes[abbr] = value


## Eine Richtung je Eigenschaft (die Markierung legt sie fest); heben bis 13, senken bis 8, und die
## schlechten Eigenschaften müssen zwei Punkte aufnehmen können
func can_change_attribute(session: Session, abbr: String, raise: bool) -> bool:
	var mark: int = session.marks.get(abbr, 0)
	if mark != 0 and (mark > 0) != raise:
		return false
	var value := session.hero.base_attribute(abbr)
	if value == (GOOD_LIMITS.y if raise else GOOD_LIMITS.x):
		return false
	return _negative_room(session, raise) >= CHANGE_COST


func change_attribute(session: Session, abbr: String, raise: bool, negatives: PackedStringArray) -> bool:
	if negatives.size() != CHANGE_COST or not can_change_attribute(session, abbr, raise):
		return false
	var hero := session.hero
	var step := 1 if raise else -1
	var trial := hero.negative_attributes.duplicate()
	for negative in negatives:
		var mark: int = session.marks.get(negative, 0)
		if mark == -step or trial.get(negative, 0) == (BAD_LIMITS.y if raise else BAD_LIMITS.x):
			return false
		trial[negative] = trial.get(negative, 0) + step
	hero.attributes[abbr] = hero.base_attribute(abbr) + step
	session.marks[abbr] = step
	for negative in negatives:
		hero.negative_attributes[negative] = hero.negative_attributes.get(negative, 0) + step
		session.marks[negative] = step
	return true


## Freie Verteilung (A34 aus, Ergänzung): senken bis 8 gibt einen Punkt in den Vorrat, heben bis 13 nimmt einen;
## keine Markierung. Ein Punkt aus dem Vorrat senkt zwei schlechte Eigenschaften um je 1 (bis 2; Nutzerwunsch 19.12.2026,
## zwei statt einer wie „Werte ändern“ im Original, Nutzerentscheidung 20.12.2026);
## heben nimmt erst eine solche Senkung zurück (der Punkt kommt zurück), sonst hebt es sie um 1 (bis 8), und je zwei so
## gehobene Punkte geben einen Punkt in den Vorrat (Playtest 20.12.2026, wie „Werte ändern“ im Original); senken nimmt
## erst ein solches Heben zurück
func can_free_change(session: Session, abbr: String, raise: bool) -> bool:
	if abbr in Hero.NEGATIVE_ATTRIBUTES:
		var bad: int = session.hero.negative_attributes.get(abbr, 0)
		if raise:
			return session.lowered_negatives.get(abbr, 0) > 0 \
				or not Settings.rules.creation_exchange_only and bad < BAD_LIMITS.y
		if session.raised_negatives.get(abbr, 0) > 0:
			# der Punkt aus dem Paar muss noch im Vorrat sein
			return session.raised_total() % 2 == 1 or session.free_points > 0
		# die zweite Senkung eines angebrochenen Punkts ist schon bezahlt
		return not Settings.rules.creation_exchange_only and bad > BAD_LIMITS.x \
			and (session.free_points > 0 or session.lowered_total() % 2 == 1)
	# ein übriger Vorrat lässt sich auch nach dem Umschalten auf A34 noch verteilen
	if not abbr in Character.ATTRIBUTES or Settings.rules.creation_exchange_only and (not raise or session.free_points == 0):
		return false
	var value := session.hero.base_attribute(abbr)
	if raise:
		return session.free_points > 0 and value < GOOD_LIMITS.y
	return value > GOOD_LIMITS.x


func free_change(session: Session, abbr: String, raise: bool) -> bool:
	if not can_free_change(session, abbr, raise):
		return false
	if abbr in Hero.NEGATIVE_ATTRIBUTES:
		var step := 1 if raise else -1
		session.hero.negative_attributes[abbr] = session.hero.negative_attributes.get(abbr, 0) + step
		var lowered: int = session.lowered_negatives.get(abbr, 0)
		var raised: int = session.raised_negatives.get(abbr, 0)
		if raise and lowered > 0 or not raise and raised == 0:
			# mit einem Punkt aus dem Vorrat gesenkt bzw. die Senkung zurück: je zwei Senkungen ein Punkt
			if not raise and session.lowered_total() % 2 == 0:
				session.free_points -= 1
			_count(session.lowered_negatives, abbr, -step)
			if raise and session.lowered_total() % 2 == 0:
				session.free_points += 1
		else:
			# gehoben für die guten: je zwei ein Punkt im Vorrat (bzw. zurück)
			if not raise and session.raised_total() % 2 == 0:
				session.free_points -= 1
			_count(session.raised_negatives, abbr, step)
			if raise and session.raised_total() % 2 == 0:
				session.free_points += 1
		return true
	session.hero.attributes[abbr] = session.hero.base_attribute(abbr) + (1 if raise else -1)
	session.free_points += -1 if raise else 1
	return true


func _count(table: Dictionary, abbr: String, step: int) -> void:
	table[abbr] = table.get(abbr, 0) + step
	if table[abbr] <= 0:
		table.erase(abbr)


## Wie viele Punkte die schlechten Eigenschaften noch aufnehmen (heben: bis 8) bzw. abgeben (bis 2)
func _negative_room(session: Session, raise: bool) -> int:
	var room := 0
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		var value: int = session.hero.negative_attributes.get(abbr, 0)
		if session.marks.get(abbr, 0) == (-1 if raise else 1):
			continue
		room += maxi(0, BAD_LIMITS.y - value) if raise else maxi(0, value - BAD_LIMITS.x)
	return room


## Mindestwerte der guten, Obergrenzen der schlechten Eigenschaften (NEEDS.DAT: darunter)
func allowed_classes(hero: Hero) -> Array[Hero.HeroClass]:
	var result: Array[Hero.HeroClass] = []
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		var data := Database.hero_class(hero_class)
		if hero_class == Hero.HeroClass.NONE or data == null:
			continue
		var fits := true
		for abbr: String in data.min_attributes:
			fits = fits and hero.base_attribute(abbr) >= data.min_attributes[abbr]
		for abbr: String in data.max_negative_attributes:
			fits = fits and hero.negative_attributes.get(abbr, 0) < data.max_negative_attributes[abbr]
		if fits:
			result.append(hero_class)
	return result


## Startwerte, Versuche, Magierschule, LE/AE, Größe, Gewicht, Geld, MR, Schutzgott, AT/PA; im
## Anfängermodus danach die Computerverteilung (Reihenfolge wie beim Festlegen der Klasse)
func set_class(session: Session, hero_class: Hero.HeroClass, school := 0) -> void:
	var hero := session.hero
	var data := Database.hero_class(hero_class)
	hero.hero_class = hero_class
	hero.skills.assign(data.start_skills)
	hero.skill_increases = data.skill_increases
	session.skill_counters.clear()
	session.spell_counters.clear()
	hero.spells.clear()
	hero.spell_increases = 0
	if data.spellcaster:
		hero.spells.assign(data.start_spells)
		if hero_class == Hero.HeroClass.MAGE:
			hero.staff_spell = 1
			hero.magic_school = school
			var school_data := Database.magic_school(school)
			for i in school_data.school_spells.size():
				var spell := Database.spell_by_number(school_data.school_spells[i])
				hero.spells[spell.spell_name] = hero.spells.get(spell.spell_name, 0) + school_data.school_bonus[i]
		hero.spell_increases = data.spell_increases
	hero.max_life = data.start_life
	hero.life = data.start_life
	hero.max_astral = data.start_astral
	hero.astral_energy = data.start_astral
	hero.height_cm = dice.about(Dice.UNLOGGED).between(data.height_range.x, data.height_range.y)
	hero.body_weight_ounces = (hero.height_cm - data.weight_offset) * WEIGHT_FACTOR
	hero.money_heller = _start_money(data)
	advancement.update_magic_resistance(hero)
	_choose_deity(hero)
	_distribute_weapon_values(hero)
	if distributes_automatically():
		distribute_increases(session)


## Gute Eigenschaften 8–12 (die 8 doppelt), schlechte 3–7 (die 7 doppelt), dann auf die Grenzen der
## Klasse gesetzt. Die schlechten landen dabei genau auf der Obergrenze, die die Klassenwahl sonst
## nicht erlaubt (so im Original).
func random_hero(session: Session, hero_class: Hero.HeroClass, school := 0) -> void:
	random_attributes(session, hero_class)
	set_class(session, hero_class, school)


## Nur die Eigenschaften des Zufallshelden (ohne die Klassenfestlegung)
func random_attributes(session: Session, hero_class: Hero.HeroClass) -> void:
	var hero := session.hero
	for abbr in Character.ATTRIBUTES:
		var value := dice.about(Dice.UNLOGGED).between(GOOD_ROLL.x, GOOD_ROLL.y)
		hero.attributes[abbr] = value - 1 if value > GOOD_ROLL.x else value
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		var value := dice.about(Dice.UNLOGGED).between(BAD_ROLL.x, BAD_ROLL.y)
		hero.negative_attributes[abbr] = value + 1 if value < BAD_ROLL.y else value
	var data := Database.hero_class(hero_class)
	for abbr: String in data.min_attributes:
		hero.attributes[abbr] = maxi(hero.base_attribute(abbr), data.min_attributes[abbr])
	for abbr: String in data.max_negative_attributes:
		hero.negative_attributes[abbr] = mini(hero.negative_attributes.get(abbr, 0), data.max_negative_attributes[abbr])


## W20, erste Zeile mit Schwelle ≥ Wurf, dann von–bis Silbertaler
func _start_money(data: HeroClassData) -> int:
	var roll := dice.about(Dice.UNLOGGED).roll(20)
	for row in data.start_money:
		if row.x >= roll:
			return dice.about(Dice.UNLOGGED).between(row.y, row.z) * SILVER
	return 0


func _choose_deity(hero: Hero) -> void:
	hero.deity = dice.about(Dice.UNLOGGED).roll(12) as Hero.Deity
	if DEITY_ATTRIBUTES.has(hero.deity):
		var abbr: String = DEITY_ATTRIBUTES[hero.deity]
		hero.attributes[abbr] = mini(hero.base_attribute(abbr) + 1, AdvancementDSA2.MAX_ATTRIBUTE)
		advancement.update_magic_resistance(hero)
	for skill_name: String in DEITY_SKILLS.get(hero.deity, []):
		hero.skills[skill_name] = hero.skills.get(skill_name, 0) + 1


## AT/PA-Grundwerte, dann jeder Kampftalentwert halb auf AT und PA: positiv ein Rest auf die AT,
## negativ ein Rest von der PA. Verteilt der Spieler selbst (nicht Anfänger), bleiben positive Werte ganz offen
## (`Hero.open_weapon_points`, Nutzerwunsch 17.12.2026); negative zieht das Spiel immer ab.
func _distribute_weapon_values(hero: Hero) -> void:
	hero.attack_base = hero.compute_attack_base()
	hero.parry_base = hero.compute_parry_base()
	hero.open_weapon_points.clear()
	for type_name in Hero.WEAPON_TYPE_NAMES:
		var value: int = hero.skills.get(type_name, 0)
		if value > 0 and not distributes_automatically():
			hero.attack_values[type_name] = hero.attack_base
			hero.parry_values[type_name] = hero.parry_base
			hero.open_weapon_points[type_name] = value
			continue
		@warning_ignore("integer_division")
		var half := absi(value) / 2
		var rest := absi(value) % 2
		var at_part := half + rest if value >= 0 else -half
		var pa_part := half if value >= 0 else -half - rest
		hero.attack_values[type_name] = hero.attack_base + at_part
		hero.parry_values[type_name] = hero.parry_base + pa_part


func can_trade_for_astral(session: Session) -> bool:
	return session.hero.hero_class == Hero.HeroClass.MAGE and GameState.game_mode == GameState.GameMode.ADVANCED


## Profi-Modus, Zauberkundige: bis zu 5 (Elfen 0)
func transferable_increases(session: Session) -> int:
	if distributes_automatically() or not session.hero.is_spellcaster():
		return 0
	return Database.hero_class(session.hero.hero_class).transferable_increases


## Zuerst ein offener Punkt; sonst nur bei positivem Talentwert, und keiner der beiden Werte unter den Grundwert
func shift_weapon_point(hero: Hero, weapon_type: Hero.WeaponType, to_attack: bool) -> bool:
	var type_name := Hero.WEAPON_TYPE_NAMES[weapon_type]
	var open: int = hero.open_weapon_points.get(type_name, 0)
	if open > 0:
		if to_attack:
			hero.attack_values[type_name] = hero.attack_values.get(type_name, 0) + 1
		else:
			hero.parry_values[type_name] = hero.parry_values.get(type_name, 0) + 1
		_set_open(hero, type_name, open - 1)
		return true
	if hero.skills.get(type_name, 0) < 1:
		return false
	if to_attack and hero.parry_values.get(type_name, 0) > hero.parry_base:
		hero.attack_values[type_name] += 1
		hero.parry_values[type_name] -= 1
		return true
	if not to_attack and hero.attack_values.get(type_name, 0) > hero.attack_base:
		hero.attack_values[type_name] -= 1
		hero.parry_values[type_name] += 1
		return true
	return false


func open_weapon_point(hero: Hero, weapon_type: Hero.WeaponType) -> void:
	var type_name := Hero.WEAPON_TYPE_NAMES[weapon_type]
	if hero.attack_values.get(type_name, 0) <= hero.attack_base:
		return
	hero.attack_values[type_name] -= 1
	_set_open(hero, type_name, hero.open_weapon_points.get(type_name, 0) + 1)


## Jeder offene Punkt auf den Wert mit dem kleineren Anteil (gleich: AT)
func assign_open_weapon_points(hero: Hero) -> void:
	for type_name: String in hero.open_weapon_points.keys():
		for i in int(hero.open_weapon_points[type_name]):
			var attack_share: int = hero.attack_values.get(type_name, 0) - hero.attack_base
			var parry_share: int = hero.parry_values.get(type_name, 0) - hero.parry_base
			if attack_share <= parry_share:
				hero.attack_values[type_name] = hero.attack_values.get(type_name, 0) + 1
			else:
				hero.parry_values[type_name] = hero.parry_values.get(type_name, 0) + 1
	hero.open_weapon_points.clear()


func _set_open(hero: Hero, type_name: String, count: int) -> void:
	if count > 0:
		hero.open_weapon_points[type_name] = count
	else:
		hero.open_weapon_points.erase(type_name)


## Grenze je Talent wie beim Aufstieg; A13 (DSA2): der Wurf ist immer 2–12, auch ab TaW 11
func increase_skill(session: Session, skill_name: String) -> AdvancementRules.Result:
	return advancement.attempt_increase(session.hero, session.skill_counters, skill_name,
			Database.talent(skill_name).max_increase_per_level, true, Settings.rules.creation_skill_low_roll)


func increase_spell(session: Session, spell_name: String) -> AdvancementRules.Result:
	return advancement.attempt_increase(session.hero, session.spell_counters, spell_name,
			advancement.spell_limit(session.hero, Database.spell(spell_name)), false)


func distributes_automatically() -> bool:
	return GameState.game_mode == GameState.GameMode.BEGINNER


## Talente nach BSKILLS der Reihe nach, ohne Zielwerte; Zauber nach GBSPELL (Magier: Liste aus der
## Schule). Je Eintrag Versuche, bis er einmal steigt oder gesperrt ist. Das Original liest nach dem
## Listenende in den Daten der nächsten Klasse weiter; der Port hört dort auf (Rest bleibt aufgespart).
func distribute_increases(session: Session) -> void:
	distribute_skills(session)
	distribute_spells(session)


## Nur die Talente (Charaktererschaffung, Knopf „Computer verteilt“)
func distribute_skills(session: Session) -> void:
	var hero := session.hero
	var data := Database.hero_class(hero.hero_class)
	for skill_name in data.auto_skills:
		if hero.skill_increases <= 0:
			break
		_auto(session, skill_name, true)


## Nur die Zauber
func distribute_spells(session: Session) -> void:
	var hero := session.hero
	if not hero.is_spellcaster():
		return
	for number in _creation_spell_list(hero):
		if hero.spell_increases <= 0:
			break
		var spell := Database.spell_by_number(number)
		if spell != null:
			_auto(session, spell.spell_name, false)


## Computerversuch der Erschaffung: gesperrt bei drei Fehlversuchen oder Wert 18.
## A11 (DSA2): keine Grenze je Eintrag, ein Erfolg setzt nur die Fehlversuche zurück.
func _auto(session: Session, key: String, is_skill: bool) -> void:
	var hero := session.hero
	var counters := session.skill_counters if is_skill else session.spell_counters
	var limit := AdvancementDSA2.MAX_VALUE
	if not Settings.rules.auto_increase_counter_bug:
		limit = Database.talent(key).max_increase_per_level if is_skill \
				else advancement.spell_limit(hero, Database.spell(key))
	while (hero.skill_increases if is_skill else hero.spell_increases) > 0:
		var value: int = hero.skills.get(key, 0) if is_skill else hero.spells.get(key, 0)
		if value == AdvancementDSA2.MAX_VALUE:
			return
		var counter: Vector2i = counters.get(key, Vector2i.ZERO)
		var result := advancement.attempt_increase(hero, counters, key, limit, is_skill)
		if result == AdvancementRules.Result.INCREASED:
			if Settings.rules.auto_increase_counter_bug:
				counters[key] = Vector2i(0, counter.y)
			return
		if result != AdvancementRules.Result.FAILED:
			return


## Hexe, Druide, Elfen: GBSPELL. Magier: Schulzauber, Schulgebiet, feste Sprüche, zweimal die
## Schulzauber, Rest zufällig bis 45. A12 (DSA2): als Schulgebiet nimmt das Original den Eintrag
## gleicher Nummer der Tabelle je Zauberfeld (ab der vierten Schule ein falsches Feld).
func _creation_spell_list(hero: Hero) -> Array[int]:
	var result: Array[int] = []
	if hero.hero_class != Hero.HeroClass.MAGE:
		result.assign(Database.hero_class(hero.hero_class).creation_spells)
		return result
	var school := Database.magic_school(hero.magic_school)
	result.assign(school.school_spells)
	var span := Vector2i(school.creation_field_range.x, school.creation_field_range.x + school.creation_field_range.y - 1) \
			if Settings.rules.creation_mage_field_bug else school.spell_range
	for number in range(span.x, span.y + 1):
		result.append(number)
	result.append_array(MAGE_FIXED_SPELLS)
	result.append_array(school.school_spells)
	result.append_array(school.school_spells)
	while result.size() < MAGE_LIST_LENGTH:
		result.append(dice.about(Dice.UNLOGGED).roll(AdvancementDSA2.RANDOM_SPELLS))
	return result


func good_limits() -> Vector2i:
	return GOOD_LIMITS


func bad_limits() -> Vector2i:
	return BAD_LIMITS


## Startausrüstung wie im Original: Wasserschlauch, 2 Proviantpakete, Decke und Hose (angelegt), Schuhe (angelegt);
## Frauen außer Kriegerin und Magierin ein Hemd (angelegt); je Klasse bis vier Gegenstände, der erste in die rechte
## Hand; Kriegerin Lederharnisch, Magier Robe angelegt; Jäger, Auelf und Waldelf 20 Pfeile in die linke Hand.
## Wer schon etwas trägt (START.GAM, Gast-NPC, DSA1-Import), bekommt nichts
const STARTING_ITEMS := [30, 45, 45, 72]
const STARTING_TROUSERS := 49
const STARTING_SHOES := 50
const STARTING_SHIRT := 48
const STARTING_ARROWS := 10
const STARTING_ARROW_COUNT := 20
const CLASS_ITEMS := {
	Hero.HeroClass.JESTER: [14, 98, 98], Hero.HeroClass.HUNTER: [19, 14],
	Hero.HeroClass.WARRIOR: [1, 14, 53], Hero.HeroClass.ROGUE: [117, 14, 35],
	Hero.HeroClass.THORWALIAN: [134, 3, 92], Hero.HeroClass.DWARF: [66, 26, 27],
	Hero.HeroClass.WITCH: [140, 60, 60], Hero.HeroClass.DRUID: [21, 61, 130],
	Hero.HeroClass.MAGE: [133, 14, 36, 75], Hero.HeroClass.MEADOW_ELF: [19, 117, 37],
	Hero.HeroClass.FIRN_ELF: [138, 5, 46], Hero.HeroClass.WOOD_ELF: [19, 4, 46],
}
## Rüstung, die die Klasse gleich anlegt
const CLASS_ARMOUR := {Hero.HeroClass.WARRIOR: 53, Hero.HeroClass.MAGE: 75}
const ARROW_CLASSES := [Hero.HeroClass.HUNTER, Hero.HeroClass.MEADOW_ELF, Hero.HeroClass.WOOD_ELF]


func give_starting_gear(hero: Hero) -> void:
	if hero.starting_gear:
		return
	hero.starting_gear = true
	if not hero.body.is_empty() or not hero.backpack.is_empty():
		return
	for index: int in STARTING_ITEMS:
		_give(hero, index)
	_give(hero, STARTING_TROUSERS, 1, "05_LegsSlot")
	_give(hero, STARTING_SHOES, 1, "13_FootSlot")
	if hero.gender != Hero.Gender.MALE and hero.hero_class not in [Hero.HeroClass.WARRIOR, Hero.HeroClass.MAGE]:
		_give(hero, STARTING_SHIRT, 1, "09_TorsoSlot")
	var items: Array = CLASS_ITEMS.get(hero.hero_class, [])
	for i in items.size():
		var to_slot := Hero.RIGHT_HAND_SLOT if i == 0 else ""
		if items[i] == CLASS_ARMOUR.get(hero.hero_class, -1):
			to_slot = "09_TorsoSlot"
		_give(hero, items[i], 1, to_slot)
	if hero.hero_class in ARROW_CLASSES:
		_give(hero, STARTING_ARROWS, STARTING_ARROW_COUNT, "11_HandLSlot")


## Gegenstand in den Rucksack (wie gekauft) und – mit `to_slot` – gleich an den Körper
func _give(hero: Hero, index: int, count := 1, to_slot := "") -> void:
	var item := Database.item(index)
	if item == null:
		return
	GameState.rules.items.give(hero, item, count)
	if to_slot.is_empty():
		return
	for slot in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot) != null and hero.item_at(slot).item_index == index:
			hero.set_slot(to_slot, hero.item_at(slot), hero.count_at(slot))
			hero.set_slot(slot, null)
			return
