extends Node
## Optionsbildschirm (G9.3, aus dem Spielmenü): Vollbild mit Reitern, Lautstärken und Ein/Aus auf die Busse, Probe,
## Seiten Bild/Spiel/Proben/Regeln mit allen Regelvarianten, „Standard“ setzt eine Seite zurück, Zurück schließt;
## Bilder nach screens/options_*.png. Schreibt nichts in die Einstellungsdatei (vor „Zurück“ ist alles wie beim
## Öffnen). Braucht echtes Rendering:
##
##     Godot --path godot res://tests/CheckOptions.tscn

const NEEDS_RENDERING := true
const OUTPUT := "res://../screens/options_%s.png"

var _errors := 0


func _ready() -> void:
	var saved := Settings.snapshot()
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")),
		linear_to_db(Settings.music_volume)), "Bus Music folgt der Einstellung")
	_expect(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Ambience")) == &"Master"
		and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Ambience")),
		linear_to_db(Settings.ambience_volume)), "Umgebung mit eigenem Regler")
	var menu: GameMenu = load("res://ui/menus/GameMenu.tscn").instantiate()
	add_child(menu)
	menu.open()
	await _frames(3)
	await menu._show_options()
	var options: OptionsMenu = menu.get_node("%Options")
	_expect(options.visible and not menu.get_node("%MainPanel").visible and options.get_node("%SoundPage").visible,
		"Optionen als Vollbild, Seite Ton")
	_expect(not options.is_dirty(), "frisch geöffnet: nichts geändert")
	var sfx := options.get_node("%SfxVolume") as HSlider
	sfx.value = 0.2
	_expect(options.is_dirty() and is_equal_approx(Settings.sfx_volume, 0.2) and is_equal_approx(
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX")), linear_to_db(0.2))
		and (options.get_node("%SfxPercent") as Label).text == "20 %", "Geräusche auf 20 %: sofort, Anzeige 20 %")
	(options.get_node("%MusicOn") as CheckButton).button_pressed = false
	var music_bus := AudioServer.get_bus_index(&"Music")
	_expect(not Settings.music_on and AudioServer.is_bus_mute(music_bus)
		and not (options.get_node("%MusicVolume") as HSlider).editable, "Musik aus: Bus stumm, Schieber gesperrt")
	await _shot("sound")
	(options.get_node("%MusicOn") as CheckButton).button_pressed = true
	_expect(not AudioServer.is_bus_mute(music_bus) or Settings.music_volume <= 0.0, "Musik wieder an")
	await _check_sound_list(options)

	var names := ["display", "game", "checks", "rules"]
	for i in names.size():
		(options.get_node("Margin/Lines/Body/Tabs").get_child(i + 1) as Button).pressed.emit()
		await _frames(2)
		_expect(options.current_page() == i + 1, "Reiter %s" % names[i])
		await _shot(names[i])
	await _check_resolutions(options)
	await _check_keys(options, menu)
	_check_speeds(options)
	await _check_search(options)
	# Spielmodus jederzeit umstellbar (PT42): zu „Anfänger“ verteilt der Computer das Offene
	var mode_before := GameState.game_mode
	GameState.fill_demo_group()
	var riser: Hero = GameState.active().members[0]
	GameState.game_mode = GameState.GameMode.ADVANCED
	riser.open_attribute_raises += 1
	options._fill()
	var mode_choice := options.get_node("%GameMode") as OptionButton
	var shown_advanced := mode_choice.selected == GameState.GameMode.ADVANCED
	mode_choice.select(GameState.GameMode.BEGINNER)
	mode_choice.item_selected.emit(GameState.GameMode.BEGINNER)
	_expect(shown_advanced and GameState.game_mode == GameState.GameMode.BEGINNER
		and not GameState.rules.advancement.has_open_steps(riser), "Spielmodus umgestellt: Computer verteilt das Offene")
	GameState.game_mode = mode_before
	options._fill()
	var switches := options.get_node("%RuleList").find_children("*", "", true, false).filter(func(n: Node) -> bool:
		return n is RuleSwitch)
	# dazu der Sammelschalter der Sackgassen (G20.3)
	_expect(switches.size() == Settings.rules.option_names().size() + 1,
		"Regelseite mit allen %d Schiebeschaltern (nach Themen) und dem Sammelschalter" % Settings.rules.option_names().size())
	var master: RuleSwitch = switches.filter(func(n: RuleSwitch) -> bool: return n.option == RuleOptions.DEAD_ENDS)[0]
	var saved_dead_ends := RuleOptions.DEAD_END_OPTIONS.map(func(o: StringName) -> bool: return Settings.rules.get(o))
	Settings.rules.set_dead_ends(false)
	options._fill()
	master.toggle()
	_expect(Settings.rules.dead_ends_original() and master.is_dsa2(), "Sammelschalter setzt alle Sackgassen auf DSA2")
	var single: RuleSwitch = switches.filter(func(n: RuleSwitch) -> bool:
		return n.option == RuleOptions.DEAD_END_OPTIONS[0])[0]
	single.toggle()
	_expect(not master.is_dsa2() and not Settings.rules.get(RuleOptions.DEAD_END_OPTIONS[0])
		and Settings.rules.get(RuleOptions.DEAD_END_OPTIONS[1]), "Einzelschalter: Sammelschalter zeigt modern")
	for i in RuleOptions.DEAD_END_OPTIONS.size():
		Settings.rules.set(RuleOptions.DEAD_END_OPTIONS[i], saved_dead_ends[i])
	options._fill()
	# links = DSA2: ein Schalter auf DSA2 zeigt Settings.rules an, Umschalten setzt ihn aus
	var first: RuleSwitch = switches[0]
	var before: bool = Settings.rules.get(first.option)
	var text_before := first.description()
	first.toggle()
	_expect(Settings.rules.get(first.option) == (not before) and first.is_dsa2() == (not before), "Schiebeschalter schaltet die Regel")
	_expect(first.description() != text_before and first.description() in RuleOptions.SIDES[first.option],
		"Beschreibung wechselt mit dem Schalter")
	first.toggle()

	# Standard: Seite Ton zurück auf die Voreinstellung
	options.show_page(0)
	var defaults := Settings.defaults(["audio/sfx_volume"])
	options.restore_defaults()
	await _frames(4)
	_answer(menu, true)
	await _frames(4)
	_expect(is_equal_approx(Settings.sfx_volume, defaults["audio/sfx_volume"]) and is_equal_approx(sfx.value,
		Settings.sfx_volume), "Standard: Geräusche wieder %d %%" % roundi(Settings.sfx_volume * 100))

	# Tempo (G9.4): Textfenster Zeilen · (Stufe · 2 + 2) · 12 Takte zu 18,2 Hz, Kampf nach den Wartetakten
	Settings.text_speed = Settings.Speed.MEDIUM
	var medium_two := Settings.text_duration(2)
	Settings.text_speed = Settings.Speed.CLICK
	var click := Settings.text_duration(2)
	Settings.fight_speed = Settings.Speed.TURBO
	Settings.auto_fight_speed = Settings.Speed.SLOW
	_expect(is_equal_approx(medium_two, 2 * 6 * 12 / 18.2) and click == 0.0
		and is_equal_approx(Settings.fight_animation_factor(false), 8.0)
		and is_equal_approx(Settings.fight_animation_factor(true), 0.5)
		and is_equal_approx(Settings.fight_message_factor(true), 100.0 / 60.0),
		"Tempo: Textfenster %.1f s für 2 Zeilen (Mittel), bis zum Klick; Kampf Turbo ×8, Langsam ×0,5" % medium_two)
	Settings.restore(saved)
	# Zurück (vorher alles wie beim Öffnen, damit nichts gespeichert wird)
	Settings.restore(saved)
	options.open()
	_expect(not options.is_dirty(), "wieder wie beim Öffnen")
	options.back()
	await _frames(20)
	_expect(menu.get_node("%MainPanel").visible and not options.visible, "zurück ins Spielmenü")
	menu.close()
	Settings.restore(saved)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Erweitertes Tonmenü (Nutzerwunsch 19.12.2026): Liste der Umgebungsgeräusche, Ein/Aus, Pegel, Voreinstellungen
func _check_sound_list(options: OptionsMenu) -> void:
	(options.get_node("%AmbienceAdvanced") as Button).pressed.emit()
	var ambience := SoundLibrary.get_default().entries.filter(func(e: SoundEntry) -> bool: return e.bus == &"Ambience")
	var rows := options.get_node("%SoundList").get_children().filter(func(n: Node) -> bool: return n is HBoxContainer)
	_expect(options.get_node("%SoundListPage").visible and not options.get_node("%SoundPage").visible
		and rows.size() == ambience.size(), "Umgebung einzeln: %d Zeilen für %d Klänge" % [rows.size(), ambience.size()])
	var row: HBoxContainer = rows[0]
	var entry: SoundEntry = ambience[0]
	(row.get_child(1) as CheckButton).button_pressed = false
	_expect(entry.name in Settings.sounds_off and not (row.get_child(3) as HSlider).editable,
		"Klang aus: ausgegraut, im Spiel still")
	(row.get_child(1) as CheckButton).button_pressed = true
	(row.get_child(3) as HSlider).value = 1.5
	_expect(int(Settings.sound_levels.get(entry.name, 0)) == 150 and (row.get_child(5) as Label).text == "150 %",
		"Pegel 150 %")
	await _shot("sound_list")
	var preset: OptionButton = options.get_node("%SoundPreset")
	preset.select(1)
	preset.item_selected.emit(1)
	_expect(Settings.sound_levels.is_empty() and "ambience_tavern_1" in Settings.sounds_off
		and not "hero_death_male" in Settings.sounds_off, "Nur DSA2-Sounds: eigene Klänge aus")
	(options.get_node("%SoundPresetName") as LineEdit).text = "Prüfung"
	(options.get_node("%SoundPresetSave") as Button).pressed.emit()
	await _frames(2)
	preset.select(0)
	preset.item_selected.emit(0)
	_expect(Settings.sounds_off.is_empty() and Settings.sound_presets.has("Prüfung")
		and preset.item_count == 3 and preset.selected == 0, "Alle Sounds; eigene Voreinstellung gespeichert")
	preset.select(2)
	preset.item_selected.emit(2)
	_expect("ambience_tavern_1" in Settings.sounds_off and preset.selected == 2, "eigene Voreinstellung geladen")
	(options.get_node("%SoundListBack") as Button).pressed.emit()
	_expect(options.get_node("%SoundPage").visible and not options.get_node("%SoundListPage").visible, "zurück zu Ton")


## Fenstergröße (Nutzerwunsch 13.12.2026): korrekt skalierte Größen bis zum Bildschirm, mit „Alle“ die übrigen, nie
## größer als der Bildschirm; Auswahl ändert das Fenster, Vollbild sperrt die Auswahl, „Ziehbar“ setzt das Fenster-Flag
## PT57: Reiter Tasten – Taste belegen (Input Map sofort), dieselbe Taste wandert von einem anderen Befehl weg (Hinweis),
## mit Strg, Rechtsklick löscht, „Standard“ stellt die Voreinstellung aus project.godot wieder her
func _check_keys(options: OptionsMenu, menu: Node) -> void:
	(options.get_node("Margin/Lines/Body/Tabs").get_child(OptionsMenu.KEYS_PAGE) as Button).pressed.emit()
	await _frames(2)
	_expect(options.current_page() == OptionsMenu.KEYS_PAGE and options.get_node("%KeyList").get_child_count()
		== KeyBindings.actions().size() * (KeyBindings.SLOTS + 1), "Reiter Tasten mit allen Befehlen")
	await _shot("keys")
	var press := func(code: Key, ctrl := false) -> void:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = true
		options._input(event)
	var k_event := KeyBindings.event_of("K")
	options._start_capture("automap", 0)
	press.call(KEY_K)
	var bound := Settings.key_bindings.keys("automap")[0] == "K" and InputMap.event_is_action(k_event, &"automap", true)
	options._start_capture("diary", 0)
	press.call(KEY_K)
	var moved := Settings.key_bindings.keys("diary")[0] == "K" and not "K" in Settings.key_bindings.keys("automap") \
		and InputMap.event_is_action(k_event, &"diary", true) and not InputMap.event_is_action(k_event, &"automap", true) \
		and not (options.get_node("%Hint") as Label).text.is_empty()
	options._start_capture("pause", 2)
	press.call(KEY_K, true)
	var with_ctrl := "Ctrl+K" in Settings.key_bindings.keys("pause")
	# F170: Esc bricht die Eingabe ab, nur dem Spielmenü lässt es sich zuweisen
	var pause_before := Settings.key_bindings.keys("pause").duplicate()
	options._start_capture("pause", 0)
	press.call(KEY_ESCAPE)
	_expect(options._capturing.is_empty() and Settings.key_bindings.keys("pause") == pause_before
		and "Escape" in Settings.key_bindings.keys("game_menu"), "Esc bricht die Tasteneingabe ab")
	options._start_capture("game_menu", 0)
	press.call(KEY_ESCAPE)
	_expect("Escape" in Settings.key_bindings.keys("game_menu"), "Esc für das Spielmenü zuweisbar")
	var buttons: Array = options._key_buttons["pause"]
	var shown: String = (buttons[2] as Button).text
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	(buttons[2] as Button).gui_input.emit(right)
	var cleared := not "Ctrl+K" in Settings.key_bindings.keys("pause")
	await _shot("keys_changed")
	options.restore_defaults()
	await _frames(4)
	_answer(menu, true)
	await _frames(4)
	var reset := Settings.key_bindings.keys("automap") == KeyBindings.default_keys("automap") \
		and Settings.key_bindings.keys("diary") == KeyBindings.default_keys("diary") \
		and InputMap.event_is_action(KeyBindings.event_of("F6"), &"automap", true) \
		and not InputMap.event_is_action(k_event, &"diary", true)
	print("  | Tasten: belegt %s, gewandert %s, mit Strg %s („%s“), gelöscht %s, Standard %s" % [bound, moved, with_ctrl,
		shown, cleared, reset])
	_expect(bound and moved and with_ctrl and shown == "Strg+K" and cleared and reset,
		"Tasten belegen, wandern, Strg, löschen, Standard")


## PT50: Suche über alle Reiter – Treffer mit Reiter und Name, auch über den Hinweis; Klick zeigt den Reiter; leeres
## Suchfeld zurück zum vorigen Reiter; nichts gefunden
## Faktor eintippen, ohne Eingabetaste; mit Komma und über der Grenze
func _check_speeds(options: OptionsMenu) -> void:
	for pair: Array in [["%SleepSpeed", "sleep_speed"], ["%TravelSpeed", "travel_speed"]]:
		var box: SpinBox = options.get_node(pair[0])
		var before: float = Settings.get(pair[1])
		_expect(is_equal_approx(box.value, before), "%s zeigt den Wert (%s)" % [pair[1], box.get_line_edit().text])
		for entry: Array in [["7,5", 7.5], ["4.2", 4.2], ["900", 50.0]]:
			box.get_line_edit().text = entry[0]
			box.apply()
			_expect(is_equal_approx(Settings.get(pair[1]), entry[1]), "%s: „%s“ eingetippt" % [pair[1], entry[0]])
		box.value = before


func _check_search(options: OptionsMenu) -> void:
	options.show_page(1)
	var search: LineEdit = options.get_node("%Search")
	search.text = "tooltip"
	search.text_changed.emit(search.text)
	await _frames(3)
	var results: Node = options.get_node("%SearchResults")
	var texts: Array = results.get_children().filter(func(child: Node) -> bool: return not child.is_queued_for_deletion()) \
		.map(func(button: Button) -> String: return button.text)
	await _shot("search")
	var found: bool = options.get_node("%SearchPage").visible and texts.any(func(text: String) -> bool:
		return text.contains("Spiel") and text.contains("Tooltips der Symbole"))
	# über den Hinweis: „Höchstlast“ steht in keinem Namen der Spiel-Seite, aber in Regeln; „Tempo“ im Hinweis
	search.text = "Strg"
	search.text_changed.emit(search.text)
	await _frames(3)
	var keys_hit: bool = options.search_entries("strg").any(func(hit: Dictionary) -> bool:
		return hit.page == OptionsMenu.KEYS_PAGE)
	search.text = "xyzxyz"
	search.text_changed.emit(search.text)
	await _frames(3)
	var none: bool = (options.get_node("%SearchTitle") as Label).text.contains("Keine")
	search.text = "tooltip"
	search.text_changed.emit(search.text)
	await _frames(3)
	var first: Button = null
	for child in results.get_children():
		if not child.is_queued_for_deletion() and (child as Button).text.contains("Tooltips der Symbole"):
			first = child
	if first != null:
		first.pressed.emit()
	await _frames(4)
	var jumped: bool = options.current_page() == 2 and options.get_node("%GamePage").visible and search.text.is_empty()
	search.text = "to"
	search.text_changed.emit(search.text)
	await _frames(2)
	search.text = ""
	search.text_changed.emit(search.text)
	await _frames(2)
	var back: bool = options.current_page() == 2 and not options.get_node("%SearchPage").visible
	print("  | Suche: %s" % [texts])
	_expect(found and keys_hit and none and jumped and back, "Suche: Treffer %s, Tasten %s, keine %s, Sprung %s, zurück %s"
		% [found, keys_hit, none, jumped, back])


func _check_resolutions(options: OptionsMenu) -> void:
	var saved := Settings.snapshot()
	var full_hd := Vector2i(1920, 1080)
	_expect(Settings.resolutions(false, full_hd) == [Vector2i(640, 360), Vector2i(1280, 720), full_hd],
		"Full HD: 640 × 360, 1280 × 720, 1920 × 1080")
	var uhd := Settings.resolutions(false, Vector2i(3840, 2160))
	_expect(uhd.size() == 6 and uhd[-1] == Vector2i(3840, 2160) and uhd.all(Settings.is_scaled), "4K: sechs Vielfache bis 3840 × 2160")
	var all := Settings.resolutions(true, Vector2i(2560, 1440))
	_expect(Vector2i(1600, 900) in all and Vector2i(2560, 1440) in all and Vector2i(1366, 768) in all
		and Vector2i(1920, 1200) in all and not Vector2i(3440, 1440) in all and all.all(func(s: Vector2i) -> bool: return s.x <= 2560 and s.y <= 1440),
		"Alle Auflösungen: übliche und die des Bildschirms, keine größer (%d Einträge)" % all.size())
	Settings.all_resolutions = false
	Settings.resolution = full_hd
	_expect(Settings.fitted_resolution(Vector2i(1366, 768)) == Vector2i(1280, 720)
		and Settings.fitted_resolution(Vector2i(1920, 1080)) == full_hd, "nie größer als der Bildschirm: 1366 × 768 → 1280 × 720")
	Settings.resolution = Vector2i(1600, 900)
	_expect(Settings.fitted_resolution(full_hd) == Vector2i(1280, 720), "ohne „Alle“: 1600 × 900 → 1280 × 720")
	Settings.all_resolutions = true
	_expect(Settings.fitted_resolution(full_hd) == Vector2i(1600, 900), "mit „Alle“: 1600 × 900 bleibt")

	Settings.restore(saved)
	Settings.fullscreen = false
	Settings.all_resolutions = false
	options._fill()
	var choice := options.get_node("%Resolution") as OptionButton
	var scaled_count := choice.item_count
	(options.get_node("%AllResolutions") as CheckButton).button_pressed = true
	_expect(choice.item_count > scaled_count and Settings.all_resolutions, "Haken „Alle“: %d statt %d Größen"
		% [choice.item_count, scaled_count])
	(options.get_node("%AllResolutions") as CheckButton).button_pressed = false
	for i in choice.item_count:
		if choice.get_item_metadata(i) == Vector2i(1280, 720):
			choice.select(i)
			choice.item_selected.emit(i)
	await _frames(5)
	_expect(Settings.resolution == Vector2i(1280, 720) and DisplayServer.window_get_size() == Vector2i(1280, 720)
		and choice.get_item_text(choice.selected) == "1280 × 720 (×2)", "Auswahl 1280 × 720 (×2): Fenster folgt")
	(options.get_node("%ResizableWindow") as CheckButton).button_pressed = true
	_expect(not DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED), "Fenster ziehbar")
	(options.get_node("%ResizableWindow") as CheckButton).button_pressed = false
	_expect(DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED), "Fenster nicht ziehbar")
	Settings.fullscreen = true
	options._fill()
	_expect(choice.disabled, "Vollbild: Auswahl gesperrt")
	Settings.restore(saved)
	Settings.apply_display()
	options._fill()
	await _frames(5)


func _answer(_menu: Node, yes: bool) -> void:
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			(child.get_node("%Yes" if yes else "%No") as Button).pressed.emit()
			return
	_expect(false, "Frage offen")


func _shot(suffix: String) -> void:
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % suffix))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
