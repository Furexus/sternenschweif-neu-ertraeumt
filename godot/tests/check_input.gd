extends Node
## Headless-Pruefung des InputManagers mit Tastenereignissen ueber die Hauptszene: M oeffnet und
## schliesst die Automap, ^ oeffnet und schliesst die Konsole (darin ist „m“ nur ein Buchstabe),
## Escape schliesst sie, D tut nichts; die Kuerzel des Originals (F6, Strg+D, F10, F4, F2); Pfeil hoch gehalten geht weiter, ein Tastendruck waehrend der Animation
## wird gemerkt (Input Buffering). Die tote Taste ^ selbst laesst sich hier nicht nachstellen;
## sie ist mit echten Windows-Tastendruecken geprueft (15.10.2026). Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckInput.tscn

var _errors := 0


func _ready() -> void:
	if not FileAccess.file_exists("res://assets/nlt/characters/pre-made/heroes/YAZINDA.tres"):
		print("Keine Helden exportiert - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(5)
	var automap: CanvasLayer = SceneRouter.current.get_node("Automap")
	var screen: CharacterScreen = SceneRouter.current.get_node("CharacterScreen")
	_expect(InputManager.is_active(InputManager.Context.EXPLORATION), "Start in der Erkundung")

	await _press(KEY_M)
	_expect(automap.visible and InputManager.is_active(InputManager.Context.AUTOMAP), "M öffnet die Automap")
	await _press(KEY_M)
	_expect(not automap.visible and InputManager.is_active(InputManager.Context.EXPLORATION),
			"M schließt die Automap")

	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	_expect(InputManager.is_active(InputManager.Context.CONSOLE), "^ öffnet die Konsole")
	await _press(KEY_M, KEY_M, "m")
	_expect(not automap.visible, "m in der Konsole öffnet keine Automap")
	# Ein Befehl, der die Konsole offen laesst, behaelt den Fokus im Eingabefeld
	var input: LineEdit = DebugConsole.get_node("%Input")
	input.clear()
	for letter in "gods":
		await _press(OS.find_keycode_from_string(letter.to_upper()), KEY_NONE, letter)
	await _press(KEY_ENTER)
	_expect(input.has_focus() and input.is_editing() and input.text.is_empty(),
			"nach „gods“ bleibt der Fokus im Eingabefeld")
	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	_expect(InputManager.is_active(InputManager.Context.EXPLORATION), "^ schließt die Konsole")
	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	await _press(KEY_ESCAPE)
	_expect(InputManager.is_active(InputManager.Context.EXPLORATION), "Escape schließt die Konsole")

	await _press(KEY_D, KEY_D, "d")
	_expect(InputManager.is_active(InputManager.Context.EXPLORATION), "D tut nichts mehr")
	screen.open_for(GameState.active().members[0])
	await _press(KEY_M)
	_expect(not automap.visible, "M im Inventar öffnet keine Automap")
	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	_expect(InputManager.is_active(InputManager.Context.CONSOLE), "^ öffnet die Konsole auch über dem Inventar")
	await _press(KEY_ESCAPE)
	_expect(screen.visible and InputManager.is_active(InputManager.Context.CHARACTER_SCREEN),
			"Escape schließt nur die Konsole, das Inventar bleibt")
	var menu: GameMenu = main.get_node("GameMenu")
	await _press(KEY_ESCAPE)
	_expect(not screen.visible and not menu.visible and InputManager.is_active(InputManager.Context.EXPLORATION),
			"Escape schließt das Inventar, ohne das Spielmenü zu öffnen")
	# F164: liegt das Spielmenü auf einer anderen Taste, schließt Escape das Inventar trotzdem
	var menu_keys := InputMap.action_get_events(&"game_menu")
	InputMap.action_erase_events(&"game_menu")
	screen.open_for(GameState.active().members[0])
	await _press(KEY_ESCAPE)
	_expect(not screen.visible and InputManager.is_active(InputManager.Context.EXPLORATION),
			"Escape schließt das Inventar auch ohne Spielmenü auf Escape")
	for key in menu_keys:
		InputMap.action_add_event(&"game_menu", key)
	await _press(KEY_M)
	await _press(KEY_ESCAPE)
	_expect(not automap.visible and not menu.visible and InputManager.is_active(InputManager.Context.EXPLORATION),
			"Escape schließt die Automap, ohne das Spielmenü zu öffnen")
	await _press(KEY_ESCAPE)
	_expect(menu.visible, "Escape in der 3D-Ansicht öffnet das Spielmenü")
	await _press(KEY_ESCAPE)
	_expect(not menu.visible and InputManager.is_active(InputManager.Context.EXPLORATION),
			"Escape schließt das Spielmenü")
	await _check_hotkeys(automap, menu)
	await _check_hold_to_walk()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Kürzel des Originals (`Hotkeys`): F6 Automap, Strg+D Spielmenü, F10 Pause bis zur nächsten Taste,
## F4 Datum, F2 tauscht Helden
func _check_hotkeys(automap: CanvasLayer, menu: GameMenu) -> void:
	await _press(KEY_F6)
	_expect(automap.visible, "F6 öffnet die Automap")
	await _press(KEY_F6)
	_expect(not automap.visible, "F6 schließt die Automap")
	await _press(KEY_D, KEY_D, "", true)
	_expect(menu.visible, "Strg+D öffnet das Spielmenü (Disk-Optionen)")
	await _press(KEY_ESCAPE)
	_expect(not menu.visible, "Escape schließt es wieder")
	await _press(KEY_F10)
	_expect(get_tree().paused, "F10 hält das Spiel an")
	await _press(KEY_SPACE)
	await _frames(2)
	_expect(not get_tree().paused and InputManager.is_active(InputManager.Context.EXPLORATION),
			"eine Taste setzt es fort")
	await _press(KEY_F4)
	_expect(Ui.open_windows == 1, "F4 zeigt Datum und Uhrzeit")
	await _press(KEY_ESCAPE)
	await _frames(2)
	_expect(Ui.open_windows == 0, "Escape schließt die Anzeige")
	var members := GameState.active().members
	var first: Hero = members[0]
	var second: Hero = members[1]
	var hotkeys: Hotkeys = InputManager.get_node("Hotkeys")
	var others := members.slice(2)
	for hero: Hero in others:
		members.erase(hero)
	await hotkeys.swap_heroes()
	_expect(members[0] == second and members[1] == first, "F2 tauscht zwei Helden")
	await hotkeys.swap_heroes()
	members.append_array(others)


## Pfeil hoch gedrückt halten: die Gruppe geht Feld um Feld weiter, bis man loslässt
func _check_hold_to_walk() -> void:
	var player: Player = SceneRouter.current.get_node("Screen/View3D/Player")
	var map: MapLoader = SceneRouter.current.get_node("Screen/View3D/Map")
	for facing in 4:
		var free := 0
		var at := player.field
		while free < 4 and map.can_move(at, at + Player.DIRECTION_VECTOR[facing]):
			at += Player.DIRECTION_VECTOR[facing]
			free += 1
		if free >= 4:
			player.facing = facing
			player._set_transform_now()
			break
	var start := player.field
	Input.action_press("move_forward")
	await get_tree().create_timer(3 * (player.move_duration + player.repeat_delay)).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(player.move_duration + 0.1).timeout
	var walked := (player.field - start).abs()
	_expect(walked.x + walked.y >= 2, "Pfeil hoch gehalten: %d Felder" % (walked.x + walked.y))
	var stop := player.field
	await get_tree().create_timer(2 * (player.move_duration + player.repeat_delay)).timeout
	_expect(player.field == stop, "losgelassen: stehen geblieben")
	await _check_input_buffer(player)
	await _check_letters(player)


## W, A, S und D bewegen wie die Pfeile, aber nur in der 3D-Ansicht; Strg+D (Spielmenü) dreht nicht mit
func _check_letters(player: Player) -> void:
	var facing := player.facing
	var turn := func(key: Key) -> int:
		await _key(key)
		await get_tree().create_timer(player.turn_duration + 0.15).timeout
		return player.facing
	_expect(await turn.call(KEY_D) == posmod(facing + 1, 4) and await turn.call(KEY_A) == facing, "D dreht nach rechts, A zurück nach links")
	var start := player.field
	await _key(KEY_S)
	await get_tree().create_timer(player.move_duration + 0.15).timeout
	var back := player.field
	await _key(KEY_W)
	await get_tree().create_timer(player.move_duration + 0.15).timeout
	_expect(back != start and player.field == start, "S tritt zurück, W wieder vor")
	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	var input: LineEdit = DebugConsole.get_node("%Input")
	input.clear()
	for letter in "wasd":
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter)
	_expect(input.text == "wasd" and player.field == start and player.facing == facing, "in einem Eingabefeld sind es Buchstaben")
	input.clear()
	await _press(KEY_QUOTELEFT, KEY_ASCIICIRCUM)
	var menu: GameMenu = SceneRouter.get_tree().root.find_child("GameMenu", true, false)
	var control := InputEventKey.new()
	control.physical_keycode = KEY_CTRL
	control.keycode = KEY_CTRL
	control.pressed = true
	Input.parse_input_event(control)
	await _key(KEY_D, "", true)
	control = control.duplicate()
	control.pressed = false
	Input.parse_input_event(control)
	await _frames(2)
	_expect(menu.visible and player.facing == facing, "Strg+D öffnet das Spielmenü und dreht nicht")
	await _press(KEY_ESCAPE)
	# Tasten einer älteren Version: die Buchstaben kommen dazu, außer die Taste ist vergeben
	var bindings := KeyBindings.new()
	for action in KeyBindings.actions():
		bindings.set(action, bindings.default_keys(action))
	for action in ["move_forward", "move_back", "turn_left", "turn_right"]:
		bindings.set(action, bindings.default_keys(action).slice(0, 1))
	bindings.set("automap", PackedStringArray([bindings.default_keys("move_forward")[-1]]))
	bindings.add_letters()
	_expect(bindings.keys("move_forward").size() == 1 and bindings.keys("turn_left") == bindings.default_keys("turn_left"),
		"ältere Belegung: Buchstaben ergänzt, W bleibt bei der Automap")
	bindings.set("automap", bindings.default_keys("automap"))
	bindings.set("move_forward", bindings.default_keys("move_forward"))


## Zweiter Tastendruck während der Animation: wird gemerkt und danach ausgeführt
func _check_input_buffer(player: Player) -> void:
	var facing := player.facing
	await _tap("turn_right")
	await _tap("turn_left")
	await get_tree().create_timer(2 * player.turn_duration + 0.1).timeout
	_expect(player.facing == facing, "rechts, links während der Drehung: zurückgedreht")
	var start := player.field
	await _tap("move_back")
	await _tap("move_back")
	await get_tree().create_timer(2 * player.move_duration + 0.1).timeout
	var walked := (player.field - start).abs()
	_expect(walked.x + walked.y == 2, "zweimal zurück während des Schritts: %d Felder" % (walked.x + walked.y))


## Kurzer Tastendruck als Eingabeereignis (gepuffert bis zum nächsten Bild, wie vom Betriebssystem)
func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


## Taste druecken und loslassen (physische Taste, Tastencode und Zeichen wie vom Betriebssystem)
## Tastendruck wie vom Betriebssystem, der auch in `Input` ankommt (die Bewegung fragt dort nach)
func _key(physical: Key, character := "", ctrl := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = physical
		event.keycode = physical
		event.ctrl_pressed = ctrl
		event.unicode = character.unicode_at(0) if not character.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await _frames(2)


func _press(physical: Key, keycode := KEY_NONE, character := "", ctrl := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.ctrl_pressed = ctrl
		event.physical_keycode = physical
		event.keycode = keycode if keycode != KEY_NONE else physical
		event.unicode = character.unicode_at(0) if not character.is_empty() else 0
		event.pressed = pressed
		get_viewport().push_input(event)
		await _frames(2)


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
