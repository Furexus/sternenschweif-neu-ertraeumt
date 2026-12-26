class_name ChestLock
extends RefCounted
## Truhen öffnen und leeren (Feldobjekt `Chest`, Ablauf wie im Original, `docs/regeln/DUNGEONS.md` §2;
## Blick auf die Truhe bzw. Engine-Funktion `chest(n)` der Ereignisse):
##
## - Unverschlossen und Schlosstyp ≠ 15 → offen; mehr als 10 Versuche → vorher CH0.
## - Sonderöffnung (Gußeisenschlüssel bzw. Ordensburg-Auftrag) entscheidet allein.
## - Schlosstyp 11/13 mit dem Schlüssel in der Gruppe → CH16, offen.
## - Sonst CH18 mit Gewalt (KK ≥ Schwelle), Schloss knacken (Dietriche, Probe ≥ 0), Foramen (AE ≥ 6 und
##   Zauberprobe > 0 → −6 AE, sonst −3 AE). Misslingt es, wirkt die Falle bzw. kommt der Fehlschlagtext,
##   danach die Jähzorn-Probe (wie bei Türen, W3 LE, mindestens 1 LE bleibt).
## - Offen: Inhalt Stück für Stück (CH9, Anzahl CH10), Geld (CH26), leer (CH3), danach CH27.
##
## Der Zustand jeder Truhe (Versuche, offen, Rest) bleibt mit dem Feldobjekt im Ortszustand (`Chest.PERSISTENT`).

const LOCKPICKS := DoorLock.LOCKPICKS
const LOCKPICKING := DoorLock.LOCKPICKING
const FORAMEN := DoorLock.FORAMEN
const SPELL_COST := DoorLock.SPELL_COST
const FAILED_SPELL_COST := DoorLock.FAILED_SPELL_COST
const ANNOYED_AFTER := 10
## Schlosstyp, der ohne Schlüssel bzw. Sonderöffnung nie aufgeht, auch unverschlossen
const SEALED_TYPE := 15
const KEY_TYPES: Array[int] = [11, 13]
## Schwierigkeit je Schlosstyp: Gewalt KK ≥, Zuschlag Schloss knacken, Zuschlag Foramen
const DIFFICULTY: Array[Array] = [[11, 0, 3], [12, 3, 5], [13, 6, 6], [14, 4, 8], [15, 8, 10],
	[16, 12, 12], [17, 5, 10], [18, 10, 15], [19, 15, 20], [20, 6, 12], [20, 10, 18], [20, 18, 27],
	[21, 30, 49], [99, 99, 99], [99, 99, 99], [99, 99, 99]]
## Sonderöffnung 0: Gußeisenschlüssel bzw. Kupferscheibe; 1: Ordensburg-Auftrag
const CAST_IRON_KEY := 273
const COPPER_DISC := 120
const ORDER_QUEST_FLAG := &"lowangen_order_castle_quest_state"
const ORDER_QUEST_RUNNING := 2
## Falle beim Zauberkundigen (Heldentyp ab 7): Bannstaub
const MAGE_CLASS := 7

# CHEST.LTX
const TEXT_NOT_AGAIN := 0
const TEXT_NO_LOCKPICKS := 1
const TEXT_PICK_FAILED := 2
const TEXT_EMPTY := 3
const TEXT_NO_CASTER := 4
const TEXT_FORAMEN_FAILED := 5
const TEXT_FORCE_FAILED := 6
const TEXT_WHO_CASTS := 7
const TEXT_TANTRUM := 8
const TEXT_FOUND := 9
const TEXT_HOW_MANY := 10
const TEXT_GAS := 11
const TEXT_LIGHT_INJURY := 12
const TEXT_STUCK := 13
const TEXT_THORN := 14
const TEXT_IGNIFAXIUS := 15
const TEXT_KEY := 16
const TEXT_WAR_CHEST := 17
const TEXT_WHAT := 18
const TEXT_FORCE := 19
const TEXT_PICK := 20
const TEXT_FORAMEN := 21
const TEXT_BANE_DUST := 22
const TEXT_SPECIAL_OPEN := 23
const TEXT_SPECIAL_WRONG := 24
const TEXT_SPECIAL_NONE := 25
const TEXT_MONEY := 26
const TEXT_NOTHING_LEFT := 27
const TEXT_SPECIAL_REFUSED := 28
const TEXT_SPECIAL_AGAIN := 29

enum Result { CANCELLED = -1, FAILED, OPENED }



## Truhe öffnen (falls nötig) und leeren lassen
## Geräusch der geöffneten Truhe (eigener Klang, nicht im Original)
const SOUND_OPEN := "explore_chest_open"


static func open(chest: Chest, heroes: Array[Hero]) -> void:
	var leader := DoorLock.first_marching(heroes)
	if leader == null:
		return
	if chest.locked or chest.lock_type == SEALED_TYPE:
		if not await _unlock(chest, leader, heroes):
			return
		chest.locked = false
	Audio.play_sound(SOUND_OPEN)
	if chest.message:
		await _say(TEXT_WAR_CHEST, [])
		chest.message = false
	await _take(chest, heroes)


static func _unlock(chest: Chest, leader: Hero, heroes: Array[Hero]) -> bool:
	if chest.attempts > ANNOYED_AFTER:
		await _say(TEXT_NOT_AGAIN, [leader.character_name])
	if chest.special >= 0:
		chest.attempts += 1
		return await _special(chest, leader, heroes)
	if chest.lock_type in KEY_TYPES:
		for key in chest.keys:
			var holder := DoorLock.carrier_of(key.item_index, heroes) if key != null else null
			if holder != null:
				await _say(TEXT_KEY, [holder.character_name, key.item_name])
				return true
	var options := [TEXT_FORCE, TEXT_PICK, TEXT_FORAMEN].map(_text)
	var choice: int = await _ui().choose(_text(TEXT_WHAT), options)
	var actor := leader
	var result := Result.CANCELLED
	match choice:
		0:
			result = await _force(chest, leader, heroes)
		1:
			actor = DoorLock.carrier_of(LOCKPICKS, heroes)
			result = await _pick(chest, actor, heroes)
		2:
			actor = await _choose_caster(heroes)
			if actor != null:
				result = await _foramen(chest, actor, heroes)
	if result == Result.FAILED and actor != null and not actor.dead:
		await _tantrum(chest, actor)
	return result == Result.OPENED


static func _force(chest: Chest, hero: Hero, heroes: Array[Hero]) -> Result:
	chest.attempts += 1
	if hero.attribute("KK") >= DIFFICULTY[chest.lock_type][0]:
		return Result.OPENED
	await _fail(chest, TEXT_FORCE_FAILED, hero, heroes)
	return Result.FAILED


static func _pick(chest: Chest, hero: Hero, heroes: Array[Hero]) -> Result:
	if hero == null:
		await _say(TEXT_NO_LOCKPICKS, [])
		return Result.CANCELLED
	chest.attempts += 1
	var checks := GameState.rules.checks
	if checks.succeeded(checks.skill(hero, LOCKPICKING, DIFFICULTY[chest.lock_type][1]), true):
		return Result.OPENED
	await _fail(chest, TEXT_PICK_FAILED, hero, heroes)
	return Result.FAILED


static func _foramen(chest: Chest, hero: Hero, heroes: Array[Hero]) -> Result:
	chest.attempts += 1
	var spell := Database.spell(FORAMEN)
	if hero.astral_energy >= SPELL_COST and spell != null \
			and GameState.rules.checks.spell(hero, spell, DIFFICULTY[chest.lock_type][2]) > 0:
		hero.change_astral(-SPELL_COST)
		return Result.OPENED
	hero.change_astral(-FAILED_SPELL_COST)
	await _fail(chest, TEXT_FORAMEN_FAILED, hero, heroes)
	return Result.FAILED


static func _choose_caster(heroes: Array[Hero]) -> Hero:
	var casters: Array[Hero] = []
	casters.assign(heroes.filter(func(hero: Hero) -> bool: return hero != null and hero.can_act() and hero.is_spellcaster()))
	if casters.is_empty():
		await _say(TEXT_NO_CASTER, [])
		return null
	var names: Array = casters.map(func(hero: Hero) -> String: return hero.character_name)
	var index: int = await _ui().choose(_text(TEXT_WHO_CASTS), names)
	return casters[index] if index >= 0 else null


## Sonderöffnungen. 0: Die Texte sagen, dass die Kupferscheibe in den Deckel gelegt und der Gußeisenschlüssel gedreht wird
## (CHEST 23), bzw. dass der Schlüssel allein nicht dreht (24). Das Original öffnet schon mit dem Schlüssel allein und
## zeigt 24 dem, der nur die Scheibe hat (vertauscht, G15.4 F46, behoben): offen mit Schlüssel und Scheibe, nur der
## Schlüssel → 24 (die Falle der Truhe folgt), kein Schlüssel → 25
static func _special(chest: Chest, leader: Hero, heroes: Array[Hero]) -> bool:
	match chest.special:
		0:
			var key_holder := DoorLock.carrier_of(CAST_IRON_KEY, heroes)
			if key_holder == null:
				await _say(TEXT_SPECIAL_NONE, [])
				return false
			if DoorLock.carrier_of(COPPER_DISC, heroes) != null:
				await _say(TEXT_SPECIAL_OPEN, [key_holder.character_name, key_holder.character_name])
				return true
			await _say(TEXT_SPECIAL_WRONG, [key_holder.character_name, key_holder.character_name])
			return false
		1:
			if GameState.world.flag(ORDER_QUEST_FLAG) == ORDER_QUEST_RUNNING:
				if chest.attempts >= 2:
					await _say(TEXT_SPECIAL_AGAIN, [leader.character_name])
				return true
			await _say(TEXT_SPECIAL_REFUSED, [leader.character_name])
	return false


## Schaden einer Falle mit dem Schwierigkeitsgrad (G13.1d)
static func _trap_damage(amount: int) -> int:
	return Difficulty.scaled(amount, GameState.difficulty.trap_damage_percent)


## Fallen bei einem misslungenen Versuch (0 leichte Verletzung, 1 Gas, 2 Giftdorn, 3 Ignifaxius,
## 4 Bannstaub beim Zauberkundigen); ohne Falle bzw. wenn sie nicht mehr wirkt der Fehlschlagtext
static func _fail(chest: Chest, text: int, hero: Hero, _heroes: Array[Hero]) -> void:
	var first: bool = chest.attempts <= 1
	var messages: Array[String] = []
	var dice := GameState.rules.dice
	match chest.trap:
		0:
			if first:
				await _say(TEXT_LIGHT_INJURY, [hero.character_name])
				GameState.rules.conditions.damage(hero, _trap_damage(dice.about(I18n.t("%s: Schaden durch die Falle") % hero.character_name).sum(2, 6)), messages)
			else:
				await _say(TEXT_STUCK, [])
		1:
			await _say(TEXT_GAS, [hero.character_name])
			GameState.rules.conditions.damage(hero, _trap_damage(dice.about(I18n.t("%s: Schaden durch die Falle") % hero.character_name).sum(2, 6)), messages)
		2:
			if first:
				await _say(TEXT_THORN, [hero.character_name])
				GameState.rules.conditions.damage(hero, _trap_damage(dice.about(I18n.t("%s: Schaden durch die Falle") % hero.character_name).sum(3, 6)), messages)
			else:
				await _say(TEXT_STUCK, [])
		3:
			if chest.attempts <= 2:
				await _say(TEXT_IGNIFAXIUS, [hero.character_name])
				GameState.rules.conditions.damage(hero, _trap_damage(dice.about(I18n.t("%s: Schaden durch die Falle") % hero.character_name).sum(5, 6)), messages)
			else:
				await _say(TEXT_STUCK, [])
		4:
			if first and int(hero.hero_class) >= MAGE_CLASS:
				await _say(TEXT_BANE_DUST, [hero.character_name, hero.character_name])
				if not hero.dead and hero.active_poison() == 0:
					GameState.rules.conditions.poison(hero, Hero.Poison.BANEDUST)
				World.clock.advance(5 * 60)
			else:
				await _say(TEXT_STUCK, [])
		_:
			await _say(text, [hero.character_name])
	for line in messages:
		await _ui().message(line)


## Jähzorn-Probe mit Erleichterung um die Versuche: gelungen → Wutausbruch, W3 LE, mindestens 1 LE bleibt
static func _tantrum(chest: Chest, hero: Hero) -> void:
	if GameState.rules.checks.attribute(hero, "JZ", -int(chest.attempts)) <= 0:
		return
	await _say(TEXT_TANTRUM, [hero.character_name])
	var damage := mini(GameState.rules.dice.about(I18n.t("%s: Schaden im Jähzorn") % hero.character_name).between(1, 3), hero.life - 1)
	var messages: Array[String] = []
	GameState.rules.conditions.damage(hero, damage, messages)


## Inhalt nehmen: Gegenstand wählen, bei mehreren die Anzahl; Geld am Ende; leer → CH3. Der Rest kommt als neue
## Liste zurück in die Truhe (die Einträge der Kartenszene bleiben unverändert).
static func _take(chest: Chest, heroes: Array[Hero]) -> void:
	var contents: Array[ItemStack] = []
	for stack in chest.contents:
		if stack != null and stack.item != null and stack.count > 0:
			contents.append(ItemStack.of(stack.item, stack.count))
	if contents.is_empty() and chest.money_silver == 0:
		await _say(TEXT_EMPTY, [])
		return
	while not contents.is_empty():
		var names: Array = contents.map(func(entry: ItemStack) -> String:
			return "%d x %s" % [entry.count, entry.item.item_name] if entry.count > 1 else entry.item.item_name)
		var index: int = await _ui().choose(_text(TEXT_FOUND), names)
		if index < 0:
			break
		var stack: ItemStack = contents[index]
		var count := stack.count
		if count > 1:
			count = await _ui().number(_text(TEXT_HOW_MANY), 1, count)
			if count == Ui.CANCELLED:
				continue
		var taken := _give(stack.item.item_index, count, heroes)
		stack.count -= taken
		if stack.count <= 0:
			contents.erase(stack)
		chest.contents = contents.duplicate()
		if taken < count:
			break
	chest.contents = contents
	if chest.money_silver > 0:
		await _say(TEXT_MONEY, [chest.money_silver])
		GameState.rules.trade.receive(GameState.active(), int(chest.money_silver) * 10)
		chest.money_silver = 0
	if chest.contents.is_empty():
		await _say(TEXT_NOTHING_LEFT, [])


## Gegenstand in die Rucksäcke (Dukaten als Geld); liefert, wie viele Platz fanden
static func _give(item_index: int, count: int, heroes: Array[Hero]) -> int:
	if item_index == Database.MONEY_ITEM:
		GameState.rules.trade.receive(GameState.active(), count * 100)
		return count
	var item := Database.item(item_index)
	if item == null:
		return count
	var left := count
	# wie `ItemRules.give`: auf vorhandene Stapel bis 99, Höchstlast; meldet den Erhalt selbst
	for hero in heroes:
		if hero == null or not hero.can_act() or left <= 0:
			continue
		left -= GameState.rules.items.give(hero, item, left)
	return count - left


static func _say(index: int, args: Array) -> void:
	var text := _text(index)
	await _ui().message(NltTexts.format(text, args) if not args.is_empty() else text)


static func _text(index: int) -> String:
	return NltTexts.text("CHEST", index)


## Rückfragen über die aktive Umsetzung (`Ui.dialogs`, G18.10)
static func _ui() -> Dialogs:
	return Ui.dialogs
