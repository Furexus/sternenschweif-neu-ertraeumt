class_name PortraitPicker
extends PanelContainer
## Portraitwahl der Charaktererschaffung (G13.1): ein Raster, das oben links dort beginnt, wo sonst „Portrait auswählen“
## steht. Anders als im Original nicht an die Klasse gebunden:
##
## - Voreinstellung: die Bilder der Klasse und des Geschlechts des Helden (divers: beide; ohne Klasse alle Klassen).
## - „Alle Portraits anzeigen“: Filter nach Klasse (mit „Eigene“) und Geschlecht.
## - „Eigenes laden“: ein Bild (*.png, *.jpg) in den Ordner `portraits` übernehmen; danach die Frage nach einem eigenen
##   Bild für den angeschlagenen Zustand (Endung `_bruised`), mit Vorschau. Rechtsklick auf ein eigenes Bild löscht es.
## - „Angeschlagen“: das Bild für den angeschlagenen Zustand wählen. Weicht es vom Standard ab (beim Original dieselbe
##   Nummer aus CHEADS2, bei eigenen Bildern die `_bruised`-Datei bzw. das Bild selbst), fragt das Fenster nach.
##
## Gelbe Umrandung unter der Maus, rote um das gewählte Bild. Ändert `hero` direkt und meldet `changed`.
##
## Das Fenster ist nur so hoch wie die Bilder (Nutzerwunsch 21.11.2026); die angefangene letzte Reihe füllen schwarze
## Felder. Erst wenn die Bilder nicht passen (etwa alle Portraits), reicht es bis zur vollen Höhe und scrollt.

signal changed
signal closed

const YELLOW := Color(0.949, 0.851, 0.149)
const RED := Color(0.85, 0.1, 0.05)
const CELL := Vector2(64, 64)
const CLASS_FILTERS := ["Alle Klassen", "Gaukler", "Jäger", "Krieger", "Streuner", "Thorwaler", "Zwerge", "Hexen",  # TR
	"Druiden", "Magier", "Elfen", "Eigene"]  # TR
const GENDER_FILTERS := ["Alle", "Männlich", "Weiblich"]  # TR
const OWN_FILTER := 11
const TEXT_DIFFERENT := "Euer Portrait im angeschlagenen Zustand weicht vom Standard-Portrait ab. Ist das so gewünscht?"
const TEXT_YES := "Ja"
const TEXT_RESTORE := "Nein, Standard wiederherstellen"
const TEXT_ASK_BRUISED := "Wollt ihr ein eigenes Portrait für den angeschlagenen Zustand einfügen? Ohne eines gilt das normale Bild auch angeschlagen."
const TEXT_DELETE := "Das eigene Portrait „%s“ löschen (mit seinem angeschlagenen Bild)?"
const TEXT_IMPORT_FAILED := "Das Bild ließ sich nicht laden."
const TEXT_OK := "Verstanden"

var hero: Hero
var wounded_mode := false
var show_all := false
var _busy := false
var _file_dialog: FileDialog
## Unterer Rand bei voller Höhe (aus der Szene, in der das Fenster liegt)
var _full_bottom := 0.0


func _ready() -> void:
	ModalShield.guard(self)
	_full_bottom = offset_bottom
	for item: String in CLASS_FILTERS:
		%ClassFilter.add_item(I18n.t(item))
	for item: String in GENDER_FILTERS:
		%GenderFilter.add_item(I18n.t(item))
	%ClassFilter.item_selected.connect(func(_index: int) -> void: _rebuild())
	%GenderFilter.item_selected.connect(func(_index: int) -> void: _rebuild())
	%ShowAll.toggled.connect(func(on: bool) -> void:
		show_all = on
		if on:
			%ClassFilter.select(0)
			%GenderFilter.select(0)
		_update_filters()
		_rebuild())
	%Wounded.toggled.connect(func(on: bool) -> void:
		wounded_mode = on
		_rebuild())
	%Import.pressed.connect(_import)
	%Close.pressed.connect(closed.emit)
	%PreviewOk.pressed.connect(func() -> void: %Preview.set_meta(&"answer", true); %Preview.hide())
	%PreviewCancel.pressed.connect(func() -> void: %Preview.set_meta(&"answer", false); %Preview.hide())


func show_for(target: Hero) -> void:
	hero = target
	wounded_mode = false
	show_all = false
	%ShowAll.set_pressed_no_signal(false)
	%Wounded.set_pressed_no_signal(false)
	%Preview.hide()
	%ClassFilter.select(PortraitCatalog.group(hero.hero_class))
	%GenderFilter.select(0 if hero.gender == Hero.Gender.DIVERSE else 1 + int(hero.gender))
	_update_filters()
	_rebuild()


func _update_filters() -> void:
	%ClassFilter.visible = show_all
	%GenderFilter.visible = show_all


## Quellen der Bilder, die das Raster gerade zeigt
func sources() -> PackedStringArray:
	var result := PackedStringArray()
	var class_filter: int = %ClassFilter.selected if show_all else PortraitCatalog.group(hero.hero_class)
	var gender_filter: int = %GenderFilter.selected if show_all else (0 if hero.gender == Hero.Gender.DIVERSE \
		else 1 + int(hero.gender))
	if class_filter != OWN_FILTER:
		var classes: Array[int] = []
		if class_filter == 0:
			for g in range(1, PortraitCatalog.ELF_GROUP + 1):
				classes.append(g)
		else:
			classes.append(class_filter)
		var gender: Hero.Gender = [Hero.Gender.DIVERSE, Hero.Gender.MALE, Hero.Gender.FEMALE][gender_filter]
		for g in classes:
			for index in PortraitCatalog.heads(g, gender):
				result.append(PortraitCatalog.nlt_source(index))
	if show_all and (class_filter == 0 or class_filter == OWN_FILTER):
		for file in PortraitCatalog.custom_files(wounded_mode):
			result.append(PortraitCatalog.custom_source(file))
		if wounded_mode:
			for file in PortraitCatalog.custom_files(false):
				result.append(PortraitCatalog.custom_source(file))
	return result


func _current() -> String:
	if not wounded_mode:
		return hero.portrait_source
	return hero.portrait_wounded_source if not hero.portrait_wounded_source.is_empty() \
		else PortraitCatalog.default_wounded(hero.portrait_source)


func _rebuild() -> void:
	for child in %Grid.get_children():
		child.queue_free()
	if hero == null:
		return
	%Mode.text = I18n.t("Angeschlagenes Portrait wählen") if wounded_mode else ""
	var current := _current()
	for source in sources():
		var cell := TextureRect.new()
		cell.custom_minimum_size = CELL
		cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var nlt := not PortraitCatalog.is_custom(source)
		# Originalbilder groß (normal und angeschlagen), außer die Option HD-Portraits ist aus
		cell.texture = PortraitCatalog.texture(source, wounded_mode and nlt, nlt and Settings.hd_portraits)
		if cell.texture == null:
			cell.texture = PortraitCatalog.texture(source, wounded_mode and nlt)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.tooltip_text = source.trim_prefix(PortraitCatalog.CUSTOM_PREFIX) if not nlt else ""
		var frame := ReferenceRect.new()
		frame.editor_only = false
		frame.border_width = 1
		frame.border_color = RED
		frame.visible = source == current
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		cell.add_child(frame)
		cell.mouse_entered.connect(func() -> void:
			if source != current:
				frame.border_color = YELLOW
				frame.visible = true)
		cell.mouse_exited.connect(func() -> void:
			frame.border_color = RED
			frame.visible = source == current)
		cell.gui_input.connect(_on_cell_input.bind(source))
		cell.set_meta(&"source", source)
		%Grid.add_child(cell)
	var count := sources().size()
	var columns: int = %Grid.columns
	for i in (columns - count % columns) % columns if count > 0 else columns:
		var filler := ColorRect.new()
		filler.name = "Empty%d" % i
		filler.color = Color.BLACK
		filler.custom_minimum_size = CELL
		filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		%Grid.add_child(filler)
	_fit_height(maxi(1, ceili(count / float(columns))))


## So hoch wie `rows` Reihen Bilder und die Leiste, höchstens die volle Höhe (dann scrollt das Raster)
func _fit_height(rows: int) -> void:
	var parent := get_parent() as Control
	if parent == null or not is_equal_approx(anchor_bottom, 1.0):
		return
	var separation: int = %Grid.get_theme_constant(&"v_separation")
	var lines_separation: int = $Lines.get_theme_constant(&"separation")
	var panel := get_theme_stylebox(&"panel")
	var toolbar: float = ($Lines/Toolbar as Control).get_combined_minimum_size().y
	var wanted := rows * CELL.y + (rows - 1) * separation + lines_separation + toolbar \
		+ (panel.get_minimum_size().y if panel != null else 0.0)
	offset_bottom = minf(_full_bottom, offset_top + wanted - parent.size.y)


func _on_cell_input(event: InputEvent, source: String) -> void:
	if not event is InputEventMouseButton or not event.pressed or _busy:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		pick(source)
	elif event.button_index == MOUSE_BUTTON_RIGHT and PortraitCatalog.is_custom(source):
		_delete(source.trim_prefix(PortraitCatalog.CUSTOM_PREFIX))


## Bild wählen: normal setzt das angeschlagene auf den Standard zurück; angeschlagen fragt bei Abweichung nach
func pick(source: String) -> void:
	if not wounded_mode:
		hero.portrait_wounded_source = ""
		hero.portrait_source = source
		changed.emit()
		closed.emit()
		return
	if hero.portrait_source.is_empty():
		return
	var standard := PortraitCatalog.default_wounded(hero.portrait_source)
	if source != standard:
		_busy = true
		var answer := await Ui.choose(I18n.t(TEXT_DIFFERENT), [I18n.t(TEXT_YES), I18n.t(TEXT_RESTORE)])
		_busy = false
		if answer != 0:
			source = standard
	hero.portrait_wounded_source = "" if source == standard else source
	PortraitCatalog.apply(hero)
	changed.emit()
	_rebuild()


func _delete(file_name: String) -> void:
	_busy = true
	var yes := await Ui.confirm(I18n.t(TEXT_DELETE) % file_name)
	_busy = false
	if not yes:
		return
	PortraitCatalog.delete_custom(file_name)
	if hero.portrait_source == PortraitCatalog.custom_source(file_name):
		hero.portrait_source = ""
		hero.portrait_wounded_source = ""
		hero.portrait = null
		hero.portrait_large = null
		hero.portrait_wounded = null
		hero.portrait_wounded_large = null
		changed.emit()
	_rebuild()


## Eigenes Bild laden: Datei wählen, Frage nach dem angeschlagenen Bild, Vorschau, übernehmen
func _import() -> void:
	if _busy:
		return
	_busy = true
	var path := await _choose_file()
	if path.is_empty():
		_busy = false
		return
	var bruised_path := ""
	if await Ui.confirm(I18n.t(TEXT_ASK_BRUISED)):
		bruised_path = await _choose_file()
	var normal_image := Image.load_from_file(path)
	if normal_image == null or normal_image.is_empty():
		await Ui.choose(I18n.t(TEXT_IMPORT_FAILED), [I18n.t(TEXT_OK)])
		_busy = false
		return
	var bruised_image := Image.load_from_file(bruised_path) if not bruised_path.is_empty() else null
	%PreviewNormal.texture = ImageTexture.create_from_image(normal_image)
	%PreviewBruised.texture = ImageTexture.create_from_image(bruised_image) \
		if bruised_image != null and not bruised_image.is_empty() else %PreviewNormal.texture
	%Preview.show()
	await %Preview.hidden
	if bool(%Preview.get_meta(&"answer", false)):
		var file_name := PortraitCatalog.import_file(path)
		if not file_name.is_empty() and not bruised_path.is_empty():
			PortraitCatalog.import_file(bruised_path, file_name)
		if not file_name.is_empty():
			show_all = true
			%ShowAll.set_pressed_no_signal(true)
			%ClassFilter.select(OWN_FILTER)
			_update_filters()
			hero.portrait_wounded_source = ""
			hero.portrait_source = PortraitCatalog.custom_source(file_name)
			changed.emit()
			_rebuild()
	_busy = false


## Dateiauswahl des Systems (eine Bilddatei); "" bei Abbruch
func _choose_file() -> String:
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg ; " + I18n.t("Bilder")])
		_file_dialog.use_native_dialog = true
		_file_dialog.title = I18n.t("Portrait wählen")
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
	return state.path


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and not _busy and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
