extends Node
## Zufallslauf über die Fenster: drückt mit festem Seed zufällig Tasten und klickt Knöpfe und Bildpunkte im echten Spiel
## (Erkundung, Inventar, Tagebuch, Automap, Spielmenü, Listen, Rückfragen) und prüft nach jedem Schritt Regeln, die immer
## gelten müssen, gleich welches Fenster offen ist:
## - Liegt ein modales Fenster offen, erreicht die Maus an jedem Punkt des Bildschirms nur dieses eine Fenster.
## - Die Pfeiltasten bewegen die Gruppe nur in der Erkundung.
## - Das Spiel hält seine Zustandsregeln ein (`StateAudit`).
## - Mit Esc und Rechtsklick kommt man immer wieder in die Erkundung zurück (keine Sackgasse).
##
## Nur über `python tools/bot.py --fenster` starten: Der Lauf speichert und löscht auch Spielstände und braucht deshalb einen
## eigenen Benutzerordner.
##     … -- --seed=3 --steps=300 [--map=GASHOK] [--echo] [--impatient] [--place=building|town_camp|dungeon_camp|wild_camp|travel]
##
## `--impatient`: ungeduldig wie ein Spieler, der nicht wartet – Doppel- und Dreifachklicks auf denselben Knopf, zwei Knöpfe
## oder Klick und Taste im selben Bild, Tastenstöße. `--place`: wo der Lauf beginnt und wohin er immer wieder zurückkehrt
## (`building`: reihum in die Gebäude der Karte). Nimmt die Gruppe ohne Ereignis Geld oder Gegenstände ein, steht das als
## „ZUWACHS“ in der Ausgabe (kein Fehler, zum Nachsehen: Verkauf und Beute dürfen das).

const STEP := 24
const MOVES: Array[StringName] = [&"ui_up", &"ui_left", &"ui_right", &"ui_down"]
## Beenden und Update-Seite bleiben zu
const FORBIDDEN: PackedStringArray = ["beenden", "Update", "Herunterladen"]
const WAY_BACK := 16
## Spielmodi ohne Fenster darüber
const HOME: Array[InputManager.Context] = [InputManager.Context.EXPLORATION, InputManager.Context.CAMP,
	InputManager.Context.TRAVEL, InputManager.Context.BUILDING]

var errors := 0
var _rng := RandomNumberGenerator.new()
var _main: Node
var _history: PackedStringArray = []
var _echo := false
var _seen := {}
var _impatient := false
var _place := ""
var _map := ""
## Geld und Zahl der Gegenstände nach dem letzten Schritt
var _wealth := Vector2i.ZERO


func _ready() -> void:
	if not OS.get_user_data_dir().contains("bot_"):
		print("FEHLER nur mit eigenem Benutzerordner (python tools/bot.py --fenster)")
		get_tree().quit(1)
		return
	var steps := 200
	var map := "KVIRASIM"
	_rng.seed = 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_rng.seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--steps="):
			steps = int(arg.trim_prefix("--steps="))
		elif arg.begins_with("--map="):
			map = arg.trim_prefix("--map=")
		elif arg == "--echo":
			_echo = true
		elif arg == "--impatient":
			_impatient = true
		elif arg.begins_with("--place="):
			_place = arg.trim_prefix("--place=")
	_map = map
	Settings.persist = false
	GameState.new_game()
	World.clock.reset()
	GameState.fill_demo_group()
	GameState.world.game_started = true
	_main = load("res://main/Main.tscn").instantiate()
	add_child(_main)
	await _frames(20)
	var info := MapLoader.info(map)
	SceneRouter.change_mode(&"exploration", {"map": map, "field": info.start_field, "facing": info.start_facing})
	await _frames(20)
	await _go_to_place()
	var audit := StateAudit.new()
	_wealth = _count_wealth()
	for i in steps:
		if _impatient and _rng.randi_range(0, 1) == 0:
			await _impatient_step()
		else:
			await _random_step()
		_report_gain()
		_restore_keys()
		var last := " | ".join(_history.slice(-8))
		if last.contains("quick_load") or last.contains("SlotsPanel") or _in_new_game():
			audit.restart_clock()   # ein geladener Stand darf älter sein
		_windows_exclusive()
		for problem in audit.check():
			_fault("Zustand: " + problem)
		if i % 20 == 19:
			await _way_back()
			await _go_to_place()
			_wealth = _count_wealth()
		if errors >= 10:
			break
	await _way_back()
	print("Gesehen: %s" % ", ".join(PackedStringArray(_seen.keys())))
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _random_step() -> void:
	match _rng.randi_range(0, 9):
		0, 1:
			var action: StringName = InputManager.ACTIONS[_rng.randi_range(0, InputManager.ACTIONS.size() - 2)]   # ohne `quit_game`
			_note("Taste " + action)
			await _key(action)
		2:
			await _move_key()
		3:
			_note("Rechtsklick")
			await _click(Vector2(_rng.randi_range(0, 639), _rng.randi_range(0, 359)), MOUSE_BUTTON_RIGHT)
		4:
			_note("Esc")
			await _key(&"ui_cancel")
		5, 6:
			await _click_if_allowed(Vector2(_rng.randi_range(0, 639), _rng.randi_range(0, 359)), "Bildpunkt")
		_:
			var buttons := _buttons()
			if not buttons.is_empty():
				var button := buttons[_rng.randi_range(0, buttons.size() - 1)]
				await _click_if_allowed(button.get_global_rect().get_center(), "Knopf")
	await _frames(4)


## In den Optionen umgelegte Tasten zurück auf die Voreinstellung: Mit Esc auf „Schnellladen“ führt Esc nirgends mehr hinaus
func _restore_keys() -> void:
	if not Settings.key_bindings.live:
		return
	for action in KeyBindings.actions():
		if Settings.key_bindings.keys(action) != KeyBindings.default_keys(action):
			Settings.key_bindings.set(action, KeyBindings.default_keys(action))


## Mehrere Eingaben, ohne dass das Spiel dazwischen zur Ruhe kommt
func _impatient_step() -> void:
	var buttons := _buttons()
	var kind := _rng.randi_range(0, 4) if not buttons.is_empty() else 4
	match kind:
		0, 1:   # derselbe Knopf zwei- bis dreimal
			var point := buttons[_rng.randi_range(0, buttons.size() - 1)].get_global_rect().get_center()
			for i in kind + 2:
				_click_now(point, "Knopf, %d. Klick" % (i + 1))
				if _rng.randi_range(0, 1) == 0:
					await _frames(1)
		2:   # zwei Knöpfe im selben Bild
			for i in 2:
				_click_now(buttons[_rng.randi_range(0, buttons.size() - 1)].get_global_rect().get_center(), "Knopf zugleich")
		3:   # Klick und Taste im selben Bild
			_click_now(buttons[_rng.randi_range(0, buttons.size() - 1)].get_global_rect().get_center(), "Knopf mit Taste")
			_key_now(InputManager.ACTIONS[_rng.randi_range(0, InputManager.ACTIONS.size() - 2)])
		_:   # Tastenstoß
			for i in _rng.randi_range(2, 4):
				_key_now([&"ui_cancel", InputManager.ACTIONS[_rng.randi_range(0, InputManager.ACTIONS.size() - 2)]][_rng.randi_range(0, 1)])
	await _frames(8)


func _click_now(point: Vector2, kind: String) -> void:
	if _allowed(point):
		_note("%s %s %s" % [kind, point, _name_of(get_viewport().gui_get_hovered_control())])
		for pressed: bool in [true, false]:
			_push_click(point, MOUSE_BUTTON_LEFT, pressed)


func _key_now(action: StringName) -> void:
	_note("Tastenstoß " + action)
	for pressed: bool in [true, false]:
		_push_key(action, pressed)


## An den Ort des Laufs zurück; bei `building` ins nächste Gebäude der Karte
func _go_to_place() -> void:
	if _place.is_empty() or InputManager.event_running() or Ui.open_windows > 0 or _in_new_game():
		return
	var party := GameState.active()
	match _place:
		"building":
			var screen := BuildingScreen.current_screen()
			if screen != null and screen.visible:
				screen.leave()
				await _frames(4)
			if SceneRouter.current_mode != &"exploration" or party.map != _map:
				var info := MapLoader.info(_map)
				SceneRouter.change_mode(&"exploration", {"map": _map, "field": info.start_field, "facing": info.start_facing})
				await _frames(20)
			World.clock.advance(posmod(_rng.randi_range(9, 21) * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS))
			await _way_back()
			screen = _main.find_child("BuildingScreen", true, false) as BuildingScreen
			var loader := _main.find_child("Map", true, false) as MapLoader
			var entrances := loader.entrances().filter(func(entrance: BuildingEntrance) -> bool:
				return entrance.building_type != BuildingEntrance.Type.SIGNPOST) if loader != null else []
			if entrances.is_empty() or screen == null:
				print("FEHLER keine Gebäude auf %s gefunden" % _map)
				return
			var entrance: BuildingEntrance = entrances[_rng.randi_range(0, entrances.size() - 1)]
			_note("betritt %s" % BuildingEntrance.Type.find_key(entrance.building_type))
			screen.enter_entrance(entrance)
		"town_camp", "dungeon_camp", "wild_camp":
			if SceneRouter.current_mode != &"camp":
				var kinds := {"town_camp": CampMode.Kind.TOWN, "dungeon_camp": CampMode.Kind.DUNGEON, "wild_camp": CampMode.Kind.WILD}
				if _place == "wild_camp":
					SceneRouter.change_mode(&"travel", {"junction": 92})
					await _frames(20)
				SceneRouter.change_mode(&"camp", {"kind": kinds[_place], "new": true})
		"travel":
			if SceneRouter.current_mode != &"travel":
				SceneRouter.change_mode(&"travel", {"junction": 92})
	await _frames(20)
	_note("Ort: %s" % SceneRouter.current_mode)


func _count_wealth() -> Vector2i:
	var items := 0
	for hero: Hero in GameState.active_heroes():
		for slot_name: String in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null:
				items += hero.count_at(slot_name) if item.stackable else 1
	return Vector2i(GameState.active().money_heller, items)


func _report_gain() -> void:
	var now := _count_wealth()
	# Laden holt zurück, was seit dem Speichern verbraucht wurde
	var loaded := Array(_history.slice(-8)).any(func(line: String) -> bool: return line.contains("quick_load") or line.contains("SlotsPanel"))
	if not loaded and (now.x > _wealth.x or now.y > _wealth.y):
		print("ZUWACHS Heller %d → %d, Gegenstände %d → %d: %s" % [_wealth.x, now.x, _wealth.y, now.y, " | ".join(_history.slice(-4))])
	_wealth = now


## Sichtbare Knöpfe des Bildschirms
func _buttons() -> Array[BaseButton]:
	var found: Array[BaseButton] = []
	for node: BaseButton in get_tree().root.find_children("*", "BaseButton", true, false):
		if node.is_visible_in_tree() and not node.disabled and Rect2(0, 0, 640, 360).has_point(node.get_global_rect().get_center()):
			found.append(node)
	return found


func _click_if_allowed(point: Vector2, kind: String) -> void:
	if not _allowed(point):
		return
	_note("%s %s %s" % [kind, point, _name_of(get_viewport().gui_get_hovered_control())])
	await _click(point, MOUSE_BUTTON_LEFT)


## Führt der Klick nicht aus dem Spiel oder ins Netz?
func _allowed(point: Vector2) -> bool:
	_move(point)
	var hovered := get_viewport().gui_get_hovered_control()
	var node: Node = hovered
	while node != null:
		var text := str(node.get("text")) if "text" in node else ""
		if node is UpdateWindow or Array(FORBIDDEN).any(func(word: String) -> bool: return text.containsn(word)):
			return false
		node = node.get_parent()
	return true


func _move_key() -> void:
	var party := GameState.active()
	var before := [party.map, party.field, party.facing]
	var free := InputManager.is_active(InputManager.Context.EXPLORATION)
	var context_before := InputManager.context()
	var event_before := InputManager.event_running()
	var windows_before := _open_windows()
	var action := MOVES[_rng.randi_range(0, MOVES.size() - 1)]
	_note("Pfeil " + action)
	await _key(action)
	await _frames(4)
	if not free and before != [party.map, party.field, party.facing]:
		_fault("Pfeiltaste bewegt die Gruppe, obwohl %s offen war (Ereignis %s, Fenster: %s): %s → %s" % [
			InputManager.Context.keys()[context_before], event_before, windows_before, before, [party.map, party.field, party.facing]])


## Bei offenem modalem Fenster darf die Maus überall nur ein Fenster erreichen
func _windows_exclusive() -> void:
	_seen[InputManager.Context.keys()[InputManager.context()]] = true
	var windows := get_tree().get_nodes_in_group(ModalShield.GROUP).filter(func(window: Node) -> bool:
		return not window.is_queued_for_deletion() and (window as Control).is_visible_in_tree() and not InputManager.under_menu(window))
	if windows.is_empty():
		return
	for window: Node in windows:
		_seen[_name_of(window)] = true
	var hit := {}
	var outside := ""
	for y in range(2, 360, STEP):
		for x in range(2, 640, STEP):
			_move(Vector2(x, y))
			var hovered := get_viewport().gui_get_hovered_control()
			if hovered == null or hovered.is_in_group(ModalShield.PASS_GROUP) or hovered.is_in_group(InputManager.COVERS) \
					or InputManager.is_ancestor_of(hovered):   # Pause
				continue
			var owners := windows.filter(func(window: Node) -> bool: return window == hovered or window.is_ancestor_of(hovered))
			hit["außerhalb: " + _name_of(_window_root(hovered)) if owners.is_empty() else _name_of(owners.back())] = Vector2(x, y)
			if owners.is_empty():
				outside = str(hovered.get_path())
	if hit.size() > 1:
		_fault("mehrere Fenster reagieren: %s %s" % [hit, outside])
	elif hit.size() == 1 and str(hit.keys()[0]).begins_with("außerhalb: Check"):
		_fault("modales Fenster offen, aber es reagiert %s" % hit)


## Esc, Rechtsklick und zur Not der erste Knopf führen aus jedem Fenster
func _way_back() -> void:
	for i in WAY_BACK:
		if InputManager.context() in HOME and Ui.open_windows == 0 and not InputManager.event_running():
			return
		# selten: ein Rechtsklick öffnet auf Karte, Tagebuch und Lager schon das nächste Menü
		if i % 4 < 3:
			await _key(&"ui_cancel")
		else:
			await _click(Vector2(2, 2), MOUSE_BUTTON_RIGHT)
		await _frames(6)
	if _in_new_game():
		_note("im neuen Spiel")
		return
	_fault("kein Weg zurück in die Erkundung: Kontext %s, %d Fenster, Ereignis %s, Modus %s; offen: %s" % [
		InputManager.Context.keys()[InputManager.context()], Ui.open_windows, InputManager.event_running(), SceneRouter.current_mode,
		_open_windows()])
	# damit der Lauf weitergeht: über einen Knopf (Pflichtwahl eines Ereignisses)
	for i in WAY_BACK:
		var buttons := _buttons()
		if InputManager.context() in HOME or buttons.is_empty():
			return
		await _click_if_allowed(buttons.back().get_global_rect().get_center(), "Ausweg")
		await _frames(6)


## Oberster Knoten des Fensters in `Ui` (eigene Bildschirme wie „Voraussetzungen“ sind ohne Schild modal), sonst der Knoten selbst
func _window_root(node: Node) -> Node:
	var root := node
	while root.get_parent() != null and root.get_parent() != Ui:
		root = root.get_parent()
	return root if root.get_parent() == Ui else node


## Neues Spiel: Erschaffung und Startbildschirm fragen bei Esc nach und bleiben offen
func _in_new_game() -> bool:
	return Ui.get_children().any(func(node: Node) -> bool: return node.name.contains("CharacterGeneration") or node.name.contains("NewGameSetup"))


func _open_windows() -> String:
	return ", ".join(PackedStringArray(Ui.get_children().filter(func(node: Node) -> bool:
		return node is CanvasItem and node.is_visible_in_tree()).map(func(node: Node) -> String:
			var labels := node.find_children("*", "Label", true, false) + node.find_children("*", "RichTextLabel", true, false)
			return "%s „%s“" % [_name_of(node), "" if labels.is_empty() else str(labels[0].text).left(60)])))


func _name_of(node: Node) -> String:
	return "nichts" if node == null else str(node.get_path()).trim_prefix("/root/").right(70)


func _note(text: String) -> void:
	_history.append(text)
	if _echo:
		print("  · %s  [%s]" % [text, InputManager.Context.keys()[InputManager.context()]])


func _fault(text: String) -> void:
	errors += 1
	print("FEHLER %s\n       zuletzt: %s" % [text, " | ".join(_history.slice(-8))])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Taste wie von der Tastatur (Esc löst zugleich `ui_cancel` und `game_menu` aus, deshalb Taste und physische Taste)
func _key(action: StringName) -> void:
	for pressed: bool in [true, false]:
		_push_key(action, pressed)
		await _frames(2)


func _push_key(action: StringName, pressed: bool) -> void:
	var events := InputMap.action_get_events(action).filter(func(event: InputEvent) -> bool: return event is InputEventKey)
	if events.is_empty():
		return
	var source := events[0] as InputEventKey
	var event := source.duplicate() as InputEventKey
	event.keycode = source.keycode if source.keycode != KEY_NONE else source.physical_keycode
	event.physical_keycode = source.physical_keycode if source.physical_keycode != KEY_NONE else source.keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _move(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion, true)


func _click(point: Vector2, button: MouseButton) -> void:
	_move(point)
	for pressed: bool in [true, false]:
		_push_click(point, button, pressed)
		await _frames(1)


func _push_click(point: Vector2, button: MouseButton, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = pressed
	click.position = point
	click.global_position = point
	get_viewport().push_input(click, true)
