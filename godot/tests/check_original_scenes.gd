extends Node
## Bilder des Originals, die nur an einer einzigen Stelle vorkommen: die Phexgeweihten vor der Statue (PT10, `EventScene` mit
## PHEXFIN), die Spinnenkönigin (BZ2-19), der Kerker von Lowangen (CELL.AIF), die Ehrung durch den Magistrat (Video EHRENB_1
## mit den Sätzen unter dem Bild) und das Pentagramm des Destructibo (ENTZAUB). Über die Hauptszene, mit echtem Rendering;
## Bilder nach screens/original_scenes_*.png. Exitcode 0 = in Ordnung.
##
##     Godot --path godot res://tests/CheckOriginalScenes.tscn

const EVENTS := "res://data/dsa/events/"
const VIDEO := "res://assets/nlt/video/EHRENB_1.ogv"

var _errors := 0


func _ready() -> void:
	if not ResourceLoader.exists("res://assets/nlt/events/CELL.AIF/000.png"):
		print("Bilder fehlen (tools/ereignisbilder_godot.py) – Prüfung übersprungen.")
		get_tree().quit(0)
		return
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(20)
	GameState.fill_demo_group()
	var extended := Settings.extended_animations
	var speed := Settings.text_speed
	Settings.text_speed = Settings.Speed.CLICK
	Settings.extended_animations = true
	if BobPlayer.has_extensions():
		await _check_statue("modern")
	Settings.extended_animations = false
	await _check_statue("dsa2")
	Settings.extended_animations = extended
	await _check_spider()
	await _check_cell()
	await _check_ceremony()
	await _check_destruction()
	Settings.text_speed = speed
	print("Ergebnis: %s" % ("in Ordnung" if _errors == 0 else "%d Fehler" % _errors))
	get_tree().quit(0 if _errors == 0 else 1)


## PT10: erst die Texte, dann drei bzw. vier Antworten unter dem Bild; „Abwarten“, Auflösung, „Gehen“ – die Szene ist zu
func _check_statue(shot: String) -> void:
	GameState.world.set_flag(&"phextempel_statue_scene_seen", 0)
	var result := {}
	_run("dungeon_phextempel.devt", "phextempel.PT10", result)
	await _until(func() -> bool: return _scene() != null and _scene()._waiting)
	var scene := _scene()
	_expect(scene != null and scene.bob.bob_name == "PHEXFIN", "PT10: das Bild der Geweihten")
	if scene == null:
		return
	await _frames(40)
	await _shot("statue_%s_text" % shot)
	_expect(_window() == null, "PT10: kein Textfenster über dem Bild")
	_fits(scene, "Text")
	_press(scene, KEY_ESCAPE)
	await _until(func() -> bool: return scene._choosing)
	await _frames(5)
	await _shot("statue_%s_choice" % shot)
	_expect(scene._options.get_child_count() >= 3, "PT10: Antworten unter dem Bild")
	_fits(scene, "Antworten")
	(scene._options.get_child(2) as PopupOption).pressed.emit()   # Abwarten
	# Jeder Satz der Auflösung passt in den Streifen
	var shown := 0
	while shown < 40:
		await _until(func() -> bool: return scene._waiting or scene._choosing)
		if scene._choosing:
			break
		await _frames(2)
		_fits(scene, scene._label.text.left(30))
		shown += 1
		_press(scene, KEY_ENTER)
		await _frames(2)
	_expect(shown >= 15, "PT10: Abwarten und die 14 Sätze der Auflösung (%d)" % shown)
	(scene._options.get_child(0) as PopupOption).pressed.emit()   # Gehen
	await _until(func() -> bool: return result.has("done"))
	await _frames(3)
	_expect(_scene() == null and Ui.open_windows == 0 and GameState.world.is_set(&"phextempel_statue_scene_seen"),
		"PT10: danach ist die Szene zu")


func _check_spider() -> void:
	GameState.world.set_flag(&"blut2_spider_nest_destroyed", 0)
	var result := {}
	var screen := EventLocation.building_screen()
	_run("dungeon_blutzinnen2.devt", "blut2.BZ2-19", result)
	var seen := false
	for i in 40:
		await _until(func() -> bool: return _window() != null and _window()._waiting or result.has("done"))
		if result.has("done"):
			break
		var window := _window()
		await _frames(3)
		if screen.visible and screen._bob.bob_name == "SPIDER" and not seen:
			seen = true
			await _shot("spider")
		window._done.emit(0 if window._options.get_child_count() > 0 else -1)
		await _frames(3)
	_expect(seen, "BZ2-19: die Königin im Fenster")
	_expect(result.has("done") and not screen.visible, "BZ2-19: danach wieder die 3D-Ansicht")
	GameState.fill_demo_group()


func _check_cell() -> void:
	var events := EventLocation.exploration().find_children("*", "LocationEvents", true, false)
	_expect(not events.is_empty(), "Ereignisse der Karte")
	var result := {}
	var show := func() -> void:
		await (events[0] as LocationEvents)._show_cell()
		result.done = true
	show.call()
	await _frames(50)
	_expect(EventLocation.building_screen().visible, "Kerker: das Bild steht")
	await _shot("cell")
	await _until(func() -> bool: return result.has("done"))
	await _frames(2)
	_expect(not EventLocation.building_screen().visible and Ui.open_windows == 0, "Kerker: danach weg")


## Der zweite Satz löst den ersten ab; beide stehen unter dem Bild
func _check_ceremony() -> void:
	if not ResourceLoader.exists(VIDEO):
		print("Video EHRENB_1 fehlt – übersprungen.")
		return
	var file: EditorFile = load("res://data/dsa/dialogs/lowangen.dtlk")
	var cues: Array = []
	for flow_id: String in file.flows:
		for node: Dictionary in file.flow(flow_id).nodes.values():
			if node.get("cues") and cues.is_empty():
				cues = node.cues.map(func(cue: Dictionary) -> Dictionary:
					return {"at": cue.at, "speech": cue.speech, "text": NltTexts.text(cue.text_ref[0].file, cue.text_ref[0].index)})
	_expect(cues.size() == 2 and not str(cues[0].text).is_empty(), "Ehrung: zwei Sätze zum Video")
	var result := {}
	var play := func() -> void:
		await Ui.video(VIDEO, [], "", cues)
		result.done = true
	play.call()
	for i in cues.size():
		var wanted := str(cues[i].text).replace("\r", " ").replace("\n", " ")
		var found := await _until(func() -> bool: return Ui.find_children("*", "Label", true, false).any(
			func(label: Label) -> bool: return label.text == wanted), 1200)
		_expect(found, "Ehrung: Satz %d steht im Bild" % (i + 1))
		await _frames(5)
		await _shot("ceremony_%d" % (i + 1))
	_expect(await _until(func() -> bool: return result.has("done"), 1500), "Ehrung: das Video endet")


func _check_destruction() -> void:
	EquipAnimation.instant = false
	var result := {}
	var play := func() -> void:
		await Ui.ace("ENTZAUB")
		result.done = true
	play.call()
	await _frames(140)
	await _shot("destruction")
	_expect(await _until(func() -> bool: return result.has("done"), 900) and Ui.open_windows == 0, "Destructibo: läuft einmal durch")
	EquipAnimation.instant = true


# --- Hilfen -----------------------------------------------------------------------------------------------------------

func _run(file: String, event: String, result: Dictionary) -> void:
	await EventRunner.new(load(EVENTS + file), event, GameState.active().members[0]).run()
	result.done = true


func _scene() -> EventScene:
	for child in Ui.get_children():
		if child is EventScene and not child.is_queued_for_deletion():
			return child
	return null


func _window() -> EventWindow:
	for child in Ui.get_children():
		if child is EventWindow and not child.is_queued_for_deletion():
			return child
	return null


## Text und Antworten ragen nicht über den Bildschirm hinaus und nicht ins Bild
func _fits(scene: EventScene, what: String) -> void:
	var column: Control = scene._label.get_parent()
	var strip: Control = column.get_parent()
	_expect(column.get_combined_minimum_size().y <= SCREEN_HEIGHT - strip.position.y, "PT10: %s passt unter das Bild" % what)


const SCREEN_HEIGHT := 360.0


func _press(scene: EventScene, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	scene._gui_input(event)


func _shot(name_part: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/original_scenes_%s.png" % name_part))


func _until(condition: Callable, frames := 600) -> bool:
	for i in frames:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
		print("FEHLER: " + what)
