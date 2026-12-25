class_name FightSave
extends RefCounted
## Kampf im Spielstand (Nutzerwunsch 29.11.2026; das Original speichert im Kampf nicht): Der Spielstand eines laufenden
## Kampfs enthält unter `fight` alles, was der Kampfbildschirm braucht, um genau dort weiterzumachen – den Kampf (Nummer
## bzw. bei gebauten Kämpfen der Bauplan, `meta plan` der Szene), die Optionen, Runde, Seite am Zug, den Helden am Zug mit
## seinen übrigen BP und je Figur Feld, Blick, Zustände, Werteänderungen, Phasen, BP; Gegner dazu LE, AE, Geschosse,
## Eigenschaften. Helden-LE/-AE stehen ohnehin im Helden (`GameState`). Dazu, wohin es nach dem Kampf geht
## (`SceneRouter.fight_return`) und wie das Ereignis weiterläuft, das ihn begonnen hat (`EventRunner.continuation`).
##
## Gespeichert wird nur, wenn ein Held des Spielers am Zug ist und das Menü wartet (`FightScreen.can_save`), beim
## Feuerdämon in einem Fenster der Szene (Schritt und Antworten, `FireDemon.save_state`).

## Der laufende Kampf als Dictionary (leer = nicht speicherbar)
static func capture(screen: FightScreen) -> Dictionary:
	if screen == null or not screen.can_save():
		return {}
	var field := screen.battlefield
	var data := {
		"number": screen.fight_number,
		"plan": field.get_meta(&"plan", {}),
		"map": screen.map_name,
		"decor": field.decor_placements.duplicate(true),
		"surroundings": field.get_meta(FightSurroundings.RECORD, {}).duplicate(true),
		"weather": int(screen.weather),
		"soaked": screen.terrain.soaked.map(func(hero: Hero) -> int: return GameState.all_heroes().find(hero)),
		"options": {"enemy_limit": screen.enemy_limit, "can_flee": screen.can_flee,
			"initiative_override": screen.initiative_override, "loot": screen.extra_loot, "money": screen.extra_money,
			"replace_enemies": screen.replace_enemies},
		"kind": int(screen.fight_kind),
		"round": screen.round_number,
		"heroes_side": screen._heroes_side,
		"run_left": screen._run_left,
		"side_chosen": screen._side_chosen,
		"active_slot": screen.active_slot.slot if screen.active_slot != null else -1,
		"bp_left": screen.bp_left,
		"skeleton_peace": screen.skeleton_peace,
		"all_flee": screen._all_flee,
		"thrown": screen.thrown_items.map(func(entry: Array) -> Array:
			var lying_at := FightLoot.field_of(entry)
			return [(entry[0] as FightHeroSlot).slot if entry[0] != null else -1, (entry[1] as Item).item_index if entry[1] is Item else -1,
				lying_at.x, lying_at.y, FightLoot.count_of(entry)]),
		"carried": screen.loot.save_state(),
		"heroes": [],
		"enemies": [],
		"return": SceneRouter.fight_return,
		"continuation": SceneRouter.fight_continuation,
	}
	# Drache (0x493): Halsstellung und schon gesprochene Sätze; der Auftritt kommt nach dem Laden nicht noch einmal
	if screen.fire_demon != null:   # Feuerdämon (0x495): Schritt der Szene und die bisherigen Antworten
		data["fire_demon"] = screen.fire_demon.save_state()
	if screen.dragon != null:
		data["dragon"] = {"pose": screen.dragon.pose, "lines": screen.dragon.lines_shown.duplicate()}
	var enemies := field.get_node("%Enemies").get_children()
	for node in field.get_node("%Heroes").get_children():
		var slot := node as FightHeroSlot
		if slot.hero == null:
			continue
		var entry := _figure(slot)
		entry.merge({"slot": slot.slot, "hero": GameState.all_heroes().find(slot.hero), "auto_fight": slot.auto_fight,
			"auto_magic": slot.auto_magic, "auto_remedies": slot.auto_remedies, "attack_mode": slot.attack_mode, "eclipse_left": slot.eclipse_left,
			"concentration_hits": slot.concentration_hits, "shadow_rounds": slot.shadow_rounds, "panic_life": slot.panic_life, "last_action": int(slot.last_action),
			"last_spell": slot.last_spell.number if slot.last_spell != null else -1,
			"shadow": enemies.find(slot.shadow) if slot.shadow != null else -1})
		data.heroes.append(entry)
	for node in enemies:
		var enemy := node as FightEnemy
		var entry := _figure(enemy)
		entry.merge({"monster": enemy.enemy.monster_id if enemy.enemy != null else -1, "name": String(enemy.name),
			"figure": EnemyFigures.name_of(enemy.modern_figure),
			"life": enemy.life, "max_life": enemy.max_life, "armour": enemy.armour, "missiles_left": enemy.missiles_left,
			"throws_left": enemy.throws_left, "astral_energy": enemy.astral_energy, "max_astral": enemy.max_astral,
			"magic_res": enemy.magic_res, "attributes": enemy.attributes,
			"shadow_of": enemy.shadow_of.slot if enemy.shadow_of != null else -1, "shadow_rounds": enemy.shadow_rounds, "drained": enemy.drained,
			"anger": FightAggro.to_save(enemy, enemies), "shocks": enemy.shocks,
			"hostile": enemy.hostile, "archdemon": enemy.enemy != null and enemy.enemy.monster_id == Archdemon.MONSTER_ID})
		data.enemies.append(entry)
	return data


static func _figure(figure: FightFigure) -> Dictionary:
	var statuses := {}
	for key: Variant in figure.statuses:
		statuses[String(key)] = figure.statuses[key]
	var modifiers: Array = []
	for modifier in figure.modifiers:
		var copy := modifier.duplicate()
		copy.stat = String(copy.get("stat", ""))
		modifiers.append(copy)
	return {"cell": [figure.cell.x, figure.cell.y], "facing": figure.facing, "appear_round": figure.appear_round,
		"visible": figure.visible, "statuses": statuses, "modifiers": modifiers, "gardianum": figure.gardianum,
		"gardianum_rounds": figure.gardianum_rounds,
		"phases": figure.phases, "bp": figure.bp, "fled": figure.fled, "parried_round": figure.parried_round}


## Die Kampfszene für den gespeicherten Kampf (aus der Nummer bzw. dem Bauplan)
static func scene_for(data: Dictionary) -> PackedScene:
	var plan: Dictionary = data.get("plan", {})
	if not plan.is_empty():
		var root := FightSceneBuilder.build(plan)
		root.loot.assign(plan.get("loot", []).map(func(item: Variant) -> int: return int(item)))
		root.money = int(plan.get("money", 0))
		root.set_meta(&"plan", plan)
		var packed := PackedScene.new()
		packed.pack(root)
		root.free()
		return packed
	var path := Database.fight_scene_path(int(data.get("number", -1)))
	return load(path) if not path.is_empty() else null


## Gespeicherten Zustand in den frisch aufgebauten Kampf einsetzen (aus `FightScreen._ready`, statt Runde 1)
static func apply(screen: FightScreen, data: Dictionary) -> void:
	var field := screen.battlefield
	screen.fight_kind = int(data.get("kind", screen.fight_kind)) as FightScene.Kind
	screen.round_number = int(data.get("round", 1))
	screen._heroes_side = bool(data.get("heroes_side", true))
	screen._run_left = int(data.get("run_left", 0))
	screen._side_chosen = bool(data.get("side_chosen", false))
	screen.skeleton_peace = bool(data.get("skeleton_peace", false))
	screen._all_flee = bool(data.get("all_flee", false))
	# Gegner: die der Szene der Reihe nach, dazu gekommene (Beschwörung) neu
	var enemies_node := field.get_node("%Enemies")
	var saved_enemies: Array = data.get("enemies", [])
	for i in saved_enemies.size():
		var entry: Dictionary = saved_enemies[i]
		var enemy: FightEnemy = enemies_node.get_child(i) as FightEnemy if i < enemies_node.get_child_count() else null
		if enemy == null:
			var kind := Archdemon.create() if entry.get("archdemon", false) else Database.enemy(int(entry.get("monster", -1)))
			if kind == null:
				continue
			enemy = FightEnemy.new()
			enemy.enemy = kind
			enemy.name = str(entry.get("name", "Summoned"))
			enemies_node.add_child(enemy, true)
			enemy.prepare()
		if not str(entry.get("figure", "")).is_empty():
			enemy.modern_figure = EnemyFigures.load_figure(str(entry.figure))
		_apply_figure(enemy, entry)
		for key in ["life", "max_life", "armour", "missiles_left", "throws_left", "astral_energy", "max_astral", "magic_res",
				"shadow_rounds", "drained"]:
			enemy.set(key, int(entry.get(key, enemy.get(key))))
		enemy.attributes = entry.get("attributes", enemy.attributes)
		enemy.hostile = bool(entry.get("hostile", enemy.hostile))
	for i in range(enemies_node.get_child_count() - 1, saved_enemies.size() - 1, -1):
		var extra := enemies_node.get_child(i)
		enemies_node.remove_child(extra)
		extra.queue_free()
	var slots := {}
	for node in field.get_node("%Heroes").get_children():
		slots[(node as FightHeroSlot).slot] = node
	var all := GameState.all_heroes()
	for index: Variant in data.get("soaked", []):
		if int(index) >= 0 and int(index) < all.size():
			screen.terrain.soaked.append(all[int(index)])
	for entry: Dictionary in data.get("heroes", []):
		var slot: FightHeroSlot = slots.get(int(entry.get("slot", -1)))
		if slot == null:
			continue
		var index := int(entry.get("hero", -1))
		slot.hero = all[index] if index >= 0 and index < all.size() else slot.hero
		_apply_figure(slot, entry)
		slot.auto_fight = bool(entry.get("auto_fight", false))
		slot.auto_magic = bool(entry.get("auto_magic", false))
		slot.auto_remedies = bool(entry.get("auto_remedies", false))
		slot.attack_mode = int(entry.get("attack_mode", 0))
		slot.eclipse_left = int(entry.get("eclipse_left", 0))
		slot.concentration_hits = int(entry.get("concentration_hits", 0))
		slot.shadow_rounds = int(entry.get("shadow_rounds", 0))
		slot.panic_life = int(entry.get("panic_life", -1))
		slot.last_action = int(entry.get("last_action", 0)) as FightHeroSlot.Action
		var spell := int(entry.get("last_spell", -1))
		slot.last_spell = Database.spell_by_number(spell) if spell >= 0 else null
		var shadow := int(entry.get("shadow", -1))
		slot.shadow = enemies_node.get_child(shadow) as FightEnemy if shadow >= 0 and shadow < enemies_node.get_child_count() \
			else null
	for i in mini(saved_enemies.size(), enemies_node.get_child_count()):
		var owner_slot := int(saved_enemies[i].get("shadow_of", -1))
		(enemies_node.get_child(i) as FightEnemy).shadow_of = slots.get(owner_slot)
		(enemies_node.get_child(i) as FightEnemy).shocks = int(saved_enemies[i].get("shocks", 0))
		FightAggro.restore(enemies_node.get_child(i) as FightEnemy, saved_enemies[i].get("anger", []), slots, enemies_node.get_children())
	screen.thrown_items.clear()
	for entry: Array in data.get("thrown", []):
		if slots.has(int(entry[0])) and int(entry[1]) >= 0:
			screen.thrown_items.append([slots[int(entry[0])], Database.item(int(entry[1]))])
		elif int(entry[0]) < 0 and int(entry[1]) >= 0:
			screen.thrown_items.append([null, Database.item(int(entry[1]))])
		else:
			continue
		if entry.size() > 4:
			(screen.thrown_items.back() as Array).append_array([Vector2i(int(entry[2]), int(entry[3])), int(entry[4])])
	screen.loot.restore(data.get("carried", {}))
	var dragon_state: Dictionary = data.get("dragon", {})
	if screen.dragon != null and not dragon_state.is_empty():
		screen.dragon.pose = int(dragon_state.get("pose", screen.dragon.pose))
		screen.dragon.lines_shown.assign(dragon_state.get("lines", []).map(func(line: Variant) -> int: return int(line)))
		screen.dragon._show_still()


static func _apply_figure(figure: FightFigure, entry: Dictionary) -> void:
	var cell: Array = entry.get("cell", [figure.cell.x, figure.cell.y])
	figure.cell = Vector2i(int(cell[0]), int(cell[1]))
	figure.facing = int(entry.get("facing", figure.facing))
	figure.appear_round = int(entry.get("appear_round", 0))
	figure.visible = bool(entry.get("visible", true))
	figure.statuses.clear()
	var statuses: Dictionary = entry.get("statuses", {})
	for key: String in statuses:
		figure.statuses[StringName(key)] = int(statuses[key])
	figure.modifiers.clear()
	for modifier: Dictionary in entry.get("modifiers", []):
		var copy := modifier.duplicate()
		copy.stat = StringName(str(copy.get("stat", "")))
		for key in ["value", "rounds"]:
			if copy.has(key):
				copy[key] = int(copy[key])
		figure.modifiers.append(copy)
	figure.gardianum = int(entry.get("gardianum", 0))
	# Stände von vor dem 22.12.2026 kennen die Dauer nicht: volle Spielrunde
	figure.gardianum_rounds = int(entry.get("gardianum_rounds", CombatMagicDSA2.ROUNDS_50 if figure.gardianum > 0 else 0))
	figure.phases = int(entry.get("phases", 0))
	figure.bp = int(entry.get("bp", 0))
	figure.fled = bool(entry.get("fled", false))
	figure.parried_round = int(entry.get("parried_round", -1))
