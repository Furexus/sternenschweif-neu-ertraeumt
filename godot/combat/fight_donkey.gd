class_name FightDonkey
extends RefCounted
## Der Packesel im Kampf (A127, Nutzerwunsch 22.12.2026; `PackDonkey`): eine Figur auf der Seite der Helden, die nicht angreift,
## sondern Abstand zu den Gegnern hält und dabei nah bei den Helden bleibt. Gegner können ihn angreifen und töten. Stirbt er, liegt
## seine Last nach einem Sieg im Beutemenü; nach einer Flucht ist sie verloren. Er zählt weder für Sieg noch für Niederlage.
##
## In Raufereien, Zweikämpfen, Sonderkämpfen und Kämpfen einzelner Helden wartet er draußen, ebenso, wenn neben den Helden kein
## Platz für ihn ist.

const NODE_NAME := "PackDonkey"
## So weit von einem Helden sucht er am Anfang seinen Platz
const START_REACH := 3
## Ab diesem Abstand zum nächsten Gegner fühlt er sich sicher
const SAFE_DISTANCE := 5

const TEXT_DEAD_VICTORY := "Euer Packesel ist tot. Ihr nehmt ihm die Packtaschen ab."
const TEXT_DEAD_EMPTY := "Euer Packesel ist tot."
const TEXT_DEAD_FLED := "Euer Packesel ist tot. Seine Last ist verloren."


static func is_donkey(figure: FightFigure) -> bool:
	return figure is FightEnemy and (figure as FightEnemy).enemy != null and (figure as FightEnemy).enemy.monster_id == PackDonkey.MONSTER_ID


static func find(screen: FightScreen) -> FightEnemy:
	for node in screen.battlefield.get_node("%Enemies").get_children():
		if is_donkey(node as FightFigure):
			return node as FightEnemy
	return null


## Kommt er in diesen Kampf mit?
static func joins(screen: FightScreen) -> bool:
	return PackDonkey.of() != null and screen.brawl == null and screen.only_heroes.is_empty() \
			and screen.battlefield.special == FightScene.Special.NONE and screen.battlefield.kind != FightScene.Kind.DUEL


## Kampfbeginn: möglichst weit weg von den Gegnern, aber nah bei einem Helden
static func setup(screen: FightScreen) -> void:
	if not joins(screen):
		return
	var place := _start_place(screen)
	if place.is_empty():
		return
	var data := Database.enemy(PackDonkey.MONSTER_ID)
	var donkey := screen._spawn(data, NODE_NAME, place[0], true)
	donkey.facing = place[1]
	donkey.cell = place[0]
	donkey.add_status(&"comrade")
	donkey.max_life = PackDonkey.MAX_LIFE
	donkey.life = PackDonkey.of().life


## [Feld, Blick], leer = kein Platz. Er schaut zu den Gegnern hin, wenn das Feld hinter ihm frei ist, sonst irgendwohin
static func _start_place(screen: FightScreen) -> Array:
	var free := {}
	for field in screen.battlefield.walkable_fields():
		if not screen.battlefield.is_deep_water(field):
			free[field] = true
	var heroes: Array[Vector2i] = []
	var foes: Array[Vector2i] = []
	for node in screen.battlefield.get_node("%Enemies").get_children() + screen.battlefield.get_node("%Heroes").get_children():
		var figure := node as FightFigure
		if figure is FightHeroSlot and not figure.visible:
			continue
		for field in figure.occupied_fields():
			free.erase(field)
			(heroes if figure is FightHeroSlot else foes).append(field)
	var best := []
	var best_score := -1000
	for field: Vector2i in free:
		var near := _nearest(field, heroes)
		if near > START_REACH:
			continue
		for facing in FightFigure.STEPS.size():
			var back: Vector2i = field + FightEnemy.BACK_FIELD[facing]
			if not free.has(back):
				continue
			var score := 4 * mini(_nearest(field, foes), 12) - near + (1 if _nearest(back, foes) >= _nearest(field, foes) else 0)
			if score > best_score:
				best_score = score
				best = [field, facing]
	return best


static func _nearest(field: Vector2i, others: Array[Vector2i]) -> int:
	var best := 99
	for other in others:
		best = mini(best, absi(other.x - field.x) + absi(other.y - field.y))
	return best


## Seine Phase: Kommt ein Gegner nah heran, weicht er aus, am liebsten dorthin, wo ein Held steht
static func take_turn(ai: FightAI, donkey: FightEnemy) -> void:
	var foes: Array[Vector2i] = []
	var heroes: Array[Vector2i] = []
	for figure in ai.screen.battlefield.figures_on_board():
		if figure == donkey or not figure.is_alive() or figure.fled:
			continue
		if figure is FightHeroSlot:
			heroes.append(figure.cell)
		elif not figure.fights_for_heroes():
			foes.append_array(figure.occupied_fields())
	if foes.is_empty() or donkey.bp <= 0:
		return
	var finder := ai._pathfinder(donkey)
	var best := donkey.cell
	var best_score := _score(donkey.cell, foes, heroes)
	for field in ai.screen.battlefield.walkable_fields():
		var steps := finder.distance_to(field)
		if steps <= 0 or steps > donkey.bp:
			continue
		var score := _score(field, foes, heroes) - steps * 0.1
		if score > best_score:
			best_score = score
			best = field
	if best != donkey.cell:
		await ai.screen.terrain.walk(donkey, finder.path_to(best))
	donkey.bp = 0


static func _score(field: Vector2i, foes: Array[Vector2i], heroes: Array[Vector2i]) -> float:
	return 2.0 * mini(_nearest(field, foes), SAFE_DISTANCE) - maxi(_nearest(field, heroes) - 1, 0)


## Kampfende: seine LE merken (nach einer Niederlage, die das Spiel überlebt, ist ein toter Esel ohne Meldung fort). Ist er tot, liefert das seine Last (nur nach einem Sieg), sonst leer
static func finish(screen: FightScreen, result: FightScreen.Result) -> Array[ItemStack]:
	var none: Array[ItemStack] = []
	var figure := find(screen)
	var party := GameState.active()
	if figure == null or party.donkey == null:
		return none
	if figure.is_alive():
		party.donkey.life = figure.life
		return none
	var goods := party.donkey.entries
	party.donkey = null
	GameState.groups_changed.emit()
	if result == FightScreen.Result.DEFEAT:
		return none
	if goods.is_empty():
		await Ui.message(I18n.t(TEXT_DEAD_EMPTY))
		return none
	await Ui.message(I18n.t(TEXT_DEAD_VICTORY if result == FightScreen.Result.VICTORY else TEXT_DEAD_FLED))
	return goods if result == FightScreen.Result.VICTORY else none
