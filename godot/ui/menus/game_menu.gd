class_name GameMenu
extends CanvasLayer
## Spielmenü (G1.5, Taste `game_menu` = Esc): Der Bildschirm dunkelt ab, darüber Neues Spiel, Spiel
## laden, Spiel speichern, Optionen (`OptionsMenu`, gleitet herein), Spiel beenden. Laden und Speichern
## zeigen die Liste der Spielstände (`SaveSerializer`), dort lässt sich auch löschen. Neues Spiel, Beenden, Überschreiben und Löschen
## fragen nach (`Ui.confirm`). Vorläufiges Aussehen; eine eigene Grafik kommt später.
##
## Schnellspeichern mit F5 (`quick_save`), Schnellladen mit F9 (`quick_load`), beides in den
## Spielstand `QUICK_SAVE`. Im Kampf lässt sich speichern, wenn ein Held am Zug ist (anders als im Original, `FightSave`).
## `main.gd` hängt das Menü beim Start ein.
##
## Hauptmenü nach dem Titel (G9.2, `open_title`): dasselbe Menü auf schwarzem Grund (bzw. dem Titelbild) mit
## „Fortsetzen“ (der zuletzt gesicherte Stand, wie LASTGAME im Original), ohne „Spiel speichern“ und „Zurück zum
## Spiel“; Esc schließt es nicht. Vorläufig – die endgültige Gestaltung kommt mit G13.5.

const QUICK_SAVE := "Schnellspeicher"
## Musik des Disk-Menüs (DISKMENU.XMI, G3.8)
const DISK_MENU_MUSIC := 10
const OPTIONS_MUSIC := 23
const COLUMNS := ["Name", "Gesichert", "Spieldatum", "Ort"]
## Abstand rechts neben dem längsten Text einer Spalte
const COLUMN_PADDING := 8

var _saving := false
var _saves: Array[Dictionary] = []
## Hauptmenü nach dem Titel (`open_title`)
var title_mode := false
## Solange der Titel läuft, gehen Esc, F5 und F9 nicht
var locked := false

const TEXT_ASK_UPDATES := "Soll das Spiel beim Start nach neuen Versionen sehen?\n\nEs fragt dazu nur auf der Seite des Projekts bei GitHub nach. Geladen wird erst, wenn du zustimmst, und dann nur das, was sich geändert hat."
const TEXT_MANUAL_UPDATES := "In Ordnung, das Spiel geht von sich aus nicht ins Internet. Von Hand geht es jederzeit im Hauptmenü mit „Nach Updates suchen“. Einschalten lässt sich die automatische Suche in den Optionen auf der Seite „Spiel“."
const TEXT_UPDATED := "Version %s ist installiert. Viel Spaß!"
const TEXT_UPDATE_TO := "Update auf %s"

const MAIN_HEIGHT := 128.0
const DIM_GAME := Color(0, 0, 0, 0.55)
const DIM_TITLE := Color(0, 0, 0, 1)

@onready var _main: Control = %MainPanel
@onready var _slots: Control = %SlotsPanel
@onready var _tree: Tree = %Saves
@onready var _name: LineEdit = %SaveName
## Sprache beim Öffnen der Optionen (Sprachwechsel erkennen)
var _locale_at_options := ""

@onready var _options: OptionsMenu = %Options
@onready var _equipment: ClassEquipment = %ClassEquipment
@onready var _rules_help: RulesHelp = %RulesHelp
@onready var _update: UpdateWindow = %UpdateWindow
## `Music.generation` beim Öffnen (Musik des Menüs)
var _music_generation := -1
## Eine Seite gleitet gerade herein: Bis sie steht, nimmt das Menü nichts an (F169: Doppelklick, Esc)
var _sliding := false
var _slide_blocker := Control.new()


func _ready() -> void:
	visible = false
	InputManager.action_pressed.connect(_on_action)
	%NewGame.pressed.connect(_new_game)
	%Continue.pressed.connect(_continue)
	%LoadGame.pressed.connect(show_slots.bind(false))
	%SaveGame.pressed.connect(show_slots.bind(true))
	%QuitGame.pressed.connect(_quit)
	%OptionsButton.pressed.connect(_show_options)
	%Intro.pressed.connect(func() -> void: _run_hidden(Credits.play_intro))
	%Credits.pressed.connect(func() -> void: _run_hidden(Credits.show_original))
	%PortCredits.pressed.connect(func() -> void: _run_hidden(Credits.show_port))
	_options.closed.connect(_options_closed)
	%HelpButton.pressed.connect(_show_help)
	%HelpBack.pressed.connect(_show_main)
	%RequirementsButton.pressed.connect(_show_requirements)
	%EquipmentButton.pressed.connect(_show_equipment)
	%RulesButton.pressed.connect(_show_rules_help)
	_rules_help.closed.connect(_rules_help_closed)
	_equipment.closed.connect(_equipment_closed)
	%Resume.pressed.connect(close)
	%UpdateButton.pressed.connect(_show_update)
	_update.closed.connect(_update_closed)
	ModalShield.guard($Root)
	_slide_blocker.visible = false
	_slide_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$Root.add_child(_slide_blocker)
	%Confirm.pressed.connect(_confirm)
	%Delete.pressed.connect(_delete)
	%Back.pressed.connect(_show_main)
	_tree.columns = COLUMNS.size()
	_tree.column_titles_visible = true
	for i in COLUMNS.size():
		_tree.set_column_title(i, COLUMNS[i])
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_expand(i, i == 0)
	_tree.item_selected.connect(_on_selected)
	_tree.item_activated.connect(_confirm)


func open() -> void:
	if visible:
		return
	visible = true
	InputManager.set_under_menu([] as Array[Node] if title_mode else Ui.get_children())
	Ui.hide_windows()
	Music.push(MusicTrack.by_id(DISK_MENU_MUSIC))
	_music_generation = Music.generation
	InputManager.push_context(InputManager.Context.POPUP)
	%SaveGame.disabled = not _can_save()
	_show_main()


## Hauptmenü nach dem Titel: Fortsetzen, Neues Spiel, Spiel laden, Optionen, Spiel beenden
func open_title() -> void:
	title_mode = true
	locked = false
	($Root/Dim as ColorRect).color = DIM_TITLE
	# Hintergrund des Hauptmenüs mit Regen und Bodennebel (Nutzerwunsch 19.12.2026, ui/title/TitleBackground.tscn)
	%TitleBackground.visible = true
	%Continue.visible = true
	%Continue.disabled = SaveSerializer.list().filter(func(save: Dictionary) -> bool: return not save.broken).is_empty()
	%SaveGame.visible = false
	%Resume.visible = false
	for button: Control in [%Intro, %Credits, %PortCredits]:
		button.visible = true
	%UpdateButton.visible = Updater.possible()
	open()
	if not %Continue.disabled:
		%Continue.grab_focus()
	if Updater.possible():
		_offer_updates()


## Updates im Hauptmenü: Hinweis nach einem gelungenen, einmal die Frage nach der Automatik, mit ihr die Suche beim Start
func _offer_updates() -> void:
	if not Updater.just_updated.is_empty():
		var installed := Updater.just_updated
		Updater.just_updated = ""
		await Ui.message(I18n.t(TEXT_UPDATED) % installed)
	if not Settings.auto_update_asked:
		Settings.auto_update = await Ui.confirm(I18n.t(TEXT_ASK_UPDATES))
		Settings.auto_update_asked = true
		Settings.save_settings()
		if not Settings.auto_update:
			await Ui.message(I18n.t(TEXT_MANUAL_UPDATES))
	if Settings.auto_update and await _update.search() and title_mode and visible:
		%UpdateButton.text = I18n.t(TEXT_UPDATE_TO) % _update.version()
		# nur, solange der Spieler noch im Menü steht und nichts anderes offen hat
		if _main.visible and Ui.open_windows == 0:
			_show_update()


func _show_update() -> void:
	_main.hide()
	_update.open()


func _update_closed() -> void:
	_show_main()
	if not _update.version().is_empty():
		%UpdateButton.text = I18n.t(TEXT_UPDATE_TO) % _update.version()
	%UpdateButton.grab_focus()


func close() -> void:
	if not visible:
		return
	if title_mode:
		title_mode = false
		($Root/Dim as ColorRect).color = DIM_GAME
		%TitleBackground.visible = false
		%Continue.visible = false
		%SaveGame.visible = true
		%Resume.visible = true
		for button: Control in [%Intro, %Credits, %PortCredits]:
			button.visible = false
		%UpdateButton.visible = false
	visible = false
	InputManager.set_under_menu([])
	Ui.show_windows()
	# Nach dem Laden liegt die Menümusik nicht mehr auf dem Stapel (der geladene Modus hat seine eigene)
	if Music.generation == _music_generation:
		Music.pop()
	InputManager.pop_context(InputManager.Context.POPUP)


## Liste der Spielstände zum Speichern (`saving`) bzw. Laden
func show_slots(saving: bool) -> void:
	_saving = saving
	_main.hide()
	_slots.show()
	%SlotsTitle.text = I18n.t("Spiel speichern") if saving else I18n.t("Spiel laden")
	%Confirm.text = I18n.t("Speichern") if saving else I18n.t("Laden")
	%NameRow.visible = saving
	_name.text = ""
	_fill_saves()
	if saving:
		_name.grab_focus()


## Seitenwechsel mit Sperre: Ein zweiter Wechsel vor dem Ende nähme die verschobene Lage als Ziel (F169)
func _slide(from: Control, to: Control, direction := SlideTransition.FORWARD) -> void:
	_sliding = true
	_slide_blocker.visible = true
	await SlideTransition.swap(from, to, direction)
	_slide_blocker.visible = false
	_sliding = false


func _show_options() -> void:
	if _sliding:
		return
	# Musik 23 (OPTIONS) wie im Original, beim Zurück wieder das vorige Stück
	Music.push(MusicTrack.by_id(OPTIONS_MUSIC))
	_locale_at_options = TranslationServer.get_locale()
	_options.open()
	await _slide(_main, _options)


## Hilfe (Nutzerwunsch 20.12.2026): Untermenü mit den Hilfeseiten
func _show_help() -> void:
	_main.hide()
	%HelpPanel.show()
	%RulesButton.grab_focus()


## Hilfe „Spielregeln“: die Spielmechaniken für neue Spieler (PT54)
func _show_rules_help() -> void:
	if _sliding:
		return
	_rules_help.open()
	await _slide(%HelpPanel, _rules_help)


func _rules_help_closed() -> void:
	if _sliding:
		return
	await _slide(_rules_help, %HelpPanel, SlideTransition.BACK)
	%RulesButton.grab_focus()


## Hilfe „Waffen und Rüstungen“ je Klasse (PT46)
func _show_equipment() -> void:
	if _sliding:
		return
	_equipment.open()
	await _slide(%HelpPanel, _equipment)


func _equipment_closed() -> void:
	if _sliding:
		return
	await _slide(_equipment, %HelpPanel, SlideTransition.BACK)
	%EquipmentButton.grab_focus()


## Hilfe „Voraussetzungen der Klassen“: dasselbe Fenster wie in der Charaktererschaffung (ohne Helden)
func _show_requirements() -> void:
	await ClassRequirements.run(null)
	%RequirementsButton.grab_focus()


func _options_closed() -> void:
	if _sliding:
		return
	Music.pop()
	await _slide(_options, _main, SlideTransition.BACK)
	%OptionsButton.grab_focus()
	if TranslationServer.get_locale() != _locale_at_options and _can_save():
		_rebuild_for_language()


## Nach einem Sprachwechsel im laufenden Spiel: den Stand im Speicher sichern und neu einsetzen wie beim Laden, damit
## jeder schon aufgebaute Bildschirm (Charakterbildschirm, HUD, Listen, Namen aus den Originaltexten) die neue Sprache
## zeigt – nicht nur die automatisch übersetzten Steuerelemente
func _rebuild_for_language() -> void:
	var state := SaveSerializer.capture()
	close()
	SaveSerializer.apply(state)
	SaveSerializer.enter_world()


func _show_main() -> void:
	_slots.hide()
	%HelpPanel.hide()
	_main.show()
	# so hoch wie die Einträge, die gerade zu sehen sind (Rahmen oben und unten 14 + 10)
	_main.custom_minimum_size.y = maxf(MAIN_HEIGHT, (%NewGame.get_parent() as Control).get_combined_minimum_size().y + 28)
	%NewGame.grab_focus()


func _fill_saves() -> void:
	_saves = SaveSerializer.list()
	_tree.clear()
	var root := _tree.create_item()
	for save in _saves:
		var item := _tree.create_item(root)
		item.set_text(0, save.name if not save.broken else save.name + I18n.t(" (beschädigt)"))
		item.set_text(1, str(save.saved_at).replace("T", " ").left(16))
		item.set_text(2, save.get("date", ""))
		item.set_text(3, save.get("location", ""))
	_fit_columns()
	%Delete.disabled = true
	%Confirm.disabled = not _saving


## Spalten 1-3 so breit wie ihr Text, der Name bekommt den Rest
func _fit_columns() -> void:
	var font := _tree.get_theme_font("font")
	var font_size := _tree.get_theme_font_size("font_size")
	var padding := COLUMN_PADDING + 2 * _tree.get_theme_constant("h_separation")
	for column in range(1, COLUMNS.size()):
		var width := font.get_string_size(COLUMNS[column], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		for item in _tree.get_root().get_children():
			width = maxf(width, font.get_string_size(item.get_text(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		_tree.set_column_custom_minimum_width(column, int(width) + padding)


func _on_selected() -> void:
	var save := _selected()
	%Delete.disabled = save.is_empty()
	%Confirm.disabled = not _saving and (save.is_empty() or save.broken)
	if _saving and not save.is_empty():
		_name.text = save.name


func _selected() -> Dictionary:
	var item := _tree.get_selected()
	return _saves[item.get_index()] if item != null else {}


## Speichern unter dem eingegebenen Namen bzw. den gewählten Stand laden
func _confirm() -> void:
	if _saving:
		var save_name := _name.text.strip_edges()
		if save_name.is_empty():
			_name.grab_focus()
			return
		var exists := FileAccess.file_exists(SaveSerializer.directory().path_join(SaveSerializer.file_for(save_name)))
		if exists and not await Ui.confirm(I18n.t("Spielstand „%s“ überschreiben?") % save_name):
			return
		_report(SaveSerializer.save(save_name), I18n.t("Spiel „%s“ ist gesichert.") % save_name)
		_fill_saves()
		return
	var save := _selected()
	if save.is_empty() or save.broken:
		return
	if SaveSerializer.load_game(save.file) == OK:
		close()
	else:
		await Ui.message(I18n.t("Der Spielstand „%s“ lässt sich nicht laden.") % save.name)


func _delete() -> void:
	var save := _selected()
	if save.is_empty() or not await Ui.confirm(I18n.t("Spielstand „%s“ wirklich löschen?") % save.name):
		return
	SaveSerializer.delete(save.file)
	_fill_saves()


## Fortsetzen: den zuletzt gesicherten (lesbaren) Stand laden
func _continue() -> void:
	for save in SaveSerializer.list():
		if not save.broken and SaveSerializer.load_game(save.file) == OK:
			close()
			return
	await Ui.message(I18n.t("Es gibt keinen Spielstand zum Fortsetzen."))


## Neues Spiel (G13.1): Startbildschirm mit Startgruppe, Spielmodus und Regeln, danach ggf. die Erschaffung
## (`NewGameFlow`); zurück aus dem Startbildschirm heißt zurück in dieses Menü
func _new_game() -> void:
	if not title_mode and not await Ui.confirm(I18n.t("Wirklich ein neues Spiel beginnen? Was nicht gespeichert ist, geht verloren.")):
		return
	visible = false
	var started: bool = await load("res://ui/new_game/new_game_flow.gd").run()
	if started:
		visible = true
		close()
	else:
		visible = true


## Intro bzw. Credits (G13.3, nur im Hauptmenü): das Menü tritt so lange zur Seite
func _run_hidden(action: Callable) -> void:
	visible = false
	await action.call()
	visible = true


func _quit() -> void:
	if await Ui.confirm(I18n.t("Wirklich beenden? Was nicht gespeichert ist, geht verloren.")):
		get_tree().quit()


func _report(error: Error, success: String) -> void:
	if error == OK:
		%SlotsTitle.text = success
	else:
		Ui.message(I18n.t("Speichern fehlgeschlagen (%s).") % error_string(error))


## Gespeichert wird in der Erkundung, auf der Reise, im Lager und – anders als im Original – im Kampf, wenn ein Held am
## Zug ist (`FightScreen.can_save`, 29.11.2026); nie während eines Ereignisses
func _can_save() -> bool:
	# Im Gebäude (29.11.2026): wenn das Menü des Hauses ruht bzw. der Ladenbildschirm wartet (auch wenn ein Ereignis das
	# Haus betreten hat und aufs Verlassen wartet)
	var in_event := InputManager.event_running() and SceneRouter.current_mode != &"fight"
	var building: int = (load("res://locations/buildings/building_screen.gd") as Script).call("save_check", in_event)
	if building == 0:
		return false
	if in_event:
		return not (load("res://events/event_runner.gd") as Script).call("save_point").is_empty()
	if SceneRouter.current_mode == &"fight":
		return SceneRouter.current != null and SceneRouter.current.call("can_save")
	if building == 1:
		return true
	# Lager: nur, wenn sein Menü ruht (nicht beim Schlafen oder Aufschlagen)
	if SceneRouter.current_mode == &"camp" and SceneRouter.current != null and SceneRouter.current.has_method("can_save"):
		return SceneRouter.current.call("can_save")
	return SceneRouter.current_mode in [&"exploration", &"travel", &"camp", &"building"]


func _on_action(action: StringName, context: InputManager.Context) -> void:
	if locked or visible:
		return
	# Während eines Ereignisses (29.11.2026): im Kampf und in einem Fenster des Ereignisses, das auf den Spieler wartet
	# (Speicherpunkt am Beginn des Knotens); zwischen zwei Fenstern (Animation, Warten) nicht
	var in_event := InputManager.event_running()
	var allowed := [InputManager.Context.EXPLORATION, InputManager.Context.FIGHT, InputManager.Context.TRAVEL,
		InputManager.Context.CAMP, InputManager.Context.BUILDING]
	if in_event:
		allowed = [InputManager.Context.FIGHT, InputManager.Context.POPUP, InputManager.Context.BUILDING]
	elif SceneRouter.current_mode == &"fight":
		allowed.append(InputManager.Context.POPUP)   # Fenster im Kampf (Feuerdämon); Speichern nur, wo `can_save`
	if not context in allowed:
		return
	match action:
		&"game_menu":
			open()
		&"quick_save":
			if _can_save():
				SaveSerializer.save(QUICK_SAVE)
				Ui.message(I18n.t("Schnellgespeichert."))
		&"quick_load":
			var file := SaveSerializer.file_for(QUICK_SAVE)
			if FileAccess.file_exists(SaveSerializer.directory().path_join(file)):
				SaveSerializer.load_game(file)


## Esc: aus der Liste zurück ins Menü, aus dem Menü zurück ins Spiel
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		# Ein Fenster darüber (z. B. Voraussetzungen der Klassen aus der Hilfe) schließt sich selbst
		if Ui.window_above_menu():
			return
		get_viewport().set_input_as_handled()
		if _sliding:
			return
		if _update.visible:
			_update.back()
		elif _options.visible:
			_options.back()
		elif _equipment.visible:
			_equipment.back()
		elif _rules_help.visible:
			_rules_help.back()
		elif %HelpPanel.visible:
			_show_main()
		elif _slots.visible:
			_show_main()
		elif not title_mode:
			close()
