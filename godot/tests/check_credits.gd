extends Node
## Credits, Intro und Outro prüfen (G13.3): Credits des Originals (18 Kästchen, Hover und Tasten, Text aus
## CREDITS.LTX, Musik 44), Credits des Ports (Abschnitte, Godot-Lizenz), Einträge im Hauptmenü, Standbild der
## Diskettenfassung statt eines fehlenden Videos, Ereignisende `game_won` und das Outro-Ereignis FN1-2 (Gruppen, Musik).
## Ohne --headless Bilder nach screens/credits_*.png.
##
##     Godot --headless --path godot res://tests/CheckCredits.tscn

const OUTPUT := "res://../screens/credits_%s.png"

var _errors := 0
var _shots := DisplayServer.get_name() != "headless"


func _ready() -> void:
	# Original
	var original: OriginalCredits = load(Credits.ORIGINAL).instantiate()
	add_child(original)
	await _frames(3)
	_expect(OriginalCredits.BOXES.size() == 18 and OriginalCredits.box_at(Vector2(250, 10)) == 0
		and OriginalCredits.box_at(Vector2(10, 10)) == -1, "18 Kästchen, Treffer")
	_expect(original.selected == -1 and not original.get_node("%Frame").visible and Music.current == MusicTrack.by_id(OriginalCredits.MUSIC),
		"anfangs nichts gewählt, Musik 44")
	original.select(0)
	var text: String = original.get_node("%Text").get_parsed_text()
	_expect(text.begins_with("Old Potatoe Joe") and original.get_node("%Frame").visible, "erstes Kästchen: Rahmen und Text")
	var key := InputEventKey.new()
	key.keycode = KEY_PAGEDOWN
	key.pressed = true
	original._input(key)
	_expect(original.selected == 17 and original.get_node("%Text").get_parsed_text().begins_with("Wolfi"), "Bild↓: letztes")
	original.select(10)
	await _frames(2)
	await _shot("original")
	var closed := []
	original.finished.connect(func(_r: Variant) -> void: closed.append(true))
	key.keycode = KEY_ESCAPE
	original._input(key)
	_expect(closed.size() == 1, "Esc schließt")
	original.queue_free()
	await _frames(2)

	# Port
	var port: PortCredits = load(Credits.PORT).instantiate()
	add_child(port)
	await _frames(3)
	var lines: Node = port.get_node("%Lines")
	var all_text := ""
	for child in lines.find_children("*", "Label", true, false):
		all_text += (child as Label).text + "\n"
	_expect("Quatschkopp Games" in all_text and "Comfortaa" in all_text and "MIT" in all_text.to_upper()
		and "Ulisses" in all_text, "Port: Entwickler, fremde Inhalte, Godot-Lizenz, Marken")
	await _shot("port")
	port.queue_free()
	await _frames(2)

	# Hauptmenü
	var menu: GameMenu = load("res://ui/menus/GameMenu.tscn").instantiate()
	add_child(menu)
	await _frames(2)
	menu.open_title()
	await _frames(2)
	_expect(menu.get_node("%Intro").visible and menu.get_node("%Credits").visible and menu.get_node("%PortCredits").visible,
		"Hauptmenü: Intro, Credits, Credits des Ports")
	await _shot("menu")
	menu.close()
	_expect(not menu.get_node("%Credits").visible, "im Spielmenü nicht")
	menu.queue_free()

	# Standbild statt Video
	var still := "res://assets/nlt/video/stills/OUTRO01.png"
	_expect(ResourceLoader.exists(still), "Standbilder OUTRO1–9 exportiert")
	var cancelled := [null]
	var run := func() -> void: cancelled[0] = await Ui._still(load(still), "Probe")
	run.call()
	await _frames(3)
	await _shot("still")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	Input.parse_input_event(escape)
	for i in 30:
		if cancelled[0] != null:
			break
		await get_tree().process_frame
	_expect(cancelled[0] == true, "Standbild: Esc bricht ab und meldet es")

	# Ende „gewonnen“
	var won := []
	var record := func() -> void: won.append(true)
	EventBus.game_won.connect(record)
	var file := EditorFile.from_json({"format": "nlt.events", "version": 1, "events": [{"id": "test.Sieg", "title": "Sieg",
		"nodes": {"start": {"type": "start", "repeat": "always", "next": {"out": "end_1"}},
		"end_1": {"type": "end", "result": "game_won", "next": {}}}}]}, EditorFile.Kind.EVENTS)
	var result := await EventRunner.new(file, "test.Sieg").run()
	EventBus.game_won.disconnect(record)
	_expect(result == EventRunner.GAME_WON and won.size() == 1, "Ereignisende game_won → EventBus.game_won")

	# FN1-2: mehrere Gruppen → OUTRO.LTX 9, Musik 40, Ende gewonnen
	var source := FileAccess.get_file_as_string("res://data/dsa/events/dungeon_namenloser1.devt")
	_expect("several_groups" in source and "\"result\": \"game_won\"" in source and "\"index\": 40" in source,
		"Outro FN1-2: Gruppenfrage, Musik 40, Ende gewonnen")
	GameState.new_game()
	_expect(not EventGroups.query(null, "several_groups", []), "eine Gruppe: kein Text OUTRO 9")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _shot(name_part: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
