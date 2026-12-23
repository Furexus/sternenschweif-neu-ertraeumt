extends Node
## Pruefung der Debug-Befehle (`DebugCommands`) ueber die Hauptszene: Werte setzen, Hunger,
## Zustaende, Götterstimmung, Debug-Modus aus/an, Gegenstand an die Maus und ablegen, Listen fuer
## Gegenstaende und Kaempfe (Screenshots nach screens/debug_*.png), Kampf starten, Karte wechseln.
## Braucht echtes Rendering (Screenshots):
##
##     Godot --path godot res://tests/CheckDebugConsole.tscn

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"

var _errors := 0


func _ready() -> void:
	if not FileAccess.file_exists("res://assets/nlt/characters/pre-made/heroes/YAZINDA.tres"):
		print("Keine Helden exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	var hero: Hero = GameState.active().members[0]

	DebugConsole.run("set %s MU 20" % hero.character_name)
	_expect(hero.attributes["MU"] == 20, "set MU 20")
	DebugConsole.run("set %s Klettern 9" % hero.character_name)
	_expect(hero.skills["Klettern"] == 9, "set Klettern 9")
	hero.life = 1
	hero.astral_energy = 0
	DebugConsole.run("heal %s" % hero.character_name)
	_expect(hero.life == hero.max_life and hero.astral_energy == hero.max_astral, "heal: LE und AE aufgefüllt (PT48)")
	DebugConsole.run("hunger %s 55" % hero.character_name)
	_expect(hero.hunger == 55, "hunger 55")
	DebugConsole.run("status %s poison arax" % hero.character_name)
	_expect(hero.active_poison() == Hero.Poison.ARAX, "status poison arax")
	DebugConsole.run("status %s heal" % hero.character_name)
	_expect(hero.active_poison() == 0, "status heal")
	DebugConsole.run("money =100D")
	_expect(GameState.active().money_heller == 10000, "money =100D")
	DebugConsole.run("money 3S")
	DebugConsole.run("money -5D")
	DebugConsole.run("money 7")
	_expect(GameState.active().money_heller == 10000 + 30 - 500 + 7, "money 3S, -5D, 7")
	DebugConsole.run("money -1000D")
	_expect(GameState.active().money_heller == 0, "money -1000D: nicht unter 0")
	DebugConsole.run("money zehn")
	_expect(GameState.active().money_heller == 0, "money zehn: unverändert")
	var start := World.clock.now()
	DebugConsole.run("time 2h")
	DebugConsole.run("time 30m")
	var hour_before := World.clock.hour()
	DebugConsole.run("time 06:00")
	_expect(World.clock.hour() == 6 and World.clock.now() - start > 2 * 3600 + 1800 and hour_before != 6,
			"time 2h, 30m, 06:00 (jetzt %s)" % World.clock.clock_text())
	DebugConsole.run("weather 2")
	_expect(GameState.world.weather_index == 2 and World.weather.level() == 4 and LocationSky.values(4, false).storm,
		"weather 2: Index 2, Stufe 4 (Unwetter mit Gewitter)")
	DebugConsole.run("weather clouds 0.35")
	DebugConsole.run("weather storm off")
	DebugConsole.run("weather snow on")
	var weather := LocationSky.values(World.weather.level(), false)
	_expect(is_equal_approx(weather.clouds, 0.35) and not weather.storm and weather.snow
		and "Schnee" in LocationSky.describe(World.weather.level(), false), "weather clouds 0.35, storm off, snow on")
	DebugConsole.run("weather reset")
	_expect(LocationSky.overrides.is_empty() and LocationSky.values(4, false).clouds == 1.0, "weather reset")
	DebugConsole.run("weather")
	await _frames(5)
	await _save("debug_weather.png")
	_close_table()
	await _frames(2)
	# npc: Liste aller NPC-Aufnahmen (die Konsole wartet nicht – der Befehl darf nicht selbst warten)
	DebugConsole.run("npc")
	await _frames(5)
	_expect(Ui.get_children().any(func(child: Node) -> bool: return child is DebugTable), "npc: Liste der NPC-Aufnahmen")
	await _save("debug_npc.png")
	_close_table()
	await _frames(2)
	DebugConsole.run("gods Phex 30")
	_expect(GameState.world.god_favour[9] == 30, "gods Phex 30")
	DebugConsole.run("debug_mode off")
	DebugConsole.run("gods Phex 40")
	_expect(GameState.world.god_favour[9] == 30, "ohne Debug-Modus wirkt nichts")
	DebugConsole.run("debug_mode on")

	# Gegenstand an die Maus und auf einen freien Rucksackplatz
	var screen: CharacterScreen = SceneRouter.current.get_node("CharacterScreen")
	DebugConsole.run("item 14")
	await _frames(2)
	_expect(screen.visible and screen._carry_item == Database.item(14), "item 14 an der Maus")
	var free := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == null:
			free = slot_name
			break
	await screen._carry_place({"kind": "backpack", "slot": free})
	_expect(hero.item_at(free) == Database.item(14), "item 14 abgelegt")

	DebugConsole.run("item")
	await _frames(4)
	await _save("debug_items.png")
	# Klick (Druecken und Loslassen) auf „Kriegsbeil“: der Gegenstand haengt danach an der Maus,
	# das Loslassen landet nicht als Ablegen im Charakterbildschirm (InputManager.pointer_blocked)
	var table: DebugTable = Ui.get_children().filter(func(n: Node) -> bool: return n is DebugTable)[0]
	var tree: Tree = table.get_node("%Tree")
	var row := tree.get_root().get_child(7)
	var point := tree.get_global_rect().position + tree.get_item_area_rect(row).get_center()
	var row_name := row.get_text(1)
	await _click(point)
	await _frames(3)
	print("  | Klick ", point, " Zeile ", row_name, " an der Maus: ",
			screen._carry_item.item_name if screen._carry_item else "nichts", ", Fenster ", Ui.open_windows)
	_expect(screen._carry_item == Database.item(8) and Ui.open_windows == 0,
			"Kriegsbeil aus der Liste haengt an der Maus (ohne Meldung)")
	screen._carry_cancel()
	screen.close()
	DebugConsole.run("fight")
	await _frames(4)
	await _save("debug_fights.png")
	_close_table()
	await _frames(2)

	DebugConsole.run("map BINGE2")
	await _frames(10)
	_expect(SceneRouter.current_mode == &"exploration" and SceneRouter.current.map_name() == "BINGE2",
			"map BINGE2")
	await _save("debug_map_binge2.png")
	DebugConsole.run("fight 77")
	await _frames(20)
	_expect(SceneRouter.current_mode == &"fight", "fight 77")
	await _save("debug_fight_077.png")
	DebugConsole.run("map testmap")
	await _frames(5)
	_expect(SceneRouter.current.map_name() == ExplorationMode.TEST_MAP, "map testmap")
	# Hilfe mit allen Zeichen der DSA-Schrift (Klammern, |, %, –)
	DebugConsole.show_panel()
	DebugConsole.run("clear")
	DebugConsole.run("help")
	await _frames(3)
	await _save("debug_help.png")
	# Viel Text: die Konsole endet am Bildschirmrand und scrollt, die letzte Zeile bleibt sichtbar
	for i in 3:
		DebugConsole.run("help")
	await _frames(4)
	var panel: Control = DebugConsole.get_node("%Panel")
	var scroll: ScrollContainer = DebugConsole.get_node("%Scroll")
	var bar := scroll.get_v_scroll_bar()
	_expect(panel.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y + 0.5 and bar.max_value > bar.page
		and scroll.scroll_vertical >= int(bar.max_value - bar.page) - 1,
		"lange Ausgabe: Konsole höchstens bildschirmhoch (%d), gescrollt ans Ende" % panel.size.y)
	await _save("debug_long.png")
	DebugConsole.hide_panel()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		# wie vom Betriebssystem: Fensterkoordinaten, aktualisiert auch den Tastenzustand von Input
		event.position = get_viewport().get_final_transform() * point
		event.global_position = event.position
		Input.parse_input_event(event)
		await _frames(2)


func _close_table() -> void:
	for child in Ui.get_children():
		if child is DebugTable:
			(child as DebugTable).chosen.emit(-1)


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(SCREENS + file)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_viewport().get_texture().get_image().save_png(path)
