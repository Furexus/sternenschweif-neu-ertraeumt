class_name OptionsMenu
extends Control
## Optionsbildschirm (G9.3, Nutzerentscheidungen 07.11.2026): Vollbild im Holzrahmen, links die Reiter Ton, Bild, Spiel,
## Proben, Regeln, rechts die Seite, unten ein Hinweis zum Element unter der Maus, „Standard“ (die Seite auf die
## Voreinstellung, mit Rückfrage) und „Zurück“. Aufbau, Texte und Hinweise (`tooltip_text`) stehen in `OptionsMenu.tscn`,
## Aussehen in `ui/themes/options_theme.tres` (eigene Pixelgrafiken `tools/optionen_grafik.py`); das Skript verbindet die
## Elemente mit `Settings`. Nur die Schalter der Regelvarianten entstehen hier (ihre Zahl folgt `RuleOptions`).
##
## Bild: Vollbild, Fenstergröße (korrekt skalierte Vielfache von 640 × 360, mit „Alle Bildschirmauflösungen zulassen“ auch
## andere), Fenster ziehbar (Nutzerwunsch 13.12.2026, `docs/regeln/SPEICHERN_LADEN.md` 1.1).
## Spiel: Sprache (G17) – „Automatisch“ und jede übersetzte Sprache; die Steuerelemente übersetzen sich sofort.
## Ton: Musik, Geräusche, Umgebung, Sprache je mit Ein/Aus, Lautstärke und – bei Geräuschen und Sprache –
## „Probe hören“; Sprache als Text, Schrittgeräusche. „Geräusche …“ und „Umgebung …“ öffnen die Liste aller Klänge
## dieses Busses (Nutzerwunsch 19.12.2026): je Klang Pegel 0–150 % (100 % = wie vorgesehen), ein/aus (aus = ausgegraut,
## im Spiel nicht gespielt) und Probe hören auf dem eingestellten Pegel; Voreinstellungen „Alle Sounds“, „Nur
## DSA2-Sounds“ und eigene (speichern, laden, löschen; alles in `settings.cfg`). Spiel: Textdarstellung, manueller Kampf, Computerkampf
## (Turbo/Schnell/Mittel/Langsam; wirken mit G9.4), Spielmodus zur Ansicht (er gehört zum Spielstand).
##
## Änderungen wirken sofort und werden beim Verlassen gespeichert (keine Speichern-Taste).

## Zurück ins Spiel- bzw. Hauptmenü
signal closed

const SKY_STYLES := ["Klassisch (wie im Original)", "Modern"]  # TR
const SHOP_STYLES := ["DSA2 (wie im Original)", "Modern (Liste)"]  # TR
const DUNGEON_LIGHTS := ["Wie im Original", "Modern (Fackel, Flim Flam)"]  # TR
const FIRE_STYLES := ["DSA2 (Textur)", "Modern (Shader)"]  # TR
const SPELL_STYLES := ["Wie im Original", "Modern"]  # TR
const PRESETS := ["DSA2 (wie im Original)", "Regelwerk", "Empfohlen", "Eigene"]  # TR
const SPEEDS := ["Turbo", "Schnell", "Mittel", "Langsam"]  # TR
const TEXT_SPEEDS := ["Turbo", "Schnell", "Mittel", "Langsam", "Bis zum Klick"]  # TR
## Spielmodus in der Reihenfolge von `GameState.GameMode`
const GAME_MODES := ["Anfänger", "Fortgeschritten"]  # TR
## Zufall der Würfel in der Reihenfolge von `Settings.DiceSeed`
const SEED_MODES := ["Wechselnd", "Mit dem Spielstand", "Fest"]  # TR
const TEXT_DEFAULTS := "Alle Einstellungen der Seite „%s“ auf die Voreinstellung zurücksetzen?"
const TEXT_AUTOMATIC := "Automatisch (Systemsprache)"
## Namen der Sprachen in ihrer eigenen Sprache (werden nicht übersetzt)
const LANGUAGE_NAMES := {"de": "Deutsch", "en": "English", "fr": "Français", "es": "Español", "it": "Italiano"}
## Probe der Geräusche (FX-Nummer) und der Sprache (Eintrag in SPEECH.DAT) wie im Original:
## Geräusch 0xAA, Sprachprobe 5 (GROWL0)
const PROBE_FX := 0xAA
## Reiter „Schwierigkeit“ (G13.1d): bearbeitet `GameState.difficulty` (Spielstand), nicht `Settings`
const DIFFICULTY_PAGE := 5
const KEYS_PAGE := 6
const TEXT_PRESS_KEY := "Taste drücken …"
## Suche (PT50): ab so vielen Zeichen
const SEARCH_MIN := 2
const TEXT_SEARCH_HITS := "Treffer für „%s“: %d"
const TEXT_SEARCH_NONE := "Keine Einstellung zu „%s“ gefunden."
const SEARCH_FLASH := Color(1.0, 0.85, 0.3)
const TEXT_KEY_MOVED := "„%s“ lag bisher auf „%s“ und ist dort entfernt."
const TEXT_KEY_TOOLTIP := "Klick: neue Taste. Rechtsklick: Taste löschen."
const PROBE_SPEECH := 5
## Voreinstellungen der Klangliste (danach die eigenen des Spielers)
const SOUND_PRESETS := ["Alle Sounds", "Nur DSA2-Sounds"]  # TR
const TEXT_SOUND_LIST := {&"SFX": "Geräusche einzeln", &"Ambience": "Umgebungsgeräusche einzeln"}  # TR
const TEXT_PRESET_EXISTS := "Die Voreinstellung „%s“ gibt es schon. Überschreiben?"
const TEXT_PRESET_DELETE := "Die Voreinstellung „%s“ löschen?"
## Kategorien des Klangkatalogs (Überschriften der Klangliste, nur für die Übersetzung)
const SOUND_CATEGORIES := ["Held", "Kampf", "Zauber", "Erkundung", "Ereignisse", "Reise", "Taverne", "Oberfläche",  # TR
	"Wetter", "Schritte", "Umgebung", "Gebäude", "Unbekannt"]  # TR
## Lautsprecher links und rechts der Schieber (wie bei den Kanälen)
const SPEAKER_LOW := preload("res://assets/eigen/ui/options/speaker_low.png")
const SPEAKER_HIGH := preload("res://assets/eigen/ui/options/speaker_high.png")
## Ausgeschalteter Klang in der Liste
const OFF_COLOR := Color(0.55, 0.5, 0.45)

## Seite → Schlüssel in `Settings` („abschnitt/name“, für „Standard“)
var _page_keys := {}
var _saved := {}
var _busy := false
var _filling := false
## Klangliste: angezeigter Bus, Probe-Abspieler und der Klang, der gerade zur Probe läuft
var _list_bus := &"SFX"
var _preview: AudioStreamPlayer
var _preview_entry: SoundEntry
## Zuletzt gewählte Voreinstellung (passen mehrere zur Auswahl, bleibt sie gewählt)
var _chosen_preset := -1

@onready var _tabs: Array[Button] = [%TabSound, %TabDisplay, %TabGame, %TabChecks, %TabRules, %TabDifficulty,
	%TabKeys]
@onready var _pages: Array[Control] = [%SoundPage, %DisplayPage, %GamePage, %ChecksPage, %RulesPage, %DifficultyPage,
	%KeysPage]
## Tastenbelegung (PT57): je Befehl die Knöpfe der Tasten; ein Knopf wartet auf eine Taste ([Aktion, Platz] oder leer)
var _key_buttons: Dictionary = {}
var _capturing: Array = []
## Zuletzt gezeigter Reiter vor der Suche
var _page_before_search := 0


func _ready() -> void:
	for i in _tabs.size():
		_tabs[i].pressed.connect(show_page.bind(i))
	_connect_channel("music", %MusicOn, %MusicVolume, %MusicPercent)
	_connect_channel("sfx", %SfxOn, %SfxVolume, %SfxPercent)
	_connect_channel("ambience", %AmbienceOn, %AmbienceVolume, %AmbiencePercent)
	_connect_channel("voice", %VoiceOn, %VoiceVolume, %VoicePercent)
	%SfxProbe.pressed.connect(func() -> void: Audio.play_fx(PROBE_FX))
	%VoiceProbe.pressed.connect(func() -> void: Audio.play_speech(PROBE_SPEECH))
	for probe: BaseButton in [%SfxProbe, %VoiceProbe]:
		probe.set_meta(Audio.NO_CLICK, true)
	%SfxAdvanced.pressed.connect(show_sound_list.bind(&"SFX"))
	%AmbienceAdvanced.pressed.connect(show_sound_list.bind(&"Ambience"))
	%SoundListBack.pressed.connect(func() -> void: show_page(0))
	%SoundPreset.item_selected.connect(_on_sound_preset)
	%SoundPresetSave.pressed.connect(_save_sound_preset)
	%SoundPresetDelete.pressed.connect(_delete_sound_preset)
	%SoundList.theme = theme
	_preview = AudioStreamPlayer.new()
	add_child(_preview)
	_connect_toggle(%Subtitles, "subtitles")
	_connect_toggle(%Footsteps, "footsteps")
	_connect_toggle(%Tooltips, "tooltips")
	_connect_toggle(%IconTooltips, "icon_tooltips")
	_connect_toggle(%AutoUpdate, "auto_update")
	_connect_toggle(%Fullscreen, "fullscreen", _apply_window)
	_connect_toggle(%AllResolutions, "all_resolutions", _apply_window)
	_connect_toggle(%ResizableWindow, "resizable_window", _apply_window)
	%Resolution.item_selected.connect(func(index: int) -> void:
		if _filling:
			return
		Settings.resolution = %Resolution.get_item_metadata(index)
		_apply_window())
	_connect_toggle(%HdPortraits, "hd_portraits")
	_connect_toggle(%HdTextures, "hd_textures")
	_connect_toggle(%PaletteLimit, "palette_limit")
	_connect_toggle(%ExtendedAnimations, "extended_animations")
	(%ExtendedAnimations as Control).get_parent().visible = BobPlayer.has_extensions()
	_connect_toggle(%NativeAnimationSize, "native_animation_size")
	_connect_toggle(%EquipAnimations, "equip_animations")
	_connect_toggle(%CheckDice, "check_dice")
	_connect_toggle(%CheckDiceSound, "check_dice_sound")
	_connect_toggle(%HiddenChecksOpen, "hidden_checks_open")
	_connect_choice(%SkyStyle, "sky_style", SKY_STYLES)
	_connect_choice(%DungeonLight, "dungeon_light", DUNGEON_LIGHTS)
	_connect_choice(%FireStyle, "fire_style", FIRE_STYLES)
	_connect_choice(%SpellStyle, "spell_style", SPELL_STYLES)
	_connect_choice(%TextSpeed, "text_speed", TEXT_SPEEDS)
	_connect_choice(%ShopStyle, "shop_style", SHOP_STYLES)
	_connect_choice(%FightSpeed, "fight_speed", SPEEDS)
	_connect_choice(%AutoFightSpeed, "auto_fight_speed", SPEEDS)
	_connect_choice(%SeedMode, "dice_seed_mode", SEED_MODES)
	%SeedMode.item_selected.connect(func(_index: int) -> void:
		%SeedValue.editable = Settings.dice_seed_mode == Settings.DiceSeed.FIXED)
	%SeedValue.value_changed.connect(func(value: float) -> void:
		if not _filling:
			Settings.dice_seed = roundi(value))
	for pair in [[%SleepSpeed, "sleep_speed"], [%TravelSpeed, "travel_speed"]]:
		(pair[0] as SpinBox).value_changed.connect(func(value: float) -> void:
			if not _filling:
				Settings.set(pair[1], value))
	# Spielmodus jederzeit umstellbar (PT42); zu „Anfänger“ verteilt der Computer gleich alles Offene
	for item: String in GAME_MODES:
		%GameMode.add_item(I18n.t(item))
	%GameMode.item_selected.connect(func(index: int) -> void:
		if not _filling:
			set_game_mode(index as GameState.GameMode))
	for item: String in PRESETS:
		%Preset.add_item(I18n.t(item))
	%Preset.item_selected.connect(func(index: int) -> void:
		if _filling:
			return
		Settings.rules.apply_preset(index as RuleOptions.Preset)
		_fill())
	%Language.item_selected.connect(func(index: int) -> void:
		if _filling:
			return
		Settings.language = str(%Language.get_item_metadata(index))
		Settings.apply_language())
	%Search.text_changed.connect(_search)
	%Defaults.pressed.connect(restore_defaults)
	%Back.pressed.connect(back)
	_page_keys = {
		0: ["audio/music_on", "audio/sfx_on", "audio/ambience_on", "audio/voice_on", "audio/music_volume",
			"audio/sfx_volume", "audio/ambience_volume", "audio/voice_volume", "audio/subtitles", "display/footsteps",
			"audio/sound_levels", "audio/sounds_off"],
		1: ["display/fullscreen", "display/resolution", "display/all_resolutions", "display/resizable_window",
			"display/hd_portraits", "display/hd_textures", "display/sky_style", "display/dungeon_light", "display/fire_style", "display/spell_style", "display/palette_limit",
			"display/extended_animations", "display/native_animation_size", "display/equip_animations"],
		2: ["game/language", "game/text_speed", "game/fight_speed", "game/auto_fight_speed", "game/sleep_speed", "game/travel_speed", "game/tooltips", "game/icon_tooltips", "game/auto_update",
			"game/shop_style", "game/dice_seed_mode", "game/dice_seed"],
		3: ["display/check_dice", "display/check_dice_sound", "display/hidden_checks_open"],
		4: Array(Settings.rules.option_names() + RuleOptions.VALUE_NAMES).map(func(n: StringName) -> String:
			return "rules/" + n),
	}
	_page_keys[KEYS_PAGE] = Array(KeyBindings.actions()).map(func(action: String) -> String:
		return Settings.KEYS_SECTION + "/" + action)
	_build_rules()
	_build_keys()
	_hint_on_hover(self)


## Erste Seite zeigen, Werte eintragen
func open() -> void:
	%Search.text = ""
	_saved = Settings.snapshot()
	_fill()
	show_page(0)
	%Hint.text = ""


func show_page(index: int) -> void:
	_stop_capture()
	%SoundListPage.visible = false
	%SearchPage.visible = false
	_stop_preview()
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)


func current_page() -> int:
	if %SoundListPage.visible:
		return 0
	for i in _pages.size():
		if _pages[i].visible:
			return i
	return 0


func is_dirty() -> bool:
	return Settings.snapshot() != _saved


## Zurück: Einstellungen speichern (falls geändert) und schließen
func back() -> void:
	if _busy:
		return
	for box: SpinBox in [%SeedValue, %SleepSpeed, %TravelSpeed]:
		box.apply()   # eingetippt, aber noch nicht bestätigt
	_stop_capture()
	_stop_preview()
	if is_dirty():
		Settings.save_settings()
		_saved = Settings.snapshot()
		# Regeln mit Wirkung auf gespeicherte Werte nachführen (A78 Mondsichelamulett, A86 Kraftgürtel)
		for hero in GameState.all_heroes():
			hero.update_crescent_amulet()
			hero.update_power_belt()
	closed.emit()


## „Standard“: die angezeigte Seite auf die Voreinstellung (mit Rückfrage)
func restore_defaults() -> void:
	if _busy or %SearchPage.visible:
		return
	_busy = true
	var page := current_page()
	if not await Ui.confirm(tr(TEXT_DEFAULTS) % tr(_tabs[page].text)):
		pass
	elif page == DIFFICULTY_PAGE:
		# gehört zum Spiel, nicht zu den Einstellungen: zurück auf „Mittel“
		GameState.difficulty.select(Difficulty.Level.NORMAL)
		_fill()
	else:
		Settings.restore(Settings.defaults(PackedStringArray(_page_keys[page])))
		Settings.apply_display()
		Settings.apply_language()
		_fill()
	_busy = false


## Liste der Befehle mit je `KeyBindings.SLOTS` Tastenknöpfen (PT57)
func _build_keys() -> void:
	var styles := {}
	for state: Array in [[&"normal", Color(0.45, 0.32, 0.2)], [&"hover", Color(0.85, 0.7, 0.4)],
			[&"pressed", Color(0.95, 0.85, 0.3)]]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.1, 0.06, 0.03, 0.85)
		style.set_border_width_all(1)
		style.border_color = state[1]
		style.content_margin_left = 3
		style.content_margin_right = 3
		styles[state[0]] = style
	for action in KeyBindings.actions():
		var label := Label.new()
		label.text = KeyBindings.command_name(action)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		%KeyList.add_child(label)
		var buttons: Array[Button] = []
		for slot in KeyBindings.SLOTS:
			var button := Button.new()
			button.custom_minimum_size = Vector2(92, 16)
			button.focus_mode = Control.FOCUS_NONE
			button.clip_text = true
			button.tooltip_text = TEXT_KEY_TOOLTIP
			for state: StringName in styles:
				button.add_theme_stylebox_override(state, styles[state])
			button.pressed.connect(_start_capture.bind(action, slot))
			button.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
					_stop_capture()
					Settings.key_bindings.assign(action, slot, "")
					_fill_keys())
			%KeyList.add_child(button)
			buttons.append(button)
		_key_buttons[action] = buttons
	_fill_keys()


func _fill_keys() -> void:
	for action: String in _key_buttons:
		var keys := Settings.key_bindings.keys(action)
		var buttons: Array[Button] = _key_buttons[action]
		for slot in buttons.size():
			var waiting := _capturing == [action, slot]
			buttons[slot].text = I18n.t(TEXT_PRESS_KEY) if waiting \
				else KeyBindings.display_text(keys[slot]) if slot < keys.size() else ""


func _start_capture(action: String, slot: int) -> void:
	_capturing = [action, slot]
	_fill_keys()


func _stop_capture() -> void:
	if _capturing.is_empty():
		return
	_capturing = []
	_fill_keys()


## Wartet ein Knopf auf eine Taste, gehört ihm der nächste Tastendruck (auch die Spieltasten); Esc und ein
## Mausklick anderswo brechen ab
func _input(event: InputEvent) -> void:
	if _capturing.is_empty() or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		_stop_capture()
		return
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo or KeyBindings.is_modifier(key.keycode):
		return
	var action: String = _capturing[0]
	var slot: int = _capturing[1]
	_capturing = []
	# Esc bricht ab (F170); nur dem Spielmenü, dessen Taste es ist, lässt es sich zuweisen
	if key.keycode == KEY_ESCAPE and action != "game_menu":
		_fill_keys()
		return
	var text := KeyBindings.text_of(key)
	var previous := Settings.key_bindings.assign(action, slot, text)
	_fill_keys()
	if not previous.is_empty():
		%Hint.text = I18n.t(TEXT_KEY_MOVED) % [KeyBindings.display_text(text), KeyBindings.command_name(previous)]


## Alle Elemente aus `Settings` füllen (ohne ihre Signale)
func _fill() -> void:
	_filling = true
	_fill_keys()
	for channel: String in ["music", "sfx", "ambience", "voice"]:
		var prefix := channel.capitalize()
		(get_node("%" + prefix + "On") as CheckButton).set_pressed_no_signal(Settings.get(channel + "_on"))
		var slider := get_node("%" + prefix + "Volume") as HSlider
		slider.set_value_no_signal(Settings.get(channel + "_volume"))
		_set_channel_enabled(slider, Settings.get(channel + "_on"))
		(get_node("%" + prefix + "Percent") as Label).text = "%d %%" % roundi(slider.value * 100)
	for pair in [[%Subtitles, "subtitles"], [%Footsteps, "footsteps"], [%Fullscreen, "fullscreen"], [%Tooltips, "tooltips"], [%IconTooltips, "icon_tooltips"], [%AutoUpdate, "auto_update"],
				[%AllResolutions, "all_resolutions"], [%ResizableWindow, "resizable_window"],
			[%HdPortraits, "hd_portraits"], [%HdTextures, "hd_textures"], [%PaletteLimit, "palette_limit"], [%CheckDice, "check_dice"],
			[%ExtendedAnimations, "extended_animations"], [%NativeAnimationSize, "native_animation_size"], [%EquipAnimations, "equip_animations"],
			[%CheckDiceSound, "check_dice_sound"], [%HiddenChecksOpen, "hidden_checks_open"]]:
		(pair[0] as CheckButton).set_pressed_no_signal(Settings.get(pair[1]))
	for pair in [[%SkyStyle, "sky_style"], [%DungeonLight, "dungeon_light"], [%FireStyle, "fire_style"], [%SpellStyle, "spell_style"], [%TextSpeed, "text_speed"], [%ShopStyle, "shop_style"], [%FightSpeed, "fight_speed"],
			[%AutoFightSpeed, "auto_fight_speed"], [%SeedMode, "dice_seed_mode"]]:
		(pair[0] as OptionButton).select(int(Settings.get(pair[1])))
	%SeedValue.set_value_no_signal(Settings.dice_seed)
	%SleepSpeed.set_value_no_signal(Settings.sleep_speed)
	%TravelSpeed.set_value_no_signal(Settings.travel_speed)
	%SeedValue.editable = Settings.dice_seed_mode == Settings.DiceSeed.FIXED
	%Preset.select(Settings.rules.preset())
	%GameMode.select(GameState.game_mode)
	(%DifficultyEditor as DifficultyEditor).edit(GameState.difficulty)
	_fill_languages()
	_fill_resolutions()
	if %SoundListPage.visible:
		_fill_sound_list()
	for row: Node in %RuleList.get_children():
		var switch := (row.get_child(0) if row is MarginContainer else row) as RuleSwitch
		if switch != null:
			var option: StringName = switch.get_meta(&"option")
			switch.set_dsa2(Settings.rules.dead_ends_original() if option == RuleOptions.DEAD_ENDS else Settings.rules.get(option))
		var choice := (row.get_child(0) if row is MarginContainer else row) as RuleChoice
		if choice != null:
			choice.set_index(int(Settings.rules.get(choice.option)))
			choice.set_locked(Settings.rules.is_locked(choice.option))
		var spin := row.get_node_or_null("Percent") as SpinBox
		if spin != null:
			spin.set_value_no_signal(Settings.rules.income_percent)
			spin.editable = not Settings.rules.full_skill_income
	_filling = false


## Fenstergrößen (`Settings.resolutions`), korrekt skalierte mit ihrem Faktor; gewählt ist die geltende Größe. Im
## Vollbild gesperrt.
func _fill_resolutions() -> void:
	var choice: OptionButton = %Resolution
	choice.clear()
	var current := Settings.fitted_resolution()
	for window_size in Settings.resolutions():
		var text := "%d × %d" % [window_size.x, window_size.y]
		if Settings.is_scaled(window_size):
			@warning_ignore("integer_division")
			text += " (×%d)" % (window_size.x / Settings.BASE_RESOLUTION.x)
		choice.add_item(text)
		choice.set_item_metadata(choice.item_count - 1, window_size)
		if window_size == current:
			choice.select(choice.item_count - 1)
	choice.disabled = Settings.fullscreen


## Fenster nach einer Änderung auf der Seite Bild: eine nicht mehr angebotene Größe weicht der geltenden, dann anwenden
## und die Liste neu füllen
func _apply_window() -> void:
	Settings.resolution = Settings.fitted_resolution()
	Settings.apply_display()
	_filling = true
	_fill_resolutions()
	_filling = false


## Sprachen: Automatisch, dann jede übersetzte Sprache mit ihrem eigenen Namen (nicht übersetzt)
func _fill_languages() -> void:
	var choice: OptionButton = %Language
	choice.clear()
	choice.add_item(I18n.t(TEXT_AUTOMATIC))
	choice.set_item_metadata(0, "")
	for code in Settings.languages():
		choice.add_item(LANGUAGE_NAMES.get(code, code))
		choice.set_item_metadata(choice.item_count - 1, code)
	for i in choice.item_count:
		if str(choice.get_item_metadata(i)) == Settings.language:
			choice.select(i)


func _connect_channel(channel: String, on: CheckButton, slider: HSlider, percent: Label) -> void:
	on.toggled.connect(func(pressed: bool) -> void:
		Settings.set(channel + "_on", pressed)
		_set_channel_enabled(slider, pressed)
		Settings.apply_audio())
	slider.value_changed.connect(func(value: float) -> void:
		Settings.set(channel + "_volume", value)
		Settings.apply_audio()
		percent.text = "%d %%" % roundi(value * 100))


## Ausgeschalteter Kanal: Schieber gesperrt, Zeile (außer Name und Schalter) abgedunkelt
func _set_channel_enabled(slider: HSlider, on: bool) -> void:
	slider.editable = on
	for sibling in slider.get_parent().get_children():
		if not sibling is CheckButton and sibling.get_index() > 0:
			(sibling as CanvasItem).modulate = Color.WHITE if on else Color(0.55, 0.5, 0.45)


func _connect_toggle(check: CheckButton, key: String, after := Callable()) -> void:
	check.toggled.connect(func(on: bool) -> void:
		Settings.set(key, on)
		if after.is_valid():
			after.call())


func _connect_choice(choice: OptionButton, key: String, items: Array) -> void:
	for item: String in items:
		choice.add_item(I18n.t(item))
	choice.item_selected.connect(func(index: int) -> void:
		if not _filling:
			Settings.set(key, index))


## Je Regelvariante eine Zeile (Name, Schalter), nach Themen und Unterthemen (`RuleOptions.CATEGORIES`, zuletzt die
## Ereignisse); bei A26 dazu der Anteil in Prozent
func _build_rules() -> void:
	var order: Array = []
	for category: Array in RuleOptions.CATEGORIES:
		order.append([I18n.t(category[0]), 0])
		for group: Array in category[1]:
			order.append(["    " + I18n.t(group[0]), 1])
			order.append_array(group[1])
	order.append([I18n.t("Ereignisse (Achtung, Spoiler!)"), 0])
	order.append_array(RuleOptions.EVENT_OPTIONS)
	# G20.3: Sammelschalter, darunter die einzelnen Sackgassen
	order.append([I18n.t("Sackgassen (Achtung, Spoiler!)"), 0])
	order.append(RuleOptions.DEAD_ENDS)
	order.append_array(RuleOptions.DEAD_END_OPTIONS)
	for entry: Variant in order:
		if entry is Array:
			var heading := Label.new()
			heading.text = entry[0]
			heading.add_theme_color_override(&"font_color", HEADING_COLORS[entry[1]])
			%RuleList.add_child(heading)
			continue
		var option: StringName = entry
		if option in RuleOptions.CHOICES:
			# Stufenschalter (`RuleChoice`, z. B. A37)
			var choice := RuleChoice.new(option)
			choice.set_meta(&"option", option)
			choice.chosen.connect(func(index: int) -> void:
				if _filling:
					return
				Settings.rules.set(option, index)
				%Preset.select(Settings.rules.preset())
				_fill())
			var choice_row := MarginContainer.new()
			choice_row.add_theme_constant_override(&"margin_left", 24)
			choice_row.add_child(choice)
			%RuleList.add_child(choice_row)
			continue
		# Schiebeschalter: links DSA2 (Schalter an), rechts modern (`RuleSwitch`)
		var switch := RuleSwitch.new(option)
		switch.set_meta(&"option", option)
		switch.switched.connect(func(dsa2: bool) -> void:
			if _filling:
				return
			if option == RuleOptions.DEAD_ENDS:
				Settings.rules.set_dead_ends(dsa2)
			else:
				Settings.rules.set(option, dsa2)
			%Preset.select(Settings.rules.preset())
			_fill())
		var indented := MarginContainer.new()
		indented.add_theme_constant_override(&"margin_left", 48 if option in RuleOptions.DEAD_END_OPTIONS else 24)
		indented.add_child(switch)
		%RuleList.add_child(indented)
		if option == &"full_skill_income":
			var income := _rule_row("            Sonst Anteil in Prozent", &"income_percent")
			var spin := SpinBox.new()
			spin.name = "Percent"
			spin.min_value = 1
			spin.max_value = 100
			spin.suffix = "%"
			spin.custom_minimum_size.x = 60
			spin.tooltip_text = I18n.t("Anteil der Einnahmen aus Taschendiebstahl, Falschspiel und Auftritten, wenn der Schalter darüber auf „Modern“ steht.")
			spin.value_changed.connect(func(value: float) -> void:
				if not _filling:
					Settings.rules.income_percent = roundi(value))
			income.add_child(spin)


## Farben der Themen- und Unterthemenzeilen in der Regelliste
const HEADING_COLORS: Array[Color] = [Color(0.949, 0.851, 0.149), Color(0.85, 0.75, 0.6)]


func _rule_row(text: String, option: StringName) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.set_meta(&"option", option)
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	%RuleList.add_child(row)
	return row


## Hinweise unten statt Tooltips: der `tooltip_text` eines Elements erscheint in `Hint`, solange die Maus darüber ist
func _hint_on_hover(root: Node) -> void:
	for child in root.find_children("*", "Control", true, false):
		var control := child as Control
		if control.tooltip_text.is_empty():
			continue
		var text := control.tooltip_text
		control.tooltip_text = ""
		control.set_meta(&"hint", text)   # für die Suche (PT50)
		control.mouse_entered.connect(func() -> void: %Hint.text = text)
		control.mouse_exited.connect(func() -> void:
			if %Hint.text == text:
				%Hint.text = "")


# --- Suche (PT50) -------------------------------------------------------------------------------------------------------

## Suchtext geändert: ab `SEARCH_MIN` Zeichen die Trefferliste (Name oder Hinweis jeder Einstellung auf allen Reitern),
## leer zurück zum vorigen Reiter
func _search(text: String) -> void:
	var query := text.strip_edges().to_lower()
	if query.length() < SEARCH_MIN:
		if %SearchPage.visible:
			show_page(_page_before_search)
		return
	if not %SearchPage.visible:
		_page_before_search = current_page()
	_stop_capture()
	_stop_preview()
	for i in _pages.size():
		_pages[i].visible = false
		_tabs[i].set_pressed_no_signal(false)
	%SoundListPage.visible = false
	%SearchPage.visible = true
	for child in %SearchResults.get_children():
		child.queue_free()
	var hits := search_entries(query)
	%SearchTitle.text = I18n.t(TEXT_SEARCH_HITS) % [text.strip_edges(), hits.size()] if not hits.is_empty() \
		else I18n.t(TEXT_SEARCH_NONE) % text.strip_edges()
	for hit: Dictionary in hits:
		var button := Button.new()
		button.text = "%s › %s" % [tr(_tabs[hit.page].text), hit.title]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.pressed.connect(_go_to_entry.bind(hit.page, hit.control))
		%SearchResults.add_child(button)


## Alle Einstellungen, deren Name oder Hinweis `query` (klein) enthält: [{page, control, title}], je Zeile einmal
func search_entries(query: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen := {}
	for page in _pages.size():
		for node in _pages[page].find_children("*", "Label", true, false):
			var label := node as Label
			var grid := label.get_parent() as GridContainer
			if label.text.strip_edges().is_empty() or grid != null and label.get_index() % grid.columns != 0:
				continue   # in Tabellen zählt nur die erste Spalte (der Name)
			var row := _row_of(label, _pages[page])
			if seen.has(row):
				continue
			var haystack := PackedStringArray()
			for part: Node in [row] + row.find_children("*", "Control", true, false):
				if part is Label:
					haystack.append(tr((part as Label).text))
				elif part is Button:
					haystack.append(tr((part as Button).text))
				if part.has_meta(&"hint"):
					haystack.append(tr(str(part.get_meta(&"hint"))))
			if not " ".join(haystack).to_lower().contains(query):
				continue
			seen[row] = true
			result.append({"page": page, "control": row, "title": tr(label.text).replace("\n", " ")})
	return result


## Die Zeile, zu der `label` gehört: der Vorfahr, der unmittelbar in einer Liste steht (Seite, Regelliste, Tastenliste …)
func _row_of(label: Control, page: Control) -> Control:
	var row: Control = label
	while row.get_parent() != page and row.get_parent() is Control and row.get_parent() != %RuleList \
			and not row.get_parent() is GridContainer:
		row = row.get_parent()
	return row


## Treffer gewählt: Reiter zeigen, zur Zeile rollen und sie kurz aufleuchten lassen
func _go_to_entry(page: int, control: Control) -> void:
	%Search.text = ""
	show_page(page)
	await get_tree().process_frame
	var scroll := control.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(control)
	var flash := create_tween()
	for i in 2:
		flash.tween_property(control, "modulate", SEARCH_FLASH, 0.15)
		flash.tween_property(control, "modulate", Color.WHITE, 0.25)


# --- Klangliste (erweitertes Tonmenü) ----------------------------------------------------------------------------------

## Alle Klänge eines Busses („SFX“ oder „Ambience“) einzeln zeigen
func show_sound_list(bus: StringName) -> void:
	_list_bus = bus
	for page in _pages:
		page.visible = false
	%SoundListPage.visible = true
	%SoundListTitle.text = I18n.t(TEXT_SOUND_LIST[bus])
	_fill_sound_list()


## Voreinstellungen und eine Zeile je Klang des Busses, nach Kategorien
func _fill_sound_list() -> void:
	_filling = true
	_fill_sound_presets()
	var list: VBoxContainer = %SoundList
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var library := SoundLibrary.get_default()
	for category in library.categories():
		var entries := library.entries.filter(func(entry: SoundEntry) -> bool:
			return entry.category == category and entry.bus == _list_bus)
		if entries.is_empty():
			continue
		var heading := Label.new()
		heading.text = I18n.t(category)
		heading.add_theme_color_override(&"font_color", HEADING_COLORS[0])
		list.add_child(heading)
		for entry: SoundEntry in entries:
			list.add_child(_sound_row(entry))
	_filling = false


## Zeile eines Klangs: Name, Ein/Aus, Pegel 0–150 % wie die Lautstärke der Kanäle, Probe hören
func _sound_row(entry: SoundEntry) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var label := Label.new()
	label.text = entry.name
	label.custom_minimum_size.x = 150
	label.clip_text = true
	label.tooltip_text = entry.path.get_file()
	row.add_child(label)
	var on := CheckButton.new()
	on.set_pressed_no_signal(entry.is_enabled())
	row.add_child(on)
	row.add_child(_speaker(SPEAKER_LOW))
	var slider := HSlider.new()
	slider.max_value = Settings.MAX_SOUND_LEVEL / 100.0
	slider.step = 0.05
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.set_value_no_signal(entry.level())
	row.add_child(slider)
	row.add_child(_speaker(SPEAKER_HIGH))
	var percent := Label.new()
	percent.custom_minimum_size.x = 34
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percent.text = "%d %%" % roundi(entry.level() * 100)
	row.add_child(percent)
	var play := TextureButton.new()
	play.texture_normal = %SfxProbe.texture_normal
	play.texture_hover = %SfxProbe.texture_hover
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play.set_meta(Audio.NO_CLICK, true)
	row.add_child(play)
	_set_sound_row_enabled(row, entry.is_enabled())
	on.toggled.connect(func(pressed: bool) -> void:
		var off := Settings.sounds_off.duplicate()
		if pressed and entry.name in off:
			off.remove_at(off.find(entry.name))
		elif not pressed and not entry.name in off:
			off.append(entry.name)
		Settings.sounds_off = off
		_set_sound_row_enabled(row, pressed)
		_fill_sound_presets())
	slider.value_changed.connect(func(value: float) -> void:
		var levels := Settings.sound_levels.duplicate()
		if roundi(value * 100) == 100:
			levels.erase(entry.name)
		else:
			levels[entry.name] = roundi(value * 100)
		Settings.sound_levels = levels
		percent.text = "%d %%" % roundi(value * 100)
		if _preview_entry == entry and _preview.playing:
			_preview.volume_db = entry.play_volume_db()
		_fill_sound_presets())
	play.pressed.connect(_toggle_preview.bind(entry))
	return row


func _speaker(texture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon


## Ausgeschalteter Klang: Zeile (außer dem Schalter) ausgegraut, Pegel gesperrt
func _set_sound_row_enabled(row: HBoxContainer, on: bool) -> void:
	for child in row.get_children():
		if child is HSlider:
			(child as HSlider).editable = on
		if not child is CheckButton:
			(child as CanvasItem).modulate = Color.WHITE if on else OFF_COLOR


## Probe hören auf dem eingestellten Pegel (auch ausgeschaltete Klänge); ein zweiter Klick hält sie an
func _toggle_preview(entry: SoundEntry) -> void:
	if _preview_entry == entry and _preview.playing:
		_stop_preview()
		return
	var stream := entry.stream()
	if stream == null:
		return
	_preview.stop()
	_preview.bus = entry.bus
	_preview.stream = stream
	_preview.volume_db = entry.play_volume_db()
	_preview.play()
	_preview_entry = entry


func _stop_preview() -> void:
	if _preview != null:
		_preview.stop()
	_preview_entry = null


## Liste der Voreinstellungen; gewählt ist die, die zur jetzigen Auswahl passt (sonst keine)
func _fill_sound_presets() -> void:
	var was_filling := _filling
	_filling = true
	var choice: OptionButton = %SoundPreset
	choice.clear()
	for item: String in SOUND_PRESETS:
		choice.add_item(I18n.t(item))
	for preset_name: String in Settings.sound_presets:
		choice.add_item(preset_name)
	choice.select(-1)
	var order := range(choice.item_count)
	if _chosen_preset >= 0 and _chosen_preset < choice.item_count:
		order.push_front(_chosen_preset)
	for i: int in order:
		var preset := _sound_preset(i)
		if Settings.sound_levels == preset.levels and _sorted(Settings.sounds_off) == _sorted(preset.off):
			choice.select(i)
			break
	%SoundPresetDelete.disabled = choice.selected < SOUND_PRESETS.size()
	_filling = was_filling


static func _sorted(names: PackedStringArray) -> PackedStringArray:
	var copy := names.duplicate()
	copy.sort()
	return copy


## Werte einer Voreinstellung (Nummer in der Liste): {"levels": {…}, "off": PackedStringArray}
func _sound_preset(index: int) -> Dictionary:
	if index == 0:
		return {"levels": {}, "off": PackedStringArray()}
	if index == 1:
		var off := PackedStringArray()
		for entry in SoundLibrary.get_default().entries:
			if not entry.is_original():
				off.append(entry.name)
		return {"levels": {}, "off": off}
	var stored: Dictionary = Settings.sound_presets.get(Settings.sound_presets.keys()[index - SOUND_PRESETS.size()], {})
	return {"levels": (stored.get("levels", {}) as Dictionary).duplicate(),
		"off": PackedStringArray(stored.get("off", []))}


func _on_sound_preset(index: int) -> void:
	if _filling:
		return
	_chosen_preset = index
	var preset := _sound_preset(index)
	Settings.sound_levels = preset.levels
	Settings.sounds_off = preset.off
	_fill_sound_list()


## Die jetzige Auswahl unter dem eingegebenen Namen speichern (gleicher Name: mit Rückfrage überschreiben)
func _save_sound_preset() -> void:
	var preset_name: String = (%SoundPresetName as LineEdit).text.strip_edges()
	if preset_name.is_empty() or _busy or preset_name in SOUND_PRESETS.map(I18n.t):
		return
	if Settings.sound_presets.has(preset_name):
		_busy = true
		var replace: bool = await Ui.confirm(tr(TEXT_PRESET_EXISTS) % preset_name)
		_busy = false
		if not replace:
			return
	var presets := Settings.sound_presets.duplicate(true)
	presets[preset_name] = {"levels": Settings.sound_levels.duplicate(), "off": Array(Settings.sounds_off)}
	Settings.sound_presets = presets
	_chosen_preset = SOUND_PRESETS.size() + presets.keys().find(preset_name)
	(%SoundPresetName as LineEdit).text = ""
	_fill_sound_presets()


func _delete_sound_preset() -> void:
	var index: int = %SoundPreset.selected
	if index < SOUND_PRESETS.size() or _busy:
		return
	var preset_name: String = Settings.sound_presets.keys()[index - SOUND_PRESETS.size()]
	_busy = true
	var delete: bool = await Ui.confirm(tr(TEXT_PRESET_DELETE) % preset_name)
	_busy = false
	if delete:
		var presets := Settings.sound_presets.duplicate(true)
		presets.erase(preset_name)
		Settings.sound_presets = presets
		_fill_sound_presets()



## Spielmodus wechseln (PT42): beim Wechsel zu „Anfänger“ verteilt der Computer die offenen Steigerungen aller Helden
## der Gruppen und des Gasts, wie nach einem Aufstieg im Anfängermodus
static func set_game_mode(mode: GameState.GameMode) -> void:
	GameState.game_mode = mode
	if mode != GameState.GameMode.BEGINNER or GameState.rules == null:
		return
	var heroes: Array[Hero] = []
	for group: Party in GameState.groups:
		heroes.append_array(group.members)
	if GameState.guest != null:
		heroes.append(GameState.guest)
	for hero in heroes:
		if hero != null and not hero.dead and GameState.rules.advancement.has_open_steps(hero):
			GameState.rules.advancement.complete_automatically(hero)
