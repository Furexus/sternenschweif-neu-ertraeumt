class_name AdvancementDSA2
extends AdvancementRules
## Stufenaufstieg nach DSA2 (`docs/regeln/CHARAKTERERSCHAFFUNG.md` Abschnitt 2), wie im Original:
##
## - AP-Grenzen, Prüfung und Ablauf des Aufstiegs
## - gute Eigenschaft +1, schlechte −1, MR, LE/AE
## - Versuche; Talente und Zauber selbst oder vom Computer gesteigert
##
## Tabellen je Klasse in `HeroClassData` (Vorzugslisten, MR-Zuschlag, BSKILLS, Zauberlisten), je
## Magierschule in `MagicSchoolData`. Regelvariante A11 (`Settings.rules`): Zählerfehler der
## Talent-Computerverteilung.

const MAX_LEVEL := 21
const MAX_ATTRIBUTE := 20
## Schlechte Eigenschaften sinken nur über diesem Wert
const MIN_NEGATIVE := 2
## Je Eintrag der Vorzugsliste: genommen bei W100 < 75
const PREFERENCE_CHANCE := 75
const NEGATIVE_ROLLS := 3
## Talent- und Zauberwerte steigen höchstens bis hierhin (die Würfe reichen nicht weiter)
const MAX_VALUE := 18
const MAX_FAILURES := 3
## Unter diesem Wert würfelt die Steigerung 2–12, sonst 3–18
const LOW_VALUE := 11
## Mit Zauberversuchen gekaufte AE (Magier, Profi-Modus): −10 Versuche, AE + 3–8
const TRADE_INCREASES := 10
const TRADE_ASTRAL := Vector2i(3, 8)
## Computerverteilung: Durchgänge durch BSKILLS bzw. die Zauberlisten
const SKILL_PASSES := 6
const SPELL_PASSES := 3
## Zufallswahl der übrigen Versuche: Talent-Engine-Index 1–51, Zauber 1–85
const RANDOM_SKILLS := 51
const RANDOM_SPELLS := 85
const MR_ATTRIBUTES := ["KL", "MU"]
const MR_NEGATIVE := "AG"
const ELVES := [Hero.HeroClass.MEADOW_ELF, Hero.HeroClass.FIRN_ELF, Hero.HeroClass.WOOD_ELF]


func ap_threshold(level: int) -> int:
	return 100 if level < 3 else ap_threshold(level - 1) + (level - 1) * 100


## Klasse, lebendig, unter Stufe 21 und genug AP (alle sieben Plätze, auch der Gast)
func level_due(hero: Hero) -> bool:
	return hero.hero_class != Hero.HeroClass.NONE and not hero.dead and hero.level < MAX_LEVEL \
			and hero.adventure_points >= ap_threshold(hero.level + 1)


func begin(hero: Hero, automatic: bool) -> Session:
	hero.level += 1
	# Tagebucheintrag zur neuen Stufe (`DiarySystem`)
	EventBus.level_reached.emit(hero)
	return Session.new(hero, automatic)


## Jede erreichte Stufe (auch mehrere): Stufe +1 mit Tagebuch, MR neu, neue Steigerungsversuche; die
## Eigenschaften und LE/AE bleiben als offene Schritte am Helden (Inventar). Im Anfängermodus verteilt gleich der Computer.
func advance(hero: Hero) -> int:
	var gained := 0
	if level_due(hero):
		settle_weapon_points(hero)
	while level_due(hero):
		begin(hero, false)
		hero.open_attribute_raises += 1
		if not lowerable_negatives(hero).is_empty():
			hero.open_negative_lowers += 1
		hero.open_life_astral += 1
		update_magic_resistance(hero)
		# Die Zähler je Talent und Zauber gelten nur für einen Aufstieg. Hat der Held seit dem letzten noch nichts
		# versucht (z. B. zwei Stufen auf einmal), verteilt er beide zusammen: die Grenze je Eintrag gilt dann je Stufe
		# (das Original verteilt nach jedem Aufstieg sofort; PT6)
		if hero.level_skill_counters.is_empty() and hero.level_spell_counters.is_empty():
			hero.level_counter_levels += 1
		else:
			hero.level_skill_counters.clear()
			hero.level_spell_counters.clear()
			hero.level_counter_levels = 1
		add_increases(hero)
		hero.open_transfer += transferable_increases(session_for(hero))
		gained += 1
	if gained > 0 and GameState.game_mode == GameState.GameMode.BEGINNER:
		complete_automatically(hero)
	return gained


## Computer: Vorzugslisten für die Eigenschaften, LE/AE halb und halb, Versuche nach BSKILLS
## und den Zauberlisten
func complete_automatically(hero: Hero, attributes := true, skills := true, spells := true) -> void:
	if attributes:
		_complete_attributes(hero)
	if skills and spells:
		hero.open_transfer = 0
	var session := session_for(hero, true)
	if skills:
		_complete_skills(session)
	if spells and hero.is_spellcaster():
		_distribute_spells(session)
	update_magic_resistance(hero)


## Talente und übrige AT/PA-Punkte. Was dabei auf AT und PA kommt, darf der Spieler noch umlegen (nicht bei A43 „DSA2“: dort immer AT)
func _complete_skills(session: Session) -> void:
	var hero := session.hero
	var attack := hero.attack_values.duplicate()
	var parry := hero.parry_values.duplicate()
	_distribute_skills(session)
	GameState.rules.creation.assign_open_weapon_points(hero)
	if Settings.rules.level_up_always_attack:
		return
	for type_name: String in Hero.WEAPON_TYPE_NAMES:
		_add_movable(hero, type_name, Vector2i(hero.attack_values.get(type_name, 0) - attack.get(type_name, 0),
			hero.parry_values.get(type_name, 0) - parry.get(type_name, 0)))


func _add_movable(hero: Hero, type_name: String, points: Vector2i) -> void:
	var sum: Vector2i = (hero.movable_weapon_points.get(type_name, Vector2i.ZERO) as Vector2i) + points
	if sum == Vector2i.ZERO:
		hero.movable_weapon_points.erase(type_name)
	else:
		hero.movable_weapon_points[type_name] = sum


func place_weapon_point(hero: Hero, weapon_type: Hero.WeaponType, to_attack: bool) -> bool:
	var type_name := Hero.WEAPON_TYPE_NAMES[weapon_type]
	if hero.open_weapon_points.get(type_name, 0) <= 0 or not GameState.rules.creation.shift_weapon_point(hero, weapon_type, to_attack):
		return false
	_add_movable(hero, type_name, Vector2i.RIGHT if to_attack else Vector2i.DOWN)
	return true


func can_take_weapon_point(hero: Hero, weapon_type: Hero.WeaponType, from_attack: bool) -> bool:
	var placed: Vector2i = hero.movable_weapon_points.get(Hero.WEAPON_TYPE_NAMES[weapon_type], Vector2i.ZERO)
	return (placed.x if from_attack else placed.y) > 0


func take_weapon_point(hero: Hero, weapon_type: Hero.WeaponType, from_attack: bool) -> bool:
	if not can_take_weapon_point(hero, weapon_type, from_attack):
		return false
	var type_name := Hero.WEAPON_TYPE_NAMES[weapon_type]
	var values := hero.attack_values if from_attack else hero.parry_values
	values[type_name] -= 1
	hero.open_weapon_points[type_name] = hero.open_weapon_points.get(type_name, 0) + 1
	_add_movable(hero, type_name, -(Vector2i.RIGHT if from_attack else Vector2i.DOWN))
	return true


func _complete_attributes(hero: Hero) -> void:
	while hero.open_attribute_raises > 0:
		var abbr := choose_attribute(hero)
		if not abbr.is_empty():
			raise_attribute(hero, abbr)
		hero.open_attribute_raises -= 1
	while hero.open_negative_lowers > 0:
		var negative := choose_negative(hero)
		if not negative.is_empty():
			lower_negative(hero, negative)
		hero.open_negative_lowers -= 1
	while hero.open_life_astral > 0:
		gain_life_astral(hero, roll_life_astral(hero))
		hero.open_life_astral -= 1


func can_attempt(hero: Hero, key: String, is_skill: bool) -> bool:
	if (hero.skill_increases if is_skill else hero.spell_increases) <= 0:
		return false
	# A99 modern: den Hagelschlag steigern nur Hexen
	if not is_skill and not Hailstorm.allowed(hero, Database.spell(key)):
		return false
	var counters: Dictionary = hero.level_skill_counters if is_skill else hero.level_spell_counters
	var counter: Vector2i = counters.get(key, Vector2i.ZERO)
	var limit := Database.talent(key).max_increase_per_level if is_skill else spell_limit(hero, Database.spell(key))
	limit *= maxi(1, hero.level_counter_levels)
	var value: int = hero.skills.get(key, 0) if is_skill else hero.spells.get(key, 0)
	return counter.x < MAX_FAILURES and counter.y < limit and value < MAX_VALUE


func raisable_attributes(hero: Hero) -> PackedStringArray:
	return PackedStringArray(Character.ATTRIBUTES.filter(func(abbr: String) -> bool:
		return hero.base_attribute(abbr) < MAX_ATTRIBUTE))


## +1 auf den Grundwert (höchstens 20); danach AT/PA-Grundwerte und MR neu
func raise_attribute(hero: Hero, abbr: String) -> void:
	hero.attributes[abbr] = mini(hero.base_attribute(abbr) + 1, MAX_ATTRIBUTE)
	hero.update_attack_base()
	hero.update_parry_base()
	update_magic_resistance(hero)


## Vorzugsliste der Klasse, je steigerbarem Eintrag 75 %, so lange wiederholt, bis einer kommt
func choose_attribute(hero: Hero) -> String:
	return _choose(Database.hero_class(hero.hero_class).attribute_preference, raisable_attributes(hero))


func lowerable_negatives(hero: Hero) -> PackedStringArray:
	return PackedStringArray(Hero.NEGATIVE_ATTRIBUTES.filter(func(abbr: String) -> bool:
		return hero.negative_attributes.get(abbr, 0) > MIN_NEGATIVE))


## Drei W20; ist einer ≤ dem Wert, sinkt er um 1 (hohe Werte sinken leichter)
func lower_negative(hero: Hero, abbr: String) -> bool:
	var value: int = hero.negative_attributes.get(abbr, 0)
	var lowered := false
	for i in NEGATIVE_ROLLS:
		lowered = dice.about(_label(hero, I18n.t("schlechte Eigenschaft senken")), value).roll(20) <= value or lowered
	if lowered:
		hero.negative_attributes[abbr] = value - 1
		if abbr == MR_NEGATIVE:
			update_magic_resistance(hero)
	return lowered


func choose_negative(hero: Hero) -> String:
	return _choose(Database.hero_class(hero.hero_class).negative_preference, lowerable_negatives(hero))


## Beschriftung fürs Würfelprotokoll „Held, Stufenaufstieg: …“; Helden, die gerade erst entstehen, bleiben draußen
func _label(hero: Hero, text: String) -> String:
	return I18n.t("%s, Stufenaufstieg: %s") % [hero.character_name, text] if hero in GameState.all_heroes() else Dice.UNLOGGED


## W6 + 1
func roll_life_astral(hero: Hero) -> int:
	return dice.about(_label(hero, I18n.t("LE bzw. AE"))).sum(1, 6, 1)


## Zauberkundige verteilen Wurf + 2 frei; alle anderen bekommen den Wurf als LE
func free_points(hero: Hero, roll: int) -> int:
	return roll + 2 if hero.is_spellcaster() else 0


## Ohne Zauber: LE + Wurf. Zauberkundig: Wurf + 2 Punkte, Computer halb auf LE (abgerundet), Rest AE
func gain_life_astral(hero: Hero, roll: int, life_share := -1) -> Vector2i:
	var points := free_points(hero, roll)
	if points == 0:
		_gain_life(hero, roll)
		return Vector2i(roll, 0)
	@warning_ignore("integer_division")
	var life := points / 2 if life_share < 0 else clampi(life_share, 0, points)
	_gain_life(hero, life)
	_gain_astral(hero, points - life)
	return Vector2i(life, points - life)


## Nur Magier im Profi-Modus, die selbst steigern (die Frage kommt bei jedem Aufstieg)
func can_trade_for_astral(session: Session) -> bool:
	return session.hero.hero_class == Hero.HeroClass.MAGE and not session.automatic \
			and GameState.game_mode == GameState.GameMode.ADVANCED


## Zauberversuche −10 (auch unter 0: die neuen der Stufe kommen erst danach dazu), AE + 3–8
func trade_for_astral(hero: Hero) -> int:
	hero.spell_increases -= TRADE_INCREASES
	var astral := dice.about(_label(hero, I18n.t("AE statt Zaubersteigerungen"))).between(TRADE_ASTRAL.x, TRADE_ASTRAL.y)
	_gain_astral(hero, astral)
	return astral


## (KL + MU + Stufe) / 3 − 2 · AG + Zuschlag der Klasse; Werte mit vorübergehenden Änderungen
func update_magic_resistance(hero: Hero) -> void:
	var sum := hero.level
	for abbr in MR_ATTRIBUTES:
		sum += hero.attribute(abbr)
	@warning_ignore("integer_division")
	hero.magic_resistance = sum / 3 - 2 * hero.negative_attribute(MR_NEGATIVE) \
			+ Database.hero_class(hero.hero_class).mr_bonus


func add_increases(hero: Hero) -> void:
	var data := Database.hero_class(hero.hero_class)
	hero.skill_increases += data.skill_increases
	if hero.is_spellcaster():
		hero.spell_increases += data.spell_increases


## Hexe, Druide, Magier im Profi-Modus beim Selbststeigern: bis zu 5 (Elfen 0)
func transferable_increases(session: Session) -> int:
	if distributes_automatically(session):
		return 0
	return Database.hero_class(session.hero.hero_class).transferable_increases


func transfer_increases(hero: Hero, amount: int) -> void:
	hero.skill_increases -= amount
	hero.spell_increases += amount


## Computer, oder Anfängermodus (dort verteilt immer der Computer)
func distributes_automatically(session: Session) -> bool:
	return session.automatic or GameState.game_mode == GameState.GameMode.BEGINNER


func increase_skill(session: Session, skill_name: String) -> Result:
	var talent := Database.talent(skill_name)
	return attempt_increase(session.hero, session.skill_counters, skill_name,
			talent.max_increase_per_level * session.levels, true)


func increase_spell(session: Session, spell_name: String) -> Result:
	return attempt_increase(session.hero, session.spell_counters, spell_name,
			spell_limit(session.hero, Database.spell(spell_name)) * session.levels, false)


## Steigerungen je Stufe für einen Spruch: Sprüche der eigenen Herkunft 2 (Elfen:
## jeder Elfenspruch), Magier zusätzlich das Schulgebiet 2 und die Schulzauber 3, sonst 1
func spell_limit(hero: Hero, spell: Spell) -> int:
	match hero.hero_class:
		Hero.HeroClass.WITCH, Hero.HeroClass.DRUID:
			return 2 if spell.origin == hero.hero_class else 1
		Hero.HeroClass.MEADOW_ELF, Hero.HeroClass.FIRN_ELF, Hero.HeroClass.WOOD_ELF:
			return 2 if spell.origin in ELVES else 1
		Hero.HeroClass.MAGE:
			var school := Database.magic_school(hero.magic_school)
			if spell.number in school.school_spells:
				return 3
			if spell.origin == Hero.HeroClass.MAGE \
					or (spell.number >= school.spell_range.x and spell.number <= school.spell_range.y):
				return 2
	return 1


## Talente nach BSKILLS (solange TaW unter dem Zielwert, bis zu sechs Durchgänge), dann Zauber nach
## den Listen der Klasse; was übrig bleibt, auf zufällige Talente bzw. Zauber
func distribute_increases(session: Session) -> void:
	_distribute_skills(session)
	if session.hero.is_spellcaster():
		_distribute_spells(session)


func _distribute_skills(session: Session) -> void:
	var hero := session.hero
	var data := Database.hero_class(hero.hero_class)
	if not _any_below_max(hero.skills.values()):
		hero.skill_increases = 0
	for pass_index in SKILL_PASSES:
		for i in data.auto_skills.size():
			if hero.skill_increases <= 0:
				return
			var skill_name := data.auto_skills[i]
			if hero.skill(skill_name) != MAX_VALUE and hero.skill(skill_name) < data.auto_skill_targets[i]:
				_auto_skill(session, skill_name)
	var names := _skill_names()
	while hero.skill_increases > 0 and _skill_open(session, names):
		_auto_skill(session, names[dice.about(Dice.UNLOGGED).roll(RANDOM_SKILLS)])


func _distribute_spells(session: Session) -> void:
	var hero := session.hero
	if not _any_below_max(hero.spells.values()):
		hero.spell_increases = 0
	var lists := _spell_lists(hero)
	for pass_index in SPELL_PASSES:
		for list: Array in lists:
			for spell: Spell in list[0]:
				if hero.spell_increases <= 0:
					return
				if not list[1] or hero.spell_value(spell.spell_name) < LOW_VALUE:
					_auto_spell(session, spell)
	while hero.spell_increases > 0 and _spell_open(session):
		_auto_spell(session, Database.spell_by_number(dice.about(Dice.UNLOGGED).roll(RANDOM_SPELLS)))


## Die Listen eines Durchgangs als [Sprüche, nur bei ZfW unter 11]; der ZfW zählt beim
## Besuch. Hexe, Druide: eigene Sprüche (unter 11), feste Liste, eigene (unter 11; A107 DSA2: ohne den dritten
## Durchgang). Elfen: eigene (unter 11), Liste, eigene (unter 11). Magier: Schulzauber, Schulliste, Schulzauber (alle
## unter 11).
func _spell_lists(hero: Hero) -> Array:
	if hero.hero_class == Hero.HeroClass.MAGE:
		var school := Database.magic_school(hero.magic_school)
		var school_spells := _spells(school.school_spells)
		return [[school_spells, true], [_spells(school.auto_spells), true], [school_spells, true]]
	var own := Database.spells().filter(func(spell: Spell) -> bool: return spell.origin == hero.hero_class)
	var listed := _spells(Database.hero_class(hero.hero_class).auto_spells)
	if hero.hero_class in ELVES or not Settings.rules.auto_spells_two_passes:
		return [[own, true], [listed, false], [own, true]]
	return [[own, true], [listed, false]]


## Ein Versuch (selbst gesteuert; auch die Erschaffung, `CreationDSA2`): gesperrt bei erreichter
## Grenze oder drei Fehlversuchen; sonst ein Versuch weniger, Wurf 2–12 (Wert < 11) bzw. 3–18
## (`low_roll_only`: immer 2–12; `_roll`, A33), gelungen bei Wert < Wurf
func attempt_increase(hero: Hero, counters: Dictionary, key: String, limit: int, is_skill: bool,
		low_roll_only := false) -> Result:
	var counter: Vector2i = counters.get(key, Vector2i.ZERO)
	if counter.y >= limit:
		return Result.LIMIT_REACHED
	if counter.x >= MAX_FAILURES:
		return Result.TOO_MANY_FAILURES
	if (hero.skill_increases if is_skill else hero.spell_increases) <= 0:
		return Result.NO_INCREASES
	if is_skill:
		hero.skill_increases -= 1
	else:
		hero.spell_increases -= 1
	var value: int = hero.skills.get(key, 0) if is_skill else hero.spells.get(key, 0)
	if value < _roll(0 if low_roll_only else value, _label(hero, (NltTexts.skill_name(Database.talent(key).engine_index) if is_skill
			else NltTexts.spell_name(Database.spell(key).number)) + " %d" % value)):
		_raise(hero, key, is_skill)
		counters[key] = Vector2i(0, counter.y + 1)
		return Result.INCREASED
	counters[key] = Vector2i(counter.x + 1, counter.y)
	return Result.FAILED


## Computerverteilung eines Talents: Versuche, bis es einmal steigt oder gesperrt ist.
## A11 (DSA2): nach einem Erfolg setzt das Original den Fehlversuchszähler auf 1, statt die
## Steigerungen zu zählen; die Stufengrenze wirkt dann nie.
func _auto_skill(session: Session, skill_name: String) -> void:
	var hero := session.hero
	var limit := Database.talent(skill_name).max_increase_per_level * session.levels
	while hero.skill_increases > 0:
		var counter: Vector2i = session.skill_counters.get(skill_name, Vector2i.ZERO)
		if counter.x >= MAX_FAILURES or hero.skill(skill_name) == MAX_VALUE or counter.y >= limit:
			return
		if attempt_increase(hero, session.skill_counters, skill_name, limit, true) == Result.INCREASED:
			if Settings.rules.auto_increase_counter_bug:
				session.skill_counters[skill_name] = Vector2i(1, counter.y)
			_alternate_weapon_point(hero, skill_name)
			return


## Computerverteilung eines Zaubers: wie beim Talent, Zähler wie beim Selbststeigern
func _auto_spell(session: Session, spell: Spell) -> void:
	var hero := session.hero
	var limit := spell_limit(hero, spell) * session.levels
	while hero.spell_increases > 0:
		var counter: Vector2i = session.spell_counters.get(spell.spell_name, Vector2i.ZERO)
		if counter.x >= MAX_FAILURES or hero.spell_value(spell.spell_name) == MAX_VALUE or counter.y >= limit:
			return
		if attempt_increase(hero, session.spell_counters, spell.spell_name, limit, false) == Result.INCREASED:
			return


## Kann die Zufallsverteilung noch etwas steigern? Im Original fehlt diese Prüfung: Sind alle
## Talente gesperrt, läuft die Schleife endlos (der Port bricht ab).
func _skill_open(session: Session, names: Array[String]) -> bool:
	for i in range(1, names.size()):
		var counter: Vector2i = session.skill_counters.get(names[i], Vector2i.ZERO)
		if counter.x < MAX_FAILURES and session.hero.skill(names[i]) < MAX_VALUE \
				and counter.y < Database.talent(names[i]).max_increase_per_level * session.levels:
			return true
	return false


func _spell_open(session: Session) -> bool:
	for spell in Database.spells():
		var counter: Vector2i = session.spell_counters.get(spell.spell_name, Vector2i.ZERO)
		if counter.x < MAX_FAILURES and session.hero.spell_value(spell.spell_name) < MAX_VALUE \
				and counter.y < spell_limit(session.hero, spell) * session.levels:
			return true
	return false


## Talentnamen nach Engine-Index (0–51)
func _skill_names() -> Array[String]:
	var names: Array[String] = []
	for category in Talent.Category.values():
		for talent in Database.talents(category):
			names.append(talent.talent_name)
	return names


func _spells(numbers: PackedInt32Array) -> Array:
	var result := []
	for number in numbers:
		var spell := Database.spell_by_number(number)
		if spell != null:
			result.append(spell)
	return result


## Steigerungswurf: unter Wert 11 der niedrige (2–12), sonst der hohe (3–18); gleichverteilt wie im Original oder
## nach Regelwerk 2W6 bzw. 3W6 (A33)
func _roll(value: int, what := Dice.UNLOGGED) -> int:
	dice.about(what)
	if Settings.rules.increase_roll_uniform:
		return dice.between(2, 12) if value < LOW_VALUE else dice.between(3, MAX_VALUE)
	return dice.sum(2, 6) if value < LOW_VALUE else dice.sum(3, 6)


## A43 modern (Forum B-50): Verteilt der Computer, geht ein neuer Kampftalentpunkt bei geradem Wert auf die Parade (bei
## ungeradem bleibt er auf der Attacke, wie `_raise` ihn legt). Beim eigenen Steigern fragt der Charakterbildschirm.
func _alternate_weapon_point(hero: Hero, skill_name: String) -> void:
	if Settings.rules.level_up_always_attack or skill_name not in Hero.WEAPON_TYPE_NAMES:
		return
	if int(hero.skills.get(skill_name, 0)) % 2 == 0:
		GameState.rules.creation.shift_weapon_point(hero, Hero.WEAPON_TYPE_NAMES.find(skill_name) as Hero.WeaponType, false)


## +1; ein Kampftalent geht dabei auf die Attacke (AT + ⌈n/2⌉, PA + ⌊n/2⌋, bei n = 1 also
## immer AT – A43, Forum B-50)
func _raise(hero: Hero, key: String, is_skill: bool) -> void:
	if not is_skill:
		hero.spells[key] = hero.spells.get(key, 0) + 1
		return
	hero.skills[key] = hero.skills.get(key, 0) + 1
	if key in Hero.WEAPON_TYPE_NAMES:
		hero.attack_values[key] = hero.attack_values.get(key, 0) + 1


## Ab LE 5 wacht ein Bewusstloser auf
func _gain_life(hero: Hero, amount: int) -> void:
	if hero.dead or amount <= 0:
		return
	hero.max_life += amount
	hero.life = mini(hero.life + amount, hero.max_life)
	if hero.life > 4 and hero.unconscious:
		hero.unconscious = false


func _gain_astral(hero: Hero, amount: int) -> void:
	if hero.dead or amount <= 0 or not hero.is_spellcaster():
		return
	hero.max_astral += amount
	hero.astral_energy = mini(hero.astral_energy + amount, hero.max_astral)


func _any_below_max(values: Array) -> bool:
	return values.any(func(value: int) -> bool: return value < MAX_VALUE)


## Vorzugsliste durchlaufen, je erlaubtem Eintrag mit 75 %; wiederholen, bis einer genommen ist
func _choose(preference: PackedStringArray, allowed: PackedStringArray) -> String:
	if allowed.is_empty():
		return ""
	while true:
		for abbr in preference:
			if abbr in allowed and dice.about(Dice.UNLOGGED).roll(100) < PREFERENCE_CHANCE:
				return abbr
	return ""


func max_failures() -> int:
	return MAX_FAILURES


func max_value() -> int:
	return MAX_VALUE
