class_name FightAggro
extends RefCounted
## Zielwahl der Gegner in der verbesserten KI (A6, Nutzerwunsch 25.12.2026, `docs/analyse/13_KAMPF_KI.md`). Statt des
## Bedrohungswerts des Originals (`FightFigure.threat`: Stufe, bei Zauberkundigen doppelt, dazu LE und AE – damit zielten alle auf
## denselben Magier) zählt vor allem, wer nah ist und wer dem Gegner gerade wehgetan hat. Der Kampf soll sich echt anfühlen, nicht
## den Spieler möglichst schnell besiegen:
## - Zorn: Wer den Gegner verletzt, bekommt Zorn in Höhe des Schadens; zu jeder Runde sinkt er auf die Hälfte.
## - Bindung: Hat ihn jemand angegriffen, der direkt neben ihm steht, schießt und zaubert er nicht an ihm vorbei.
## - Entfernung: Jedes Feld macht ein Ziel weniger lohnend.
## - Haben in dieser Runde schon zwei Schützen oder Zauberer auf jemanden gezielt, suchen sich die übrigen eher ein anderes Ziel.
## - Wesensarten (`Kind`): Tiere nehmen gern Schwache und meiden Feuer, Untote stur das Nächste, einfache Kämpfer gehen nach Zorn,
##   Anführer und Zauberer achten ein wenig mehr auf Zauberkundige.

enum Kind { ANIMAL, MINDLESS, FIGHTER, CUNNING }

## Untote und Geschöpfe ohne eigenen Willen, die `FightEnemy.is_undead` nicht kennt: Mumien, Ghul, Golem
const MINDLESS_IDS: Array[int] = [8, 45, 79, 98]
const VAMPIRE := 200
## Höchster Zorn auf einen Helden, und so viel gibt schon ein Angriff, der danebengeht
const MOST_ANGER := 40
const ANGER_OF_ATTACK := 2
## Wert je Feld Entfernung (Schuss, Zauber): Untote sehen fast nur das Nächste
const PER_FIELD := {Kind.ANIMAL: 4.0, Kind.MINDLESS: 10.0, Kind.FIGHTER: 4.0, Kind.CUNNING: 3.0}
## Was Anführern und Zauberern ein Zauberkundiger mehr wert ist: gut drei Felder Entfernung
const CASTER := 10.0
## Tiere: ein Ziel ohne jede LE wäre so viel mehr wert; eine brennende Fackel schreckt ab
const WEAK := 20.0
const FIRE := 25.0
## Schon so viele Schützen und Zauberer zielten in dieser Runde auf ihn: Den übrigen ist er weniger wert
const CROWD := 2
const CROWDED := 40.0
## Zufall, damit nicht alle gleich denken
const WHIM := 12
## Beim Hinlaufen: So viel Wert wiegt ein Feld mehr Weg auf, höchstens so viele Felder
const VALUE_PER_STEP := 8.0
const MOST_STEPS := 4.0

var _round := -1
var _aimed := {}


## Wählt diese Figur ihre Ziele nach diesen Regeln? Verhexte und verbündete Wesen nicht
static func applies(figure: FightFigure) -> bool:
	return FightAI._improved() and figure is FightEnemy and (figure as FightEnemy).enemy != null and not figure.fights_for_heroes()


static func kind_of(enemy: FightEnemy, screen: FightScreen = null) -> Kind:
	if enemy.enemy.is_animal:
		return Kind.ANIMAL
	if enemy.is_undead() or enemy.enemy.monster_id in MINDLESS_IDS:
		return Kind.MINDLESS
	if enemy.enemy.spell_type < FightAI.monster_classes().size() or enemy.enemy.monster_id == VAMPIRE \
			or screen != null and FightMorale.leader(screen) == enemy:
		return Kind.CUNNING
	return Kind.FIGHTER


# --- Zorn ---

## Vor dem Angriff einer Figur: die LE der Gegner auf dem Brett (nur, wenn jemand für die Helden angreift)
static func watch(screen: FightScreen, attacker: FightFigure) -> Dictionary:
	var lives := {}
	if FightAI._improved() and attacker.fights_for_heroes():
		for enemy in screen._enemies_on_board():
			if not enemy.fights_for_heroes():
				lives[enemy] = enemy.life
	return lives


## Danach: Zorn auf den Angreifer; `target` merkt sich auch einen Fehlschlag
static func remember(attacker: FightFigure, target: FightFigure, lives: Dictionary) -> void:
	for enemy: FightEnemy in lives:
		var hurt: int = maxi(0, lives[enemy] - enemy.life)
		if hurt > 0 or enemy == target:
			enemy.anger[attacker] = mini(MOST_ANGER, int(enemy.anger.get(attacker, 0)) + hurt + ANGER_OF_ATTACK)


static func anger_at(enemy: FightEnemy, target: FightFigure) -> int:
	return enemy.anger.get(target, 0)


## Neue Runde: der Zorn verraucht zur Hälfte
static func cool_down(enemy: FightEnemy) -> void:
	for target: FightFigure in enemy.anger.keys():
		@warning_ignore("integer_division")
		enemy.anger[target] = int(enemy.anger[target]) / 2
		if enemy.anger[target] <= 0:
			enemy.anger.erase(target)


# --- Zielwahl ---

## Steht jemand neben ihm, der ihn angegriffen hat, kommt für Schuss und Zauber nur der in Frage
static func bound(enemy: FightEnemy, candidates: Array[FightFigure]) -> Array[FightFigure]:
	var out: Array[FightFigure] = []
	for other in candidates:
		if anger_at(enemy, other) > 0 and FightAI._adjacent_field(enemy, other).x >= 0:
			out.append(other)
	return candidates if out.is_empty() else out


## Gezielt: zählt für die übrigen Gegner dieser Runde
func aim(screen: FightScreen, target: FightFigure) -> void:
	_start_round(screen)
	_aimed[target] = int(_aimed.get(target, 0)) + 1


func _start_round(screen: FightScreen) -> void:
	if _round != screen.round_number:
		_round = screen.round_number
		_aimed.clear()


## Wert eines Ziels für Schuss und Zauber
func worth(screen: FightScreen, enemy: FightEnemy, target: FightFigure) -> float:
	_start_round(screen)
	var kind := kind_of(enemy, screen)
	var value: float = liking(enemy, target, kind) - PER_FIELD[kind] * FightAI._gap(enemy, target) + _whim(WHIM)
	return value - (CROWDED if int(_aimed.get(target, 0)) >= CROWD else 0.0)


## Wert eines Ziels ohne Entfernung und Zufall
static func liking(enemy: FightEnemy, target: FightFigure, kind: Kind) -> float:
	match kind:
		Kind.MINDLESS:
			return 0.0
		Kind.ANIMAL:
			return anger_at(enemy, target) * 0.5 + WEAK * (1.0 - _health(target)) - (FIRE if carries_fire(target) else 0.0)
		Kind.CUNNING:
			return anger_at(enemy, target) + (CASTER if target is FightHeroSlot and (target as FightHeroSlot).hero.is_spellcaster() else 0.0)
	return anger_at(enemy, target)


static func _health(target: FightFigure) -> float:
	var most := (target as FightHeroSlot).hero.max_life if target is FightHeroSlot else (target as FightEnemy).max_life
	return clampf(float(FightAI._life(target)) / maxi(most, 1), 0.0, 1.0)


static func carries_fire(target: FightFigure) -> bool:
	if not target is FightHeroSlot:
		return false
	return [FightHeroSlot.LEFT_HAND, FightHeroSlot.RIGHT_HAND].any(func(hand: String) -> bool:
		var item := (target as FightHeroSlot).hero.item_at(hand)
		return item != null and item.item_index == ItemsDSA2.BURNING_TORCH)


static func _whim(most: int) -> float:
	return GameState.rules.dice.pick(range(most + 1))


## Nahkampfziel unter den Nachbarn; null = keiner. Untote schlagen nach dem Ersten ab der Blickrichtung (`FightAI`)
func adjacent_target(screen: FightScreen, enemy: FightEnemy, candidates: Array[FightFigure]) -> FightFigure:
	var kind := kind_of(enemy, screen)
	var best: FightFigure = null
	var most := -INF
	for other in candidates:
		if FightAI._adjacent_field(enemy, other).x < 0:
			continue
		var value := liking(enemy, other, kind) + _whim(WHIM)
		if value > most:
			most = value
			best = other
	return best


## Beim Hinlaufen: wie viele Felder mehr Weg ihm dieses Ziel wert ist
static func pull(screen: FightScreen, enemy: FightEnemy, target: FightFigure) -> float:
	return clampf(liking(enemy, target, kind_of(enemy, screen)) / VALUE_PER_STEP, -MOST_STEPS, MOST_STEPS)


# --- Spielstand ---

## [[Held?, Platz bzw. Stelle, Zorn], …]
static func to_save(enemy: FightEnemy, enemies: Array[Node]) -> Array:
	var out := []
	for target: Variant in enemy.anger:
		if is_instance_valid(target):
			out.append([target is FightHeroSlot, (target as FightHeroSlot).slot if target is FightHeroSlot else enemies.find(target),
				enemy.anger[target]])
	return out


static func restore(enemy: FightEnemy, entries: Array, slots: Dictionary, enemies: Array[Node]) -> void:
	enemy.anger.clear()
	for entry: Array in entries:
		var index := int(entry[1])
		var target: FightFigure = null
		if entry[0]:
			target = slots.get(index)
		elif index >= 0 and index < enemies.size():
			target = enemies[index] as FightFigure
		if target != null:
			enemy.anger[target] = int(entry[2])
