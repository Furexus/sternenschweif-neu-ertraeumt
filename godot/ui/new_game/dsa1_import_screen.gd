class_name Dsa1ImportScreen
extends CanvasLayer
## Bildschirm „Helden aus der Schicksalsklinge“ (G13.1c, Startgruppe „DSA 1 Import“ im Startbildschirm): Spielstand
## (`*.GAM`) wählen, die umgewandelten Helden ansehen (`Dsa1Import`) und nur Portrait und Geschlecht ändern – alles
## andere ist fest (Nutzerentscheidung 02.12.2026). Das Portrait kommt wie im Original aus der Prüfsumme (gleiches Motiv
## aus Sternenschweif); „Alte Schicksalsklinge-Portraits übernehmen“ nimmt die alten Bilder (32 × 32), ebenso wenn
## kein Motiv erkannt wird. Übernommene Bilder liegen danach im Ordner `portraits` und bleiben wählbar. Ein Klick aufs
## Portrait öffnet die Portraitwahl der Erschaffung (`PortraitPicker`).
##
## „Spiel beginnen“ meldet `finished` mit {"heroes": Array[Hero], "purse": int}, „Zurück“ bzw. Esc mit {}.

signal finished(result: Dictionary)

const COLOR_NAME := Color(0.949, 0.851, 0.149)
const COLOR_NOTE := Color(0.85, 0.75, 0.6)
const PORTRAIT_SIZE := Vector2(64, 64)
const GENDER_ITEMS := ["Männlich", "Weiblich", "Divers"]  # TR (Reihenfolge wie Hero.Gender)
const TEXT_CHOOSE := "Wählt einen Spielstand der Schicksalsklinge (*.GAM) aus dem Ordner GAMES der alten Installation."
const TEXT_NO_FILE := "Noch kein Spielstand gewählt."
const TEXT_LOADED := "%d Helden aus der Gruppe. Ihr könnt Portrait und Geschlecht ändern, alles andere ist fest."
const TEXT_REMOVED := "Bleibt zurück: %s"
const TEXT_OLD_PORTRAIT := "altes Portrait (kein Motiv erkannt)"
const TEXT_PURSE := "Gruppenkasse: %s"
const TEXT_TITLE := "Spielstand der Schicksalsklinge wählen"
const TEXT_FILTER := "Spielstände der Schicksalsklinge"
const TEXT_LEVEL := "%s, Stufe %d"

var _result: Dsa1Import.Result
var _file_dialog: FileDialog
var _busy := false


func _ready() -> void:
	%ChooseFile.pressed.connect(_choose_file)
	%Back.pressed.connect(_cancel)
	%Start.pressed.connect(_confirm)
	%OldPortraits.toggled.connect(_on_old_portraits)
	%PortraitPicker.changed.connect(_fill_list)
	%PortraitPicker.closed.connect(func() -> void:
		%PortraitPicker.hide()
		_fill_list())
	_show_result()


## Gleich einen Spielstand lesen (ohne Dateiauswahl; Prüfungen und „Spielstand wählen“)
func load_file(path: String) -> void:
	_result = Dsa1Import.read_file(path)
	%FileName.text = path.get_file()
	%OldPortraits.set_pressed_no_signal(false)
	if _result.error.is_empty():
		for entry in _result.entries:
			entry.hero.money_heller = 0
			if entry.matched_head < 0:
				Dsa1Import.use_old_portrait(entry)
	_show_result()


## Die Helden (nach Änderungen)
func heroes() -> Array[Hero]:
	var result: Array[Hero] = []
	if _result != null and _result.error.is_empty():
		for entry in _result.entries:
			result.append(entry.hero)
	return result


func entries() -> Array[Dsa1Import.Entry]:
	return _result.entries if _result != null else ([] as Array[Dsa1Import.Entry])


func _show_result() -> void:
	var ok := _result != null and _result.error.is_empty()
	if _result == null:
		%FileName.text = I18n.t(TEXT_NO_FILE)
		%Status.text = I18n.t(TEXT_CHOOSE)
	elif not ok:
		%Status.text = _result.error
	else:
		%Status.text = I18n.t(TEXT_LOADED) % _result.entries.size()
	%OldPortraits.visible = ok
	%Purse.visible = ok
	%Start.disabled = not ok
	if ok:
		%Purse.text = I18n.t(TEXT_PURSE) % GameState.rules.trade.money_text(_result.purse)
	_fill_list()


func _fill_list() -> void:
	for child in %HeroList.get_children():
		%HeroList.remove_child(child)
		child.queue_free()
	if _result == null or not _result.error.is_empty():
		return
	for entry in _result.entries:
		%HeroList.add_child(_row(entry))


## Eine Zeile: Portrait (Klick = Portraitwahl), Name, Klasse und Stufe, Geschlecht, was zurückbleibt
func _row(entry: Dsa1Import.Entry) -> Control:
	var hero := entry.hero
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var portrait := TextureButton.new()
	portrait.texture_normal = hero.portrait
	portrait.ignore_texture_size = true
	portrait.stretch_mode = TextureButton.STRETCH_SCALE
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.focus_mode = Control.FOCUS_NONE
	portrait.tooltip_text = I18n.t("Portrait wählen")
	portrait.pressed.connect(_open_portraits.bind(hero))
	row.add_child(portrait)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lines)
	var name_label := Label.new()
	name_label.text = hero.character_name
	name_label.add_theme_color_override(&"font_color", COLOR_NAME)
	lines.add_child(name_label)
	var info := Label.new()
	info.text = I18n.t(TEXT_LEVEL) % [hero.class_title(), hero.level]
	if PortraitCatalog.is_custom(hero.portrait_source) and entry.matched_head < 0:
		info.text += " – " + I18n.t(TEXT_OLD_PORTRAIT)
	lines.add_child(info)
	var gender := OptionButton.new()
	gender.focus_mode = Control.FOCUS_NONE
	for item: String in GENDER_ITEMS:
		gender.add_item(I18n.t(item))
	gender.select(int(hero.gender))
	gender.item_selected.connect(_set_gender.bind(hero))
	gender.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lines.add_child(gender)
	if not entry.removed.is_empty():
		var removed := Label.new()
		removed.text = I18n.t(TEXT_REMOVED) % ", ".join(entry.removed)
		removed.add_theme_color_override(&"font_color", COLOR_NOTE)
		removed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		removed.custom_minimum_size.x = 200
		lines.add_child(removed)
	return row


## Geschlecht ändern: Anrede und Kampffigur folgen (ein diverser Held behält die bisherige Anrede)
func _set_gender(index: int, hero: Hero) -> void:
	var gender := index as Hero.Gender
	if gender != Hero.Gender.DIVERSE:
		hero.voice_gender = gender
	hero.gender = gender
	hero.figure = Dsa1Import.load_figure(hero)
	_fill_list()


func _open_portraits(hero: Hero) -> void:
	if _busy:
		return
	%PortraitPicker.show_for(hero)
	%PortraitPicker.show()


func _on_old_portraits(on: bool) -> void:
	if _result == null:
		return
	for entry in _result.entries:
		if on:
			Dsa1Import.use_old_portrait(entry)
		else:
			Dsa1Import.use_matched_portrait(entry)
	_fill_list()


func _choose_file() -> void:
	if _busy:
		return
	_busy = true
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.filters = PackedStringArray(["*.gam, *.GAM ; " + I18n.t(TEXT_FILTER)])
		_file_dialog.use_native_dialog = true
		_file_dialog.title = I18n.t(TEXT_TITLE)
		add_child(_file_dialog)
	var state := {"done": false, "path": ""}
	var on_selected := func(path: String) -> void:
		state.path = path
		state.done = true
	var on_cancelled := func() -> void: state.done = true
	_file_dialog.file_selected.connect(on_selected)
	_file_dialog.canceled.connect(on_cancelled)
	_file_dialog.popup_centered_ratio(0.8)
	while not state.done and is_inside_tree():
		await get_tree().process_frame
	_file_dialog.file_selected.disconnect(on_selected)
	_file_dialog.canceled.disconnect(on_cancelled)
	_busy = false
	if not str(state.path).is_empty():
		load_file(state.path)


func _confirm() -> void:
	if _busy or %PortraitPicker.visible or heroes().is_empty():
		return
	finished.emit({"heroes": heroes(), "purse": _result.purse})


func _cancel() -> void:
	if _busy:
		return
	finished.emit({})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _busy and not %PortraitPicker.visible:
		get_viewport().set_input_as_handled()
		_cancel()
