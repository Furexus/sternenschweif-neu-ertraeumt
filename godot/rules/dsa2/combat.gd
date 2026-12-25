class_name CombatDSA2
extends CombatRules
## Kampfregeln nach DSA2 (`docs/regeln/KAMPF.md` 11, 12), herausgelöst aus dem Kampfbildschirm (G18.6, Scheibe 1:
## Nahkampf und Schaden, Scheibe 2: Fernkampf, Scheibe 3: Belohnung, Scheibe 5: Figurenwerte). Würfe in genau der Reihenfolge wie vorher in `FightScreen.melee` (die Aufzeichnungen der
## Prüfungen müssen gleich bleiben, `tools/kampf_aufzeichnung.py`).

## Helden +4 auf jede Attacke im Nahkampf (Regelvariante A1)
## Sumpfrantze (Monster 81) und die Merker der Sumpfhexe (A75)
const SWAMP_RAT := 81
const WITCH_WARNED := &"suempfe_witch_warned_rantzen"
const RANTZEN_KILLED := &"suempfe_rantzen_killed"
const HERO_ATTACK_BONUS := 4
## „Kampf berechnen“ (KAMPF.md 9.4, 11.6): Helden AT +6 statt +4, Gegner AT +2, Schaden an Gegnern doppelt
const CALCULATE_HERO_ATTACK_BONUS := 6
const CALCULATE_ENEMY_ATTACK_BONUS := 2
const CALCULATE_DAMAGE_FACTOR := 2
## Ein Held, der in dieser Runde schon pariert hat, wird leichter getroffen
const ALREADY_PARRIED_BONUS := 2
## Gesichert (Handlung 3): +3 auf die Parade gegen Gegner (KAMPF.md 11.4)
const GUARD_PARRY_BONUS := 3
## Patzerbestätigung: W20 > AT − 9 bzw. PA − 7
const FUMBLE_CONFIRM_ATTACK := 9
const FUMBLE_CONFIRM_PARRY := 7
## Schutz der Helden (KAMPF.md 11.5)
const ASTHENIL_RING := 286
const CHAIN_MAIL := 197
const SKULL_BELT := 182
const TORSO := "09_TorsoSlot"
## Gegner, deren Schaden das Boron-Wunder „Schutz vor Untoten“ halbiert: Figurbilder 25, 27, 31, 63, 64, 38, 40
## - weiter als `is_undead()`, auch Mumie, Golem, Ghul und untoter Zwerg
const BORON_UNDEAD: Array[String] = ["SKELETT", "MUMIE", "ZOMBIE", "SKRIEGER", "UZWERG", "GOLEM", "GHUL"]
const GLOBL_SKULL_BELT_GONE := 351
## AT/PA in der Dunkelheit (Lichtwert −5)
const DARKNESS_PENALTY := 4
## Tollwut durch den Treffer eines Tiers
const ANIMAL_RABIES_PERCENT := 1
## Lebensraub (A97, Vampir): Meldung beim Treffer
const TEXT_LIFE_DRAIN := "%s saugt %d LE und heilt sich daran!"
const TEXT_VENOM := "%s: Das Gift kostet %d LE zusätzlich!"
const TEXT_CHARGE := "%s stürmt heran: %d Schadenspunkte zusätzlich!"
## So viele Felder Anlauf braucht der Ansturm (`Enemy.charge`)
const CHARGE_FIELDS := 2
## Arkandor (Monster 51): Gegen ihn wirken nur die Schadensgifte, und schwächer; beim ersten Sieg bringt er 750 AP
## statt seines Tabellenwerts
const ARKANDOR := 51
const ARKANDOR_AP := 750
## A82 modern: AP je Held für Arkandor
const DRAGON_AP_EACH := 600
## Bekannte Gegnerarten bringen ein Zehntel ihrer AP, in den Verfolgerkämpfen mit A95 modern ein Viertel
const KNOWN_KIND_DIVISOR := 10
const PURSUER_KNOWN_KIND_DIVISOR := 4
## A96 modern: Anteil der AP eines entkommenen Gegners in Prozent
const ESCAPED_AP_PERCENT := 75
## Sonderwaffen (KAMPF.md 11.3): Säbel +1 gegen Skelette und Zombies, Silberstreitkolben +4 gegen Skelette,
## Drachentöter +10 gegen Arkandor; Kukrisdolch/-mengbilar machen W(20..99) (gegen Arkandor W(4..25)) und werden
## danach zu Dolch bzw. Mengbilar
const SABRE := 172
const SILVER_MACE := 214
## Speer (216): mit A92 modern gegen Spinnen TP +4 (wie der Silberstreitkolben gegen Skelette)
const SPIDER_SPEAR := 216
const SPIDER_SPEAR_BONUS := 4
const DRAGON_SLAYER := 348
const KUKRIS_WEAPONS := {193: 14, 200: 109}
## Wurfdolch; Fernkampftabelle Zeile 0 (Wurfmesser, Wurfstern), KAMPF.md 15.2
const THROWING_DAGGER := 218
const THROWING_KNIFE_RANGE_BONUS: PackedInt32Array = [1, 0, 0, -1, -99, -99, -99]


## Nahkampf (KAMPF.md 11.2–11.4): Attacke mit Zuschlägen, Parade, Patzer beider Seiten (bestätigt: Folge W(2..12)),
## Waffenbruch bei gleichen Würfen, kritischer Treffer (Held, AT-Wurf < Runde / 2 + 2), Schaden
func resolve_melee(attacker: FightFigure, defender: FightFigure, context: Context) -> Outcome:
	var outcome := Outcome.new()
	if attacker is FightHeroSlot and defender.has_status(&"fleeing"):
		note_dishonour(attacker)
	var heroes_act := attacker.is_hero()
	var attack := attacker.attack_value() + \
			(HERO_ATTACK_BONUS if heroes_act and Settings.rules.hero_attack_bonus else 0)
	if context.calculating:
		attack = attacker.attack_value() + (CALCULATE_HERO_ATTACK_BONUS if heroes_act else CALCULATE_ENEMY_ATTACK_BONUS)
	# Gestank (A121, Tatzelwurm): den Helden wird übel, solange sie ihm so nahe sind
	if attacker is FightHeroSlot and defender is FightEnemy:
		attack -= (defender as FightEnemy).enemy.stench
	# Einmal je Runde parieren: Helden (gesetzt, wenn sie parieren) und Gegner (R20: gesetzt nach
	# jedem Nahkampfangriff auf sie, gelöscht zu Rundenbeginn). Danach +2 und keine Parade
	var already_parried := defender.parried_round == context.round_number
	if already_parried:
		attack += ALREADY_PARRIED_BONUS
	# Gegner gegen Helden: Chamaeleoni −5, Duplicatus halbiert bzw. drittelt (KAMPF.md 11.4)
	if not heroes_act:
		if defender.has_status(&"chameleon"):
			attack -= 5
		if defender.has_status(&"duplicatus2"):
			@warning_ignore("integer_division")
			attack /= 3
		elif defender.has_status(&"duplicatus"):
			@warning_ignore("integer_division")
			attack /= 2
	var attack_roll := dice.roll(20)
	var hit := attack_roll <= attack
	# Wer sich auf Ecliptifactus konzentriert, pariert nicht; den ersten Angriffen des Schattens
	# (Überraschung) kann niemand ausweichen (Regelwerk, ABWEICHUNGEN_DSA2.md A7)
	var parries := hit and defender.is_capable() and not already_parried \
			and not defender.has_status(&"concentrating") and not attacker.has_status(&"surprise")
	var parry_roll := dice.roll(20)
	# Ein schlafender oder versteinerter Gegner pariert nicht (PA 0), patzen kann er trotzdem: 20 → Nachschlag möglich
	if hit and parry_roll == 20 and defender is FightEnemy and not defender.is_capable() and not already_parried \
			and not attacker.has_status(&"surprise"):
		parries = true
	var parry := defender.parry_value()
	if defender is FightHeroSlot and (defender as FightHeroSlot).last_action == FightHeroSlot.Action.GUARD:
		parry += GUARD_PARRY_BONUS
	if defender is FightHeroSlot and attacker is FightEnemy:
		parry -= (attacker as FightEnemy).enemy.stench
	var parried := parries and parry_roll <= parry
	if parries and defender.is_hero():
		defender.parried_round = context.round_number
	# Ein Gegner hat sich dem ersten Angreifer der Runde zugewandt, getroffen oder nicht;
	# im Modus „Kampf berechnen“ setzt das Original das Feld nicht (die Animation entfällt)
	elif defender is FightEnemy and not context.calculating:
		defender.parried_round = context.round_number
	var step := outcome.add(Step.new(Kind.ATTACK))
	step.actor = attacker
	step.target = defender
	step.heroes_roll = heroes_act
	step.roll = attack_roll
	step.value = attack
	step.success = hit
	step.parries = parries
	step.parry_roll = parry_roll
	step.parry_value = parry
	step.parried = parried

	# Patzer des Angreifers: bestätigt endet der Angriff mit der Folge
	if attack_roll == 20:
		if _confirm_fumble(outcome, Pane.FIRST, heroes_act, attack - FUMBLE_CONFIRM_ATTACK):
			_attack_fumble(outcome, attacker, defender, context)
			return outcome
		if not hit:
			return outcome
	# Patzer der Parade: bestätigt misslingt sie, und der Angreifer schlägt womöglich nach
	if parries and parry_roll == 20:
		if _confirm_fumble(outcome, Pane.SECOND, not heroes_act, parry - FUMBLE_CONFIRM_PARRY):
			parried = false
			_parry_fumble(outcome, attacker, defender, attack, context)
	if parried and attack_roll == parry_roll:
		var hero_side: FightFigure = attacker if heroes_act else defender
		if hero_side is FightHeroSlot and (hero_side as FightHeroSlot).weapon_break_check(dice.roll(12)):
			var broken := outcome.add(Step.new(Kind.WEAPON_BROKEN))
			broken.window = Pane.FIRST if heroes_act else Pane.SECOND
	if hit and not parried and context.alive(defender):
		@warning_ignore("integer_division")
		var critical := heroes_act and attack_roll < context.round_number / 2 + 2
		resolve_damage(outcome, attacker, defender, critical, Pane.FIRST, context)
	return outcome


## Patzerprobe: W20; bestätigt, wenn er `threshold` übersteigt
func _confirm_fumble(outcome: Outcome, window: Pane, heroes_roll: bool, threshold: int) -> bool:
	var step := outcome.add(Step.new(Kind.FUMBLE_CONFIRM))
	step.window = window
	step.heroes_roll = heroes_roll
	step.roll = dice.roll(20)
	step.value = threshold
	step.success = step.roll > threshold
	return step.success


## Folge eines bestätigten Angriffspatzers, W(2..12): 2 Waffe zerbricht (nur Helden mit Waffe), 9–11 Selbstverletzung
## W6, 3–8 Gegenschlag des Verteidigers (W20 ≤ seine AT, ohne Parade)
func _attack_fumble(outcome: Outcome, attacker: FightFigure, defender: FightFigure, context: Context) -> void:
	var result := dice.between(2, 12)
	if result == 2 and attacker is FightHeroSlot and (attacker as FightHeroSlot).break_weapon():
		outcome.add(Step.new(Kind.WEAPON_BROKEN)).window = Pane.FIRST
	elif result >= 9 and result <= 11:
		# Ein Gegner verletzt sich nicht selbst, wenn der Held gegenüber nicht handeln kann
		if attacker.is_hero() or defender is FightEnemy or defender.is_capable():
			_self_injury(outcome, attacker, Pane.FIRST, context)
	elif result >= 3 and result <= 8 and defender.is_capable():
		_strike(outcome, defender, attacker, defender.attack_value(), Pane.SECOND, "counter", context)


## Folge eines bestätigten Paradepatzers, W(2..12): 9–11 Selbstverletzung des Verteidigers W6, 3–8 sofortiger
## Nachschlag des Angreifers (W20 ≤ AT, ohne Parade)
func _parry_fumble(outcome: Outcome, attacker: FightFigure, defender: FightFigure, attack: int, context: Context) -> void:
	var result := dice.between(2, 12)
	if result >= 9 and result <= 11:
		_self_injury(outcome, defender, Pane.SECOND, context)
	elif result >= 3 and result <= 8:
		_strike(outcome, attacker, defender, attack, Pane.FIRST, "second", context)


## Selbstverletzung: W6 Schadenspunkte ohne Rüstungsschutz
func _self_injury(outcome: Outcome, figure: FightFigure, window: Pane, context: Context) -> void:
	var step := outcome.add(Step.new(Kind.SELF_INJURY))
	step.window = window
	step.heroes_roll = figure.is_hero()
	step.target = figure
	step.roll = dice.roll(6)
	step.total = step.roll
	if context.calculating and figure is FightEnemy:
		step.total *= CALCULATE_DAMAGE_FACTOR
	context.add_damage(figure, step.total)


## Zusätzlicher Schlag ohne Parade (Gegenschlag `counter`, Nachschlag `second`): W20 ≤ `value`, dann Schaden
func _strike(outcome: Outcome, striker: FightFigure, target: FightFigure, value: int, window: Pane, title: String,
		context: Context) -> void:
	var step := outcome.add(Step.new(Kind.STRIKE))
	step.window = window
	step.heroes_roll = striker.is_hero()
	step.actor = striker
	step.target = target
	step.title = title
	step.roll = dice.roll(20)
	step.value = value
	step.success = step.roll <= value
	if step.success and context.alive(target):
		resolve_damage(outcome, striker, target, false, window, context, title != "counter")


## Schaden eines Treffers (KAMPF.md 11.3, 11.5): W6 der Waffe + Zuschlag + Waffengift, Ecliptifactus ×2, dann −RS bzw. bei
## einem kritischen Treffer +W10 statt RS-Abzug; Sonderwaffen (im Schadenswurf der Figur), Immunität gegen gewöhnliche
## Waffen, Feuergeist ohne RS-Abzug, Schutz vor Untoten; „Kampf berechnen“ ×2 an Gegnern. `infects`: der Biss eines Tiers
## kann Tollwut übertragen (nicht beim Gegenschlag nach dem Patzer eines Helden)
func resolve_damage(outcome: Outcome, attacker: FightFigure, defender: FightFigure, critical: bool, window: Pane,
		context: Context, infects := true) -> Step:
	var damage := attacker.damage_roll(defender)
	var step := outcome.add(Step.new(Kind.DAMAGE))
	step.window = window
	step.heroes_roll = attacker.is_hero()
	step.actor = attacker
	step.target = defender
	step.critical = critical
	var fire_spirit := defender is FightHeroSlot and attacker is FightEnemy and (attacker as FightEnemy).is_fire_spirit()
	var ghostly := attacker is FightEnemy and (attacker as FightEnemy).enemy.ethereal
	step.armour = 0 if critical or fire_spirit or ghostly else defender.armour_value()
	step.critical_bonus = dice.roll(10) if critical else 0
	step.factor = 2 if attacker.has_status(&"ecliptifactus") else 1
	step.bonus = damage.bonus
	for i in damage.dice:
		step.rolls.append(dice.roll(6))
	var poison := 0
	if attacker is FightHeroSlot:
		poison = weapon_poison(attacker, defender, sum_damage(step.rolls, step.bonus, 0, 1, defender.armour_value()))
	var total := sum_damage(step.rolls, step.bonus + poison, step.critical_bonus, step.factor, step.armour)
	var notes: Array[String] = []
	if attacker is FightEnemy and defender is FightHeroSlot:
		total = hero_protection(attacker, defender, total, fire_spirit, notes)
	elif attacker is FightEnemy and immune_against(attacker, defender):
		total = 0
	# Gegner mit zerbrochener Waffe (Eisenrost) richten halben Schaden an, nach Kettenhemd und Gürtel (KAMPF.md 11.5)
	if attacker.has_status(&"weapon_broken"):
		@warning_ignore("integer_division")
		total /= 2
	if attacker is FightEnemy and defender is FightHeroSlot:
		# Lebensraub (A97, Vampir): ein Treffer saugt zusätzlich LE, die den Angreifer heilen
		var drain_roll := (attacker as FightEnemy).enemy.life_drain
		if total > 0 and drain_roll != null:
			step.drain = drain_roll.roll()
			total += step.drain
			notes.append(I18n.t(TEXT_LIFE_DRAIN) % [(attacker as FightEnemy).display_name(), step.drain])
		# Ansturm (A121, Warzennashorn): nur aus dem Lauf, einmal je Phase
		var charge := (attacker as FightEnemy).enemy.charge
		if total > 0 and charge != null and (attacker as FightEnemy).charge_steps >= CHARGE_FIELDS:
			var impact := charge.roll()
			total += impact
			notes.append(I18n.t(TEXT_CHARGE) % [(attacker as FightEnemy).display_name(), impact])
			(attacker as FightEnemy).charge_steps = 0
		var venom_roll := (attacker as FightEnemy).enemy.venom
		if total > 0 and venom_roll != null:
			var venom := venom_roll.roll()
			total += venom
			notes.append(I18n.t(TEXT_VENOM) % [(attacker as FightEnemy).display_name(), venom])
		step.notice = "\n".join(notes)
	if attacker is FightHeroSlot:
		(attacker as FightHeroSlot).after_weapon_damage(defender)
		if (attacker as FightHeroSlot).harmless_against(defender):
			total = 0
	# Verhexung (Böser Blick) endet beim ersten Schaden durch die Helden
	if attacker.is_hero() and total > 0:
		defender.remove_status(&"bewitched")
	if context.calculating and defender is FightEnemy:
		total *= CALCULATE_DAMAGE_FACTOR
	step.total = total
	context.add_damage(defender, total)
	# Ein Tier (MONSTER.DAT 0x25) verletzt einen Helden, der danach noch lebt: Tollwut zu 1 %
	# (Treffer und Nachschlag nach dem Paradepatzer; G15.2, R32)
	if infects and total > 0 and attacker is FightEnemy and (attacker as FightEnemy).enemy.is_animal and defender is FightHeroSlot \
			and (defender as FightHeroSlot).alive_after(context.pending(defender)):
		GameState.rules.conditions.disease_test((defender as FightHeroSlot).hero, Hero.Disease.RABIES, ANIMAL_RABIES_PERCENT)
	return step


## (Würfel + Zuschlag) × Faktor (Ecliptifactus) + kritischer Zuschlag − RS; mindestens 0
static func sum_damage(rolls: Array[int], bonus: int, critical_bonus: int, factor: int, armour: int) -> int:
	var total := bonus
	for value in rolls:
		total += value
	return maxi(0, total * factor + critical_bonus - armour)


## Ein verhexter oder verbündeter Gegner richtet bei einem Wesen, das nur magische Waffen verletzen, nichts aus, außer er
## ist selbst so ein Wesen (KAMPF.md 11.5). Der Ecliptifactus-Schatten (Regelwerk) ist Magie, für ihn gilt das nicht
func immune_against(attacker: FightEnemy, target: FightFigure) -> bool:
	return target is FightEnemy and (target as FightEnemy).enemy.immune_to_mundane_weapons \
			and not attacker.enemy.immune_to_mundane_weapons and attacker.shadow_of == null


## Schutz eines Helden vor Gegnerschaden (KAMPF.md 11.5): Feuergeist halbiert durch Asthenilring und Feuerbann;
## Kettenhemd am Rumpf −3 gegen Skelette und Zombies; mit dem Totenkopfgürtel im Gepäck machen sie gar keinen Schaden
## (nur ihr Saft-Kraft-Bonus bleibt), und der Gürtel zerfällt je Treffer zu 4 % (W100 < 5, GLOBLTXT 351, in `notes`)
func hero_protection(attacker: FightEnemy, defender: FightHeroSlot, total: int, fire_spirit: bool,
		notes: Array[String] = []) -> int:
	if fire_spirit:
		if defender.has_effect_of(ASTHENIL_RING):
			@warning_ignore("integer_division")
			total /= 2
		if defender.has_status(&"fire_ward"):
			@warning_ignore("integer_division")
			total /= 2
	if attacker.is_undead():
		total = _undead_protection(attacker, defender, total, notes)
	# Boron-Wunder halbiert zuletzt, nach Gürtel und Saft-Kraft
	if is_boron_undead(attacker) and World.timers.is_running(TempleDSA2.UNDEAD_PROTECTION):
		@warning_ignore("integer_division")
		total /= 2
	return total


func is_boron_undead(attacker: FightEnemy) -> bool:
	return attacker.enemy.figure != null and attacker.enemy.figure.ace_name in BORON_UNDEAD


## Kettenhemd und Totenkopfgürtel gegen Skelette und Zombies
func _undead_protection(attacker: FightEnemy, defender: FightHeroSlot, total: int, notes: Array[String]) -> int:
	var torso: Item = defender.hero.body.get(TORSO)
	if torso != null and torso.item_index == CHAIN_MAIL:
		total = maxi(0, total - 3)
	if defender.has_item(SKULL_BELT):
		total = maxi(0, attacker.modifier(&"damage"))
		if dice.roll(100) < 5:
			defender.remove_item(SKULL_BELT)
			notes.append(NltTexts.text("GLOBLTXT", GLOBL_SKULL_BELT_GONE))
	return total


## A75 modern (G21.1, Forum B-22): Nach der Warnung der Sumpfhexe (`suempfe_witch_warned_rantzen`) merkt jeder Kampf, in
## dem eine Sumpfrantze stirbt, `suempfe_rantzen_killed` – dann verrät die Hexe die Gruppe wie im Original
func note_killed(killed: Array[FightEnemy]) -> void:
	var world := GameState.world
	if Settings.rules.swamp_witch_always_betrays or world.flag(WITCH_WARNED) == 0:
		return
	if killed.any(func(enemy: FightEnemy) -> bool: return enemy.enemy != null and enemy.enemy.monster_id == SWAMP_RAT):
		world.set_flag(RANTZEN_KILLED, 1)


## A72 modern (G21.1, Forum B-17): Ein Held mit der Leihgabe der Rondra (Zustand `rondra_loan`, nach ihrer Warnung in A0)
## kämpft ehrlos – Waffengift oder ein Angriff auf einen fliehenden Gegner; die zweite Begegnung nimmt ihm die Leihgabe
func note_dishonour(slot: FightHeroSlot) -> void:
	var hero := slot.hero
	if Settings.rules.rondra_loan_unconditional or hero == null or hero.event_states.get(&"rondra_loan", 0) == 0:
		return
	hero.event_states[&"dishonourable"] = 1


## Waffengift (KAMPF.md 11.3, `WAFFENGIFT`): Jeder Treffer verbraucht eine Dosis; Schadensgifte bringen Zusatzschaden,
## Kukris-Gift, Angstgift, Schlafgift wirken auf das Ziel. Liefert den Zusatzschaden.
func weapon_poison(slot: FightHeroSlot, target: FightFigure, damage: int) -> int:
	var weapon := slot.poisoned_item()
	if weapon == null:
		return 0
	note_dishonour(slot)
	weapon.poison_doses -= 1
	var poison := weapon.poison_type
	if weapon.poison_doses <= 0:
		weapon.poison_type = 0
	if damage <= 0:
		return 0
	if target is FightEnemy and (target as FightEnemy).enemy.monster_id == ARKANDOR:
		match poison:
			1, 6, 11:
				return 1
			8:
				return dice.between(4, 25)
			10:
				return dice.between(1, 5)
		return 0
	match poison:
		1:
			return dice.between(1, 6)
		2:
			target.bp = maxi(0, target.bp - 2)
			target.add_modifier(&"at", -1)
			target.add_modifier(&"pa", -1)
			# A83 modern (Forum B-49): dazu Schaden wie das Shurinknollengift
			if not Settings.rules.arax_paralysis_only:
				return dice.between(1, 6)
		3:
			target.add_status(&"fleeing")
		4:
			target.add_status(&"asleep")
		6:
			return dice.between(1, 3)
		8:
			return dice.between(20, 99)
		10:
			return dice.between(5, 25)
		11:
			return dice.between(3, 8)
	return 0


func guard_parry_bonus() -> int:
	return GUARD_PARRY_BONUS


## Fernkampf eines Helden (KAMPF.md 12.5, 11.3): Trefferwurf = Einzelwurf-Talentprobe (W20 ≤ Zielwert nach
## Entfernungsstufe und Zielgröße; 1 trifft immer, 20 nie), ohne Parade. Schaden: W6 der Waffe + Zuschlag + Bonus der
## Entfernungsstufe − RS; „zu weit“ (Bonus −99) macht keinen Schaden. Danach ist das Geschoss verbraucht, auch bei
## einem Fehlschuss.
func resolve_ranged(slot: FightHeroSlot, target: FightFigure, target_field: Vector2i, context: Context) -> Outcome:
	var outcome := Outcome.new()
	if target.has_status(&"fleeing"):
		note_dishonour(slot)
	var weapon := slot.ranged_weapon()
	var delta := (target_field - slot.cell).abs()
	var range_step := Weapon.range_step(delta.x + delta.y)
	var step := outcome.add(Step.new(Kind.RANGED))
	step.actor = slot
	step.target = target
	step.missile = "shot" if weapon.weapon_category == 4 else "throw"
	step.roll = dice.roll(20)
	step.success = GameState.rules.checks.single_result(slot.ranged_target(range_step, target.target_size()), step.roll) > 0
	var distance_bonus := range_bonus(slot, range_step)
	step.too_far = step.success and distance_bonus <= -99
	if step.success and not step.too_far:
		var damage := outcome.add(Step.new(Kind.DAMAGE))
		damage.actor = slot
		damage.target = target
		damage.bonus = weapon.damage_bonus + distance_bonus
		damage.armour = target.armour_value()
		for i in weapon.damage_dice_w6:
			damage.rolls.append(dice.roll(6))
		damage.factor = 2 if slot.has_status(&"ecliptifactus") else 1
		var poison := weapon_poison(slot, target, sum_damage(damage.rolls, damage.bonus, 0, 1, damage.armour))
		var total := sum_damage(damage.rolls, damage.bonus + poison, 0, damage.factor, damage.armour)
		if slot.harmless_against(target):
			total = 0
		if context.calculating:
			total *= CALCULATE_DAMAGE_FACTOR
		damage.total = total
		context.add_damage(target, total)
	step.thrown = slot.consume_ammo()
	return outcome


## Fernkampf eines Gegners (KAMPF.md 12.6): erst Schüsse, dann Würfe; W20 ≤ AT, ein Held
## weicht aus mit W20 ≤ (MU + IN + GE) / 4 (beide Würfe gleichzeitig); Schaden Würfel des Schusses bzw. Wurfs − RS. Das
## Ziel kann auch ein Gegner sein (verhexte und verbündete Gegner), der weicht nicht aus.
func resolve_enemy_ranged(enemy: FightEnemy, target: FightFigure, context: Context) -> Outcome:
	var outcome := Outcome.new()
	var shot := enemy.use_ranged()
	var step := outcome.add(Step.new(Kind.ENEMY_RANGED))
	step.actor = enemy
	step.target = target
	step.heroes_roll = false
	step.missile = shot.kind
	step.roll = dice.roll(20)
	step.success = step.roll <= enemy.attack_value()
	step.parries = step.success and target is FightHeroSlot
	step.parry_roll = dice.roll(20) if step.parries else 0
	step.parried = step.parries and step.parry_roll <= (target as FightHeroSlot).dodge_value()
	if step.success and not step.parried:
		var damage := outcome.add(Step.new(Kind.DAMAGE))
		damage.actor = enemy
		damage.target = target
		damage.heroes_roll = false
		damage.bonus = shot.bonus
		damage.armour = target.armour_value()
		for i in shot.dice:
			damage.rolls.append(dice.roll(6))
		damage.total = sum_damage(damage.rolls, damage.bonus, 0, 1, damage.armour)
		if context.calculating and target is FightEnemy:
			damage.total *= CALCULATE_DAMAGE_FACTOR
		context.add_damage(target, damage.total)
	return outcome


## AP für einen Sieg (KAMPF.md 16.3): je besiegtem Gegner der AP-Wert seiner Art, wenn die Art
## noch nie besiegt wurde (Arkandor 750), sonst ein Zehntel (mindestens 1); verhexte Gegner 1. Erst danach gelten die
## Arten als besiegt (gleiche Gegner im selben Kampf zählen alle voll). Die Summe wird auf ein Vielfaches der stehenden
## Helden aufgerundet und gleich verteilt. A82 modern (Forum B-46): Arkandor geht nicht in die Summe, jeder Held bekommt
## für ihn `DRAGON_AP_EACH`. A95 modern (Forum B-31): in den Verfolgerkämpfen bringen bekannte Arten ein Viertel.
## A96 modern (Forum B-67): jeder entkommene Gegner (`escaped`) bringt 75 % seines Werts, seine Art gilt danach als besiegt.
func experience(defeated: Array[FightEnemy], heroes: Array[Hero], fight_id := -1,
		escaped: Array[FightEnemy] = []) -> Dictionary:
	var world := GameState.world
	var total := 0
	var new_names := PackedStringArray()
	var new_ids: Array[int] = []
	var dragon_each := 0
	var known_divisor := KNOWN_KIND_DIVISOR
	if not Settings.rules.pursuers_five_fights and fight_id in TravelDSA2.PURSUER_FIGHTS.values():
		known_divisor = PURSUER_KNOWN_KIND_DIVISOR
	var counted: Array[FightEnemy] = defeated.duplicate()
	if not Settings.rules.fled_enemies_no_ap:
		counted.append_array(escaped)
	for enemy in counted:
		var id := enemy.enemy.monster_id
		var ap := 0
		if enemy.has_status(&"bewitched"):
			ap = 1
		elif not world.defeated_monsters.has(id):
			ap = ARKANDOR_AP if id == ARKANDOR else enemy.enemy.ap_reward
			if id == ARKANDOR and not Settings.rules.dragon_ap_split:
				ap = 0
				dragon_each = DRAGON_AP_EACH
			if id not in new_ids:
				new_ids.append(id)
				if enemy.display_name() not in new_names:
					new_names.append(enemy.display_name())
		else:
			@warning_ignore("integer_division")
			ap = maxi(enemy.enemy.ap_reward / known_divisor, 1)
		if enemy in escaped and enemy not in defeated:
			ap = maxi(roundi(ap * ESCAPED_AP_PERCENT / 100.0), 1) if ap > 0 else 0
		total += ap
	for id in new_ids:
		world.defeated_monsters[id] = true
	var share := 0
	if not heroes.is_empty() and total > 0:
		share = ceili(total / float(heroes.size()))
	share += dragon_each
	total += dragon_each * heroes.size()
	if share > 0:
		for hero in heroes:
			hero.adventure_points += share
	return {"total": total, "share": share, "new_kinds": new_ids, "new_names": new_names}


## Beutestück an die Helden der Reihe nach, soweit Platz und Höchstlast reichen (`ItemRules.give_group`: stapelbar auf
## vorhandene Stapel, Proviant reihum); liefert, wie viele Stück keinen Platz fanden
func give_loot(heroes: Array[Hero], item: Item, count: int) -> int:
	var rest := count - GameState.rules.items.give_group(heroes, item, count)
	# Was die Helden nicht mehr tragen können, kommt auf den Packesel (A127)
	var donkey := PackDonkey.of()
	while donkey != null and rest > 0:
		var taken := donkey.add(item, rest if item.stackable else GameState.rules.items.initial_count(item))
		if taken <= 0:
			break
		rest -= taken if item.stackable else 1
	return rest


func new_magic(screen: FightScreen) -> CombatMagic:
	return CombatMagicDSA2.new(screen)


# --- Figurenwerte (Scheibe 5) ---------------------------------------------------------------------------------------

## AT mit Zuständen (KAMPF.md 11.1): versteinert/Fliegenpilz 0, geblendet −6, Dunkelheit −4 (`in_darkness`), gebannt −2,
## sonst Zwingtanz −5; mindestens 0
func attack_value(figure: FightFigure) -> int:
	if figure.has_status(&"petrified") or figure.has_status(&"fly_agaric"):
		return 0
	var value := figure.base_attack() + figure.modifier(&"at")
	if figure.has_status(&"blinded"):
		value -= 6
	if in_darkness(figure):
		value -= DARKNESS_PENALTY
	if figure.has_status(&"banned"):
		value -= 2
	elif figure.has_status(&"dancing"):
		value -= 5
	return maxi(0, value)


## PA mit Zuständen: versteinert/Fliegenpilz/schlafend 0, geblendet −6, Dunkelheit −4, gebannt −2, sonst
## Zwingtanz −5
func parry_value(figure: FightFigure) -> int:
	if figure.has_status(&"petrified") or figure.has_status(&"fly_agaric") or figure.has_status(&"asleep"):
		return 0
	var value := figure.base_parry() + figure.modifier(&"pa")
	if figure.has_status(&"blinded"):
		value -= 6
	if in_darkness(figure):
		value -= DARKNESS_PENALTY
	if figure.has_status(&"banned"):
		value -= 2
	elif figure.has_status(&"dancing"):
		value -= 5
	return maxi(0, value)


## Dunkelheit (G15.1/G15.2, R19): Lichtwert der Gruppe −5 (ein Held mit dem Zeitzustand
## Dunkelheit, Zauber 80) – dann AT und PA −4 für jeden im Nahkampf, Helden wie Gegner. Ein Ecliptifactus-Schatten (Regelwerk) kämpft unbeeindruckt.
func in_darkness(figure: FightFigure) -> bool:
	if figure is FightEnemy and (figure as FightEnemy).shadow_of != null:
		return false
	return PartyLight.level(GameState.active().members) == PartyLight.DARKNESS


func armour_value(figure: FightFigure) -> int:
	return maxi(0, figure.base_armour() + figure.modifier(&"rs"))


## Schadenswurf (KAMPF.md 11.3, 11.5). Held: W6 × Anzahl + Zuschlag + KK über der Schwelle, ohne Waffe W6; Säbel +1
## gegen Untote, Silberstreitkolben +4 gegen Skelette, Drachentöter +10 gegen Arkandor, Kukris W(20..99) bzw. gegen
## Arkandor W(4..25) statt des ganzen Grundschadens. Gegner: Schaden 1, bei vorhandenem Schaden 2 zu 49 % dieser (W100 < 50).
func damage_roll(attacker: FightFigure, target: FightFigure) -> Dictionary:
	if attacker is FightEnemy:
		var sheet := (attacker as FightEnemy).enemy
		var roll := sheet.damage_1
		if (sheet.damage_2.count > 0 or sheet.damage_2.modifier > 0) and dice.roll(100) < 50:
			roll = sheet.damage_2
		return {"dice": roll.count, "bonus": (attacker as FightEnemy).damage_bonus(roll) + attacker.modifier(&"damage")}
	if not attacker is FightHeroSlot:
		return {"dice": 1, "bonus": 0}
	var slot := attacker as FightHeroSlot
	var w := slot.weapon()
	if w == null:
		return {"dice": 1, "bonus": slot.modifier(&"damage")}
	var bonus := w.damage_bonus + maxi(0, slot.attribute("KK") - w.kk_threshold) + slot.hero.druid_dagger_bonus()
	var enemy := target as FightEnemy
	if enemy != null:
		if w.item_index in KUKRIS_WEAPONS:
			# ersetzt den ganzen Grundschaden samt KK-Zuschlag
			var kukris := dice.between(4, 25) if enemy.is_arkandor() else dice.between(20, 99)
			return {"dice": 0, "bonus": kukris + slot.modifier(&"damage")}
		if w.item_index == SABRE and enemy.is_undead():
			bonus += 1
		elif w.item_index == SILVER_MACE and enemy.is_skeleton():
			bonus += 4
		elif w.item_index == DRAGON_SLAYER and enemy.is_arkandor():
			bonus += 10
		elif w.item_index == SPIDER_SPEAR and enemy.is_spider() and not Settings.rules.analysis_items_without_effect:
			bonus += SPIDER_SPEAR_BONUS   # A92 modern: „Macht über Spinnentiere“ laut Analüs
	return {"dice": w.damage_dice_w6, "bonus": bonus + slot.modifier(&"damage")}


## Bruchprobe nach gleichen AT- und PA-Würfen (KAMPF.md 11.2): Bruchzähler < 4 → +1; sonst bricht
## die Waffe bei W12 + Zähler ≥ 16, sonst +1 (höchstens 20); −99 = unzerbrechlich
func weapon_break_check(slot: FightHeroSlot, w12: int) -> bool:
	var w := slot.own_weapon()
	if w == null or w.break_counter == -99:
		return false
	if w.break_counter >= 4 and w12 + w.break_counter >= 16:
		w.broken = true
		return true
	w.break_counter = mini(w.break_counter + 1, 20)
	return false


## Waffe zerbricht (Patzer, Ergebnis 2); unzerbrechliche (−99) bleiben heil
func break_weapon(slot: FightHeroSlot) -> bool:
	var w := slot.own_weapon()
	if w == null or w.break_counter == -99:
		return false
	w.broken = true
	return true


## Nach einem Treffer gegen einen Gegner: ein Kukris verliert sein Gift und wird zur gewöhnlichen Waffe (KAMPF.md 11.3)
func after_weapon_damage(slot: FightHeroSlot, target: FightFigure) -> void:
	var w := slot.weapon()
	if w != null and target is FightEnemy and w.item_index in KUKRIS_WEAPONS:
		slot.hero.set_slot(FightHeroSlot.RIGHT_HAND, Database.item(KUKRIS_WEAPONS[w.item_index]))


## Gegner, die nur magische Waffen verletzen, nehmen von dieser Waffe keinen Schaden
## (KAMPF.md 11.3 Schritt 9; ohne Waffe gilt die Faust als nicht magisch)
func harmless_against(slot: FightHeroSlot, target: FightFigure) -> bool:
	if not (target is FightEnemy and (target as FightEnemy).enemy.immune_to_mundane_weapons):
		return false
	var item: Item = slot.hero.body.get(FightHeroSlot.RIGHT_HAND)
	# A90 modern: der Ritualdolch des Druiden gilt als magisch
	return item == null or not (item.magic or slot.hero.druid_dagger_bonus() > 0)


## Zielwert der Einzelwurf-Talentprobe für Schuss- bzw. Wurfwaffen (proben.json „probe_einzel_w20“):
## (KL + GE + KK) / 4 + TaW − Erschwernis, Erschwernis = Probenbasis + 2 · Entfernungsstufe − 2 · Zielgröße.
## Wurfwaffen und geworfene Speere nutzen das Talent Wurfwaffen, alle anderen Fernwaffen Schusswaffen. F82: Das Original
## prüft beim Speerwurf Schusswaffen.
func ranged_target(slot: FightHeroSlot, step: int, size: int) -> int:
	var w := slot.ranged_weapon()
	var thrown := w.weapon_skill in [Weapon.WeaponSkill.THROWN, Weapon.WeaponSkill.SPEARS]
	var skill := "Wurfwaffen" if thrown else "Schusswaffen"
	return GameState.rules.checks.single_target(slot.attribute, slot.hero.skill(skill) + slot.modifier(&"ranged"),
			w.range_test_base + 2 * step - 2 * size)


## Schadenszuschlag der Fernwaffe auf Entfernungsstufe `step`, −99 = zu weit (KAMPF.md 15.2). Der Wurfdolch hat in
## DSA2 überall +9; ohne `RuleOptions.throwing_dagger_plus_nine` gelten die Zuschläge von Wurfmesser und Wurfstern.
func range_bonus(slot: FightHeroSlot, step: int) -> int:
	var w := slot.ranged_weapon()
	var table := w.range_bonus
	if w.item_index == THROWING_DAGGER and not Settings.rules.throwing_dagger_plus_nine:
		table = THROWING_KNIFE_RANGE_BONUS
	return table[step] if step < table.size() else -99


## Ausweichen gegen Geschosse (KAMPF.md 12.6): W20 ≤ (MU + IN + GE) / 4
func dodge_value(slot: FightHeroSlot) -> int:
	@warning_ignore("integer_division")
	return (slot.attribute("MU") + slot.attribute("IN") + slot.attribute("GE")) / 4
