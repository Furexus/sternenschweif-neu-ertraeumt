class_name HealingSkills
extends RefCounted
## Die drei Heiltalente, angewandt ueber „Talent anwenden“ (Regeln:
## `docs/regeln/KRANKHEITEN.md` §9 „Durch Talent“). Jede Anwendung fragt erst nach dem Patienten
## (SPELLS 126, die Gruppe des Heilers ohne ihn selbst) und spricht dann mit dem Spieler ueber
## `Ui` wie das Original ueber Meldung, Ja/Nein-Frage und Zahleneingabe. Texte: SPELLS.LTX.
##
##     await HealingSkills.use(healer, HealingSkills.WOUNDS)

const POISON := "Gift heilen"        # Talent 44
const DISEASE := "Krankheit heilen"  # Talent 45
const WOUNDS := "Wunden heilen"      # Talent 46
## Immer im Menue „Welches Talent?“; die uebrigen Talente dort haengen vom Ort ab
## (Schaetzen, Akrobatik, Musizieren, ...) und sind noch nicht umgesetzt.
const ALWAYS_AVAILABLE: Array[String] = [POISON, DISEASE, WOUNDS]

## Sperre nach einem Heilversuch: 4 Stunden (0x5460 Ticks), bei Wunden 24 Stunden
const BLOCK_SECONDS := 4 * 3600
const WOUNDS_BLOCK_SECONDS := 24 * 3600
## A89 modern: Wunden heilen heilt TaW + W6
const WOUNDS_BONUS_DIE := 6
## Keine Regeneration nach misslungenem Wundenheilen: 24 Stunden
const REGENERATION_BLOCK_SECONDS := 24 * 3600
## Zeitbedarf: Krankheit untersuchen 5 Minuten (0x1C2 Ticks), Gift behandeln 20 Minuten (0x708)
const DISEASE_SECONDS := 5 * 60
const POISON_SECONDS := 20 * 60
## Alle Heilproben sind um 5 erleichtert, ausser der Gift-Erkennung
const EASE := 5
## Erschwernis je Krankheit und je Gift
const DISEASE_DIFFICULTY := {Hero.Disease.WOUND_FEVER: 6, Hero.Disease.NUMBSKULL: 4,
	Hero.Disease.BLUE_COUGH: 9, Hero.Disease.PARALYSIS: 8, Hero.Disease.BATTLEFIELD_FEVER: 8,
	Hero.Disease.FROSTBITE: 7, Hero.Disease.RABIES: 10}
const POISON_DIFFICULTY := {Hero.Poison.SHURIN: 6, Hero.Poison.ARAX: 5, Hero.Poison.FEAR: 4,
	Hero.Poison.SLEEP: 5, Hero.Poison.GOLD_PASTE: 5, Hero.Poison.TOADSTOOL: 4, Hero.Poison.LOTUS: 10,
	Hero.Poison.KUKRIS: 12, Hero.Poison.BANEDUST: 15}
## Kraeuter je Krankheit: das erste vorhandene aus der Liste,
## ein inneres Array heisst „alle zusammen“. Wundfieber und Blaue Keuche heilt kein Talent.
const HERBS := {
	Hero.Disease.NUMBSKULL: [123, 61, 267, 60, 309, 64, 124, 129, 125, 156, 130],
	Hero.Disease.PARALYSIS: [124],
	Hero.Disease.BATTLEFIELD_FEVER: [[130, 63]],
	Hero.Disease.FROSTBITE: [61, 267],
	Hero.Disease.RABIES: [130],
}
## Misslingt die erste Wundenprobe, entzuendet sich die Wunde mit 7 von 20 (35 %)
const WOUND_FEVER_CHANCE := 7
## A97 (SB-8): Anteil (%) der Wundfieber, bei denen stattdessen etwas in der Wunde steckt (Ereignis `gemein.Fremdkoerper`)
const FOREIGN_BODY_PERCENT := 20
const FOREIGN_BODY_FILE := "gemeinsam.devt"
const FOREIGN_BODY_EVENT := "gemein.Fremdkoerper"

const TEXT_HOPELESS := 42
const TEXT_NO_HERBS := 118
const TEXT_NO_HEALING_NEEDED := 123
const TEXT_WOUNDS_FAILED := 124
const TEXT_WOUND_FEVER := 125
const TEXT_WHOM := 126
const TEXT_NOT_POISONED := 127
const TEXT_POISON_UNKNOWN := 128
const TEXT_TOO_SOON := 129
const TEXT_HEALING_HURTS := 130
const TEXT_LIFE_GAINED := 131
const TEXT_HOW_MUCH_LIFE := 132
const TEXT_POISON_NOT_STOPPED := 133
const TEXT_POISON_STOPPED := 134
const TEXT_HELP_MORE := 135
const TEXT_DISEASE_STOPPED := 136
const TEXT_DISEASE_UNKNOWN := 137
const TEXT_NOT_ILL := 138
const TEXT_DIAGNOSIS := 160
const TEXT_NEEDS_HEALER := 255
const TEXT_PETRIFIED := 258
const GLOBL_DISEASE_NAMES := 43   # + Krankheit
const GLOBL_PLURAL_EN := 242      # „Lebenspunkt|en“
const GLOBL_PLURAL_E := 341       # „Schadenspunkt|e“



## Heiltalent `skill_name` anwenden: Patient waehlen, dann behandeln. `handicap` ist die
## zusaetzliche Erschwernis (vom Charakterbildschirm 0, vom Tollwutanfall +10).
static func use(healer: Hero, skill_name: String, handicap := 0) -> void:
	var donkey := DonkeyCare.donkey_of(healer) if skill_name == WOUNDS else null
	var patient := await choose_patient(healer, donkey)
	if patient == null:
		return
	if patient.has_meta(DonkeyCare.MARK):
		await DonkeyCare.heal_wounds(healer, donkey)
		return
	match skill_name:
		POISON:
			await cure_poison(healer, patient, handicap)
		DISEASE:
			await heal_disease(healer, patient, handicap)
		WOUNDS:
			await heal_wounds(healer, patient, handicap)


## „Wem soll geholfen werden?“ - die Gruppe des Heilers ohne ihn selbst, dazu `donkey` (als Stellvertreter); null = Abbruch
static func choose_patient(healer: Hero, donkey: PackDonkey = null) -> Hero:
	var candidates: Array[Hero] = []
	for hero in GameState.group_of(healer):
		if hero != null and hero != healer:
			candidates.append(hero)
	if donkey != null:
		candidates.append(DonkeyCare.patient(donkey))
	if candidates.is_empty():
		return null
	var names: Array = candidates.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int = await _ui().choose(_text(TEXT_WHOM), names)
	return candidates[index] if index >= 0 else null


## Gift heilen: Gift erkennen (Probe ohne Erleichterung, entfaellt, wenn es schon
## erkannt ist), 20 Minuten behandeln, Probe mit der Gifterschwernis; gelingt sie, ist das Gift
## gestoppt, und der Heiler darf noch LE heilen (Probe mit der gewuenschten Zahl als Erschwernis,
## misslungen kostet 3 LE).
static func cure_poison(healer: Hero, patient: Hero, handicap := 0) -> void:
	if not await _can_be_treated(patient):
		return
	var kind := patient.active_poison()
	if kind == 0:
		await _say(TEXT_NOT_POISONED, [patient.character_name])
		return
	if patient.heal_block_seconds > 0:
		await _say(TEXT_TOO_SOON, [patient.character_name])
		return
	patient.heal_block_seconds = BLOCK_SECONDS
	var entry: Affliction = patient.poisons[kind]
	if not entry.diagnosed and GameState.rules.checks.skill(healer, POISON, handicap) <= 0:
		await _say(TEXT_POISON_UNKNOWN, [healer.character_name, patient.genitive_name()])
		return
	World.clock.advance(POISON_SECONDS)
	entry.diagnosed = true
	if GameState.rules.checks.skill(healer, POISON, POISON_DIFFICULTY[kind] + handicap - EASE) <= 0:
		await _say(TEXT_POISON_NOT_STOPPED, [healer.character_name, patient.genitive_name()])
		return
	await _say(TEXT_POISON_STOPPED, [healer.character_name, patient.genitive_name()])
	GameState.rules.conditions.cure_poison(patient)
	if patient.missing_life() <= 0:
		return
	if not await _ui().confirm(_text(TEXT_HELP_MORE) % [healer.character_name, patient.character_name]):
		return
	# Das Original fragt so lange, bis eine Zahl kommt; Abbrechen geht nicht
	var wanted := -1
	while wanted < 0:
		wanted = await _ui().number(_text(TEXT_HOW_MUCH_LIFE), 1, patient.missing_life())
	if GameState.rules.checks.skill(healer, POISON, wanted + handicap - EASE) > 0:
		await _gain_life(healer, patient, wanted)
	else:
		await _hurt(patient)


## Krankheit heilen. `without_diagnosis`: nach einem Tollwutanfall
## (Kranker niedergeschlagen oder beruhigt) entfaellt die Erkennungsprobe. Liefert, ob die
## Krankheit gestoppt ist.
static func heal_disease(healer: Hero, patient: Hero, handicap := 0,
		without_diagnosis := false) -> bool:
	if not await _can_be_treated(patient):
		return false
	var kind := patient.active_disease()
	if kind == 0:
		await _say(TEXT_NOT_ILL, [patient.character_name, healer.character_name])
		return false
	if patient.heal_block_seconds > 0:
		await _say(TEXT_TOO_SOON, [patient.character_name])
		return false
	World.clock.advance(DISEASE_SECONDS)
	var entry: Affliction = patient.diseases[kind]
	if not without_diagnosis and not entry.diagnosed \
			and GameState.rules.checks.skill(healer, DISEASE, handicap - EASE) <= 0:
		await _say(TEXT_DISEASE_UNKNOWN, [healer.character_name, patient.character_name])
		return false
	entry.diagnosed = true
	await _say(TEXT_DIAGNOSIS, [_globl(GLOBL_DISEASE_NAMES + kind)])
	if not HERBS.has(kind):
		await _say(TEXT_NEEDS_HEALER, [patient.character_name])
		return false
	var herbs := find_herbs(healer, kind)
	if herbs.is_empty():
		await _say(TEXT_NO_HERBS, [healer.character_name])
		return false
	patient.heal_block_seconds = BLOCK_SECONDS
	var result := GameState.rules.checks.skill(healer, DISEASE, DISEASE_DIFFICULTY[kind] + handicap - EASE)
	if result <= 0:
		await _hurt(patient)
		return false
	var gained := mini(result, patient.missing_life())
	GameState.rules.conditions.heal(patient, gained)
	gained = maxi(gained, 1)
	await _say(TEXT_DISEASE_STOPPED, [healer.character_name, patient.genitive_name(),
		patient.dative_pronoun(), gained, _globl(GLOBL_PLURAL_EN) if gained > 1 else ""])
	GameState.rules.conditions.heal_disease(patient)
	for item_index in herbs:
		var slot := healer.slot_of(item_index)
		if not slot.is_empty():
			healer.remove_one(slot)
	return true


## Wunden heilen: nur Verletzten; zwei Proben (je um 5 erleichtert). Misslingt die erste,
## entzuendet sich die Wunde vielleicht (Wundfieber); misslingt die zweite, kostet es 3 LE und
## 24 Stunden keine Regeneration. Gelingen beide, heilt der Heiler LE in Hoehe seines TaW.
static func heal_wounds(healer: Hero, patient: Hero, handicap := 0) -> void:
	if not await _can_be_treated(patient):
		return
	if patient.missing_life() <= 0:
		await _say(TEXT_NO_HEALING_NEEDED, [patient.character_name])
		return
	if patient.heal_block_seconds > 0:
		await _say(TEXT_TOO_SOON, [patient.character_name])
		return
	patient.heal_block_seconds = WOUNDS_BLOCK_SECONDS
	if GameState.rules.checks.skill(healer, WOUNDS, handicap - EASE) <= 0:
		var limit := Difficulty.scaled(WOUND_FEVER_CHANCE, GameState.difficulty.disease_percent)
		if GameState.rules.dice.about(I18n.t("%s: Wundfieber nach misslungenem Wundenheilen") % patient.character_name, limit).between(1, 20) <= limit:
			# A97 modern (SB-8): zu 20 % steckt etwas in der Wunde – das Ereignis entscheidet über das Wundfieber
			if not Settings.rules.no_extra_probes and GameState.rules.dice.about(I18n.t("%s: Fremdkörper in der Wunde") % patient.character_name, FOREIGN_BODY_PERCENT).roll(100) <= FOREIGN_BODY_PERCENT:
				await EventBus.request(&"run_event", [EventCatalog.event_files().get(FOREIGN_BODY_FILE), FOREIGN_BODY_EVENT,
					patient])
				return
			await _say(TEXT_WOUND_FEVER, [healer.character_name, patient.character_name])
			GameState.rules.conditions.make_ill(patient, Hero.Disease.WOUND_FEVER)
		else:
			await _say(TEXT_WOUNDS_FAILED, [healer.character_name, patient.character_name])
		return
	if GameState.rules.checks.skill(healer, WOUNDS, handicap - EASE) <= 0:
		patient.regeneration_block_seconds = REGENERATION_BLOCK_SECONDS
		await _hurt(patient)
		return
	# A89 modern (Forum E-10): TaW + W6 statt nur TaW
	var bonus := 0 if Settings.rules.healing_arts_original else GameState.rules.dice.about(I18n.t("%s: zusätzlich geheilte LE") % patient.character_name).roll(WOUNDS_BONUS_DIE)
	await _gain_life(healer, patient, maxi(healer.skill(WOUNDS), 1) + bonus)


## Die Kraeuter, die `healer` fuer `kind` verbrauchen wuerde (Gegenstandsnummern), leer = keine
static func find_herbs(healer: Hero, kind: Hero.Disease) -> Array[int]:
	for choice in HERBS.get(kind, []):
		var needed: Array[int] = []
		needed.assign(choice if choice is Array else [choice])
		if needed.all(func(index: int) -> bool: return not healer.slot_of(index).is_empty()):
			return needed
	return []


## Versteinerte (SPELLS 258) und Tote (42) behandelt niemand
static func _can_be_treated(patient: Hero) -> bool:
	if patient.petrified:
		await _say(TEXT_PETRIFIED, [patient.character_name])
		return false
	if patient.dead:
		await _say(TEXT_HOPELESS, [patient.character_name])
		return false
	return true


## LE heilen (hoechstens, was fehlt, im Text mindestens 1), SPELLS 131
static func _gain_life(healer: Hero, patient: Hero, wanted: int) -> void:
	var gained := mini(wanted, patient.missing_life())
	GameState.rules.conditions.heal(patient, gained)
	gained = maxi(gained, 1)
	await _say(TEXT_LIFE_GAINED, [healer.character_name, patient.character_name, gained,
		_globl(GLOBL_PLURAL_EN) if gained > 1 else ""])


## Misslungene Heilung: 3 LE Schaden, hoechstens bis 1 LE uebrig bleibt (SPELLS 130)
static func _hurt(patient: Hero) -> void:
	var damage := mini(3, patient.life - 1)
	var messages: Array[String] = []
	GameState.rules.conditions.damage(patient, damage, messages)
	await _say(TEXT_HEALING_HURTS, [patient.character_name, damage,
		_globl(GLOBL_PLURAL_E) if damage > 1 else ""])


## Erster Platz (Koerper, dann Rucksack) mit Gegenstand `item_index`
static func _say(index: int, args: Array) -> void:
	await _ui().message(_text(index) % args)


static func _text(index: int) -> String:
	return NltTexts.text("SPELLS", index)


static func _globl(index: int) -> String:
	return NltTexts.text("GLOBLTXT", index)


## Rückfragen über die aktive Umsetzung (`Ui.dialogs`, G18.10)
static func _ui() -> Dialogs:
	return Ui.dialogs
