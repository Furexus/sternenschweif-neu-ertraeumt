extends Node
## Titelablauf und Hauptmenü prüfen (G9.2, echtes Rendering): Made with Godot → Hinweise → Studio → Titelbild mit Version,
## das auf eine Taste wartet, danach das Hauptmenü in der Titel-Variante (Fortsetzen, Neues Spiel, Spiel laden, Optionen, Beenden; kein
## Speichern, Esc schließt nicht), Neues Spiel ohne Rückfrage zum Startbildschirm (G13.1), mit der vorgefertigten Gruppe
## in die Erkundung. Bilder nach screens/title_*.png.
##
##     Godot --path godot res://tests/CheckTitle.tscn

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const OUTPUT := "res://../screens/%s.png"

var _errors := 0


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(3)
	_expect(SceneRouter.current_mode == &"exploration", "eingehängte Hauptszene: ohne Titel direkt in die Erkundung")
	var menu: GameMenu = main.get_node("GameMenu")

	var title: TitleSequence = load("res://ui/title/TitleSequence.tscn").instantiate()
	title.logo_seconds = 0.6
	title.notice_seconds = 0.6
	title.studio_seconds = 0.6
	title.fade_seconds = 0.2
	add_child(title)
	var shots := {}
	title.play()
	var done := [false]
	title.finished.connect(func() -> void: done[0] = true)
	for step: String in ["GodotLogo", "Notice", "Studio", "TitleImage"]:
		var node := title.get_node("%" + step) as Control
		while not node.visible and not done[0]:
			await get_tree().process_frame
		await _wait(0.4)
		shots[step] = node.visible
		await _shot("title_" + step.to_lower())
	_expect(shots.values().all(func(v: bool) -> bool: return v), "Godot, Hinweise, Studio, Titelbild nacheinander")
	_expect((title.get_node("%Version") as Label).text == "Version " + GameVersion.text()
		and GameVersion.parts().size() == 4, "Version unten links: %s" % (title.get_node("%Version") as Label).text)
	# Das Titelbild wartet auf eine Taste (der Titeltrack soll ganz zu hören sein)
	await _wait(1.5)
	_expect(not done[0] and (title.get_node("%TitleImage") as Control).visible and (title.get_node("%Prompt") as Label).visible,
		"Titelbild bleibt mit Hinweis stehen, bis eine Taste kommt")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	for i in 120:
		if done[0]:
			break
		await get_tree().process_frame
	_expect(done[0] and (title.get_node("%Fade") as ColorRect).color.a == 1.0, "Taste: weiter, am Ende schwarz")
	title.queue_free()

	menu.open_title()
	await _frames(4)
	_expect(menu.visible and menu.title_mode and menu.get_node("%Continue").visible
		and not menu.get_node("%SaveGame").visible and not menu.get_node("%Resume").visible, "Hauptmenü in der Titel-Variante")
	await _shot("title_menu")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(3)
	_expect(menu.visible, "Esc schließt das Hauptmenü nicht")
	await _check_equipment(menu)
	menu.get_node("%NewGame").pressed.emit()
	await _frames(4)
	# G13.1: erst der Startbildschirm; mit der vorgefertigten Gruppe geht es direkt ins Spiel
	var setup := Ui.find_child("NewGameSetup", true, false) as NewGameSetup
	_expect(setup != null and setup.visible, "Neues Spiel ohne Rückfrage: Startbildschirm")
	if setup != null:
		await _shot("title_new_game")
		setup.get_node("%StartGroup").select(NewGameSetup.Group.PREMADE)
		setup.get_node("%Start").pressed.emit()
	await _frames(6)
	_expect(not menu.visible and not menu.title_mode and SceneRouter.current_mode == &"exploration"
		and menu.get_node("%SaveGame").visible and GameState.active().members.size() == 6,
		"vorgefertigte Gruppe: ins Spiel, Menü wieder normal")
	# G13.1a: Startzustand wie START.GAM – Kvirasim (15, 8), Blick West, im Peraine-Tempel, 8:00 am 15. Rahja
	var screen := EventLocation.building_screen()
	for i in 60:
		if screen != null and screen.visible:
			break
		await get_tree().process_frame
		screen = EventLocation.building_screen()
	var party := GameState.active()
	_expect(party.map == "KVIRASIM" and party.field == Vector2i(15, 8) and party.facing == 3, "Start: Kvirasim (15, 8), Blick West")
	_expect(screen != null and screen.visible and GameState.world.game_started, "Start im Peraine-Tempel, Spielbeginn im Tagebuch")
	_expect(World.clock.hour() == 8 and World.clock.day == 15 and World.clock.month == 12 and World.clock.year == 17,
		"Uhr: 8 Uhr, 15. Rahja 17 Hal")
	_expect(GameState.world.flag(&"suempfe_rantzen_remaining") == 20 and GameState.world.flag(&"binge2_altar_coins_heller") == 3530
		and GameState.world.flag(&"binge7_treasure_coins_heller") == 500000, "Startwerte der Zähler (Rantzen, Altar, Schatz)")
	await _shot("title_start_temple")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## PT46: Waffen und Rüstungen je Klasse; Druide mit Dolch (A100: DSA2 verboten, modern erlaubt), Krieger darf alles
## führen, Magier keine Rüstung außer Kleidung; Esc zurück ins Menü. Bilder title_equipment_*.png
func _check_equipment(menu: GameMenu) -> void:
	menu.get_node("%HelpButton").pressed.emit()
	await _frames(3)
	_expect(menu.get_node("%HelpPanel").visible and not menu.get_node("%MainPanel").visible, "Hilfe: eigenes Untermenü")
	await _shot("help_menu")
	# Voraussetzungen der Klassen: Fenster der Charaktererschaffung; Esc schließt nur das Fenster
	menu.get_node("%RequirementsButton").pressed.emit()
	await _wait(0.5)
	var requirements := Ui.find_child("ClassRequirements", true, false)
	_expect(requirements != null and requirements.visible, "Hilfe: Voraussetzungen der Klassen")
	await _shot("help_requirements")
	var close := InputEventAction.new()
	close.action = &"ui_cancel"
	close.pressed = true
	Input.parse_input_event(close)
	await _wait(0.5)
	_expect(not is_instance_valid(requirements) or not requirements.is_inside_tree(), "Esc schließt die Voraussetzungen")
	_expect(menu.get_node("%HelpPanel").visible, "danach wieder im Hilfemenü")
	await _check_rules_help(menu)
	menu.get_node("%EquipmentButton").pressed.emit()
	await _wait(0.6)
	var page: ClassEquipment = menu.get_node("%ClassEquipment")
	_expect(page.visible and page.current_class() == Hero.HeroClass.JESTER, "Waffen und Rüstungen: erste Klasse (Gaukler)")
	await _shot("equipment_jester")
	var dagger := Database.item(14)
	for id in [Hero.HeroClass.DRUID, Hero.HeroClass.MAGE, Hero.HeroClass.WARRIOR]:
		page.show_class(page._class_ids.find(id))
		await _frames(3)
		var text := _page_text(page)
		if id == Hero.HeroClass.DRUID:
			var before := Settings.rules.druid_no_blades
			_expect(_listed_as(page, dagger.item_name) == CharacterScreen.FORBIDDEN_COLOR, "Druide: %s verboten (DSA2)" % dagger.item_name)
			Settings.rules.druid_no_blades = false
			page.show_class(page._class_ids.find(id))
			await _frames(2)
			_expect(_listed_as(page, dagger.item_name) == CharacterScreen.ALLOWED_COLOR, "Druide: %s modern erlaubt (A100)" % dagger.item_name)
			Settings.rules.druid_no_blades = before
			page.show_class(page._class_ids.find(id))
			await _frames(2)
		if id == Hero.HeroClass.MAGE:
			_expect(_listed_as(page, Database.item(11).item_name) == CharacterScreen.FORBIDDEN_COLOR, "Magier: Streitaxt verboten")
		await _shot("equipment_" + String(Hero.HeroClass.find_key(id)).to_lower())
		_expect(not text.is_empty(), "Seite %s hat Einträge" % Hero.HeroClass.find_key(id))
	_expect(_listed_as(page, Database.item(11).item_name) == CharacterScreen.ALLOWED_COLOR
		and _listed_as(page, Database.item(1).item_name) == CharacterScreen.ALLOWED_COLOR, "Krieger: Streitaxt und Schwert erlaubt")
	# Nur Grundarten: keine magischen, besonderen oder eigenen Stücke
	for index in [278, 283, 285]:
		_expect(_listed_as(page, Database.item(index).item_name) != Color.TRANSPARENT, "aufgezählt: %s" % Database.item(index).item_name)
	var hidden := [224, 235, 179, 274, 255, 213, 400, 401].filter(func(index: int) -> bool:
		return _listed_as(page, Database.item(index).item_name) != Color.TRANSPARENT)
	_expect(hidden.is_empty(), "nur Grundarten: Asthenil, magische, Ork- und eigene Stücke fehlen (%s)" % [hidden])
	_expect(_listed_as(page, Database.item(133).item_name) == CharacterScreen.FORBIDDEN_COLOR, "Zauberstab wird aufgezählt (Krieger: verboten)")
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _wait(0.6)
	_expect(not page.visible and menu.visible and menu.get_node("%HelpPanel").visible, "Esc: zurück ins Hilfemenü")
	Input.parse_input_event(esc)
	await _frames(3)
	_expect(menu.get_node("%MainPanel").visible and not menu.get_node("%HelpPanel").visible, "Esc: zurück ins Hauptmenü")


## PT54: Spielregeln – jedes Thema hat Text, die Seite rollt bei langem Text, Esc zurück ins Hilfemenü; Bilder
## title_rules_*.png (erstes Thema, Kampf)
func _check_rules_help(menu: GameMenu) -> void:
	menu.get_node("%RulesButton").pressed.emit()
	await _wait(0.6)
	var page: RulesHelp = menu.get_node("%RulesHelp")
	_expect(page.visible and page.topic_count() >= 10, "Spielregeln: eigenes Fenster mit %d Themen" % page.topic_count())
	await _shot("rules_start")
	var empty: Array[int] = []
	for i in page.topic_count():
		page.show_topic(i)
		await _frames(2)
		if page.shown_text().length() < 200 or page.shown_text().contains("[color"):
			empty.append(i)
		if (page.TOPICS[i][0] as String) == "Kampf":
			await _shot("rules_fight")
	_expect(empty.is_empty(), "Spielregeln: jedes Thema mit Text, BBCode aufgelöst %s" % [empty])
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await _wait(0.6)
	_expect(not page.visible and menu.get_node("%HelpPanel").visible, "Spielregeln: Esc zurück ins Hilfemenü")


## Texte aller Überschriften der Seite
func _page_text(page: ClassEquipment) -> String:
	var parts: PackedStringArray = []
	for child in page.get_node("%Content").get_children():
		if child is Label:
			parts.append((child as Label).text)
	return " | ".join(parts)


## Farbe der Liste, in der der Gegenstand `item_name` steht (erlaubt bzw. verboten); sonst transparent
func _listed_as(page: ClassEquipment, item_name: String) -> Color:
	var color := Color.TRANSPARENT
	for child in page.get_node("%Content").get_children():
		if child is Label:
			color = (child as Label).get_theme_color(&"font_color")
		elif child is HFlowContainer:
			for row in child.get_children():
				if row is HBoxContainer and (row as Control).tooltip_text == item_name:
					return color
	return Color.TRANSPARENT


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name_part: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
