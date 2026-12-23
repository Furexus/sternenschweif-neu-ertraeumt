extends Node
## Dynamischer Kampf (Kampf 171, `DynamicFight`, `docs/regeln/KAMPF.md` 8.6): In jeder Dungeonkarte wird am Startfeld
## ein Brett gebaut – Helden auf freien, begehbaren Feldern höchstens 4 vom Anker, Gegner auf freien Feldern, keiner
## doppelt; Gruppen mit Chance und gemeinsamem Wurf; der gemeinsame Szenenbau gibt für einen festen Kampf dieselbe
## Aufstellung wie seine Szene. Ohne --headless zusätzlich Bilder des Kampfs nach screens/dynamic_fight_<KARTE>.png.
## Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckDynamicFight.tscn

const OUTPUT := "res://../screens/dynamic_fight_%s.png"
## Karten mit Bild (echtes Rendering)
const PICTURES := ["BLUT2", "NATURE", "PHEXTEMP", "BINGE4"]

var _errors := 0


func _ready() -> void:
	if DynamicFight.data().is_empty() or FightSceneBuilder.manifest().is_empty():
		print("Keine Tabellen (tools/kampf_dynamisch_godot.py, tools/kampf_godot.py) – Prüfung übersprungen.")
		get_tree().quit(0)
		return
	_check_groups()
	_check_builder()
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	GameState.fill_demo_group()
	var groups := [{"monster": 2, "count": 3, "band": 0, "round": 0}, {"monster": 27, "count": 2, "band": 1, "round": 1},
		{"monster": 72, "count": 1, "band": 2, "round": 0}]
	for map_name: String in DynamicFight.data().maps:
		await _check_map(map_name, groups)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Gruppen würfeln: Chance einzeln, gleiche Wurfkennung = ein Wurf, Anzahl als Formel
func _check_groups() -> void:
	var dice := GameState.rules.dice
	dice.forced.assign([40, 60])
	var rolled := DynamicFight.roll_groups([{"monster": 1, "count": 2, "chance": 50},
		{"monster": 2, "count": "3", "chance": 50, "roll": "a"}, {"monster": 3, "count": 1, "chance": 70, "roll": "a"},
		{"monster": 4, "count": 1}], func(count: Variant) -> int: return int(str(count)), dice)
	dice.forced.clear()
	var monsters := rolled.map(func(g: Dictionary) -> int: return g.monster)
	_expect(monsters == [1, 3, 4], "Gruppen: W100 40 ≤ 50 ja; gemeinsamer Wurf 60: 50 %% nein, 70 %% ja; ohne Chance immer (%s)" % [monsters])
	dice.forced.assign([90])
	_expect(DynamicFight.roll_groups([{"monster": 1, "count": 1, "chance": 50}], func(c: Variant) -> int: return int(c),
		dice).is_empty(), "keine Gruppe kommt zustande → kein Kampf")
	dice.forced.clear()


## Der gemeinsame Szenenbau gibt für Kampf 1 dieselben Gegner und Plätze wie die gespeicherte Szene
func _check_builder() -> void:
	var fights: Array = FightSceneBuilder.manifest().fights
	var plan: Dictionary = fights[1] if fights.size() > 1 else {}
	var path := SceneRouter.fight_scene(int(plan.get("nr", -1)))
	if plan.is_empty() or path.is_empty():
		print("(Kampfszene 1 fehlt – Vergleich übersprungen)")
		return
	var built := FightSceneBuilder.build(plan)
	var saved: FightScene = load(path).instantiate()
	var cells := func(scene: FightScene, group: String) -> Array:
		return scene.get_node("%" + group).get_children().map(func(f: FightFigure) -> Vector2i: return f.cell)
	_expect(cells.call(built, "Enemies") == cells.call(saved, "Enemies") and cells.call(built, "Heroes") == cells.call(saved, "Heroes")
		and (built.get_node("%Placeable") as TileMapLayer).get_used_cells().size()
		== (saved.get_node("%Placeable") as TileMapLayer).get_used_cells().size(),
		"FightSceneBuilder: Kampf %d wie seine Szene (Gegner, Heldenplätze, begehbare Felder)" % int(plan.nr))
	built.free()
	saved.free()


func _check_map(map_name: String, groups: Array) -> void:
	var info := MapLoader.info(map_name)
	if not ResourceLoader.exists(MapLoader.layout_path(map_name)) or info.start_field.x < 0:
		return
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": info.start_field, "facing": info.start_facing})
	await _frames(5)
	var map: MapLoader = SceneRouter.current.get_node("Screen/View3D/Map")
	var builder := DynamicFight.new()
	var plan := builder.build_plan(map, info.start_field, groups, 4, true)
	var free := {}
	for xy: Array in plan.placeable:
		free[Vector2i(xy[0], xy[1])] = true
	var anchor := builder._anchor()
	var used := {}
	var ok: bool = plan.heroes.size() == 5 and plan.enemies.size() == 6
	for figure: Dictionary in plan.heroes + plan.enemies:
		var cell := Vector2i(figure.x, figure.y)
		ok = ok and free.has(cell) and not used.has(cell)
		used[cell] = true
	for hero: Dictionary in plan.heroes:
		ok = ok and DynamicFight._distance(Vector2i(hero.x, hero.y), anchor) <= 4
	_expect(ok, "%s: Brett mit %d freien Feldern, Ausrichtung %d, 5 Helden am Anker, 6 Gegner auf freien Feldern"
		% [map_name, free.size(), builder.orientation])
	if map_name in PICTURES and DisplayServer.get_name() != "headless":
		var scene := DynamicFight.scene_here(groups)
		SceneRouter.change_mode(&"fight", {"fight": scene, "map": map_name})
		await _frames(20)
		var image := get_viewport().get_texture().get_image()
		image.save_png(ProjectSettings.globalize_path(OUTPUT % map_name.to_lower()))
		SceneRouter.change_mode(&"exploration", {"map": map_name, "field": info.start_field, "facing": info.start_facing})
		await _frames(5)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
