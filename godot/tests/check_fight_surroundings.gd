extends Node
## Prüfung der erweiterten Kampffelder (A130, `FightSurroundings`): umschalten mitten im Kampf, nichts davon ändert Brett, Wege
## oder Sicht, das ganze Kampfbild ist gefüllt; feste Kämpfe sehen immer gleich aus, Zufallskämpfe jedes Mal anders, nach dem
## Laden steht alles wie gespeichert, ältere Spielstände ohne die Umgebung laden weiter; Voreinstellungen und Sperre des Rands.
## Bilder nach screens/surroundings_*.png (echtes Rendering); Bretter wählen mit -- --boards=59,157 (`--snow`, `--rain`, `--original`)
##   Godot_console --path godot res://tests/CheckFightSurroundings.tscn

const NEEDS_RENDERING := true
const BOARDS := "59,157,154,166,102,0"
var errors := 0
var scene_look: Array = []


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(5)
	Engine.time_scale = 4.0
	_check_rules()
	FightWeather.forced_kind = FightWeather.Kind.CLEAR
	FightWeather.forced_snow = 0
	var boards := BOARDS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--boards="):
			boards = arg.trim_prefix("--boards=")
	if "--snow" in OS.get_cmdline_user_args():
		FightWeather.forced_snow = 1
		FightWeather.forced_kind = FightWeather.Kind.SNOW
	if "--rain" in OS.get_cmdline_user_args():
		FightWeather.forced_kind = FightWeather.Kind.HEAVY_RAIN
	Settings.rules.no_new_decorations = "--original" in OS.get_cmdline_user_args()
	for number in boards.split(","):
		await _check_board(int(number))
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _check_rules() -> void:
	for which: RuleOptions.Preset in [RuleOptions.Preset.DSA2, RuleOptions.Preset.RULEBOOK, RuleOptions.Preset.RECOMMENDED]:
		var rules := RuleOptions.new()
		rules.apply_preset(which)
		_expect(rules.no_fight_extension and rules.preset() == which, "Voreinstellung %d lässt den Schalter auf DSA2" % which)
		_expect(rules.is_locked(&"fight_border"), "Rand gesperrt")
		rules.fight_border = RuleOptions.FightBorder.BOTH
		_expect(rules.preset() == which, "Rand ändert die Voreinstellung nicht")
		rules.no_fight_extension = false
		_expect(not rules.is_locked(&"fight_border"), "Rand frei")
		_expect(rules.preset() == (RuleOptions.Preset.CUSTOM if which == RuleOptions.Preset.DSA2 else which), "Voreinstellung mit Umgebung")


## Ohne Umgebung endet das Kampfbild links und rechts an seinem Rand (320 breit): Bäume, Mauern und Dekoration ragen nicht zur
## Seite hinaus, nach oben schon
func _check_edge(number: int, screen: FightScreen) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var scene := screen.battlefield
	var layers := (DecorFade.LAYERS + DecorFade.FLAT_LAYERS).map(func(path: String) -> Node: return scene.get_node_or_null(path)) \
		.filter(func(node: Node) -> bool: return node != null)
	(screen.get_node("Background") as CanvasItem).self_modulate = Color(0, 0, 0, 0)
	var images: Array[Image] = []
	for step in 3:   # mit Dekoration; ohne; mit, aber ohne Grenze (Gegenprobe)
		for layer: CanvasItem in layers:
			layer.visible = step != 1
			if step == 2:
				layer.material.set_shader_parameter(&"view", DecorFade.NO_LIMITS)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		images.append(get_viewport().get_texture().get_image())
	var inside := Rect2i(scene.get_global_transform() * Rect2(Vector2.ZERO, FightGround.SIZE))
	var beyond := [0, 0]
	for x in images[0].get_width():
		for y in images[0].get_height():
			if x < inside.position.x or x >= inside.end.x:
				for i in 2:
					beyond[i] += int(images[i * 2].get_pixel(x, y) != images[1].get_pixel(x, y))
	_expect(beyond[0] == 0, "Brett %d: nichts ragt zur Seite hinaus (ohne Grenze %d Bildpunkte)" % [number, beyond[1]])
	print("Brett %d: %d Bildpunkte seitlich abgeschnitten" % [number, beyond[1]])
	(screen.get_node("Background") as CanvasItem).self_modulate = Color.WHITE
	for layer: CanvasItem in layers:
		layer.material.set_shader_parameter(&"view", DecorFade.view_limits(scene))


## Das Schiff: alles neben dem Brett, Mast und Segel verdecken kein Feld
func _check_ship(scene: FightScene) -> void:
	var board := FightSurroundings.board_of(scene)
	for entry: Array in FightSurroundings.SHIP_DECK:
		var decor: Dictionary = FightDecor.data()[entry[0]]
		for cell: Array in decor.cells:
			_expect(not board.has((entry[1] as Vector2i) + Vector2i(int(cell[0]), int(cell[1]))), "Schiff: %s neben dem Brett" % entry[0])
		if entry[0] != "ship_mast":
			continue
		var part: Dictionary = decor.parts[0]
		var source := (scene.get_node("%Decor") as TileMapLayer).tile_set.get_source(0) as TileSetAtlasSource
		var image := source.texture.get_image()
		var foot := FightFigure.cell_to_board(entry[1])
		for field: Vector2i in board:
			var at := Vector2i(FightFigure.cell_to_board(field) - foot - Vector2(part.top_left[0], part.top_left[1]))
			if Rect2i(Vector2i.ZERO, Vector2i(int(part.size[0]), int(part.size[1])) * 8).has_point(at):
				_expect(image.get_pixelv(at + Vector2i(int(part.atlas[0]), int(part.atlas[1])) * 8).a < 0.5, "Schiff: Mast oder Segel über Feld %s" % field)


## Gebäude am Bildrand: rundum Mauern (oder Brett), kein Haus und keine Dekoration von draußen darin, eingerichtet
func _check_buildings(number: int, scene: FightScene) -> void:
	var record: Dictionary = scene.get_meta(FightSurroundings.RECORD)
	var buildings: Array = record.get("buildings", [])
	_expect(buildings.size() == (FightSurroundings.BUILDINGS.get(number, []) as Array).size(), "Brett %d: Gebäude geschlossen" % number)
	var walls := {}
	for entry: Dictionary in scene.decor_placements:
		walls[Vector2i(int(entry.x), int(entry.y))] = true
	for field in scene.object_fields():
		walls[field] = true
	for piece: Array in record.pieces:
		for cell: Array in FightDecor.data().get(piece[0], {}).get("cells", [[0, 0]]) if piece[0] is String else [[0, 0], [1, 0], [0, -1]]:
			walls[Vector2i(int(piece[1]) + int(cell[0]), int(piece[2]) + int(cell[1]))] = true
	for building: Array in buildings:
		var inside := FightSurroundings._rect(building)
		_expect(Settings.rules.no_new_decorations or scene.decor_placements.any(func(entry: Dictionary) -> bool:
			return str(entry.name).contains("/highU") and inside.has_point(Vector2i(int(entry.x), int(entry.y)))), "Brett %d: Gebäude ohne Tür" % number)
		var area := FightSurroundings._rect(building)
		for x in range(area.position.x, 0):
			for y in range(area.position.y, area.end.y):
				if x == area.position.x or y == area.position.y or y == area.end.y - 1:
					_expect(walls.has(Vector2i(x, y)), "Brett %d: Lücke in der Mauer bei (%d, %d)" % [number, x, y])
		for house: Array in record.houses:
			_expect(not area.intersects(Rect2i(int(house[0]) - int(house[2]), int(house[1]), int(house[2]) + 1, int(house[3]) + 1)), "Brett %d: Haus im Gebäude" % number)
		var allowed: Array = FightSurroundings.BUILDINGS[number].map(func(entry: Array) -> Array: return entry[1].map(func(piece: Array) -> String: return piece[0]))
		for piece: Array in record.pieces:
			if area.grow(-1).has_point(Vector2i(int(piece[1]), int(piece[2]))):
				_expect(allowed.any(func(names: Array) -> bool: return names.has(piece[0])), "Brett %d: %s steht im Gebäude" % [number, piece[0]])


func _check_board(number: int) -> void:
	Settings.rules.no_fight_extension = true
	GameState.new_game()
	GameState.fill_demo_group()
	var screen := await _open({"fight": load(Database.fight_scene_path(number)), "fight_param": 2, "number": number})
	var scene := screen.battlefield
	var before := _state(scene)
	_expect(not scene.has_node(FightSurroundings.NAME), "Brett %d: ohne Schalter keine Umgebung" % number)
	await _save("%d_off" % number)
	await _check_edge(number, screen)
	Settings.rules.no_fight_extension = false
	var tiles := {}
	for border: RuleOptions.FightBorder in [RuleOptions.FightBorder.DIMMED, RuleOptions.FightBorder.LINE, RuleOptions.FightBorder.BOTH]:
		Settings.rules.fight_border = border
		await get_tree().process_frame
		await get_tree().process_frame
		_expect(scene.has_node(FightSurroundings.NAME), "Brett %d: Umgebung" % number)
		_expect(scene.has_node("Board/Border") == (border != RuleOptions.FightBorder.DIMMED), "Brett %d: rote Linie" % number)
		_expect(_state(scene) == before, "Brett %d: Brett, Wege und Sicht unverändert" % number)
		var now := _tiles(scene)
		_expect(tiles.is_empty() or now == tiles, "Brett %d: gleiche Verteilung" % number)
		tiles = now
		await _save("%d_%s" % [number, (RuleOptions.FightBorder.find_key(border) as String).to_lower()])
	if bool((scene.get_meta(FightSurroundings.RECORD) as Dictionary).get("ship", false)):
		_check_ship(scene)
	_check_buildings(number, scene)
	_check_weather(number, scene)
	print("Brett %d: %d Stücke Dekoration außerhalb" % [number, tiles.size()])
	_expect(not Settings.rules.no_new_decorations and not tiles.is_empty() or Settings.rules.no_new_decorations, "Brett %d: Dekoration" % number)
	# ganz gefüllt: nirgends mehr Sternenhimmel (Hintergrund kurz magenta)
	(screen.get_node("Background") as CanvasItem).self_modulate = Color(0, 0, 0, 0)
	RenderingServer.set_default_clear_color(Color.MAGENTA)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var holes := 0
	for x in range(0, image.get_width(), 3):
		for y in range(0, int(image.get_height() * 0.8), 3):
			holes += int(image.get_pixel(x, y).is_equal_approx(Color.MAGENTA))
	_expect(holes == 0, "Brett %d: %d leere Bildpunkte" % [number, holes])
	(screen.get_node("Background") as CanvasItem).self_modulate = Color.WHITE
	Settings.rules.no_fight_extension = true
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(not scene.has_node(FightSurroundings.NAME) and _state(scene) == before, "Brett %d: wieder wie vorher" % number)
	Settings.rules.no_fight_extension = false
	await get_tree().process_frame
	await get_tree().process_frame
	await _check_save(number, screen)
	# derselbe Kampf noch einmal
	screen = await _open({"fight": load(Database.fight_scene_path(number)), "fight_param": 2, "number": number})
	var again := _look(screen.battlefield)
	await _close(screen)
	screen = await _open({"fight": load(Database.fight_scene_path(number)), "fight_param": 2, "number": number})
	if screen.battlefield.shuffle_decor:
		_expect(_look(screen.battlefield) != again, "Zufallskampf %d: jedes Mal anders" % number)
	else:
		_expect(_look(screen.battlefield) == again, "fester Kampf %d: immer gleich" % number)
		_expect(scene_look == again, "fester Kampf %d: wie beim ersten Mal" % number)
	await _close(screen)


## Regen und Schnee fallen im ganzen Bild: In jedem Kästchen des sichtbaren Bereichs liegt ein Feld, auf das etwas fallen kann
func _check_weather(number: int, scene: FightScene) -> void:
	var weather: FightWeather = FightWeather.show_on(scene, FightWeather.Kind.HEAVY_RAIN)
	var area := FightWeather.surroundings
	var hit := {}
	for spot in weather._spots:
		var at := spot + (scene.get_node("%Board") as Node2D).position - area.position
		hit[Vector2i(at / 40.0)] = true
	var empty := 0
	for x in int(area.size.x / 40.0):
		for y in int(area.size.y / 40.0):
			empty += int(not hit.has(Vector2i(x, y)))
	_expect(empty == 0, "Brett %d: Wetter im ganzen Bild (%d Kästchen ohne)" % [number, empty])
	FightWeather.show_on(scene, FightWeather.forced_kind as FightWeather.Kind)


func _open(options: Dictionary) -> FightScreen:
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	screen._finish(FightScreen.Result.VICTORY)
	await get_tree().process_frame
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


## Mitten im Kampf speichern, wenn sich das Brett schon verändert hat, und wieder laden; danach ein Stand von früher
func _check_save(number: int, screen: FightScreen) -> void:
	scene_look = _look(screen.battlefield)
	screen._hero_slots()[0].cell = screen.battlefield.walkable_fields().back()
	for i in mini(3, screen.battlefield.decor_placements.size()):
		screen.battlefield.decor_placements.pop_back()   # abgebrannte Fässer und Ähnliches
	var saved: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	await _close(screen)
	var copy := await _open({"fight": FightSave.scene_for(saved), "restore": saved, "fight_param": 2, "number": number})
	_expect(_look(copy.battlefield) == scene_look, "Kampf %d: Umgebung nach dem Laden wie gespeichert" % number)
	_expect(copy.battlefield.decor_placements.size() == (saved.decor as Array).size(), "Kampf %d: Dekoration des Bretts nach dem Laden" % number)
	await _save("%d_loaded" % number)
	await _close(copy)
	saved.erase("surroundings")
	copy = await _open({"fight": FightSave.scene_for(saved), "restore": saved, "fight_param": 2, "number": number})
	_expect(copy.battlefield.has_node(FightSurroundings.NAME), "Kampf %d: älterer Spielstand lädt" % number)
	await _close(copy)
	saved.erase("decor")
	copy = await _open({"fight": FightSave.scene_for(saved), "restore": saved, "fight_param": 2, "number": number})
	_expect(copy.battlefield.has_node(FightSurroundings.NAME), "Kampf %d: Spielstand ohne Dekoration lädt" % number)
	await _close(copy)


## Alles, was von der Umgebung zu sehen ist
func _look(scene: FightScene) -> Array:
	var houses := scene.get_node("Board/Houses").get_children().map(func(house: Sprite2D) -> Array:
		return [house.position, hash(house.texture.get_image().get_data())])
	var grid := (scene.get_node("Board/SurroundingGrid") as TileMapLayer).get_used_cells()
	return [_tiles(scene), houses, (scene.get_node("%Ground") as FightGround)._outer.duplicate(), grid]


func _state(scene: FightScene) -> Array:
	return [scene.board_fields(), scene.walkable_fields(), scene.object_fields(), scene.sight_blockers(),
		(scene.get_node("%Ground") as FightGround).kinds.duplicate(), scene.decor_placements.duplicate(true)]


func _tiles(scene: FightScene) -> Dictionary:
	var out := {}
	for layer_name: String in ["SurroundingFlat", "SurroundingDecor", "SurroundingObjects"]:
		var base := scene.get_node("Board/" + layer_name) as TileMapLayer
		for layer: TileMapLayer in [base] + base.get_children():   # Kinder: was höher im Gelände steht
			for cell in layer.get_used_cells():
				out[[layer_name, layer.position.y, cell]] = layer.get_cell_atlas_coords(cell)
	return out


func _save(title: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../screens/surroundings_%s.png" % title)


func _expect(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		printerr("FEHLER: " + text)
