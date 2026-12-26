class_name HeroCreation
extends RefCounted
## Ein Held in der Charaktererschaffung (G13.1): verbindet den Helden mit der Sitzung der Regeln
## (`GameState.rules.creation`, `CreationRules.Session`) und hält den Zwischenstand in `Hero.creation`, damit sich
## halbfertige Helden als `.d2c` sichern und weiter bearbeiten lassen. Die Oberfläche (`CharacterGeneration`) fragt
## nur hier; die Regeln selbst stehen in `CreationDSA2`.
##
## Zwischenstand (`Hero.creation`, leer = fertig):
## - `rolled`: Eigenschaften gewürfelt
## - `marks`: Richtung je Eigenschaft aus „Werte ändern“ (+1/−1)
## - `base`: gute und schlechte Eigenschaften vor der Klassenwahl (eine neue Wahl beginnt wieder dort, damit z. B. der
##   Bonus des Schutzgotts nicht doppelt zählt)
## - `skill_counters`, `spell_counters`: je Talent/Zauber [Fehlversuche, Steigerungen]
## - `weapons_done`: Kampfwerte (AT/PA) angesehen und bestätigt
## - `free_points`: Vorrat der freien Verteilung (A34 aus), muss vor der Klassenwahl 0 sein
## - `lowered_negatives`: schlechte Eigenschaften, mit freien Punkten gesenkt (Punkte je Kürzel)
## - `raised_negatives`: schlechte Eigenschaften, gehoben für Punkte im Vorrat (je zwei ein Punkt)
## - `transfer_left`: Versuche, die noch zwischen Talenten und Zaubern wechseln dürfen (Fortgeschrittene)
## - `astral_offer`: der Magier darf noch einmal 10 Zauberversuche in AE tauschen (Fortgeschrittene)

const ROLLED := "rolled"

var hero: Hero
var session: CreationRules.Session


func _init(creation_hero: Hero) -> void:
	hero = creation_hero
	session = CreationRules.Session.new(hero)
	if hero.creation.is_empty():
		return
	session.marks = (hero.creation.get("marks", {}) as Dictionary).duplicate()
	session.skill_counters = _counters_from(hero.creation.get("skill_counters", {}))
	session.spell_counters = _counters_from(hero.creation.get("spell_counters", {}))
	session.free_points = int(hero.creation.get("free_points", 0))
	session.lowered_negatives = (hero.creation.get("lowered_negatives", {}) as Dictionary).duplicate()
	session.raised_negatives = (hero.creation.get("raised_negatives", {}) as Dictionary).duplicate()


## Ein ganz neuer Held (Stufe 1, ohne Klasse), noch nicht gewürfelt
static func new_hero() -> HeroCreation:
	var fresh := Hero.new()
	fresh.level = 1
	fresh.hero_class = Hero.HeroClass.NONE
	fresh.creation = {ROLLED: false}
	for abbr in Character.ATTRIBUTES:
		fresh.attributes[abbr] = 0
		fresh.attribute_mods[abbr] = 0
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		fresh.negative_attributes[abbr] = 0
		fresh.negative_attribute_mods[abbr] = 0
	return HeroCreation.new(fresh)


func rules() -> CreationRules:
	return GameState.rules.creation


## --- Zustand ---------------------------------------------------------------------------------------

func is_finished() -> bool:
	return hero.creation.is_empty()


func rolled() -> bool:
	return is_finished() or bool(hero.creation.get(ROLLED, false))


func has_class() -> bool:
	return hero.hero_class != Hero.HeroClass.NONE


## Die Klassen, die die Werte erlauben
func allowed_classes() -> Array[Hero.HeroClass]:
	return rules().allowed_classes(hero) if rolled() else ([] as Array[Hero.HeroClass])


## Verteilt der Computer (Spielmodus Anfänger)? Dann sind Talente, Zauber und Kampfwerte mit der Klasse erledigt.
func automatic() -> bool:
	return rules().distributes_automatically()


func skills_done() -> bool:
	return is_finished() or has_class() and (automatic() or not _can_spend(true))


func spells_done() -> bool:
	return is_finished() or has_class() and (not hero.is_spellcaster() or automatic() or not _can_spend(false))


func weapons_done() -> bool:
	return is_finished() or has_class() and (automatic() or bool(hero.creation.get("weapons_done", false)))


func attributes_done() -> bool:
	return rolled() and has_class()


## Noch Versuche übrig, die irgendwo hin können?
func _can_spend(is_skill: bool) -> bool:
	if (hero.skill_increases if is_skill else hero.spell_increases) <= 0:
		return false
	var keys: Array = hero.skills.keys() if is_skill else hero.spells.keys()
	for key: String in keys:
		if can_increase(key, is_skill):
			return true
	return false


## Was noch fehlt, als Liste kurzer Texte (leer = fertig zum Abschluss)
func missing() -> PackedStringArray:
	var result := PackedStringArray()
	if hero.character_name.strip_edges().is_empty():
		result.append(I18n.t("Name"))
	if hero.portrait_source.is_empty() and hero.portrait == null:
		result.append(I18n.t("Portrait"))
	if not rolled():
		result.append(I18n.t("Eigenschaften (noch nicht gewürfelt)"))
		return result
	if free_points() > 0:
		result.append(I18n.t("Eigenschaften (%d Punkte zu verteilen)") % free_points())
	if not has_class():
		result.append(I18n.t("Klasse"))
		return result
	if hero.deity == Hero.Deity.NONE:
		result.append(I18n.t("Schutzgott"))
	if not weapons_done():
		result.append(I18n.t("Kampfwerte (AT/PA)"))
	if not skills_done():
		result.append(I18n.t("Talente (%d Steigerungsversuche übrig)") % hero.skill_increases)
	if not spells_done():
		result.append(I18n.t("Zauber (%d Steigerungsversuche übrig)") % hero.spell_increases)
	return result


## Fehlen noch Werte (alles außer Name und Portrait)?
func values_missing() -> bool:
	return not (attributes_done() and weapons_done() and skills_done() and spells_done()
		and hero.deity != Hero.Deity.NONE)


## --- Würfeln -----------------------------------------------------------------------------------------

## Alles zurück auf „nicht gewürfelt“ (Name, Geschlecht und Portrait bleiben)
func reset() -> void:
	var kept_name := hero.character_name
	hero.hero_class = Hero.HeroClass.NONE
	hero.deity = Hero.Deity.NONE
	hero.skills.clear()
	hero.spells.clear()
	hero.attack_values.clear()
	hero.parry_values.clear()
	hero.skill_increases = 0
	hero.spell_increases = 0
	hero.max_life = 0
	hero.life = 0
	hero.max_astral = 0
	hero.astral_energy = 0
	hero.height_cm = 0
	hero.body_weight_ounces = 0
	hero.money_heller = 0
	hero.magic_school = 0
	hero.staff_spell = 0
	hero.magic_resistance = 0
	for abbr in Character.ATTRIBUTES:
		hero.attributes[abbr] = 0
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		hero.negative_attributes[abbr] = 0
	session.marks.clear()
	session.free_points = 0
	session.lowered_negatives.clear()
	session.raised_negatives.clear()
	session.skill_counters.clear()
	session.spell_counters.clear()
	hero.character_name = kept_name
	hero.creation = {ROLLED: false}
	rules().begin(hero)


## Freie Verteilung (A29 aus): alle 14 Würfe auf einmal, der Reihe nach auf die Eigenschaften
func roll_all() -> void:
	reset()
	for abbr in Character.ATTRIBUTES:
		rules().set_attribute(session, abbr, rules().roll_attribute())
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		rules().set_attribute(session, abbr, rules().roll_negative())
	hero.creation[ROLLED] = true
	save_state()


## Zuordnung wie im Original (A29 an): ein Wurf auf eine noch freie Eigenschaft; nach dem letzten gilt der Held als
## gewürfelt
func assign_roll(abbr: String, value: int) -> void:
	rules().set_attribute(session, abbr, value)
	var all_set := true
	for key in Character.ATTRIBUTES:
		all_set = all_set and hero.base_attribute(key) > 0
	for key in Hero.NEGATIVE_ATTRIBUTES:
		all_set = all_set and hero.negative_attributes.get(key, 0) > 0
	hero.creation[ROLLED] = all_set
	save_state()


## Zwei Werte derselben Art tauschen (freie Verteilung); nur ohne Klasse
func swap(first: String, second: String) -> bool:
	if has_class() or first == second:
		return false
	var negative := first in Hero.NEGATIVE_ATTRIBUTES
	if negative != (second in Hero.NEGATIVE_ATTRIBUTES):
		return false
	var table: Dictionary = hero.negative_attributes if negative else hero.attributes
	var value: int = table[first]
	table[first] = table[second]
	table[second] = value
	# „Werte ändern“ hängt an den Eigenschaften, nicht an den Zahlen: die Markierungen wandern mit
	var mark_first: int = session.marks.get(first, 0)
	var mark_second: int = session.marks.get(second, 0)
	session.marks.erase(first)
	session.marks.erase(second)
	if mark_second != 0:
		session.marks[first] = mark_second
	if mark_first != 0:
		session.marks[second] = mark_first
	# ebenso die mit freien Punkten gesenkten bzw. für den Vorrat gehobenen schlechten Eigenschaften
	for counts: Dictionary in [session.lowered_negatives, session.raised_negatives]:
		var count_first: int = counts.get(first, 0)
		var count_second: int = counts.get(second, 0)
		counts.erase(first)
		counts.erase(second)
		if count_second > 0:
			counts[first] = count_second
		if count_first > 0:
			counts[second] = count_first
	save_state()
	return true


func can_change_attribute(abbr: String, raise: bool) -> bool:
	return rolled() and not has_class() and rules().can_change_attribute(session, abbr, raise)


## „Werte ändern“: gute Eigenschaft ±1, zwei schlechte im Ausgleich
func change_attribute(abbr: String, raise: bool, negatives: PackedStringArray) -> bool:
	if has_class():
		return false
	var done := rules().change_attribute(session, abbr, raise, negatives)
	save_state()
	return done


## Freie Verteilung (A34 aus): noch zu verteilende Punkte
func free_points() -> int:
	return session.free_points


## Ein halber Punkt wartet: eine schlechte Eigenschaft ist für den Vorrat gehoben (die zweite fehlt noch) bzw. ein Punkt
## hat erst eine schlechte gesenkt (eine zweite geht noch)
func half_point() -> bool:
	return session.raised_total() % 2 == 1 or session.lowered_total() % 2 == 1


## Plus/Minus an einer guten Eigenschaft: frei (Vorrat) oder – nur heben – wie im Original gegen zwei schlechte
func can_free_change(abbr: String, raise: bool) -> bool:
	return rolled() and not has_class() and rules().can_free_change(session, abbr, raise)


func free_change(abbr: String, raise: bool) -> bool:
	if has_class():
		return false
	var done := rules().free_change(session, abbr, raise)
	save_state()
	return done


## Schlechte Eigenschaften, die einen Punkt aufnehmen (heben) bzw. abgeben (senken) können
func changeable_negatives(raise: bool) -> PackedStringArray:
	var result := PackedStringArray()
	for abbr in Hero.NEGATIVE_ATTRIBUTES:
		var value: int = hero.negative_attributes.get(abbr, 0)
		var mark: int = session.marks.get(abbr, 0)
		if mark == (-1 if raise else 1):
			continue
		var limits: Vector2i = GameState.rules.creation.bad_limits()
		if value != (limits.y if raise else limits.x):
			result.append(abbr)
	return result


## --- Klasse ------------------------------------------------------------------------------------------

## Klasse festlegen (Magier mit Schule); eine frühere Wahl wird vorher zurückgenommen
func set_class(hero_class: Hero.HeroClass, school := 0) -> void:
	_restore_base()
	hero.creation["base"] = {"attributes": hero.attributes.duplicate(), "negative": hero.negative_attributes.duplicate()}
	session.skill_counters.clear()
	session.spell_counters.clear()
	rules().set_class(session, hero_class, school)
	hero.creation["weapons_done"] = false
	hero.creation["transfer_left"] = rules().transferable_increases(session)
	hero.creation["astral_offer"] = rules().can_trade_for_astral(session)
	save_state()


## „Typus frei wählen“ (Zufallsheld): ohne Würfeln, die Eigenschaften setzt der Computer passend zur Klasse
## (schlechter als meist beim Würfeln), dann wie `set_class`
func random_hero(hero_class: Hero.HeroClass, school := 0) -> void:
	reset()
	rules().random_attributes(session, hero_class)
	hero.creation[ROLLED] = true
	set_class(hero_class, school)


## Klasse zurücknehmen (die Werte gelten wieder wie gewürfelt)
func clear_class() -> void:
	if not has_class():
		return
	_restore_base()
	var kept_name := hero.character_name
	var attributes := hero.attributes.duplicate()
	var negatives := hero.negative_attributes.duplicate()
	var marks := session.marks.duplicate()
	reset()
	hero.character_name = kept_name
	hero.attributes.assign(attributes)
	hero.negative_attributes.assign(negatives)
	session.marks = marks
	hero.creation[ROLLED] = true
	save_state()


func _restore_base() -> void:
	var base: Variant = hero.creation.get("base")
	if base is Dictionary:
		for abbr: String in base.get("attributes", {}):
			hero.attributes[abbr] = int(base.attributes[abbr])
		for abbr: String in base.get("negative", {}):
			hero.negative_attributes[abbr] = int(base.negative[abbr])
		hero.creation.erase("base")


## --- Steigern ----------------------------------------------------------------------------------------

func limit(key: String, is_skill: bool) -> int:
	if is_skill:
		var talent := Database.talent(key)
		return talent.max_increase_per_level if talent != null else 0
	return GameState.rules.advancement.spell_limit(hero, Database.spell(key))


## Kann der Eintrag gerade einen Versuch bekommen? (Versuche übrig, nicht gesperrt, unter 18; Anfänger: nie)
func can_increase(key: String, is_skill: bool) -> bool:
	if not has_class() or is_finished() or automatic():
		return false
	if not is_skill and not hero.is_spellcaster():
		return false
	if (hero.skill_increases if is_skill else hero.spell_increases) <= 0:
		return false
	var counters := session.skill_counters if is_skill else session.spell_counters
	var counter: Vector2i = counters.get(key, Vector2i.ZERO)
	var value: int = hero.skills.get(key, 0) if is_skill else hero.spells.get(key, 0)
	var advancement := GameState.rules.advancement
	return counter.x < advancement.max_failures() and counter.y < limit(key, is_skill) and value < advancement.max_value()


## Ein gelungener Punkt in einer Nahkampfwaffe wird offen („Übrig“) und vom Spieler auf AT/PA verteilt
func increase(key: String, is_skill: bool) -> AdvancementRules.Result:
	var result := rules().increase_skill(session, key) if is_skill else rules().increase_spell(session, key)
	if result == AdvancementRules.Result.INCREASED and is_skill and key in Hero.WEAPON_TYPE_NAMES:
		rules().open_weapon_point(hero, Hero.WEAPON_TYPE_NAMES.find(key) as Hero.WeaponType)
	save_state()
	return result


## Fehlversuche hintereinander eines Eintrags
func failures(key: String, is_skill: bool) -> int:
	var counters := session.skill_counters if is_skill else session.spell_counters
	return (counters.get(key, Vector2i.ZERO) as Vector2i).x


## Computerverteilung nur der Talente bzw. nur der Zauber (Knopf „Computer verteilt“)
func distribute(is_skill: bool) -> void:
	var creation := rules() as CreationDSA2
	if creation == null:
		return
	if is_skill:
		creation.distribute_skills(session)
	else:
		creation.distribute_spells(session)
	save_state()


## Alle übrigen Versuche verteilen (Schritt für Schritt, „Ja, verteilen und weiter“): die Liste der Klasse, solange sie etwas
## bringt, danach der jeweils höchste noch steigerbare Wert
func distribute_all(is_skill: bool) -> void:
	var left := -1
	while _can_spend(is_skill) and left != _attempts(is_skill):
		left = _attempts(is_skill)
		distribute(is_skill)
	while _can_spend(is_skill):
		var values := hero.skills if is_skill else hero.spells
		var best := ""
		for key: String in values:
			if can_increase(key, is_skill) and (best.is_empty() or values[key] > values[best]):
				best = key
		increase(best, is_skill)


func _attempts(is_skill: bool) -> int:
	return hero.skill_increases if is_skill else hero.spell_increases


## AT/PA eines Kampftalents verschieben
func shift_weapon_point(type_name: String, to_attack: bool) -> bool:
	var type := Hero.WEAPON_TYPE_NAMES.find(type_name)
	if type < 0:
		return false
	var done := rules().shift_weapon_point(hero, type as Hero.WeaponType, to_attack)
	save_state()
	return done


## „Computer verteilt“ auf der Kampfseite: die offenen AT/PA-Punkte
func assign_open_weapon_points() -> void:
	rules().assign_open_weapon_points(hero)
	save_state()


func confirm_weapons() -> void:
	hero.creation["weapons_done"] = true
	save_state()


func transfer_left() -> int:
	return int(hero.creation.get("transfer_left", 0))


## Versuche zwischen Talenten und Zaubern verschieben: positiv Talent → Zauber, negativ umgekehrt
func transfer(amount: int) -> void:
	if amount == 0 or absi(amount) > transfer_left():
		return
	GameState.rules.advancement.transfer_increases(hero, amount)
	hero.creation["transfer_left"] = transfer_left() - absi(amount)
	save_state()


func astral_offer() -> bool:
	return bool(hero.creation.get("astral_offer", false)) and hero.spell_increases >= 10


## Magier, Fortgeschrittene (Text 62): 10 Zauberversuche gegen AE + W(3..8); liefert den Gewinn
func trade_for_astral() -> int:
	if not astral_offer():
		return 0
	var gain := GameState.rules.dice.about(Dice.UNLOGGED).between(3, 8)
	hero.spell_increases -= 10
	hero.max_astral += gain
	hero.astral_energy += gain
	hero.creation["astral_offer"] = false
	save_state()
	return gain


## --- Abschluss ---------------------------------------------------------------------------------------

## Erschaffung abschließen: Zwischenstand weg, Energie voll, Bewegung nach Last
func finish() -> void:
	hero.creation = {}
	# Kampffigur: die gewählte (`FigurePicker`), sonst nach Klasse und Geschlecht
	hero.figure = FigureCatalog.figure_of(hero)
	hero.life = hero.max_life
	hero.astral_energy = hero.max_astral
	hero.update_movement_points()


func save_state() -> void:
	if is_finished():
		return
	hero.creation["marks"] = session.marks.duplicate()
	hero.creation["free_points"] = session.free_points
	hero.creation["lowered_negatives"] = session.lowered_negatives.duplicate()
	hero.creation["raised_negatives"] = session.raised_negatives.duplicate()
	hero.creation["skill_counters"] = _counters_to(session.skill_counters)
	hero.creation["spell_counters"] = _counters_to(session.spell_counters)


static func _counters_to(counters: Dictionary) -> Dictionary:
	var result := {}
	for key: String in counters:
		var counter: Vector2i = counters[key]
		result[key] = [counter.x, counter.y]
	return result


static func _counters_from(data: Variant) -> Dictionary:
	var result := {}
	if data is Dictionary:
		for key: String in data:
			var pair: Variant = data[key]
			if pair is Array and pair.size() == 2:
				result[key] = Vector2i(int(pair[0]), int(pair[1]))
	return result
