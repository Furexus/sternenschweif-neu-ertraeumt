class_name NewGameSetup
extends CanvasLayer
## Startbildschirm „Neues Spiel“ (G13.1, Nutzerwunsch 14.11.2026): Steinhintergrund wie im Inventar, alle Texte auf
## Pergament; wird der Inhalt zu lang, lässt er sich scrollen (auch mit dem Mausrad). Fünf Fragen:
##
## 1. Startgruppe: neue Gruppe (Voreinstellung; danach die Charaktererschaffung), DSA-1-Import (Helden aus einem
##    Spielstand der Schicksalsklinge, danach `Dsa1ImportScreen`, G13.1c) oder die vorgefertigte Gruppe.
## 2. Steigert der Computer automatisch? (Häkchen; an = Spielmodus Anfänger des Originals, aus = Fortgeschritten)
## 3. Regeln: Empfohlen (Voreinstellung), DSA (wie im Original, mit Hinweisfenster) oder Manuell. Manuell zeigt die
##    Einstellungen darunter, beginnend mit „Empfohlen“: Voreinstellungen laden, speichern, löschen (`RulePresets`),
##    Regelvarianten nach Themen (`RuleOptions.CATEGORIES`), Ereignisse (Spoiler), neue Inhalte.
## 4. Wettersystem (immer sichtbar, Nutzerwunsch 20.11.2026): Old-School oder Modern; „DSA“ wählt Old-School vor.
## 5. Schwierigkeitsgrad (G13.1d): Leichter, Mittel (Original), Schwerer oder Manuell mit Schiebern (`DifficultyEditor`);
##    später jederzeit in den Optionen änderbar.
##
## Bei einer neuen Gruppe fragt „Weiter“ zuletzt nach dem Stil der Charaktererschaffung (Nutzerwunsch 26.12.2026, A29): modern oder
## DSA2/Schritt für Schritt; Esc führt zurück auf den Bildschirm.
## „Weiter“ übernimmt die Regeln in `Settings` (gespeichert) und meldet `finished` mit dem Ergebnis
## {"group": Group, "automatic": bool, "difficulty": Difficulty}; „Zurück“ bzw. Esc meldet `finished` mit {} (nichts übernommen).

signal finished(result: Dictionary)

enum Group { NEW, DSA1_IMPORT, PREMADE }
enum RulesChoice { RECOMMENDED, DSA, MANUAL }

const GROUP_ITEMS := ["Neue Gruppe", "DSA 1 Import", "Vorgefertigte Gruppe"]  # TR
const RULES_ITEMS := ["Empfohlene Einstellungen", "DSA-Einstellungen", "Manuelle Einstellungen"]  # TR
const TEXT_CREATION := "Wie wollt ihr eure Helden erschaffen?"
const CREATION_ITEMS := ["Modern: alle Werte auf einmal würfeln, dann frei verteilen", "DSA2: jeden Wurf einzeln zuordnen, Schritt für Schritt"]  # TR
const CREATION_KEY := Settings.RULES_SECTION + "/creation_assign_rolls"
const WEATHER_ITEMS := ["Old-School (DSA-Style)", "Modern"]  # TR (Reihenfolge wie Settings.SkyStyle)
const TEXT_DSA := "So gut wie alle Regeln und Verhaltensweisen werden aus dem Original DSA übernommen, ohne Bugfixes. Ihr könnt das aber im Spiel jederzeit in den Optionen ändern."
const TEXT_OK := "Verstanden"
const TEXT_PRESET_NO_NAME := "Bitte gebt der Voreinstellung zuerst einen Namen."
const TEXT_PRESET_RESERVED := "Dieser Name gehört einer eingebauten Voreinstellung. Bitte wählt einen anderen."
const TEXT_PRESET_OVERWRITE := "Die Voreinstellung „%s“ gibt es schon. Überschreiben?"
const TEXT_PRESET_SAVED := "Voreinstellung „%s“ gespeichert."
const TEXT_PRESET_DELETE := "Voreinstellung „%s“ löschen?"
const TEXT_PRESET_ONLY_OWN := "Nur eigene Voreinstellungen lassen sich löschen."

## Überschriften der Themen und Unterthemen (wie die übrigen Titel bzw. Hinweise auf dem Pergament)
const COLOR_CATEGORY := Color(0.949, 0.851, 0.149)
const COLOR_GROUP := Color(0.85, 0.75, 0.6)
const INDENT := 12

## Alle Schalter der Regelvarianten (Regeln und Ereignisse)
var _checks: Array[RuleSwitch] = []
## Stufenschalter (`RuleOptions.CHOICES`)
var _choices: Array[RuleChoice] = []
## Sammelschalter der Sackgassen (G20.3, `RuleOptions.DEAD_ENDS`): links nur, wenn alle Einzelschalter links stehen
var _dead_ends: RuleSwitch
## Werte der Einstellungen, solange der Bildschirm offen ist (erst „Weiter“ übernimmt sie)
var _values := {}
var _filling := false
var _busy := false


func _ready() -> void:
	for item: String in GROUP_ITEMS:
		%StartGroup.add_item(I18n.t(item))
	%StartGroup.select(Group.NEW)
	for item: String in RULES_ITEMS:
		%RulesChoice.add_item(I18n.t(item))
	%RulesChoice.select(RulesChoice.RECOMMENDED)
	%RulesChoice.item_selected.connect(_on_rules_choice)
	for item: String in WEATHER_ITEMS:
		%Weather.add_item(I18n.t(item))
	%Weather.item_selected.connect(func(index: int) -> void:
		if not _filling:
			_values[RulePresets.SKY_KEY] = index)
	(%Difficulty as DifficultyEditor).edit(Difficulty.of(Difficulty.Level.NORMAL))
	%Automatic.button_pressed = GameState.game_mode == GameState.GameMode.BEGINNER
	%NativeAnimationSize.button_pressed = Settings.native_animation_size
	%PresetChoice.item_selected.connect(_on_preset_selected)
	%PresetSave.pressed.connect(_save_preset)
	%PresetDelete.pressed.connect(_delete_preset)
	%Back.pressed.connect(_cancel)
	%Start.pressed.connect(_confirm)
	_build_rule_lists()
	_values = RulePresets.built_in(RulePresets.BuiltIn.RECOMMENDED)
	_fill_presets()
	_fill()


## Je Regelvariante ein Häkchen, nach Themen und Unterthemen (`RuleOptions.CATEGORIES`); die Ereignis-Schalter in
## ihre eigene Liste
func _build_rule_lists() -> void:
	for category: Array in RuleOptions.CATEGORIES:
		%RuleList.add_child(_heading(I18n.t(category[0]), COLOR_CATEGORY, 0))
		for group: Array in category[1]:
			%RuleList.add_child(_heading(I18n.t(group[0]), COLOR_GROUP, INDENT))
			for option: StringName in group[1]:
				%RuleList.add_child(_indented(_rule_control(option), INDENT * 2))
	for option in RuleOptions.EVENT_OPTIONS:
		%EventList.add_child(_rule_control(option))
	%EventList.add_child(_heading(I18n.t("Sackgassen"), COLOR_CATEGORY, 0))
	_dead_ends = RuleSwitch.new(RuleOptions.DEAD_ENDS)
	_dead_ends.switched.connect(func(dsa2: bool) -> void:
		if _filling:
			return
		for option in RuleOptions.DEAD_END_OPTIONS:
			_values[Settings.RULES_SECTION + "/" + option] = dsa2
		_mark_custom()
		_fill())
	%EventList.add_child(_dead_ends)
	for option in RuleOptions.DEAD_END_OPTIONS:
		%EventList.add_child(_indented(_rule_switch(option), INDENT * 2))


## Stufenschalter bei Regelvarianten mit mehr als zwei Stufen, sonst Schiebeschalter
func _rule_control(option: StringName) -> Control:
	if option in RuleOptions.CHOICES:
		return _rule_choice(option)
	return _rule_switch(option)


## Schiebeschalter (`RuleSwitch`): links DSA2 (Schalter an), rechts modern
func _rule_switch(option: StringName) -> RuleSwitch:
	var switch := RuleSwitch.new(option)
	switch.set_meta(&"key", Settings.RULES_SECTION + "/" + option)
	switch.switched.connect(func(dsa2: bool) -> void:
		if not _filling:
			_values[switch.get_meta(&"key")] = dsa2
			_mark_custom()
			if option in RuleOptions.DEAD_END_OPTIONS or option in RuleOptions.DEPENDENT.values():
				_fill())
	_checks.append(switch)
	return switch


## Stufenschalter (`RuleChoice`, z. B. A37)
func _rule_choice(option: StringName) -> RuleChoice:
	var choice := RuleChoice.new(option)
	choice.set_meta(&"key", Settings.RULES_SECTION + "/" + option)
	choice.chosen.connect(func(index: int) -> void:
		if not _filling:
			_values[choice.get_meta(&"key")] = index
			_mark_custom())
	_choices.append(choice)
	return choice


static func _heading(text: String, color: Color, indent: int) -> Control:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	return _indented(label, indent)


static func _indented(control: Control, indent: int) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", indent)
	margin.add_child(control)
	return margin


## Häkchen und Wetter aus `_values`
func _fill() -> void:
	_filling = true
	for switch in _checks:
		switch.set_dsa2(bool(_values.get(switch.get_meta(&"key"), false)))
	for choice in _choices:
		choice.set_index(int(_values.get(choice.get_meta(&"key"), 0)))
		var master: StringName = RuleOptions.DEPENDENT.get(choice.option, &"")
		choice.set_locked(not master.is_empty() and bool(_values.get(Settings.RULES_SECTION + "/" + master, true)))
	_dead_ends.set_dsa2(RuleOptions.DEAD_END_OPTIONS.all(func(option: StringName) -> bool:
		return bool(_values.get(Settings.RULES_SECTION + "/" + option, false))))
	%Weather.select(int(_values.get(RulePresets.SKY_KEY, Settings.SkyStyle.MODERN)))
	_filling = false


## Auswahl der Voreinstellungen: die eingebauten, dann die eigenen, zuletzt „Eigene Änderungen“ (nicht wählbar)
func _fill_presets(select_name := "") -> void:
	var choice: OptionButton = %PresetChoice
	choice.clear()
	for i in RulePresets.BUILT_IN_NAMES.size():
		choice.add_item(I18n.t(RulePresets.BUILT_IN_NAMES[i]))
		choice.set_item_metadata(choice.item_count - 1, i)
	for preset_name in RulePresets.names():
		choice.add_item(preset_name)
		choice.set_item_metadata(choice.item_count - 1, preset_name)
	choice.add_item(I18n.t("(geändert)"))
	choice.set_item_metadata(choice.item_count - 1, null)
	choice.set_item_disabled(choice.item_count - 1, true)
	choice.select(0)
	for i in choice.item_count:
		if not select_name.is_empty() and str(choice.get_item_metadata(i)) == select_name:
			choice.select(i)


func _mark_custom() -> void:
	%PresetChoice.select(%PresetChoice.item_count - 1)


func _on_preset_selected(index: int) -> void:
	var meta: Variant = %PresetChoice.get_item_metadata(index)
	if meta == null:
		return
	_values = RulePresets.built_in(meta) if meta is int else RulePresets.load_preset(meta)
	if meta is String:
		%PresetName.text = meta
	_fill()


func _on_rules_choice(index: int) -> void:
	%Manual.visible = index == RulesChoice.MANUAL
	match index:
		RulesChoice.RECOMMENDED:
			_values = RulePresets.built_in(RulePresets.BuiltIn.RECOMMENDED)
		RulesChoice.DSA:
			_values = RulePresets.built_in(RulePresets.BuiltIn.DSA)
			_busy = true
			await Ui.choose(I18n.t(TEXT_DSA), [I18n.t(TEXT_OK)])
			_busy = false
		RulesChoice.MANUAL:
			# Manuell beginnt mit den empfohlenen Einstellungen
			_values = RulePresets.built_in(RulePresets.BuiltIn.RECOMMENDED)
			_fill_presets()
			await get_tree().process_frame
			%Scroll.ensure_control_visible(%Manual)
	_fill()


func _save_preset() -> void:
	if _busy:
		return
	var preset_name := RulePresets.clean_name(%PresetName.text)
	if preset_name.is_empty():
		await _notice(I18n.t(TEXT_PRESET_NO_NAME))
		return
	if preset_name in RulePresets.BUILT_IN_NAMES:
		await _notice(I18n.t(TEXT_PRESET_RESERVED))
		return
	if RulePresets.exists(preset_name):
		_busy = true
		var overwrite := await Ui.confirm(I18n.t(TEXT_PRESET_OVERWRITE) % preset_name)
		_busy = false
		if not overwrite:
			return
	if RulePresets.save(preset_name, _values) == OK:
		_fill_presets(preset_name)
		await _notice(I18n.t(TEXT_PRESET_SAVED) % preset_name)


func _delete_preset() -> void:
	if _busy:
		return
	var meta: Variant = %PresetChoice.get_item_metadata(%PresetChoice.selected)
	if not meta is String:
		await _notice(I18n.t(TEXT_PRESET_ONLY_OWN))
		return
	_busy = true
	var yes := await Ui.confirm(I18n.t(TEXT_PRESET_DELETE) % meta)
	_busy = false
	if yes:
		RulePresets.delete(meta)
		%PresetName.text = ""
		_fill_presets()
		_mark_custom()


func _notice(text: String) -> void:
	_busy = true
	await Ui.choose(text, [I18n.t(TEXT_OK)])
	_busy = false


## Ergebnis, ohne etwas zu übernehmen (für Prüfungen)
func result() -> Dictionary:
	return {"group": %StartGroup.selected, "automatic": %Automatic.button_pressed,
		"difficulty": (%Difficulty as DifficultyEditor).difficulty}


## Die Werte, die „Weiter“ übernähme
func values() -> Dictionary:
	return _values


func _confirm() -> void:
	if _busy:
		return
	if %StartGroup.selected == Group.NEW:
		_busy = true
		var style := await Ui.choose(I18n.t(TEXT_CREATION), CREATION_ITEMS.map(I18n.t))
		_busy = false
		if style < 0:
			return
		_values[CREATION_KEY] = style == 1
	RulePresets.apply(_values)
	Settings.native_animation_size = %NativeAnimationSize.button_pressed
	Settings.save_settings()
	finished.emit(result())


func _cancel() -> void:
	if _busy:
		return
	finished.emit({})


func _unhandled_input(event: InputEvent) -> void:
	# Läuft der Bildschirm als Fenster (`Ui.run_scene`, im Spiel immer), zählt er selbst in `Ui.open_windows` mit
	var own := 1 if get_parent() == Ui else 0
	if event.is_action_pressed(&"ui_cancel") and not _busy and Ui.open_windows <= own:
		get_viewport().set_input_as_handled()
		_cancel()
