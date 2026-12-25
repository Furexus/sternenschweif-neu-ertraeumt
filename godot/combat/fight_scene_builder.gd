class_name FightSceneBuilder
extends RefCounted
## Baut eine Kampfszene (`FightScene` mit Brett, Objekten, Gegnern und Heldenplätzen) aus einem Bauplan im Format des
## Kampf-Manifests (`assets/nlt/fight/manifest.json`, `tools/kampf_godot.py`): `nr`, `name`, `scenario_name`,
## `background`, `objects` / `invisible_blockers` ([FIGHTOBJ, x, y]), `placeable` / `blocked` ([x, y]), `enemies`
## ({monster, x, y, facing, round}) und `heroes` ({slot, x, y, facing, round}). Koordinaten wie im Original (x = Spalte,
## y = Zeile). Benutzt von `tools/build_fight_assets.gd` (feste Kämpfe, als Szene gespeichert) und `DynamicFight`
## (Kampf 171, im Spiel).

const ROOT := "res://assets/nlt/fight/"
const TILESETS := ROOT + "tilesets/"
const ENEMIES := ROOT + "enemies/"
## Fußpunkt von Original-Feld (0, 0) auf dem 320×200-Bild (tools/kampf.py, URSPRUNG)
const BOARD_ORIGIN := Vector2(10, 116)
## Gegnerklassen der Sonderkämpfe (Manifest: Gegner `script`)
const ENEMY_SCRIPTS := {"dragon": "res://combat/special/dragon_enemy.gd"}

static var _manifest: Dictionary = {}


## Das Kampf-Manifest (einmal gelesen); leer, wenn es fehlt
static func manifest() -> Dictionary:
	if _manifest.is_empty() and FileAccess.file_exists(ROOT + "manifest.json"):
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "manifest.json"))
	return _manifest


## Gegnerart (Enemy) zur Nummer in MONSTER.DAT (`enemies/NNN_<figur>.tres`); null, wenn es sie nicht gibt
static func enemy_type(monster: int) -> Enemy:
	return Database.enemy(monster)


## Die Szene aus dem Bauplan; `enemy_types` (Nummer → Enemy) leer = aus `enemies/`, die TileSets ohne Angabe aus
## `tilesets/`
static func build(fight: Dictionary, enemy_types := {}, board: TileSet = null, floor_set: TileSet = null,
		objects: TileSet = null, music: Resource = null) -> FightScene:
	var data := manifest()
	if board == null:
		board = load(TILESETS + "fight_board.tres")
		floor_set = load(TILESETS + "fight_floor.tres")
		objects = load(TILESETS + "fight_objects.tres")
	var root: FightScene = load("res://combat/fight_scene.gd").new()
	root.name = "Fight%03d" % int(fight.nr)
	root.fight_id = int(fight.nr)
	root.fight_name = fight.name
	root.scenario_name = fight.get("scenario_name", fight.name)
	if music != null:
		root.music = music

	var bg := Sprite2D.new()
	bg.name = "Background"
	bg.texture = load(ROOT + data.backgrounds[fight.background])
	bg.centered = false
	root.add_child(bg)

	# Alle Ebenen unter "Board": dessen Lage bringt Zelle (0, 0) auf den Fußpunkt (10, 116)
	var board_node := Node2D.new()
	board_node.name = "Board"
	root.add_child(board_node)
	var floor_layer := _layer("Floor", floor_set, false)
	var flat_layer := _layer("FlatObjects", objects, false)
	var grid := _layer("Grid", board, false)
	# Eigene Dekoration (A122): Ground = Wasser und Wege, Masonry = Wände, FlatDecor am Boden, Decor zwischen den Figuren; gefüllt von FightDecor
	var decor_set: TileSet = load(FightDecor.TILESET)
	var ground := FightGround.new()
	ground.name = "Ground"
	var masonry := _layer("Masonry", decor_set, true)
	var flat_decor := _layer("FlatDecor", decor_set, false)
	var decor_layer := _layer("Decor", decor_set, true)
	var placeable := _layer("Placeable", board, false)
	var blocked := _layer("Blocked", board, false)
	var path_layer := _layer("Path", board, false)
	var entities := _group("Entities")
	var objects_layer := _layer("Objects", objects, true)
	var enemies := _group("Enemies")
	var heroes := _group("Heroes")
	for n in [floor_layer, flat_layer, ground, grid, flat_decor, placeable, blocked, path_layer, entities]:
		board_node.add_child(n)
	for n in [objects_layer, masonry, decor_layer, enemies, heroes]:
		entities.add_child(n)
	board_node.position = BOARD_ORIGIN - placeable.map_to_local(Vector2i.ZERO)
	ground.position = -board_node.position
	# Die Szene und der Kampfbildschirm greifen über %Name darauf zu
	for n in [board_node, ground, masonry, grid, placeable, blocked, path_layer, objects_layer, flat_decor, decor_layer, enemies, heroes]:
		n.unique_name_in_owner = true

	# Floor bleibt leer: Bodenstücke 18×9 zum Malen eigener Böden.
	# Flache Objekte (Wasser, Sumpf, unsichtbare Sperren) liegen am Boden, alle übrigen werden
	# mit den Figuren nach der Tiefe sortiert
	for o: Array in fight.objects + fight.invisible_blockers:
		var entry: Dictionary = data.objects[str(int(o[0]))]
		var layer := flat_layer if entry.flat else objects_layer
		layer.set_cell(_cell([o[1], o[2]]), 0, _atlas(entry))
	# Grid: schwarzes Raster (im Spiel sichtbar); Placeable: begehbare Felder (nur im Editor);
	# Path bleibt leer, dort zeigt der Kampfbildschirm den Weg
	for xy: Array in fight.placeable:
		grid.set_cell(_cell(xy), 0, _atlas(data.board.grid))
		placeable.set_cell(_cell(xy), 0, _atlas(data.board.placeable))
	for xy: Array in fight.blocked:
		blocked.set_cell(_cell(xy), 0, _atlas(data.board.blocked))

	var enemy_script := load("res://combat/fight_enemy.gd")
	for i in fight.enemies.size():
		var e: Dictionary = fight.enemies[i]
		# Eigene Gegnerklasse (`script`, z. B. der Drache 0x493 mit seinem Leib `body`)
		var script_path: String = ENEMY_SCRIPTS.get(str(e.get("script", "")), "")
		var node: FightEnemy = (load(script_path) if not script_path.is_empty() else enemy_script).new()
		if e.get("script") == "dragon":
			(node.get("body_fields") as Array).assign(fight.get("body", []).map(
				func(xy: Array) -> Vector2i: return Vector2i(int(xy[0]), int(xy[1]))))
		var kind: Enemy = enemy_types.get(int(e.monster)) if not enemy_types.is_empty() else enemy_type(int(e.monster))
		node.name = "%02d_%s" % [i + 1, e.get("figure", "monster_%d" % int(e.monster))]
		node.enemy = kind
		_place(node, e)
		enemies.add_child(node)
	EnemyFigures.assign(enemies.get_children(), int(fight.nr))
	var slot_script := load("res://combat/fight_hero_slot.gd")
	for h: Dictionary in fight.heroes:
		var node: FightHeroSlot = slot_script.new()
		node.name = "Slot%d" % int(h.slot)
		node.slot = int(h.slot)
		_place(node, h)
		heroes.add_child(node)
	for xy: Array in fight.get("sight_blockers", []):
		root.sight_blocking_fields.append(Vector2i(int(xy[0]), int(xy[1])))
	_own(root, root)
	return root


static func _layer(layer_name: String, ts: TileSet, y_sort: bool) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = ts
	layer.y_sort_enabled = y_sort
	return layer


static func _group(group_name: String) -> Node2D:
	var node := Node2D.new()
	node.name = group_name
	node.y_sort_enabled = true
	return node


## Original-Feld (x = Spalte, y = Zeile) → Godot-Zelle
static func _cell(xy: Array) -> Vector2i:
	return Vector2i(int(xy[1]), int(xy[0]))


static func _atlas(entry: Dictionary) -> Vector2i:
	return Vector2i(int(entry.atlas[0]), int(entry.atlas[1]))


static func _place(node: FightFigure, data: Dictionary) -> void:
	node.facing = int(data.facing)
	node.cell = Vector2i(int(data.x), int(data.y))
	node.appear_round = int(data["round"])


static func _own(node: Node, scene_owner: Node) -> void:
	for child in node.get_children():
		child.owner = scene_owner
		_own(child, scene_owner)
