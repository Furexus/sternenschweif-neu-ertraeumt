extends Node
## Prüfung des Erzdämons (A31, `Archdemon`): Platzsuche auf den Brettern jedes dritten Kampfs (leer, halb voll, voll, nur
## Verbündete; alle Kämpfe und nur diese mit „-- --boards-only“, ohne sie mit „-- --fight-only“), Erscheinen über das Heptagon mit und ohne Opfer, Laufen und Angreifen auf 2 × 2 Feldern, Angriffe auf ihn
## von allen Seiten, Zauberziel, Flucht und Speicherstand. Bilder nach screens/archdemon_*.png.

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"
const FIGHTS := "res://combat/fights/dsa/"
const HEPTAGON := 21

var errors := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	Settings.persist = false
	Settings.rules.archdemon_no_creature = false
	Settings.rules.gardianum = RuleOptions.Gardianum.MODERN
	GameState.rules.dice.set_seed(5)
	rng.seed = 5
	_check_geometry()
	if not "--fight-only" in OS.get_cmdline_user_args():
		await _check_boards()
	if not "--boards-only" in OS.get_cmdline_user_args():
		await _check_fight()
	print("Fehler: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _check_geometry() -> void:
	var demon := FightEnemy.new()
	demon.enemy = Archdemon.create()
	demon.cell = Vector2i(5, 5)
	var fields := demon.occupied_fields()
	_expect(fields.size() == 4 and Vector2i(6, 4) in fields, "vier Felder")
	var middle := Vector2.ZERO
	for field in fields:
		middle += FightFigure.cell_to_board(field) / 4.0
	_expect(demon.position == middle, "Fußpunkt in der Mitte der vier Felder")
	for x in range(0, 12):
		for y in range(0, 12):
			var from := Vector2i(x, y)
			var nearest := demon.nearest_field(from)
			var shortest: int = fields.map(func(f: Vector2i) -> int: return absi(f.x - x) + absi(f.y - y)).min()
			_expect(nearest in fields and absi(nearest.x - x) + absi(nearest.y - y) == shortest, "nächstes Feld zu %s" % from)
	_expect(FightFigure.anchors_beside(Vector2i(5, 5)).size() == 8, "acht Ankerfelder grenzen an ein Feld")
	demon.free()


# --- Platzsuche auf allen Brettern -----------------------------------------------------------------

func _check_boards() -> void:
	var counts := {"frei": 0, "mit Opfern": 0, "kein Platz": 0}
	var files := Array(ResourceLoader.list_directory(FIGHTS)).filter(func(f: String) -> bool: return f.ends_with(".tscn"))
	var every := 1 if "--boards-only" in OS.get_cmdline_user_args() else 3   # das Laden dauert
	for number in range(0, files.size(), every):
		var file: String = files[number]
		var board: FightScene = load(FIGHTS + file).instantiate()
		add_child(board)
		board.hide()
		for node in board.get_node("%Enemies").get_children():
			(node as FightEnemy).appear_round = 0
		var fields := board.walkable_fields()
		if fields.is_empty():   # ein erst im Spiel aufgebautes Brett
			board.free()
			continue
		for share: float in [0.0, 1.0] if board.fight_id % 3 > 0 else [0.0, 0.5, 1.0]:
			var added := _crowd(board, fields, share, &"")
			for i in (2 if share == 0.0 else 1):
				var target: Vector2i = fields[rng.randi_range(0, fields.size() - 1)]
				var place := Archdemon.find_place(board, target)
				_check_place(board, fields, place, file)
				counts["kein Platz" if place == null else ("frei" if place.victims.is_empty() else "mit Opfern")] += 1
			for figure in added:
				figure.free()
		remove_child(board)
		board.free()
		await get_tree().process_frame   # alle Bretter in einem Bild zu laden, überfordert die Grafikausgabe
	print("Platzsuche: ", counts)
	_expect(counts["frei"] > 0 and counts["mit Opfern"] > 0, "alle Fälle der Platzsuche kommen vor")


## Leere Felder zum Anteil `share` mit Gegnern füllen (`status`: z. B. verbündet)
func _crowd(board: FightScene, fields: Array[Vector2i], share: float, status: StringName) -> Array[FightEnemy]:
	var occupied := {}
	for figure in board.figures_on_board():
		for field in figure.occupied_fields():
			occupied[field] = true
	var added: Array[FightEnemy] = []
	for field in fields:
		if occupied.has(field) or rng.randf() >= share:
			continue
		var enemy := FightEnemy.new()
		enemy.enemy = Database.enemy(68)
		enemy.cell = field
		if status != &"":
			enemy.add_status(status)
		board.get_node("%Enemies").add_child(enemy)
		added.append(enemy)
	return added


## Unabhängig von `find_place` nachgerechnet: vier begehbare Felder, kein Held, Opfer nur, wenn sonst nichts frei ist
func _check_place(board: FightScene, fields: Array[Vector2i], place: Archdemon.Place, file: String) -> void:
	var blocked := {}
	var immovable := {}
	for figure in board.figures_on_board():
		for field in figure.occupied_fields():
			blocked[field] = figure
			if figure is FightHeroSlot or figure.fights_for_heroes() or board.special != FightScene.Special.NONE \
					or (figure as FightEnemy).is_arkandor():
				immovable[field] = true
	var walkable := {}
	for field in fields:
		walkable[field] = true
	var any_free := fields.any(func(field: Vector2i) -> bool:
		return FightFigure.square(field).all(func(f: Vector2i) -> bool: return walkable.has(f) and not blocked.has(f)))
	var any_place := fields.any(func(field: Vector2i) -> bool:
		return FightFigure.square(field).all(func(f: Vector2i) -> bool: return walkable.has(f) and not immovable.has(f)))
	if place == null:
		_expect(not any_place, "%s: Platz übersehen" % file)
		return
	for field in FightFigure.square(place.field):
		_expect(walkable.has(field) and not immovable.has(field), "%s: %s ist kein gültiges Feld" % [file, field])
		_expect(not blocked.has(field) or blocked[field] in place.victims, "%s: %s ist besetzt" % [file, field])
	_expect(place.victims.is_empty() == any_free, "%s: Opfer nur ohne freien Platz" % file)


# --- Im Kampf ----------------------------------------------------------------------------------------

func _check_fight() -> void:
	var lab: Node = load("res://tools/SpellLab.tscn").instantiate()
	add_child(lab)
	var screen: FightScreen = lab.screen
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	lab.set_process(false)
	screen.magic.training = false
	screen.notices_wait = false
	for node in lab.get_children():
		if node != screen and "visible" in node:
			node.set("visible", false)   # Bedienleiste des Zauberlabors
	var slot: FightHeroSlot = lab.caster()
	var board := screen.battlefield
	slot.hero.astral_energy = slot.hero.max_astral
	# Platz genug: niemand stirbt
	var target := slot.cell + Vector2i(0, 5)
	var alive := screen._enemies_on_board().size()
	_save_rising(screen)
	var demon := await _summon(screen, slot, target)
	screen.get_node("%Notice").hide()
	_expect(demon != null and screen._enemies_on_board().size() == alive + 1, "erscheint auf freiem Platz, niemand stirbt")
	if demon == null:
		return
	_check_standing(screen, demon, "erschienen")
	await _save("summoned")
	# Er läuft zu den Helden und greift an; nie steht er auf einer anderen Figur
	var state := {}
	for i in 6:
		demon.phases = 1
		demon.bp = demon.round_bp()
		await screen.ai.take_turn(demon)
		_check_standing(screen, demon, "Zug %d" % i)
	_expect(screen._hero_slots().any(func(s: FightHeroSlot) -> bool: return FightAI._adjacent_field(demon, s).x >= 0),
		"steht nach sechs Zügen neben einem Helden")
	_expect(screen._hero_slots().any(func(s: FightHeroSlot) -> bool: return s.hero.life < s.hero.max_life), "hat zugeschlagen")
	await _save("attack")
	for hero_slot in screen._hero_slots():   # damit gespeichert werden kann
		hero_slot.hero.dead = false
		hero_slot.hero.unconscious = false
		hero_slot.hero.life = hero_slot.hero.max_life
		hero_slot.statuses.clear()
		hero_slot.show()
	screen.active_slot = slot
	screen.mode = FightScreen.Mode.MENU
	state = FightSave.capture(screen)
	# Speicherstand: Figur, Werte und Feld bleiben
	var entry: Dictionary = state.enemies.back()
	_expect(entry.get("archdemon", false) and int(entry.cell[0]) >= 0, "Speicherstand kennt den Erzdämon")
	var life := demon.life - 13
	demon.life = life
	var cell := demon.cell
	var copy: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	demon.get_parent().remove_child(demon)
	demon.queue_free()
	FightSave.apply(screen, copy)
	demon = screen.battlefield.get_node("%Enemies").get_children().back()
	_expect(demon.is_wide() and demon.life == life and demon.cell == cell and demon.display_name() == I18n.t(Archdemon.NAME)
		and demon.enemy.figure.resource_path == Archdemon.FIGURE, "nach dem Laden derselbe Erzdämon")
	# Von allen acht Nachbarfeldern angreifbar, auch mit einem Klick auf ein anderes seiner Felder
	demon.cell = _open_place(board)
	screen.active_slot = slot
	screen.mode = FightScreen.Mode.TARGET
	var beside := 0
	for field in _fields_around(demon):
		slot.cell = field
		var hit := FightAI._adjacent_field(slot, demon)
		_expect(hit in demon.occupied_fields() and (hit - field) in FightFigure.STEPS, "angreifbar von %s" % field)
		_expect(FightAI._adjacent_field(demon, slot) == field, "greift %s an" % field)
		for part in demon.occupied_fields():
			_expect(screen._aimed_field(part) == hit, "Klick auf %s zielt auf %s" % [part, hit])
		beside += 1
	_expect(beside == 8, "acht Nachbarfelder")
	# Fernziel: seine eigenen Felder verdecken ihn nicht
	for other in screen._hero_slots():
		if other != slot:
			other.hide()
	lab.target().hide()
	for offset: Vector2i in [Vector2i(-3, 0), Vector2i(4, 0), Vector2i(0, 3), Vector2i(0, -4), Vector2i(4, 2), Vector2i(-3, -3)]:
		var from := demon.cell + offset
		var clear := FightScene.line_clear(from, demon.nearest_field(from), _figure_fields(demon))
		_expect(clear, "Sichtlinie aus %s" % offset)
	for other in screen._hero_slots():
		other.show()
	# Flucht: über den Rand hinaus, ohne unterwegs etwas zu überlappen
	slot.cell = lab.caster_cell
	demon.add_status(&"fleeing")
	for i in 8:
		if demon.fled:
			break
		demon.phases = 1
		demon.bp = demon.round_bp()
		await screen.ai._flee(demon)
		if not demon.fled:
			_check_standing(screen, demon, "Flucht %d" % i)
	_expect(demon.fled or not demon.visible, "flieht vom Brett")
	# Volles Brett: Gegner sterben für ihn, Helden und Verbündete nicht. Die Gegnerliste hat 20 Plätze, darum direkt
	var fields := board.walkable_fields()
	var crowd := _crowd(board, fields, 1.0, &"")
	for enemy in crowd:
		enemy.prepare()
	var heroes := screen._hero_slots().map(func(s: FightHeroSlot) -> int: return s.hero.life)
	await screen.magic._summon_archdemon({"caster": slot, "spell": screen.magic.spells[HEPTAGON], "target": null, "field": target})
	demon = _demon(screen)
	_expect(demon != null, "volles Brett: erscheint trotzdem")
	if demon != null:
		_check_standing(screen, demon, "volles Brett")
		var dead := crowd.filter(func(e: FightEnemy) -> bool: return not e.is_alive())
		_expect(dead.size() >= 1 and dead.size() <= 4, "höchstens vier Opfer (%d)" % dead.size())
		_expect(dead.all(func(e: FightEnemy) -> bool: return e.cell in demon.occupied_fields()), "nur Gegner auf seinen Feldern sterben")
		screen.get_node("%Notice").hide()
		await _save("crowded")
		demon.free()
	_expect(heroes == screen._hero_slots().map(func(s: FightHeroSlot) -> int: return s.hero.life), "kein Held verletzt")
	for enemy in crowd:
		enemy.free()
	crowd = _crowd(board, fields, 1.0, &"ally")
	for enemy in crowd:
		enemy.prepare()
	await screen.magic._summon_archdemon({"caster": slot, "spell": screen.magic.spells[HEPTAGON], "target": null, "field": target})
	_expect(_demon(screen) == null and crowd.all(func(e: FightEnemy) -> bool: return e.is_alive()),
		"nur Verbündete: er erscheint nicht, niemand stirbt")


## Ein Bild, während er aus dem Feuer steigt
func _save_rising(screen: FightScreen) -> void:
	while _demon(screen) == null:
		await get_tree().process_frame
	screen.get_node("%Notice").hide()
	await get_tree().create_timer(0.45).timeout
	await _save("rising")


func _summon(screen: FightScreen, slot: FightHeroSlot, field: Vector2i) -> FightEnemy:
	# erste Probe: Zuschlag W2, drei W20 misslungen, W6 = 6
	GameState.rules.dice.forced.assign([1, 20, 20, 20, 6])
	await screen.magic.cast(slot, screen.magic.spells[HEPTAGON], null, field)
	GameState.rules.dice.forced.clear()
	return _demon(screen)


func _demon(screen: FightScreen) -> FightEnemy:
	for enemy in screen._enemies_on_board():
		if enemy.is_wide():
			return enemy
	return null


func _check_standing(screen: FightScreen, demon: FightEnemy, when: String) -> void:
	var walkable := screen.battlefield.walkable_fields()
	for field in demon.occupied_fields():
		_expect(field in walkable, "%s: %s ist nicht begehbar" % [when, field])
	for figure in screen.battlefield.figures_on_board():
		if figure != demon:
			for field in figure.occupied_fields():
				_expect(not field in demon.occupied_fields(), "%s: überlappt %s" % [when, figure.display_name()])


func _figure_fields(figure: FightFigure) -> Dictionary:
	var out := {}
	for field in figure.occupied_fields():
		out[field] = true
	return out


func _fields_around(demon: FightEnemy) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for field in demon.occupied_fields():
		for step in FightFigure.STEPS:
			if not field + step in demon.occupied_fields() and not field + step in out:
				out.append(field + step)
	return out


func _open_place(board: FightScene) -> Vector2i:
	var walkable := board.walkable_fields()
	for field in walkable:
		if range(-1, 3).all(func(x: int) -> bool: return range(-2, 2).all(func(y: int) -> bool:
			return field + Vector2i(x, y) in walkable)):
			return field
	return walkable[0]


func _expect(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		print("FEHLER: ", text)


func _save(image_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "archdemon_%s.png" % image_name))
