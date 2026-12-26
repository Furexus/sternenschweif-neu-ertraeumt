extends Node
## Verbesserte Kampf-KI (A6, A132; `FightAggro`, `FightMorale`, `FightTactics`, `FightHeroMagic`): Zorn und Entfernung bei der
## Zielwahl, Wesensarten, Moral der Gegner, Heiltränke, Sichern, Rückzug und Zauberwahl im Computerkampf, Speichern und Laden.
## Die Wirkung im ganzen Kampf zeigt `MeasureFights.tscn`.
##
##     Godot --headless --path godot res://tests/CheckFightBehaviour.tscn

const FIGHT := 77
const POTION := 145

var errors := 0


func _ready() -> void:
	Settings.persist = false
	Settings.rules.apply_preset(RuleOptions.Preset.RECOMMENDED)
	GameState.rules.dice.set_seed(3)
	seed(3)
	await _check_aggro()
	await _check_kinds()
	await _check_morale()
	await _check_heroes()
	await _check_magic()
	await _check_powder()
	await _check_donkey()
	await _check_doors()
	_check_ice()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _expect(ok: bool, caption: String) -> void:
	print(("  ok     " if ok else "  FEHLER ") + caption)
	errors += int(not ok)


func _open(restore := {}, number := FIGHT) -> FightScreen:
	if restore.is_empty():
		GameState.new_game()
		GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	var options := {"fight": load(Database.fight_scene_path(number)), "number": number}
	if not restore.is_empty():
		options = {"fight": FightSave.scene_for(restore), "restore": restore}
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	screen.notice_ms = 30
	add_child(screen)
	for i in 400:
		if screen.mode == FightScreen.Mode.MENU:
			break
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	screen.queue_free()
	await get_tree().process_frame


func _foes(screen: FightScreen) -> Array:
	return screen._enemies_on_board().filter(func(enemy: FightEnemy) -> bool: return not enemy.fights_for_heroes())


func _heroes(screen: FightScreen, caster: bool) -> Array:
	return screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool: return slot.is_capable() and slot.hero.is_spellcaster() == caster)


## Freie Felder, die nächsten zu `center` zuerst
func _free(screen: FightScreen, center: Vector2i) -> Array:
	var out := screen.battlefield.walkable_fields().filter(func(field: Vector2i) -> bool: return screen._figure_at(field) == null)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return FightAI._distance(a, center) < FightAI._distance(b, center))
	return out


func _beside(screen: FightScreen, figure: FightFigure) -> Vector2i:
	for field: Vector2i in _free(screen, figure.cell):
		if FightAI._distance(field, figure.cell) == 1:
			return field
	return Vector2i(-1, -1)


## Wie oft (von 200) ist `first` mehr wert als `second`?
func _prefers(screen: FightScreen, enemy: FightEnemy, first: FightFigure, second: FightFigure) -> int:
	var count := 0
	for i in 200:
		count += int(screen.ai.aggro.worth(screen, enemy, first) > screen.ai.aggro.worth(screen, enemy, second))
	return count


func _check_aggro() -> void:
	print("Zorn und Entfernung")
	var screen := await _open()
	var foe: FightEnemy = screen.spawn_enemy(68, Vector2i(12, 12), false)
	var fighter: FightHeroSlot = _heroes(screen, false)[0]
	var mage: FightHeroSlot = _heroes(screen, true)[0]
	foe.cell = _beside(screen, fighter)
	var free := _free(screen, foe.cell)
	mage.cell = free[-1]
	_expect(_prefers(screen, foe, fighter, mage) == 200, "der nahe Kämpfer geht dem Magier am anderen Ende (%d Felder) vor" % FightAI._gap(foe, mage))
	var lives := FightAggro.watch(screen, mage)
	foe.life -= 10
	FightAggro.remember(mage, foe, lives)
	_expect(FightAggro.anger_at(foe, mage) == 10 + FightAggro.ANGER_OF_ATTACK, "Schaden macht zornig: %d" % FightAggro.anger_at(foe, mage))
	_expect(FightAggro.watch(screen, foe).is_empty(), "Angriffe von Gegnern zählen nicht")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	FightAggro.cool_down(foe)
	_expect(FightAggro.anger_at(foe, mage) == 6, "nach einer Runde die Hälfte")
	for i in 4:
		FightAggro.cool_down(foe)
	_expect(foe.anger.is_empty(), "und irgendwann verraucht")

	# Bindung: Wer daneben steht und angegriffen hat, ist das einzige Ziel für Schuss und Zauber
	var both: Array[FightFigure] = [fighter, mage]
	_expect(FightAggro.bound(foe, both).size() == 2, "ohne Angriff keine Bindung")
	foe.anger[fighter] = 5
	_expect(FightAggro.bound(foe, both) == ([fighter] as Array[FightFigure]), "nach dem Angriff bindet der Nachbar")
	foe.anger.clear()

	# Gleich weit weg: Ab dem dritten Schützen ist ein Ziel weniger wert
	var other: FightHeroSlot = _heroes(screen, false)[1]
	other.cell = fighter.cell
	screen.ai.aggro.aim(screen, fighter)
	screen.ai.aggro.aim(screen, fighter)
	_expect(_prefers(screen, foe, other, fighter) == 200, "nicht alle auf einen")
	await _close(screen)

	var again := await _open(saved)
	var angry := _foes(again).filter(func(enemy: FightEnemy) -> bool: return not enemy.anger.is_empty())
	_expect(angry.size() == 1 and angry[0].anger.keys()[0].hero.is_spellcaster() and angry[0].anger.values()[0] == 12, "der Zorn steht im Spielstand")
	await _close(again)


func _check_kinds() -> void:
	print("Wesensarten")
	var screen := await _open()
	var fighter: FightHeroSlot = _heroes(screen, false)[0]
	var mage: FightHeroSlot = _heroes(screen, true)[0]
	var kinds := {35: FightAggro.Kind.ANIMAL, 6: FightAggro.Kind.MINDLESS, 45: FightAggro.Kind.MINDLESS, 34: FightAggro.Kind.FIGHTER,
		48: FightAggro.Kind.CUNNING}
	var enemies := {}
	for id: int in kinds:
		enemies[id] = screen.spawn_enemy(id, Vector2i(12, 12), false)
		_expect(FightAggro.kind_of(enemies[id]) == kinds[id], "%s: %s" % [enemies[id].display_name(), FightAggro.Kind.keys()[kinds[id]]])
	var wolf: FightEnemy = enemies[35]
	var well := FightAggro.liking(wolf, fighter, FightAggro.Kind.ANIMAL)
	fighter.hero.life = 3
	_expect(FightAggro.liking(wolf, fighter, FightAggro.Kind.ANIMAL) > well + 10, "Tiere nehmen gern Schwache")
	fighter.hero.life = fighter.hero.max_life
	fighter.hero.set_slot(FightHeroSlot.LEFT_HAND, Database.item(ItemsDSA2.BURNING_TORCH), 1)
	_expect(FightAggro.liking(wolf, fighter, FightAggro.Kind.ANIMAL) < well - 10, "und meiden die Fackel")
	fighter.hero.set_slot(FightHeroSlot.LEFT_HAND, null, 0)
	enemies[6].anger[mage] = 40
	_expect(FightAggro.liking(enemies[6], mage, FightAggro.Kind.MINDLESS) == 0.0, "Untote kennen keinen Zorn")
	var magician: FightEnemy = enemies[48]
	var caster_lead := FightAggro.liking(magician, mage, FightAggro.Kind.CUNNING) - FightAggro.liking(magician, fighter, FightAggro.Kind.CUNNING)
	_expect(caster_lead > 0 and caster_lead <= 5 * FightAggro.PER_FIELD[FightAggro.Kind.CUNNING], "Magier achten auf Magier, aber nur wenige Felder weit (%.0f)" % caster_lead)
	# Schadenszauber nicht gegen ein Gardianum
	mage.gardianum = 20
	mage.gardianum_rounds = 10
	_expect(screen.magic.is_shielded(mage) and not screen.ai._monster_valid(screen.magic.monster_spells[10], mage), "kein Ignifaxius gegen das Gardianum")
	mage.gardianum = 0
	_expect(screen.ai._monster_valid(screen.magic.monster_spells[10], mage), "ohne Gardianum schon")
	await _close(screen)


func _check_morale() -> void:
	print("Moral der Gegner")
	var screen := await _open()
	for enemy: FightEnemy in _foes(screen):
		screen.battlefield.get_node("%Enemies").remove_child(enemy)
		enemy.queue_free()
	var band: Array[FightEnemy] = []
	for id: int in [34, 34, 35, 87]:
		var enemy := screen.spawn_enemy(id, Vector2i(12, 12), false)
		enemy.hostile = true
		band.append(enemy)
	var robber := band[0]
	var dice := GameState.rules.dice
	_expect(FightMorale.leader(screen) == band[3], "der Räuberhauptmann führt")
	await FightMorale.check(screen, robber)
	_expect(robber.shocks == 0 and not robber.has_status(&"fleeing"), "ohne Verluste keine Probe")
	band[3].life = 0
	Settings.rules.no_enemy_morale = true
	dice.forced = [20] as Array[int]
	await FightMorale.check(screen, robber)
	_expect(not robber.has_status(&"fleeing"), "A132 aus: keine Mutprobe")
	Settings.rules.no_enemy_morale = false
	await FightMorale.check(screen, robber)
	_expect(robber.has_status(&"fleeing"), "Anführer gefallen, Probe misslungen: %s flieht" % robber.display_name())
	dice.forced = [1] as Array[int]
	await FightMorale.check(screen, band[1])
	_expect(not band[1].has_status(&"fleeing") and band[1].shocks == FightMorale.LEADER_FALLEN, "gelungen: der andere bleibt")
	dice.forced = [20] as Array[int]
	await FightMorale.check(screen, band[1])
	_expect(not band[1].has_status(&"fleeing"), "derselbe Anlass zählt nur einmal")
	await FightMorale.check(screen, band[2])
	_expect(not band[2].has_status(&"fleeing"), "Tiere legen keine Mutprobe ab")
	dice.forced.clear()
	await _close(screen)


func _check_heroes() -> void:
	print("Helden im Computerkampf")
	var screen := await _open()
	var slot: FightHeroSlot = _heroes(screen, false)[0]
	var hero := slot.hero
	slot.auto_fight = true
	slot.bp = 8
	for place in Hero.BACKPACK_SLOTS:
		var item := hero.item_at(place)
		if item != null and FightTactics.REMEDIES.has(item.item_index):
			hero.set_slot(place, null, 0)
	hero.set_slot(Hero.BACKPACK_SLOTS[-1], Database.item(POTION), 1)
	slot.auto_remedies = true
	_expect(not await screen.ai.tactics.drink(slot), "gesund: kein Trank")
	hero.life = 4
	slot.auto_remedies = false
	_expect(not await screen.ai.tactics.drink(slot), "nicht erlaubt: kein Trank")
	slot.auto_remedies = true
	hero.unconscious = true
	_expect(not await screen.ai.tactics.drink(slot) and hero.life == 4 and FightTactics.has_remedy(hero), "kampfunfähig: kein Trank")
	hero.unconscious = false
	_expect(await screen.ai.tactics.drink(slot) and hero.life == 14 and slot.bp == 8 - FightScreen.USE_ITEM_BP and not FightTactics.has_remedy(hero), "Heiltrank: LE %d" % hero.life)

	# Rückzug: weiter weg von den Gegnern
	hero.life = 5
	slot.bp = 8
	var foe: FightEnemy = _foes(screen)[0]
	foe.cell = _beside(screen, slot)
	var fields: Array[Vector2i] = screen.ai.tactics._foe_fields(slot)
	var before := FightDonkey._nearest(slot.cell, fields)
	var finder := screen.ai._pathfinder(slot)
	var gone := await screen.ai.tactics.withdraw(slot)
	_expect(gone and FightDonkey._nearest(slot.cell, fields) > before and slot.bp == 0, "Rückzug: %d statt %d Felder" % [FightDonkey._nearest(slot.cell, fields), before])
	# nach mehr als fünf Feldern reichen die BP nicht mehr zum Sichern
	var walked := finder.distance_to(slot.cell)
	_expect(slot.last_action == FightHeroSlot.Action.GUARD or walked > 8 - FightScreen.ATTACK_BP, "und sichert, wenn die BP reichen (%d Felder)" % walked)
	hero.life = hero.max_life
	_expect(not await screen.ai.tactics.withdraw(slot), "gesund: kein Rückzug")

	# Kein Platz neben den Gegnern: aufschließen statt weit weg stehen zu bleiben
	var free := screen.battlefield.walkable_fields().filter(func(field: Vector2i) -> bool: return screen.ai._pathfinder(slot).distance_to(field) > 0)
	fields = screen.ai.tactics._foe_fields(slot)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return FightDonkey._nearest(a, fields) > FightDonkey._nearest(b, fields))
	slot.cell = free[0]
	before = FightDonkey._nearest(slot.cell, fields)
	slot.bp = 8
	await screen.ai.tactics.close_up(slot)
	_expect(before > 2 and FightDonkey._nearest(slot.cell, fields) < before and slot.bp < 8, "aufschließen: %d statt %d Felder" % [FightDonkey._nearest(slot.cell, fields), before])

	# Geworfene Waffe aufheben
	var weapon := hero.item_at(FightHeroSlot.RIGHT_HAND)
	hero.set_slot(FightHeroSlot.RIGHT_HAND, null, 0)
	var spear := Database.item(5)
	screen.thrown_items.append([slot, spear, _beside(screen, slot), 1])
	slot.bp = 8
	await screen.ai.tactics.fetch_weapon(slot)
	_expect(hero.item_at(FightHeroSlot.RIGHT_HAND) == spear and screen.thrown_items.is_empty() and slot.bp == 8 - FightLoot.PICK_UP_BP, "hebt die geworfene Waffe auf")
	hero.set_slot(FightHeroSlot.RIGHT_HAND, weapon, 1)
	await _close(screen)


func _check_magic() -> void:
	print("Zauberwahl")
	var screen := await _open()
	var mage: FightHeroSlot = _heroes(screen, true)[0]
	var fighter: FightHeroSlot = _heroes(screen, false)[0]
	mage.auto_fight = true
	mage.auto_magic = true
	mage.hero.level = 5
	mage.hero.max_astral = 60
	mage.hero.astral_energy = 60
	for number in FightHeroMagic.SPELLS:
		mage.hero.spells[screen.magic.spells[number].spell_name] = 12
	mage.bp = 40
	var magic := screen.ai.hero_magic
	fighter.hero.life = 3
	var best := _best(magic.options(mage))
	_expect(not best.is_empty() and best.spell.number in [FightHeroMagic.BALSAM, FightHeroMagic.SALIVA] and best.target == fighter, "zuerst der Schwerverletzte (%s)" % best.get("spell", {}).get("spell_name"))
	fighter.hero.life = fighter.hero.max_life
	var foes := _foes(screen)
	var numbers := {}
	for option in magic.options(mage):
		numbers[option.spell.number] = true
		if option.target is FightEnemy and option.target.has_status(&"banned"):
			_expect(false, "zaubert auf Gebannte")
	_expect(numbers.size() >= 3, "%d Sprüche kommen in Frage" % numbers.size())
	for enemy: FightEnemy in foes:
		enemy.add_status(&"banned")
	_expect(not magic.options(mage).any(func(option: Dictionary) -> bool: return option.target is FightEnemy), "nicht gegen schon Gebannte")
	for enemy: FightEnemy in foes:
		enemy.remove_status(&"banned")
		enemy.life = 2
	_expect(not magic.options(mage).any(func(option: Dictionary) -> bool: return option.target is FightEnemy), "nicht gegen fast Besiegte")
	for enemy: FightEnemy in foes:
		enemy.life = enemy.max_life
	mage.hero.astral_energy = FightHeroMagic.HEALING_RESERVE + 2
	_expect(not magic.options(mage).any(func(option: Dictionary) -> bool: return option.target is FightEnemy and option.spell.cost() > 2), "der Rest AE bleibt für die Heilung")
	await _close(screen)


func _best(options: Array[Dictionary]) -> Dictionary:
	var best := {}
	for option in options:
		if best.is_empty() or option.gain > best.gain:
			best = option
	return best


## Eis kostet einen kleinen Umweg, mehr nicht
func _check_ice() -> void:
	print("Eis")
	var walkable: Array[Vector2i] = []
	for x in 5:
		for y in 2:
			walkable.append(Vector2i(x, y))
	var none: Array[Vector2i] = []
	var ice: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var path := FightPathfinder.new(walkable, none, Vector2i.ZERO, none, 0, ice).path_to(Vector2i(4, 0))
	_expect(not path.any(func(field: Vector2i) -> bool: return field in ice), "zwei Felder Umweg statt drei Felder Eis")
	var one: Array[Vector2i] = [Vector2i(2, 0)]
	path = FightPathfinder.new(walkable, none, Vector2i.ZERO, none, 0, one).path_to(Vector2i(4, 0))
	_expect(path.size() == 4, "über ein einzelnes Eisfeld geht es geradeaus")


## Pulverfass: Abstand halten, und zünden, wenn nur Gegner daneben stehen
func _check_powder() -> void:
	print("Pulverfass")
	var screen := await _open({}, 5)
	var mage: FightHeroSlot = _heroes(screen, true)[0]
	mage.hero.max_astral = 60
	mage.hero.astral_energy = 60
	mage.auto_magic = true
	mage.hero.spells[screen.magic.spells[CombatMagicDSA2.BURN].spell_name] = 15
	var walkable := screen.battlefield.walkable_fields()
	var center := Vector2i(-1, -1)
	var view := Vector2i(0, 5)
	for field in walkable:
		if [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), view].all(func(d: Vector2i) -> bool: return field + d in walkable) \
				and screen.battlefield.line_of_sight(field + view, field) and screen._hero_slots().all(func(slot: FightHeroSlot) -> bool: return not FightTerrain.in_blast(field, slot.cell)):
			center = field
			break
	var keg := {"name": "powder_keg", "x": center.x, "y": center.y}
	screen.battlefield.decor_placements.append(keg)
	FightDecor.draw(screen.battlefield, keg)
	mage.cell = center + view
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0)]:
		screen.spawn_enemy(34, center + step, false).cell = center + step
	var fits := func() -> bool:
		return screen.ai.hero_magic.options(mage).any(func(option: Dictionary) -> bool: return option.target == null and option.field == center)
	_expect(center.x >= 0 and screen.terrain.powder_fields() == ([center] as Array[Vector2i]), "ein Pulverfass steht auf %s" % center)
	_expect(fits.call(), "zwei Gegner daneben: zünden kommt in Frage")
	var friend: FightHeroSlot = _heroes(screen, false)[0]
	friend.cell = center + Vector2i(0, 1)
	_expect(not fits.call(), "ein Held daneben: nicht")
	_expect(screen.ai.tactics.risky_fields(friend).has(center + Vector2i(2, 0)), "im Umkreis steht niemand gern")
	await _close(screen)


## Steht ein Gegner neben dem Esel, geht genau ein Held hin: der nächste freie
func _check_donkey() -> void:
	print("Packesel")
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.active().donkey = PackDonkey.new()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(Database.fight_scene_path(FIGHT)), "number": FIGHT})
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	var donkey := FightDonkey.find(screen)
	for slot in screen._hero_slots():
		slot.auto_fight = true
	var foe: FightEnemy = _foes(screen)[0]
	var helpers := func() -> Array: return screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return screen.ai.tactics.donkey_threat(slot) != null)
	_expect(helpers.call().is_empty(), "keine Gefahr, niemand kümmert sich")
	foe.cell = _beside(screen, donkey)
	_expect(helpers.call().size() == 1, "ein Gegner daneben: %d Held geht hin" % helpers.call().size())
	await _close(screen)


## Türen zwischen zwei Räumen des Bretts
func _check_doors() -> void:
	print("Türen")
	var tested := 0
	for number in range(1, 172):
		if tested > 0 or Database.fight_scene_path(number).is_empty():
			continue
		var probe: FightScene = load(Database.fight_scene_path(number)).instantiate()
		var closed := probe.decor_placements.any(func(entry: Dictionary) -> bool: return FightDoors.letter(entry) in ["T", "U"])
		probe.free()
		if not closed:
			continue
		var screen := await _open({}, number)
		for door: Array[Dictionary] in screen.ai.tactics.closed_doors():
			var way := FightDoors.openings(screen.battlefield, door)
			if tested > 0 or way.is_empty():
				continue
			var slot: FightHeroSlot = _heroes(screen, false)[0]
			var goal: Array[Vector2i] = [way[0] - FightDoors.front(door[0])]
			slot.cell = way[0] + FightDoors.front(door[0])
			slot.bp = 6
			var steps := screen.ai._pathfinder(slot).distance_to(goal[0])
			if not goal[0] in screen.battlefield.walkable_fields() or steps >= 0 and steps <= FightTactics.DOOR_DETOUR + FightDoors.BP + 2:
				continue
			tested += 1
			screen.can_flee = false
			_expect(not await screen.ai.tactics.open_door(slot, goal), "Kampf %d: verriegelt" % number)
			screen.can_flee = true
			_expect(await screen.ai.tactics.open_door(slot, goal) and not FightDoors.passages(screen.battlefield).is_empty() and slot.bp == 4, "Kampf %d: Tür geöffnet (sonst %d Felder), BP %d" % [number, steps, slot.bp])
			_expect(screen.ai._pathfinder(slot).distance_to(goal[0]) == 2, "und der Weg ist frei")
		await _close(screen)
	print("  %d Brett mit einer Tür zwischen zwei Räumen geprüft" % tested)
