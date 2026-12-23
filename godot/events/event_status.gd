class_name EventStatus
extends RefCounted
## Zustände der Helden in Ereignissen (`vocab/dsa/party.json`, „statuses“): Zustände am Helden,
## Krankheiten (`Hero.Disease`) und Gifte (`Hero.Poison`) über `GameState.rules.conditions`.
## Die Sonderzustände der Dungeons (`SPECIAL`: rußig, Pelz an den Händen, Spinnenschutz, geblendet,
## verängstigt) stehen in `Hero.event_states`; der Pelz hat Stufen (1–5 brennend, 6 harmlos, 255 geheilt).

const DISEASES := {"wound_fever": Hero.Disease.WOUND_FEVER, "numbskull": Hero.Disease.NUMBSKULL,
	"blue_cough": Hero.Disease.BLUE_COUGH, "paralysis": Hero.Disease.PARALYSIS,
	"battlefield_fever": Hero.Disease.BATTLEFIELD_FEVER, "frostbite": Hero.Disease.FROSTBITE,
	"rabies": Hero.Disease.RABIES}
const POISONS := {"shurin_poison": Hero.Poison.SHURIN, "arax_poison": Hero.Poison.ARAX,
	"fear_poison": Hero.Poison.FEAR, "sleep_poison": Hero.Poison.SLEEP, "gold_glue": Hero.Poison.GOLD_PASTE,
	"toadstool_poison": Hero.Poison.TOADSTOOL, "lotus_poison": Hero.Poison.LOTUS, "kukris": Hero.Poison.KUKRIS,
	"bane_dust": Hero.Poison.BANEDUST}
## G21.1 (A72, Forum B-17): `rondra_loan` = Leihgabe der Rondra nach der Warnung in A0, `dishonourable` = danach mit
## Waffengift oder gegen einen Fliehenden gekämpft (`CombatDSA2.note_dishonour`); A97: `restless` = die nächste Nacht erholt
## nur halb (`RestDSA2.sleep`)
const SPECIAL: PackedStringArray = ["sooty", "fur", "spider_ward", "blinded", "frightened", "rondra_loan", "dishonourable",
	"restless"]
## Pelz an den Händen: geheilt und immun (Original 0xff), harmlos (linke Wand)
const FUR_HEALED := 255
const FUR_HARMLESS := 6
## Zauberzustände (`Hero.spell_states`): In See und Fluss, Feuerbann, unsichtbar, über Eis, Licht
const SPELL_STATES := {"water_breathing": TimedEffect.Kind.WATER_BREATHING, "fire_ward": TimedEffect.Kind.FIRE_WARD,
	"invisible": TimedEffect.Kind.INVISIBLE, "ice_walk": TimedEffect.Kind.ICE_WALK, "light": TimedEffect.Kind.LIGHT}
## „Getarnt“: unsichtbar (Visibili), Harmlose Gestalt oder Adler/Wolf – so
## erkennen Wachen und Schmiedin den Helden nicht (FK1)
const DISGUISED := "disguised"
const DISGUISES: Array[TimedEffect.Kind] = [TimedEffect.Kind.INVISIBLE, TimedEffect.Kind.CHILD_FORM,
	TimedEffect.Kind.DOG_FORM]
## Zustände, die ein Feld des Helden sind
const FIELDS: PackedStringArray = ["unconscious", "asleep", "petrified", "cursed", "drunk", "dead"]


static func has(runner: EventRunner, hero: Hero, status: String) -> bool:
	if status in FIELDS:
		return hero.get(status)
	if DISEASES.has(status):
		return hero.active_disease() == DISEASES[status]
	if POISONS.has(status):
		return hero.active_poison() == POISONS[status]
	if status in SPECIAL:
		var value: int = hero.event_states.get(StringName(status), 0)
		return value > 0 and not (status == "fur" and value == FUR_HEALED)
	if SPELL_STATES.has(status):
		return hero.has_spell_state(SPELL_STATES[status])
	if status == DISGUISED:
		return disguised(hero)
	runner.note("unbekannter Zustand %s" % status)
	return false


## Getarnt: unsichtbar, Harmlose Gestalt oder Adler/Wolf
static func disguised(hero: Hero) -> bool:
	return DISGUISES.any(func(kind: TimedEffect.Kind) -> bool: return hero.has_spell_state(kind))


static func add(runner: EventRunner, hero: Hero, status: String) -> void:
	var conditions := GameState.rules.conditions
	if DISEASES.has(status):
		conditions.make_ill(hero, DISEASES[status])
	elif POISONS.has(status):
		conditions.poison(hero, POISONS[status])
	elif status == "drunk":
		conditions.get_drunk(hero)
	elif status in FIELDS:
		hero.set(status, true)
	elif status in SPECIAL:
		if status != "fur" or hero.event_states.get(&"fur", 0) != FUR_HEALED:
			hero.event_states[StringName(status)] = maxi(hero.event_states.get(StringName(status), 0), 1)
	else:
		runner.note("unbekannter Zustand %s" % status)


static func remove(runner: EventRunner, hero: Hero, status: String) -> void:
	var conditions := GameState.rules.conditions
	if DISEASES.has(status):
		if hero.active_disease() == DISEASES[status]:
			conditions.heal_disease(hero)
	elif POISONS.has(status):
		if hero.active_poison() == POISONS[status]:
			conditions.cure_poison(hero)
	elif status == "drunk":
		conditions.sober_up(hero)
	elif status in FIELDS:
		hero.set(status, false)
	elif status in SPECIAL:
		hero.event_states.erase(StringName(status))
	else:
		runner.note("unbekannter Zustand %s" % status)
