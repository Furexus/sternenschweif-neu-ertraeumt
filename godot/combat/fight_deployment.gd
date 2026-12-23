class_name FightDeployment
extends RefCounted
## A97 (S-06, Nutzerentscheidung 22.12.2026): Kriegskunst vor dem Kampf. Sieht die Gruppe den Kampf kommen
## (`FightScreen.tactics`: Patrouillen, vorbereitete Hinterhalte, Lagergefecht mit Wache), würfelt der beste wache Held
## Kriegskunst. Gelungen: Die Gegner haben in der ersten Runde AT −1, und der Spieler darf seine Helden neu
## aufstellen: einen Helden anklicken, dann ein freies Feld oder einen anderen Helden (Plätze tauschen). Erlaubt sind die
## Felder, die von einem der ursprünglichen Heldenplätze aus höchstens `reach()` Schritte entfernt sind (3, je 6 Punkte
## Talentwert einer mehr, höchstens 6), aber keine direkt neben einem Gegner. Ab 7 übrigen Punkten handeln die Helden
## außerdem zuerst. Misslungen: alles wie sonst. In Prüfläufen, im Computerkampf und mit Antwortliste entfällt das
## Aufstellen (`FightScreen.deployment_waits`).

const SKILL := "Kriegskunst"
const GREAT_POINTS := 7
const ENEMY_ATTACK := -1
const BASE_REACH := 3
const POINTS_PER_FIELD := 6
const MAX_REACH := 6
## Ränder des Menüfelds links und rechts zusammen
const MENU_MARGINS := 36.0
const TEXT_SUCCESS := "%s überblickt die Lage: In der ersten Runde haben die Gegner AT −1. Klickt einen Helden an und dann seinen neuen Platz (bis zu %d Felder weit) oder einen anderen Helden zum Tauschen."
const TEXT_GREAT := "%s durchschaut den Gegner: Ihr handelt zuerst, und in der ersten Runde haben die Gegner AT −1. Klickt einen Helden an und dann seinen neuen Platz (bis zu %d Felder weit) oder einen anderen Helden zum Tauschen."
const TEXT_START := "Kampf beginnen"
const TEXT_LOG_SUCCESS := "Kriegskunst: %s findet einen Vorteil, Gegner in Runde 1 AT −1."
const TEXT_LOG_FAILED := "Kriegskunst: %s findet keinen Vorteil."

signal done

## Der Held, der die Lage einschätzt, und das Ergebnis der Probe (≤ 0 misslungen)
var strategist: Hero = null
var points := 0

var _screen: FightScreen
var _picked: FightHeroSlot = null
## Felder, auf die ein Held gestellt werden darf (Feld → true)
var _zone := {}
var _start: PopupOption = null
var _hint: Label = null


func _init(screen: FightScreen) -> void:
	_screen = screen


## Gilt Kriegskunst für diesen Kampf? Nicht mit dem Original-Schalter, im Zweikampf, in Sonderkämpfen und für Einzelkämpfer
func allowed() -> bool:
	return _screen.tactics and not Settings.rules.no_extra_probes and _screen.only_heroes.is_empty() \
		and _screen.dragon == null and _screen.battlefield.special == FightScene.Special.NONE \
		and _screen.fight_kind != FightScene.Kind.DUEL and not _slots().is_empty()


## Probe und Folgen; kehrt zurück, wenn der Kampf beginnen soll
func run() -> void:
	if not allowed():
		return
	for slot in _slots():
		if strategist == null or slot.hero.skill(SKILL) > strategist.skill(SKILL):
			strategist = slot.hero
	points = GameState.rules.checks.skill(strategist, SKILL, 0)
	if not GameState.rules.checks.succeeded(points):
		_screen.log_line(I18n.t(TEXT_LOG_FAILED) % strategist.character_name)
		return
	_screen.log_line(I18n.t(TEXT_LOG_SUCCESS) % strategist.character_name)
	for node in _screen.battlefield.get_node("%Enemies").get_children():
		(node as FightEnemy).add_modifier(&"at", ENEMY_ATTACK, 1, &"tactics")
	var great := points >= GREAT_POINTS
	if great:
		_screen.battlefield.initiative = FightScene.Initiative.HEROES
	if not _screen.deployment_waits or _screen.auto_play or Ui._scripted():
		return
	_zone = zone(reach())
	await _choose_places(I18n.t(TEXT_GREAT if great else TEXT_SUCCESS) % [strategist.character_name, reach()])


## So viele Schritte weit darf ein Held von den Startplätzen weg
func reach() -> int:
	@warning_ignore("integer_division")
	return clampi(BASE_REACH + strategist.skill(SKILL) / POINTS_PER_FIELD, BASE_REACH, MAX_REACH)


## Erlaubte Felder: höchstens `steps` Schritte von einem Heldenplatz, frei von Gegnern und nicht direkt neben ihnen
func zone(steps: int) -> Dictionary:
	var heroes := _slots()
	var occupied: Array[Vector2i] = []
	for figure in _screen.battlefield.figures_on_board():
		if not figure is FightHeroSlot:
			occupied.append_array(figure.occupied_fields())
	# Plätze der Schlafenden, die erst später aufstehen
	for slot in _screen._hero_slots():
		if not slot in heroes and slot.hero != null:
			occupied.append(slot.cell)
	var near := {}
	for node in _screen.battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy.visible:
			for field in enemy.occupied_fields():
				for step in FightFigure.STEPS:
					near[field + step] = true
	var fields := {}
	var walkable := _screen.battlefield.walkable_fields()
	for slot in heroes:
		var pathfinder := FightPathfinder.new(walkable, occupied, slot.cell)
		for field in walkable:
			var distance := pathfinder.distance_to(field)
			if distance >= 0 and distance <= steps and not near.has(field) and not _screen.battlefield.is_deep_water(field):
				fields[field] = true
	return fields


## Der Spieler stellt seine Helden auf; „Kampf beginnen“ im Menü oder Rechtsklick ohne gewählten Helden beendet es
func _choose_places(text: String) -> void:
	var lines: Control = _screen.get_node("%ActionMenu/Margin/Lines")
	var hidden: Array[Control] = []
	for line: Control in lines.get_children():
		if line.visible:
			hidden.append(line)
			line.hide()
	# Der Text steht im Menüfeld, damit er die Helden auf dem Brett nicht verdeckt
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.text = text + "\n "
	_hint.name = "TacticsHint"
	_hint.custom_minimum_size.x = _screen._menu_size.x - MENU_MARGINS
	lines.add_child(_hint)
	_start = lines.get_node("EndTurn").duplicate(Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as PopupOption
	_start.name = "StartFight"
	_start.own_text = TEXT_START
	_start.visible = true
	lines.add_child(_start)
	_start.pressed.connect(done.emit)
	_screen.mode = FightScreen.Mode.DEPLOY
	for slot in _slots():
		if slot.hero == strategist:
			_screen._show_actor(slot)
	_screen.get_node("%ActionMenu").show()
	await _screen.get_tree().process_frame
	_screen._fit_menu()
	_mark()
	await done
	_picked = null
	_screen.mode = FightScreen.Mode.BUSY
	_screen.battlefield.get_node("%Path").clear()
	for line: Control in [_hint, _start]:
		line.hide()
		line.queue_free()
	for line in hidden:
		line.show()
	_screen.get_node("%ActionMenu").hide()


## Klick auf ein Feld des Bretts während der Aufstellung
func click(field: Vector2i) -> void:
	var slot: FightHeroSlot = null
	for candidate in _slots():
		if candidate.cell == field:
			slot = candidate
	if slot == null:
		if _picked != null and _zone.has(field):
			_picked.cell = field
		_picked = null
	elif _picked == null:
		_picked = slot
		_screen._show_actor(slot)
	else:
		swap(_picked, slot)
		_picked = null
	_mark()


func cancel() -> void:
	if _picked == null:
		done.emit()
		return
	_picked = null
	_mark()


func swap(first: FightHeroSlot, second: FightHeroSlot) -> void:
	var cell := first.cell
	first.cell = second.cell
	second.cell = cell


## Helden auf dem Brett, die wach sind (Schlafende des Lagergefechts kommen erst in Runde 2)
func _slots() -> Array[FightHeroSlot]:
	return _screen._hero_slots().filter(func(slot: FightHeroSlot) -> bool:
		return slot.visible and slot.appear_round == 0 and slot.hero.can_act())


## Felder der Helden blau, das des gewählten rot; ist einer gewählt, dazu alle erlaubten Felder blau
func _mark() -> void:
	var layer: TileMapLayer = _screen.battlefield.get_node("%Path")
	layer.clear()
	if _picked != null:
		for field: Vector2i in _zone:
			layer.set_cell(FightScene.to_cell(field), 0, _screen.battlefield.marker_tile("path"))
	for slot in _slots():
		layer.set_cell(FightScene.to_cell(slot.cell), 0, _screen.battlefield.marker_tile("attack_from" if slot == _picked else "path"))
