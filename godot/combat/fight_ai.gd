class_name FightAI
extends RefCounted
## Kampf-KI für Gegner und für Helden, die der Spieler nicht steuert
## (Computerkampf, verhext, auf der Flucht, NPCs), nach
## docs/regeln/KAMPF.md 13 und docs/formate/KAMPF_UI.md 9. Beide folgen demselben Muster, solange
## BP übrig sind: fliehen → zaubern → schießen → zuschlagen → hinlaufen. Zaubern, Schießen und
## Zuschlagen beenden die Phase.
##
## Zwei Fassungen, umschaltbar über `RuleOptions.original_ai`:
## - **Original:** so nah am DSA2-Code wie möglich, mit seinen Lücken.
## - **Verbesserte KI:** dieselbe Grundordnung, aber ohne die Lücken (Liste in KAMPF_UI.md 9).
## Jede Abweichung steht an ihrer Stelle unter `if _improved():`.

## Zielfilter wie im Original; SELF ist die Zielart „selbst“
enum Filter { ENEMIES, HERO_SIDE, SELF, HEROES, PETRIFIED_HEROES, EVERYONE }

## Sprüche der Helden-KI (16 Einträge, manche doppelt = häufiger): Fulminictus,
## Horriphobus, Ignifaxius, Balsam, Böser Blick, Axxeleratus, Duplicatus, Blitz, Plumbumbarum,
## Saft Kraft, Paralü, Verwandlung beenden
const AI_HERO_SPELLS: Array[int] = [52, 12, 53, 33, 8, 27, 46, 49, 54, 56, 72, 5, 52, 53, 12, 5]
## Heldensprüche, die heilen: Ziel ist in der verbesserten KI der am schwersten Verwundete
const HEALING_SPELLS: Array[int] = [33]
## Monstersprüche, die nur Helden treffen (Zielart 2, KAMPF.md 14.5): Bannbaladin,
## Böser Blick, Horriphobus, Eisenrost
const HEROES_ONLY: Array[int] = [2, 3, 4, 8]
## Monsterspruch 6 Balsam heilt
const MONSTER_HEALING: Array[int] = [6]
## Versuche der Spruchwahl
const SPELL_TRIES := 5
## Ziehungen, bis ein anderer Spruch als zuletzt kommt
const SAME_SPELL_TRIES := 5
## Schutz gegen eine Endlosschleife des Originals: Zieht es nur unbrauchbare Sprüche, wiederholt
## es die Ziehung, bis zufällig fünfmal derselbe kommt. Der Port bricht nach so vielen Ziehungen ab.
const MAX_PICKS := 50
## AE, ab der gezaubert wird: Gegner mehr als 4, Helden mehr als 10 (13.2, 13.3)
const ENEMY_MIN_ASTRAL := 5
const HERO_MIN_ASTRAL := 11
## NPC-Sonderregeln (13.3): Nummer 1 nimmt Langbogen und Pfeile, 8 flieht immer,
## 6 flieht unter 21 LE
const NPC_ARCHER := 1
const NPC_COWARD := 8
const NPC_CAUTIOUS := 6
const NPC_CAUTIOUS_LIFE := 21
const LONGBOW := 19
## Durchs Wasser statt außen herum: Ein Bad ist so viel wert wie dieser Umweg in Feldern – weniger, wenn das Ziel nah ist oder
## die Figur flieht, viel mehr, wenn ein misslungenes Schwimmen (1W6 SP) sie umbringen könnte
const SWIM_DETOUR := 10
const SWIM_DETOUR_NEAR := 4
const SWIM_NEAR := 3
const SWIM_DETOUR_WEAK := 60
const SWIM_LIFE := 6
## Transversalis, um sich zu retten: Ohne erlaubte Flucht lohnt er sich nur, wenn er so viele Felder Abstand mehr bringt
const ESCAPE_GAIN := 4
const MONSTER_CLASSES := "res://assets/nlt/spells/monster_classes.json"

var screen: FightScreen
## Nur verbesserte KI: Zielwahl der Gegner, Verhalten und Zauberwahl der Helden im Computerkampf
var aggro := FightAggro.new()
var tactics: FightTactics
var hero_magic: FightHeroMagic
## Sprüche je Zauberklasse, Index = Enemy.spell_type
var _classes: Array = []
## Einmal gelesen (Programmstart, `Startup.warm_up`); vorher las jeder Kampfbeginn die Datei
static var _monster_classes: Array = []


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen
	_classes = monster_classes()
	tactics = FightTactics.new(self)
	hero_magic = FightHeroMagic.new(self)


## Sprüche je Zauberklasse der Gegner (`monster_classes.json`)
static func monster_classes() -> Array:
	if _monster_classes.is_empty() and FileAccess.file_exists(MONSTER_CLASSES):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MONSTER_CLASSES))
		_monster_classes = data.get("classes", []) if data is Dictionary else []
	return _monster_classes


static func _improved() -> bool:
	return not Settings.rules.original_ai


## Eine Phase der Figur ausführen
func take_turn(figure: FightFigure) -> void:
	if figure is FightEnemy:
		(figure as FightEnemy).charge_steps = 0
		if FightDonkey.is_donkey(figure):
			await FightDonkey.take_turn(self, figure)
			return
		FightDonkey.tempt(self, figure as FightEnemy)
		await _enemy_turn(figure)
	else:
		await _hero_turn(figure)


# --- Gegner ---------------------------------------------------------------------------

func _enemy_turn(enemy: FightEnemy) -> void:
	# Im Zweikampf flieht der Gegner nie (Flucht-LE 0)
	var flee_life := 0 if screen.fight_kind == FightScene.Kind.DUEL else enemy.enemy.flee_at_life
	while enemy.bp >= 1 and enemy.is_capable() and not _finished():
		# Angekettet (A128): rührt sich nicht, bis es ein Held angreift; dann schlägt es nach allem, was neben ihm steht
		if enemy.has_status(&"chained"):
			var reached := _melee_target_field(enemy) if enemy.fights_everyone() else Vector2i(-1, -1)
			enemy.bp = 0
			if reached.x >= 0:
				await screen.melee(enemy, screen._figure_at(reached), reached)
			return
		if enemy.life <= flee_life:
			enemy.add_status(&"fleeing")
		if enemy.has_status(&"fleeing"):
			await _flee(enemy)
			return
		# Besänftigt (Bannbaladin): greift nicht an
		if enemy.has_status(&"pacified"):
			return
		if await _ignite_powder(enemy):
			return
		if enemy.enemy.spell_type < _classes.size() and enemy.astral() >= ENEMY_MIN_ASTRAL:
			if await _enemy_spell(enemy):
				return
		if enemy.has_ranged() and await _enemy_ranged(enemy):
			return
		# Nahkampf: Das Original verlangt dafür keine 3 BP
		var field := _melee_target_field(enemy)
		if field.x >= 0:
			enemy.bp = maxi(0, enemy.bp - FightScreen.ATTACK_BP)
			await screen.melee(enemy, screen._figure_at(field), field)
			return
		if enemy.bp <= 0:
			return
		await _approach(enemy)


## Pulverfass zünden (A122, Nutzerwunsch 22.12.2026), wenn die Explosion mehr Helden trifft als Gegner: Zauberer mit
## Ignifaxius, Bogenschützen mit einem Brandpfeil. Beides geht zu 40 % daneben. Liefert true, wenn versucht.
func _ignite_powder(enemy: FightEnemy) -> bool:
	if Settings.rules.no_new_decorations or enemy.fights_for_heroes() or enemy.bp < FightScreen.ATTACK_BP:
		return false
	var spell: Spell = screen.magic.monster_spells[CombatMagicDSA2.MONSTER_IGNIFAXIUS]
	var casts: bool = enemy.enemy.spell_type < _classes.size() and _classes[enemy.enemy.spell_type].has(float(spell.number)) \
			and enemy.astral() >= CombatMagicDSA2.BURN_COST and enemy.bp >= screen.magic.cast_bp()
	var shoots := enemy.missiles_left > 0 and not enemy.enemy.natural_missiles
	if not casts and not shoots:
		return false
	var best := Vector2i(-1, -1)
	var gain := 0
	for field in screen.terrain.powder_fields():
		var difference := 0
		for figure in screen.terrain.blast_victims(field):
			difference += 1 if figure.fights_for_heroes() else -1
			if figure == enemy:
				difference -= 1   # sich selbst in die Luft zu sprengen lohnt nur im Notfall
		if difference > gain and screen.battlefield.line_of_sight(enemy.cell, field):
			gain = difference
			best = field
	if best.x < 0:
		return false
	enemy.bp = 0
	await enemy.face_towards(best, screen.turn_frame_duration)
	if casts:
		screen._notice(I18n.t(FightTerrain.TEXT_AIMS_AT_POWDER) % enemy.display_name(), 1.5)
		await screen.magic.cast(enemy, spell, null, best, true)
		return true
	enemy.missiles_left -= 1
	screen._notice(I18n.t(FightTerrain.TEXT_FIRE_ARROW) % enemy.display_name(), 1.5)
	enemy.perform("shoot", screen.action_fps)
	await screen._fly_missile(enemy.cell, best, FightScreen.MISSILE_SHOT, enemy.facing)
	await screen.terrain.fire_at(best)
	return true


## Fernkampf eines Gegners. Liefert true, wenn die Phase damit vorbei ist (geschossen).
## Sieht er kein Ziel, läuft er zum nächsten Schussfeld und hat danach keine BP mehr; ein Ziel, das
## dann angrenzt, greift er trotzdem noch im Nahkampf an (wie im Original).
func _enemy_ranged(enemy: FightEnemy) -> bool:
	var candidates := _candidates(enemy, _opponent_filter(enemy))
	if FightAggro.applies(enemy):
		candidates = FightAggro.bound(enemy, candidates)
	var target: FightFigure = null
	if enemy.bp > 2:
		target = _find_target(enemy, candidates, 0)
	if target == null:
		if not enemy.has_status(&"banned"):
			await _walk_to(enemy, _shooting_fields(candidates))
		enemy.bp = 0
		return false
	if _gap(enemy, target) < 2:
		# Verbesserte KI: einen Schritt zurück auf ein Schussfeld, wenn danach noch 3 BP bleiben
		if not (_improved() and await _step_back(enemy, target)):
			return false
	enemy.bp = maxi(0, enemy.bp - FightScreen.ATTACK_BP)
	aggro.aim(screen, target)
	await screen.enemy_ranged_attack(enemy, target)
	return true


## Monsterspruch (KAMPF.md 14.5). Liefert true, wenn gezaubert
## (oder es versucht) wurde.
func _enemy_spell(enemy: FightEnemy) -> bool:
	var numbers: Array = _classes[enemy.enemy.spell_type]
	var spells: Array[Spell] = []
	for number: int in numbers:
		spells.append(screen.magic.monster_spells[number])
	return await _choose_and_cast(enemy, spells, _monster_filter, _monster_valid)


## Zielart eines Monsterspruchs als Zielfilter; −1 = unbrauchbar.
## Original: Zielart „eigene Seite“ ergibt Filter 0, und der gilt beim Monster als unbrauchbar –
## Gegner sprechen Balsam, Axxeleratus, Saft Kraft und „Verwandlung beenden“ deshalb nie.
## Verhexte Gegner sprechen nur Sprüche auf sich selbst. Die verbesserte KI nutzt beides.
func _monster_filter(enemy: FightEnemy, spell: Spell) -> int:
	if spell.target == Spell.Target.NONE:
		return Filter.SELF
	var own_side := spell.target == Spell.Target.OWN_SIDE
	if _improved():
		if own_side:
			return _own_filter(enemy)
		return Filter.HEROES if spell.number in HEROES_ONLY and not enemy.fights_for_heroes() \
				else _opponent_filter(enemy)
	if enemy.fights_for_heroes() or own_side:
		return -1
	return Filter.HEROES if spell.number in HEROES_ONLY else _opponent_filter(enemy)


## Passt das gewählte Ziel zum Monsterspruch?
func _monster_valid(spell: Spell, target: FightFigure) -> bool:
	match spell.number:
		1:
			return target.has_status(&"petrified") or target.has_status(&"fly_agaric")
		2:
			return not target.has_status(&"pacified") and not target.has_status(&"fleeing")
		3:
			return not target.has_status(&"bewitched") and not target.has_status(&"fleeing")
		4:
			return not target.has_status(&"fleeing") and (not target.is_hero()
					or not target.has_status(&"petrified") and not target.has_status(&"banned"))
		5:
			return target is FightEnemy and target.round_phases() < 4
		6:
			return screen.magic.missing_life(target) > 5
		7:
			return not target.has_status(&"blinded") and not target.has_status(&"fleeing")
		9, 10:   # Schadenszauber gegen ein Gardianum sind vergeudet
			return not _improved() or not screen.magic.is_shielded(target)
		12:
			return not target.has_status(&"berserk")
		14:
			return not target.has_status(&"petrified") and not target.has_status(&"fleeing")
	return true


# --- Helden ---------------------------------------------------------------------------

func _hero_turn(slot: FightHeroSlot) -> void:
	_npc_rules(slot)
	if slot.last_action == FightHeroSlot.Action.GUARD:   # Sichern gilt nur bis zur nächsten Phase
		slot.last_action = FightHeroSlot.Action.WAIT
	# Mit genau 1 BP tut die KI nichts
	if slot.bp == 1:
		slot.bp = 0
	var may_cast := true
	if _improved() and not slot.has_status(&"fleeing"):
		await tactics.drink(slot)
	if await _escape_by_magic(slot):
		return
	while slot.bp > 0 and slot.is_capable() and not _finished():
		if slot.has_status(&"fleeing"):
			if slot.has_status(&"banned"):
				slot.bp = 0
				return
			await _flee(slot)
			return
		if may_cast and slot.auto_magic and slot.hero.is_spellcaster() \
				and slot.astral() >= (FightHeroMagic.LEAST_ASTRAL if _improved() else HERO_MIN_ASTRAL):
			if await _hero_spell(slot):
				return
			may_cast = false
			if slot.bp <= 0:
				return
		if _improved():
			if slot.ranged_weapon() == null and await tactics.withdraw(slot):
				return
			await tactics.fetch_weapon(slot)
			if slot.bp <= 0:
				return
		if slot.ranged_weapon() == null:
			var target: FightFigure = null
			if slot.bp > 2:
				target = _melee_target_hero(slot)
			if target != null:
				slot.bp -= FightScreen.ATTACK_BP
				await screen.melee(slot, target, _adjacent_field(slot, target))
				return
			if slot.has_status(&"banned"):
				slot.bp = 0
				return
			var threat: FightFigure = tactics.donkey_threat(slot) if _improved() else null
			if threat == null or not await _approach_one(slot, threat):
				await _approach(slot)
		elif not slot.has_ammo() and not slot.backpack_ammo_slot().is_empty():
			# Munition im Rucksack: nachladen, sobald die BP reichen (PT51), sonst in der nächsten Runde
			if slot.bp < FightScreen.RELOAD_BP:
				slot.bp = 0
				return
			slot.reload_ammo()
			slot.bp -= FightScreen.RELOAD_BP
			slot.update_figure()
		elif not slot.has_ammo():
			var took := slot.switch_to_melee_weapon()
			slot.bp = maxi(0, slot.bp - 2)
			slot.update_figure()
			if not took:
				return
		else:
			await _hero_ranged(slot)
			return


## NPC-Sonderregeln (13.3)
func _npc_rules(slot: FightHeroSlot) -> void:
	var npc := slot.hero.npc_id
	if npc == 0:
		return
	if npc == NPC_ARCHER:
		var right: Item = slot.hero.body.get(FightHeroSlot.RIGHT_HAND)
		if screen.round_number == 1 and (right == null or right.item_index != LONGBOW) \
				and slot.has_item(FightHeroSlot.ARROW) and slot.has_item(LONGBOW):
			slot.take_into(LONGBOW, FightHeroSlot.RIGHT_HAND)
			var left: Item = slot.hero.body.get(FightHeroSlot.LEFT_HAND)
			if left == null or left.item_index != FightHeroSlot.ARROW:
				slot.take_into(FightHeroSlot.ARROW, FightHeroSlot.LEFT_HAND)
			slot.update_figure()
	elif npc == NPC_COWARD or (npc == NPC_CAUTIOUS and slot.hero.life < NPC_CAUTIOUS_LIFE):
		slot.add_status(&"fleeing")
	# Steht kein regulärer Held mehr, flieht der NPC auch
	var first := _first_able_hero()
	if first != null and first.hero.npc_id != 0:
		slot.add_status(&"fleeing")
	if screen.fight_kind in [FightScene.Kind.FIRST_ENEMY_IDLE, FightScene.Kind.DUEL]:
		slot.bp = 0


## Nahkampfziel eines Helden: orthogonal angrenzend mit der höchsten Bedrohung (13.3)
func _melee_target_hero(slot: FightHeroSlot) -> FightFigure:
	var candidates := _candidates(slot, _opponent_filter(slot))
	if _improved():
		return _weakest_adjacent(slot, candidates)
	return _find_target(slot, candidates, 1)


## Fernkampf eines Helden: Ziel mit Abstand ≥ 2 → schießen;
## angrenzend → Waffenwechsel; kein Ziel → zum Schussfeld laufen und, wenn danach noch 3 BP
## bleiben, schießen. Kostet in jedem Fall 3 BP und beendet die Phase.
func _hero_ranged(slot: FightHeroSlot) -> void:
	var candidates := _candidates(slot, _opponent_filter(slot))
	var target: FightFigure = null
	if slot.bp > 2:
		target = _find_target(slot, candidates, 0)
	var shoot := false
	if target == null:
		if slot.has_status(&"banned"):
			slot.bp = 0
			return
		var walked := await _walk_to(slot, _shooting_fields(candidates))
		if walked < 0 or slot.bp < FightScreen.ATTACK_BP:
			if walked < 0 and _improved():
				FightTactics.guard(slot)
			slot.bp = 0
			return
		target = _find_target(slot, candidates, 0)
		shoot = target != null and _gap(slot, target) >= 2
	elif _gap(slot, target) < 2:
		if _improved() and await _step_back(slot, target):
			shoot = true
		else:
			slot.switch_to_melee_weapon()
			slot.bp = maxi(0, slot.bp - 2)
			slot.update_figure()
	else:
		shoot = true
	# Fernkampf der Helden trifft nur Gegner (verhexte Helden schießen nicht auf die Gruppe)
	if shoot and target is FightEnemy:
		slot.bp = maxi(0, slot.bp - FightScreen.ATTACK_BP)
		await screen.ranged_attack(slot, target, target.nearest_field(slot.cell))
	else:
		slot.bp = maxi(0, slot.bp - FightScreen.ATTACK_BP)


## Heldenspruch der KI: zufällig aus AI_HERO_SPELLS, nur Sprüche mit ZfW > −5; die verbesserte KI wählt nach Nutzen
## (`FightHeroMagic`), außer der Held ist verhext
func _hero_spell(slot: FightHeroSlot) -> bool:
	if await _banish_ghosts(slot):
		return true
	if _improved() and not slot.has_status(&"bewitched"):
		return await hero_magic.cast(slot)
	var spells: Array[Spell] = []
	for number in AI_HERO_SPELLS:
		var spell: Spell = screen.magic.spells[number]
		if slot.spell_value(spell) > -5:
			spells.append(spell)
	if spells.is_empty():
		return false
	return await _choose_and_cast(slot, spells, _hero_filter, _hero_valid)


## Letzte Rettung (mit A97, Nutzerwunsch 25.12.2026): Wer kaum noch lebt, zaubern darf und Transversalis beherrscht,
## verschwindet damit vom Brett – oder, wenn man aus diesem Kampf nicht fliehen kann, so weit weg wie möglich
func _escape_by_magic(slot: FightHeroSlot) -> bool:
	var spell: Spell = screen.magic.spells[CombatMagicDSA2.TRANSVERSALIS]
	if not slot.auto_magic or not slot.is_capable() or slot.has_status(&"bewitched") or not FightPanic.is_desperate(slot.hero) \
			or not screen.magic.usable_in_fight(spell) or slot.spell_value(spell) <= -5 or slot.bp < screen.magic.cast_bp() \
			or not screen.magic.affordable(slot, spell):
		return false
	var foes: Array[Vector2i] = []
	for foe in _candidates(slot, Filter.ENEMIES):
		if foe.is_capable():
			foes.append_array(foe.occupied_fields())
	if foes.is_empty():
		return false
	var best := Vector2i(-1, -1)
	var found := false
	var most := FightDonkey._nearest(slot.cell, foes) + ESCAPE_GAIN
	var board := screen.battlefield.board_fields()
	for field in screen.battlefield.walkable_fields():
		if screen.can_flee:
			for step in FightFigure.STEPS:
				if not found and not field + step in board:
					best = field + step
					found = true
		elif FightDonkey._nearest(field, foes) >= most and not screen.battlefield.is_deep_water(field) and screen._figure_at(field) == null:
			most = FightDonkey._nearest(field, foes)
			best = field
			found = true
	if not found:
		return false
	slot.bp = maxi(0, slot.bp - screen.magic.cast_bp())
	await screen.magic.cast(slot, spell, null, best, true)
	return true


## Steht ein Geist auf dem Brett (A121, Nachtalp), versucht ein Zauberkundiger zuerst, ihn zu bannen
func _banish_ghosts(slot: FightHeroSlot) -> bool:
	var spell: Spell = screen.magic.spells[CombatMagicDSA2.BANISH_SPIRITS]
	if slot.has_status(&"bewitched") or not screen.magic.usable_in_fight(spell) or slot.spell_value(spell) <= -5 \
			or not screen.magic.affordable(slot, spell):
		return false
	if not _candidates(slot, Filter.ENEMIES).any(func(f: FightFigure) -> bool: return _hero_valid(spell, f)):
		return false
	return await _choose_and_cast(slot, [spell] as Array[Spell], _hero_filter, _hero_valid)


## Zielart eines Heldenspruchs als Zielfilter; −1 = unbrauchbar. Verhexte Helden nur
## „beide Seiten“ (gegen die Gruppe) und Sprüche ohne Ziel.
func _hero_filter(slot: FightHeroSlot, spell: Spell) -> int:
	if slot.has_status(&"bewitched"):
		if spell.target == Spell.Target.ANY:
			return Filter.HERO_SIDE
		return Filter.SELF if spell.target == Spell.Target.NONE else -1
	match screen.magic.fight_target(spell):
		Spell.Target.OWN_SIDE:
			return Filter.PETRIFIED_HEROES if spell.number == 5 else Filter.HEROES
		Spell.Target.OPPONENTS, Spell.Target.ANY:
			return Filter.ENEMIES
	return Filter.SELF


## Passt das gewählte Ziel zum Heldenspruch?
func _hero_valid(spell: Spell, target: FightFigure) -> bool:
	var enemy := target as FightEnemy
	match spell.number:
		CombatMagicDSA2.BANISH_SPIRITS:
			return enemy != null and enemy.is_alive() and enemy.enemy.ethereal
		49:
			return not target.has_status(&"blinded") and not target.has_status(&"fleeing") \
					and not target.has_status(&"petrified")
		12:
			if enemy == null:
				return not target.has_status(&"fleeing") and not target.has_status(&"petrified")
			@warning_ignore("integer_division")
			return not target.has_status(&"petrified") and not enemy.enemy.immune_to_mundane_weapons \
					and not target.has_status(&"fleeing") and enemy.life >= enemy.max_life / 3 \
					and _has_free_neighbour(target)
		72:
			return not target.has_status(&"petrified") and not target.has_status(&"fleeing")
		33:
			var hero := (target as FightHeroSlot).hero if target is FightHeroSlot else null
			var life := hero.life if hero != null else enemy.life
			var max_life := hero.max_life if hero != null else enemy.max_life
			@warning_ignore("integer_division")
			return life <= max_life / 2 or life <= 9
		8:
			@warning_ignore("integer_division")
			return enemy != null and not target.has_status(&"petrified") \
					and not target.has_status(&"fleeing") and enemy.life >= enemy.max_life / 3
		54:
			return not target.has_status(&"fleeing") and not target.has_status(&"petrified") \
					and target.attack_value() > 6
		52:
			@warning_ignore("integer_division")
			return enemy != null and not target.has_status(&"fleeing") and enemy.life >= enemy.max_life / 5
		53:
			return not target.has_status(&"fleeing")
		27:
			return not target.has_status(&"axxeleratus") and _strong_opposition(target)
		46:
			return not target.has_status(&"duplicatus") and _strong_opposition(target)
		56:
			return not target.has_status(&"berserk") and _strong_opposition(target)
		5:
			return target.has_status(&"petrified")
	return true


## Axxeleratus, Duplicatus, Saft Kraft nur gegen mehr als 3 Gegner, nicht auf Fliehende
## oder Versteinerte
func _strong_opposition(target: FightFigure) -> bool:
	var active := screen._enemies_on_board().filter(func(e: FightEnemy) -> bool:
		return not e.fights_for_heroes() and e.is_capable()).size()
	return not target.has_status(&"fleeing") and not target.has_status(&"petrified") and active > 3


## Horriphobus: Der Gegner braucht ein freies Nachbarfeld oder den Brettrand, um zu fliehen
func _has_free_neighbour(target: FightFigure) -> bool:
	var walkable := screen.battlefield.walkable_fields()
	var board := screen.battlefield.board_fields()
	if target.is_wide():
		var free := _free_anchors(target, false)
		return FightFigure.STEPS.any(func(step: Vector2i) -> bool: return free.has(target.cell + step))
	for step in FightFigure.STEPS:
		var field: Vector2i = target.cell + step
		if not field in board or (field in walkable and screen._figure_at(field) == null):
			return true
	return false


# --- Spruchwahl (gemeinsam) ---------------------------------------------------------------------

## Spruchwahl für Gegner und Helden. Bis zu fünf Versuche; je Versuch wird
## gezogen, bis ein brauchbarer Spruch kommt (nicht derselbe wie zuletzt). Hat der Spruch kein Ziel
## in Reichweite, läuft die Figur heran (Berührung: neben ein Ziel; Fernzauber: auf ein Schussfeld)
## und zaubert, wenn danach noch 5 BP bleiben. Ziel = höchste Bedrohung; erst danach wird geprüft,
## ob es zum Spruch passt – sonst nächster Versuch. Liefert true, wenn gezaubert wurde.
func _choose_and_cast(caster: FightFigure, spells: Array[Spell], filter_of: Callable, valid: Callable) -> bool:
	var last: Spell = null
	var picks := 0
	for attempt in SPELL_TRIES:
		var retry := false
		while caster.bp > 0:
			var spell := _pick_spell(spells, last)
			picks += 1
			if spell == null or picks > MAX_PICKS:
				return false
			last = spell
			var filter: int = filter_of.call(caster, spell)
			if filter < 0 or (_improved() and not screen.magic.affordable(caster, spell)):
				continue
			if filter == Filter.SELF:
				if valid.call(spell, caster):
					await _cast(caster, spell, caster)
					return true
				retry = true
				break
			var reach := 0 if spell.ranged else 1
			var candidates := _candidates(caster, filter)
			if _improved():
				if FightAggro.applies(caster) and _opposing(filter):
					candidates = FightAggro.bound(caster as FightEnemy, candidates)
				candidates = candidates.filter(func(f: FightFigure) -> bool: return valid.call(spell, f))
			var healing := spell.number in (MONSTER_HEALING if spell.monster else HEALING_SPELLS)
			var target := _spell_target(caster, candidates, reach, healing)
			if target == null:
				if caster.has_status(&"banned"):
					caster.bp = 0
					break
				var fields := _shooting_fields(candidates) if spell.ranged else _adjacent_fields(candidates)
				if await _walk_to(caster, fields) < 0:
					retry = true
					break
				if caster.bp < screen.magic.cast_bp():
					caster.bp = 0
					break
				target = _spell_target(caster, candidates, reach, healing)
				if target == null:
					retry = true
					break
			elif caster is FightHeroSlot and caster.bp < screen.magic.cast_bp():
				# Original (nur Helden-KI): Ziel gefunden, aber zu wenig BP – die ganze Phase ist
				# vorbei. Die verbesserte KI kämpft stattdessen normal weiter.
				if not _improved():
					caster.bp = 0
				return false
			if not valid.call(spell, target):
				retry = true
				break
			if FightAggro.applies(caster) and _opposing(filter):
				aggro.aim(screen, target)
			await _cast(caster, spell, target)
			return true
		if not retry:
			return false
	return false


## Zufälliger Spruch, nicht derselbe wie `last`; null, wenn fünfmal hintereinander derselbe kam
func _pick_spell(spells: Array[Spell], last: Spell) -> Spell:
	for i in SAME_SPELL_TRIES:
		var spell: Spell = GameState.rules.dice.pick(spells)
		if spell != last:
			return spell
	return null


## Ziel eines Spruchs: höchste Bedrohung; Heilsprüche der verbesserten KI nehmen den am schwersten
## Verwundeten
func _spell_target(caster: FightFigure, candidates: Array[FightFigure], reach: int, healing: bool) -> FightFigure:
	if not (healing and _improved()):
		return _find_target(caster, candidates, reach)
	var reachable := candidates.filter(func(f: FightFigure) -> bool: return _find_target(caster, [f], reach) != null)
	reachable.sort_custom(func(a: FightFigure, b: FightFigure) -> bool:
		return screen.magic.missing_life(a) > screen.magic.missing_life(b))
	return reachable[0] if not reachable.is_empty() else null


## Spruch sprechen: 5 BP. Reichen die AE nicht, verfällt die Phase ohne Spruch (das Original
## prüft die AE erst beim Sprechen; die verbesserte KI wählt solche Sprüche gar nicht).
func _cast(caster: FightFigure, spell: Spell, target: FightFigure) -> void:
	caster.bp = maxi(0, caster.bp - screen.magic.cast_bp())
	if not screen.magic.affordable(caster, spell):
		return
	await screen.magic.cast(caster, spell, target, target.nearest_field(caster.cell), true)


# --- Ziele -------------------------------------------------------------------------------------

## Trifft der Filter eines Gegners die Heldenseite?
static func _opposing(filter: int) -> bool:
	return filter in [Filter.HERO_SIDE, Filter.HEROES, Filter.EVERYONE]


## Zielfilter der Gegenseite: Gegner → Heldenseite, Heldenseite → Gegner
static func _opponent_filter(figure: FightFigure) -> int:
	if figure.fights_everyone():
		return Filter.EVERYONE
	return Filter.ENEMIES if figure.fights_for_heroes() else Filter.HERO_SIDE


## Zielfilter der eigenen Seite (nur verbesserte KI)
static func _own_filter(figure: FightFigure) -> int:
	if figure.fights_everyone():
		return Filter.SELF
	return Filter.HERO_SIDE if figure.fights_for_heroes() else Filter.ENEMIES


## Figuren auf dem Brett, die zum Filter passen: 0 lebende Gegner,
## 1 handlungsfähige Helden und Gegner auf Heldenseite, 3 handlungsfähige Helden, 4 versteinerte
## Helden, 5 alle anderen (A114: ein aufgebrachtes Wesen). Ein aufgebrachtes Wesen ist auch für die Gegner ein Ziel. Im
## Zweikampf (Kampfart 5) greifen Gegner nur den ersten Helden an.
##
## Der Packesel ist kein Ziel wie die Helden: Nur ein Gegner, der es auf ihn abgesehen hat, greift ihn an, und dann nur ihn
## (`FightDonkey.tempt`).
func _candidates(figure: FightFigure, filter: int) -> Array[FightFigure]:
	var out: Array[FightFigure] = []
	if filter in [Filter.HERO_SIDE, Filter.EVERYONE] and figure.has_status(FightDonkey.HUNTS):
		var donkey := FightDonkey.find(screen)
		if FightDonkey.is_prey(donkey):
			out.append(donkey)
			return out
	for other in screen.battlefield.figures_on_board():
		if other.fled or FightDonkey.is_donkey(other):
			continue
		var ok := false
		match filter:
			Filter.ENEMIES:
				ok = other is FightEnemy and not other.fights_for_heroes()
			Filter.HERO_SIDE:
				ok = (other.fights_for_heroes() and not other.has_status(&"chained") or other.fights_everyone() and other != figure) \
					and other.is_capable()
			Filter.EVERYONE:
				ok = other != figure and other.is_capable()
			Filter.HEROES:
				ok = other is FightHeroSlot and other.is_capable()
			Filter.PETRIFIED_HEROES:
				ok = other is FightHeroSlot and other.has_status(&"petrified")
		if ok and figure is FightEnemy and not figure.fights_for_heroes() and other is FightHeroSlot \
				and screen.fight_kind == FightScene.Kind.DUEL:
			ok = other == screen.duel_hero()
		if ok:
			out.append(other)
	return out


## Ziel suchen: unter den Kandidaten in Reichweite (`reach` Felder Manhattan, bei 1
## also ohne Diagonalen; 0 = ganzes Brett) mit freier Sichtlinie die höchste Bedrohung; bei
## Gleichstand das zuerst gefundene Feld. Gegner der verbesserten KI bewerten Helden nach `FightAggro.worth`
func _find_target(figure: FightFigure, candidates: Array, reach: int) -> FightFigure:
	var blocked := _blockers(figure)
	var sorted := candidates.duplicate()
	sorted.sort_custom(func(a: FightFigure, b: FightFigure) -> bool:
		return a.cell.x < b.cell.x or (a.cell.x == b.cell.x and a.cell.y < b.cell.y))
	var best: FightFigure = null
	var most := -INF
	var by_worth := FightAggro.applies(figure)
	for candidate: FightFigure in sorted:
		if reach > 0 and _gap(figure, candidate) > reach:
			continue
		var to := candidate.nearest_field(figure.cell)
		if not FightScene.line_clear(figure.nearest_field(to), to, blocked):
			continue
		var value: float = aggro.worth(screen, figure as FightEnemy, candidate) \
				if by_worth and (candidate.fights_for_heroes() or figure.fights_everyone()) else float(candidate.threat())
		if best == null or value > most:
			most = value
			best = candidate
	return best


## Nahkampfziel eines Gegners: die vier Nachbarfelder ab der Blickrichtung, das erste gültige Ziel
## (13.2); so auch Untote der verbesserten KI, alle anderen wählen nach `FightAggro.adjacent_target` (verhexte und verbündete
## Wesen den am schwersten Verwundeten). (−1, −1) wenn keines.
func _melee_target_field(enemy: FightEnemy) -> Vector2i:
	var candidates := _candidates(enemy, _opponent_filter(enemy))
	var stubborn := FightAggro.applies(enemy) and FightAggro.kind_of(enemy, screen) == FightAggro.Kind.MINDLESS
	if _improved() and not stubborn:
		var target := aggro.adjacent_target(screen, enemy, candidates) if FightAggro.applies(enemy) else _weakest_adjacent(enemy, candidates)
		return _adjacent_field(enemy, target) if target != null else Vector2i(-1, -1)
	var own: Array[Vector2i] = enemy.occupied_fields() if enemy.is_wide() else ([enemy.cell] as Array[Vector2i])
	for k in FightFigure.STEPS.size():
		for from in own:
			var field: Vector2i = from + FightFigure.STEPS[(enemy.facing + k) % FightFigure.STEPS.size()]
			var other := screen._figure_at(field)
			if other != null and other in candidates:
				return field
	return Vector2i(-1, -1)


## Verbesserte KI: angrenzendes Ziel mit der wenigsten LE, bei Gleichstand die höchste Bedrohung
func _weakest_adjacent(figure: FightFigure, candidates: Array[FightFigure]) -> FightFigure:
	var best: FightFigure = null
	for other in candidates:
		if _adjacent_field(figure, other).x < 0:
			continue
		if best == null or _life(other) < _life(best) or (_life(other) == _life(best) and other.threat() > best.threat()):
			best = other
	return best


## Ein Feld der Figur `other`, das orthogonal an `figure` grenzt; (−1, −1) wenn keines
static func _adjacent_field(figure: FightFigure, other: FightFigure) -> Vector2i:
	for field in other.occupied_fields():
		if (field - figure.nearest_field(field)) in FightFigure.STEPS:
			return field
	return Vector2i(-1, -1)


static func _life(figure: FightFigure) -> int:
	return (figure as FightHeroSlot).hero.life if figure is FightHeroSlot else (figure as FightEnemy).life


## Erster handlungsfähiger Held (nicht verhext) nach Platz
func _first_able_hero() -> FightHeroSlot:
	for slot in screen._hero_slots():
		if slot.visible and slot.is_capable() and not slot.has_status(&"bewitched"):
			return slot
	return null


# --- Laufen ------------------------------------------------------------------------------------

## Hinlaufen zum nächsten Feld neben einem Ziel (Wegsuche Modus 0/1 bzw. 5/4). Kein Weg oder stehen
## geblieben → keine BP mehr; danach unter 3 BP → keine BP mehr (für einen Angriff reicht es nicht).
## Die verbesserte KI nimmt bei gleich weiten Feldern das neben dem bedrohlichsten Ziel; ihre Gegner gehen für ein Ziel, das ihnen
## mehr wert ist, auch ein paar Felder weiter (`FightAggro.pull`), und Türen werden geöffnet, wenn das den Weg stark verkürzt.
func _approach(figure: FightFigure) -> void:
	var candidates := _candidates(figure, _opponent_filter(figure))
	var fields := _adjacent_fields(candidates)
	if _improved():
		fields = _by_threat(fields, candidates)
	if figure.is_wide():
		fields = _anchors_beside(candidates, figure.span())
	if _improved() and await tactics.open_door(figure, fields):
		if figure.bp < FightScreen.ATTACK_BP:
			figure.bp = 0
		return
	var pulls := {}
	if FightAggro.applies(figure):
		for other in candidates:
			var pull := FightAggro.pull(screen, figure as FightEnemy, other)
			var one: Array[FightFigure] = [other]
			for field in _anchors_beside(one, figure.span()) if figure.is_wide() else _adjacent_fields(one):
				pulls[field] = maxf(pulls.get(field, -INF), pull)
	var walked := await _walk_to(figure, fields, pulls)
	if walked < 0 and FightDonkey.blocks(self, figure):   # der Esel steht im Weg: dann eben er
		figure.add_status(FightDonkey.HUNTS)
		return
	if walked <= 0 and figure is FightHeroSlot and _improved():
		await tactics.close_up(figure as FightHeroSlot)
		FightTactics.guard(figure as FightHeroSlot)
	if walked <= 0 or figure.bp < FightScreen.ATTACK_BP:
		figure.bp = 0


## Nur auf dieses Ziel zu; false, wenn es nicht zu erreichen ist
func _approach_one(slot: FightHeroSlot, target: FightFigure) -> bool:
	var one: Array[FightFigure] = [target]
	if await _walk_to(slot, _adjacent_fields(one)) <= 0:
		return false
	if slot.bp < FightScreen.ATTACK_BP:
		slot.bp = 0
	return true


## Felder orthogonal neben den Kandidaten
func _adjacent_fields(candidates: Array[FightFigure]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for other in candidates:
		for occupied in other.occupied_fields():
			for step in FightFigure.STEPS:
				out.append(occupied + step)
	return out


## Ankerfelder einer Figur mit `side` × `side` Feldern neben den Kandidaten, die mit der höchsten Bedrohung zuerst
func _anchors_beside(candidates: Array[FightFigure], side: int) -> Array[Vector2i]:
	var sorted := candidates.duplicate()
	sorted.sort_custom(func(a: FightFigure, b: FightFigure) -> bool: return a.threat() > b.threat())
	var out: Array[Vector2i] = []
	for other: FightFigure in sorted:
		for occupied in other.occupied_fields():
			out.append_array(FightFigure.anchors_beside(occupied, side))
	return out


## Felder neben den Kandidaten, die mit der höchsten Bedrohung zuerst (für `nearest`, das bei
## Gleichstand das zuerst genannte Feld behält)
func _by_threat(_fields: Array[Vector2i], candidates: Array[FightFigure]) -> Array[Vector2i]:
	var sorted := candidates.duplicate()
	sorted.sort_custom(func(a: FightFigure, b: FightFigure) -> bool: return a.threat() > b.threat())
	return _adjacent_fields(sorted)


## Schussfelder (KAMPF.md 10.2): Felder mit Abstand ≥ 2 zu einem Ziel und freier Sichtlinie zu ihm
func _shooting_fields(candidates: Array[FightFigure]) -> Array[Vector2i]:
	var blocked := screen.battlefield.sight_blockers()
	var out: Array[Vector2i] = []
	for field in screen.battlefield.walkable_fields():
		for other in candidates:
			var to := other.nearest_field(field)
			if _distance(field, to) >= 2 and FightScene.line_clear(field, to, blocked):
				out.append(field)
				break
	return out


## Verbesserte KI: Steht ein Ziel angrenzend, auf ein Schussfeld zu ihm zurückweichen, wenn danach
## noch 3 BP für den Schuss bleiben. Liefert true, wenn das geklappt hat.
func _step_back(figure: FightFigure, target: FightFigure) -> bool:
	var finder := _pathfinder(figure)
	var blocked := _blockers(figure)
	var best := Vector2i(-1, -1)
	for field in screen.battlefield.walkable_fields():
		var steps := finder.distance_to(field)
		if steps <= 0 or steps > figure.bp - FightScreen.ATTACK_BP:
			continue
		var to := target.nearest_field(field)
		if _distance(field, to) < 2 or not FightScene.line_clear(field, to, blocked):
			continue
		if best.x < 0 or steps < finder.distance_to(best):
			best = field
	if best.x < 0:
		return false
	var path := finder.path_to(best)
	figure.bp -= await screen.terrain.walk(figure, path)
	if screen.terrain.stranded:
		figure.bp = 0
	return figure.cell == best


## Zum nächsten erreichbaren der `candidates` laufen, so weit die BP reichen. Liefert die Zahl der
## Schritte, −1 wenn keines erreichbar ist. Wasser: Menschen und Menschenähnliche wägen den Umweg gegen das Schwimmen ab
## (`SWIM_DETOUR`), Tiere gehen nie hinein, sondern höchstens ans Ufer. `pulls`: Feld → so viele Schritte mehr ist es wert;
## die verbesserte KI hält außerdem Abstand zu Pulverfässern (`FightTactics.risky_fields`).
func _walk_to(figure: FightFigure, candidates: Array[Vector2i], pulls := {}) -> int:
	var finder := _crossing(figure, _swim_detour(figure, candidates))
	var risky := tactics.risky_fields(figure) if _improved() else {}
	var target := finder.nearest(candidates) if pulls.is_empty() and risky.is_empty() else _best_field(finder, candidates, pulls, risky)
	if target.x < 0 and not FightTerrain.crosses_water(figure) and _pathfinder(figure, true).nearest(candidates).x >= 0:
		target = _bank(figure, finder, candidates)
	if target.x < 0:
		return -1
	var path := finder.path_to(target).slice(0, figure.bp)
	if path.is_empty():
		return 0
	var walked := await screen.terrain.walk(figure, path)
	figure.bp = 0 if screen.terrain.stranded else figure.bp - walked
	if figure is FightEnemy:
		(figure as FightEnemy).charge_steps += walked   # Anlauf für den Ansturm (`Enemy.charge`)
	return walked


## Erreichbares Feld mit dem kürzesten Weg, Vorlieben (`pulls`) und Gefahren (`risky`) eingerechnet
static func _best_field(finder: FightPathfinder, candidates: Array[Vector2i], pulls: Dictionary, risky: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var least := INF
	for field in candidates:
		var steps := finder.distance_to(field)
		if steps < 0:
			continue
		var cost: float = steps - float(pulls.get(field, 0.0)) + float(risky.get(field, 0))
		if cost < least or cost == least and finder.turns_to(field) < finder.turns_to(best):
			least = cost
			best = field
	return best


## Flucht über den nächsten Brettrand (Wegsuche Modus 3 bzw. 7); reichen die BP, verlässt die Figur
## das Brett, sonst läuft sie so weit sie kommt. Danach ist die Phase vorbei.
func _flee(figure: FightFigure, swim := false) -> void:
	var finder := _pathfinder(figure, true) if swim else _crossing(figure, SWIM_DETOUR_NEAR)
	var board := {}
	for field in screen.battlefield.board_fields():
		board[field] = true
	var exits := _free_anchors(figure, false) if figure.is_wide() else {}
	var best_path: Array[Vector2i] = []
	var best_cost := 1 << 30
	for field in screen.battlefield.walkable_fields():
		if finder.distance_to(field) < 0:
			continue
		for step in FightFigure.STEPS:
			var outside: Vector2i = field + step
			if figure.is_wide():
				# hinaus geht es, sobald ein Teil ihrer Felder jenseits des Bretts liegt und der Rest frei ist
				if not exits.has(outside) or FightFigure.square(outside, figure.span()).all(func(part: Vector2i) -> bool: return board.has(part)):
					continue
			elif board.has(outside):
				continue
			var path := finder.path_out_to(outside)
			var cost := finder.distance_to(path[-2]) if path.size() > 1 else 0
			if not path.is_empty() and cost < best_cost:
				best_path = path
				best_cost = cost
	if best_path.is_empty() and not swim and not screen.terrain.wet_fields(figure).is_empty():
		await _flee(figure, true)
		return
	if best_path.is_empty():
		figure.bp = 0
		# F83: Ein Held ohne Fluchtweg (Horriphobus, eingeschlossen) verliert die Angst und handelt ab dem nächsten Zug
		# wieder. Im Original bleibt er bis Kampfende fliehend; ist er der letzte Handlungsfähige, endet der Kampf nie.
		if figure is FightHeroSlot:
			figure.remove_status(&"fleeing")
			figure.remove_status(FightPanic.PANICKED)
		return
	var steps := best_path.slice(0, figure.bp)
	await screen.terrain.walk(figure, steps)
	figure.bp = 0
	if steps.size() == best_path.size() and not screen.terrain.stranded:
		screen.leave_board(figure)


## Ankerfelder, auf denen eine große Figur stehen kann: alle ihre Felder begehbar und ohne andere Figur.
## `inside` = false: Teile dürfen auch jenseits des Bretts liegen (Flucht)
func _free_anchors(figure: FightFigure, inside := true) -> Dictionary:
	var free := {}
	for field in screen.battlefield.walkable_fields():
		free[field] = true
	for other in screen.battlefield.figures_on_board():
		if other != figure:
			for field in other.occupied_fields():
				free.erase(field)
	var board := {}
	if not inside:
		for field in screen.battlefield.board_fields():
			board[field] = true
	var out := {}
	for field: Vector2i in free:
		for part in FightFigure.square(Vector2i.ZERO, figure.span()):
			var anchor := field - part
			if out.has(anchor):
				continue
			if FightFigure.square(anchor, figure.span()).all(func(at: Vector2i) -> bool: return free.has(at) or (not inside and not board.has(at))):
				out[anchor] = true
	return out


## Wegsuche der Figur; ums Wasser macht sie einen Bogen, wenn sie nicht `swim` soll. `opened`: Durchgänge, die als offen gelten
func _pathfinder(figure: FightFigure, swim := false, opened: Array[Vector2i] = []) -> FightPathfinder:
	if figure.is_wide():
		var anchors: Array[Vector2i] = []
		anchors.assign(_free_anchors(figure).keys())
		return FightPathfinder.new(anchors, [], figure.cell)
	var occupied: Array[Vector2i] = []
	for other in screen.battlefield.figures_on_board():
		if other != figure:
			occupied.append_array(other.occupied_fields())
	if not swim:
		occupied.append_array(screen.terrain.wet_fields(figure))
	return FightPathfinder.new(screen.battlefield.walkable_fields() + opened, occupied, figure.cell, [], 0, _thin_ice(figure))


## Eisfelder, um die die verbesserte KI einen kleinen Bogen macht: Jedes zählt wie ein Feld Umweg
func _thin_ice(figure: FightFigure) -> Array[Vector2i]:
	return screen.terrain.icy_fields(figure) if _improved() else ([] as Array[Vector2i])


## Wegsuche, die durchs Wasser führt, wenn es trocken mehr als `detour` Felder länger dauert; Tiere bleiben an Land
func _crossing(figure: FightFigure, detour: int) -> FightPathfinder:
	var water := screen.terrain.wet_fields(figure)
	if water.is_empty() or figure.is_wide() or not FightTerrain.crosses_water(figure):
		return _pathfinder(figure)
	var occupied: Array[Vector2i] = []
	for other in screen.battlefield.figures_on_board():
		if other != figure:
			occupied.append_array(other.occupied_fields())
	if screen.battlefield.is_deep_water(figure.cell):   # steht schon darin
		water.append(figure.cell)
	return FightPathfinder.new(screen.battlefield.walkable_fields(), occupied, figure.cell, water, detour, _thin_ice(figure))


## Wie viele Felder Umweg der Figur das Schwimmen wert ist
func _swim_detour(figure: FightFigure, candidates: Array[Vector2i]) -> int:
	if _life(figure) <= SWIM_LIFE:
		return SWIM_DETOUR_WEAK
	var near := candidates.any(func(field: Vector2i) -> bool: return _distance(figure.cell, field) <= SWIM_NEAR)
	return SWIM_DETOUR_NEAR if near else SWIM_DETOUR


## Das trocken erreichbare Feld, das den Zielen am nächsten liegt (ein Wolf streift am Ufer entlang)
func _bank(figure: FightFigure, finder: FightPathfinder, candidates: Array[Vector2i]) -> Vector2i:
	var gap := func(field: Vector2i) -> int:
		return candidates.reduce(func(least: int, to: Vector2i) -> int: return mini(least, _distance(field, to)), 1 << 30)
	var best := figure.cell
	var best_gap: int = gap.call(best)
	for field in screen.battlefield.walkable_fields():
		var steps := finder.distance_to(field)
		if steps <= 0:
			continue
		var here: int = gap.call(field)
		if here < best_gap or here == best_gap and best != figure.cell and steps < finder.distance_to(best):
			best = field
			best_gap = here
	return best


## Sichtsperren ohne die Felder der Figur selbst (sie schießt bzw. zaubert von dort)
func _blockers(figure: FightFigure) -> Dictionary:
	var blocked := screen.battlefield.sight_blockers()
	for field in figure.occupied_fields():
		blocked.erase(field)
	return blocked


func _finished() -> bool:
	return screen.mode == FightScreen.Mode.FINISHED


## Abstand zweier Figuren in Feldern, bei 2 × 2 Feldern vom jeweils nächsten
static func _gap(a: FightFigure, b: FightFigure) -> int:
	var to := b.nearest_field(a.cell)
	return _distance(a.nearest_field(to), to)


static func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
