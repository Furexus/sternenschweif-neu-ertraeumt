class_name CombatMagicDSA2
extends CombatMagic
## Zauber im Kampf nach DSA2 (docs/regeln/KAMPF.md 14; G18.6, Scheibe 4 – vorher `FightMagic` im Kampfordner):
## Spruchliste, Zielprüfung, Vorab-Probe (3W20), AE nach dem Ergebnisschema und die Wirkung je Spruch. Die Darstellung
## (Zauberfolge, Stern-Projektil, Magie-Treffer, Würfelfenster) steht in `FightMagicView` (`view`), gewürfelt wird mit
## `GameState.rules.dice` (`dice`).
##
## Wirkung: `_handlers[Nummer]` bekommt den Zauberkontext und liefert das Ergebnis wie das
## Original (Kontext +8, Konstanten in `CombatMagic`): −1 gelungen (volle Kosten), > 0 gelungen mit genau so
## vielen AE, −2 misslungen (halbe Kosten), 0 misslungen ohne AE, −4 Abbruch ohne AE.

## BP-Kosten des Zauberns (KAMPF.md 9.2)
const CAST_BP := 5
## Gegenstände: Hexenbesen (Radau)
const WITCH_BROOM := 140
## Arkandor: jede Probe gegen ihn +5 (14.1)
const ARKANDOR := 51
## Sprüche, die im Endkampf 0x493 gegen Arkandor oder auf den Zaubernden selbst versagen (Ergebnis −2, SPELLS 263 „Kinderzauber“; KAMPF.md 14.1)
const DRAGON_CHILD_SPELLS: Array[int] = [6, 7, 8, 9, 10, 12, 16, 17, 18, 21, 24, 40, 54, 72, 73]
const SPELLS_CHILD_SPELL := 263
## Meldungen aus SPELLS.LTX: kein Tier, Werte (Eigenschaften), Mehrzahl „n“, magische Wesen immun,
## Beherrschung prallt ab, Skelett immun
const SPELLS_NO_ANIMAL := 11
const SPELLS_PROPERTIES := 25
const SPELLS_PLURAL := 26
const SPELLS_MAGICAL_IMMUNE := 43
const SPELLS_BOUNCES := 145
const SPELLS_SKELETON := 184
## weitere Meldungen: nicht vergiftet; Hexenspeichel nicht auf sich selbst
const SPELLS_NOT_POISONED := 21
const SPELLS_POISON_CURED := 22
## Quelle der RS-Boni aus Armatrutz (Zauber, Stirnreif, Monster), damit ein neuer den alten ersetzen kann (A69)
const ARMATRUTZ := &"armatrutz"
## Armatrutz aus dem Stirnreif: 5 Punkte
const ITEM_ARMOUR := 5
## FIGHT.LTX: Nachzügler „Folgende Gegner sind auf dem Weg …“, keine mehr, „%d %s“, „,“, „ und“
const FIGHT_ON_THE_WAY := 66
const FIGHT_NO_MORE_ENEMIES := 67
const FIGHT_COUNT_NAME := 68
const FIGHT_COMMA := 69
const FIGHT_AND := 70
const SPELLS_NO_SELF_SALIVA := 20
## Hexenknoten: FIGHTOBJ 91
const WITCH_KNOT_OBJECT := 91
## Beschwörungen (KAMPF.md 14.4): Heshthot (Monster 4 bzw. 17), Zant (80), Feuergeist (82), Zombie (16);
## alle brauchen mindestens 13 AE
const HESHTHOT: Array[int] = [4, 17]
const ZANT := 80
const FIRE_SPIRIT := 82
const ZOMBIE := 16
const SUMMON_MIN_AE := 13
const ELEMENTAL_COST := 18
## Die Gegnertabelle fasst 20 Blätter; ist sie voll, ist die Beschwörung
## verboten (KAMPF.md 14.4: der „Ort 0x14“ war diese Zahl, kein Ort)
const MAX_ENEMY_SLOTS := 20
const SPELLS_ELEMENTAL_TOO_WEAK := 253
const SPELLS_NOT_ON_SELF := 112
const SPELLS_NO_WEAPON := 89
const SPELLS_WEAPON_ALREADY_BROKEN := 90
const SPELLS_BARE_HANDS := 91
const SPELLS_WEAPON_BROKEN := 92
## Ecliptifactus: „Leider zu wenig Astralenergie.“, „%s Schatten wird lebendig …“
const SPELLS_TOO_LITTLE_AE := 140
const SPELLS_ECLIPTIFACTUS := 88
## Ecliptifactus: Grundkosten und AE je Kampfrunde, in beiden Fassungen (Nutzerwunsch 22.12.2026)
const ECLIPSE_COST := 5
const ECLIPSE_ROUND_COST := 2
const SPELLS_ARCHDEMON := 254
## „… bereits zweifach verdoppelt“, „Ohne Hexenbesen …“, schon ein Feuerbann, Gefangener des Drachen, schon gesteigert,
## kein Verwandlungszauber
const SPELLS_ALREADY_DOUBLED := 214
const SPELLS_NO_BROOM := 217
const SPELLS_ALREADY_FIRE_WARD := 220
const SPELLS_DRAGON_PRISONER := 264
const SPELLS_ALREADY_RAISED := 113
const GLOBL_ATTRIBUTE_NAMES := 308
const SPELLS_NO_TRANSFORMATION := 5
const SPELLS_NOT_PETRIFIED := 4
## Der Böse Blick legt die Attacken je Runde auf 2 fest; Quelle der Werteänderung
const EVIL_EYE_ATTACKS := 2
const EVIL_EYE := &"evil_eye"
## Kosten von „Verwandlung beenden“: W10 mal 5; Monster zahlen 2 AE, wenn es nichts zu lösen gibt
const TRANSFORMATION_FACTOR := 5
const MONSTER_NOTHING_COST := 2
## Balsam kostet mindestens 7 AE
const BALSAM_MIN := 7
## Schutz gegen Monsterzauber: Kristallkugel (Bannbaladin, Böser Blick, Horriphobus), Asthenilring
## und grüner Ring (Fulminictus, Ignifaxius halbiert)
const CRYSTAL_BALL := 264
const KLARUM_PURUM := 35
## Blitz (Heldenspruch 49): A101
const LIGHTNING := 49
## Feueramulett (162): mit A92 modern halbiert es das Ignifaxius feindlicher Wesen
const FIRE_AMULET := 162
const PROTECTION_RINGS: Array[int] = [286, 220]
## Spiegelamulett: wirft Fulminictus und Ignifaxius auf den Zaubernden zurück (F58, eigener Text)
const MIRROR_AMULET := 321
const TEXT_MIRROR := "Das Spiegelamulett von %s wirft den Zauber auf %s zurück!"
## Rüstung am Leib (Inventarplatz 10), die der Ignifaxius abnutzt
const BODY_ARMOUR_SLOT := "09_TorsoSlot"
## Zeitdauern in Runden (1 Runde = 9 Ticks, 1 Stunde = 600 Runden → für den Kampf „bis zum Ende“)
const ROUNDS_10 := 10
const ROUNDS_5 := 5
const ROUNDS_50 := 50

var _handlers := {}
var _monster_handlers := {}


## A97 (Z-23): Eigenschaften seid gelesen nennt auch die Beute
const TEXT_LOOT := "Beute dieses Kampfs: %s."
const TEXT_NO_LOOT := "Bei diesen Gegnern ist keine Beute zu holen."
## A97 (Z-23): Hexenknoten auf einem Gegner – gefangen bis zum Ende der nächsten Runde
const KNOTTED := &"knotted"
const KNOTTED_ROUNDS := 2
const TEXT_KNOTTED := "%s verfängt sich im Hexenknoten und kommt nicht los."
## A97 (Z-23): Magischer Raub auch im Kampf gegen zauberkundige Gegner (3W6 AE, höchstens bis zur vollen AE)
const MAGIC_ROBBERY := 13
## A97 (Nutzerwunsch 22.12.2026): Transversalis im Kampf versetzt nur den Zaubernden, auf ein freies Feld oder hinaus
const TRANSVERSALIS := 31
const TRANSVERSALIS_COST := 10
## A121 (Nutzerwunsch 22.12.2026): Geister bannen vertreibt im Kampf einen Geist (`Enemy.ethereal`, der Nachtalp)
const BANISH_SPIRITS := 19
const TEXT_BANISHED := "%s zerreißt wie Nebel im Wind. Es bleibt nur ein kalter Hauch."
const FIGHT_EXTRA: Array[int] = [MAGIC_ROBBERY, TRANSVERSALIS]
## A97 und A122 zusammen (Nutzerwunsch 22.12.2026): Brenne toter Stoff entzündet im Kampf ein Fass (`FightTerrain`)
const BURN := 78
const IGNIFAXIUS := 53
const MONSTER_IGNIFAXIUS := 10
const BURN_COST := 10
const TEXT_TELEPORT := "Soll sich %s auf dieses Feld teleportieren?"
const TEXT_TELEPORT_FLEE := "Dieses Feld liegt außerhalb des Kampfplatzes. Bist Du sicher, dass %s aus dem Kampf fliehen soll?"
## Beherrschungszauber: modern zählt nur der zuletzt gesprochene (A115)
const CONTROL: Array[StringName] = [&"bewitched", &"pacified", &"fleeing", &"greedy", &"dancing", &"asleep", &"banned"]
## Zustände, in denen ein Gegner nicht handelt, bis sie sich lösen (KAMPF.md 14.6)
const HELD: Array[StringName] = [&"petrified", &"fly_agaric", &"asleep", &"pacified", &"dancing", &"banned"]
## Der Zustand löst sich in jeder Phase des Gegners mit (Runde + Zuschlag) %, höchstens 50 %
const RELEASE_BONUS := {&"petrified": 2, &"fly_agaric": 2, &"bewitched": 2, &"pacified": 5, &"dancing": 5, &"banned": 5,
	&"asleep": 10}
const RELEASE_LIMIT := 50
## Gefesselter Held will laufen: Mutprobe +2; misslungen MU −2 für sieben Stunden (nur über MU 4)
const BONDS_HANDICAP := 2
const BONDS_LOSS := 2
const BONDS_MIN_COURAGE := 4
const BONDS_HOURS := 7
## Zeile unter dem Schieberegler
const TEXT_SHIELD := "%d AE: Der Schild fängt %d Schadenspunkte ab."
const TEXT_FIRE := "%dW6 Schaden; Kosten so hoch wie der Schaden, höchstens %d AE"
const TEXT_ARMOUR := "RS +%d für %d AE"
const TEXT_HEAL := "%d LE für %d AE"
const TEXT_ROUNDS := "%d Runden für %d AE"
const TEXT_ROBBERY := "%s entreißt %s %d Astralpunkte."
const TEXT_NOTHING_TO_ROB := "%s hat keine Astralenergie, die sich rauben ließe."

func _init(fight_screen: FightScreen) -> void:
	super(fight_screen)
	# Monstersprüche (KAMPF.md 14.5)
	_monster_handlers = {
		1: _monster_end_transformation, 2: _monster_control.bind(&"pacified"),
		3: _monster_control.bind(&"bewitched"), 4: _monster_control.bind(&"fleeing"),
		5: _monster_axxeleratus, 6: _monster_balsam, 7: _lightning, 8: _iron_rust,
		9: _fulminictus, 10: _monster_ignifaxius, 11: _monster_plumbumbarum, 12: _monster_sap_of_strength,
		13: _monster_armatrutz, 14: _paralysis,
	}
	_handlers = {
		1: _break_control, 4: _destroy_illusion, 5: _end_transformation, 6: _bind, 7: _bannbaladin,
		8: _evil_eye, 9: _great_greed, 10: _great_confusion, 11: _master_of_beasts, 12: _horriphobus,
		15: _master_of_beasts, 16: _somnigravis, 17: _zwingtanz, 22: _crows, 40: _properties,
		49: _lightning, 51: _iron_rust, 52: _fulminictus, 53: _ignifaxius, 54: _plumbumbarum,
		55: _racket, 72: _paralysis, 73: _salander,
		3: _gardianum, 27: _axxeleratus, 33: _balsam, 34: _witch_saliva, 35: _klarum_purum,
		38: _adleraug, 41: _exposami, 45: _chamaeleoni, 46: _duplicatus, 48: _witch_knot,
		50: _ecliptifactus, 56: _sap_of_strength, 57: _sharp_eye, 61: _arcano, 62: _armatrutz,
		63: _raise.bind("CH"), 64: _fire_ward, 65: _raise.bind("FF"), 66: _raise.bind("GE"),
		67: _raise.bind("IN"), 68: _raise.bind("KK"), 69: _raise.bind("KL"), 70: _raise.bind("MU"),
		80: _darkness, 18: _summon_demon.bind(false), 21: _summon_demon.bind(true), 23: _skelettarius,
		24: _elementals, MAGIC_ROBBERY: _magic_robbery, Hailstorm.NUMBER: _hailstorm,
		TRANSVERSALIS: _transversalis, BANISH_SPIRITS: _banish_spirits, BURN: _burn,
	}


func cast_bp() -> int:
	return CAST_BP


func shadow_cost(rounds: int) -> int:
	return ECLIPSE_COST + ECLIPSE_ROUND_COST * rounds


## Sprüche, die der Held im Kampf sprechen könnte: magiekundig (Klasse ≥ 7), im Kampf erlaubt,
## ZfW ≥ −5 (14.1); bisher nur die umgesetzten
func castable(slot: FightHeroSlot) -> Array[Spell]:
	var out: Array[Spell] = []
	if not slot.hero.is_spellcaster():
		return out
	for number in spells:
		var spell: Spell = spells[number]
		if usable_in_fight(spell) and _handlers.has(number) and slot.spell_value(spell) >= MIN_SPELL_VALUE \
				and (training or Hailstorm.allowed(slot.hero, spell)):
			out.append(spell)
	out.sort_custom(func(a: Spell, b: Spell) -> bool: return a.number < b.number)
	return out


## Unter diesem ZfW lässt sich ein Spruch nicht sprechen
const MIN_SPELL_VALUE := -5


## Alle Heldensprüche für das Zaubermenü, auch die gesperrten (`block_reason`), nach Nummer; leer ohne Zauberkunde
func menu_spells(slot: FightHeroSlot) -> Array[Spell]:
	var out: Array[Spell] = []
	if not slot.hero.is_spellcaster():
		return out
	for number in spells:
		out.append(spells[number])
	out.sort_custom(func(a: Spell, b: Spell) -> bool: return a.number < b.number)
	return out


## Grund, warum `slot` den Spruch jetzt nicht sprechen kann (in dieser Reihenfolge geprüft)
func block_reason(slot: FightHeroSlot, spell: Spell) -> Block:
	if not usable_in_fight(spell) or not _handlers.has(spell.number):
		return Block.NOT_IN_FIGHT
	if not training and not Hailstorm.allowed(slot.hero, spell):
		return Block.NOT_ALLOWED
	if slot.spell_value(spell) < MIN_SPELL_VALUE:
		return Block.TOO_LOW
	if not affordable(slot, spell):
		return Block.NO_ASTRAL
	return Block.OK


## AE-Spalte der Zauberliste: feste Kosten oder „var“
func cost_text(spell: Spell) -> String:
	if spell.number == TRANSVERSALIS and not spell.monster and usable_in_fight(spell):
		return "(%d)" % TRANSVERSALIS_COST
	if spell.number == BURN and not spell.monster and usable_in_fight(spell):
		return "(%d)" % BURN_COST
	return "(%s)" % (str(spell.cost()) if spell.cost() >= 0 else "var")


## Tooltip eines Heldenspruchs (eigene Texte, res://data/texts/spell_descriptions.json)
func description(spell: Spell) -> String:
	return Database.spell_description(spell.number)


## Im Kampf wirkbar? A97 modern (Z-23): auch Magischer Raub; A121 modern: Geister bannen
func usable_in_fight(spell: Spell) -> bool:
	if not spell.monster and not Brawl.allows_spell(spell.number):
		return false   # A126: in einer Rauferei kein Kampfzauber
	if spell.number == BANISH_SPIRITS and not spell.monster and not Settings.rules.no_new_monsters:
		return true
	if spell.number == BURN and not spell.monster:
		return not Settings.rules.no_extra_probes and not Settings.rules.no_new_decorations
	return spell.usable_in_fight() or (not Settings.rules.no_extra_probes and spell.number in FIGHT_EXTRA)


## Mindest-AE der Sprüche mit variablen Kosten (sonst 1): Ecliptifactus nur mit mehr als 6 AE, Elementare ab 13,
## Salander 25 (14.3)
const MIN_VARIABLE_COSTS := {50: 7, 24: 13, 73: 25, TRANSVERSALIS: TRANSVERSALIS_COST, BURN: BURN_COST}


## Reichen die AE? Feste Kosten nach Tabelle; variable mindestens `MIN_VARIABLE_COSTS` bzw. 1 AE – vorher ließ sich
## z. B. Ignifaxius mit 0 AE anwählen (Playtest PT4, 19.12.2026). Den genauen Betrag prüft der Spruch selbst.
func affordable(caster: FightFigure, spell: Spell) -> bool:
	return caster.astral() >= (spell.cost() if spell.cost() >= 0 else MIN_VARIABLE_COSTS.get(spell.number, 1))


## Transversalis und Magischer Raub sind Sprüche ohne Kampfziel und bekommen hier eines (A97)
func fight_target(spell: Spell) -> Spell.Target:
	if not spell.monster:
		if spell.number in [MAGIC_ROBBERY, BANISH_SPIRITS]:
			return Spell.Target.OPPONENTS
		if spell.number in [TRANSVERSALIS, BURN]:
			return Spell.Target.FIELD
	return spell.target


func area_of(spell: Spell, field: Vector2i) -> Array[Vector2i]:
	if spell.monster or spell.number != Hailstorm.NUMBER or not Hailstorm.active():
		return []
	return Hailstorm.area(field)


func confirm_text(caster: FightFigure, spell: Spell, field: Vector2i) -> String:
	if spell.monster or spell.number != TRANSVERSALIS:
		return ""
	return I18n.t(TEXT_TELEPORT if field in screen.battlefield.board_fields() else TEXT_TELEPORT_FLEE) % caster.display_name()


## Ziele des Transversalis: ein freies begehbares Feld oder, wenn Flucht erlaubt ist, ein Feld gleich hinter dem Rand
func _teleport_target(field: Vector2i) -> bool:
	var walkable := screen.battlefield.walkable_fields()
	if field in screen.battlefield.board_fields():
		return field in walkable and not screen.battlefield.figures_on_board().any(func(figure: FightFigure) -> bool:
			return field in figure.occupied_fields())
	return screen.can_flee and FightFigure.STEPS.any(func(step: Vector2i) -> bool: return field + step in walkable)


## Zustände eines Gegners lösen sich zu Beginn seiner Phase (KAMPF.md 14.6); geblendet setzt er aus
func release_states(enemy: FightEnemy) -> bool:
	for status: StringName in RELEASE_BONUS:
		if enemy.has_status(status) and status != &"bewitched":
			_release(enemy, status)
	if HELD.any(func(status: StringName) -> bool: return enemy.has_status(status)) or enemy.has_status(&"blinded"):
		return false
	# der Böse Blick verliert sich nur, wenn der Gegner sonst handeln könnte
	if enemy.has_status(&"bewitched"):
		_release(enemy, &"bewitched")
	return true


func _release(enemy: FightEnemy, status: StringName) -> void:
	if dice.roll(100) > mini(RELEASE_LIMIT, screen.round_number + RELEASE_BONUS[status]):
		return
	enemy.remove_status(status)
	enemy.update_figure()


func break_bonds(slot: FightHeroSlot) -> bool:
	if GameState.rules.checks.attribute(slot.hero, "MU", BONDS_HANDICAP) > 0:
		slot.remove_status(&"banned")
		return true
	if slot.attribute("MU") > BONDS_MIN_COURAGE:
		var messages: Array[String] = []
		GameState.rules.conditions.add_effect(slot.hero, TimedEffect.Kind.ATTRIBUTE, "MU", -BONDS_LOSS,
			BONDS_HOURS * Clock.HOUR_SECONDS, messages)
	return false


## Ist `target` (Figur oder null) auf `field` ein gültiges Ziel? Liefert 0 oder die FIGHT.LTX-Nummer
## der Meldung (ungültiges Ziel, blockiert, zu weit weg)
func check_target(caster: FightFigure, spell: Spell, target: FightFigure, field: Vector2i) -> int:
	if not spell.monster and spell.number == 23:
		return 0 if target is FightEnemy and not target.is_alive() else FightScreen.FIGHT_INVALID_TARGET
	if not spell.monster and spell.number == TRANSVERSALIS:
		return 0 if _teleport_target(field) else FightScreen.FIGHT_INVALID_TARGET
	if not spell.monster and spell.number == BURN:
		if screen.terrain.barrel_at(field) < 0:
			return FightScreen.FIGHT_INVALID_TARGET
		return 0 if screen.battlefield.line_of_sight(caster.cell, field) else FightScreen.FIGHT_BLOCKED
	if _is_barrel_shot(spell, target, field):
		return 0 if screen.battlefield.line_of_sight(caster.cell, field) else FightScreen.FIGHT_BLOCKED
	if not spell.monster and spell.number == BANISH_SPIRITS \
			and not (target is FightEnemy and (target as FightEnemy).enemy.ethereal):
		return FightScreen.FIGHT_INVALID_TARGET
	match fight_target(spell):
		Spell.Target.OPPONENTS:
			if target == null or target.is_hero() == caster.is_hero():
				return FightScreen.FIGHT_INVALID_TARGET
		Spell.Target.OWN_SIDE:
			if FightDonkey.is_donkey(target) and spell.number in DonkeyCare.SPELLS and not spell.monster:
				pass
			elif target == null or target.is_hero() != caster.is_hero():
				return FightScreen.FIGHT_INVALID_TARGET
		Spell.Target.ANY:
			if target == null:
				return FightScreen.FIGHT_INVALID_TARGET
		Spell.Target.FIELD:
			if not field in screen.battlefield.board_fields():
				return FightScreen.FIGHT_INVALID_TARGET
	# der Hagelschlag geht überall hin, auch ohne Sichtlinie (Nutzerwunsch 22.12.2026)
	if spell.target == Spell.Target.NONE or field == caster.cell or not area_of(spell, field).is_empty():
		return 0
	if spell.ranged:
		if not screen.battlefield.line_of_sight(caster.cell, field):
			return FightScreen.FIGHT_BLOCKED
	elif not (field - caster.cell) in FightFigure.STEPS:
		return FightScreen.FIGHT_TOO_FAR
	return 0


## Ignifaxius auf ein Fass statt auf eine Figur (A122, Nutzerwunsch 22.12.2026)
func _is_barrel_shot(spell: Spell, target: FightFigure, field: Vector2i) -> bool:
	return spell.number == (MONSTER_IGNIFAXIUS if spell.monster else IGNIFAXIUS) and target == null \
			and not Settings.rules.no_new_decorations and screen.terrain.barrel_at(field) >= 0


## Die Flammenlanze geht zu `FightTerrain.FIRE_MISSES` % daneben; sie kostet so viel wie „Brenne toter Stoff“
func _fire_at_barrel(context: Dictionary) -> int:
	var spell: Spell = context.spell
	if not spell.monster:
		if not await _own_probe(context):
			return _fails(BURN_COST >> 1)
		Audio.play_fx(Fx.spell(IGNIFAXIUS))
	screen._close_windows()
	await screen.terrain.fire_at(context.field)
	return mini(BURN_COST, context.caster.astral())


## Spruch sprechen: Vorab-Probe (außer bei eigener Probe), Darstellung, Wirkung, AE. Monster-
## sprüche (`spell.monster`) nutzen die Monsterhandler; ihre Probe zählt immer die MR des Ziels,
## wenn der Spruch das verlangt. Gelingt die Probe, kommt das Geräusch des Spruchs (`Fx.spell`,
## Gegner `Fx.monster_spell`, sonst 0x92).
func cast(caster: FightFigure, spell: Spell, target: FightFigure, field: Vector2i, auto := false) -> void:
	var context := {"caster": caster, "spell": spell, "target": target, "field": field, "auto": auto}
	var handler: Callable = (_monster_handlers if spell.monster else _handlers)[spell.number]
	var result: int
	var hunting := FightDonkey.watch(screen, caster)
	var lives := FightAggro.watch(screen, caster)
	# der Held nennt den Zaubernamen (CD-Fassung); der Zauber wartet nicht, bis das Wort verklungen ist
	if caster is FightHeroSlot and not spell.monster:
		Audio.say_spell(spell.number, (caster as FightHeroSlot).hero.uses_female_forms())
	if not spell.monster and spell.number in DRAGON_CHILD_SPELLS and screen.battlefield != null \
			and screen.battlefield.special == FightScene.Special.DRAGON and (target is FightEnemy or target == caster):
		_spells_notice(SPELLS_CHILD_SPELL)
		await screen.notice_read()
		result = FAILED
	elif spell.own_test and not probed_lightning(spell):
		result = await handler.call(context)
	elif await probe(context, _extra_handicap(context)):
		Audio.play_fx(Fx.monster_spell(spell.number) if spell.monster else Fx.spell(spell.number))
		await view.show_cast(context, true)
		result = await handler.call(context)
	else:
		await view.show_cast(context, false)
		result = FAILED
	_pay(caster, spell, result)
	FightDonkey.distract(hunting)
	FightAggro.remember(caster, null, lives)
	screen._close_windows()


func _has_promised_item(figure: FightFigure, index: int) -> bool:
	return figure is FightHeroSlot and (figure as FightHeroSlot).hero.has_promised_item(index)


## Zusätzliche Erschwernis eines Spruchs: Klarum Purum nach dem stärksten Gift (A89 modern)
func _extra_handicap(context: Dictionary) -> int:
	if context.spell.monster or context.spell.number != KLARUM_PURUM or not context.target is FightHeroSlot:
		return 0
	return MagicDSA2.poison_cure_handicap((context.target as FightHeroSlot).hero)


## Vorab-Probe (KAMPF.md 14.1, WUERFELMECHANIK.md): drei W20 gegen das Trio,
## Zuschlag = `modifier` − ZfW, bei MR-Sprüchen + MR des Ziels, gegen Arkandor + 5; zwei 20er
## misslingen immer; ein Gegner als Fliegenpilz lässt die Probe misslingen. Im linken Würfelfenster.
func probe(context: Dictionary, modifier := 0) -> bool:
	var caster: FightFigure = context.caster
	if training:
		return true
	var spell: Spell = context.spell
	var target: FightFigure = context.target
	view.begin_cast(context)   # die Figur zaubert schon, während die Würfel rollen
	var handicap := GameState.rules.checks.spell_handicap(spell, caster.spell_value(spell),
			target.magic_resistance() if target != null else 0, modifier)
	if target is FightEnemy and (target as FightEnemy).enemy.monster_id == ARKANDOR:
		handicap += 5
	# Ein Gegner als Fliegenpilz lässt die Probe misslingen, ebenso der Zeitgeber „keine Magie“
	var blocked: bool = World.timers.is_running(TimerSystem.NO_MAGIC)
	var forced_failure: bool = blocked or (target != null and target.has_status(&"fly_agaric"))
	return await roll_trio(caster, SkillListPage.display_name(spell.spell_name, false), spell.trio, handicap, forced_failure)


## AE nach dem Ergebnis (14.1); Magierstab ab Stufe 4 senkt Kosten über 2 um 2. Ein misslungener
## Spruch kann seine Kosten in `context_failed_cost` vorgeben (Kontext +10, z. B. Beschwörungen).
var context_failed_cost := 0


## Misslungen für `cost` AE (mindestens 1); der Magierstab senkt sie nicht
func _fails(cost: int) -> int:
	context_failed_cost = maxi(1, cost)
	return FAILED


func _pay(caster: FightFigure, spell: Spell, result: int) -> void:
	if training:
		context_failed_cost = 0
		screen._refresh_active_hero()
		return
	var hero := (caster as FightHeroSlot).hero if caster is FightHeroSlot else null
	if result == FAILED and spell.number in [TRANSVERSALIS, BURN] and not spell.monster:
		@warning_ignore("integer_division")
		context_failed_cost = (BURN_COST if spell.number == BURN else TRANSVERSALIS_COST) / 2
	var cost: int = GameState.rules.magic.spell_cost(hero, spell, result, context_failed_cost)
	context_failed_cost = 0
	if hero != null:
		GameState.rules.magic.spend_astral(hero, cost)
	else:
		caster.spend_astral(cost)
	screen._refresh_active_hero()


## Zauber aus einem Gegenstand (Ring rot Arcano, Stirnreif Armatrutz, Ring silber Ignifaxius; Handler
## der Gegenstände, MAGIE.md 3): ohne Probe und ohne AE, ohne Wahl. Liefert false,
## wenn der Kampf den Spruch nicht kennt (dann wirkt er wie außerhalb, `MagicRules.cast_from_item`).
func cast_item(caster: FightFigure, number: int, target: FightFigure) -> bool:
	if not _handlers.has(number):
		return false
	var spell: Spell = spells[number]
	target = target if target != null else caster
	var context := {"caster": caster, "spell": spell, "target": target, "field": target.cell,
		"auto": false, "item": true}
	await view.show_cast(context, true)
	await _handlers[number].call(context)
	screen._close_windows()
	return true


# --- Schaden ---------------------------------------------------------------------------------

## Zauberschaden: kein RS-Abzug, auf die LE des Ziels gedeckelt; zeigt
## Würfel und Summe im linken Fenster und liefert den angerichteten Schaden. `fire`: Feuerschaden, den Feuerbann nach der
## Deckelung `cap` halbiert; `protections`: so oft halbiert, noch vor der Deckelung (Monstersprüche). `context.rolled` =
## Schaden vor Gardianum und LE des Ziels.
func _spell_damage(context: Dictionary, count: int, bonus: int, cap: int, factor := 1, fire := false,
		protections := 0) -> int:
	var target: FightFigure = context.target
	var rolls: Array[int] = []
	for i in count:
		rolls.append(dice.roll(6))
	var window := await view.show_damage_roll(context.caster, rolls, bonus)
	var total := mini((CombatDSA2.sum_damage(rolls, bonus, 0, 1, 0) * factor) >> protections, cap)
	if fire and target.has_status(&"fire_ward"):
		total /= 2
	context.rolled = total
	var rest := _absorb_by_gardianum(target, total)
	context.absorbed = total - rest
	total = mini(rest, _life(target))
	var turns := screen.provokes(context.caster, target)
	await view.show_damage(window, target, total, false, context.absorbed)
	if turns:
		await screen.provoke(target)
	return total


## Gardianum (A2, KAMPF.md 14.7): Schilde fangen magischen Schaden ab. „Global“: jeder Schild schützt seine ganze Seite.
## „Modern“: die Kuppel schützt alles, was in ihr steht, gegen jeden Schadenszauber – woher er auch kommt (Nutzerwunsch
## 22.12.2026). Liefert den verbleibenden Schaden.
func _absorb_by_gardianum(target: FightFigure, damage: int) -> int:
	var mode := Settings.rules.gardianum
	if mode == RuleOptions.Gardianum.ORIGINAL or damage <= 0:
		return damage
	view.shield_left = 0
	for figure in screen.battlefield.figures_on_board():
		if figure.gardianum <= 0:
			continue
		if mode == RuleOptions.Gardianum.GLOBAL:
			if figure.is_hero() != target.is_hero():
				continue
			MagicDome.flash(target)
		elif not target.occupied_fields().any(func(field: Vector2i) -> bool: return MagicDome.covers(figure.cell, field)):
			continue
		var absorbed := mini(figure.gardianum, damage)
		figure.gardianum -= absorbed
		view.shield_left = figure.gardianum
		damage -= absorbed
		if damage <= 0:
			break
	return damage


## Fängt gerade ein Gardianum Schadenszauber gegen `target` ab? (wie `_absorb_by_gardianum`)
func is_shielded(target: FightFigure) -> bool:
	var mode := Settings.rules.gardianum
	if mode == RuleOptions.Gardianum.ORIGINAL:
		return false
	return screen.battlefield.figures_on_board().any(func(figure: FightFigure) -> bool:
		if figure.gardianum <= 0:
			return false
		if mode == RuleOptions.Gardianum.GLOBAL:
			return figure.is_hero() == target.is_hero()
		return target.occupied_fields().any(func(field: Vector2i) -> bool: return MagicDome.covers(figure.cell, field)))


func _life(figure: FightFigure) -> int:
	if figure is FightHeroSlot:
		return (figure as FightHeroSlot).hero.life
	return (figure as FightEnemy).life


# --- Gemeinsames für Beherrschungszauber -----------------------------------------------------

## Ein Beherrschungszauber wirkt: modern (A115) löst er jeden früheren ab, in DSA2 bestehen sie nebeneinander
func _control(target: FightFigure, status := &"") -> void:
	if not Settings.rules.control_spells_stack:
		var slept := target.has_status(&"asleep")
		for other in CONTROL:
			target.remove_status(other)
		target.remove_modifiers(StatusVisuals.CONFUSION)
		if slept:
			target.update_figure()
	if status != &"":
		target.add_status(status)


## Skelette (`FightEnemy.is_skeleton`) sind gegen fast alle Beherrschungszauber immun
func _is_skeleton(figure: FightFigure) -> bool:
	return figure is FightEnemy and (figure as FightEnemy).is_skeleton()


func _is_animal(figure: FightFigure) -> bool:
	return figure is FightEnemy and (figure as FightEnemy).enemy.is_animal


func _is_magical(figure: FightFigure) -> bool:
	return figure is FightEnemy and (figure as FightEnemy).enemy.immune_to_mundane_weapons


## Meldung aus SPELLS.LTX über dem Kampfbild (mit dem Namen des Ziels, falls verlangt)
func _spells_notice(index: int, figure: FightFigure = null) -> void:
	var text := NltTexts.text("SPELLS", index)
	if "%s" in text and figure != null:
		var hero: Hero = (figure as FightHeroSlot).hero if figure is FightHeroSlot else null
		text = NltTexts.fill("SPELLS", index, [figure.display_name()], {1: hero} if hero != null else {})
	screen._notice(text)


## Ziel ausnehmen: Skelette, Tiere bzw. magische Wesen. Liefert true (mit Meldung), wenn der Spruch am Ziel abprallt:
## bei Skeletten und magischen Wesen gilt er als misslungen (halbe Kosten), Tiere lehnt er ab (keine AE).
func _immune(target: FightFigure, skeletons := true, animals := false, magical := false) -> bool:
	if skeletons and _is_skeleton(target):
		_spells_notice(SPELLS_SKELETON)
	elif animals and _is_animal(target):
		_spells_notice(SPELLS_BOUNCES, target)
	elif magical and _is_magical(target):
		_spells_notice(SPELLS_MAGICAL_IMMUNE)
	else:
		return false
	return true


# --- Wirkungen (KAMPF.md 14.3) ---------------------------------------------------------------

## 1 Beherrschung brechen: nur auf einen beherrschten Helden (Monster-Böser-Blick), löscht das;
## Kosten W(2..5)·4
func _break_control(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if not target.has_status(&"bewitched"):
		return ABORTED
	target.remove_status(&"bewitched")
	return dice.between(2, 5) * 4


## 4 Illusionen zerstören: Kosten 2·(Stufe Gegner − Stufe Zauberer), mindestens 5; eine Illusion
## vergeht, sonst kostet es 2 AE
func _destroy_illusion(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if not target.has_status(&"illusion"):
		return 2
	target.take_damage(_life(target))
	return maxi(5, 2 * (target.level() - context.caster.level()))


## 5 Verwandlung beenden: löst eine Versteinerung (Kosten W10·5). Reichen die AE nicht oder hält Arkandor den Helden
## gefangen (Endkampf), misslingt der Spruch mit allen AE
func _end_transformation(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	if not target.has_status(&"petrified"):
		_spells_notice(SPELLS_NO_TRANSFORMATION, target)
		return ABORTED
	if screen.battlefield.special == FightScene.Special.DRAGON:
		_spells_notice(SPELLS_DRAGON_PRISONER, target)
		return _fails(caster.astral())
	var cost := dice.roll(10) * TRANSFORMATION_FACTOR
	if caster.astral() < cost and not training:
		return _fails(caster.astral())
	target.remove_status(&"petrified")
	target.update_figure()
	_spells_notice(SPELLS_NOT_PETRIFIED, target)
	return cost


## 6 Bann und Fessel: gebannt (läuft nicht, AT/PA −2); nicht Skelette
func _bind(context: Dictionary) -> int:
	if _immune(context.target):
		return FAILED
	_control(context.target, &"banned")
	return SUCCESS


## 7 Bannbaladin: besänftigt (greift nicht an); nicht Tiere, nicht Skelette. Ausnahme Kampfart 6: auf ein Skelett
## beendet er den Kampf (KAMPF.md 14.3, Tempel des Namenlosen)
func _bannbaladin(context: Dictionary) -> int:
	if screen.fight_kind == FightScene.Kind.SKELETON_PEACE and _is_skeleton(context.target):
		screen.skeleton_peace = true
		return SUCCESS
	if _immune(context.target, false, true):
		return ABORTED
	if _immune(context.target):
		return FAILED
	context.target.remove_status(&"provoked")
	_control(context.target, &"pacified")
	return SUCCESS


## 8 Böser Blick: eigene Probe mit MR; verhext (kämpft für die Helden, endet beim ersten Schaden
## durch die Helden) und von da an mit zwei Attacken je Runde; nicht Skelette (dann ohne Probe misslungen)
func _evil_eye(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if _immune(target):
		await view.show_cast(context, false)
		return FAILED
	if not await probe(context):
		await view.show_cast(context, false)
		return FAILED
	await view.show_cast(context, true)
	target.remove_status(&"provoked")
	_control(target, &"bewitched")
	if target is FightEnemy:
		target.remove_modifiers(EVIL_EYE)
		target.add_modifier(&"attacks", EVIL_EYE_ATTACKS - (target as FightEnemy).round_phases(), -1, EVIL_EYE)
	return SUCCESS


## 9 Große Gier: das Ziel flieht; nicht Tiere
func _great_greed(context: Dictionary) -> int:
	if _immune(context.target, false, true):
		return ABORTED
	_control(context.target, &"fleeing")
	context.target.add_status(&"greedy")   # nur für das Zeichen über dem Kopf
	return SUCCESS


## 10 Große Verwirrung: AT und PA −4 (A118 DSA2: −2) dauerhaft; nicht Skelette
func _great_confusion(context: Dictionary) -> int:
	if _immune(context.target):
		return FAILED
	_control(context.target)
	var malus := -2 if Settings.rules.confusion_minus_two else -4
	context.target.add_modifier(&"at", malus, -1, StatusVisuals.CONFUSION)
	context.target.add_modifier(&"pa", malus, -1, StatusVisuals.CONFUSION)
	return SUCCESS


## 11 Herr der Tiere, 15 Sanftmut: nur Tiere, sonst Abbruch („… ist leider kein Tier.“);
## Kosten = AP-Belohnung des Tiers, bei zu wenig AE misslungen mit allen AE;
## besänftigt. Der eigene Packesel bleibt danach ruhig (`FightDonkey.soothe`)
func _master_of_beasts(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if not _is_animal(target):
		_spells_notice(SPELLS_NO_ANIMAL, target)
		return ABORTED
	var donkey := FightDonkey.is_donkey(target)
	var cost: int = FightDonkey.SOOTHE_COST if donkey else (target as FightEnemy).enemy.ap_reward
	if context.caster.astral() < cost:
		return context.caster.astral()
	if donkey:
		FightDonkey.soothe(screen, target as FightEnemy)
		return cost
	target.remove_status(&"provoked")
	_control(target, &"pacified")
	return maxi(cost, 1)


## 12 Horriphobus: das Ziel flieht (Verhexung endet); nicht Skelette, nicht magische Wesen
func _horriphobus(context: Dictionary) -> int:
	if _immune(context.target, true, false, true):
		return FAILED
	context.target.remove_status(&"bewitched")
	_control(context.target, &"fleeing")
	context.target.remove_status(&"bewitched")   # auch in DSA2: die Angst bricht den Bösen Blick
	return SUCCESS


## 16 Somnigravis: schläft (PA 0, handelt nicht; Helden wachen bei Schaden auf); nicht Skelette
func _somnigravis(context: Dictionary) -> int:
	if _immune(context.target):
		return FAILED
	_control(context.target, &"asleep")
	context.target.update_figure()
	return SUCCESS


## 17 Zwingtanz: tanzt (AT und PA −5); nicht Skelette
func _zwingtanz(context: Dictionary) -> int:
	if _immune(context.target):
		return FAILED
	_control(context.target, &"dancing")
	return SUCCESS


## 40 Eigenschaften: zeigt Stufe, AT, PA, RS, MR, Attacken, TP, LE und AE des Gegners (SPELLS 25)
func _properties(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target is FightEnemy:
		var e := target as FightEnemy
		var damage_dice: DiceRoll = e.enemy.damage_1
		var attacks := e.round_phases()
		screen._notice(NltTexts.text("SPELLS", SPELLS_PROPERTIES) % [e.display_name(), e.level(), e.attack_value(),
				e.parry_value(), e.armour_value(), e.magic_resistance(), attacks,
				NltTexts.text("SPELLS", SPELLS_PLURAL) if attacks > 1 else "", damage_dice.count + damage_dice.modifier,
				damage_dice.count * maxi(damage_dice.sides, 1) + damage_dice.modifier, e.life, e.max_life, e.astral(),
				e.enemy.astral.count * maxi(e.enemy.astral.sides, 1) + e.enemy.astral.modifier], 3.0)
		# A97 (Z-23): dazu die Beute des Kampfs – lohnt es sich, zu bleiben?
		if not Settings.rules.no_extra_probes:
			await screen.notice_read(3.0)
			screen._notice(loot_text(), 3.0)
			# A97 (ES-1): die erste Lesung einer Gegnerart kommt ins Tagebuch und bringt Erfahrung
			if not training and context.caster is FightHeroSlot and EnemyNotes.record(e):
				(context.caster as FightHeroSlot).hero.adventure_points += EnemyNotes.READ_AP
				await screen.notice_read(3.0)
				screen._notice(EnemyNotes.noted_text(e.display_name()), 3.0)
	return SUCCESS


## A97 (Z-23): die Beute des laufenden Kampfs in Worten („Beute: 2 x Schwert, Laterne und 3 Dukaten“)
func loot_text() -> String:
	var counts := {}
	var order: Array[String] = []
	for index in screen.battlefield.loot + screen.extra_loot:
		var item := Database.item(index)
		if item == null:
			continue
		if not counts.has(item.item_name):
			order.append(item.item_name)
		counts[item.item_name] = counts.get(item.item_name, 0) + 1
	var parts: Array[String] = []
	for name in order:
		parts.append("%d x %s" % [counts[name], name] if counts[name] > 1 else name)
	var money: int = screen.battlefield.money + screen.extra_money
	if money > 0:
		parts.append(FightScreen.money_words(money))
	if parts.is_empty():
		return I18n.t(TEXT_NO_LOOT)
	var listed := parts[-1] if parts.size() == 1 else ", ".join(parts.slice(0, -1)) + I18n.t(" und ") + parts[-1]
	return I18n.t(TEXT_LOOT) % listed


## 13 Magischer Raub (A97, Z-23): raubt einem zauberkundigen Gegner 3W6 AE für den Zaubernden
func _magic_robbery(context: Dictionary) -> int:
	var target: FightFigure = context.target
	var caster: FightFigure = context.caster
	var hero := (caster as FightHeroSlot).hero if caster is FightHeroSlot else null
	var room := hero.max_astral - hero.astral_energy if hero != null else 0
	if target.astral() <= 0:
		screen._notice(I18n.t(TEXT_NOTHING_TO_ROB) % (target as FightEnemy).display_name(), 2.0)
		return SUCCESS
	var amount := mini(mini(dice.roll(6) + dice.roll(6) + dice.roll(6), target.astral()), maxi(room, 0))
	target.spend_astral(amount)
	if hero != null:
		hero.change_astral(amount)
	screen._notice(I18n.t(TEXT_ROBBERY) % [caster.display_name(), (target as FightEnemy).display_name(), amount], 2.0)
	screen._refresh_active_hero()
	return SUCCESS


## 19 Geister bannen (A121 modern): der Geist vergeht auf der Stelle und gilt als besiegt
func _banish_spirits(context: Dictionary) -> int:
	var ghost: FightEnemy = context.target
	screen._notice(I18n.t(TEXT_BANISHED) % ghost.display_name(), 2.5)
	ghost.remove_status(&"petrified")
	var before := screen.figure_state(ghost)
	var life := ghost.life
	await screen.fade_away(ghost)
	ghost.take_damage(life)
	screen.log_damage(ghost, life, before)
	return SUCCESS


## 72 Paralü: versteinert (AT/PA 0, kein Schaden, handelt nicht)
func _paralysis(context: Dictionary) -> int:
	context.target.add_status(&"petrified")
	context.target.update_figure()
	return SUCCESS


## 73 Salander: Kosten max(25, 3·MR), bei zu wenig AE Abbruch ohne Kosten; der Gegner wird
## Fliegenpilz (AT/PA 0, Zauberproben auf ihn misslingen; Figur FIGHTDIV 217)
func _salander(context: Dictionary) -> int:
	var target: FightFigure = context.target
	var cost := maxi(25, 3 * target.magic_resistance())
	if context.caster.astral() < cost:
		return ABORTED
	target.add_status(&"fly_agaric")
	target.update_figure()
	return cost

## Spiegelamulett (321): laut Handbuch schützt es vor Fulminictus und Ignifaxius und wirft sie zurück; im Original
## fragt kein Code es ab (Forum B-06). Port (behoben ohne Schalter, F58, Nutzerentscheidung 22.11.2026): Trägt das
## Ziel das Amulett angelegt, trifft der Zauber den Zaubernden – mit allem, was der Zauber sonst am Ziel täte.
## Lenkt `context.target` um und meldet es; false, wenn nichts geschieht.
func _mirror(context: Dictionary) -> bool:
	var target: FightFigure = context.target
	var caster: FightFigure = context.caster
	if not target is FightHeroSlot or target == caster or (target as FightHeroSlot).hero == null:
		return false
	var hero := (target as FightHeroSlot).hero
	if not hero.body.values().any(func(item: Item) -> bool: return item != null and item.item_index == MIRROR_AMULET):
		return false
	screen._notice(tr(TEXT_MIRROR) % [hero.character_name, caster.display_name()])
	context.target = caster
	return true


## 52 Fulminictus (Monster 9): 3W6 + Stufe, höchstens AE; kostet genau den Schaden; nicht auf ein
## leeres Feld. Monster gegen Helden mit Asthenilring oder grünem Ring: halbiert. Spiegelamulett: `_mirror`.
func _fulminictus(context: Dictionary) -> int:
	_mirror(context)
	var caster: FightFigure = context.caster
	var damage := await _spell_damage(context, 3, caster.level(), caster.astral(), 1, false,
			1 if context.spell.monster and _has_item(context.target, PROTECTION_RINGS) else 0)
	# vom Gardianum abgefangener Schaden kostet den Zaubernden trotzdem; Monster zahlen den vollen Wurf
	var cost: int = context.rolled if context.spell.monster else damage + context.get("absorbed", 0)
	return cost if cost > 0 else FAILED_FREE


## 53 Ignifaxius: n W6 (n wählbar 1 … Stufe + 1, die KI nimmt Stufe + 1), eigene Probe (Vermutung: allgemeine Probe ohne
## Zuschlag; misslungen n/2 AE). Mumien doppelter Schaden (AE nicht doppelt). Danach Gegner RS
## −Schaden/10, AT und PA −n/2 dauerhaft; Held AT/PA −n/2 für den Rest des Kampfes (eine Stunde).
func _ignifaxius(context: Dictionary) -> int:
	if context.target == null:
		return await _fire_at_barrel(context)
	_mirror(context)
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	var n := caster.level() + 1
	if context.get("item", false):
		# Ring (silber): keine Wahl, keine Probe, Schaden (Stufe + 1) + 20 statt Würfeln
		var mummy_hit := _is_mummy(target)
		var hit := await _spell_damage(context, 0, n + 20, 999, 2 if mummy_hit else 1, true)
		_ignifaxius_after(context, hit, n)
		return SUCCESS
	if not context.auto:
		var most := mini(n, caster.astral())
		n = await _choose_amount(context, most, most,
				func(k: int) -> String: return I18n.t(TEXT_FIRE) % [k, mini(6 * k, caster.astral())])
		if n < 0:
			return ABORTED
	if not await probe(context):
		await view.show_cast(context, false)
		return _fails(n >> 1)
	await view.show_cast(context, true)
	var mummy := _is_mummy(target)
	var damage := await _spell_damage(context, n, 0, caster.astral() * (2 if mummy else 1), 2 if mummy else 1,
			true)
	_ignifaxius_after(context, damage, n)
	@warning_ignore("integer_division")
	return maxi(1, (damage + int(context.absorbed)) / (2 if mummy else 1))


## Mumien nehmen vom Ignifaxius doppelten Schaden
func _is_mummy(target: FightFigure) -> bool:
	return target is FightEnemy and (target as FightEnemy).enemy.figure != null \
			and (target as FightEnemy).enemy.figure.ace_name == "MUMIE"


## Folgen des Ignifaxius: Gegner RS −Schaden/10; bei einem Helden nutzt sich stattdessen die Rüstung am
## Leib (Platz 10) um Schaden/10 ab; AT und PA −n/2
func _ignifaxius_after(context: Dictionary, damage: int, n: int) -> void:
	if damage <= 0 and context.absorbed > 0:
		return   # ganz vom Gardianum abgefangen
	var target: FightFigure = context.target
	if target is FightEnemy:
		@warning_ignore("integer_division")
		target.add_modifier(&"rs", -damage / 10)
	elif target is FightHeroSlot and (target as FightHeroSlot).hero != null:
		@warning_ignore("integer_division")
		GameState.rules.items.wear_armour((target as FightHeroSlot).hero, BODY_ARMOUR_SLOT, damage / 10)
	@warning_ignore("integer_division")
	target.add_modifier(&"at", -n / 2)
	@warning_ignore("integer_division")
	target.add_modifier(&"pa", -n / 2)


## A101 modern: Der Heldenspruch Blitz geht durch die Vorab-Probe wie jeder andere Spruch
func probed_lightning(spell: Spell) -> bool:
	return not spell.monster and spell.number == LIGHTNING and not Settings.rules.lightning_no_probe


## 49 Blitz (Monster 7): Heldenspruch ohne Probe, gelingt immer (A101 modern: mit Vorab-Probe, dann lief die Darstellung
## schon); Ziel 3 Runden geblendet (AT/PA −6); nicht auf sich selbst. Der Monsterspruch hat eine Probe, seine Darstellung
## lief schon.
func _lightning(context: Dictionary) -> int:
	if context.target == context.caster:
		return ABORTED
	if context.spell.own_test and not probed_lightning(context.spell):
		await view.show_cast(context, true)
	context.target.add_status(&"blinded", 3)
	return SUCCESS


## 54 Plumbumbarum: Gegner AT −3 dauerhaft; Held AT −3 für 5 Runden (45 Ticks)
func _plumbumbarum(context: Dictionary) -> int:
	var target: FightFigure = context.target
	target.add_modifier(&"at", -3, 5 if target.is_hero() else -1, StatusVisuals.LEADEN)
	return SUCCESS


## 51 Eisenrost: Held – Waffe in der rechten Hand zerbricht (nicht −99; der Monsterspruch kostet ohne Waffe 2 AE); Gegner – nur Bewaffnete
## (Vermutung: keine Tiere), dann Waffe zerbrochen: Schaden halbiert (11.5)
func _iron_rust(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target is FightHeroSlot:
		# Nicht auf sich selbst (ohne AE); ohne Waffe oder bei einer unzerbrechlichen misslingt er;
		# eine schon zerbrochene Waffe meldet SPELLS 90 (volle Kosten), sonst SPELLS 92 „%s von %s ist zerbrochen!“
		var slot := target as FightHeroSlot
		if target == context.caster:
			_spells_notice(SPELLS_NOT_ON_SELF)
			return ABORTED
		var held := slot.hero.body.get(FightHeroSlot.RIGHT_HAND) as Weapon
		if held == null and context.spell.monster:
			return MONSTER_NOTHING_COST
		if held == null or held.break_counter == -99:
			return FAILED
		if held.broken:
			_spells_notice(SPELLS_WEAPON_ALREADY_BROKEN)
			return SUCCESS
		var weapon_name := held.with_article(Item.Case.NOMINATIVE, true)
		slot.break_right_hand()
		screen._notice(NltTexts.text("SPELLS", SPELLS_WEAPON_BROKEN) % [weapon_name.left(1).to_upper() + weapon_name.substr(1),
				slot.hero.character_name])
		return SUCCESS
	var enemy := target as FightEnemy
	if not enemy.enemy.armed:   # Gegnerblatt +3 „bewaffnet“ (Dämonen, Untote, Golem … sind keine Tiere und doch unbewaffnet)
		_spells_notice(SPELLS_NO_WEAPON)
	elif enemy.has_status(&"weapon_broken"):
		_spells_notice(SPELLS_WEAPON_ALREADY_BROKEN)
	else:
		enemy.add_status(&"weapon_broken")
		_spells_notice(SPELLS_BARE_HANDS, enemy)
	return SUCCESS


## 22 Krähenruf: Stufe + 2 Krähen, je W20 ≤ 8 und W20 > PA des Ziels → Treffer; Schaden 1 + Treffer
## (Zauberschaden)
func _crows(context: Dictionary) -> int:
	var hits := 0
	for i in context.caster.level() + 2:
		if dice.roll(20) <= 8 and dice.roll(20) > context.target.parry_value():
			hits += 1
	var rest := _absorb_by_gardianum(context.target, 1 + hits)
	var absorbed := 1 + hits - rest
	var damage := mini(rest, _life(context.target))
	var turns := screen.provokes(context.caster, context.target)
	await view.show_damage(view.open_damage(context.caster), context.target, damage, true, absorbed)
	if turns:
		await screen.provoke(context.target)
	return SUCCESS


## 55 Radau: nur mit Hexenbesen (Gegenstand 140) im Gepäck, dann wie Krähenruf; ohne misslingt er (halbe Kosten)
func _racket(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	if caster is FightHeroSlot:
		var hero: Hero = (caster as FightHeroSlot).hero
		var has_broom := training
		for item in hero.backpack.values() + hero.body.values():
			has_broom = has_broom or (item != null and item.item_index == WITCH_BROOM)
		if not has_broom:
			_spells_notice(SPELLS_NO_BROOM)
			return FAILED
	return await _crows(context)


# --- Stärkung und Heilung (KAMPF.md 14.3) ----------------------------------------------------

## Zahl von 1 bis `most` am Schieberegler wählen (`start` steht zuerst da); `describe` beschriftet sie mit Wirkung und
## Kosten. Liefert den Wert oder −1. Zaubert die KI (`context.auto`), gilt ohne Fenster `auto_value` (−1 = Spruch
## abbrechen). Reichen die AE für nichts, kommt eine Meldung.
func _choose_amount(context: Dictionary, most: int, start: int, describe: Callable, auto_value := -1) -> int:
	if context.auto:
		return auto_value
	if most < 1:
		_spells_notice(SPELLS_TOO_LITTLE_AE)
		return -1
	return await screen._choose_amount(SkillListPage.display_name(context.spell.spell_name, false), most, start, describe)


static func _half(value: int) -> int:
	@warning_ignore("integer_division")
	return maxi(1, (value + 1) / 2)


## Probe (eigene Probe = die allgemeine Probe nach der Eingabe) und Darstellung; liefert das Gelingen
func _own_probe(context: Dictionary) -> bool:
	var success := await probe(context)
	await view.show_cast(context, success)
	return success


## 3 Gardianum: AE frei wählbar (1 … AE); eigene Probe, misslungen halbe AE. Der Schild = AE + Stufe ist ein Konto: Er
## fängt magischen Schaden ab, bis es leer ist (`_absorb_by_gardianum`) oder eine Spielrunde (50 Kampfrunden) um ist; in
## DSA2 wirkt er nie (`RuleOptions.gardianum`, A2).
func _gardianum(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var amount := await _choose_amount(context, caster.astral(), _half(caster.astral()), func(v: int) -> String:
		return I18n.t("%d AE") % v if Settings.rules.gardianum == RuleOptions.Gardianum.ORIGINAL \
				else I18n.t(TEXT_SHIELD) % [v, v + caster.level()])
	if amount < 0:
		return ABORTED
	if not await _own_probe(context):
		return _fails(amount >> 1)
	if Settings.rules.gardianum != RuleOptions.Gardianum.ORIGINAL:
		caster.gardianum = amount + caster.level()
		caster.gardianum_rounds = ROUNDS_50
	if Settings.rules.gardianum == RuleOptions.Gardianum.GLOBAL:
		for figure in screen.battlefield.figures_on_board():
			if figure.is_hero() == caster.is_hero():
				MagicDome.flash(figure)
	return amount


## 27 Axxeleratus: einmalig; AT +2, PA +2, BP +4 (höchstens 12) für 10 Runden
func _axxeleratus(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target.has_status(&"axxeleratus"):
		return ABORTED
	target.add_status(&"axxeleratus", ROUNDS_10)
	target.add_modifier(&"at", 2, ROUNDS_10)
	target.add_modifier(&"pa", 2, ROUNDS_10)
	return SUCCESS


## 33 Balsam: LE wählen (Kosten = LE, mindestens 7, höchstens die fehlende LE; die KI heilt die halbe
## fehlende LE); eigene Probe; nicht Tote. Mit weniger als 7 AE heilt er so viele LE, wie der Zaubernde AE hat, und kostet alle
func _balsam(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	var missing := missing_life(target)
	if missing <= 0 or not target.is_alive():
		return ABORTED
	var most := mini(missing, caster.astral())
	var weak := caster.astral() < BALSAM_MIN and not training
	@warning_ignore("integer_division")
	var amount := await _choose_amount(context, most, most, func(v: int) -> String:
		return I18n.t(TEXT_HEAL) % ([most, caster.astral()] if weak else [v, maxi(BALSAM_MIN, v)]), maxi(1, missing / 2))
	if amount < 0:
		return ABORTED
	var cost := maxi(BALSAM_MIN, amount)
	if caster.astral() < cost and not training:
		cost = caster.astral()
		amount = cost
	if not await _own_probe(context):
		return _fails(cost >> 1)
	target.heal(amount)
	screen._refresh_active_hero()
	return cost


## 34 Hexenspeichel: 2 AE je LE; nicht auf sich selbst (SPELLS 20); eigene Probe
func _witch_saliva(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	if target == caster:
		_spells_notice(SPELLS_NO_SELF_SALIVA, caster)
		return ABORTED
	var missing := missing_life(target)
	if missing <= 0:
		return ABORTED
	var most := 0
	while most < missing and GameState.rules.magic.witch_saliva_allowed(most + 1, caster.astral()):
		most += 1
	var amount := await _choose_amount(context, most, most,
			func(v: int) -> String: return I18n.t(TEXT_HEAL) % [v, 2 * v])
	if amount < 0:
		return ABORTED
	if not await _own_probe(context):
		return _fails(amount)
	target.heal(amount)
	screen._refresh_active_hero()
	return 2 * amount


## 35 Klarum Purum: heilt alle Gifte eines Helden, kostet je Gift (`MagicRules.poison_cure_cost`);
## reichen die AE nicht, misslungen. Gegner sind nie vergiftet (SPELLS 21).
func _klarum_purum(context: Dictionary) -> int:
	var target: FightFigure = context.target
	var hero := (target as FightHeroSlot).hero if target is FightHeroSlot else null
	var cost: int = GameState.rules.magic.poison_cure_cost(hero) if hero != null else 0
	if cost == 0:
		_spells_notice(SPELLS_NOT_POISONED, target)
		return ABORTED
	if context.caster.astral() < cost:
		@warning_ignore("integer_division")
		context_failed_cost = cost / 2
		return FAILED
	GameState.rules.magic.cure_poisons(hero)
	_spells_notice(SPELLS_POISON_CURED, target)
	return cost


## 38 Adleraug: Sinnesschärfe +7 (außerhalb des Kampfs wirksam; hier nur vermerkt)
func _adleraug(context: Dictionary) -> int:
	context.caster.add_modifier(&"Sinnesschaerfe", 7)
	return SUCCESS


## 41 Exposami (wie das Stirnband): zeigt die Gegner, die noch zum Kampfplatz unterwegs sind; A98 modern setzt er dazu
## den Zeitgeber des Tages (`ExposamiSense`), die Anzeige der Gegnerwellen erscheint
func _exposami(_context: Dictionary) -> int:
	if not Settings.rules.exposami_without_effect:
		World.timers.start_timer(ExposamiSense.TIMER, Clock.ticks(ExposamiSense.SECONDS))
		screen.update_wave_info()
	screen._notice(arrivals_text(), 2.0)
	await screen.notice_read()
	return SUCCESS


## Die Nachzügler: je Gegnerart die Zahl, „…, … und …“ (FIGHT 66–70); keine: FIGHT 67
func arrivals_text() -> String:
	var counts := {}
	for node in screen.battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy.appear_round > 0 and enemy.is_alive():
			counts[enemy.enemy.monster_id] = counts.get(enemy.enemy.monster_id, 0) + 1
	if counts.is_empty():
		return NltTexts.text("FIGHT", FIGHT_NO_MORE_ENEMIES)
	var parts: Array[String] = []
	for monster: int in counts:
		parts.append(NltTexts.text("FIGHT", FIGHT_COUNT_NAME) % [counts[monster],
			NltTexts.noun(NltTexts.text("MONNAMES", monster), counts[monster] > 1)])
	var text := NltTexts.text("FIGHT", FIGHT_ON_THE_WAY)
	for i in parts.size():
		if i > 0:
			text += NltTexts.text("FIGHT", FIGHT_AND if i == parts.size() - 1 else FIGHT_COMMA)
		text += parts[i]
	return text


## 71 Hagelschlag (A99 modern, `Hailstorm`; im Original Mutabili ohne Wirkung): Hagel auf 3 × 3 Feldern um das Zielfeld,
## jeder dort – Gegner wie Helden – 1W6+4 SP (Gardianum fängt ab)
func _hailstorm(context: Dictionary) -> int:
	var center: Vector2i = context.field
	var area := Hailstorm.area(center)
	await view.show_hail(center, Hailstorm.RADIUS)
	var hit: Array[FightFigure] = []
	for figure in screen.battlefield.figures_on_board():
		if figure.occupied_fields().any(func(field: Vector2i) -> bool: return field in area):
			hit.append(figure)
	if hit.is_empty():
		screen._notice(I18n.t(Hailstorm.TEXT_NOBODY), 1.5)
		await screen.notice_read()
	for figure in hit:
		var single := context.duplicate()
		single.target = figure
		await _spell_damage(single, Hailstorm.DAMAGE_DICE, Hailstorm.DAMAGE_BONUS, 999)
	return SUCCESS


## 45 Chamaeleoni: Gegner-AT gegen den Zaubernden −5, solange er sich nicht bewegt
func _chamaeleoni(context: Dictionary) -> int:
	context.caster.add_status(&"chameleon")
	return SUCCESS


## 46 Duplicatus: Gegner-AT gegen das Ziel halbiert (zweimal gesprochen gedrittelt); endet bei Schaden. Ein drittes Mal
## geht nicht (keine AE)
func _duplicatus(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target.has_status(&"duplicatus2"):
		_spells_notice(SPELLS_ALREADY_DOUBLED, target)
		return ABORTED
	target.add_status(&"duplicatus2" if target.has_status(&"duplicatus") else &"duplicatus")
	return SUCCESS


## 31 Transversalis im Kampf (A97 modern): Der Zaubernde verschwindet und taucht auf dem Zielfeld wieder auf; ein Feld
## hinter dem Rand heißt Flucht. Fesseln und Knoten bleiben zurück, die Tarnung endet wie beim Laufen
func _transversalis(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var field: Vector2i = context.field
	if not _teleport_target(field):
		return ABORTED
	for status: StringName in [&"banned", KNOTTED, &"chameleon"]:
		caster.remove_status(status)
	if field in screen.battlefield.board_fields():
		caster.cell = field
		await view.show_arrival(caster)
	else:
		screen.leave_board(caster)
		view.reset_figure(caster)
	return TRANSVERSALIS_COST


## 78 Brenne toter Stoff im Kampf (A97 und A122): ein Fass brennt, ein Pulverfass explodiert
func _burn(context: Dictionary) -> int:
	if not await _own_probe(context):
		return FAILED
	Audio.play_fx(Fx.spell(BURN))
	screen._close_windows()
	await screen.terrain.ignite(context.field)
	return BURN_COST


## 48 Hexenknoten: Hindernis FIGHTOBJ 91 auf ein freies, begehbares Zielfeld (Darstellungsart 3)
func _witch_knot(context: Dictionary) -> int:
	var field: Vector2i = context.field
	# A97 (Z-23): auf das Feld eines Gegners geknüpft, hält der Knoten ihn eine Runde fest (handelt nicht)
	var held := screen._figure_at(field)
	if held is FightEnemy and not Settings.rules.no_extra_probes:
		held.add_status(KNOTTED, KNOTTED_ROUNDS)
		screen._notice(I18n.t(TEXT_KNOTTED) % (held as FightEnemy).display_name(), 2.0)
		return SUCCESS
	if not field in screen.battlefield.walkable_fields() or screen._figure_at(field) != null:
		return ABORTED
	screen.battlefield.place_object(WITCH_KNOT_OBJECT, field)
	return SUCCESS


## 50 Ecliptifactus. DSA2 (RuleOptions.ecliptifactus_double_damage): Es erscheint kein
## Schatten. Nur mit mehr als 6 AE (sonst SPELLS 140); n Runden wählbar (bis (AE − 5) / 2), Kosten
## 2n + 5; eigene Probe (misslungen die Hälfte). Gelungen: Zähler = n + 1, Meldung
## SPELLS 88 „… Schatten wird lebendig …“. Der Zähler sinkt zu Beginn jeder Phase des Helden
## (`FightHeroSlot.eclipse_left`); solange er läuft, zählt der
## Waffenschaden doppelt. Die Phase kostet er nicht.
## Regelwerk: `_ecliptifactus_shadow`.
func _ecliptifactus(context: Dictionary) -> int:
	if not Settings.rules.ecliptifactus_double_damage:
		return await _ecliptifactus_shadow(context)
	var caster: FightHeroSlot = context.caster
	if caster.astral() <= 6:
		_spells_notice(SPELLS_TOO_LITTLE_AE)
		return ABORTED
	var rounds := await _choose_eclipse_rounds(context)
	if rounds < 0:
		return ABORTED
	if not await _own_probe(context):
		return _fails((2 * rounds + 5) >> 1)
	caster.eclipse_left = rounds + 1
	caster.add_status(&"ecliptifactus")
	# „%s Schatten wird lebendig und unterstützt %s %d Kampfrunden lang.“ Die Satzteile (Genitiv
	# des Namens, Pronomen) setzt das Original über eigene Funktionen zusammen (Vermutung: so).
	var hero := caster.hero
	var pronoun := hero.accusative_pronoun()
	screen._notice(NltTexts.text("SPELLS", SPELLS_ECLIPTIFACTUS) % [Character.genitive(hero.character_name), pronoun,
			rounds], 2.0)
	return 2 * rounds + 5


## 50 Ecliptifactus nach Regelwerk (DSA 3, Vorgabe des Nutzers, ABWEICHUNGEN_DSA2.md A7):
## - n Kampfrunden wählbar, Kosten 2n + 5 wie in DSA2 (Nutzerwunsch 22.12.2026, vorher 5 AE und 2 AE je Spielrunde);
##   eigene Probe (misslungen die Hälfte). Nicht, solange der Held seinen Schatten
##   verloren hat (`Hero.days_without_shadow`) oder schon einer kämpft.
## - Zauberdauer: Der Zaubernde konzentriert sich bis zu seiner nächsten Phase (Zustand
##   `concentrating`); so lange pariert er nicht. Jeder Treffer in dieser Zeit verlangt eine
##   Selbstbeherrschungsprobe; misslingt eine, bricht der Zauber ab (die Hälfte der AE ist verloren,
##   der Rest kommt zurück). Die KI bestellt ihn für höchstens 10 Runden. Zu Beginn seiner nächsten Phase erhebt sich der Schatten
##   (`FightScreen.raise_shadow`), danach handelt der Held normal.
func _ecliptifactus_shadow(context: Dictionary) -> int:
	var caster: FightHeroSlot = context.caster
	if caster.hero.days_without_shadow > 0 or caster.shadow != null or caster.has_status(&"concentrating"):
		return ABORTED
	var rounds := await _choose_eclipse_rounds(context, mini(ROUNDS_10, _eclipse_rounds(caster)))
	if rounds < 1:
		return ABORTED
	if not await _own_probe(context):
		return _fails(shadow_cost(rounds) >> 1)
	caster.add_status(&"concentrating")
	caster.concentration_hits = 0
	caster.shadow_rounds = rounds
	return shadow_cost(rounds)


## So viele Runden bezahlen die AE des Zaubernden höchstens
func _eclipse_rounds(caster: FightFigure) -> int:
	@warning_ignore("integer_division")
	return maxi(0, (caster.astral() - ECLIPSE_COST) / ECLIPSE_ROUND_COST)


func _choose_eclipse_rounds(context: Dictionary, auto_value := -1) -> int:
	var most := _eclipse_rounds(context.caster)
	return await _choose_amount(context, most, mini(ROUNDS_10, most),
			func(v: int) -> String: return I18n.t(TEXT_ROUNDS) % [v, shadow_cost(v)], auto_value)


## 56 Saft Kraft: nicht doppelt; für W20 + 2 Runden AT +5, PA −5, Schaden +5, Kampfrausch;
## Kosten W20 + 2 (Vermutung: derselbe Wurf)
func _sap_of_strength(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target.has_status(&"berserk"):
		return ABORTED
	var rounds := dice.roll(20) + 2
	target.add_status(&"berserk", rounds)
	target.add_modifier(&"at", 5, rounds)
	target.add_modifier(&"pa", -5, rounds)
	target.add_modifier(&"damage", 5, rounds)
	return rounds


## 57 Scharfes Auge: Schuss- und Wurfwaffen +5 für 5 Runden; nicht doppelt
func _sharp_eye(context: Dictionary) -> int:
	var target: FightFigure = context.target
	if target.modifier(&"ranged") > 0:
		return ABORTED
	target.add_modifier(&"ranged", 5, ROUNDS_5)
	return SUCCESS


## 61 Arcano: MR +2 (eine Stunde = bis Kampfende)
func _arcano(context: Dictionary) -> int:
	context.target.add_modifier(&"mr", 2)
	return SUCCESS


## 62 Armatrutz: n wählbar bis √AE (aufgerundet, die Kosten sind dann alle AE), höchstens 9; Kosten n²; eigene Probe
## (misslungen n²/2); RS +n für 50 Runden. Wiederholt gezaubert addieren sich die Boni (A69 DSA2); modern ersetzt der neue den alten
func _armatrutz(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	if context.get("item", false):
		_add_armatrutz(caster, ITEM_ARMOUR, ROUNDS_50)
		return SUCCESS
	var top := mini(9, ceili(sqrt(caster.astral())))
	var n := await _choose_amount(context, top, _half(top),
			func(v: int) -> String: return I18n.t(TEXT_ARMOUR) % [v, mini(v * v, caster.astral())])
	if n < 0:
		return ABORTED
	if not await _own_probe(context):
		return _fails((n * n) >> 1)
	_add_armatrutz(caster, n, ROUNDS_50)
	return n * n


## RS-Bonus eines Armatrutz: modern (A69 aus) ersetzt er einen noch wirkenden, wie im Regelwerk
func _add_armatrutz(caster: FightFigure, value: int, rounds := -1) -> void:
	if not Settings.rules.armatrutz_stacks:
		caster.remove_modifiers(ARMATRUTZ)
	caster.add_modifier(&"rs", value, rounds, ARMATRUTZ)


## 63, 65–70 Eigenschaft steigern: +2 (zwei Stunden = bis Kampfende); nicht auf sich selbst. Wirkt er schon, geschieht
## nichts, die AE sind trotzdem fort
func _raise(context: Dictionary, attribute_key: String) -> int:
	if context.target == context.caster:
		return ABORTED
	var target: FightFigure = context.target
	var hero := (target as FightHeroSlot).hero if target is FightHeroSlot else null
	var source := StringName("raise_" + attribute_key)
	if target.modifiers.any(func(m: Dictionary) -> bool: return m.get("source", &"") == source) \
			or hero != null and hero.attribute_mods.get(attribute_key, 0) > 0:
		screen._notice(NltTexts.text("SPELLS", SPELLS_ALREADY_RAISED) % [target.display_name(),
				NltTexts.text("GLOBLTXT", GLOBL_ATTRIBUTE_NAMES + Character.ATTRIBUTES.find(attribute_key))
					.replace("^", NltTexts.NO_BREAK_SPACE)])
		return SUCCESS
	target.add_modifier(StringName(attribute_key), 2, -1, source)
	return SUCCESS


## 64 Feuerbann: Feuerschaden (Ignifaxius, Feuergeist) halbiert; wirkt er schon, geht er nicht noch einmal (keine AE)
func _fire_ward(context: Dictionary) -> int:
	if context.caster.statuses.has(&"fire_ward") or context.caster is FightHeroSlot \
			and (context.caster as FightHeroSlot).hero.has_spell_state(TimedEffect.Kind.FIRE_WARD):
		_spells_notice(SPELLS_ALREADY_FIRE_WARD, context.caster)
		return ABORTED
	context.caster.add_status(&"fire_ward")
	return SUCCESS


## 80 Dunkelheit: Zeitzustand Typ 19 auf den Zaubernden für (Stufe + 3) Stunden. Solange ihn ein Held der
## Gruppe trägt, ist der Lichtwert −5 (`PartyLight`): AT/PA −4 in jedem Nahkampf (`CombatDSA2.in_darkness`), auch in
## späteren Kämpfen, und die Dungeons sind dunkler
func _darkness(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	if caster is FightHeroSlot:
		var hero := (caster as FightHeroSlot).hero
		var messages: Array[String] = []
		GameState.rules.conditions.add_effect(hero, TimedEffect.Kind.DARKNESS, "", 1, (hero.level + 3) * Clock.HOUR_SECONDS,
			messages)
	return SUCCESS


# --- Beschwörungen (KAMPF.md 14.4) -----------------------------------------------------------

## 18 Furor Blut (`heptagon = false`), 21 Heptagon (`true`): Probe 1 mit Zuschlag W2 + 4 (Heptagon 6); gelingt sie,
## Probe 2 mit demselben W2 − 2 (Heptagon 0); der W2 bestimmt auch, welcher Heshthot kommt. Mit weniger als 13 AE oder bei
## voller Gegnertabelle misslingt der Spruch für 13 AE. Beide gelungen: verbündeter Heshthot (33 AE) bzw. Zant (37 AE); zu wenig AE:
## misslungen für 13 AE. Probe 2 misslungen: 13 AE, bei W6 ≥ 4 ein feindliches Wesen. Probe 1
## misslungen: Furor Blut – bei W6 ≥ 5 ein feindlicher Zant (13 AE), sonst 7 AE; Heptagon – W6 1–3
## nichts (13 AE), 4–5 feindlicher Zant, 6 Erzdämon (26 AE, Heptagon-ZfW −5, max. AE −W(2..40)).
func _summon_demon(context: Dictionary, heptagon: bool) -> int:
	var caster: FightFigure = context.caster
	if caster.astral() < SUMMON_MIN_AE or _enemy_slots_full():
		return await _summoning_fails(context)
	var kind := 2 if heptagon else dice.roll(2)
	if await probe(context, kind + 4):
		var second := await probe(context, kind - 2)
		await view.show_cast(context, true)
		var full := 37 if heptagon else 33
		var monster := ZANT if heptagon else HESHTHOT[kind - 1]
		if second and caster.astral() >= full:
			await _summon(context, monster, true)
			return full
		if not second and dice.roll(6) >= 4:
			await _summon(context, monster, false)
		context_failed_cost = SUMMON_MIN_AE
		return FAILED
	await view.show_cast(context, false)
	var w6 := dice.roll(6)
	if heptagon and w6 == 6:
		_archdemon(caster)
		# A31: im Original erscheint kein Wesen; die Ergänzung ruft einen feindlichen Erzdämon
		if not Settings.rules.archdemon_no_creature and not _enemy_slots_full():
			await _summon_archdemon(context)
		context_failed_cost = 26
		return FAILED
	if (heptagon and w6 >= 4) or (not heptagon and w6 >= 5):
		await _summon(context, ZANT, false)
		context_failed_cost = SUMMON_MIN_AE
		return FAILED
	context_failed_cost = SUMMON_MIN_AE if heptagon else 7
	return FAILED


## Eine Beschwörung misslingt, ehe sie beginnt oder mit der Probe: 13 AE (bzw. alle)
func _summoning_fails(context: Dictionary) -> int:
	await view.show_cast(context, false)
	if context.caster.astral() < SUMMON_MIN_AE:
		_spells_notice(SPELLS_TOO_LITTLE_AE)
	context_failed_cost = SUMMON_MIN_AE
	return FAILED


## Erzdämon (Heptagon, W6 = 6): Heptagon-ZfW −5 (mindestens −18), maximale AE dauerhaft
## −W(2..40) (bleibt über 0); Meldung SPELLS 254
func _archdemon(caster: FightFigure) -> void:
	if not caster is FightHeroSlot:
		return
	var hero: Hero = (caster as FightHeroSlot).hero
	hero.spells["Heptagon"] = maxi(-18, hero.spells.get("Heptagon", 0) - 5)
	var loss := mini(dice.between(2, 40), hero.max_astral - 1)
	hero.max_astral -= loss
	hero.astral_energy = mini(hero.astral_energy, hero.max_astral)
	# Argumente wie im Original: Genitiv, Name, Pronomen (Dativ), AE-Verlust, Pronomen
	var args := [hero.genitive_name(), hero.character_name, hero.dative_pronoun(), loss, hero.dative_pronoun()]
	screen._notice(NltTexts.fill("SPELLS", SPELLS_ARCHDEMON, args, {1: hero, 2: hero, 3: hero, 5: hero}).replace("|", ""),
		3.0)


const TEXT_ARCHDEMON_CRUSHES := "Der Erzdämon braucht Platz. Zermalmt: %s."
const TEXT_ARCHDEMON_NO_PLACE := "Der Erzdämon findet hier keinen Platz und bleibt, wo er ist."


## Ein feindlicher Erzdämon möglichst nahe am Zielfeld (A31, `Archdemon`). Er steht auf vier freien, begehbaren Feldern;
## gibt es keine, sterben Gegner für ihn (nie Helden und ihre Verbündeten). Geht auch das nicht, erscheint er nicht.
func _summon_archdemon(context: Dictionary) -> FightEnemy:
	var place := Archdemon.find_place(screen.battlefield, context.field)
	if place == null:
		screen._notice(I18n.t(TEXT_ARCHDEMON_NO_PLACE), 2.0)
		await screen.notice_read()
		return null
	if not place.victims.is_empty():
		var names := place.victims.map(func(victim: FightEnemy) -> String: return victim.display_name())
		screen._notice(I18n.t(TEXT_ARCHDEMON_CRUSHES) % ", ".join(names), 2.0)
		for victim in place.victims:
			var before := FightScreen.figure_state(victim)
			var life := victim.life
			victim.crush()   # alle zugleich
			screen.log_damage(victim, life, before)
		while place.victims.any(func(victim: FightEnemy) -> bool: return victim.is_playing()):
			await screen.get_tree().process_frame
	var summoned := screen.spawn_enemy_data(Archdemon.create(), "Archdemon", place.field, false)
	await view.show_summon(true, summoned.cell)
	return summoned


## 24 Elementare: 18 AE, misslungen 13; verbündeter Feuergeist; zu wenig AE (unter 18)
## lässt ihn wieder verschwinden (SPELLS 253)
func _elementals(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	if caster.astral() < SUMMON_MIN_AE or _enemy_slots_full() or not await probe(context):
		return await _summoning_fails(context)
	await view.show_cast(context, true)
	if caster.astral() < ELEMENTAL_COST:
		_spells_notice(SPELLS_ELEMENTAL_TOO_WEAK, caster)
		context_failed_cost = SUMMON_MIN_AE
		return FAILED
	await _summon(context, FIRE_SPIRIT, true)
	return ELEMENTAL_COST


## 23 Skelettarius: nur auf einen toten Gegner; an seiner Stelle kämpft ein Zombie für die Helden
func _skelettarius(context: Dictionary) -> int:
	var corpse: FightFigure = context.target
	if corpse == null or corpse.is_alive():
		return ABORTED
	corpse.hide()
	await _summon(context, ZOMBIE, true)
	return SUCCESS


## Beschworenes Wesen erscheinen lassen: auf dem Zielfeld (bzw. dem nächsten freien), mit Blitz,
## beim Zant zufällig mit blauem oder rotem Wirbel (Darstellungsart 7/8)
## Alle 20 Gegnerblätter belegt (auch Tote und Verbündete zählen)
func _enemy_slots_full() -> bool:
	return screen.battlefield.get_node("%Enemies").get_child_count() >= MAX_ENEMY_SLOTS


func _summon(context: Dictionary, monster: int, ally: bool) -> FightEnemy:
	var field: Vector2i = context.field
	var summoned := screen.spawn_enemy(monster, field, ally)
	await view.show_summon(monster == ZANT, summoned.cell)
	return summoned


# --- Monstersprüche (KAMPF.md 14.5) ---------------------------------------------------------

func _has_item(figure: FightFigure, indices: Array[int]) -> bool:
	if not figure is FightHeroSlot:
		return false
	var hero: Hero = (figure as FightHeroSlot).hero
	return indices.any(func(index: int) -> bool: return hero.has_effect_of(index))


## 1 Verwandlung beenden: Versteinerung bzw. Fliegenpilz eines Verbündeten lösen; Kosten W10·5, bei zu wenig AE ohne
## Wirkung alle; gibt es nichts zu lösen, 2 AE
func _monster_end_transformation(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	var cost := MONSTER_NOTHING_COST
	for status: StringName in [&"petrified", &"fly_agaric"]:
		if not target.has_status(status):
			continue
		cost = dice.roll(10) * TRANSFORMATION_FACTOR
		if caster.astral() < cost:
			return caster.astral()
		target.remove_status(status)
		target.update_figure()
	return cost


## 2 Bannbaladin (besänftigt), 3 Böser Blick (verhext, kämpft gegen die Gruppe), 4 Horriphobus
## (flieht) auf einen Helden; die Kristallkugel (264) schützt
func _monster_control(context: Dictionary, status: StringName) -> int:
	if not _has_item(context.target, [CRYSTAL_BALL]):
		_control(context.target, status)
	return SUCCESS


## 5 Axxeleratus: eigene Seite, Attacken +1, AT +1, PA +1, BP ×2
func _monster_axxeleratus(context: Dictionary) -> int:
	var target: FightFigure = context.target
	target.add_status(&"axxeleratus")
	target.add_modifier(&"at", 1)
	target.add_modifier(&"pa", 1)
	target.add_modifier(&"attacks", 1)
	return SUCCESS


## 6 Balsam: heilt die halbe fehlende LE, mindestens 7 und höchstens so viele, wie AE da sind; Kosten = Heilung. Fehlt
## nichts, geht der Spruch nicht (keine AE)
func _monster_balsam(context: Dictionary) -> int:
	@warning_ignore("integer_division")
	var amount := missing_life(context.target) / 2
	if amount <= 0:
		return ABORTED
	amount = mini(maxi(BALSAM_MIN, amount), context.caster.astral())
	context.target.heal(amount)
	return amount


## 10 Ignifaxius: Stufe·W6; Ringe und Feuerbann halbieren jeder für sich; der Zaubernde zahlt den ganzen Wurf (höchstens
## seine AE); Folgen wie Spruch 53
func _monster_ignifaxius(context: Dictionary) -> int:
	if context.target == null:
		return await _fire_at_barrel(context)
	_mirror(context)
	var caster: FightFigure = context.caster
	var target: FightFigure = context.target
	var n := maxi(1, caster.level())
	var protections := 1 if _has_item(target, PROTECTION_RINGS) or _has_promised_item(target, FIRE_AMULET) else 0
	if target.has_status(&"fire_ward"):
		protections += 1
	var damage := await _spell_damage(context, n, 0, caster.astral(), 1, false, protections)
	_ignifaxius_after(context, damage, n)
	return maxi(1, context.rolled)


## 11 Plumbumbarum: AT −3 (gegen Helden für eine Stunde = bis Kampfende)
func _monster_plumbumbarum(context: Dictionary) -> int:
	context.target.add_modifier(&"at", -3, -1, StatusVisuals.LEADEN)
	return SUCCESS


## 12 Saft Kraft: AT +5, PA −5, Schaden +5, Kampfrausch; Kosten W20
func _monster_sap_of_strength(context: Dictionary) -> int:
	var target: FightFigure = context.target
	target.add_status(&"berserk")
	target.add_modifier(&"at", 5)
	target.add_modifier(&"pa", -5)
	target.add_modifier(&"damage", 5)
	return dice.roll(20)


## 13 Armatrutz: RS + k mit k = W(1..n), n = √AE; Kosten k²
func _monster_armatrutz(context: Dictionary) -> int:
	var caster: FightFigure = context.caster
	var k := dice.between(1, maxi(1, int(sqrt(caster.astral()))))
	_add_armatrutz(caster, k)
	return k * k
