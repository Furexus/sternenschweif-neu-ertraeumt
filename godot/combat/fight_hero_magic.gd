class_name FightHeroMagic
extends RefCounted
## Zauberwahl der Helden im Computerkampf in der verbesserten KI (A6, Nutzerwunsch 25.12.2026, `docs/analyse/13_KAMPF_KI.md`): nach
## Nutzen statt Zufall. Für jeden Spruch und jedes erreichbare Ziel schätzt sie, was er bringt (ungefähr in LE), mal der Aussicht,
## dass die Probe gelingt, abzüglich der AE. Lohnt sich nichts, kämpft der Held mit der Waffe.
##
## Nicht gezaubert wird gegen fast Besiegte, gegen schon Gebannte und mit Schadenszaubern gegen Ziele unter einem Gardianum. Wer
## heilen kann, behält dafür einen Rest AE; kommen noch Gegnerwellen, bleibt ebenfalls etwas übrig. Fällt ein Held, wird nicht mehr gespart.

const BALSAM := 33
const SALIVA := 34
const KLARUM := 35
const GARDIANUM := 3
const ARMATRUTZ := 62
const END_TRANSFORMATION := 5
const FULMINICTUS := 52
const IGNIFAXIUS := 53
const LIGHTNING := 49
const PLUMBUMBARUM := 54
## Böser Blick, Horriphobus, Paralü
const CONTROL: Array[int] = [8, 12, 72]
## Axxeleratus, Duplicatus, Saft Kraft
const STRENGTHEN: Array[int] = [27, 46, 56]
const SPELLS: Array[int] = [BALSAM, SALIVA, KLARUM, GARDIANUM, ARMATRUTZ, END_TRANSFORMATION, FULMINICTUS, IGNIFAXIUS, LIGHTNING,
	PLUMBUMBARUM, 8, 12, 72, 27, 46, 56, Hailstorm.NUMBER]
## Zustände, in denen ein Gegner schon ausgeschaltet ist
const OUT_OF_ACTION: Array[StringName] = [&"petrified", &"fly_agaric", &"asleep", &"pacified", &"dancing", &"banned", &"bewitched",
	&"fleeing", &"greedy", &"blinded", &"knotted"]
## Ab so vielen AE sieht sich ein Held seine Sprüche an (Balsam kostet 7)
const LEAST_ASTRAL := 7
## So viele AE bleiben für die Heilung, und so viele, solange noch Gegnerwellen kommen
const HEALING_RESERVE := 7
const WAVE_RESERVE := 10
## Fast besiegt: höchstens so viele LE oder ein Fünftel
const NEARLY_BEATEN := 5
## Der Rest der Gegner zusammen: Dafür braucht es keine Zauber mehr
const LAST_LIVES := 12
## Eine AE ist so viel wert
const ASTRAL_WORTH := 0.35
## So viel muss ein Zauber mindestens bringen
const LEAST_GAIN := 4.0
## Ab so vielen Gegnern auf 3 × 3 Feldern (und keinem Freund) kommt der Hagelschlag, ab so vielen Zauberern der Gardianum
const HAIL_TARGETS := 3
const CASTERS := 2
const POWDER_TARGETS := 2

var ai: FightAI
var screen: FightScreen
## Häufigkeit der Summen von 3W20, aufsummiert: Zahl der Würfe ≤ n
static var _sums: Array[int] = []


func _init(owner: FightAI) -> void:
	ai = owner
	screen = owner.screen


## Den nützlichsten Zauber sprechen; false = es lohnt sich keiner
func cast(slot: FightHeroSlot) -> bool:
	if slot.bp < screen.magic.cast_bp():
		return false
	var best := {}
	for option in options(slot):
		option.gain *= 0.85 + 0.01 * float(GameState.rules.dice.pick(range(31)))
		if best.is_empty() or option.gain > best.gain:
			best = option
	if best.is_empty() or best.gain < LEAST_GAIN:
		return false
	var path: Array[Vector2i] = best.path
	if not path.is_empty():
		var walked := await screen.terrain.walk(slot, path)
		slot.bp = 0 if screen.terrain.stranded else slot.bp - walked
		if slot.bp < screen.magic.cast_bp():
			slot.bp = 0
			return true
	slot.bp = maxi(0, slot.bp - screen.magic.cast_bp())
	await screen.magic.cast(slot, best.spell, best.target, best.field, true)
	return true


## Alle möglichen Zauber: [{spell, target, field, path, gain}]
func options(slot: FightHeroSlot) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var reserve := _reserve(slot)
	var foes := ai._candidates(slot, FightAI.Filter.ENEMIES).filter(func(foe: FightFigure) -> bool: return foe.is_alive())
	var active := foes.filter(func(foe: FightFigure) -> bool: return not is_out(foe))
	var lives: int = active.reduce(func(sum: int, foe: FightFigure) -> int: return sum + FightAI._life(foe), 0)
	var beaten := lives <= LAST_LIVES
	var finder := ai._pathfinder(slot)
	var free_steps := 0 if slot.has_status(&"banned") else slot.bp - screen.magic.cast_bp()
	for number in SPELLS:
		var spell: Spell = screen.magic.spells[number]
		if not _knows(slot, spell):
			continue
		var heals := number in [BALSAM, SALIVA, KLARUM, END_TRANSFORMATION]
		var cost := _cost(slot, spell)
		if not heals and (beaten or slot.astral() - cost < reserve):
			continue
		var chance := chance_of(slot, spell, null)
		if number == Hailstorm.NUMBER:
			_add_hail(out, slot, spell, active, chance, cost)
			continue
		if spell.target == Spell.Target.NONE:
			var gain := _gain_of_shield(slot, number, active)
			if gain > 0.0:
				out.append(_option(spell, slot, slot.cell, [], gain * chance - cost * ASTRAL_WORTH))
			continue
		var targets: Array[FightFigure] = []
		targets.assign(_friends(slot, number) if heals or number in STRENGTHEN else active)
		for target in targets:
			var gain := _gain(slot, number, target, foes)
			if gain <= 0.0:
				continue
			var path: Variant = _way(slot, spell, target, finder, free_steps)
			if path == null:
				continue
			out.append(_option(spell, target, target.nearest_field(slot.cell), path,
				gain * chance_of(slot, spell, target) - cost * ASTRAL_WORTH - (path as Array).size() * 0.3))
	_add_powder(out, slot, beaten, reserve)
	return out


static func _option(spell: Spell, target: FightFigure, field: Vector2i, path: Array, gain: float) -> Dictionary:
	var steps: Array[Vector2i] = []
	steps.assign(path)
	return {"spell": spell, "target": target, "field": field, "path": steps, "gain": gain}


func _knows(slot: FightHeroSlot, spell: Spell) -> bool:
	return screen.magic.block_reason(slot, spell) == CombatMagic.Block.OK and slot.spell_value(spell) > -5


static func is_out(figure: FightFigure) -> bool:
	return OUT_OF_ACTION.any(func(status: StringName) -> bool: return figure.has_status(status))


## Ist schon jemand gefallen oder bewusstlos, wird nicht mehr gespart
func _reserve(slot: FightHeroSlot) -> int:
	if screen._hero_slots().any(func(other: FightHeroSlot) -> bool: return other.hero != null and (other.hero.dead or other.hero.unconscious)):
		return 0
	var heals := [BALSAM, SALIVA].any(func(number: int) -> bool: return _knows(slot, screen.magic.spells[number]))
	return (HEALING_RESERVE if heals else 0) + (WAVE_RESERVE if screen.pending_waves() > 0 else 0)


## Ungefähre Kosten
func _cost(slot: FightHeroSlot, spell: Spell) -> int:
	if spell.cost() >= 0:
		return spell.cost()
	var level := slot.level()
	match spell.number:
		FULMINICTUS:
			return mini(slot.astral(), 10 + level)
		IGNIFAXIUS:
			@warning_ignore("integer_division")
			return mini(slot.astral(), (level + 1) * 7 / 2)
		GARDIANUM:
			@warning_ignore("integer_division")
			return slot.astral() / 2
		ARMATRUTZ:
			@warning_ignore("integer_division")
			return slot.astral() / 4
		BALSAM, SALIVA, KLARUM:
			return 7
	return 5


## Aussicht der Zauberprobe: Drei W20 zusammen höchstens Eigenschaften + ZfW − Magieresistenz
static func chance_of(slot: FightHeroSlot, spell: Spell, target: FightFigure) -> float:
	if _sums.is_empty():
		var count := []
		count.resize(61)
		count.fill(0)
		for a in range(1, 21):
			for b in range(1, 21):
				for c in range(1, 21):
					count[a + b + c] += 1
		var total := 0
		for n in 61:
			total += count[n]
			_sums.append(total)
	var most := 0
	for abbr in spell.trio:
		most += slot.attribute(abbr)
	most -= GameState.rules.checks.spell_handicap(spell, slot.spell_value(spell), target.magic_resistance() if target != null else 0, 0)
	return _sums[clampi(most, 0, 60)] / 8000.0


func _friends(slot: FightHeroSlot, number: int) -> Array[FightFigure]:
	var filter := FightAI.Filter.PETRIFIED_HEROES if number == END_TRANSFORMATION else FightAI.Filter.HEROES
	var out := ai._candidates(slot, filter)
	if number in [BALSAM, SALIVA]:   # auch Bewusstlose: Mit genug LE kommen sie wieder zu sich
		for other in screen._hero_slots():
			if other.visible and other.is_alive() and not other.fled and not other in out and not other.has_status(&"petrified"):
				out.append(other)
	return out


func _missing(target: FightFigure) -> int:
	return screen.magic.missing_life(target)


## Nutzen eines Spruchs auf `target`, wenn er gelingt; 0 = sinnlos
func _gain(slot: FightHeroSlot, number: int, target: FightFigure, foes: Array[FightFigure]) -> float:
	var astral := slot.astral()
	match number:
		BALSAM, SALIVA:
			if number == SALIVA and target == slot or not ai._hero_valid(screen.magic.spells[BALSAM], target):
				return 0.0
			@warning_ignore("integer_division")
			var healed := mini(_missing(target) / 2, astral) if number == BALSAM else mini(_missing(target), astral / 2)
			return healed + (20.0 if FightPanic.is_desperate((target as FightHeroSlot).hero) else 6.0)
		KLARUM:
			var cost: int = GameState.rules.magic.poison_cure_cost((target as FightHeroSlot).hero)
			return 12.0 if cost > 0 and cost <= astral else 0.0
		END_TRANSFORMATION:
			return 30.0 if target.has_status(&"petrified") else 0.0
	if number in STRENGTHEN:
		return (14.0 if _is_beside_foe(target, foes) else 9.0) if ai._hero_valid(screen.magic.spells[number], target) else 0.0
	var enemy := target as FightEnemy
	if enemy == null or _nearly_beaten(enemy) or not ai._hero_valid(screen.magic.spells[number], enemy):
		return 0.0
	match number:
		FULMINICTUS, IGNIFAXIUS:
			if screen.magic.is_shielded(enemy):
				return 0.0
			var damage := minf(10.5 + slot.level() if number == FULMINICTUS else 3.5 * (slot.level() + 1), astral)
			return minf(damage, enemy.life) + (6.0 if damage >= enemy.life else 0.0)
		LIGHTNING:
			return 6.0 + _danger(enemy) * 0.4
		PLUMBUMBARUM:
			return 4.0 + _danger(enemy) * 0.3 if enemy.modifier(&"at") > -6 else 0.0
	# Wer ihn beherrscht, ist ihn los – je stärker er noch ist, desto besser
	if enemy.is_skeleton() and number != 72:
		return 0.0
	return minf(enemy.life * 0.5, 20.0) + _danger(enemy) * 0.5


static func _nearly_beaten(enemy: FightEnemy) -> bool:
	return enemy.life <= NEARLY_BEATEN or enemy.life * 5 <= enemy.max_life


## Wie gefährlich ist er? Stufe, Attacken je Runde und ob er zaubert
static func _danger(enemy: FightEnemy) -> float:
	return minf(enemy.level() * 2.0 + enemy.round_phases() * 5.0 + (6.0 if enemy.astral() >= FightAI.ENEMY_MIN_ASTRAL else 0.0), 30.0)


static func _is_beside_foe(figure: FightFigure, foes: Array[FightFigure]) -> bool:
	return foes.any(func(foe: FightFigure) -> bool: return FightAI._adjacent_field(figure, foe).x >= 0)


## Gardianum und Armatrutz auf sich selbst
func _gain_of_shield(slot: FightHeroSlot, number: int, active: Array) -> float:
	if number == GARDIANUM:
		var casters := active.filter(func(foe: FightEnemy) -> bool:
			return foe.enemy.spell_type < FightAI.monster_classes().size() and foe.astral() >= FightAI.ENEMY_MIN_ASTRAL).size()
		if Settings.rules.gardianum == RuleOptions.Gardianum.ORIGINAL or casters < CASTERS or screen.magic.is_shielded(slot):
			return 0.0
		return 9.0 * casters
	var beside := active.filter(func(foe: FightFigure) -> bool: return FightAI._adjacent_field(slot, foe).x >= 0).size()
	if beside == 0 or slot.modifiers.any(func(each: Dictionary) -> bool: return each.get("source", &"") == CombatMagicDSA2.ARMATRUTZ):
		return 0.0
	return 6.0 + 6.0 * beside


func _add_hail(out: Array[Dictionary], slot: FightHeroSlot, spell: Spell, active: Array, chance: float, cost: int) -> void:
	if not Hailstorm.active():
		return
	var board := screen.battlefield.board_fields()
	var seen := {}
	for foe: FightFigure in active:
		for center in Hailstorm.area(foe.cell):
			if seen.has(center) or not center in board:
				continue
			seen[center] = true
			var hit := _hit_by(Hailstorm.area(center))
			if hit[0] == 0 and hit[1] >= HAIL_TARGETS:
				out.append(_option(spell, null, center, [], 7.5 * int(hit[1]) * chance - cost * ASTRAL_WORTH))


## [Freunde, Gegner] auf den Feldern (der Esel zählt als Freund)
func _hit_by(fields: Array[Vector2i]) -> Array[int]:
	var hit: Array[int] = [0, 0]
	for figure in screen.battlefield.figures_on_board():
		if figure.occupied_fields().any(func(field: Vector2i) -> bool: return field in fields):
			hit[0 if figure.fights_for_heroes() or figure is FightHeroSlot or FightDonkey.is_donkey(figure) or figure.has_status(&"comrade") else 1] += 1
	return hit


## Ein Pulverfass zünden, neben dem Gegner stehen, aber kein Freund
func _add_powder(out: Array[Dictionary], slot: FightHeroSlot, beaten: bool, reserve: int) -> void:
	if beaten or Settings.rules.no_new_decorations or slot.astral() - CombatMagicDSA2.BURN_COST < reserve or slot.astral() < CombatMagicDSA2.BURN_COST:
		return
	for number: int in [CombatMagicDSA2.BURN, IGNIFAXIUS]:
		var spell: Spell = screen.magic.spells[number]
		if not _knows(slot, spell):
			continue
		for field in screen.terrain.powder_fields():
			var victims := screen.terrain.blast_victims(field)
			if victims.any(func(figure: FightFigure) -> bool:
					return figure is FightHeroSlot or figure.fights_for_heroes() or FightDonkey.is_donkey(figure) or figure.has_status(&"comrade")) \
					or victims.size() < POWDER_TARGETS or not screen.battlefield.line_of_sight(slot.cell, field):
				continue
			var chance := chance_of(slot, spell, null)
			if number == IGNIFAXIUS:
				chance *= 1.0 - FightTerrain.FIRE_MISSES / 100.0
			out.append(_option(spell, null, field, [], 20.0 * victims.size() * chance - CombatMagicDSA2.BURN_COST * ASTRAL_WORTH))


## Weg, nach dem der Spruch `target` erreicht (leer = von hier aus), null = in dieser Phase nicht
func _way(slot: FightHeroSlot, spell: Spell, target: FightFigure, finder: FightPathfinder, free_steps: int) -> Variant:
	var here: Array[Vector2i] = []
	if spell.ranged:
		var to := target.nearest_field(slot.cell)
		if to == slot.cell or FightScene.line_clear(slot.cell, to, ai._blockers(slot)):
			return here
	elif target == slot or FightAI._adjacent_field(slot, target).x >= 0:
		return here
	if free_steps <= 0:
		return null
	var one: Array[FightFigure] = [target]
	var place := finder.nearest(ai._shooting_fields(one) if spell.ranged else ai._adjacent_fields(one))
	if place.x < 0 or finder.distance_to(place) > free_steps:
		return null
	return finder.path_to(place)
