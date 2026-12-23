class_name Archdemon
extends RefCounted
## Der Erzdämon des misslungenen Heptagons (Ergänzung A31; das Original nennt ihn nur): Gegnerblatt mit eigener Figur
## (`tools/erzdaemon_grafik.py`) auf 2 × 2 Feldern und die Suche nach einem Platz, auf dem er erscheinen kann.

const FIGURE := "res://assets/eigen/fight/iso_chars/archdemon/archdemon.tres"
const PORTRAIT := "res://assets/eigen/fight/iso_chars/archdemon/portrait.png"
## Gegnerart, von der alles kommt, was hier nicht steht (Eigenschaften, Stufe)
const BASE_MONSTER := 80
## Eigene Nummer jenseits der Gegnerdaten: AP und Tagebuch zählen ihn nicht als Zant
const MONSTER_ID := 1000
const NAME := "Erzdämon"  # TR
## Werte (Nutzerentscheidung 20.11.2026 „sehr stark“)
const LIFE := 100
const ATTACK := 17
const PARRY := 10
const ARMOUR := 5
const ATTACKS := 2
const DAMAGE := [2, 6, 6]
const MAGIC_RESISTANCE := 20
const MOVEMENT := 12
const AP := 200


## Ergebnis der Platzsuche: Ankerfeld und die Gegner, die dafür weichen müssen (meist keine)
class Place:
	var field: Vector2i
	var victims: Array[FightEnemy] = []


static func create() -> Enemy:
	var data: Enemy = Database.enemy(BASE_MONSTER).duplicate(true)
	data.monster_id = MONSTER_ID
	data.display_name = I18n.t(NAME)
	data.figure = load(FIGURE)
	data.portrait = load(PORTRAIT)
	data.size = Enemy.Size.HUGE
	data.span = 2
	data.life = _roll(0, 0, LIFE)
	data.armour = _roll(0, 0, ARMOUR)
	data.magic_resistance = _roll(0, 0, MAGIC_RESISTANCE)
	data.attack = ATTACK
	data.parry = PARRY
	data.attacks_per_round = ATTACKS
	data.damage_1 = _roll(DAMAGE[0], DAMAGE[1], DAMAGE[2])
	data.damage_2 = data.damage_1
	data.movement_points = MOVEMENT
	data.ap_reward = AP
	data.immune_to_mundane_weapons = true
	data.flee_at_life = 0
	return data


static func _roll(count: int, sides: int, modifier: int) -> DiceRoll:
	var roll := DiceRoll.new()
	roll.count = count
	roll.sides = sides
	roll.modifier = modifier
	return roll


## Platz für den Erzdämon möglichst nahe an `target`: vier begehbare Felder ohne Objekt und ohne lebende Figur (Leichen
## stören nicht). Der Reihe nach:
## 1. ein freier Platz, von dem aus er zu einem Helden laufen kann,
## 2. irgendein freier Platz,
## 3. ein Platz, auf dem nur Gegner stehen – so wenige wie möglich; sie sterben (Nutzerwunsch 22.12.2026). Helden und
##    alle, die für sie kämpfen, weichen nie, ebenso der Endgegner und die Gegner der Sonderkämpfe.
## Ohne einen solchen Platz null: Er erscheint nicht.
## `ignored`: diese Figur zählt nicht (sie selbst sucht den Platz); `side`: Seitenlänge des Platzes (Mammut 3)
static func find_place(battlefield: FightScene, target: Vector2i, ignored: FightFigure = null, side := 2) -> Place:
	var walkable := {}
	for field in battlefield.walkable_fields():
		walkable[field] = true
	var figures := {}
	for figure in battlefield.figures_on_board():
		if figure == ignored:
			continue
		for field in figure.occupied_fields():
			figures.get_or_add(field, []).append(figure)
	var reaching := _reaching_anchors(battlefield, walkable, side)
	var best: Place = null
	var best_rank: Array[int] = []
	for anchor in _anchors(walkable, side):
		var place := Place.new()
		place.field = anchor
		var possible := true
		var distance := 1 << 20
		for field in FightFigure.square(anchor, side):
			distance = mini(distance, absi(field.x - target.x) + absi(field.y - target.y))
			for figure: FightFigure in figures.get(field, []):
				if not _may_die(battlefield, figure):
					possible = false
				elif not (figure as FightEnemy) in place.victims:
					place.victims.append(figure as FightEnemy)
		if not possible:
			continue
		var rank: Array[int] = [place.victims.size(), int(not reaching.has(anchor)), distance]
		if best == null or rank < best_rank:
			best = place
			best_rank = rank
	return best


static func _may_die(battlefield: FightScene, figure: FightFigure) -> bool:
	return figure is FightEnemy and not figure.fights_for_heroes() and not (figure as FightEnemy).is_arkandor() \
			and battlefield.special == FightScene.Special.NONE


## Ankerfelder, deren Felder (`side` × `side`) alle in `free` liegen
static func _anchors(free: Dictionary, side: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for field: Vector2i in free:
		if FightFigure.square(field, side).all(func(part: Vector2i) -> bool: return free.has(part)):
			out.append(field)
	return out


## Ankerfelder, von denen aus er neben einen lebenden Helden kommt; Figuren unterwegs zählen nicht, sie bewegen sich
static func _reaching_anchors(battlefield: FightScene, walkable: Dictionary, side: int) -> Dictionary:
	var anchors := {}
	for anchor in _anchors(walkable, side):
		anchors[anchor] = true
	var reached := {}
	var open: Array[Vector2i] = []
	for figure in battlefield.figures_on_board():
		if not figure is FightHeroSlot:
			continue
		for anchor in FightFigure.anchors_beside(figure.cell, side):
			if anchors.has(anchor) and not reached.has(anchor):
				reached[anchor] = true
				open.append(anchor)
	while not open.is_empty():
		var anchor: Vector2i = open.pop_back()
		for step in FightFigure.STEPS:
			var next: Vector2i = anchor + step
			if anchors.has(next) and not reached.has(next):
				reached[next] = true
				open.append(next)
	return reached
