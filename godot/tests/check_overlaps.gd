extends Node
## Prüfung überlappender Fenster (F105, F106): Was unter oder neben einem offenen Fenster liegt, reagiert nicht – weder auf
## Klicks noch auf Überfahren. Tastet je Fall den ganzen Bildschirm mit der Maus ab (`ModalShield`), dazu das ausgeklappte
## Fach des Packesels im Inventar, der Schlüsselbund, die integrierte Automap und der Tastaturfokus.
##   Godot_console --headless --path godot res://tests/CheckOverlaps.tscn   (Bilder screens/overlap_*.png nur mit Fenster)

const STEP := 9
const KEYRING := ItemCollectionsDSA2.KEYRING

var errors := 0
var _main: Node
var _hud: Hud
var _screen: CharacterScreen


func _ready() -> void:
	Settings.persist = false
	GameState.fill_demo_group()
	Settings.rules.no_pack_donkey = false
	GameState.active().donkey = PackDonkey.new()
	_main = load("res://main/Main.tscn").instantiate()
	add_child(_main)
	await _frames(20)
	_hud = _main.find_child("Hud", true, false)
	_screen = _hud._character_screen
	await _windows("3D-Ansicht")
	await _donkey()
	await _keyring()
	_screen.open_for(GameState.active_heroes()[0])
	await _windows("Inventar")
	_screen.close(true)
	await _automap()
	await _screens()
	await _menu_question()
	await _menu_slide()
	await _menu_over_event()
	await _menu_over_checks()
	await _dead_automap()
	await _creation_context_menu()
	await _pause()
	await _focus()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _expect(ok: bool, text: String) -> void:
	print("  %s %s" % ["ok    " if ok else "FEHLER", text])
	errors += int(not ok)


func _list(found: Dictionary) -> String:
	return "" if found.is_empty() else str(found)


func _frames(count := 2) -> void:
	for i in count:
		await get_tree().process_frame


func _picture(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/overlap_%s.png" % title))


func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion, true)


func _button(point: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = pressed
	click.position = point
	click.global_position = point
	get_viewport().push_input(click, true)


func _click(point: Vector2) -> void:
	_move(point)
	_button(point, true)
	await _frames(1)
	_button(point, false)
	await _frames(2)


func _grid() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for y in range(2, 360, STEP):
		for x in range(2, 640, STEP):
			points.append(Vector2(x, y))
	return points


## Jede Art Fenster öffnen und überall abtasten
func _windows(where: String) -> void:
	print("Fenster über: " + where)
	var kinds := {
		"Meldung": func() -> void: await Ui.message("Kurz."),
		"Frage": func() -> void: await Ui.confirm("Wirklich?"),
		"Auswahl": func() -> void: await Ui.choose("Was?", ["Dies", "Das"]),
		"Zahl": func() -> void: await Ui.number("Wie viele?", 1, 9),
		"Regler": func() -> void: await Ui.slider("Wie viele?", 1, 9, 3),
		"Ereignis": func() -> void: await Ui.event_window("Titel", "Text", {}, [{"text": "Ja"}, {"text": "Nein"}], true),
	}
	for kind: String in kinds:
		var done := [false]
		var run := func() -> void:
			await (kinds[kind] as Callable).call()
			done[0] = true
		run.call()
		await _frames(5)
		var windows := Ui.get_children().filter(func(node: Node) -> bool: return node.is_in_group(ModalShield.GROUP))
		var leaks := {}
		for point in _grid():
			_move(point)
			var hovered := get_viewport().gui_get_hovered_control()
			if hovered == null or windows.any(func(window: Node) -> bool: return window == hovered or window.is_ancestor_of(hovered)):
				continue
			if windows.size() > 0 and windows[0].has_meta(Ui.DISMISSABLE) and hovered.is_in_group(ModalShield.PASS_GROUP):
				continue
			leaks[str(hovered.get_path()).get_slice("Main/", 1)] = point
		_expect(windows.size() == 1 and leaks.is_empty(), "%s: nichts darunter reagiert %s" % [kind, _list(leaks)])
		_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
		_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
		await _frames(4)
		if not done[0]:
			for window: Node in windows:
				if is_instance_valid(window) and window is PopupQuestion:
					(window as PopupQuestion).answered.emit(false)
			await _frames(4)
		_expect(done[0] and Ui.open_windows == 0, kind + ": wieder zu")


func _donkey() -> void:
	print("Packesel ausgeklappt")
	var hero := GameState.active_heroes()[0]
	for slot: String in Hero.BODY_SLOTS:
		if hero.item_at(slot) == null:
			hero.set_slot(slot, Database.item(14), 1)
	var worn := Hero.BODY_SLOTS.map(func(slot: String) -> Item: return hero.item_at(slot))
	GameState.active().donkey.add(Database.item(10), 5)
	_screen.open_for(hero)
	await _frames(5)
	var panel := _screen._loot
	var tab := panel._tab.get_global_rect()
	_expect(panel.visible and not panel.extended, "eingeklappt")
	await _picture("donkey_closed")
	# jeder Punkt des Pfeils: ausklappen, ohne einen Gegenstand darunter zu nehmen
	for y in range(3, int(tab.size.y), 12):
		panel.set_extended(false, false)
		await _frames(1)
		await _click(panel._tab.get_global_rect().position + Vector2(6, y))
		if not panel.extended or _screen._carry_item != null:
			_expect(false, "Pfeil bei %d: ausgeklappt %s, in der Hand %s" % [y, panel.extended, _screen._carry_item])
	panel.set_extended(true, false)
	await _frames(2)
	var wrong := {}
	var loot_seen := {}
	for point in _grid():
		var key: String = _screen._target_at(point).get("key", "")
		var slot := _screen._slot_at_point(point)
		if key.begins_with("body:") or key in ["eye", "mouth"] or slot.get("kind", "") == "body":
			wrong[key + str(slot)] = point
		if panel.covers(point) and (not slot.is_empty() or not (key.is_empty() or key.begins_with("loot:"))):
			wrong[key + str(slot)] = point
		if key.begins_with("loot:"):
			loot_seen[key] = true
	_expect(wrong.is_empty(), "keine Körperplätze, kein Auge, kein Mund, nichts hinter dem Fach %s" % _list(wrong))
	_expect(loot_seen.size() == PackDonkey.SLOTS, "alle Plätze des Esels werden umrandet (%d von %d)" % [loot_seen.size(), PackDonkey.SLOTS])
	# überall auf das Fach klicken (ohne Knöpfe und Pfeil): vom Körper kommt nichts mit
	for point in _grid():
		if not panel.covers(point) or panel.on_tab(point) or panel.entry_at(point) >= 0 or panel.get_node("%TakeHero").get_global_rect().has_point(point):
			continue
		_button(point, true)
		_button(point, false)
		if _screen._carry_item != null:
			_expect(false, "Klick bei %s nimmt %s" % [point, _screen._carry_item.item_name])
			_screen._carry_cancel()
	_expect(worn == Hero.BODY_SLOTS.map(func(slot: String) -> Item: return hero.item_at(slot)), "am Körper alles an seinem Platz")
	# mit einem Gegenstand in der Hand: keine Markierung am Körper, der Pfeil lässt ihn in der Hand
	var full := Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool:
		return hero.item_at(slot) != null and GameState.active().donkey.refusal(hero.item_at(slot)).is_empty())
	var at := _screen._panel_for("backpack", full[0]).get_global_rect().get_center()
	var item := hero.item_at(full[0])
	await _click(at)
	_expect(_screen._carry_item == item, "Rucksack bleibt bedienbar")
	_expect(_screen._slot_mark_panels.all(func(mark: Control) -> bool: return not _screen._body_view.is_ancestor_of(mark)), "keine Marken am Körper")
	await _click(panel._tab.get_global_rect().get_center())
	await get_tree().create_timer(0.3).timeout
	_expect(_screen._carry_item == item and not panel.extended, "einklappen mit dem Gegenstand in der Hand")
	await _click(panel._tab.get_global_rect().get_center())
	await get_tree().create_timer(0.3).timeout
	var before := GameState.active().donkey.load_ounces()
	await _click(panel._slots[7].get_global_rect().get_center())
	_expect(_screen._carry_item == null and GameState.active().donkey.load_ounces() > before, "auf einen leeren Platz des Esels gelegt")
	_move(panel._slots[9].get_global_rect().get_center())
	await _frames(2)
	_expect(_screen._hover_key == "loot:9", "leerer Platz des Esels umrandet")
	await _picture("donkey_open")
	# eingeklappt geht am Körper wieder alles
	panel.set_extended(false, false)
	await _frames(2)
	var head := _screen._panel_for("body", Hero.BODY_SLOTS[0]).get_global_rect().get_center()
	_expect(_screen._slot_at_point(head).get("kind", "") == "body" and _screen._target_at(_screen._eye_zone.get_global_rect().get_center()).key == "eye",
		"eingeklappt: Körper und Auge wieder da")
	_screen.close(true)


func _keyring() -> void:
	print("Schlüsselbund")
	var hero := GameState.active_heroes()[0]
	var slot: String = Hero.BACKPACK_SLOTS[0]
	var ring: Item = Database.item(KEYRING).duplicate()
	ring.attached.assign([KEYRING, KEYRING, KEYRING])
	hero.set_slot(slot, ring, 1)
	_screen.open_for(hero)
	await _frames(3)
	_screen._open_keyring({"kind": "backpack", "slot": slot})
	await _frames(3)
	var window := _screen._keyring_window
	var wrong := {}
	for point in _grid():
		if window.contains(point):
			var key: String = _screen._target_at(point).get("key", "")
			_move(point)
			var hovered := get_viewport().gui_get_hovered_control()
			if not _screen._slot_at_point(point).is_empty() or not (key.is_empty() or key.begins_with("keyring:")) \
					or hovered != window:
				wrong[key] = hovered
	_expect(window.is_open() and wrong.is_empty(), "nichts hinter dem Fenster reagiert %s" % _list(wrong))
	_screen.close(true)
	await _frames(2)


func _automap() -> void:
	print("Automap")
	var map := _main.find_child("Automap", true, false)
	map._on_action(&"automap", InputManager.Context.EXPLORATION)
	await _frames(3)
	var leaks := {}
	for point in _grid():
		_move(point)
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered != null and not map.is_ancestor_of(hovered):
			leaks[hovered.name] = point
	_expect(map.visible and leaks.is_empty(), "große Karte: nichts darunter reagiert %s" % _list(leaks))
	var answer := [null]
	var ask := func() -> void: answer[0] = await Ui.confirm("Spiel beenden?")
	ask.call()
	await _frames(4)
	await _click((Ui.get_children().filter(func(node: Node) -> bool: return node is PopupQuestion)[0].get_node("%Yes") as Control).get_global_rect().get_center())
	_expect(answer[0] == true, "große Karte: Klick erreicht die Frage darüber")
	map.start_integrated()
	await _frames(3)
	var area := _hud.icon_area()
	_move(area.get_center())
	var over := get_viewport().gui_get_hovered_control()
	_expect(over != null and map.is_ancestor_of(over), "kleine Karte liegt über den Symbolen")
	_screen.open_for(GameState.active_heroes()[0])
	await _frames(2)
	await _click(area.get_center())
	_expect(Ui.open_windows == 0, "Inventar über der kleinen Karte: Klick gehört dem Inventar")
	_screen.close(true)
	map.end_integrated()
	await _frames(2)


## Was die Maus außerhalb von `allowed` erreicht
func _leaks(allowed: Array) -> Dictionary:
	var leaks := {}
	for point in _grid():
		_move(point)
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered != null and not allowed.any(func(node: Node) -> bool: return node == hovered or node.is_ancestor_of(hovered)):
			leaks[str(hovered.get_path()).right(60)] = point
	return leaks


## Ganze Bildschirme über dem Spiel: Spielmenü (auch über einem Ereignisfenster), Tagebuch, Gespräch, Erschaffung mit
## ihren Unterfenstern
func _screens() -> void:
	print("Bildschirme")
	var menu: Node = _main.get_node("GameMenu")
	menu.open()
	await _frames(3)
	_expect(_leaks([menu]).is_empty(), "Spielmenü %s" % _list(_leaks([menu])))
	menu.close()
	var event := func() -> void: await Ui.event_window("Titel", "Text", {}, [{"text": "Ja"}, {"text": "Nein"}], true)
	event.call()
	await _frames(4)
	menu.open()
	await _frames(3)
	await _picture("menu_over_event")
	_expect(_leaks([menu]).is_empty(), "Spielmenü über einem Ereignisfenster %s" % _list(_leaks([menu])))
	menu.close()
	_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
	_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
	await _frames(4)
	var diary := func() -> void: await Ui.diary()
	diary.call()
	await _frames(10)
	var book: Node = Ui.get_children().filter(func(node: Node) -> bool: return node is DiaryScreen)[0]
	_expect(_leaks([book]).is_empty(), "Tagebuch %s" % _list(_leaks([book])))
	(book as DiaryScreen).closed.emit()
	await _frames(4)
	var talk: DialogTalk = await Ui.open_dialog_talk()
	await _frames(4)
	_expect(_leaks([talk]).is_empty(), "Gespräch %s" % _list(_leaks([talk])))
	Ui.close_dialog_talk(talk)
	var creation: Node = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	add_child(creation)
	await _frames(10)
	_expect(_leaks([creation]).is_empty(), "Erschaffung %s" % _list(_leaks([creation])))
	for title: String in ["PortraitPicker", "FigurePicker", "ClassPicker", "FileDim"]:
		var over: Control = creation.get_node("%" + title)
		over.visible = true
		await _frames(3)
		_expect(_leaks([over]).is_empty(), "Erschaffung, %s %s" % [title, _list(_leaks([over]))])
		over.visible = false
	creation.queue_free()
	await _frames(3)


## Spielmenü aus den Stadt-Optionen (deren Liste schließt sich gerade erst): die Rückfrage des Menüs liegt darüber und schließt
## sich mit einem Rechtsklick
func _menu_question() -> void:
	print("Rückfrage des Spielmenüs, geöffnet über die Stadt-Optionen")
	var options := _main.find_children("*", "LocationMenu", true, false)[0] as LocationMenu
	var menu := _main.get_node("GameMenu") as GameMenu
	options.open_list()
	await _frames(5)
	var list: Node = Ui.get_children().filter(func(node: Node) -> bool: return node is PopupList)[0]
	(list as PopupList).chosen.emit(LocationMenu.Option.DISK)
	await _frames(4)
	_expect(menu.visible, "Menü offen")
	var ask := func() -> void: await Ui.confirm("Wirklich?")
	ask.call()
	await _frames(4)
	var question: Node = Ui.get_children().filter(func(node: Node) -> bool: return node is PopupQuestion)[0]
	_expect(_leaks([question]).is_empty(), "nur die Rückfrage reagiert %s" % _list(_leaks([question])))
	_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
	_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
	await _frames(4)
	_expect(not is_instance_valid(question) and menu.visible, "Rechtsklick schließt die Rückfrage, das Menü bleibt")
	menu.close()
	await _frames(3)


func _escape() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = pressed
		get_viewport().push_input(key, true)
		await _frames(1)


## F169: Doppelklick auf „Optionen“ und Esc, während die Seite noch gleitet
func _menu_slide() -> void:
	print("Seitenwechsel des Spielmenüs")
	var menu := _main.get_node("GameMenu") as GameMenu
	var main_panel: Control = menu.get_node("%MainPanel")
	var options: Control = menu.get_node("%Options")
	menu.open()
	await _frames(4)
	var place := main_panel.global_position
	(menu.get_node("%OptionsButton") as Button).pressed.emit()
	(menu.get_node("%OptionsButton") as Button).pressed.emit()
	await _frames(2)
	await _escape()
	await _click((menu.get_node("%OptionsButton") as Control).get_global_rect().get_center())
	await get_tree().create_timer(1.0).timeout
	_expect(options.visible and not main_panel.visible and Rect2(0, 0, 640, 360).encloses(options.get_global_rect()),
		"Optionen stehen im Bild (%s)" % options.get_global_rect())
	await _escape()
	await _escape()
	await get_tree().create_timer(1.0).timeout
	_expect(menu.visible and main_panel.visible and not options.visible and main_panel.global_position.is_equal_approx(place),
		"zweimal Esc: einmal zurück, das Menü an seinem Platz (%s, %s; Menü %s, Optionen %s)" % [place,
		main_panel.global_position, main_panel.visible, options.visible])
	await _escape()
	_expect(not menu.visible, "danach schließt Esc das Menü")
	await _frames(3)


## F173: Unter dem Spielmenü wartet ein Ereignisfenster; Esc schließt trotzdem erst die Optionen, dann das Menü
func _menu_over_event() -> void:
	print("Spielmenü über einem Ereignis")
	var menu := _main.get_node("GameMenu") as GameMenu
	var run := func() -> void: await Ui.event_window("Titel", "Text", {}, [{"text": "Ja"}, {"text": "Nein"}], true)
	run.call()
	await _frames(5)
	menu.open()
	await _frames(3)
	await menu._show_options()
	await _escape()
	await get_tree().create_timer(1.0).timeout
	_expect(menu.visible and (menu.get_node("%MainPanel") as Control).visible, "Esc schließt die Optionen")
	var ask := func() -> void: await Ui.confirm("Wirklich?")
	ask.call()
	await _frames(4)
	_expect(Ui.window_above_menu(), "eine Rückfrage über dem Menü geht vor")
	_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
	_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
	await _frames(4)
	await _escape()
	await _frames(3)
	_expect(not menu.visible and Ui.open_windows == 1, "Esc schließt das Menü, das Ereignis wartet noch")
	_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
	_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
	await _frames(4)
	Ui.close_windows()
	await _frames(3)


func _dice_windows() -> int:
	return Ui.get_children().filter(func(node: Node) -> bool:
		return node is DiceWindow and (node as Control).visible and not node.is_queued_for_deletion()).size()


## F175: Würfelfenster einer Probe liegen nie über dem Spielmenü, der Ablauf wartet darauf
func _menu_over_checks() -> void:
	print("Spielmenü und Proben")
	var menu := _main.get_node("GameMenu") as GameMenu
	var values: Array[int] = [3, 4, 5]
	var entries := []
	for i in 6:
		entries.append({"title": "Probe %d" % i, "values": values, "success": true})
	for started_before: bool in [false, true]:
		var done := [false]
		var run := func() -> void:
			await Ui.check_rolls(entries, 20, "top_left", false)
			done[0] = true
		if started_before:
			run.call()
			await _frames(3)
			_expect(_dice_windows() == 6, "sechs Würfelfenster vor dem Öffnen des Menüs")
		menu.open()
		if not started_before:
			run.call()
		await get_tree().create_timer(5.0).timeout
		_expect(_dice_windows() == 0 and not done[0], "Probe %s dem Menü: nichts darüber, der Ablauf wartet"
			% ("vor" if started_before else "unter"))
		menu.close()
		await _frames(3)
		_expect(_dice_windows() == 6 or done[0], "nach dem Menü geht es weiter")
		if not done[0]:
			await get_tree().create_timer(5.0).timeout
		_expect(done[0] and _dice_windows() == 0, "Probe zu Ende")
	# Ausstehende Proben: die Rückfrage des Menüs würfelt sie nicht aus
	var saved := Settings.check_dice
	Settings.check_dice = true
	Ui._pending_checks.append({"title": "Probe", "values": values, "success": true})
	menu.open()
	var ask := func() -> void: await Ui.confirm("Wirklich?")
	ask.call()
	await _frames(5)
	_expect(_dice_windows() == 0 and Ui.window_above_menu() and Ui._pending_checks.size() == 1,
		"Rückfrage des Menüs: gleich da, ausstehende Proben warten")
	_button(Vector2(2, 2), true, MOUSE_BUTTON_RIGHT)
	_button(Vector2(2, 2), false, MOUSE_BUTTON_RIGHT)
	await _frames(4)
	Ui._pending_checks.clear()
	Settings.check_dice = saved
	menu.close()
	await _frames(3)


## F171: Moduswechsel (Laden) und Automap im selben Bild: Die alte Automap nimmt die Taste nicht mehr an
func _dead_automap() -> void:
	print("Automap-Taste im Bild des Moduswechsels")
	var party := GameState.active()
	SceneRouter.change_mode(&"exploration", {"map": party.map, "field": party.field, "facing": party.facing})
	InputManager.action_pressed.emit(&"automap", InputManager.Context.EXPLORATION)
	await _frames(20)
	var map := _main.find_child("Automap", true, false)
	if map.visible:   # die neue Automap darf sich öffnen, sie lässt sich auch schließen
		map._on_action(&"automap", InputManager.Context.AUTOMAP)
		await _frames(3)
	_expect(InputManager.is_active(InputManager.Context.EXPLORATION), "die Tastatur gehört wieder der Erkundung")
	_hud = _main.find_child("Hud", true, false)
	_screen = _hud._character_screen


## F172: Kontextmenü der Heldenerschaffung: Die Knöpfe unter den verdeckten Portraits des Spiels reagieren nicht
func _creation_context_menu() -> void:
	print("Kontextmenü der Heldenerschaffung")
	var generation: CharacterGeneration = load("res://ui/character_generation/CharacterGeneration.tscn").instantiate()
	generation.setup([])
	Ui.run_scene(generation)
	await _frames(5)
	generation._context_menu(Vector2(320, 100))
	await _frames(5)
	var list: Node = Ui.get_children().filter(func(node: Node) -> bool: return node is PopupList)[0]
	_expect(list.has_meta(Ui.DISMISSABLE) and _leaks([list]).is_empty(), "nichts darunter reagiert %s" % _list(_leaks([list])))
	(list as PopupList).chosen.emit(-1)
	await _frames(3)
	generation.finished.emit(null)
	await _frames(5)
	_expect(not Ui.has_screen(), "Erschaffung zu")


## Eine Pfeiltaste beendet die Pause, geht aber nicht als Schritt an die Gruppe
func _pause() -> void:
	print("Pause")
	var hotkeys := InputManager.get_node("Hotkeys")
	var player := _main.find_children("*", "Player", true, false)[0] as Player
	var before := [player.field, player.facing]
	hotkeys.pause()
	await _frames(3)
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_LEFT
		key.physical_keycode = KEY_LEFT
		key.pressed = pressed
		Input.parse_input_event(key)
		await _frames(6)
	_expect(not get_tree().paused and InputManager.is_active(InputManager.Context.EXPLORATION), "Pause beendet")
	await _frames(30)
	_expect([player.field, player.facing] == before, "die Gruppe hat sich nicht gedreht")


func _focus() -> void:
	print("Tastaturfokus")
	var layer := CanvasLayer.new()
	var button := Button.new()
	button.size = Vector2(80, 20)
	var pressed := [0]
	button.pressed.connect(func() -> void: pressed[0] += 1)
	layer.add_child(button)
	add_child(layer)
	button.grab_focus()
	var done := [false]
	var run := func() -> void:
		await Ui.message("Eins.")
		await Ui.message("Zwei.")
		done[0] = true
	run.call()
	await _frames(4)
	_expect(not button.has_focus(), "Knopf unter dem Fenster ohne Fokus")
	for i in 2:
		_button(Vector2(300, 300), true, MOUSE_BUTTON_RIGHT)
		_button(Vector2(300, 300), false, MOUSE_BUTTON_RIGHT)
		await _frames(6)
	_expect(done[0] and button.has_focus() and pressed[0] == 0, "nach zwei Fenstern hat er ihn wieder")
	layer.queue_free()
