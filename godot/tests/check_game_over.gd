extends Node
## Spielende prüfen (G13.2): Gründe (Gefangenschaft/tote Gruppe = DEATH, Salamanderstein verloren, Ingramosch tot),
## Texte aus SEQUENCE.LTX, Ereignis- und Gesprächsergebnis `game_over` meldet `EventBus.game_over`, Wächter nach dem Tod
## des letzten Helden, Bildschirm und danach das Hauptmenü. Ohne --headless Bilder nach screens/game_over_*.png.
##
##     Godot --headless --path godot res://tests/CheckGameOver.tscn

const OUTPUT := "res://../screens/game_over_%s.png"

var _errors := 0
var _shots := DisplayServer.get_name() != "headless"


func _ready() -> void:
	GameOver.screen_seconds = 0.4
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(4)
	var watcher := main.get_node("GameOver") as GameOver
	var menu := main.get_node("GameMenu") as GameMenu
	_expect(watcher != null, "Wächter hängt unter der Hauptszene")

	# Gründe
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.world.game_started = true
	_expect(GameOver.evaluate() == GameOver.Reason.NONE, "alle leben: kein Spielende")
	_expect(GameOver.reason_for_event("lowangen.LW24-Spielende") == GameOver.Reason.STONE_LOST
		and GameOver.reason_for_event("gashok.G17") == GameOver.Reason.DEAD, "Grund je Ereignis")
	var stone := GameOver.texts_for(GameOver.Reason.STONE_LOST)
	_expect(stone.size() == 2 and stone[0].begins_with("Während") and stone[1].begins_with("Es kann keine Freundschaft"),
		"Stein verloren ohne Imitat: SEQUENCE 48, 46")
	GameState.active().members[0].add_to_backpack(Database.item(GameOver.IMITATION_ITEM), 1)
	_expect(GameOver.texts_for(GameOver.Reason.STONE_LOST)[0].begins_with("Die Anhänger"),
		"mit Imitat (Gegenstand 252): SEQUENCE 45")
	_expect(GameOver.texts_for(GameOver.Reason.INGRAMOSCH)[0] == "Ingramosch ist tot!", "Ingramosch: SEQUENCE 47")
	_expect(GameOver.texts_for(GameOver.Reason.DEAD).is_empty(), "DEATH ohne Text")
	GameState.join_npc(GameOver.INGRAMOSCH_NPC)
	if GameState.guest != null:
		GameState.guest.dead = true
		_expect(GameOver.evaluate() == GameOver.Reason.INGRAMOSCH, "Gast Ingramosch tot: Spielende")
		GameState.guest = null
	for hero in GameState.active().members:
		hero.dead = true
	_expect(GameOver.evaluate() == GameOver.Reason.DEAD, "alle Helden tot: Spielende")

	# Ereignis mit Ende game_over meldet es
	var reasons := []
	var record := func(reason: int) -> void: reasons.append(reason)
	EventBus.game_over.connect(record)
	var file := EditorFile.from_json({"format": "nlt.events", "version": 1, "events": [{"id": "test.Ende", "title": "Ende",
		"nodes": {"start": {"type": "start", "repeat": "always", "next": {"out": "end_1"}},
		"end_1": {"type": "end", "result": "game_over", "next": {}}}}]}, EditorFile.Kind.EVENTS)
	var result := await EventRunner.new(file, "test.Ende").run()
	EventBus.game_over.disconnect(record)
	_expect(result == EventRunner.GAME_OVER and reasons == [GameOver.Reason.DEAD], "Ereignisende game_over → EventBus.game_over")
	await _frames(2)
	_expect(watcher.showing and Ui.find_child("EndingScreen", true, false) != null, "Wächter zeigt den Bildschirm")
	await _shot("death")
	await _until(func() -> bool: return menu.visible, 200)
	_expect(menu.visible and menu.title_mode, "danach das Hauptmenü (Laden, Neues Spiel, Beenden)")
	var before := watcher.showing
	watcher.trigger(GameOver.Reason.INGRAMOSCH)
	_expect(before and watcher.last_reason == GameOver.Reason.DEAD, "nur einmal, solange es läuft")

	# Neues Spiel setzt zurück; Tod des letzten Helden außerhalb des Kampfs löst es aus
	menu.close()
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.world.game_started = true
	await _frames(2)
	_expect(not watcher.showing, "neues Spiel: Wächter wieder bereit")
	var party := GameState.active().members
	for i in party.size():
		if i < party.size() - 1:
			party[i].dead = true
	GameState.rules.conditions.damage(party[-1], 999, [] as Array[String])
	await _frames(3)
	_expect(watcher.showing and watcher.last_reason == GameOver.Reason.DEAD, "letzter Held stirbt: Spielende")
	await _until(func() -> bool: return menu.visible, 200)
	menu.close()
	GameState.new_game()
	await _frames(2)

	# TIME_OUT mit Texten
	GameState.fill_demo_group()
	GameOver.screen_seconds = 1.5
	watcher.trigger(GameOver.Reason.STONE_LOST)
	await _frames(6)
	var screen := Ui.find_child("EndingScreen", true, false)
	_expect(screen != null and (screen.get_node("%Text") as Label).text.begins_with("Während"), "TIME_OUT mit Text")
	await _shot("time_out")
	await _until(func() -> bool: return menu.visible, 1000)
	_expect(menu.visible, "nach TIME_OUT das Hauptmenü")
	menu.close()

	# Nach dem Sieg (G19.4): Geschichte endet nicht mehr (Stein, Ingramosch), die Gruppe schon; Weiterspielen
	await _frames(4)
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.world.game_started = true
	await _until(func() -> bool: return not watcher.showing, 100)
	GameState.world.set_flag(GameOver.FLAG_COMPLETED)
	watcher.trigger(GameOver.Reason.STONE_LOST)
	_expect(not watcher.showing, "gewonnen: Salamanderstein verloren beendet das Spiel nicht mehr")
	GameState.join_npc(GameOver.INGRAMOSCH_NPC)
	if GameState.guest != null:
		GameState.guest.dead = true
		_expect(GameOver.evaluate() == GameOver.Reason.NONE, "gewonnen: Ingramosch tot beendet das Spiel nicht mehr")
		for hero in GameState.active().members:
			hero.dead = true
		_expect(GameOver.evaluate() == GameOver.Reason.DEAD, "gewonnen: tote Gruppe beendet das Spiel weiterhin")
		for hero in GameState.active().members:
			hero.dead = false
		GameState.guest = null
	var scripted := WinDialogs.new()
	Ui.dialogs = scripted
	scripted.choices = [0]
	await watcher.won()
	await _frames(4)
	_expect(not watcher.showing and not menu.visible and GameState.active().map == GameOver.CONTINUE_LOCATION
		and GameState.active().field == GameOver.CONTINUE_FIELD, "Weiterspielen: Gruppe im Wohnhaus in Tjolmar (%s %s)"
		% [GameState.active().map, GameState.active().field])
	_expect(scripted.texts.size() == 2, "erst Frage nach dem Endstand, dann Weiterspielen/Hauptmenü")
	# Die Haustür der Ruine nach dem Sieg: „Ja“ führt ohne zweites Outro zurück ins Haus
	var wins := []
	var count_win := func() -> void: wins.append(true)
	EventBus.game_won.connect(count_win)
	GameState.active().map = "FINAL1"
	GameState.active().field = Vector2i(28, 1)
	GameState.world.set_flag(&"final1_final_fight_won")
	var answering := AnswerUi.new()
	answering.answers = [0]
	Ui.event_ui_override = answering
	var final: EditorFile = load("res://data/dsa/events/dungeon_namenloser1.devt")
	await EventRunner.new(final, "final1.FN1-2").run()
	Ui.event_ui_override = null
	EventBus.game_won.disconnect(count_win)
	_expect(wins.is_empty() and GameState.active().map == "TJOLMAR", "Haustür nach dem Sieg: kein zweites Outro, ins Haus")
	scripted.choices = [1]
	await watcher.won()
	await _frames(2)
	_expect(menu.visible and menu.title_mode, "Hauptmenü gewählt: Hauptmenü")
	menu.close()
	Ui.dialogs = Dialogs.new()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _until(condition: Callable, frames: int) -> void:
	for i in frames:
		if condition.call():
			return
		await get_tree().process_frame


func _shot(name_part: String) -> void:
	if not _shots:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1


## Beantwortet die Fenster ohne Bildschirm: Ja/Nein immer Nein, Auswahlen der Reihe nach (dann 0)
class WinDialogs extends Dialogs:
	var texts: Array[String] = []
	var choices: Array[int] = []

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return false

	func choose(title: String, _options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		return choices.pop_front() if not choices.is_empty() else 0


## Ereignisfenster ohne Bildschirm: Antworten der Reihe nach (dann 0)
class AnswerUi extends EventUi:
	var answers: Array = []

	func show_text(_title: String, _text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		if options.is_empty():
			return -1
		return clampi(answers.pop_front() if not answers.is_empty() else 0, 0, options.size() - 1)
