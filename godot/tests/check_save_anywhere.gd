extends Node
## Speichern an jeder Stelle (29.11.2026): in einem Ereignisfenster (Speicherpunkt am Beginn des Knotens, `EventRunner`).
## Prüfereignis tests/data/save_in_event.devt: Wirkung (LE −3), Fenster 1, Zähler, Fenster 2, Merker. Gespeichert im
## Fenster 1, weitergespielt bis zum Ende, geladen: wieder Fenster 1, Zähler 0, Merker aus, LE wie nach der Wirkung (nicht
## doppelt); danach läuft das Ereignis zu Ende. Dazu mit echtem Fenster: F7 öffnet das Spielmenü über dem Ereignisfenster
## (Speichern frei), ein Klick aufs Fenster unter dem Menü schaltet es nicht weiter. Gespräch aus einem Ereignis
## (lowangen.LW8-8 → Dialogbaum LOW49): in der zweiten Antwortauswahl gespeichert, geladen – wieder die Auswahl, danach
## enden Gespräch und Ereignis. Gespräch mit Stichwörtern (KVIR01): im zweiten Themenmenü gespeichert, geladen – wieder
## das Themenmenü mit demselben Ärger und denselben gefragten Themen. Gebäude (Kvirasim): Taverne „Liebliche Au“ mit Bier
## an der Theke gespeichert, bezahlt und gegangen, geladen – wieder in der Taverne, Platz und Zeche wie gespeichert; mit
## offener Getränkeliste nicht speicherbar; Wirtsgespräch im Themenmenü gespeichert, geladen, beendet – danach 30 Minuten
## später wieder im Menü der Taverne; im Laden mit offenem Ladenbildschirm gespeichert, geladen – im Laden, ohne Geschäft.
## Modus „Gebäude“ (Herberge Wegrast eines Dorfs an der Reise): gespeichert, geladen – wieder im Modus „Gebäude“ mit
## Rückweg auf die Reise. Reise: Ereignis an Kreuzung 92 mit vorgemerktem Weg der Umkehr, im Fenster gespeichert, geladen –
## der Weg ist wieder vorgemerkt, die Reise steht, bis Ereignis und Ankunft durch sind. Lager (Wildnis): ruhendes Menü
## speicherbar; Nachtereignis im Fenster gespeichert, geladen – danach der Rest der Nacht bis zum Aufwachen und weiter auf
## die Reise. Echtes Rendering (Hauptszene).
## Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckSaveAnywhere.tscn

const NEEDS_RENDERING := true
const EVENTS := "res://tests/data/save_in_event.devt"
const SAVE := "speichern_pruefung"

var _errors := 0


## Fenster, die warten, bis die Prüfung weitergibt (`release`)
class WaitingUi extends EventUi:
	signal released
	var texts: PackedStringArray = []

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		texts.append(text)
		InputManager.push_context(InputManager.Context.POPUP)
		await released
		InputManager.pop_context(InputManager.Context.POPUP)
		return -1 if options.is_empty() else 0


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	SaveSerializer.directory_override = "user://test_saves"
	GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)
	var world := GameState.world
	world.set_flag(&"test_event_steps", 0)
	world.set_flag(&"test_event_done", 0)
	var hero: Hero = GameState.active_heroes()[0]
	hero.life = hero.max_life
	var life_start := hero.life
	var ui := WaitingUi.new()
	Ui.event_ui_override = ui
	EventRunner.new(load(EVENTS), "test.Speichern").run()
	await _until(func() -> bool: return ui.texts.size() == 1)
	var menu := main.find_child("GameMenu", true, false) as GameMenu
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "im Fenster 1 gespeichert")
	ui.released.emit()
	await _until(func() -> bool: return ui.texts.size() == 2)
	ui.released.emit()
	await _until(func() -> bool: return not InputManager.event_running())
	_expect([world.flag(&"test_event_steps"), world.flag(&"test_event_done"), hero.life] == [1, 1, life_start - 3],
		"zu Ende gespielt: Zähler 1, Merker an, LE −3")
	ui.texts.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "geladen")
	await _until(func() -> bool: return ui.texts.size() == 1)
	var loaded_hero: Hero = GameState.active_heroes()[0]
	_expect([ui.texts[0] if ui.texts.size() > 0 else "", world.flag(&"test_event_steps"), world.flag(&"test_event_done"),
		loaded_hero.life, InputManager.event_running()] == ["Erstes Fenster", 0, 0, life_start - 3, true],
		"nach dem Laden wieder Fenster 1: Zähler 0, Merker aus, LE −3 (nicht doppelt), Ereignis läuft (%s)"
		% [[world.flag(&"test_event_steps"), loaded_hero.life]])
	ui.released.emit()
	await _until(func() -> bool: return ui.texts.size() == 2)
	ui.released.emit()
	await _until(func() -> bool: return not InputManager.event_running())
	_expect([world.flag(&"test_event_steps"), world.flag(&"test_event_done"), loaded_hero.life] == [1, 1, life_start - 3],
		"nach dem Laden zu Ende: Zähler 1, Merker an, LE −3")
	await _check_menu_over_window(main.find_child("GameMenu", true, false) as GameMenu)
	await _check_dialog_in_event(main.find_child("GameMenu", true, false) as GameMenu)
	await _check_topic_dialog(main.find_child("GameMenu", true, false) as GameMenu)
	await _check_buildings(main.find_child("GameMenu", true, false) as GameMenu)
	await _check_travel(main.find_child("GameMenu", true, false) as GameMenu)
	await _check_camp(main.find_child("GameMenu", true, false) as GameMenu)
	_finish()


## Gesprächsfenster (Prüf-Oberfläche): merkt Texte und Menüs, wartet auf `released` mit der Wahl (−1 = letzte)
class DialogWaitUi extends EventUi:
	signal released(choice: int)
	var shown: PackedStringArray = []
	var waiting := false

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, cancelable: bool) -> int:
		shown.append(text if options.is_empty() else "MENU:%d" % options.size())
		InputManager.push_context(InputManager.Context.POPUP)
		waiting = true
		var choice: int = await released
		waiting = false
		InputManager.pop_context(InputManager.Context.POPUP)
		if options.is_empty() or choice < 0 and cancelable:
			return -1
		return options.size() - 1 if choice < 0 else choice


## Gespräch LOW49 aus dem Ereignis lowangen.LW8-8 (Knoten `dialog`): verschachtelte Läufer
func _check_dialog_in_event(menu: GameMenu) -> void:
	print("Gespräch aus einem Ereignis")
	var ui := DialogWaitUi.new()
	Ui.event_ui_override = ui
	EventRunner.new(load("res://data/dsa/events/stadt_lowangen.devt"), "lowangen.LW8-8").run()
	await _to_menu(ui)
	ui.released.emit(0)   # das erste Stichwort
	await _frames(3)
	await _to_menu(ui)
	var dialog: DialogRunner = EventRunner._active[-1] if EventRunner._active.size() == 2 else null
	var anger := dialog.anger if dialog != null else -1
	_expect(dialog != null and menu._can_save() and SaveSerializer.save(SAVE) == OK,
		"Gespräch im Ereignis: in der zweiten Antwortauswahl des Dialogbaums gespeichert")
	await _talk_to_end(ui)
	ui.shown.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Gespräch im Ereignis: geladen")
	await _until(func() -> bool: return ui.waiting)
	dialog = EventRunner._active[-1] if EventRunner._active.size() == 1 and EventRunner._active[-1] is DialogRunner else null
	_expect(ui.shown.size() == 1 and ui.shown[0].begins_with("MENU") and dialog is DialogRunner and dialog.anger == anger,
		"nach dem Laden wieder die Antwortauswahl (%s)" % [ui.shown])
	await _talk_to_end(ui)
	_expect(not InputManager.event_running() and EventRunner._active.is_empty() and InputManager.event_lock == 0,
		"Gespräch und danach das Ereignis zu Ende, keine Sperre (%d Läufer, Sperre %d)"
		% [EventRunner._active.size(), InputManager.event_lock])
	Ui.event_ui_override = null


## Gespräch mit Stichwörtern ohne Ereignis (KVIR01): ein Stichwort, im zweiten Themenmenü speichern und laden
func _check_topic_dialog(menu: GameMenu) -> void:
	print("Gespräch mit Stichwörtern")
	GameState.world.dialog_anger.clear()
	var ui := DialogWaitUi.new()
	Ui.event_ui_override = ui
	DialogRunner.start_dialog("kvirasim.KVIR01")
	await _to_menu(ui)
	ui.released.emit(0)
	await _frames(3)
	await _to_menu(ui)
	var dialog: DialogRunner = EventRunner._active[-1] if EventRunner._active.size() == 1 else null
	var before := [dialog.anger, dialog.asked.duplicate()] if dialog != null else []
	_expect(dialog != null and dialog.anger > 0 and menu._can_save() and SaveSerializer.save(SAVE) == OK,
		"Stichwörter: im zweiten Themenmenü gespeichert (%s)" % [before])
	await _talk_to_end(ui)
	ui.shown.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Stichwörter: geladen")
	await _until(func() -> bool: return ui.waiting)
	dialog = EventRunner._active[-1] if EventRunner._active.size() == 1 and EventRunner._active[-1] is DialogRunner else null
	var after := [dialog.anger, dialog.asked] if dialog != null else []
	_expect(ui.shown.size() == 1 and ui.shown[0].begins_with("MENU") and after == before,
		"Stichwörter nach dem Laden: Themenmenü, Ärger und gefragte Themen wie gespeichert (%s, gespeichert %s)" % [after, before])
	await _talk_to_end(ui)
	_expect(not InputManager.event_running() and EventRunner._active.is_empty(), "Stichwörter: Gespräch zu Ende, keine Sperre")
	Ui.event_ui_override = null


## Gebäude in Kvirasim: Taverne (Besuch, Wirtsgespräch), Laden (Geschäft verworfen)
func _check_buildings(menu: GameMenu) -> void:
	print("Gebäude")
	TavernService.door_wait = false
	GameState.world.dialog_anger.clear()
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM", "field": Vector2i(11, 9), "facing": 3})
	await _frames(10)
	_set_hour(20)
	var world := SceneRouter.current as ExplorationMode
	var screen := EventLocation.building_screen()
	(world.get_node("Screen/View3D/Player") as Player).facing = 3
	world._door_ahead(Vector2i(10, 9))
	_expect(await _answer(0) and await _answer(-1) and await _answer(0), "Taverne: an die Theke, Bier")
	await _settle(screen)
	var visit: TavernRules.Visit = screen.service.visit if screen.service is TavernService else null
	var before := [int(visit.seat), visit.bill, GameState.active().money_heller] if visit != null else []
	_expect(visit != null and visit.bill > 0 and menu._can_save() and SaveSerializer.save(SAVE) == OK,
		"Taverne: im ruhenden Menü gespeichert (Platz, Zeche, Geld %s)" % [before])
	screen.hud.icon_pressed.emit(TavernService.ICON_DRINK)
	await _frames(10)
	_expect(not menu._can_save(), "Taverne: mit offener Getränkeliste nicht speicherbar")
	await _answer(-1)
	await _frames(5)
	screen.hud.icon_pressed.emit(BuildingScreen.ICON_EXIT)
	while await _answer(-1, 30):
		pass
	_expect(not screen.visible, "Taverne: bezahlt und gegangen")
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Taverne: geladen")
	await _frames(10)
	screen = EventLocation.building_screen()
	visit = screen.service.visit if screen != null and screen.visible and screen.service is TavernService else null
	var after := [int(visit.seat), visit.bill, GameState.active().money_heller] if visit != null else []
	_expect(after == before and screen.hud.icons().has(TavernService.ICON_DRINK),
		"Taverne nach dem Laden: drinnen, Platz, Zeche und Geld wie gespeichert (%s, gespeichert %s)" % [after, before])
	# Wirtsgespräch: im Themenmenü speichern, laden, beenden – danach die halbe Stunde und das Menü der Taverne
	var ui := DialogWaitUi.new()
	Ui.event_ui_override = ui
	screen.hud.icon_pressed.emit(BuildingScreen.ICON_TALK)
	await _to_menu(ui)
	var talk_time := World.clock.now()
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "Wirtsgespräch: im Themenmenü gespeichert")
	await _talk_to_end(ui)
	await _frames(5)
	ui.shown.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Wirtsgespräch: geladen")
	await _until(func() -> bool: return ui.waiting)
	screen = EventLocation.building_screen()
	_expect(screen != null and screen.visible and ui.shown.size() == 1 and ui.shown[0].begins_with("MENU"),
		"Wirtsgespräch nach dem Laden: in der Taverne, Themenmenü (%s)" % [ui.shown])
	await _talk_to_end(ui)
	await _settle(screen)
	_expect(screen != null and screen.visible and World.clock.now() >= talk_time + BuildingTalk.MINUTES_AFTER_TALK * 60
		and not InputManager.event_running() and menu._can_save(),
		"Wirtsgespräch zu Ende: 30 Minuten später, wieder im Menü der Taverne, speicherbar (%d s)" % (World.clock.now() - talk_time))
	Ui.event_ui_override = null
	screen.hud.icon_pressed.emit(BuildingScreen.ICON_EXIT)
	while await _answer(-1, 30):
		pass
	for hero in GameState.active().members:
		GameState.rules.conditions.sober_up(hero)
	# Laden (12,13) von Norden: Ladenbildschirm offen speichern, laden – im Laden, ohne Geschäft
	_set_hour(14)
	world = SceneRouter.current as ExplorationMode
	(world.get_node("Screen/View3D/Player") as Player).facing = 2
	world._door_ahead(Vector2i(12, 13))
	await _frames(10)
	screen = EventLocation.building_screen()
	screen.hud.icon_pressed.emit(BuildingScreen.ICON_BUY)
	await _frames(10)
	var shop := screen.get_node("%ShopScreen") as ShopScreen
	_expect(shop.visible and menu._can_save() and SaveSerializer.save(SAVE) == OK, "Laden: mit offenem Ladenbildschirm gespeichert")
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Laden: geladen")
	await _frames(10)
	screen = EventLocation.building_screen()
	_expect(screen != null and screen.visible and screen.type == BuildingEntrance.Type.SHOP
		and not (screen.get_node("%ShopScreen") as ShopScreen).visible and menu._can_save(),
		"Laden nach dem Laden: im Laden, ohne Geschäft, speicherbar")
	screen.leave()
	await _frames(5)
	# Modus „Gebäude“: Herberge Wegrast, zurück auf die Reise
	SceneRouter.change_mode(&"building", {"type": BuildingEntrance.Type.INN,
		"data": load("res://assets/nlt/data/buildings/inn/017 - Wegrast.tres"), "back": &"travel"})
	await _until(func() -> bool: return BuildingScreen.current_screen() != null)
	await _settle(BuildingScreen.current_screen())
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "Dorfherberge (Modus „Gebäude“): gespeichert")
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Dorfherberge: geladen")
	await _until(func() -> bool: return BuildingScreen.current_screen() != null)
	screen = BuildingScreen.current_screen()
	_expect(SceneRouter.current is BuildingMode and (SceneRouter.current as BuildingMode).back_mode() == &"travel"
		and screen != null and screen.type == BuildingEntrance.Type.INN and (screen.data as InnData).index == 17,
		"Dorfherberge nach dem Laden: Modus „Gebäude“, Herberge Wegrast, zurück geht es auf die Reise")
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM"})
	await _frames(5)


## Reiseereignis an einer Kreuzung (Prüfereignis mit dem Kennzeichen eines Punktereignisses)
func _check_travel(menu: GameMenu) -> void:
	print("Reise")
	GameState.active().travel = null
	var mode: TravelMode = SceneRouter.change_mode(&"travel", {"junction": 92})
	await _frames(10)
	var ui := WaitingUi.new()
	Ui.event_ui_override = ui
	mode.event_ui = ui
	mode.pending_route = PackedInt32Array([92, 93])
	GameState.world.set_flag(&"test_event_steps", 0)
	mode.run_event(EVENTS, "test.Speichern", mode._context(null, ""), {"kind": "travel_point", "junction": 92,
		"stopping": true, "announce": false, "swamp_before": false, "marker": 1000000})
	await _until(func() -> bool: return ui.texts.size() == 1)
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "Reise: im Fenster des Ereignisses gespeichert")
	await _release_until_done(ui)
	ui.texts.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Reise: geladen")
	await _until(func() -> bool: return ui.texts.size() == 1)
	mode = TravelMode.active
	_expect(mode != null and mode.pending_route == PackedInt32Array([92, 93]) and mode.controller.held_by(&"events"),
		"Reise nach dem Laden: Fenster 1, Weg der Umkehr wieder vorgemerkt, die Reise steht")
	await _release_until_done(ui)
	await _frames(10)
	_expect(mode != null and not mode.controller.held_by(&"events") and not mode.controller.held_by(TravelMode.HOLD_ARRIVAL)
		and GameState.world.flag(&"test_event_done") == 1, "Reise: Ereignis und Ankunft durch, die Reise geht weiter")
	Ui.event_ui_override = null


## Lager in der Wildnis: Menü, Nachtereignis (Prüfereignis mit dem Kennzeichen eines Nachtbesuchers)
func _check_camp(menu: GameMenu) -> void:
	print("Lager")
	CampMode.night_ms_per_hour = 0
	var camp: CampMode = SceneRouter.change_mode(&"camp", {"kind": CampMode.Kind.WILD})
	await _until(func() -> bool: return not camp._starting)
	while await _answer(-1, 20):
		pass
	_expect(menu._can_save(), "Lager: ruhendes Menü speicherbar")
	var ui := WaitingUi.new()
	Ui.event_ui_override = ui
	var wake := World.clock.now() + 8 * Clock.HOUR_SECONDS
	camp._run_event(EVENTS, "test.Speichern", {}, camp._night_tag("camp_night", 0, wake, 0))
	await _until(func() -> bool: return ui.texts.size() == 1)
	_expect(menu._can_save() and SaveSerializer.save(SAVE) == OK, "Lager: im Nachtereignis gespeichert")
	await _release_until_done(ui)
	ui.texts.clear()
	_expect(SaveSerializer.load_game(SaveSerializer.file_for(SAVE)) == OK, "Lager: geladen")
	await _until(func() -> bool: return ui.texts.size() == 1)
	_expect(SceneRouter.current_mode == &"camp", "Lager nach dem Laden: im Lager, Fenster 1")
	for i in 1200:
		if SceneRouter.current_mode == &"travel":
			break
		ui.released.emit()
		for child in Ui.get_children():
			if child is PopupList and child.waiting and not child.is_queued_for_deletion():
				child.chosen.emit(-1)
		await get_tree().process_frame
	_expect(SceneRouter.current_mode == &"travel" and World.clock.now() >= wake,
		"Lager: nach dem Ereignis der Rest der Nacht bis zum Aufwachen, weiter auf die Reise")
	Ui.event_ui_override = null
	CampMode.night_ms_per_hour = CampMode.NIGHT_MS_PER_HOUR


## Fenster der Prüf-Oberfläche weitergeben, bis kein Ereignis mehr läuft
func _release_until_done(ui: WaitingUi) -> void:
	for i in 600:
		if not InputManager.event_running():
			return
		ui.released.emit()
		await get_tree().process_frame


func _set_hour(hour: int) -> void:
	var now := World.clock.now() % Clock.DAY_SECONDS
	var target := hour * 3600
	World.clock.advance(target - now if target > now else Clock.DAY_SECONDS - now + target)


## Meldungen schließen, bis das Haus ruht (kein Dienst arbeitet, kein Fenster offen)
func _settle(screen: BuildingScreen) -> void:
	for i in 1800:
		if screen == null or not screen.visible or (screen._busy == 0 and Ui.open_windows == 0 and not InputManager.event_running()):
			return
		for child in Ui.get_children():
			if child is PopupList and child.waiting and not child.is_queued_for_deletion():
				child.chosen.emit(-1)
		await get_tree().process_frame


## Die nächste Liste bzw. Meldung von `Ui` (Index `index`, −1 = schließen); false, wenn keine kam
func _answer(index: int, frames := 240) -> bool:
	for i in frames:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupList and child.waiting and not child.is_queued_for_deletion():
				child.chosen.emit(index)
				await get_tree().process_frame
				return true
	return false


## Texte weiterklicken bis zum nächsten Themenmenü (es bleibt offen)
func _to_menu(ui: DialogWaitUi) -> void:
	for i in 40:
		await _until(func() -> bool: return ui.waiting)
		if ui.shown[-1].begins_with("MENU"):
			return
		ui.released.emit(0)
		await _frames(3)


## Abschied wählen und alles weiterklicken, bis kein Ereignis mehr läuft
func _talk_to_end(ui: DialogWaitUi) -> void:
	for i in 60:
		if not InputManager.event_running():
			return
		if ui.waiting:
			ui.released.emit(-1)
		await _frames(3)


## Echtes Ereignisfenster: F7 öffnet das Menü darüber; Klicks gehen nicht an das Fenster darunter
func _check_menu_over_window(menu: GameMenu) -> void:
	Ui.event_ui_override = null
	var world := GameState.world
	world.set_flag(&"test_event_steps", 0)
	EventRunner.new(load(EVENTS), "test.Speichern").run()
	await _until(func() -> bool: return Ui.get_children().any(func(child: Node) -> bool: return child is EventWindow))
	await _frames(10)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F7
	key.keycode = KEY_F7
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(10)
	_expect(menu.visible and not (menu.get_node("%SaveGame") as Button).disabled, "F7 über dem Ereignisfenster: Menü offen, Speichern frei")
	await _click(Vector2(150, 130))
	_expect(world.flag(&"test_event_steps") == 0, "Klick aufs Fenster unter dem Menü schaltet nicht weiter")
	menu.close()
	await _frames(5)
	await _click(Vector2(150, 130))
	_expect(world.flag(&"test_event_steps") == 1, "nach dem Schließen des Menüs schaltet derselbe Klick weiter")
	await _click(Vector2(150, 130))
	await _until(func() -> bool: return not InputManager.event_running())


func _click(position: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = position
		click.global_position = position
		get_viewport().push_input(click)
		await get_tree().process_frame
	await _frames(10)


func _finish() -> void:
	Ui.event_ui_override = null
	SaveSerializer.delete(SaveSerializer.file_for(SAVE))
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _until(condition: Callable, frames := 600) -> void:
	for i in frames:
		if condition.call():
			return
		await get_tree().process_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
