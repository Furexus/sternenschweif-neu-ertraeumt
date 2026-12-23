extends Node
## Automap prüfen (Hauptszene, echtes Rendering): öffnen mit M, Rechtsklick → Automap-Optionen (beenden, weiter
## betrachten, integriert), Linksklick neben das Menü lässt die Karte offen; integrierte Automap auf der Fläche der
## Icon-Sockel in 1:1-Pixeln, Sockel darunter gesperrt, Klick darauf fragt „Integrierte Automap beenden?“ (Nein lässt
## sie, Ja beendet sie), im Menü der 3D-Ansicht „Integrierte Automap beenden“ statt „Automap“, M öffnet die große
## Karte und beendet die integrierte. Bilder nach screens/automap*.png.
##
##     Godot --path godot res://tests/CheckAutomap.tscn

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const OUTPUT := "res://../screens/%s.png"

var _errors := 0


func _ready() -> void:
	add_child(load("res://main/Main.tscn").instantiate())
	for i in 20:
		await get_tree().process_frame
	var automap: Automap = get_tree().root.find_children("Automap", "", true, false)[0]
	var hud: Hud = get_tree().root.find_children("*", "Hud", true, false)[0]

	InputManager.action_pressed.emit(&"automap", InputManager.Context.EXPLORATION)
	await _frames(4)
	_expect(automap.visible and InputManager.is_active(InputManager.Context.AUTOMAP), "M öffnet die Automap")
	await _shot("automap")

	_click(MOUSE_BUTTON_RIGHT, Vector2(100, 100))
	await _frames(4)
	var popup := _popup()
	var labels := _options(popup)
	_expect(popup != null and labels == [Automap.TEXT_LEAVE, Automap.TEXT_KEEP, Automap.TEXT_INTEGRATED]
		and popup.title_text() == NltTexts.text(Automap.TEXT_FILE, Automap.TEXT_OPTIONS_TITLE),
		"Rechtsklick: Automap-Optionen (%s)" % [labels])
	await _shot("automap_options")
	_click(MOUSE_BUTTON_LEFT, Vector2(20, 20))
	await _frames(4)
	_expect(_popup() == null and automap.visible and not automap.integrated, "Linksklick neben das Menü: Karte bleibt")

	_click(MOUSE_BUTTON_RIGHT, Vector2(100, 100))
	await _frames(4)
	_press(_popup(), Automap.TEXT_INTEGRATED)
	await _frames(4)
	var frame: Control = automap.get_node("Frame")
	_expect(automap.integrated and automap.zoom == 1.0 and frame.get_global_rect() == hud.icon_area()
		and InputManager.is_active(InputManager.Context.EXPLORATION),
		"integrierte Automap auf den Icon-Sockeln (%s), 1:1, Erkundung geht weiter" % [hud.icon_area()])
	await _shot("automap_integrated")

	# Klick auf einen Sockel: kein Icon, stattdessen die Frage; Nein lässt die Karte
	var pressed := []
	hud.icon_pressed.connect(func(icon: int) -> void: pressed.append(icon))
	_click(MOUSE_BUTTON_LEFT, hud.icon_area().get_center())
	await _frames(6)
	var question := _question()
	_expect(pressed.is_empty() and question != null, "Klick auf die Karte: kein Icon, Frage „Integrierte Automap beenden?“")
	await _shot("automap_integrated_question")
	if question != null:
		(question.get_node("%No") as Button).pressed.emit()
	await _frames(4)
	_expect(automap.integrated, "Nein: sie bleibt")

	# Menü der 3D-Ansicht: „Integrierte Automap beenden“ statt „Automap“
	var menu := get_tree().root.find_children("*", "LocationMenu", true, false)[0] as LocationMenu
	menu.open_list()
	await _frames(4)
	var entries := _options(_popup())
	_expect(Automap.TEXT_END_INTEGRATED in entries and not NltTexts.text("GLOBLTXT", 431) in entries,
		"Menü der 3D-Ansicht: Integrierte Automap beenden statt Automap")
	_press(_popup(), Automap.TEXT_END_INTEGRATED)
	await _frames(4)
	_expect(not automap.integrated and not automap.visible, "über das Menü beendet")

	# M bei integrierter Karte: die große öffnet, die integrierte endet
	automap.start_integrated()
	await _frames(3)
	InputManager.action_pressed.emit(&"automap", InputManager.Context.EXPLORATION)
	await _frames(4)
	_expect(not automap.integrated and automap.visible and frame.size == get_viewport().get_visible_rect().size,
		"M: große Automap, integrierte beendet")
	InputManager.action_pressed.emit(&"automap", InputManager.Context.AUTOMAP)
	await _frames(3)

	# Ja auf die Frage beendet sie
	automap.start_integrated()
	await _frames(3)
	_click(MOUSE_BUTTON_LEFT, hud.icon_area().get_center())
	await _frames(6)
	question = _question()
	if question != null:
		(question.get_node("%Yes") as Button).pressed.emit()
	await _frames(4)
	_expect(not automap.integrated and not automap.visible and pressed.is_empty(), "Ja: integrierte Automap beendet")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _popup() -> PopupList:
	for child in Ui.get_children():
		if child is PopupList and child.visible and not child.is_queued_for_deletion():
			return child
	return null


func _question() -> PopupQuestion:
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			return child
	return null


func _options(popup: PopupList) -> Array:
	if popup == null:
		return []
	return popup.find_children("*", "PopupOption", true, false).map(func(o: PopupOption) -> String: return o.text)


func _press(popup: PopupList, text: String) -> void:
	if popup == null:
		_expect(false, "Menü offen für „%s“" % text)
		return
	for option: PopupOption in popup.find_children("*", "PopupOption", true, false):
		if option.text == text:
			option.pressed.emit()
			return
	_expect(false, "Menüpunkt „%s“" % text)


## Klick an einer Stelle des 640×360-Bildes (in Fensterkoordinaten umgerechnet)
func _click(button: MouseButton, at: Vector2) -> void:
	var window_at := get_viewport().get_screen_transform() * at
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = window_at
		event.global_position = window_at
		Input.parse_input_event(event)


func _shot(name_part: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
