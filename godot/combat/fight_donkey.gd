class_name FightDonkey
extends RefCounted
## Der Packesel im Kampf (A127, Nutzerwunsch 22.12.2026; `PackDonkey`): eine Figur auf der Seite der Helden, die nicht angreift,
## sondern Abstand zu den Gegnern hält und dabei nah bei den Helden bleibt. Gegner können ihn angreifen und töten. Stirbt er, liegt
## seine Last nach dem Kampf im Beutemenü. Er zählt weder für Sieg noch für Niederlage.
##
## Seit dem 25.12.2026 (Nutzerwunsch): Seine BP hängen von der Last ab. Droht keine Gefahr, steht er herum oder trottet ein paar
## Schritte. Wird er verletzt, geht er meist durch (`BOLTS`) und läuft vom Brett – nach dem Kampf suchen ihn die Helden (`FightDonkeyFlight`); „Sanftmut“ und
## „Herr der Tiere“ halten ihn für den Rest des Kampfs ruhig (`SOOTHED`). Gegner beachten ihn kaum: Sie nehmen ihn nur mit
## `TEMPT_*` % je Phase aufs Korn (`HUNTS`), am ehesten, wenn sie neben ihm stehen, und lassen von ihm ab, sobald ein Held sie
## verletzt.
##
## In Raufereien, Zweikämpfen, Sonderkämpfen und Kämpfen einzelner Helden wartet er draußen, ebenso, wenn neben den Helden kein
## Platz für ihn ist.

const NODE_NAME := "PackDonkey"
## So weit von einem Helden sucht er am Anfang seinen Platz
const START_REACH := 3
## Ab diesem Abstand zum nächsten Gegner fühlt er sich sicher
const SAFE_DISTANCE := 5

## So weit entfernt er sich beim Umhertrotten von den Helden, und so oft (%) rührt er sich überhaupt
const STROLL_REACH := 4
const STROLL_STEPS := 2
const STROLLS := 50
## BP ohne Last; bei voller Last sind es `LOAD_COST` weniger
const MOVEMENT := 8
const LOAD_COST := 5
## So oft (%) geht er durch, wenn er verletzt wird
const BOLTS := 60
## So oft (%) je Phase nimmt ihn ein Gegner aufs Korn: irgendwo, bis `TEMPT_REACH` Felder entfernt, direkt neben ihm
const TEMPT_FAR := 2
const TEMPT_NEAR := 15
const TEMPT_BESIDE := 40
const TEMPT_REACH := 3
const SOOTHE_COST := 4
## Zustände: Gegner, der es auf ihn abgesehen hat; der Esel ist verletzt und geht gleich durch; besänftigt
const HUNTS := &"hunts_donkey"
const STARTLED := &"startled"
const SOOTHED := &"soothed"

const TEXT_BOLTS := "Euer Packesel geht durch!"
const TEXT_HUNTED := "%s hat es auf Euren Packesel abgesehen!"
const TEXT_SOOTHED := "Euer Packesel beruhigt sich."
const TEXT_DEAD_VICTORY := "Euer Packesel ist tot. Ihr nehmt ihm die Packtaschen ab."
const TEXT_DEAD_EMPTY := "Euer Packesel ist tot."


static func is_donkey(figure: FightFigure) -> bool:
	return figure is FightEnemy and (figure as FightEnemy).enemy != null and (figure as FightEnemy).enemy.monster_id == PackDonkey.MONSTER_ID


static func find(screen: FightScreen) -> FightEnemy:
	for node in screen.battlefield.get_node("%Enemies").get_children():
		if is_donkey(node as FightFigure):
			return node as FightEnemy
	return null


## BP je Runde: je schwerer beladen, desto langsamer
static func movement() -> int:
	var donkey := PackDonkey.of()
	return MOVEMENT if donkey == null else MOVEMENT - roundi(float(LOAD_COST * donkey.load_ounces()) / PackDonkey.MAX_LOAD)


## Lässt er sich angreifen?
static func is_prey(donkey: FightEnemy) -> bool:
	return donkey != null and donkey.visible and donkey.is_alive() and not donkey.fled


## Zu Beginn seiner Phase: Bekommt der Gegner Lust auf den Esel? Wer ihn nicht (mehr) erreichen kann, vergisst ihn
static func tempt(ai: FightAI, enemy: FightEnemy) -> void:
	var donkey := find(ai.screen)
	if enemy.has_status(HUNTS):
		if not is_prey(donkey) or not _in_reach(ai, enemy, donkey):
			enemy.remove_status(HUNTS)
		return
	if not is_prey(donkey) or enemy.fights_for_heroes() or enemy.has_status(&"chained") or enemy.has_status(&"pacified"):
		return
	var gap := FightAI._gap(enemy, donkey)
	var chance := TEMPT_BESIDE if gap <= 1 else TEMPT_NEAR if gap <= TEMPT_REACH else TEMPT_FAR
	if GameState.rules.dice.roll(100) <= chance and _in_reach(ai, enemy, donkey):
		enemy.add_status(HUNTS)
		ai.screen.log_line(I18n.t(TEXT_HUNTED) % enemy.display_name())


## Kommt der Gegner nicht zu den Helden, wohl aber zum Esel?
static func blocks(ai: FightAI, figure: FightFigure) -> bool:
	var donkey := find(ai.screen)
	return figure is FightEnemy and not figure.fights_for_heroes() and not figure.has_status(HUNTS) and is_prey(donkey) \
			and _in_reach(ai, figure as FightEnemy, donkey)


static func _in_reach(ai: FightAI, enemy: FightEnemy, donkey: FightEnemy) -> bool:
	if FightAI._adjacent_field(enemy, donkey).x >= 0:
		return true
	var prey: Array[FightFigure] = [donkey]
	var fields := ai._anchors_beside(prey, enemy.span()) if enemy.is_wide() else ai._adjacent_fields(prey)
	return ai._pathfinder(enemy, FightTerrain.crosses_water(enemy)).nearest(fields).x >= 0


## Vor dem Angriff einer Figur: die LE der Gegner, die es auf den Esel abgesehen haben (nur, wenn ein Held angreift)
static func watch(screen: FightScreen, attacker: FightFigure) -> Dictionary:
	var lives := {}
	if attacker is FightHeroSlot and attacker.fights_for_heroes():
		for enemy in screen._enemies_on_board():
			if enemy.has_status(HUNTS):
				lives[enemy] = enemy.life
	return lives


## Danach: Wen der Held verletzt hat, der lässt vom Esel ab
static func distract(lives: Dictionary) -> void:
	for enemy: FightEnemy in lives:
		if enemy.life < lives[enemy]:
			enemy.remove_status(HUNTS)


## Er ist verletzt worden (`FightEnemy.take_damage`)
static func hurt(donkey: FightEnemy) -> void:
	if not donkey.has_status(SOOTHED) and not donkey.has_status(&"fleeing") and GameState.rules.dice.roll(100) <= BOLTS:
		donkey.add_status(STARTLED)


## „Sanftmut“ und „Herr der Tiere“: Er bleibt für den Rest des Kampfs ruhig
static func soothe(screen: FightScreen, donkey: FightEnemy) -> void:
	for status: StringName in [&"fleeing", STARTLED]:
		donkey.remove_status(status)
	donkey.add_status(SOOTHED)
	screen._notice(I18n.t(TEXT_SOOTHED))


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


## Seine Phase: Ist er durchgegangen, läuft er vom Brett. Kommt ein Gegner nah heran, weicht er aus, am liebsten dorthin, wo ein
## Held steht. Sonst steht er herum oder trottet ein paar Schritte
static func take_turn(ai: FightAI, donkey: FightEnemy) -> void:
	if donkey.has_status(STARTLED):
		donkey.remove_status(STARTLED)
		donkey.add_status(&"fleeing")
		ai.screen._notice(I18n.t(TEXT_BOLTS), 1.5)
		await ai.screen.notice_read(1.5)
	if donkey.has_status(&"fleeing"):
		await ai._flee(donkey)
		return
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
	if _nearest(donkey.cell, foes) > SAFE_DISTANCE:
		await _stroll(ai, donkey, finder, foes, heroes)
		donkey.bp = 0
		return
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


static func _stroll(ai: FightAI, donkey: FightEnemy, finder: FightPathfinder, foes: Array[Vector2i], heroes: Array[Vector2i]) -> void:
	if GameState.rules.dice.roll(100) > STROLLS:
		return
	var fields := ai.screen.battlefield.walkable_fields().filter(func(field: Vector2i) -> bool:
		var steps := finder.distance_to(field)
		return steps > 0 and steps <= mini(donkey.bp, STROLL_STEPS) and _nearest(field, foes) > SAFE_DISTANCE and _nearest(field, heroes) <= STROLL_REACH)
	if not fields.is_empty():
		await ai.screen.terrain.walk(donkey, finder.path_to(GameState.rules.dice.pick(fields)))


static func _score(field: Vector2i, foes: Array[Vector2i], heroes: Array[Vector2i]) -> float:
	return 2.0 * mini(_nearest(field, foes), SAFE_DISTANCE) - maxi(_nearest(field, heroes) - 1, 0)


## Kampfende: seine LE merken (nach einer Niederlage, die das Spiel überlebt, ist ein toter Esel ohne Meldung fort). Ist er tot, liefert das seine Last, sonst leer
static func finish(screen: FightScreen, result: FightScreen.Result) -> Array[ItemStack]:
	var none: Array[ItemStack] = []
	var figure := find(screen)
	var party := GameState.active()
	if figure == null or party.donkey == null:
		return none
	if figure.is_alive():
		party.donkey.life = figure.life
		if figure.fled and result != FightScreen.Result.DEFEAT:
			await FightDonkeyFlight.run(screen, party)
		return none
	var goods := party.donkey.entries
	party.donkey = null
	GameState.groups_changed.emit()
	if result == FightScreen.Result.DEFEAT:
		return none
	if goods.is_empty():
		await Ui.message(I18n.t(TEXT_DEAD_EMPTY))
		return none
	await Ui.message(I18n.t(TEXT_DEAD_VICTORY))
	return goods
