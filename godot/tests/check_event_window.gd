extends Node
## Prüfung des Ereignisfensters (G6.2, `EventWindow`, Regeln in `docs/formate/EREIGNISFENSTER.md`):
## Bild oben links mit Textfluss, Text mit Antworten, Bild oben mittig, Überlänge mit Scrollbalken;
## dazu die Ereignisliste der Debug-Konsole mit Filter.
## Bilder nach screens/event_window_*.png (echtes Rendering). Exitcode 0 = in Ordnung.
##
##     Godot --path godot res://tests/CheckEventWindow.tscn

const NEEDS_RENDERING := true
const OUTPUT := "res://../screens/event_window_%s.png"
const IMAGE := {"image": {"file": "F_STREET.NVF", "index": 18}}

var _errors := 0


func _ready() -> void:
	await _frames(2)
	if EventImage.texture(IMAGE) == null:
		print("Keine Ereignisbilder (tools/ereignisbilder_godot.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var text := NltTexts.resolve([{"file": "STREET.LTX", "index": 82}], ["Alrik", "Jorna"])
	if text.is_empty():
		text = "Alrik packt blitzschnell zu, denn eine fremde Hand steckt schon halb in Jornas Geldbeutel. ".repeat(4)
	var window := await _show("", text, IMAGE, [])
	var picture: TextureRect = window._picture
	_expect(window.size.x == 224 and picture.position == Vector2(16, 16), "224 Pixel breit, Bild oben links bei 16, 16")
	var first_row: Array = window._flow.lines[0]
	var rows: Array = window._flow.lines
	_expect(first_row[0].x == 64 + EventWindow.IMAGE_GAP and rows.size() > 9 and rows[9][0].x == 0,
		"die ersten 9 Zeilen rechts neben dem Bild, danach volle Breite")
	await _shot("image")
	_close(window, -1)
	window = await _show("Taschendieb", text.left(80), IMAGE, [{"text": "Hinterher!"}, {"text": "Laufen lassen"}])
	_expect(window._options.get_child_count() == 2 and window._options.position.y >= 16 + 9 * EventWindow.LINE,
		"Antworten unter dem Bild")
	await _shot("options")
	_close(window, 1)
	# lange Antwort (Ruine, Schornsteinfeger): das Fenster wird breiter, nichts ragt hinaus
	window = await _show("", "Hier hat ein Haus gebrannt, nur schwarze Mauern sind übrig. Wollt Ihr", {},
		[{"text": "die Ruine durchsuchen, oder"}, {"text": "lieber sauber bleiben und einen weiten Bogen darum machen."}])
	var long_option: Control = window._options.get_child(1)
	var right_edge := window._options.position.x + long_option.position.x + long_option.get_combined_minimum_size().x
	_expect(window.size.x > EventWindow.WIDTHS[0] and right_edge <= window.size.x - EventWindow.INSET,
		"lange Antwort: Fenster %d breit, Antwort endet bei %d" % [window.size.x, right_edge])
	await _shot("long_option")
	_close(window, 1)
	window = await _show("", text, {}, [{"text": "eine sehr lange Antwort, die selbst im breitesten Fenster noch weiter und weiter geht, bis sie umbrechen muss"}])
	_expect(window.size.x == EventWindow.WIDTHS[-1] and (window._options.get_child(0) as Control).custom_minimum_size.y > EventWindow.LINE,
		"überlange Antwort bricht im breitesten Fenster um")
	await _shot("wrapped_option")
	_close(window, 0)
	window = await _show("", text, IMAGE.merged({"image_position": "top_center"}), [])
	_expect(window._picture.position.x == (window.size.x - 64) / 2 and window._flow.lines[9][0].x == 0,
		"oben mittig: Bild über dem Text")
	await _shot("center")
	_close(window, -1)
	# Animation im Bildbereich (Medien-Knoten „Animation“, FST50.ACE: der Steinbock A50) läuft im Kreis
	if FileAccess.file_exists(AcePlayer.DIR % "FST50" + "FST50.json"):
		window = await _show("", text.left(120), {"image": {"file": "FST50.ACE", "index": 0}}, [])
		var animation := window._animation as AcePlayer
		var first_frame: Texture2D = animation._rect.texture if animation != null else null
		await _frames(30)
		_expect(animation != null and animation.position == Vector2(16, 16) and animation.size == Vector2(64, 64)
			and animation._rect.texture != first_frame and window._flow.lines[0][0].x == 64 + EventWindow.IMAGE_GAP,
			"ACE-Animation oben links, 64 × 64, läuft, Text fließt daneben")
		await _shot("animation")
		_close(window, -1)
		await _frames(2)
		_expect(not is_instance_valid(animation), "Animation nach dem Schließen weg")
	window = await _show("", (text + "\n").repeat(12), IMAGE, [])
	_expect(window.size.x == EventWindow.WIDTHS[-1] and window.size.y <= 360
		and window._scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO,
		"Überlänge: breiter, höchstens Bildschirmhöhe, Text scrollt neben dem Bild")
	await _shot("scroll")
	_close(window, -1)
	# Proben: Würfelfenster oben links (drei W20), Hinweis „Verdeckte Probe“ unten rechts
	var values: Array[int] = [4, 11, 17]
	Ui.check_roll("Alrik: Klettern 7", 20, values, true, "top_left", false)
	Ui.corner_notice(EventUi.TEXT_HIDDEN_CHECK, "bottom_right")
	await _frames(25)
	var dice: Array = Ui.get_children().filter(func(child: Node) -> bool: return child is DiceWindow)
	_expect(dice.size() == 1 and (dice[0] as DiceWindow).position == Vector2(Ui.CORNER_MARGIN, Ui.CORNER_MARGIN),
		"Würfelfenster oben links in der 3D-Ansicht")
	await _shot("dice")
	await get_tree().create_timer(2.5).timeout
	# Sechs Helden würfeln zugleich: alle Fenster nebeneinander und untereinander von oben links
	var group: Array = []
	for i in 6:
		group.append({"title": "Held %d: Schwimmen %d" % [i + 1, 5 + i], "values": [3 + i, 9, 15 - i] as Array[int],
			"success": i % 2 == 0})
	Ui.check_rolls(group, 20, "top_left", false)
	Ui.corner_notice("Alrik hat die Schwimmen-Probe nicht bestanden.\nGerda hat die Schwimmen-Probe nicht bestanden.",
		"bottom_right")
	await _frames(25)
	dice = Ui.get_children().filter(func(child: Node) -> bool: return child is DiceWindow)
	var corners := dice.map(func(die_window: DiceWindow) -> Vector2: return die_window.position)
	var inside := dice.all(func(die_window: DiceWindow) -> bool:
		return Ui.VIEW_RECT.encloses(Rect2(die_window.position, die_window.size)))
	_expect(dice.size() == 6 and corners.size() == 6 and inside and corners[0] == Vector2(Ui.CORNER_MARGIN, Ui.CORNER_MARGIN)
		and corners[1].y == corners[0].y and corners[1].x > corners[0].x,
		"sechs Würfelfenster zugleich, nebeneinander und untereinander in der 3D-Ansicht")
	await _shot("dice_group")
	await get_tree().create_timer(3.0).timeout
	# Ereignisliste der Debug-Konsole mit Filter, alle Spalten (waagrechter Scrollbalken)
	var entries := EventCatalog.find(EventCatalog.Area.ALL, "", "KVIRASIM")
	var scenes := EventCatalog.fight_scene_names()
	Ui.table("Ereignis starten: Kvirasim", ["Kennung", "Titel", "Startorte", "Proben", "Kämpfe", "Auslöser"],
		entries.map(func(entry: EventCatalog.Entry) -> Array:
			return [entry.id, entry.title, entry.places_text(), entry.checks_text(), entry.fights_text(scenes),
				entry.trigger]), [], "")
	await _frames(3)
	var table: DebugTable = Ui.get_children().filter(func(child: Node) -> bool: return child is DebugTable)[-1]
	var shown := table._rows.filter(func(item: TreeItem) -> bool: return item.visible).size()
	var bars := (table.get_node("%Tree") as Tree).get_children(true).filter(func(child: Node) -> bool:
		return child is HScrollBar and (child as HScrollBar).visible)
	_expect(shown == entries.size() and not bars.is_empty(),
		"Ereignisliste mit allen Spalten, waagrechter Scrollbalken")
	await _shot("list")
	table.chosen.emit(-1)
	await _frames(2)
	await _check_fight()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Kampf aus einem Ereignis (`EventUi.fight`, `SceneRouter.fight`): Kampfszene startet, nach dem Sieg
## zurück auf dasselbe Feld der Karte
func _check_fight() -> void:
	if SceneRouter.fight_scene(77).is_empty():
		print("       Keine Kampfszenen (build_fight_assets.gd) - Kampf übersprungen")
		return
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(30)
	var party := GameState.active()
	var field := party.field
	var facing := party.facing
	var state := {"port": ""}
	var ui := EventUi.new()
	var fight := func() -> void: state.port = await ui.fight(77)
	fight.call()
	await _frames(10)
	_expect(SceneRouter.current_mode == &"fight", "Kampf 77 läuft")
	var screen := SceneRouter.current as FightScreen
	screen._finish(FightScreen.Result.VICTORY)
	# Beutemenü (Kampf 77 hat Beute): schließen, ohne etwas zu nehmen
	for i in 120:
		await get_tree().process_frame
		var lists := screen.get_children().filter(func(child: Node) -> bool: return child is PopupList and child.waiting)
		if not lists.is_empty():
			print("       Beutemenü geschlossen")
			(lists[0] as PopupList).chosen.emit(-1)
			break
	for i in 1200:
		if not str(state.port).is_empty():
			break
		await get_tree().process_frame
	await _frames(30)
	var port: String = state.port
	_expect(port == "won" and SceneRouter.current_mode == &"exploration", "Sieg: weiter über „won“, zurück in der Erkundung (%s, %s)" % [port, SceneRouter.current_mode])
	_expect(party.field == field and party.facing == facing, "dasselbe Feld und derselbe Blick wie vor dem Kampf %s" % field)
	main.queue_free()


func _show(title: String, text: String, image: Dictionary, options: Array) -> EventWindow:
	Ui.event_window(title, text, image, options)
	await _frames(3)
	return Ui.get_children().filter(func(child: Node) -> bool: return child is EventWindow)[-1]


func _close(window: EventWindow, result: int) -> void:
	window._done.emit(result)
	await _frames(2)


func _shot(suffix: String) -> void:
	await _frames(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % suffix))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
