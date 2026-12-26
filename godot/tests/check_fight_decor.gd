extends Node
## Prüfung der eigenen Kampfdekoration (A122, `FightDecor`): Jedes Brett bleibt spielbar – Startplätze frei, für Figuren
## auf 1, 2 × 2 und 3 × 3 Feldern nicht weiter zerteilt, getauschte Objekte belegen dieselben Felder mit derselben Sicht,
## `clear` stellt das Original her, Speichern und Laden ergeben dasselbe. Die Szenen auf der Platte und `--seeds=N`
## (Vorgabe 4) weitere Verteilungen je Kampf. Ohne --headless Bilder nach screens/decor_*.png (`--shots=59,157`; `--winter`: mit Schnee).
##   Godot_console --headless --path godot res://tests/CheckFightDecor.tscn [-- --seeds=20 --part=1/4]
## `--part=1/4`: nur jeder vierte Kampf (mehrere Läufe nebeneinander)

const DEFAULT_SHOTS := "102,106,143,155,59,64,157,160,165,166,170,154"

var _failures := 0
var _part := 0
var _parts_total := 1
var _waters := 0
var _furniture := 0
var _dried := 0


func _ready() -> void:
	var seeds := 4
	var shots := DEFAULT_SHOTS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = int(arg.get_slice("=", 1))
		if arg.begins_with("--shots="):
			shots = arg.get_slice("=", 1)
		if arg.begins_with("--part="):
			_part = int(arg.get_slice("=", 1).get_slice("/", 0)) - 1
			_parts_total = int(arg.get_slice("/", 1))
	var started := Time.get_ticks_msec()
	if DisplayServer.get_name() != "headless":
		await _shoot(shots.split(","))
	else:
		_check_data()
		if _part == 0:
			_check_every_kind()
		_check_scenes(seeds)
	print("Dauer %.1f s\nFehler: %d" % [(Time.get_ticks_msec() - started) / 1000.0, _failures])
	get_tree().quit(int(_failures > 0))


func _expect(ok: bool, text: String) -> void:
	if not ok:
		_failures += 1
		print("FEHLER: ", text)


func _check_data() -> void:
	_expect(FightDecor.data().size() > 100, "Dekorationen da: %d" % FightDecor.data().size())
	for number: String in FightDecor._json(FightDecor.BOARDS):
		if number.begins_with("_"):
			continue
		for theme: String in FightDecor.board(int(number)).themes:
			_expect(FightDecor.data().values().any(func(entry: Dictionary) -> bool: return entry.themes.has(theme)),
				"Thema %s von Kampf %s gibt es" % [theme, number])


## Jeder Zusatz findet auf wenigstens einem von vier Brettern einen Platz
func _check_every_kind() -> void:
	var missing := FightDecor.data().keys().filter(func(key: String) -> bool: return FightDecor.data()[key]["class"] == "extra" and FightDecor.data()[key].weight > 0 or FightDecor.data()[key].get("board", false) and key.trim_suffix("_snow").trim_suffix("_q") == key)
	for number: int in [106, 157, 151, 161, 170]:
		var scene: FightScene = (load(Database.fight_scene_path(number)) as PackedScene).instantiate()
		FightDecor.clear(scene)
		for i in 5:
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			var planner := FightDecorPlanner.new(scene, scene.decor_themes, rng)
			planner._build_walls()
			missing = missing.filter(func(key: String) -> bool: return planner._place_for(key).x < 0)
		scene.free()
	_expect(missing.is_empty(), "Diese Dekorationen fanden nie Platz: %s" % ", ".join(missing))


func _check_scenes(seeds: int) -> void:
	var used := {}
	var count := 0
	var planning := 0
	for index in range(_part, FightSceneBuilder.manifest().fights.size(), _parts_total):
		var fight: Dictionary = FightSceneBuilder.manifest().fights[index]
		var scene: FightScene = (load(Database.fight_scene_path(int(fight.nr))) as PackedScene).instantiate()
		if fight.has("special"):
			_expect(scene.decor_placements.is_empty(), "Sonderkampf %d ohne Dekoration" % int(fight.nr))
			scene.free()
			continue
		var shown := scene.decor_placements.duplicate(true)
		_expect(not shown.is_empty(), "Kampf %d hat Dekoration" % int(fight.nr))
		var with_decor := _state(scene)
		if not scene.shuffle_decor:
			# Szene aus einer älteren Einrichtung: beim Kampfbeginn dieselbe Verteilung wie heute gebaut
			_expect(scene.decor_version == FightDecor.VERSION, "Kampf %d: Stand der Verteilung" % int(fight.nr))
			var forced := FightWeather.forced_snow
			FightWeather.forced_snow = 0
			scene.decor_version = 0
			FightDecor.setup(scene, "", "", true, {})
			FightWeather.forced_snow = forced
			_expect(scene.decor_placements == shown, "Kampf %d: ältere Szene neu verteilt" % int(fight.nr))
		FightDecor.clear(scene)
		_expect((scene.get_node("%Decor") as TileMapLayer).get_used_cells().is_empty(), "Kampf %d: clear leert" % int(fight.nr))
		var original := _state(scene)
		var expected := {}
		for object: Array in fight.objects:
			if not FightSceneBuilder.manifest().objects[str(int(object[0]))].flat:
				expected[Vector2i(int(object[1]), int(object[2]))] = int(object[0])
		_expect(original.numbers == expected, "Kampf %d: Original wiederhergestellt" % int(fight.nr))
		_compare(int(fight.nr), scene, original, with_decor, shown, used)
		for i in seeds:
			var planned := Time.get_ticks_usec()
			var placements := FightDecor.plan(scene, scene.decor_themes, int(fight.nr) * 1000 + i)
			planning += Time.get_ticks_usec() - planned
			FightDecor.apply(scene, placements)
			var state := _state(scene)
			_compare(int(fight.nr), scene, original, state, placements, used)
			# Spielstand: als JSON und zurück
			var saved: Variant = JSON.parse_string(JSON.stringify({"decor": scene.decor_placements}))
			FightDecor.setup(scene, "", "", true, saved)
			_expect(_state(scene) == state, "Kampf %d: geladen wie gespeichert" % int(fight.nr))
			FightDecor.clear(scene)
			_expect(_state(scene) == original, "Kampf %d: wieder original" % int(fight.nr))
			# A129: dieselbe Verteilung ohne Wasser, sonst nach denselben Regeln
			var dry_placements := FightDecor.plan(scene, scene.decor_themes, int(fight.nr) * 1000 + i, [], false, true)
			_expect(not FightDecor.has_water(dry_placements) and not dry_placements.is_empty(), "Kampf %d: ohne Wasser" % int(fight.nr))
			FightDecor.apply(scene, dry_placements)
			_compare(int(fight.nr), scene, original, _state(scene), dry_placements, used)
			FightDecor.clear(scene)
			count += 1
		scene.free()
		if FightDecor.has_water(shown):
			_check_dry_setup(int(fight.nr))
	print("%d Verteilungen geprüft, je %.0f ms" % [count, planning / 1000.0 / maxi(count, 1)])
	print("%d Bretter mit Wasser, %d Möbel an Wänden" % [_waters, _furniture])
	print("%d feste Bretter mit Wasser, mit A129 trocken" % _dried)
	_expect(_waters > 0 and (_furniture > 0 or _parts_total > 1), "Wasser und Wandmöbel kommen vor")
	var unused := FightDecor.data().keys().filter(func(key: String) -> bool:
		return not used.has(key) and not key.ends_with("_snow") and FightDecor.data()[key]["class"] != "masonry" and FightDecor.data()[key].get("board", true))
	print("%d von %d Dekorationen kamen vor; nicht: %s" % [used.size(), FightDecor.data().size(), ", ".join(unused)])


## Schalter A129 beim Kampfbeginn: das feste Brett verliert sein Wasser, behält aber Dekoration; ohne Schalter bleibt es
func _check_dry_setup(number: int) -> void:
	_dried += 1
	var saved_rule: bool = Settings.rules.no_fight_water
	for dry: bool in [false, true]:
		Settings.rules.no_fight_water = dry
		var scene: FightScene = (load(Database.fight_scene_path(number)) as PackedScene).instantiate()
		scene.shuffle_decor = false
		var before := scene.decor_placements.duplicate(true)
		var winter := FightWeather.forced_snow
		FightWeather.forced_snow = 0
		FightDecor.setup(scene, "", "", true, {})
		FightWeather.forced_snow = winter
		if dry:
			_expect(not FightDecor.has_water(scene.decor_placements) and not scene.decor_placements.is_empty()
				and not (scene.get_node("%Ground") as FightGround).has_deep_water(), "Kampf %d: Schalter A129 nimmt das Wasser weg" % number)
		else:
			_expect(scene.decor_placements == before, "Kampf %d: ohne Schalter bleibt das Wasser" % number)
		scene.free()
	Settings.rules.no_fight_water = saved_rule


func _state(scene: FightScene) -> Dictionary:
	var layer: TileMapLayer = scene.get_node("%Objects")
	var numbers := {}
	for cell in layer.get_used_cells():
		numbers[FightScene.to_field(cell)] = int(layer.get_cell_tile_data(cell).get_custom_data("fightobj"))
	var walkable := {}
	for field in scene.walkable_fields():
		walkable[field] = true
	return {"numbers": numbers, "walkable": walkable, "objects": scene.object_fields(),
		"decor": (scene.get_node("%Decor") as TileMapLayer).get_used_cells().size(),
		"flat": (scene.get_node("%FlatDecor") as TileMapLayer).get_used_cells().size()}


func _compare(number: int, scene: FightScene, original: Dictionary, state: Dictionary, placements: Array, used: Dictionary) -> void:
	var extra := {}
	for entry: Dictionary in placements:
		used[entry.name] = true
		if FightGround.NAMES.has(entry.name):
			continue
		var decor: Dictionary = FightDecor.data()[entry.name]
		if decor["class"] in ["extra", "giant"]:
			for cell: Array in decor.cells:
				extra[Vector2i(int(entry.x) + int(cell[0]), int(entry.y) + int(cell[1]))] = decor.low
	var expected_objects: Dictionary = original.objects.duplicate()
	expected_objects.merge(extra, true)
	var wrong := expected_objects.keys().filter(func(field: Vector2i) -> bool:
		return state.objects.get(field) != expected_objects[field])
	_expect(wrong.is_empty() and state.objects.size() == expected_objects.size(),
		"Kampf %d: Felder und Sicht wie im Original samt Zusätzen, anders %s (%d statt %d Felder)" % [number, wrong,
			state.objects.size(), expected_objects.size()])
	for field: Vector2i in extra:
		_expect(original.walkable.has(field), "Kampf %d: Zusatz auf freiem Feld %s" % [number, field])
	for group: String in ["%Enemies", "%Heroes"]:
		for node in scene.get_node(group).get_children():
			for field in (node as FightFigure).occupied_fields():
				_expect(state.walkable.has(field) or not original.walkable.has(field), "Kampf %d: Startplatz %s frei" % [number, field])
	_check_ground(number, scene, state.walkable)
	_check_walls(number, placements, state.walkable)
	for span in range(1, 4):
		var before := _parts(original.walkable, span)
		var after := _parts(state.walkable, span)
		_expect(after <= before, "Kampf %d: Größe %d in %d statt %d Teilen" % [number, span, after, before])
		if before > 0:
			_expect(after > 0, "Kampf %d: Platz für Größe %d" % [number, span])


## Wasser und Wege nur auf begehbaren Feldern, kein Startplatz im Tiefen, und trockenen Fußes kommt jeder zu jedem
func _check_ground(number: int, scene: FightScene, walkable: Dictionary) -> void:
	var ground := scene.get_node("%Ground") as FightGround
	if not ground.has_deep_water():
		return
	_waters += 1
	var dry := {}
	for field: Vector2i in walkable:
		if not scene.is_deep_water(field):
			dry[field] = true
	for field: Vector2i in ground.kinds:
		_expect(walkable.has(field), "Kampf %d: Boden auf begehbarem Feld %s" % [number, field])
	var wet_groups := _groups(walkable)
	var dry_groups := _groups(dry)
	var seen := {}
	for group: String in ["%Enemies", "%Heroes"]:
		for node in scene.get_node(group).get_children():
			var cell := (node as FightFigure).cell
			_expect(not scene.is_deep_water(cell), "Kampf %d: Startplatz %s trocken" % [number, cell])
			if dry_groups.has(cell):
				var key: Vector2i = wet_groups[cell]
				_expect(seen.get(key, dry_groups[cell]) == dry_groups[cell], "Kampf %d: %s trocken erreichbar" % [number, cell])
				seen[key] = dry_groups[cell]


## Schränke und Kamine: Wand im Rücken, davor Platz
func _check_walls(number: int, placements: Array, walkable: Dictionary) -> void:
	for entry: Dictionary in placements:
		var decor: Dictionary = FightDecor.data().get(entry.name, {})
		if not decor.has("wall"):
			continue
		_furniture += 1
		var toward := Vector2i(0, -1) if (entry.name as String).ends_with("_q") else Vector2i(1, 0)
		var room := -toward if decor.wall == "front" else toward
		for cell: Array in decor.cells:
			var field := Vector2i(int(entry.x) + int(cell[0]), int(entry.y) + int(cell[1]))
			_expect(walkable.has(field + room) and not walkable.has(field - room),
				"Kampf %d: %s auf %s steht an der Wand" % [number, entry.name, field])


## Feld → ein Feld, das für seinen zusammenhängenden Teil steht
func _groups(walkable: Dictionary) -> Dictionary:
	var root := {}
	for field: Vector2i in walkable:
		root[field] = field
	for field: Vector2i in walkable:
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if root.has(field + step):
				root[_find(root, field)] = _find(root, field + step)
	for field: Vector2i in walkable:
		root[field] = _find(root, field)
	return root


## Eigene Zählung der getrennten Teile (unabhängig vom Planer): Vereinigung benachbarter Plätze
func _parts(walkable: Dictionary, span: int) -> int:
	var root := {}
	for field: Vector2i in walkable:
		var fits := true
		for i in span * span:
			@warning_ignore("integer_division")
			fits = fits and walkable.has(field + Vector2i(i % span, i / span))
		if fits:
			root[field] = field
	var count := root.size()
	for field: Vector2i in root.keys():
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if root.has(field + step):
				var a := _find(root, field)
				var b := _find(root, field + step)
				if a != b:
					root[a] = b
					count -= 1
	return count


func _find(root: Dictionary, field: Vector2i) -> Vector2i:
	while root[field] != field:
		root[field] = root[root[field]]
		field = root[field]
	return field


## Bilder der Szenen, wie der Editor sie zeigt (ohne Hilfsebenen), dreifach
func _shoot(numbers: PackedStringArray) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(320, 200)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(view)
	for text in numbers:
		var scene: FightScene = (load(Database.fight_scene_path(int(text))) as PackedScene).instantiate()
		view.add_child(scene)
		if "--winter" in OS.get_cmdline_user_args():
			var place: Array = FightDecor.board(scene.fight_id).get("place", [])
			FightDecor.clear(scene)
			FightDecor.apply(scene, FightDecor.plan(scene, scene.decor_themes, scene.fight_id, place, true))
			FightDecor._freeze(scene, true)
		for i in 4:
			await get_tree().process_frame
		var image := view.get_texture().get_image()
		image.save_png("res://../screens/decor_%03d.png" % int(text))
		view.remove_child(scene)
		scene.free()
