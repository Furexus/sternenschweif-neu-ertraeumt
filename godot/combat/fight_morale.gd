class_name FightMorale
extends RefCounted
## Moral der Gegner (A132, Nutzerwunsch 25.12.2026), das Gegenstück zur Panik der Helden (`FightPanic`): Fällt der Anführer oder
## ist die Hälfte der Gruppe gefallen oder geflohen, legt jeder Menschenähnliche zu Beginn seiner nächsten Phase eine Mutprobe ab
## (W20 höchstens MU, beim Tod des Anführers um `LEADER_MALUS` erschwert). Misslingt sie, flieht er. Jeder Anlass zählt je Gegner
## einmal.
##
## Nie fliehen so Tiere, Untote, magische Wesen, Angekettete und alle, die auch mit wenig LE nicht fliehen
## (`Enemy.flee_at_life` 0); auch nicht in Raufereien, Zweikämpfen, Sonderkämpfen und Gruppen unter `LEAST_GROUP` Gegnern.

const LEAST_GROUP := 3
const LEADER_MALUS := 3
## So viel höher als die übrigen muss die Stufe eines Anführers mindestens sein
const LEADER_LEAD := 1
## Anlässe, als Bits in `FightEnemy.shocks`
const HALF_FALLEN := 1
const LEADER_FALLEN := 2
const TEXT_FLEES := "%s verliert den Mut und flieht!"
const TEXT_LEADER_FALLEN := "Der Anführer der Gegner ist gefallen!"


## Die Gegner, mit denen der Kampf begann (auch gefallene), soweit sie schon auf dem Feld waren
static func _group(screen: FightScreen) -> Array[FightEnemy]:
	var out: Array[FightEnemy] = []
	for node in screen.battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy != null and enemy.enemy != null and enemy.hostile and enemy.appear_round == 0 and not FightDonkey.is_donkey(enemy):
			out.append(enemy)
	return out


## Der Anführer: der einzige mit der höchsten Stufe, kein Tier und kein Untoter; null = keiner
static func leader(screen: FightScreen) -> FightEnemy:
	var group := _group(screen)
	if group.size() < LEAST_GROUP:
		return null
	var best: FightEnemy = null
	var second := 0
	for enemy in group:
		if best == null or enemy.level() > best.level():
			second = best.level() if best != null else 0
			best = enemy
		else:
			second = maxi(second, enemy.level())
	if best.level() < second + LEADER_LEAD or best.enemy.is_animal or best.is_undead():
		return null
	return best


## Zu Beginn der Phase eines Gegners (`FightScreen._next_phase`)
static func check(screen: FightScreen, enemy: FightEnemy) -> void:
	if not _applies(screen, enemy):
		return
	var group := _group(screen)
	if group.size() < LEAST_GROUP:
		return
	var reasons := 0
	var lost := group.filter(func(other: FightEnemy) -> bool: return not other.is_alive() or other.fled).size()
	if lost * 2 >= group.size():
		reasons |= HALF_FALLEN
	var first := leader(screen)
	if first != null and first != enemy and not first.is_alive():
		reasons |= LEADER_FALLEN
	var fresh := reasons & ~enemy.shocks
	if fresh == 0:
		return
	enemy.shocks |= fresh
	var malus := LEADER_MALUS if fresh & LEADER_FALLEN else 0
	if GameState.rules.dice.roll(20) <= enemy.attribute("MU") - malus:
		return
	enemy.add_status(&"fleeing")
	var text := I18n.t(TEXT_FLEES) % enemy.display_name()
	if fresh & LEADER_FALLEN:
		text = I18n.t(TEXT_LEADER_FALLEN) + " " + text
	screen._show_actor(enemy)
	screen._notice(text, 2.0)
	await screen.notice_read(2.0)


static func _applies(screen: FightScreen, enemy: FightEnemy) -> bool:
	return not Settings.rules.no_enemy_morale and enemy.hostile and enemy.is_capable() and not enemy.fights_for_heroes() \
			and enemy.enemy.flee_at_life > 0 and not enemy.enemy.is_animal and not enemy.enemy.immune_to_mundane_weapons \
			and FightAggro.kind_of(enemy) != FightAggro.Kind.MINDLESS and enemy.attributes.has("MU") \
			and not [&"fleeing", &"pacified", &"banned", &"chained", &"provoked"].any(func(status: StringName) -> bool: return enemy.has_status(status)) \
			and screen.brawl == null and screen.fight_kind == FightScene.Kind.NORMAL and screen.battlefield.special == FightScene.Special.NONE
