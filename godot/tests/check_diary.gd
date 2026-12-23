extends Node
## Tagebuch prüfen (G6.7, echtes Rendering): Knoten „Tagebuch“ (eintragen mit Kennung, löschen), die Auslöser des
## `DiarySystem` (Gegenstand erstmals erhalten nur für I_ENTRY und nach Spielbeginn, Geben über die Regeln, Stufe, Tod
## außerhalb des Kampfs, Gesprächsantwort, Stadt betreten), Kopfzeilen (Stadt, unterwegs, Namenlose Tage), Suchbegriffe
## und Fundstellen; der Bildschirm `DiaryScreen`: Doppelseite, blättern, Suche mit Trefferleiste, eigener Eintrag
## schreiben und über das rote Kreuz löschen, Schließen. Bilder nach screens/diary_*.png.
##
##     Godot --path godot res://tests/CheckDiary.tscn

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const OUTPUT := "res://../screens/%s.png"

var _errors := 0


func _ready() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members() or not FileAccess.file_exists(Diary.SEARCH_PATH):
		print("Keine Helden bzw. Tagebuchdaten exportiert (tools/chr.py, tools/tagebuch_godot.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	var world := GameState.world
	world.game_started = true
	GameState.active().map = "KVIRASIM"
	await _check_event_node(world)
	_check_triggers(world)
	_check_headers_and_search(world)
	await _check_screen(world)
	await _check_rolls(world)
	await _check_enemies(world)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_event_node(world: WorldState) -> void:
	print("Knoten Tagebuch")
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "title": "Test", "nodes": {
		"start": {"type": "start", "repeat": "always", "next": {"out": "diary_1"}},
		"diary_1": {"type": "diary", "text": "Ein Eintrag ohne Kennung.", "next": {"out": "diary_2"}},
		"diary_2": {"type": "diary", "action": "add", "entry_id": "spur", "text": "Eine Spur.", "next": {"out": "diary_3"}},
		"diary_3": {"type": "diary", "action": "add", "entry_id": "spur", "text": "Noch eine Spur.", "next": {}}}}]}
	var runner := EventRunner.new(EditorFile.from_json(data, EditorFile.Kind.EVENTS), "test.1")
	runner.ui = EventUi.new()
	await runner.run()
	var ids := world.diary.map(func(entry: Dictionary) -> String: return entry.id)
	_expect(ids == ["test.1.diary_1", "spur", "spur"] and world.diary[0].town == "KVIRASIM"
		and world.diary[0].day == World.clock.day and not world.diary[0].own, "eintragen: Kennung, Datum, Stadt (%s)" % [ids])
	var remove := {"format": "nlt.events", "events": [{"id": "test.2", "title": "Test", "nodes": {
		"start": {"type": "start", "repeat": "always", "next": {"out": "diary_1"}},
		"diary_1": {"type": "diary", "action": "remove", "entry_id": "spur", "next": {}}}}]}
	runner = EventRunner.new(EditorFile.from_json(remove, EditorFile.Kind.EVENTS), "test.2")
	runner.ui = EventUi.new()
	await runner.run()
	_expect(world.diary.size() == 1 and world.diary[0].id == "test.1.diary_1", "löschen: beide Einträge der Kennung")


func _check_triggers(world: WorldState) -> void:
	print("Auslöser")
	var heroes := GameState.active().members
	var hero: Hero = heroes[0]
	var before := world.diary.size()
	EventBus.item_received.emit(hero, 166)
	EventBus.item_received.emit(hero, 166)
	EventBus.item_received.emit(hero, 14)
	_expect(world.diary.size() == before + 1 and world.diary.back().text == Diary.item_text(hero, Database.item(166)),
		"Gegenstand aus I_ENTRY einmal, andere nie (%s)" % world.diary.back().text)
	world.game_started = false
	EventBus.item_received.emit(hero, 167)
	world.game_started = true
	_expect(world.diary.size() == before + 1 and not world.received_items.has(167), "vor Spielbeginn kein Eintrag, Merker bleibt")
	GameState.rules.items.give_group(heroes, Database.item(167), 1)
	_expect(world.diary.size() == before + 2 and world.diary.back().text.contains(NltTexts.noun(Database.item(167).item_name)),
		"Geben über die Regeln (Laden, Lager, Schmied)")
	GameState.rules.advancement.begin(hero, true)
	_expect(world.diary.back().text == Diary.level_text(hero) and world.diary.back().text.contains(str(hero.level)),
		"Stufenaufstieg: %s" % world.diary.back().text)
	var victim: Hero = heroes[heroes.size() - 1]
	var messages: Array[String] = []
	GameState.rules.conditions.damage(victim, victim.life + 50, messages)
	_expect(victim.dead and world.diary.back().text == Diary.died_text(victim), "Tod außerhalb des Kampfs")
	EventBus.dialog_noted.emit("Händler", "Elfen", "Elfen halten ihr Wort nie.")
	_expect(world.diary.back().text.contains("Händler") and world.diary.back().text.contains("Elfen")
		and world.diary.back().text.ends_with("„Elfen halten ihr Wort nie.“"), "Gesprächsantwort notiert")
	var count := world.diary.size()
	EventBus.town_entered.emit("NATURE")
	EventBus.town_entered.emit("GASHOK")
	_expect(world.diary.size() == count + 1 and world.diary.back().text == Diary.arrived_text("GASHOK")
		and world.diary.back().text.contains(Diary.town_name("GASHOK")), "Stadt betreten (nur Städte): %s" % world.diary.back().text)


func _check_headers_and_search(world: WorldState) -> void:
	print("Kopfzeilen und Suche")
	var entry := {"day": 15, "month": 12, "year": 17, "town": "KVIRASIM"}
	var travelling := {"day": 3, "month": 1, "year": 18, "town": ""}
	var nameless := {"day": -2, "month": 13, "year": 17, "town": ""}
	_expect(Diary.header(entry).begins_with(Diary.town_name("KVIRASIM") + ", 15. ") and not Diary.header(entry).contains("^")
		and Diary.header(entry, true).length() > Diary.header(entry).length(), "Kopf: %s" % Diary.header(entry))
	_expect(Diary.header(travelling).begins_with(NltTexts.text(Diary.TEXTS, Diary.TEXT_TRAVELLING) + ", 3. "),
		"unterwegs: %s" % Diary.header(travelling))
	_expect(Diary.header(nameless).contains("2. namenloser Tag"), "Namenloser Tag: %s" % Diary.header(nameless))
	var diary := world.diary
	var hero_name := GameState.active().members[0].character_name
	_expect(hero_name in Diary.known_terms(diary, Diary.Group.PERSONS), "Heldenname ist bekannt (Personen)")
	# wie im Original genügt ein Teilwort: „Boron“ steckt im Todestext („in das Reich Borons“)
	_expect(Diary.town_name("GASHOK") in Diary.known_terms(diary, Diary.Group.TRAVEL)
		and Diary.known_terms(diary, Diary.Group.GODS) == PackedStringArray(["Boron"]),
		"Gruppen nur mit vorkommenden Begriffen (Götter: %s)" % [Diary.known_terms(diary, Diary.Group.GODS)])
	var all := Diary.known_terms(diary)
	var sorted := all.duplicate()
	sorted.sort()
	_expect(all == sorted and Diary.hits(diary, hero_name).size() >= 3, "„Alles“ sortiert, Fundstellen (%d)" % Diary.hits(diary, hero_name).size())


func _check_screen(world: WorldState) -> void:
	print("Bildschirm")
	# viele Einträge über mehrere Tage, damit es mehrere Doppelseiten gibt
	var clock: Clock = World.clock
	for i in 14:
		clock.advance(13 * 3600)
		GameState.active().map = "KVIRASIM" if i % 3 != 2 else "NATURE"
		world.add_diary("Tag %d: Wir sind durch das Svellttal gezogen und haben in %s nach dem Salamanderstein gefragt. " % [i,
			Diary.town_name("KVIRASIM")] + "Es regnete den ganzen Tag, und die Wege waren schlecht.")
	world.add_own_diary("Mein eigener Eintrag: Elsurion trauen wir nicht.")
	Ui.diary()
	await _frames(4)
	var screen := _screen()
	_expect(screen != null and screen.visible, "Tagebuch geöffnet")
	if screen == null:
		return
	var total := screen.page_count()
	_expect(total >= 4 and screen.page == total - 1 - (total - 1) % 2 and InputManager.is_open(InputManager.Context.POPUP),
		"neueste Doppelseite (%d von %d)" % [screen.page + 1, total])
	await _shot("diary_newest")
	screen.turn(-1)
	await _frames(2)
	_expect(screen.page == total - 1 - (total - 1) % 2 - 2, "zurückblättern")
	screen.show_page(0)
	await _frames(2)
	await _shot("diary_first")
	screen.turn(-1)
	_expect(screen.page == 0 and (screen.get_node("%Previous") as TextureButton).disabled, "vor der ersten Seite geht nichts")

	# Suche: erste Fundstelle, Trefferleiste, weiter und ringsum
	var term := "Salamanderstein"
	var found: bool = await screen.find(term)
	await _frames(2)
	var hits := screen.hits.size()
	_expect(found and hits >= 14 and screen.hit == 0 and screen.page == screen.page_of(screen.hits[0].x, screen.hits[0].y) - screen.page_of(screen.hits[0].x, screen.hits[0].y) % 2
		and (screen.get_node("%HitText") as Label).visible, "Suche: erste Fundstelle, Leiste (%d Treffer)" % hits)
	await _shot("diary_search")
	screen.step_hit(-1)
	_expect(screen.hit == hits - 1, "Treffer rückwärts ringsum")
	screen.step_hit(1)
	_expect(screen.hit == 0, "Treffer vorwärts")
	screen.end_search()
	_expect(screen.hits.is_empty() and not (screen.get_node("%HitText") as Label).visible, "Suche beendet")

	# eigener Eintrag schreiben, übernehmen, über das Kreuz löschen
	var count := world.diary.size()
	screen.start_writing()
	await _frames(2)
	(screen.get_node("%Writer") as TextEdit).text = "Heute hat Durin zu viel Bier getrunken."
	await _shot("diary_writing")
	screen.close()
	await _frames(4)
	_answer(true)
	await _frames(4)
	_expect(world.diary.size() == count + 1 and world.diary.back().own and str(world.diary.back().id).begins_with("own."),
		"eigener Eintrag übernommen (%s)" % world.diary.back().get("id"))
	await _frames(2)
	Ui.diary()
	await _frames(4)
	screen = _screen()
	await _shot("diary_own")
	var own_id := str(world.diary.back().id)
	screen._on_meta_clicked(DiaryScreen.DELETE_META + own_id)
	await _frames(4)
	_answer(true)
	await _frames(4)
	_expect(world.diary.size() == count and not world.diary.any(func(e: Dictionary) -> bool: return e.id == own_id),
		"eigener Eintrag gelöscht")
	# Knopf „Übernehmen“ (nur beim Schreiben sichtbar) und Strg+Enter übernehmen ohne Rückfrage (PT27)
	screen.start_writing()
	await _frames(2)
	var accept := screen.get_node("%Accept") as Button
	var shown := accept.visible
	(screen.get_node("%Writer") as TextEdit).text = "Erster Versuch."
	accept.pressed.emit()
	await _frames(2)
	var by_button: bool = world.diary.size() == count + 1 and world.diary.back().text == "Erster Versuch." \
			and not screen.writing and not accept.visible
	screen.start_writing()
	await _frames(2)
	var writer := screen.get_node("%Writer") as TextEdit
	writer.text = "Zweiter Versuch."
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.ctrl_pressed = true
	enter.pressed = true
	screen._on_writer_input(enter)
	await _frames(2)
	_expect(shown and by_button and world.diary.size() == count + 2 and world.diary.back().text == "Zweiter Versuch."
			and not Ui.get_children().any(func(c: Node) -> bool: return c is PopupQuestion),
			"Übernehmen-Knopf und Strg+Enter ohne Rückfrage")
	for i in 2:
		world.diary.pop_back()
	InputManager.action_pressed.emit(&"game_menu", InputManager.Context.POPUP)
	await _frames(4)
	_expect(_screen() == null and not InputManager.is_open(InputManager.Context.POPUP),
		"Esc schließt (Bildschirm %s, Fenster %d)" % [_screen(), Ui.open_windows])


## Würfelprotokoll (A117): der Knopf erscheint nur modern, schaltet um und zurück; ein volles Protokoll öffnet schnell
func _check_rolls(world: WorldState) -> void:
	print("Würfelprotokoll")
	Settings.rules.rolls_not_logged = false
	var hero: Hero = GameState.active().members[0]
	for i in RollLog.MAX_ENTRIES:
		if i % 5 == 0:
			GameState.rules.checks.skill(hero, "Klettern", 0)
		elif i % 5 == 1:
			world.change_favour(1 + i % 12, 10)
		else:
			GameState.rules.dice.about("%s, Dumpfschädel, Ansteckung (%d)" % [hero.character_name, i], 5).roll(100)
		if i % 200 == 0:
			World.clock.advance(9 * 3600)
	Ui.diary()
	await _frames(4)
	var screen := _screen()
	var button := screen.get_node("%Rolls") as TextureButton
	_expect(button.visible, "Knopf sichtbar")
	var started := Time.get_ticks_msec()
	button.button_pressed = true
	var took := Time.get_ticks_msec() - started
	await _frames(2)
	_expect(screen.showing_rolls and screen.page_count() > 40 and took < 1500, "%d Seiten in %d ms" % [screen.page_count(), took])
	await _shot("diary_rolls")
	_expect((screen.get_node("%Write") as TextureButton).disabled, "Schreiben gesperrt")
	await screen.find(hero.character_name)
	_expect(not screen.hits.is_empty(), "Suche im Protokoll")
	button.button_pressed = false
	await _frames(2)
	_expect(not screen.showing_rolls and screen.hits.is_empty() and not (screen.get_node("%Write") as TextureButton).disabled,
		"zurück zu den Einträgen")
	screen.close()
	await _frames(4)
	Settings.rules.rolls_not_logged = true
	Ui.diary()
	await _frames(4)
	_expect(not (_screen().get_node("%Rolls") as TextureButton).visible, "DSA2: kein Knopf")
	_screen().close()
	await _frames(4)


## Gegner im Tagebuch (A97, ES-1): je Art einmal, nach dem Alphabet, eigener Knopf
func _check_enemies(world: WorldState) -> void:
	print("Gegner im Tagebuch")
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	world.enemy_notes.clear()
	Ui.diary()
	await _frames(4)
	var screen := _screen()
	var button := screen.get_node("%Enemies") as TextureButton
	button.button_pressed = true
	await _frames(2)
	_expect(button.visible and screen.showing_enemies and screen.page_count() == 1, "leerer Abschnitt mit Hinweis")
	screen.close()
	await _frames(4)
	var files := DirAccess.get_files_at("res://assets/nlt/fight/enemies")
	var count := 0
	for file in files:
		if not file.ends_with(".tres") or count >= 24:
			continue
		var figure := FightEnemy.new()
		figure.enemy = load("res://assets/nlt/fight/enemies/" + file)
		figure.max_life = 20
		var first := EnemyNotes.record(figure)
		if not first or EnemyNotes.record(figure):
			_expect(false, "%s: erste Lesung ja, zweite nein" % file)
		figure.free()
		count += 1
	_expect(world.enemy_notes.size() == count, "%d Gegnerarten gelesen" % count)
	var titles := EnemyNotes.entries().map(func(entry: Dictionary) -> String: return entry.title)
	var sorted := titles.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	_expect(titles == sorted, "nach dem Alphabet")
	Ui.diary()
	await _frames(4)
	screen = _screen()
	(screen.get_node("%Enemies") as TextureButton).button_pressed = true
	await _frames(2)
	_expect(screen.page_count() > 4 and (screen.get_node("%Write") as TextureButton).disabled, "%d Seiten, Schreiben gesperrt" % screen.page_count())
	await _shot("diary_enemies")
	(screen.get_node("%Rolls") as TextureButton).button_pressed = true
	await _frames(1)
	_expect(screen.showing_rolls and not screen.showing_enemies and not (screen.get_node("%Enemies") as TextureButton).button_pressed,
		"direkt zum Würfelprotokoll")
	(screen.get_node("%Rolls") as TextureButton).button_pressed = false
	screen.close()
	await _frames(4)
	Settings.rules.no_extra_probes = true
	Ui.diary()
	await _frames(4)
	_expect(not (_screen().get_node("%Enemies") as TextureButton).visible, "A97 an: kein Knopf")
	_screen().close()
	await _frames(4)
	Settings.rules.no_extra_probes = saved


func _screen() -> DiaryScreen:
	for child in Ui.get_children():
		if child is DiaryScreen and not child.is_queued_for_deletion():
			return child
	return null


func _answer(yes: bool) -> void:
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			(child.get_node("%Yes" if yes else "%No") as Button).pressed.emit()
			return
	_expect(false, "Frage offen")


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
