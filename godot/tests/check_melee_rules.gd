extends Node
## Nahkampfregeln mit vorgegebenen Würfen, ohne Kampfbildschirm (KAMPF.md 11): Zwingtanz, Patzer gegen Schlafende, Immunität
## gegen gewöhnliche Waffen, Reihenfolge von Waffengift, Ecliptifactus, kritischem Zuschlag und zerbrochener Waffe,
## „Kampf berechnen“ (Befunde F149–F151). Exitcode 0 = ok.
##
##     Godot_console --headless --path godot res://tests/CheckMeleeRules.tscn

var _errors := 0
var _rules: CombatRules
var _dice: Dice


func _ready() -> void:
	_rules = GameState.rules.combat
	_dice = GameState.rules.dice
	Settings.rules.hero_attack_bonus = true
	_check_dance()
	_check_fumbles()
	_check_immunity()
	_check_damage_order()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_dance() -> void:
	var enemy := _enemy()
	enemy.add_status(&"dancing")
	_expect(enemy.attack_value() == 7 and enemy.parry_value() == 5, "Zwingtanz: AT 12 → 7, PA 10 → 5 (%d, %d)"
			% [enemy.attack_value(), enemy.parry_value()])
	enemy.add_status(&"banned")
	_expect(enemy.parry_value() == 8, "gebannt und tanzend: nur −2")


func _check_fumbles() -> void:
	# Gegnerpatzer (20, bestätigt, Folge 9): gegen einen Schlafenden keine Selbstverletzung, gegen einen Wachen schon
	var enemy := _enemy()
	var slot := _slot()
	slot.add_status(&"asleep")
	var context := CombatRules.Context.new(1)
	var outcome := _melee(enemy, slot, context, [20, 5, 20, 9, 6])
	_expect(not _has(outcome, CombatRules.Kind.SELF_INJURY) and context.pending(enemy) == 0,
			"Patzer gegen einen schlafenden Helden: keine Selbstverletzung")
	slot.remove_status(&"asleep")
	context = CombatRules.Context.new(1)
	outcome = _melee(enemy, slot, context, [20, 5, 20, 9, 6])
	_expect(_has(outcome, CombatRules.Kind.SELF_INJURY) and context.pending(enemy) == 6, "gegen einen wachen Helden: W6 SP")
	# „Kampf berechnen“: die Selbstverletzung des Gegners zählt doppelt
	context = CombatRules.Context.new(1, true)
	_melee(enemy, slot, context, [20, 5, 20, 9, 6])
	_expect(context.pending(enemy) == 12, "Kampf berechnen: Selbstverletzung doppelt (%d)" % context.pending(enemy))
	# Schlafender Gegner: Paradewurf 20 → Nachschlag (Folge 5), dazu der eigentliche Treffer
	enemy = _enemy()
	enemy.add_status(&"asleep")
	context = CombatRules.Context.new(1)
	outcome = _melee(slot, enemy, context, [10, 20, 20, 5, 5, 4, 4])
	_expect(_has(outcome, CombatRules.Kind.STRIKE) and context.pending(enemy) == 8,
			"schlafender Gegner patzt bei der Parade: zwei Schläge (%d SP)" % context.pending(enemy))
	enemy = _enemy()
	enemy.add_status(&"asleep")
	outcome = _melee(slot, enemy, CombatRules.Context.new(1), [10, 1, 4])
	_expect(not outcome.steps[0].parried and not outcome.steps[0].parries, "schlafender Gegner pariert nicht")


func _check_immunity() -> void:
	var ghost := _enemy()
	ghost.enemy.immune_to_mundane_weapons = true
	var attacker := _enemy()
	var context := CombatRules.Context.new(1)
	_melee(attacker, ghost, context, [5, 15, 6])
	_expect(context.pending(ghost) == 0, "verhexter Gegner gegen ein immunes Wesen: kein Schaden")
	attacker.enemy.immune_to_mundane_weapons = true
	context = CombatRules.Context.new(1)
	_melee(attacker, ghost, context, [5, 15, 6])
	_expect(context.pending(ghost) == 6, "selbst so ein Wesen: voller Schaden (%d)" % context.pending(ghost))


func _check_damage_order() -> void:
	var slot := _slot()
	var enemy := _enemy()
	enemy.armour = 2
	slot.add_status(&"ecliptifactus")
	# Unbewaffnet W6 = 4: ×2 − RS 2 = 6; kritisch (Runde 20): ×2 + W10 7 = 15
	var context := CombatRules.Context.new(1)
	_melee(slot, enemy, context, [10, 15, 4])
	_expect(context.pending(enemy) == 6, "Ecliptifactus: 4 × 2 − 2 = 6 (%d)" % context.pending(enemy))
	context = CombatRules.Context.new(20)
	_melee(slot, enemy, context, [2, 15, 7, 4])
	_expect(context.pending(enemy) == 15, "kritisch: 4 × 2 + 7 = 15 (%d)" % context.pending(enemy))
	# Waffengift 1 (W6 = 3) verdoppelt sich mit: (Schaden + 3) × 2 − 2
	var sword := Database.item(1).duplicate() as Weapon
	if sword != null:
		sword.poison_type = 1
		sword.poison_doses = 5
		sword.damage_dice_w6 = 1
		sword.damage_bonus = 0
		sword.kk_threshold = 99
		slot.hero.body[FightHeroSlot.RIGHT_HAND] = sword
		context = CombatRules.Context.new(1)
		var step := _damage(slot, enemy, context, [4, 3])
		_expect(step.total == 12, "Waffengift: (4 + 3) × 2 − 2 = 12 (%d)" % step.total)
	# Zerbrochene Waffe halbiert nach dem Kettenhemd: Zombie 10 − 3 = 7 → 3
	var zombie := _enemy()
	zombie.enemy.figure = IsoFigure.new()
	zombie.enemy.figure.ace_name = FightEnemy.ZOMBIE
	zombie.enemy.damage_1.modifier = 4
	zombie.add_status(&"weapon_broken")
	var victim := _slot()
	victim.hero.body[CombatDSA2.TORSO] = Database.item(CombatDSA2.CHAIN_MAIL)
	var armour := victim.armour_value()
	zombie.enemy.damage_1.modifier = 4 + armour
	var broken := _damage(zombie, victim, CombatRules.Context.new(1), [6])
	_expect(broken.total == 3, "zerbrochene Waffe: (10 − 3) / 2 = 3 (%d)" % broken.total)


# --- Hilfen ----------------------------------------------------------------------------------------------------------

func _enemy() -> FightEnemy:
	var figure := FightEnemy.new()
	add_child(figure)
	var sheet := Enemy.new()
	sheet.display_name = "Prüfgegner"
	sheet.damage_1 = DiceRoll.new()
	sheet.damage_1.count = 1
	sheet.damage_1.sides = 6
	sheet.damage_2 = DiceRoll.new()
	sheet.damage_2.count = 0
	sheet.life = DiceRoll.new()
	sheet.attack = 12
	sheet.parry = 10
	figure.enemy = sheet
	figure.life = 100
	figure.max_life = 100
	return figure


func _slot() -> FightHeroSlot:
	var figure := FightHeroSlot.new()
	add_child(figure)
	var hero := Hero.new()
	hero.max_life = 100
	hero.life = 100
	figure.hero = hero
	return figure


func _melee(attacker: FightFigure, defender: FightFigure, context: CombatRules.Context, rolls: Array[int]) -> CombatRules.Outcome:
	# Der Angriff trifft sicher, wenn der Wurf niedrig genug ist: die Prüfheldin hat AT 12
	if attacker is FightHeroSlot:
		attacker.modifiers = [{"stat": &"at", "value": 12 - (attacker as FightHeroSlot).base_attack(), "rounds": -1}]
	attacker.parried_round = -1
	defender.parried_round = -1
	_dice.forced = rolls.duplicate()
	var outcome := _rules.resolve_melee(attacker, defender, context)
	_dice.forced.clear()
	return outcome


func _damage(attacker: FightFigure, defender: FightFigure, context: CombatRules.Context, rolls: Array[int]) -> CombatRules.Step:
	_dice.forced = rolls.duplicate()
	var step: CombatRules.Step = (_rules as CombatDSA2).resolve_damage(CombatRules.Outcome.new(), attacker, defender, false,
			CombatRules.Pane.FIRST, context)
	_dice.forced.clear()
	return step


func _has(outcome: CombatRules.Outcome, kind: CombatRules.Kind) -> bool:
	return outcome.steps.any(func(step: CombatRules.Step) -> bool: return step.kind == kind)


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["ok    " if ok else "FEHLER", what])
	if not ok:
		_errors += 1
