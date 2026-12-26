extends Node
## Speichern und Laden im Kampf (29.11.2026, `FightSave`): Ein Ereignis (FN1-4, der Troll) beginnt Kampf 170. Ist ein
## Held am Zug, wird gespeichert; danach verändert, geladen – Runde, Held am Zug, Gegner-LE und -Feld stimmen wieder, die
## Fortsetzung des Ereignisses steht im Spielstand. Nach dem Sieg (Debug) läuft das Ereignis weiter und setzt seinen
## Merker. Dazu: Während eines Ereignisses lässt sich in der Erkundung nicht speichern. Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckFightSave.tscn

const NEEDS_RENDERING := true
const EVENTS := "res://data/dsa/events/dungeon_namenloser1.devt"
const EVENT := "final1.FN1-4"
const FLAG := &"final1_troll_defeated"
const SAVE := "kampf_pruefung"
const LOOP_EVENTS := "res://tests/data/fight_in_loop.devt"
const DIALOG_FILE := "res://tests/data/fight_in_dialog.dtlk"

var _errors := 0


## Prüfgespräch: im ersten Themenmenü das Stichwort „Kräuter“, danach Abbruch; merkt sich die Texte
class TopicUi extends EventUi:
	var menus := 0
	var texts: PackedStringArray = []

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		if options.is_empty():
			texts.append(text)
			return -1
		menus += 1
		if menus > 1:
			return -1
		for i in options.size():
			if str(options[i].get("text", "")) == NltTexts.topic_name(&"herbs"):
				return i
		return -1


class SilentUi extends EventUi:
	func show_text(_title: String, _text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		return -1 if options.is_empty() else 0


func _ready() -> void:
	# Gebaute Kämpfe (Stadtüberfall, Lagerkampf 171) bauen beim Laden aus ihrem Bauplan dasselbe Brett
	var plan := TownFight.plan(157, [{"monster": 89, "count": 3}], [4], 25)
	var rebuilt: FightScene = FightSave.scene_for({"plan": plan}).instantiate()
	_expect([rebuilt.get_node("%Enemies").get_child_count(), rebuilt.loot, rebuilt.money, rebuilt.get_meta(&"plan", {}).is_empty()]
		== [3, [4], 25, false], "gebauter Kampf aus dem Bauplan: drei Bettler, Beute, Geld, Bauplan wieder an der Szene")
	rebuilt.free()
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	SaveSerializer.directory_override = "user://test_saves"
	GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)
	var saved_speed := Settings.fight_speed
	Settings.fight_speed = Settings.Speed.TURBO
	GameState.world.set_flag(FLAG, 0)
	Ui.event_ui_override = SilentUi.new()
	# Ereignis starten (nicht abwarten: das Laden ersetzt den Kampf, die Fortsetzung übernimmt der Spielstand)
	var runner := EventRunner.new(load(EVENTS), EVENT)
	runner.run()
	var menu := main.find_child("GameMenu", true, false) as GameMenu
	_expect(InputManager.event_running() and not menu._can_save() or SceneRouter.current_mode == &"fight",
		"Während eines Ereignisses in der Erkundung kein Speichern")
	var screen := await _wait_for_turn()
	_expect(screen != null, "Kampf 170, ein Held ist am Zug")
	if screen == null:
		_finish(saved_speed)
		return
	var troll := screen.battlefield.get_node("%Enemies").get_child(0) as FightEnemy
	troll.life = maxi(troll.life - 3, 1)
	var before := [screen.round_number, screen.active_slot.slot, troll.life, troll.cell, screen.bp_left]
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "im Kampf gespeichert, Held am Zug")
	troll.life = 1
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Kampf geladen")
	screen = await _wait_for_turn()
	var after := []
	if screen != null:
		var loaded_troll := screen.battlefield.get_node("%Enemies").get_child(0) as FightEnemy
		after = [screen.round_number, screen.active_slot.slot, loaded_troll.life, loaded_troll.cell, screen.bp_left]
	_expect(after == before, "nach dem Laden: Runde, Held am Zug, Troll-LE und -Feld, BP (%s, gespeichert %s)" % [after, before])
	_expect(SceneRouter.fight_continuation.get("event") == EVENT, "Fortsetzung des Ereignisses im Spielstand")
	if screen != null:
		screen.debug_win()
	for i in 4000:
		if SceneRouter.current_mode == &"exploration" and GameState.world.flag(FLAG) != 0:
			break
		await get_tree().process_frame
	_expect(SceneRouter.current_mode == &"exploration" and GameState.world.flag(FLAG) == 1 and not InputManager.event_running(),
		"nach dem Sieg zurück in die Erkundung, das Ereignis setzt seinen Merker, keine Sperre mehr")
	await _check_loop(menu)
	await _check_dialog(menu)
	await _check_dragon(menu)
	await _check_fire_demon(menu)
	_finish(saved_speed)


## Kampf in einer Schleife „für jeden Helden“ in einem angesprungenen Unterereignis (Prüfereignis tests/data): im ersten
## Kampf gespeichert und geladen – danach läuft die Schleife mit den übrigen Helden weiter, zuletzt das äußere Ereignis
func _check_loop(menu: GameMenu) -> void:
	print("Kampf in einer Schleife")
	var world := GameState.world
	world.set_flag(&"test_fight_loop_wins", 0)
	world.set_flag(&"test_fight_loop_done", 0)
	var heroes := GameState.active_heroes().size()
	EventRunner.new(load(LOOP_EVENTS), "test.Aussen").run()
	var screen := await _wait_for_turn()
	_expect(screen != null and menu._can_save() and SaveSerializer.save(SAVE) == OK, "Schleife: im ersten Kampf gespeichert")
	var frames: Array = SceneRouter.fight_continuation.get("frames", [])
	_expect(frames.map(func(frame: Dictionary) -> String: return str(frame.get("type"))) == ["call", "each_hero"]
		and (frames[1].get("left", []) as Array).size() == heroes - 1,
		"Rahmen: Unterereignis, Schleife mit %d übrigen Helden (%s)" % [heroes - 1, frames])
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Schleife: geladen")
	for fight in heroes:
		screen = await _wait_for_turn()
		if screen == null:
			break
		screen.debug_win()
	for i in 4000:
			if SceneRouter.current_mode != &"fight":
				break
			await get_tree().process_frame
	for i in 4000:
		if world.flag(&"test_fight_loop_done") != 0:
			break
		await get_tree().process_frame
	_expect([world.flag(&"test_fight_loop_wins"), world.flag(&"test_fight_loop_done"), InputManager.event_running()]
		== [heroes, 1, false], "Schleife: %d Siege, das äußere Ereignis endet, keine Sperre (%s)"
		% [heroes, [world.flag(&"test_fight_loop_wins"), world.flag(&"test_fight_loop_done")]])


## Kampf aus einem Gespräch (Prüfgespräch tests/data, Antwort auf ein Stichwort): gespeichert, geladen, gewonnen – danach
## läuft die Antwort zu Ende, das Gespräch geht mit dem Themenmenü weiter und endet beim Abbruch
func _check_dialog(menu: GameMenu) -> void:
	print("Kampf aus einem Gespräch")
	var world := GameState.world
	world.set_flag(&"test_dialog_fight_wins", 0)
	var topic_ui := TopicUi.new()
	Ui.event_ui_override = topic_ui
	DialogRunner.new(load(DIALOG_FILE), "test.Gespraech").run()
	var screen := await _wait_for_turn()
	_expect(screen != null and menu._can_save() and SaveSerializer.save(SAVE) == OK, "Gespräch: im Kampf gespeichert")
	var state: Dictionary = SceneRouter.fight_continuation.get("dialog", {})
	_expect(state.get("phase") == "topic" and state.get("asked") == ["herbs"],
		"Gespräch im Spielstand: Abschnitt „Antwort“, gefragt „Kräuter“ (%s)" % [state])
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Gespräch: geladen")
	screen = await _wait_for_turn()
	if screen != null:
		screen.debug_win()
	for i in 4000:
		if world.flag(&"test_dialog_fight_wins") != 0 and topic_ui.menus >= 2:
			break
		await get_tree().process_frame
	await _frames(5)
	_expect([world.flag(&"test_dialog_fight_wins"), topic_ui.menus, "Gut gekämpft" in "
".join(topic_ui.texts)]
		== [1, 2, true] and Ui.open_windows == 0,
		"Gespräch: nach dem Sieg Rest der Antwort, wieder das Themenmenü, Ende ohne offenes Fenster (%s, %d Menüs)"
		% [world.flag(&"test_dialog_fight_wins"), topic_ui.menus])
	Ui.event_ui_override = SilentUi.new()


## Drache (Sonderkampf 1171): speichern, wenn ein Held am Zug ist; nach dem Laden kein neuer Auftritt, Halsstellung und
## gesprochene Sätze wie gespeichert
func _check_dragon(menu: GameMenu) -> void:
	print("Drache")
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)
	SceneRouter.fight(1171, {"skip_dragon_intro": true})
	var screen: FightScreen = null
	for i in 4000:
		screen = SceneRouter.current as FightScreen
		if screen != null and screen.dragon != null:
			screen.dragon.time_scale = 40.0
			screen.dragon.subtitle = func(_text: String) -> void: pass
			break
		await get_tree().process_frame
	screen = await _wait_for_turn()
	_expect(screen != null and screen.dragon != null and menu._can_save(), "Drache: ein Held ist am Zug, speichern geht")
	if screen == null or screen.dragon == null:
		return
	var before := [screen.dragon.pose, screen.dragon.lines_shown.duplicate(), screen.round_number, screen.active_slot.slot]
	_expect(SaveSerializer.save(SAVE) == OK, "Drache: gespeichert")
	screen.dragon.pose = 0
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Drache: geladen")
	screen = await _wait_for_turn()
	var after := [screen.dragon.pose, screen.dragon.lines_shown, screen.round_number, screen.active_slot.slot] 		if screen != null and screen.dragon != null else []
	_expect(after == before, "Drache nach dem Laden: Halsstellung, Sätze, Runde, Held am Zug (%s, gespeichert %s)" % [after, before])
	if screen != null:
		screen.debug_win()


## Feuerdämon (Sonderkampf 1173, Szene mit Fenstern): nach der ersten Antwort im Fenster der zweiten Frage gespeichert,
## geladen – wieder die zweite Frage, die erste Antwort zählt; mit zwei weiteren milden Worten Sieg
func _check_fire_demon(menu: GameMenu) -> void:
	print("Feuerdämon")
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)
	for hero in GameState.active_heroes():
		hero.life = hero.max_life
	SceneRouter.fight(1173)
	var words := ["Hilfe", "Schutz", "Leben"]
	var asked := 0
	var saved := {}
	for i in 200:
		var window := await _next_window()
		var screen := SceneRouter.current as FightScreen
		if window == null or screen == null or screen.fire_demon == null:
			break
		if not window._entry.visible:
			window._done.emit(-1)
			continue
		if asked == 1 and saved.is_empty():
			saved = screen.fire_demon.save_state()
			_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "Feuerdämon: in der zweiten Frage gespeichert")
			_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Feuerdämon: geladen")
			window = await _next_window()
			screen = SceneRouter.current as FightScreen
			var state: Dictionary = screen.fire_demon.save_state() if screen != null and screen.fire_demon != null else {}
			_expect(window != null and window._entry.visible and state == saved,
				"Feuerdämon nach dem Laden: wieder die zweite Frage, erste Antwort gezählt (%s, gespeichert %s)" % [state, saved])
			if window == null:
				break
		window._done.emit(words[asked])
		asked += 1
	for i in 4000:
		if SceneRouter.current_mode == &"exploration":
			break
		await get_tree().process_frame
	_expect(SceneRouter.current_mode == &"exploration" and asked == 3
		and GameState.active_heroes().all(func(hero: Hero) -> bool: return hero.life > 0),
		"Feuerdämon: dreimal gefragt, Sieg, zurück in der Erkundung")


## Das nächste offene Ereignisfenster (null nach etwa 20 s ohne Fenster)
func _next_window() -> EventWindow:
	for i in 1200:
		for child in Ui.get_children():
			if child is EventWindow and not child.is_queued_for_deletion() and child._waiting:
				return child
		await get_tree().process_frame
	return null


func _finish(saved_speed: Variant) -> void:
	Settings.fight_speed = saved_speed
	Ui.event_ui_override = null
	SaveSerializer.delete(SaveSerializer.file_for(SAVE))
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Bis der Kampf läuft und ein Held am Zug ist (höchstens etwa 60 s)
func _wait_for_turn() -> FightScreen:
	for i in 3600:
		var screen := SceneRouter.current as FightScreen
		if screen != null and screen.can_save():
			return screen
		await get_tree().process_frame
	return null


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
