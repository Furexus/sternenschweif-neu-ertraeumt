extends Node
## Bewegung in der 3D-Ansicht wie im Original: Rückprall an gesperrten Feldern (`Player.bump_distance`),
## Halt an der Feldgrenze vor dem Wegweiser mit der Frage „Stadt verlassen?“ (Nein: aufs Feld, Ja: auf die
## Reise), Wasser begehbar mit Schwimmprobe W1, Echtzeituhr. In Kvirasim, über die Hauptszene. Ohne --headless Bild der
## Gruppe vor dem Wegweiser nach screens/movement_signpost.png. Wohnhäuser (W3, `DwellingVisit`): Abfuhr mit
## GETOFF-Animation und Text GETOFF.LTX, Tipp-Haus 0 vom Standfeld (15,14) (Bild nach screens/house_hint.png).
## Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckMovement.tscn

const MAP := "KVIRASIM"
const SIGNPOST := Vector2i(16, 17)

var _errors := 0
var _mode: Node
var _player: Player
var _map: MapLoader


func _ready() -> void:
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	GameState.fill_demo_group()
	World.clock.advance(posmod(10 * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS))
	await _check_bump()
	await _check_view_mouse()
	await _check_realtime()
	await _check_location_menu()
	await _check_signpost()
	await _check_water()
	await _check_closed_sides()
	await _check_houses()
	await _check_location_events()
	await _check_arrival_k1()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Feld `field` mit Blick `facing` in Kvirasim
func _enter(field: Vector2i, facing: int) -> void:
	_mode = SceneRouter.change_mode(&"exploration", {"map": MAP, "field": field, "facing": facing})
	await _frames(5)
	_player = _mode.get_node("Screen/View3D/Player")
	_map = _mode.get_node("Screen/View3D/Map")


## Rückprall: ein Viertelfeld hin und zurück, das Feld bleibt
func _check_bump() -> void:
	var start: Array = await _blocked_neighbour()
	await _enter(start[0], start[1])
	var origin := _player.position
	var cell := _player._cell_size()
	_player._start_walking(1)
	var farthest := 0.0
	for i in 60:
		await get_tree().process_frame
		farthest = maxf(farthest, _player.position.distance_to(origin))
	# beim echten Rendering trifft die Abtastung die Spitze nicht ganz genau
	_expect(absf(farthest / cell - _player.bump_distance) <= 0.02 and _player.field == start[0]
		and _player.position.distance_to(origin) < 0.001,
		"Rückprall vor %s: %.2f Feld hin und zurück, Feld bleibt" % [start[0] + Player.DIRECTION_VECTOR[start[1]],
			farthest / cell])


## Mausklick in die 3D-Ansicht (`ViewMouse`): rechts dreht nach rechts, links wieder zurück, unten tritt zurück
func _check_view_mouse() -> void:
	var start: Array = await _two_way_field()
	await _enter(start[0], start[1])
	var view_mouse: ViewMouse = _mode.get_node("ViewMouse")
	for i in 600:   # die Gebäude der Karte werden vorgeladen (Ladebildschirm)
		if InputManager.is_active(InputManager.Context.EXPLORATION):
			break
		await get_tree().process_frame
	var facing := _player.facing
	await _click(view_mouse, Vector2(0.9, 0.5))
	var turned := _player.facing
	await _click(view_mouse, Vector2(0.1, 0.5))
	_expect(turned == (facing + 1) % 4 and _player.facing == facing, "Maus: rechts dreht, links dreht zurück")
	var field := _player.field
	await _click(view_mouse, Vector2(0.5, 0.9))
	var back := _player.field
	await _click(view_mouse, Vector2(0.5, 0.1))
	_expect(back != field and _player.field == field and view_mouse._zone_at(view_mouse.size * Vector2(0.5, 0.5)).is_empty()
		and view_mouse._zone_at(view_mouse.size * Vector2(0.5, 0.1))[1] == &"ui_up",
		"Maus: unten zurück, oben wieder vor, in der Mitte kein Pfeil")
	# Während ein Ereignis läuft (auch zwischen seinen Fenstern), bewegt sich die Gruppe nicht (29.11.2026)
	InputManager.event_lock += 1
	var locked_field := _player.field
	await _click(view_mouse, Vector2(0.5, 0.9))
	var locked_moved := _player.field != locked_field
	InputManager.event_lock -= 1
	_expect(not locked_moved and not InputManager.is_active(InputManager.Context.TRAVEL),
		"Ereignis läuft: keine Bewegung")


## Stadt-Optionen (`LocationMenu`): sieben Icons, Vereinen und Wechseln grau (eine Gruppe); Rechtsklick in die
## Ansicht öffnet die Liste mit beiden Punkten gesperrt; „Automap“ öffnet die Karte
## Echtzeituhr (E4): in der 3D-Ansicht läuft die Uhr, über der Automap steht sie
func _check_realtime() -> void:
	var rate: float = _mode.realtime_seconds_per_minute
	_mode.realtime_seconds_per_minute = 0.05
	var before := World.clock.now()
	await get_tree().create_timer(0.3).timeout
	var ran := World.clock.now() - before
	InputManager.push_context(InputManager.Context.AUTOMAP)
	await get_tree().process_frame
	var stopped := World.clock.now()
	await get_tree().create_timer(0.3).timeout
	var held := World.clock.now() == stopped
	InputManager.pop_context(InputManager.Context.AUTOMAP)
	_mode.realtime_seconds_per_minute = rate
	_expect(ran >= 120 and held, "Echtzeituhr: %d s Spielzeit in 0,3 s, über der Automap steht sie: %s" % [ran, held])


func _check_location_menu() -> void:
	var hud: Hud = _mode.get_node("Hud")
	_expect(hud.icons() == [12, 45, 68, 39, 11, 65, 40], "Stadt-Optionen: Icons %s" % [hud.icons()])
	var view_mouse: ViewMouse = _mode.get_node("ViewMouse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = view_mouse.size / 2.0
	view_mouse._gui_input(click)
	var popup := await _popup()
	var options: Array = popup.find_children("*", "PopupOption", true, false) if popup != null else []
	_expect(popup != null and options.size() == 7 and options[1].disabled and options[2].disabled
		and not options[3].disabled, "Rechtsklick: Liste „Stadt-Optionen“, Vereinen und Wechseln gesperrt")
	if popup != null:
		popup.chosen.emit(3)
	await _frames(3)
	var automap: Node = _mode.get_node("Automap")
	_expect(automap.visible and InputManager.is_active(InputManager.Context.AUTOMAP), "Automap über die Liste")
	InputManager.action_pressed.emit(&"automap", InputManager.Context.AUTOMAP)
	await _frames(2)
	hud.icon_pressed.emit(39)
	await _frames(2)
	_expect(automap.visible, "Automap über das Icon")
	InputManager.action_pressed.emit(&"automap", InputManager.Context.AUTOMAP)
	await _frames(2)
	# „Magie anwenden“: Nicht-Zauberkundige gesperrt mit Grund im Tooltip (Playtest 21.12.2026)
	hud.icon_pressed.emit(11)
	var casters := await _popup()
	var heroes: Array = GameState.active().members.filter(func(member: Hero) -> bool: return member != null)
	var entries: Array = casters.find_children("*", "PopupOption", true, false) if casters != null else []
	var lock_ok := entries.size() == heroes.size() and heroes.any(func(hero: Hero) -> bool: return not hero.is_spellcaster())
	for i in mini(entries.size(), heroes.size()):
		var hero: Hero = heroes[i]
		var entry: PopupOption = entries[i]
		lock_ok = lock_ok and entry.disabled != hero.is_spellcaster() \
			and (hero.is_spellcaster() or entry.tooltip_text == "%s ist der Magie nicht mächtig." % hero.character_name)
	_expect(lock_ok, "Magie anwenden: Nicht-Zauberkundige gesperrt mit „… ist der Magie nicht mächtig.“")
	if casters != null:
		casters.chosen.emit(-1)
	await _frames(2)
	# Lager je Modell: auf Wasser grau, auf Boden nicht
	var water := Vector2i(-1, -1)
	var other := Vector2i(-1, -1)
	for field: Vector2i in _map._cells:
		if _map.walkable(field.x, field.y):
			if _map.model_at(field) == "WATER.3D":
				water = field
			elif _map.model_at(field) == "FLOOR.3D":
				other = field
	_player.place(water, 0)
	await _frames(2)
	var on_water := hud.icons()[LocationMenu.Option.CAMP]
	_player.place(other, 0)
	await _frames(2)
	_expect(water.x >= 0 and on_water == 47 and hud.icons()[LocationMenu.Option.CAMP] == 65,
		"Lager: auf Wasser %s grau (47), auf Boden %s möglich (65)" % [water, other])


func _click(view_mouse: ViewMouse, at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = view_mouse.size * at
	view_mouse._gui_input(click)
	for i in 90:
		await get_tree().process_frame
		if not _player._animating:
			break


## Wegweiser: Halt an der Feldgrenze mit der Frage; Nein → aufs Feld, Ja → Reise
func _check_signpost() -> void:
	var start := _neighbour_of(SIGNPOST)
	_expect(_map.crossing_event(SIGNPOST), "Wegweiser %s hat ein Ereignis beim Feldwechsel" % SIGNPOST)
	await _enter(start[0], start[1])
	var origin := _player.position
	_player._start_walking(1)
	var popup := await _question()
	var share := _player.position.distance_to(origin) / _player._cell_size()
	_expect(popup != null and is_equal_approx(snappedf(share, 0.01), _player.crossing_distance)
		and _player.field == start[0], "Frage „Stadt verlassen?“ an der Feldgrenze (%.2f Feld)" % share)
	if not DisplayServer.get_name() == "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path("res://../screens/movement_signpost.png"))
	if popup != null:
		popup.answered.emit(false)
	await _frames(40)
	_expect(_player.field == SIGNPOST and SceneRouter.current == _mode, "Nein: die Gruppe steht auf dem Wegweiserfeld")
	await _enter(start[0], start[1])
	_player._start_walking(1)
	popup = await _question()
	if popup != null:
		popup.answered.emit(true)
	await _frames(10)
	_expect(SceneRouter.current_mode == &"travel" and GameState.active().travel != null
		and GameState.active().travel.junction == TravelPlaces.signpost_junction(MAP, 0),
		"Ja: auf die Reise ab Kreuzung %d" % TravelPlaces.signpost_junction(MAP, 0))


## Wasser: begehbar; beim Betreten W1 – alle Proben misslingen, der schlechteste Schwimmer verliert 1W20 LE
func _check_water() -> void:
	await _enter(Vector2i(-1, -1), 0)
	var water := _water_field()
	await _enter(water[1], water[2])
	_expect(_map.walkable(water[0].x, water[0].y) and _map.water_event(water[0])[1] == "stadt.W1",
		"Wasser %s begehbar, Ereignis W1" % water[0])
	var life_before := _party_life()
	var forced: Array[int] = []
	for i in 60:
		forced.append(20)
	GameState.rules.dice.forced.assign(forced)
	_player._start_walking(1)
	for i in 300:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				child._done.emit(-1)
		if _player.field == water[0] and not _player._animating:
			break
	GameState.rules.dice.forced.clear()
	_expect(_player.field == water[0] and _party_life() < life_before,
		"Schwimmprobe misslungen: im Wasser, LE %d → %d" % [life_before, _party_life()])


## Wohnhaus: von vorn hinein → Abfuhr (GETOFF_v + Text 4·v + W4 − 1); vom Tipp-Feld (15,14) → Ratschlag 0
func _check_houses() -> void:
	await _enter(Vector2i(-1, -1), 0)
	var front := _house_front(Vector2i(-1, -1))
	await _enter(front[0], front[1])
	var screen: BuildingScreen = _mode.get_node("BuildingScreen")
	var v: int = (front[0].x & 3) ^ (front[0].y & 3)
	GameState.rules.dice.forced.assign([2])
	_player._start_walking(1)
	var popup := await _popup()
	var text := NltTexts.text("GETOFF", 4 * v + 1)
	_expect(popup != null and screen.visible and screen._bob.bob_name == "GETOFF_%d" % (v + 1)
		and NltTexts.plain(text).left(12) in (popup.get_node("%Title") as RichTextLabel).get_parsed_text(),
		"Wohnhaus vor %s: GETOFF_%d und Abfuhr GETOFF %d" % [front[0], v + 1, 4 * v + 1])
	if popup != null:
		popup.chosen.emit(-1)
	await _frames(5)
	_expect(not screen.visible, "nach dem Klick: wieder die 3D-Ansicht")
	var tip_field := Vector2i(15, 14)
	front = _house_front(tip_field)
	await _enter(tip_field, front[1])
	GameState.world.set_flag(&"kvirasim_advice_house_0_visited", 0)
	_player._start_walking(1)
	var window: EventWindow = null
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				window = child
		if window != null:
			break
	screen = _mode.get_node("BuildingScreen")
	if not DisplayServer.get_name() == "headless" and window != null:
		await _frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/house_hint.png"))
	_expect(window != null and screen.visible, "Tipp-Haus 0 von (15,14): Ereignisfenster über der GETOFF-Animation")
	if window != null:
		window._done.emit(-1)
	await _frames(10)
	_expect(GameState.world.is_set(&"kvirasim_advice_house_0_visited") and not screen.visible, "Ratschlag gemerkt, Bild wieder weg")


## Auslöser-Ebenen (`LocationEvents`): K1 hält die Gruppe an der Feldgrenze an; eingeschobene Ebenen mit dem
## Textereignis TH4 lösen beim Feldwechsel (an der Grenze) und beim Blick nach einer Drehung aus
func _check_location_events() -> void:
	await _enter(Vector2i(-1, -1), 0)
	var start := [Vector2i.ZERO, 0]
	for field: Vector2i in _map._cells:
		var facing := 0
		if _map.walkable(field.x, field.y) and _map.water_event(field).is_empty() 				and _map.can_move(field, field + Player.DIRECTION_VECTOR[facing]) \
				and not _map.crossing_event(field + Player.DIRECTION_VECTOR[facing]) and _map.entrance_at(field) == null:
			start = [field, facing]
			break
	await _enter(start[0], start[1])
	_expect(_map.crossing_event(Vector2i(15, 8)) and not _map.event_triggers(EventTrigger.ENTER, Vector2i(15, 8), 0).is_empty(),
		"K1: Feldwechsel auf (15,8) hält an der Feldgrenze")
	var target: Vector2i = _player.field + Player.DIRECTION_VECTOR[_player.facing]
	var enter := _probe_trigger(EventTrigger.ENTER, target)
	_player._start_walking(1)
	var window := await _event_window()
	_expect(window != null and _player.field != target, "Feldwechsel auf %s: Ereignisfenster an der Feldgrenze" % target)
	if window != null:
		window._done.emit(-1)
	await _frames(20)
	_expect(_player.field == target, "nach dem Ereignis: auf %s" % target)
	_map._triggers.erase(enter)
	var ahead: Vector2i = _player.field + Player.DIRECTION_VECTOR[(_player.facing + 1) % 4]
	var look := _probe_trigger(EventTrigger.LOOK, ahead)
	_player.command(&"ui_right")
	window = await _event_window()
	_expect(window != null, "Blick auf %s nach der Drehung: Ereignisfenster" % ahead)
	if window != null:
		window._done.emit(-1)
	await _frames(10)
	_map._triggers.erase(look)


## K1 (Ankunft, Elsurion und Sudran) beim Betreten des Marktplatzes: die Uhr springt auf 20 Uhr (`advance_clock_to`),
## die Gruppe steht danach vor der Taverne „Liebliche Au“ (11,9) mit Blick nach Westen und geht dort weiter – der
## unterbrochene Schritt über die Feldgrenze holt sie nicht zurück
func _check_arrival_k1() -> void:
	GameState.world.set_flag(&"kvirasim_intro_seen", 0)
	TavernService.door_wait = true
	await _enter(Vector2i(15, 5), 2)
	_player._start_walking(1)
	# Nach dem Vorspann sitzt die Gruppe schon in der Taverne: keine Platzwahl; dann geht sie hinaus
	var seat_menus := 0
	var seated := false
	# Wer ungeduldig in die 3D-Ansicht klickt (oben Mitte = vorwärts), während K1 läuft, darf keinen Schritt vormerken,
	# der nach dem Versetzen vor die Taverne in ihre Tür geht (Platzwahl doppelt, Nutzerbefund 21.11.2026)
	var view: Control = null
	for node in _mode.find_children("*", "Control", true, false):
		if node is ViewMouse:
			view = node
	for i in 200:
		await get_tree().create_timer(0.1).timeout
		var building: BuildingScreen = _mode.get_node("BuildingScreen")
		if building.visible and building._busy == 0 and building._service is TavernService:
			seated = (building._service as TavernService).visit.seat == TavernRules.Seat.FREE_TABLE
			building.leave()
		if view != null and i % 3 == 0 and not seated:
			var rect := view.get_global_rect()
			await _click_at(rect.position + rect.size * Vector2(0.5, 0.15))
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				child._done.emit(0)
			elif child is PopupList and child.visible and child.waiting:
				var title: String = child.get_node("%Title").text
				if "hinsetzen" in title:
					seat_menus += 1
					# wie mit der Maus: Drücken und Loslassen über dem Eintrag (der Klick darf nicht in die 3D-Ansicht)
					var entries: Node = child.get_node("%Entries")
					var option := entries.get_child(entries.get_child_count() - 1) as Control
					await _click_at(option.get_global_rect().get_center())
				else:
					child.chosen.emit(-1)
			elif child is CutscenePlayer:
				# Zwischensequenz K1 (seit den Zwischensequenzen) überspringen wie mit Esc
				child._skip_all = true
				child._skip_shot = true
	var events: LocationEvents = _mode.get_node("LocationEvents")
	_expect([_player.field, _player.facing, World.clock.hour(), events.busy] == [Vector2i(11, 9), 3, 20, false],
		"K1: vor der Taverne (11,9), Blick West, 20 Uhr, Ereignis vorbei (%s, %d, %d Uhr)" % [_player.field,
		_player.facing, World.clock.hour()])
	_expect(seat_menus == 0 and seated, "K1: in der Taverne an einem freien Tisch, ohne Platzwahl (%d)" % seat_menus)
	_player.command(&"ui_right")
	await get_tree().create_timer(_player.turn_duration + 0.2).timeout
	_player.command(&"ui_up")
	await get_tree().create_timer(_player.move_duration + 0.3).timeout
	_expect(_player.field == Vector2i(11, 8), "danach geht es weiter (%s)" % _player.field)
	# Zurück auf die Auslöserfelder (13,8), (14,8): K1 ist erledigt und endet sofort – die Gruppe darf an der
	# Feldgrenze nicht hängen bleiben
	for step in [&"ui_right", &"ui_up", &"ui_up", &"ui_up"]:
		_player.command(step)
		await get_tree().create_timer(_player.move_duration + 0.3).timeout
	_expect(_player.field == Vector2i(14, 8) and not _player._animating,
		"nach K1 über die Auslöserfelder des Marktplatzes (%s)" % _player.field)
	TavernService.door_wait = true


## Hindernisse an der Feldgrenze: jede Grenze zwischen zwei begehbaren Feldern ist von beiden Seiten gleich, Büsche, Truhen und
## Statuen sperren rundum, die Empore an der Brüstung
func _check_closed_sides() -> void:
	await _enter(Vector2i(-1, -1), 0)
	_expect(not _map.can_move(Vector2i(8, 6), Vector2i(9, 6)) and _map.can_move(Vector2i(9, 6), Vector2i(10, 6))
		and _map.walkable(9, 6), "Busch (9,6): nicht hinein, hinaus schon")
	for entry: Array in [["BINGE6A", Vector2i(2, 1), Vector2i(2, 2)], ["LOWANGEN", Vector2i(11, 30), Vector2i(12, 30)],
			["FINAL1", Vector2i(15, 2), Vector2i(16, 2)], ["NATURE", Vector2i(3, 31), Vector2i(3, 32)]]:
		var loader := MapLoader.new()
		loader.map = entry[0]
		loader.layout = load(MapLoader.MAPS_DIR + entry[0] + ".tscn").instantiate()
		loader._read_cells(loader.layout.grid())
		_expect(loader.walkable(entry[1].x, entry[1].y) and loader.walkable(entry[2].x, entry[2].y)
			and not loader.can_move(entry[1], entry[2]), "%s: von %s nach %s gesperrt" % entry)
		if entry[0] == "BINGE6A":
			_expect(loader.can_move(Vector2i(2, 1), Vector2i(3, 1)), "BINGE6A: die Empore entlang geht es")
		loader.layout.free()
		loader.free()


## Linksklick (Drücken, Loslassen) an `at` über die Eingabe des Fensters
func _click_at(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		# Fensterkoordinaten (das Spielbild ist hochskaliert)
		event.position = get_viewport().get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await get_tree().process_frame


## Eine Probe-Ebene mit dem Textereignis TH4 auf `field` in den Index des MapLoaders schieben
func _probe_trigger(kind: int, field: Vector2i) -> EventTrigger:
	var trigger := EventTrigger.new()
	trigger.event_id = "tiefhusen.TH4"
	trigger.kinds = kind
	trigger.tile_set = load("res://assets/eigen/event_trigger/event_trigger_tileset.tres")
	trigger.set_cell(field, 0, Vector2i.ZERO)
	_map._triggers.append(trigger)
	return trigger


## Wartet (höchstens 2 s) auf ein Ereignisfenster
func _event_window() -> EventWindow:
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is EventWindow and child.visible:
				return child
	return null


## [Standfeld, Blick] vor einer Hausfront (`start`: nur dieses Standfeld, sonst das erste ohne Tipp)
func _house_front(start: Vector2i) -> Array:
	for field: Vector2i in _map._cells:
		if start.x >= 0 and field != start or not _map.walkable(field.x, field.y):
			continue
		for facing in 4:
			if DwellingVisit.is_front(_map, field + Player.DIRECTION_VECTOR[facing], facing) \
					and (start.x >= 0 or DwellingVisit.tip_event(_map, field, facing).is_empty()):
				return [field, facing]
	return [start, 0]


## Wartet (höchstens 2 s) auf ein Hinweisfenster
func _popup() -> PopupList:
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupList and child.visible:
				return child
	return null


func _party_life() -> int:
	var total := 0
	for hero in GameState.active().members:
		total += hero.life
	return total


## [Feld, Blick] mit einem gesperrten Feld davor (kein Eingang, keine Tür, keine Wand auf der Kante)
func _blocked_neighbour() -> Array:
	await _enter(Vector2i(-1, -1), 0)
	for field: Vector2i in _map._cells:
		if not _map.walkable(field.x, field.y) or not _map.water_event(field).is_empty():
			continue
		for facing in 4:
			var ahead: Vector2i = field + Player.DIRECTION_VECTOR[facing]
			if _map._cells.has(ahead) and not _map.walkable(ahead.x, ahead.y) and _map.entrance_at(ahead) == null \
					and _map.door_at(ahead) == null and _map.walls_at(field) == 0:
				return [field, facing]
	return [Vector2i.ZERO, 0]


## [Feld, Blick] mit einem Feld dahinter, auf das man zurück- und von dem man wieder vortreten kann
func _two_way_field() -> Array:
	await _enter(Vector2i(-1, -1), 0)
	for field: Vector2i in _map._cells:
		if not _map.walkable(field.x, field.y) or not _map.water_event(field).is_empty():
			continue
		for facing in 4:
			var behind: Vector2i = field - Player.DIRECTION_VECTOR[facing]
			if _map.can_move(field, behind) and _map.can_move(behind, field) and _map.water_event(behind).is_empty() \
					and not _map.crossing_event(behind) and not _map.crossing_event(field):
				return [field, facing]
	return [Vector2i.ZERO, 0]


## [Feld, Blick] neben `target`, von dem aus man hinein darf
func _neighbour_of(target: Vector2i) -> Array:
	for facing in 4:
		var field: Vector2i = target - Player.DIRECTION_VECTOR[facing]
		if _map.walkable(field.x, field.y) and _map.can_move(field, target) and _map.water_event(field).is_empty():
			return [field, facing]
	return [target, 0]


## [Wasserfeld, Nachbarfeld an Land, Blick aufs Wasser]
func _water_field() -> Array:
	for field: Vector2i in _map._cells:
		if _map.water_event(field).is_empty():
			continue
		var land := _neighbour_of(field)
		if land[0] != field and not _map.crossing_event(land[0]):
			return [field, land[0], land[1]]
	return [Vector2i.ZERO, Vector2i.ZERO, 0]


## Wartet (höchstens 3 s) auf die Ja/Nein-Frage
func _question() -> PopupQuestion:
	for i in 180:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupQuestion and child.visible:
				await _frames(3)   # Ui.confirm stellt die Frage erst einen Takt später (ask_text)
				return child
	return null


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
