class_name Hotkeys
extends Node
## Allgemeine Tastenkürzel des Originals (geprüft 30.10.2026), die in
## jedem Spielmodus gelten. `InputManager` legt diesen Knoten an und meldet die Aktionen der Input Map:
##
## | Aktion | Port | Original | Wirkung |
## |---|---|---|---|
## | `diary` | F1, Strg+J | F5, Strg+J | Tagebuch (erst wenn das Spiel begonnen hat) |
## | `character_screen` | Strg+E | F1, Strg+E | Charakterbildschirm, bei mehreren Helden mit Auswahl (GLOBLTXT 231) |
## | `swap_heroes` | F2, Strg+O | F2, Strg+O | zwei Helden die Plätze tauschen lassen (GLOBLTXT 42/43) |
## | `date_time` | F4 | F4 | Datum und Uhrzeit |
## | `credits` | F8 | F8 | Credits |
## | `pause` | F10, Strg+P | F10, Strg+P | Pause bis zum nächsten Tastendruck |
## | `quit_game` | Strg+Q | Strg+Q | Programm beenden (im Port mit Rückfrage) |
##
## F5/F9 sind im Port Schnellspeichern/-laden (Nutzerentscheidung 30.10.2026), die Spiel-Optionen liegen
## am DSA-Logo; F6/Strg+M (Automap) und F7/Strg+D (Disk-Optionen) hängen an `automap` bzw. `game_menu`.

## Kontexte, in denen die Spielkürzel gelten (Pause und Beenden gelten überall außer in der Konsole)
const GAME_CONTEXTS: Array[InputManager.Context] = [InputManager.Context.EXPLORATION,
	InputManager.Context.BUILDING, InputManager.Context.TRAVEL, InputManager.Context.CAMP]
## GLOBLTXT: „Welchen Helden anschauen?“, „Welchen Helden umsetzen?“, „Mit welchem Helden vertauschen?“
const TEXT_WHICH_HERO := 231
const TEXT_SWAP_FIRST := 42
const TEXT_SWAP_SECOND := 43
## Eigene Texte (keine Originaltexte)
const TEXT_PAUSE := "P A U S E"
const TEXT_QUIT := "Spiel beenden?"

var _paused := false
## Prüft während der Pause jede Eingabe (`pause`)
var _resume_check := Callable()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputManager.action_pressed.connect(_on_action)


func _on_action(action: StringName, context: InputManager.Context) -> void:
	match action:
		&"pause":
			if context != InputManager.Context.CONSOLE and not _paused:
				pause()
			return
		&"quit_game":
			if context != InputManager.Context.CONSOLE and await Ui.confirm(I18n.t(TEXT_QUIT)):
				get_tree().quit()
			return
	if not context in GAME_CONTEXTS:
		return
	match action:
		&"diary":
			if GameState.world.game_started:
				await Ui.diary()
		&"character_screen":
			await open_character_screen()
		&"swap_heroes":
			await swap_heroes()
		&"date_time":
			await Ui.message(GameState.rules.calendar.date_text(World.clock))
		&"credits":
			await Credits.show_original()


## Die Helden der aktiven Gruppe ohne Gast (der Gast lässt sich nicht umsetzen)
func _heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	result.assign(GameState.active().members.filter(func(hero: Hero) -> bool: return hero.npc_id == 0))
	return result


## F1/Strg+E im Original: ein einzelner Held direkt, sonst Auswahl
func open_character_screen() -> void:
	var members := GameState.active().members
	if members.is_empty():
		return
	var hero: Hero = members[0]
	if members.size() > 1:
		var index := await Ui.choose(NltTexts.text("GLOBLTXT", TEXT_WHICH_HERO),
			members.map(func(member: Hero) -> String: return member.character_name))
		if index < 0:
			return
		hero = members[index]
	var screen := get_tree().root.find_child("CharacterScreen", true, false) as CharacterScreen
	if screen != null:
		screen.open_for(hero)


## F2/Strg+O: bei zwei Helden tauschen sie sofort, sonst werden beide erfragt
func swap_heroes() -> void:
	var heroes := _heroes()
	if heroes.size() < 2:
		return
	var first: Hero = heroes[0]
	var second: Hero = heroes[1]
	if heroes.size() > 2:
		var names := heroes.map(func(hero: Hero) -> String: return hero.character_name)
		var index := await Ui.choose(NltTexts.text("GLOBLTXT", TEXT_SWAP_FIRST), names)
		if index < 0:
			return
		first = heroes[index]
		index = await Ui.choose(NltTexts.text("GLOBLTXT", TEXT_SWAP_SECOND), names)
		if index < 0 or heroes[index] == first:
			return
		second = heroes[index]
	var members := GameState.active().members
	var first_index := members.find(first)
	var second_index := members.find(second)
	GameState.move_within_group(first, second_index)
	GameState.move_within_group(second, first_index)


## F10/Strg+P: Spiel anhalten, bis eine Taste oder ein Klick kommt
func pause() -> void:
	_paused = true
	var tree := get_tree()
	var was_paused := tree.paused
	tree.paused = true
	var layer := CanvasLayer.new()
	layer.layer = 200
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.size = Ui.SCREEN
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	var label := Label.new()
	label.theme = load("res://ui/themes/popup_theme.tres")
	label.theme_type_variation = &"TitleLabel"
	label.text = I18n.t(TEXT_PAUSE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Ui.SCREEN
	shade.add_child(label)
	layer.add_child(shade)
	add_child(layer)
	InputManager.push_context(InputManager.Context.POPUP)
	await tree.process_frame
	var resumed := [false]
	var on_input := func(event: InputEvent) -> void:
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed and not event.is_echo():
			resumed[0] = true
			get_viewport().set_input_as_handled()
	_resume_check = on_input
	while not resumed[0]:
		await tree.process_frame
	_resume_check = Callable()
	# erst im nächsten Bild weiter: sonst ginge die Pfeiltaste, die die Pause beendet, noch als Schritt an die Gruppe
	await tree.process_frame
	InputManager.pop_context(InputManager.Context.POPUP)
	layer.queue_free()
	tree.paused = was_paused
	_paused = false



func _input(event: InputEvent) -> void:
	if _resume_check.is_valid():
		_resume_check.call(event)
