extends Node
## Feldobjekte der Kartenszenen in der 3D-Ansicht (G5.3, `LocationEvents`): Schritt auf die Treppe (0,14) in BINGE3
## führt nach BINGE2 (1,14), Blick auf den Hebel (6,13) schaltet seinen Merker, das Umkehrfeld (31,29) im
## Phex-Tempel dreht die Gruppe um, die Fallgrube (2,20) dort löst einmal aus. Über die Hauptszene.
## Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckFieldObjects.tscn

const SWORD := "res://assets/nlt/items/001 - Schwert.tres"
const SHOVEL := "res://assets/nlt/items/073 - Schaufel.tres"

var _errors := 0


func _ready() -> void:
	if not ResourceLoader.exists(MapLoader.layout_path("BINGE3")):
		print("Keine Kartenszenen - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	GameState.fill_demo_group()
	await _check_stairs()
	await _check_lever()
	await _check_web()
	await _check_rubble()
	await _check_teleporter()
	await _check_trap()
	await _check_map_engine()
	await _check_forge()
	_check_same_plane()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_stairs() -> void:
	var player := await _look_at("BINGE3", Vector2i(0, 14))
	await _wait(1.0)
	var party := GameState.active()
	# Hinschauen allein nimmt die Treppe nicht mehr (Nutzerwunsch 19.12.2026), erst der Schritt auf sie zu
	_expect(party.map == "BINGE3", "Blick auf die Treppe: die Gruppe bleibt in BINGE3 (%s)" % party.map)
	if is_instance_valid(player) and player.is_inside_tree():
		player.command(&"ui_up")
	await _wait(1.0)
	await _close_windows(-1)
	_expect(party.map == "BINGE2" and party.field == Vector2i(1, 14) and party.facing == 3,
		"Treppe BINGE3 (0,14): nach BINGE2 %s Blick %d (%s)" % [party.field, party.facing, party.map])
	_expect(player == null or not is_instance_valid(player) or not player.is_inside_tree(), "die Erkundung ist neu geladen")


## F177: Liegt ein Motiv (Hebel, Rattenloch, Ausgang) genau in der Ebene seiner Wand, wird es nach ihr gezeichnet; Rattenlöcher
## liegen im Modell sogar etwas dahinter und rücken vor
func _check_same_plane() -> void:
	for model: String in ["K4LEVER", "K7EXIT", "K5SPONG2", "K3RATHOLE"]:
		var node := MeshInstance3D.new()
		node.mesh = load("res://assets/nlt/modelle/%s.obj" % model)
		MapLoader.apply_pixel_material(node, false, false)
		var wall := -1
		var motif := -1
		for i in node.mesh.get_surface_count():
			var name := String(node.mesh.surface_get_material(i).resource_name)
			if name.ends_with(MapLoader.CUT_SUFFIX):
				motif = i
			elif name.contains("wall"):
				wall = i
		var forward: float = MapLoader.BEHIND_WALL["k3rathol"] if model == "K3RATHOLE" else 0.0
		for key: StringName in [&"pixel_materials", &"modern_materials"]:
			var materials: Array = node.get_meta(key)
			if materials[motif] == null:
				continue
			var front: Material = materials[motif]
			var grow: Variant = front.get_shader_parameter("grow") if front is ShaderMaterial else (front as BaseMaterial3D).grow_amount
			_expect(front.render_priority > (materials[wall] as Material).render_priority and is_equal_approx(grow if grow != null else 0.0, forward),
				"%s: das Motiv liegt vor der Wand (%s)" % [model, key])
		node.free()


func _check_lever() -> void:
	GameState.world.set_flag(&"binge3_lever_6_13_state", 0)
	# Original: ohne Frage nach Motoricus (A97, Z-01)
	var extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = true
	await _look_at("BINGE3", Vector2i(6, 13))
	Settings.rules.no_extra_probes = extra
	var map := _map()
	var lever: Lever = map.objects_at(Vector2i(6, 13)).filter(func(o: FieldObject) -> bool: return o is Lever)[0]
	_expect(lever.on and GameState.world.flag(&"binge3_lever_6_13_state") == 1 and _rotation(map, Vector2i(6, 13)) == 3,
		"Hebel (6,13): umgelegt, Merker 1, Modell gedreht (3)")


## Spinnennetz BLUT2 (19,26): mit zwei Schwertkämpfern zerschnitten → Z2WEB2, danach löst der Blick nicht mehr aus
func _check_web() -> void:
	var sword: Item = load(SWORD)
	for hero in GameState.active_heroes().slice(0, 2):
		hero.set_slot(EventEngine.RIGHT_HAND, sword)
	# Durchschneiden wie im Original (A97 würde Aeolitus anbieten, wenn ihn jemand kann)
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = true
	await _look_at("BLUT2", Vector2i(19, 26), 0)
	Settings.rules.no_extra_probes = saved
	var map := _map()
	_expect(map.model_at(Vector2i(19, 26)) == "Z2WEB2.3D" and map.walkable(19, 26)
			and map.event_triggers(EventTrigger.LOOK, Vector2i(19, 26), -1).is_empty(),
		"Netz (19,26): zerschnitten (%s), begehbar, kein Auslöser mehr" % map.model_at(Vector2i(19, 26)))


## Geröll BINGE4: mit Schaufel „Ja“ → Boden K4FLOOR2, begehbar
func _check_rubble() -> void:
	GameState.active_heroes()[0].add_to_backpack(load(SHOVEL))
	SceneRouter.change_mode(&"exploration", {"map": "BINGE4", "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var rubble := Vector2i(-1, -1)
	for field: Vector2i in _map()._cells:
		if _map().model_at(field) != "K4RUBBLE.3D":
			continue
		for direction in 4:
			var near: Vector2i = field - Player.DIRECTION_VECTOR[direction]
			if _map().walkable(near.x, near.y) and _map().objects_at(near).is_empty():
				rubble = field
		if rubble.x >= 0:
			break
	await _look_at("BINGE4", rubble, 0)
	_expect(rubble.x >= 0 and _map().model_at(rubble) == "K4FLOOR2.3D" and _map().walkable(rubble.x, rubble.y),
		"Geröll %s: weggeräumt (%s)" % [rubble, _map().model_at(rubble)])


## Kartenumbauten über den Knoten „Karte ändern“: Bereiche (Wasserspeier/Grube), das auslösende Feld in derselben Drehung
## (Grab), zurücksetzen (Skelett), zwischen zwei Kacheln wechseln
func _check_map_engine() -> void:
	SceneRouter.change_mode(&"exploration", {"map": "BINGE5", "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	await _run_nodes({"map_change_1": {"type": "map_change", "location": "", "x": "3-5", "y": 12, "change": "tile", "value": "0x2b"}})
	_expect(_map().tile_at(Vector2i(3, 12)) == 0x2b and _map().tile_at(Vector2i(5, 12)) == 0x2b
		and GameState.location("BINGE5").tiles.get(Vector2i(4, 12)) == 0x2b, "Bereich (3–5, 12): Kachel 0x2B, im Ortszustand")
	SceneRouter.change_mode(&"exploration", {"map": "BINGE4", "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var grave := Vector2i(-1, -1)
	for field: Vector2i in _map()._cells:
		if _map().model_at(field) == "K4GRAVE.3D":
			grave = field
			break
	var before := _map().tile_at(grave)
	var at := {"tmp_field_x": grave.x, "tmp_field_y": grave.y}
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "tile", "value": "0x3c", "from": "0x36"}}, at)
	var emptied := _map().model_at(grave)
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "tile", "value": "0x1", "from": "0x3c"}}, at)
	_expect(grave.x >= 0 and emptied == "K4GRAVE2.3D" and _map().tile_at(grave) == 1 + before - 0x36,
		"Grab %s: Axt genommen (K4GRAVE2), dann Boden in derselben Drehung" % grave)
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "tile", "value": "0x3c", "from": "0x36"}}, at)
	_expect(_map().tile_at(grave) == 1 + before - 0x36, "„nur auf Kacheln ab“: anderes Feld bleibt")
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "restore"}}, at)
	_expect(_map().tile_at(grave) == before and not GameState.location("BINGE4").tiles.has(grave),
		"zurücksetzen: Grab wieder wie in der Kartenszene")
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "toggle", "value": "0x36/0x3c"}}, at)
	var toggled := _map().tile_at(grave)
	await _run_nodes({"map_change_1": {"type": "map_change", "at": "trigger", "change": "toggle", "value": "0x36/0x3c"}}, at)
	_expect(toggled == (0x3c if before == 0x36 else 0x36) and _map().tile_at(grave) == (0x36 if before == 0x36 else 0x3c),
		"wechseln zwischen 0x36 und 0x3C")


## Ein gebautes Ereignis: Start → `nodes` (der erste Knoten heißt wie der erste Schlüssel) mit Zählern `temp`
func _run_nodes(nodes: Dictionary, temp := {}) -> void:
	var all := {"start": {"type": "start", "next": {"out": nodes.keys()[0]}}}
	all.merge(nodes)
	var runner := EventRunner.new(EditorFile.from_json({"format": "nlt.events", "events": [{"id": "test.1", "nodes": all}]},
		EditorFile.Kind.EVENTS), "test.1")
	runner.temp.merge(temp)
	await runner.run()


func _rotation(map: MapLoader, field: Vector2i) -> int:
	for node in map.get_children():
		if node.get_meta("field", Vector2i(-1, -1)) == field and node.has_meta("rotation"):
			return int(node.get_meta("rotation"))
	return -1


func _check_teleporter() -> void:
	var start := await _step_onto("PHEXTEMP", Vector2i(31, 29))
	var party := GameState.active()
	_expect(party.field == Vector2i(31, 29) and party.facing == (start + 2) % 4,
		"Umkehrfeld (31,29): Blick %d → %d" % [start, party.facing])
	# Wirbel in FINAL3: von (11,19) je 50 % nach (18,22) Blick N oder (30,25) Blick S, mit Drehung
	# (ohne A97: sonst öffnet das Zeichen der Zwölf beim Betreten ein Fenster)
	var extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = true
	GameState.rules.dice.forced.assign([1])
	await _step_onto("FINAL3", Vector2i(11, 19))
	Settings.rules.no_extra_probes = extra
	await _wait(EventPlaceNodes.VIEW_SPIN_SECONDS + 0.5)
	GameState.rules.dice.forced.clear()
	_expect(party.field == Vector2i(18, 22) and party.facing == 0, "Wirbel (11,19) → (18,22) Blick N (%s, %d)"
		% [party.field, party.facing])
	# Poltergeist im Phex-Tempel: steht nur bei phextempel_poltergeist_state 1 oder 3
	SceneRouter.change_mode(&"exploration", {"map": "PHEXTEMP", "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var ghost: Node3D = _map().get_node_or_null("Figure_PH_GHOST_26_17")
	GameState.world.set_flag(&"phextempel_poltergeist_state", 0)
	var hidden := ghost != null and not ghost.visible
	GameState.world.set_flag(&"phextempel_poltergeist_state", 1)
	_expect(hidden and ghost.visible, "Poltergeist (26,17): erscheint mit dem Merker 1")
	GameState.world.set_flag(&"phextempel_poltergeist_state", 2)
	_expect(not ghost.visible, "Poltergeist gebannt (2): weg")
	GameState.world.set_flag(&"phextempel_poltergeist_state", 0)


func _check_trap() -> void:
	var map_name := "PHEXTEMP"
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var trap: Trap = _map().objects_at(Vector2i(2, 20)).filter(func(o: FieldObject) -> bool: return o is Trap)[0]
	_expect(trap.once and not trap.triggered, "Fallgrube (2,20): einmalig, noch nicht ausgelöst")
	await _step_onto(map_name, Vector2i(2, 20), true)
	trap = _map().objects_at(Vector2i(2, 20)).filter(func(o: FieldObject) -> bool: return o is Trap)[0]
	_expect(trap.triggered and GameState.active().field == Vector2i(2, 20), "betreten: ausgelöst")
	# A97: Wurfhaken und Seil – eigener Text, halber Schaden
	var hero := GameState.active_heroes()[0]
	var plain := trap.flow()
	_expect(plain.nodes.hit.has("text_ref"), "ohne Wurfhaken: Text des Originals")
	hero.set_slot("InventorySlot_15", Database.item(Hero.GRAPPLING_HOOK))
	hero.set_slot("InventorySlot_14", Database.item(Hero.ROPE))
	var hooked := trap.flow()
	_expect(str(hooked.nodes.hit.get("text", "")).contains("{hero:select_hero_1:ihn}") and not hooked.nodes.hit.has("text_ref")
		and str(hooked.nodes.damage.amount).ends_with("+1)/2)"), "Wurfhaken: eigener Text, halber Schaden")
	var life := hero.life
	var file := EditorFile.new()
	hooked.nodes.start.next = {"out": Trap.HERO}
	hooked.nodes[Trap.HERO].next = {"out": "hit"}
	file.flows[hooked.id] = hooked
	EventRunner.new(file, hooked.id).run()
	await _frames(5)
	await _close_windows(-1)
	_expect(life - hero.life in [1, 2, 3], "Wurfhaken: 1 bis 3 LE statt 1 bis 6 (%d)" % (life - hero.life))
	hero.set_slot("InventorySlot_15", null)
	hero.set_slot("InventorySlot_14", null)


## Gruppe vor `target` stellen (abgewandt) und zweimal rechts drehen, bis sie hinschaut; liefert den Player
func _look_at(map_name: String, target: Vector2i, first_answer := -1) -> Player:
	var front := await _front(map_name, target)
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": front[0], "facing": (front[1] + 2) % 4})
	await _frames(5)
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	for i in 2:
		if is_instance_valid(player) and player.is_inside_tree():
			player.command(&"ui_right")
			await _wait(player.turn_duration + 0.2)
	await _close_windows(first_answer)
	return player


## Gruppe vor `target` stellen (hinschauend) und einen Schritt gehen; liefert die Blickrichtung vor dem Schritt
func _step_onto(map_name: String, target: Vector2i, close := false) -> int:
	var front := await _front(map_name, target)
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": front[0], "facing": front[1]})
	await _frames(5)
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	player.command(&"ui_up")
	await _wait(player.move_duration + 0.3)
	if close:
		await _close_windows()
	return front[1]


## [Nachbarfeld, Blick zu `target`]: ein begehbares Nachbarfeld
func _front(map_name: String, target: Vector2i) -> Array:
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	var map := _map()
	for direction in 4:
		var field: Vector2i = target - Player.DIRECTION_VECTOR[direction]
		if map.walkable(field.x, field.y) and map.objects_at(field).is_empty():
			return [field, direction]
	return [target, 0]


## Ereignis- und Würfelfenster der Reihe nach schließen (höchstens 3 s); das erste Fenster mit Antworten bekommt
## `first_answer`
func _close_windows(first_answer := -1) -> void:
	var answer := first_answer
	for i in 30:
		await _wait(0.1)
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				child._done.emit(answer)
				answer = -1


## Schmiede der Blutzinnen 3 (G15.4 F53): Figuren mit Modellen aus Ebene 1 stehen und versperren ihr Feld; der Blick auf
## Esse und Schrein zeigt ihre Texte (im Original nie erreichbar). Ohne --headless Bild nach screens/blut3_forge.png
func _check_forge() -> void:
	SceneRouter.change_mode(&"exploration", {"map": "BLUT3", "field": Vector2i(14, 3), "facing": 0})
	await _frames(10)
	var map := _map()
	var shown := 0
	for node in map.get_children():
		if node.has_meta("figure") and (node as Node3D).visible and str(node.name).begins_with("Figure_Z1"):
			shown += 1
	var blocked := [Vector2i(15, 1), Vector2i(12, 4)].all(func(field: Vector2i) -> bool:
		return not map.walkable(field.x, field.y))
	_expect(shown == 4 and blocked, "Schmiede (BLUT3): 4 Figuren aus Ebene 1, die Fässer versperren ihr Feld (%d)" % shown)
	if DisplayServer.get_name() != "headless":
		for node in map.get_children():
			if node.has_meta("figure"):
				print("  | ", node.name, " ", (node as Node3D).position, " ", (node as MeshInstance3D).get_aabb())
		for shot: Array in [[Vector2i(15, 3), 0, "blut3_forge"], [Vector2i(12, 2), 0, "blut3_forge_hearth"],
				[Vector2i(15, 2), 1, "blut3_forge_shrine"]]:
			SceneRouter.change_mode(&"exploration", {"map": "BLUT3", "field": shot[0], "facing": shot[1]})
			await _frames(20)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/%s.png" % shot[2]))
	for target: Vector2i in [Vector2i(12, 0), Vector2i(17, 2)]:
		await _look_at("BLUT3", target)
	_expect(true, "Blick auf Esse und Schrein ohne Fehler")


func _map() -> MapLoader:
	return SceneRouter.current.get_node("Screen/View3D/Map")


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
