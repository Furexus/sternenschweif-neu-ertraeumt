extends Node
## Prüfung des Merkerkatalogs und des Weltzustands (G1.4): `Database.flags()` liest das Verzeichnis
## des Ereigniseditors (Art, Bereich), `GameState.world` hält die Werte, die
## Merkerliste der Debug-Konsole (`DebugFlags`) filtert und färbt. Mit echtem Rendering (ohne
## `--headless`) kommt ein Bild nach `screens/debug_flags.png`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckFlags.tscn

const SCREENSHOT := "res://../screens/debug_flags.png"

var _errors := 0


func _ready() -> void:
	_check_catalog()
	_check_world()
	await _check_list()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_catalog() -> void:
	print("Katalog")
	var catalog := Database.flags()
	_expect(catalog.size() > 600, "Katalog gelesen (%d Einträge)" % catalog.size())
	var air := catalog.entry(&"binge3_air_counter")
	_expect(air != null and air.is_counter() and "dungeon/binge3" in air.areas and not air.description.is_empty(),
			"binge3_air_counter: Zähler, dungeon/binge3, Beschreibung")
	var hint := catalog.entry(&"game_finsterkoppen_hint")
	_expect(hint != null and not hint.is_counter() and not hint.is_timer and not hint.set_in.is_empty(),
			"game_finsterkoppen_hint: Ja/Nein, kein Zeitgeber, gesetzt in Ereignissen")
	var well := catalog.entry(&"lowangen_well_healing_timer")
	_expect(well != null and well.is_timer, "lowangen_well_healing_timer: läuft wie ein Zeitgeber ab")
	var bridge := catalog.entry(&"lowangen_bridge_last_y")
	# bis 05.12.2026 nur in der Spiellogik (Bereich spiel/lowangen), seitdem setzt ihn das Ereignis LW23-Brueckenfeld
	_expect(bridge != null and bridge.areas == PackedStringArray(["stadt/lowangen"]) and not bridge.set_in.is_empty(),
			"lowangen_bridge_last_y: Bereich stadt/lowangen, gesetzt von LW23-Brueckenfeld")
	_expect(catalog.entries().all(func(entry: FlagCatalog.Entry) -> bool: return not entry.name.begins_with("tmp_")),
			"keine tmp_-Hilfszähler")
	_expect("reise/abschnitte" in catalog.areas() and "reise/zufall" not in catalog.areas(),
			"Überland: feste Abschnitte ja, Zufallsereignisse haben keine Merker")
	_expect(FlagCatalog.area_name("reise/punkte") == "feste Ereignisse: Punkte"
			and FlagCatalog.area_name("dungeon/binge3") == "binge3", "Anzeigenamen der Bereiche")


func _check_world() -> void:
	print("Weltzustand")
	GameState.new_game()
	var world := GameState.world
	var changes: Array = []
	world.flag_changed.connect(func(flag_name: StringName, value: int) -> void: changes.append([flag_name, value]))
	world.set_flag(&"binge2_junk_opened")
	_expect(world.is_set(&"binge2_junk_opened") and world.flag(&"binge2_junk_opened") == 1,
			"Ja/Nein-Merker gesetzt")
	_expect(world.add_to_flag(&"binge3_air_counter", 3) == 3 and world.add_to_flag(&"binge3_air_counter", -1) == 2,
			"Zähler hoch- und runterzählen")
	world.set_flag(&"binge3_air_counter", 0)
	_expect(not world.flags.has(&"binge3_air_counter"), "0 steht nicht im Spielstand")
	world.set_flag(&"binge2_junk_opened")
	_expect(changes.size() == 4, "flag_changed nur bei Änderung (%d)" % changes.size())
	world.god_favour[9] = 25
	GameState.new_game()
	var starts := WorldState.START_COUNTERS.duplicate()
	starts.merge(WorldState.section_start_states())
	_expect(GameState.world == world and world.flags == starts and world.god_favour[9] == 0,
			"neues Spiel leert den Weltzustand (nur die Startwerte, G13.1a, und SECTION Byte 8), das Objekt bleibt")
	var commands := DebugCommands.new()
	commands._cmd_flags("binge3_air_counter 7")
	_expect(world.flag(&"binge3_air_counter") == 7, "Konsole: flags binge3_air_counter 7")
	commands.free()


func _check_list() -> void:
	print("Merkerliste")
	var world := GameState.world
	world.set_flag(&"binge3_crank_state", 2)
	var popup: DebugFlags = Ui.DEBUG_FLAGS.instantiate()
	popup.theme = Ui.POPUP_THEME
	Ui.add_child(popup)
	popup.open(Database.flags(), world)
	_expect(popup.rows().size() == Database.flags().size(), "ohne Filter alle Merker")
	popup.select_area("dungeon/binge3")
	var rows := popup.rows()
	_expect(not rows.is_empty() and rows.all(func(row: Array) -> bool:
		return Database.flags().entry(row[0]).areas.has("dungeon/binge3")), "Filter dungeon/binge3 (%d)" % rows.size())
	var air: Array = rows.filter(func(row: Array) -> bool: return row[0] == "binge3_air_counter")[0]
	var crank: Array = rows.filter(func(row: Array) -> bool: return row[0] == "binge3_crank_state")[0]
	var red: Array = rows.filter(func(row: Array) -> bool: return not world.is_set(row[0]))[0]
	_expect(air[1] == "7" and air[2] == DebugFlags.COLOR_SET and crank[1] == "2",
			"gesetzte Zähler grün mit Wert")
	_expect(red[2] == DebugFlags.COLOR_UNSET, "nicht gesetzte rot")
	popup.select_area("reise")
	_expect(popup.rows().size() > 150, "Überland gesamt (%d)" % popup.rows().size())
	popup.select_area("")
	popup.get_node("%OnlySet").button_pressed = true
	# die zwei der Prüfung und die Startwerte (G13.1a, SECTION Byte 8)
	var set_count := 2 + WorldState.START_COUNTERS.size() + WorldState.section_start_states().size()
	_expect(popup.rows().size() == set_count, "nur gesetzte: %d" % set_count)
	popup.get_node("%OnlySet").button_pressed = false
	popup.get_node("%Search").text = "finsterkoppen_hint"
	popup.refresh()
	_expect(popup.rows().size() == 1, "Suche nach Namen")
	# Ja/Nein umschalten wie per Doppelklick
	var tree: Tree = popup.get_node("%Tree")
	tree.set_selected(tree.get_root().get_child(0), 0)
	tree.item_activated.emit()
	_expect(world.is_set(&"game_finsterkoppen_hint") and popup.rows()[0][1] == "ja"
			and popup.rows()[0][2] == DebugFlags.COLOR_SET, "Doppelklick setzt den Merker, Zeile wird grün")
	if DisplayServer.get_name() != "headless":
		popup.get_node("%Search").text = ""
		popup.select_area("dungeon/binge3")
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENSHOT))
	popup.closed.emit()
	popup.queue_free()


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
