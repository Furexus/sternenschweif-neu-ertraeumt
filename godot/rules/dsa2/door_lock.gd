class_name DoorLock
extends RefCounted
## Türen öffnen (DOOR.DAT, Ablauf wie im Original,
## `docs/regeln/DUNGEONS.md` §3, `docs/formate/KARTENSZENEN.md`):
##
## - Trägt ein Held einen der Schlüssel, geht die Tür ohne Text auf (Zustand „geöffnet“).
## - Sonst DOOR.LTX 3 „Was wollt Ihr tun?“ mit Gewalt, Schloss knacken, Foramen, Claudibus.
## - Gewalt macht der erste marschfähige Held: KK ≥ halbe Gewalt-Schwelle → eingeschlagen.
## - Schloss knacken macht der erste Held mit Dietrichen (Gegenstand 35): Talentprobe ≥ 0.
## - Foramen/Claudibus: Held wählen, AE ≥ 6 und Zauberprobe > 0 → −6 AE, sonst −3 AE.
##   Claudibus versiegelt die Tür (bleibt zu) und zählt nicht als Versuch.
## - Misslingt ein Versuch, wirkt die Falle bzw. kommt der Fehlschlagtext; danach Jähzorn-Probe
##   (Erschwernis − Versuche) mit Selbstverletzung.
##
## Die Fenster kommen von `Ui` (Liste im 9-Rect-Rahmen, Hinweis); Prüfungen setzen in `dialogs`
## ein Double mit denselben Methoden ein.

const LOCKPICKS := 35
## Zwergengoldschlüssel (280): öffnet mit A92 modern jede Tür
const DWARF_GOLD_KEY := 280
const LOCKPICKING := "Schloesser knacken"
const FORAMEN := "Foramen"
const CLAUDIBUS := "Claudibus"
const SPELL_COST := 6
const FAILED_SPELL_COST := 3
## Mehr Versuche als hier: vorher ein genervter Ausruf
const ANNOYED_AFTER := 10
## Schwierigkeit je Schlosstyp: Gewalt-Schwelle (beim Laden halbiert), Zuschlag
## Schloss knacken, Zuschlag Foramen/Claudibus
const DIFFICULTY: Array[Array] = [[11, 0, 3], [12, 3, 5], [13, 6, 6], [14, 4, 8], [15, 8, 10],
	[16, 12, 12], [17, 5, 10], [18, 10, 15], [19, 15, 20], [20, 6, 12], [20, 10, 18], [22, 18, 27],
	[22, 30, 49], [49, 99, 99], [49, 99, 99], [49, 99, 99]]

# DOOR.LTX
const TEXT_NOT_AGAIN := 0
const TEXT_BROKEN := 1
const TEXT_NOT_AGAIN_SEALED := 2
const TEXT_WHAT := 3
const TEXT_FORCE := 4
const TEXT_PICK := 5
const TEXT_FORAMEN := 6
const TEXT_CLAUDIBUS := 7
const TEXT_PICK_FAILED := 8
const TEXT_NO_LOCKPICKS := 9
const TEXT_WHO_CASTS := 10
const TEXT_FORAMEN_FAILED := 11
const TEXT_NO_CASTER := 12
const TEXT_FORCE_FAILED := 13
const TEXT_TANTRUM := [14, 15, 16]
const TEXT_CLAUDIBUS_FAILED := 18
const TEXT_TRAP := 19
const TEXT_CLAUDIBUS_DONE := 20
const TEXT_NOT_OPENED := 21
## LE-Verlust je Wutausbruch (W3, W6, W9) und die Falle (10–20 LE je Held)
const TANTRUM_DICE := [3, 6, 9]
const TRAP_DAMAGE := Vector2i(10, 20)

enum Result { CANCELLED = -1, FAILED, OPENED }

## A97 (Z-20): Claudibus auf der Flucht – in den Blutzinnen sinkt der Alarm um eine Stufe (Vollalarm vorbei, sonst
## Lärmzähler −50), im Phex-Tempel kann der Poltergeist nicht mehr folgen; je Tür einmal (erst beim Versiegeln)
const ALARM_NOISE_DROP := 50
## Karte → [Alarmmerker, Lärmzähler] („" = keiner)
const FORTRESS_ALARMS := {"BLUT1": [&"blut1_full_alarm", &"blut1_alarm_counter"],
	"BLUT2": [&"blut2_alarm", &"blut_sneak_alarm_counter"], "BLUT3": [&"blut3_alarm", &""]}
const POLTERGEIST_STATE := &"phextempel_poltergeist_state"
const TEXT_ALARM_DOWN := "Hinter der versiegelten Tür verklingen die Rufe der Wachen. Die Verfolger haben Eure Spur verloren – der Alarm lässt nach."
const TEXT_NOISE_DOWN := "Hinter der versiegelten Tür bleibt es still. Wer Euch gehört haben mag, sucht nun auf der falschen Seite."
const TEXT_POLTERGEIST_LOCKED := "Ein wütendes Heulen dringt durch die versiegelte Tür, dann ein Poltern, als würfe jemand Möbel gegen das Holz – doch die Tür hält. Der Poltergeist kann Euch nicht mehr folgen; Helm und Schild bleiben bei Euch."



## Die Gruppe `heroes` versucht `door` zu öffnen. true = die Tür ist danach offen.
static func try_open(door: Door, heroes: Array[Hero]) -> bool:
	if door.is_open():
		if door.state == Door.State.BROKEN:
			await _say(TEXT_BROKEN, [])
		return true
	if door.trigger_only:
		if door.trigger_text_file.is_empty():
			await _say(TEXT_NOT_OPENED, [])
		else:
			await _ui().message(NltTexts.text(door.trigger_text_file, door.trigger_text_index))
		return false
	var leader := first_marching(heroes)
	if leader == null:
		return false
	if door.attempts > ANNOYED_AFTER:
		await _say(TEXT_NOT_AGAIN_SEALED if door.state == Door.State.SEALED else TEXT_NOT_AGAIN,
				[leader.character_name])
	if key_holder(door, heroes) != null:
		door.state = Door.State.UNLOCKED
		return true
	var options := [TEXT_FORCE, TEXT_PICK, TEXT_FORAMEN, TEXT_CLAUDIBUS].map(_text)
	var choice: int = await _ui().choose(_text(TEXT_WHAT), options)
	var actor := leader
	var result := Result.CANCELLED
	match choice:
		0:
			result = await _force(door, leader, heroes)
		1:
			actor = carrier_of(LOCKPICKS, heroes)
			result = await _pick(door, actor, heroes)
		2, 3:
			actor = await _choose_caster(heroes)
			if actor != null and choice == 2:
				result = await _foramen(door, actor, heroes)
			elif actor != null:
				result = await _claudibus(door, actor, heroes)
	if result == Result.FAILED and actor != null and not actor.dead:
		await _tantrum(door, actor)
	return result == Result.OPENED


## Erster Held, der handeln kann
static func first_marching(heroes: Array[Hero]) -> Hero:
	for hero in heroes:
		if hero != null and hero.can_act():
			return hero
	return null


## Held, der einen Schlüssel der Tür trägt, sonst null. Mit A92 modern öffnet der Zwergengoldschlüssel jede Tür, wie
## sein Analüs sagt (nicht die, die nur ein Ereignis öffnet)
static func key_holder(door: Door, heroes: Array[Hero]) -> Hero:
	for key in door.keys:
		if key != null:
			var holder := carrier_of(key.item_index, heroes)
			if holder != null:
				return holder
	if not Settings.rules.analysis_items_without_effect:
		return carrier_of(DWARF_GOLD_KEY, heroes)
	return null


## Erster handlungsfähige Held, der Gegenstand `item_index` trägt (Körper oder Rucksack; Schlüssel
## auch am Schlüsselbund, `ItemRules.carries`)
static func carrier_of(item_index: int, heroes: Array[Hero]) -> Hero:
	for hero in heroes:
		if hero != null and hero.can_act() and GameState.rules.items.carries(hero, item_index):
			return hero
	return null


## Gewalt: Versuch zählen, Geräusch, KK gegen die halbe Schwelle des Schlosses
static func _force(door: Door, hero: Hero, heroes: Array[Hero]) -> Result:
	door.attempts += 1
	Audio.play_fx(Fx.DOOR_FORCE)
	if hero.attribute("KK") >= DIFFICULTY[door.lock_type][0] / 2:
		door.state = Door.State.BROKEN
		return Result.OPENED
	await _fail(door, TEXT_FORCE_FAILED, hero, heroes)
	return Result.FAILED


static func _pick(door: Door, hero: Hero, heroes: Array[Hero]) -> Result:
	if hero == null:
		await _say(TEXT_NO_LOCKPICKS, [])
		return Result.CANCELLED
	door.attempts += 1
	var checks := GameState.rules.checks
	if checks.succeeded(checks.skill(hero, LOCKPICKING, DIFFICULTY[door.lock_type][1]), true):
		door.state = Door.State.UNLOCKED
		return Result.OPENED
	await _fail(door, TEXT_PICK_FAILED, hero, heroes)
	return Result.FAILED


static func _foramen(door: Door, hero: Hero, heroes: Array[Hero]) -> Result:
	door.attempts += 1
	if hero.astral_energy >= SPELL_COST and _spell(hero, FORAMEN, door) > 0:
		hero.change_astral(-SPELL_COST)
		door.state = Door.State.UNLOCKED
		return Result.OPENED
	hero.change_astral(-FAILED_SPELL_COST)
	await _fail(door, TEXT_FORAMEN_FAILED, hero, heroes)
	return Result.FAILED


## Versiegelt die Tür; die Verdopplung der Schwellen im Original gilt nur für den laufenden
## Versuch (die Werte werden bei jedem Öffnen neu aus der Tabelle gelesen) und fehlt deshalb hier
static func _claudibus(door: Door, hero: Hero, heroes: Array[Hero]) -> Result:
	if hero.astral_energy >= SPELL_COST and _spell(hero, CLAUDIBUS, door) > 0:
		hero.change_astral(-SPELL_COST)
		var first := door.state != Door.State.SEALED
		door.state = Door.State.SEALED
		await _say(TEXT_CLAUDIBUS_DONE, [hero.character_name])
		if first:
			await _sealed_on_flight()
		return Result.CANCELLED
	hero.change_astral(-FAILED_SPELL_COST)
	await _fail(door, TEXT_CLAUDIBUS_FAILED, hero, heroes)
	return Result.FAILED


## A97 (Z-20): Wirkung einer frisch versiegelten Tür auf der Flucht
static func _sealed_on_flight() -> void:
	if Settings.rules.no_extra_probes:
		return
	var party := GameState.active()
	var world := GameState.world
	if FORTRESS_ALARMS.has(party.map):
		var alarm: Array = FORTRESS_ALARMS[party.map]
		if world.flag(alarm[0]) != 0:
			world.set_flag(alarm[0], 0)
			if alarm[1] != &"":
				world.set_flag(alarm[1], 0)
			await _ui().message(TranslationServer.translate(I18n.t(TEXT_ALARM_DOWN)))
		elif alarm[1] != &"" and world.flag(alarm[1]) > 0:
			world.set_flag(alarm[1], maxi(world.flag(alarm[1]) - ALARM_NOISE_DROP, 0))
			await _ui().message(TranslationServer.translate(I18n.t(TEXT_NOISE_DOWN)))
	elif party.map == "PHEXTEMP" and world.flag(POLTERGEIST_STATE) == 1 and party.marks.get(MagicDSA2.POLTERGEIST_MARK, false):
		world.set_flag(POLTERGEIST_STATE, 2)
		party.marks.erase(MagicDSA2.POLTERGEIST_MARK)
		await _ui().message(TranslationServer.translate(I18n.t(TEXT_POLTERGEIST_LOCKED)))


## Zauberprobe: Trio des Spruchs, Zuschlag = Foramen-Wert des Schlosses − Zauberwert
static func _spell(hero: Hero, spell_name: String, door: Door) -> int:
	var spell := Database.spell(spell_name)
	if spell == null:
		push_error("DoorLock: Zauber '%s' fehlt" % spell_name)
		return CheckRules.FAILED
	return GameState.rules.checks.spell(hero, spell, DIFFICULTY[door.lock_type][2])


## Wer spricht den Foramen? die Zauberkundigen der Gruppe (DOOR.LTX 10,
## im Original auch für den Claudibus); keiner: DOOR.LTX 12
static func _choose_caster(heroes: Array[Hero]) -> Hero:
	var casters: Array[Hero] = heroes.filter(func(hero: Hero) -> bool:
		return hero != null and hero.can_act() and hero.is_spellcaster())
	if casters.is_empty():
		await _say(TEXT_NO_CASTER, [])
		return null
	var names: Array = casters.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int = await _ui().choose(_text(TEXT_WHO_CASTS), names)
	return casters[index] if index >= 0 else null


## Misslungener Versuch: Falle (verletzt jeden Helden der Gruppe; entschärft geschieht nichts, F155) oder Fehlschlagtext
static func _fail(door: Door, text: int, hero: Hero, heroes: Array[Hero]) -> void:
	if door.trapped and not door.trap_disarmed_flag.is_empty() and GameState.world.flag(door.trap_disarmed_flag) != 0:
		await _say(TEXT_NOT_OPENED, [])
		return
	if door.trapped:
		await _say(TEXT_TRAP, [])
		var messages: Array[String] = []
		var percent := GameState.difficulty.trap_damage_percent
		GameState.rules.conditions.damage_group(heroes, Vector2i(Difficulty.scaled(TRAP_DAMAGE.x, percent),
			Difficulty.scaled(TRAP_DAMAGE.y, percent)), messages)
		for line in messages:
			await _ui().message(line)
		return
	await _say(text, [hero.character_name])


## Jähzorn-Probe mit Erleichterung um die Versuche: gelungen → Wutausbruch, W3/W6/W9 LE, höchstens
## bis auf 1 LE
static func _tantrum(door: Door, hero: Hero) -> void:
	if GameState.rules.checks.attribute(hero, "JZ", -door.attempts) <= 0:
		return
	var roll := GameState.rules.dice.about(I18n.t("%s: Heftigkeit des Jähzorns") % hero.character_name).between(1, 100)
	var level := 0 if roll <= 60 else (1 if roll <= 80 else 2)
	await _say(TEXT_TANTRUM[level], [hero.character_name], {1: hero})
	var damage := mini(GameState.rules.dice.about(I18n.t("%s: Schaden im Jähzorn") % hero.character_name).between(1, TANTRUM_DICE[level]), hero.life - 1)
	var messages: Array[String] = []
	GameState.rules.conditions.damage(hero, damage, messages)


static func _say(index: int, args: Array, heroes := {}) -> void:
	var text := _text(index)
	await _ui().message(NltTexts.fill("DOOR", index, args, heroes) if not args.is_empty() else text)


static func _text(index: int) -> String:
	return NltTexts.text("DOOR", index)


## Rückfragen über die aktive Umsetzung (`Ui.dialogs`, G18.10)
static func _ui() -> Dialogs:
	return Ui.dialogs
