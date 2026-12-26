class_name FigurePicker
extends PanelContainer
## Wahl der Kampffigur in der Charaktererschaffung, aufgebaut wie die Portraitwahl (`PortraitPicker`): zuerst die Figuren der Klasse
## und des Geschlechts (divers: beide; ohne Klasse alle Klassen), mit „Alle Figuren anzeigen“ alle, nach Klasse und Geschlecht
## gefiltert. Die Figuren stehen 1:1 da, nie vergrößert (Nutzerwunsch 26.12.2026). Gelbe Umrandung unter der Maus (die Figur dreht sich dann), rote um die gewählte. Setzt `Hero.figure`.

signal changed
signal closed

const YELLOW := PortraitPicker.YELLOW
const RED := PortraitPicker.RED
const CELL := Vector2(64, 64)

var hero: Hero
var show_all := false
var _full_bottom := 0.0


func _ready() -> void:
	ModalShield.guard(self)
	_full_bottom = offset_bottom
	for i in PortraitPicker.OWN_FILTER:
		%ClassFilter.add_item(I18n.t(PortraitPicker.CLASS_FILTERS[i]))
	for item: String in PortraitPicker.GENDER_FILTERS:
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
	%Close.pressed.connect(closed.emit)


func show_for(target: Hero) -> void:
	hero = target
	show_all = false
	%ShowAll.set_pressed_no_signal(false)
	%ClassFilter.select(PortraitCatalog.group(hero.hero_class))
	%GenderFilter.select(0 if hero.gender == Hero.Gender.DIVERSE else 1 + int(hero.gender))
	_update_filters()
	_rebuild()


func _update_filters() -> void:
	%ClassFilter.visible = show_all
	%GenderFilter.visible = show_all


## Namen der Figuren, die das Raster gerade zeigt
func figure_names() -> PackedStringArray:
	var gender: Hero.Gender = hero.gender
	if show_all:
		gender = [Hero.Gender.DIVERSE, Hero.Gender.MALE, Hero.Gender.FEMALE][%GenderFilter.selected]
	return FigureCatalog.names(%ClassFilter.selected if show_all else PortraitCatalog.group(hero.hero_class), gender)


func _rebuild() -> void:
	for child in %Grid.get_children():
		child.queue_free()
	if hero == null:
		return
	var current := FigureCatalog.name_of(FigureCatalog.figure_of(hero))
	var shown := figure_names()
	for figure_name in shown:
		%Grid.add_child(_cell(figure_name, figure_name == current))
	var columns: int = %Grid.columns
	for i in (columns - shown.size() % columns) % columns if not shown.is_empty() else columns:
		var filler := ColorRect.new()
		filler.color = Color.BLACK
		filler.custom_minimum_size = CELL
		filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		%Grid.add_child(filler)
	_fit_height(maxi(1, ceili(shown.size() / float(columns))))


func _cell(figure_name: String, chosen: bool) -> Panel:
	var cell := Panel.new()
	var black := StyleBoxFlat.new()
	black.bg_color = Color.BLACK
	cell.add_theme_stylebox_override(&"panel", black)
	cell.custom_minimum_size = CELL
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cell.set_meta(&"figure", figure_name)
	var view := FigureView.new()
	view.figure = FigureCatalog.load_figure(figure_name)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	cell.add_child(view)
	var frame := ReferenceRect.new()
	frame.editor_only = false
	frame.border_width = 1
	frame.border_color = RED
	frame.visible = chosen
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	cell.add_child(frame)
	cell.mouse_entered.connect(func() -> void:
		view.turning = true
		if not chosen:
			frame.border_color = YELLOW
			frame.visible = true)
	cell.mouse_exited.connect(func() -> void:
		view.turning = false
		frame.border_color = RED
		frame.visible = chosen)
	cell.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pick(figure_name))
	return cell


## So hoch wie `rows` Reihen und die Leiste, höchstens die volle Höhe (dann scrollt das Raster)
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


func pick(figure_name: String) -> void:
	hero.figure = FigureCatalog.load_figure(figure_name)
	changed.emit()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
