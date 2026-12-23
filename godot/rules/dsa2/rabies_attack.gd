class_name RabiesAttack
extends RefCounted
## Tollwutanfall nach DSA2 (`docs/regeln/KRANKHEITEN.md` §8): Ein tollwütiger Held
## schlägt um sich, und die Gruppe wählt, wie sie eingreift. Ausgelöst von `ConditionsDSA2.daily`
## über `EventBus.rabies_attack`; spricht mit dem Spieler über `Ui` wie `HealingSkills`.
## Texte: POISON.LTX 23–35.
##
## - Allein (weniger als zwei handlungsfähige Helden in der Gruppe): nur die Meldung.
## - „Bewusstlos geschlagen“: der Kranke verliert die Hälfte seiner LE.
## - „Beruhigt“: jeder verfügbare Held der Gruppe (auch der Kranke) legt eine CH-Probe ab.
## - „Sanftmut“: ein Zauberkundiger mit mindestens 15 AE spricht den Spruch; gelingt er, kostet er
##   15 AE.
## Gelingt das Eingreifen, darf ein Held „Krankheit heilen“ versuchen (+10, ohne Erkennungsprobe).
## Sonst, und bei Abbruch, drischt der Kranke auf alle ein: jeder in der Gruppe, er selbst
## eingeschlossen, verliert 1W6+2 LE (ein Wurf für alle).

const TEXT_QUESTION := 23
const TEXT_KNOCK_OUT := 24
const TEXT_CALM := 25
const TEXT_SPELL := 26
const TEXT_KNOCKED_OUT := 27
const TEXT_WHO_HEALS := 28
const TEXT_CALMED := 29
const TEXT_NOT_CALMED := 30
const TEXT_WHO_CASTS := 31
const TEXT_SPELL_CALMS := 32
const TEXT_TOO_LITTLE_ASTRAL := 33
const TEXT_ALONE := 34
const TEXT_RAGES := 35

const CALM_ATTRIBUTE := "CH"
const SPELL := "Sanftmut"
const SPELL_COST := 15
const HEAL_HANDICAP := 10
const RAGE_DAMAGE_DICE := 1
const RAGE_DAMAGE_BONUS := 2



static func run(hero: Hero) -> void:
	var group := GameState.group_of(hero)
	var name := hero.character_name
	if group.filter(func(other: Hero) -> bool: return other != null and other.can_act()).size() < 2:
		await _say(_text(TEXT_ALONE) % name)
		return
	var pronoun := hero.accusative_pronoun()
	var choice: int = await _ui().choose(_text(TEXT_QUESTION) % [name, pronoun, pronoun],
		[_text(TEXT_KNOCK_OUT), _text(TEXT_CALM), _text(TEXT_SPELL)])
	var stopped := false
	match choice:
		0:
			var messages: Array[String] = []
			@warning_ignore("integer_division")
			GameState.rules.conditions.damage(hero, hero.life / 2, messages)
			for text in messages:
				await _say(text)
			await _say(_text(TEXT_KNOCKED_OUT) % name)
			stopped = true
		1:
			stopped = _calmed(group)
			await _say(_text(TEXT_CALMED if stopped else TEXT_NOT_CALMED) % name)
		2:
			stopped = await _sanftmut(hero, group)
	if not stopped:
		await _say(_text(TEXT_RAGES) % name)
		var damage := GameState.rules.dice.about(I18n.t("Schaden durch den Tollwütigen")).sum(RAGE_DAMAGE_DICE, 6, RAGE_DAMAGE_BONUS)
		var messages: Array[String] = []
		for other in group:
			if other != null:
				GameState.rules.conditions.damage(other, damage, messages)
		for text in messages:
			await _say(text)
		return
	var healer := await _choose(group, hero, TEXT_WHO_HEALS)
	if healer != null:
		await HealingSkills.heal_disease(healer, hero, HEAL_HANDICAP, true)


## „Beruhigt“: CH-Probe für jeden verfügbaren Helden. Das
## Original wertet verkehrt herum: beruhigt ist der Kranke, wenn mindestens einer die Probe nicht
## schafft (Regelvariante A14); richtig wäre, wenn alle sie schaffen.
static func _calmed(group: Array[Hero]) -> bool:
	var failed := 0
	for other in group:
		if other != null and other.is_available() \
				and GameState.rules.checks.attribute(other, CALM_ATTRIBUTE, 0) <= 0:
			failed += 1
	return failed > 0 if Settings.rules.rabies_calm_bug else failed == 0


## „Sanftmut“: wer spricht? Nur ein Zauberkundiger mit mindestens 15 AE; die AE kostet nur der
## gelungene Spruch
static func _sanftmut(hero: Hero, group: Array[Hero]) -> bool:
	var caster := await _choose(group, hero, TEXT_WHO_CASTS)
	if caster == null or not caster.is_spellcaster():
		return false
	if caster.astral_energy < SPELL_COST:
		await _say(_text(TEXT_TOO_LITTLE_ASTRAL) % caster.character_name)
		return false
	if GameState.rules.checks.spell(caster, Database.spell(SPELL)) <= 0:
		return false
	caster.change_astral(-SPELL_COST)
	await _say(_text(TEXT_SPELL_CALMS) % hero.character_name)
	return true


## Auswahl eines handlungsfähigen Helden der Gruppe außer dem Kranken; null = Abbruch
static func _choose(group: Array[Hero], hero: Hero, title: int) -> Hero:
	var candidates: Array[Hero] = []
	for other in group:
		if other != null and other != hero and other.can_act():
			candidates.append(other)
	var names: Array = candidates.map(func(other: Hero) -> String: return other.character_name)
	var index: int = await _ui().choose(_text(title), names)
	return candidates[index] if index >= 0 else null


static func _say(text: String) -> void:
	await _ui().message(text)


static func _text(index: int) -> String:
	return NltTexts.text("POISON", index)


## Rückfragen über die aktive Umsetzung (`Ui.dialogs`, G18.10)
static func _ui() -> Dialogs:
	return Ui.dialogs
