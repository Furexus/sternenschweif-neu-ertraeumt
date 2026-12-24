class_name DebugFlags
extends NinePatchRect
## Merkerliste der Debug-Konsole (Befehl `flags`, G1.4): alle Merker und Zähler aus dem Katalog
## (`Database.flags()`), gesetzte grün, nicht gesetzte rot. Filter nach Bereich (Dungeon, Stadt,
## Überland, Gespräche, Spiellogik) und Ort bzw. Ereignisart, Suche in Name und Beschreibung,
## „nur gesetzte“. Doppelklick oder Enter schaltet einen Ja/Nein-Merker um bzw. öffnet beim Zähler
## das Wertfeld. Jede Spalte ist so breit wie ihr längster Text; passt die Zeile nicht ins Fenster,
## scrollt die Liste waagrecht. Rechtsklick oder Esc schließt. Kein Fenster des Originals.

signal closed

const COLUMNS := ["Merker", "Wert", "Bereich", "Beschreibung"]
## Abstand rechts neben dem längsten Text einer Spalte
const COLUMN_PADDING := 8
const COLOR_SET := Color(0.45, 0.9, 0.4)
const COLOR_UNSET := Color(0.95, 0.35, 0.3)
const VALUE_COLUMN := 1

var _catalog: FlagCatalog
var _world: WorldState

@onready var _tree: Tree = %Tree
@onready var _area: OptionButton = %Area
@onready var _sub_area: OptionButton = %SubArea
@onready var _search: LineEdit = %Search
@onready var _only_set: CheckBox = %OnlySet


func _ready() -> void:
	ModalShield.guard(self)
	_tree.columns = COLUMNS.size()
	_tree.column_titles_visible = true
	for i in COLUMNS.size():
		_tree.set_column_title(i, COLUMNS[i])
		_tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		# nicht abschneiden, lieber waagrecht scrollen
		_tree.set_column_expand(i, i == COLUMNS.size() - 1)
		_tree.set_column_clip_content(i, false)
	_tree.item_activated.connect(_on_activated)
	_tree.item_edited.connect(_on_edited)
	_area.item_selected.connect(func(_index: int) -> void: _fill_sub_areas(); refresh())
	_sub_area.item_selected.connect(func(_index: int) -> void: refresh())
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	_only_set.toggled.connect(func(_on: bool) -> void: refresh())


## Zeigt `catalog` mit den Werten aus `world`; kehrt zurück, wenn das Fenster geschlossen wird
func open(catalog: FlagCatalog, world: WorldState, search := "") -> void:
	_catalog = catalog
	_world = world
	_area.clear()
	_area.add_item("Alle Bereiche")
	_area.set_item_metadata(0, "")
	var found := {}
	for area in catalog.areas():
		found[area.get_slice("/", 0)] = true
	for key: String in FlagCatalog.AREA_NAMES:
		if found.has(key):
			_area.add_item(FlagCatalog.area_name(key))
			_area.set_item_metadata(_area.item_count - 1, key)
	_fill_sub_areas()
	_search.text = search
	refresh()
	show()
	_tree.grab_focus()
	await closed
	hide()


## Bereich wählen (Schlüssel wie `dungeon` bzw. `dungeon/binge3`, "" = alle); für Prüfungen
func select_area(area: String) -> void:
	_area.select(_index_of(_area, area.get_slice("/", 0)))
	_fill_sub_areas()
	if area.contains("/"):
		_sub_area.select(_index_of(_sub_area, area))
	refresh()


## Liste nach den Filtern neu aufbauen
func refresh() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var top: String = _area.get_item_metadata(_area.selected)
	var sub: String = _sub_area.get_item_metadata(_sub_area.selected) if _sub_area.item_count > 0 else ""
	var needle := _search.text.strip_edges().to_lower()
	var shown := 0
	var set_count := 0
	for entry in _catalog.entries():
		if not _matches(entry, top, sub, needle):
			continue
		if _only_set.button_pressed and not _world.is_set(entry.name):
			continue
		var item := _tree.create_item(root)
		item.set_metadata(0, entry.name)
		item.set_text(0, entry.name)
		item.set_text(2, ", ".join(entry.areas))
		# einzeilig; das Minuszeichen fehlt der Pixelschrift (die Ersatzschrift macht die Zeile hoch)
		item.set_text(3, entry.description.replace("\n", " ").replace("−", "-"))
		item.set_tooltip_text(0, _tooltip(entry))
		_show_value(item, entry)
		shown += 1
		if _world.is_set(entry.name):
			set_count += 1
	_fit_columns()
	%Title.text = "Merker: %d angezeigt, davon %d gesetzt (Katalog %d)" % [shown, set_count, _catalog.size()]


## Jede Spalte so breit wie ihr längster Text (Kopf eingeschlossen); zusammen breiter als das
## Fenster, bekommt die Liste einen waagrechten Scrollbalken
func _fit_columns() -> void:
	var font := _tree.get_theme_font("font")
	var font_size := _tree.get_theme_font_size("font_size")
	var padding := COLUMN_PADDING + 2 * _tree.get_theme_constant("h_separation")
	for column in COLUMNS.size():
		var width := font.get_string_size(COLUMNS[column], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		for item in _tree.get_root().get_children():
			width = maxf(width, font.get_string_size(item.get_text(column), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		_tree.set_column_custom_minimum_width(column, int(width) + padding)


## Zeilen der Liste (Name, Wert als Text), für Prüfungen
func rows() -> Array[Array]:
	var result: Array[Array] = []
	for item in _tree.get_root().get_children():
		result.append([item.get_text(0), item.get_text(VALUE_COLUMN), item.get_custom_color(0)])
	return result


func _matches(entry: FlagCatalog.Entry, top: String, sub: String, needle: String) -> bool:
	if not sub.is_empty() and sub not in entry.areas:
		return false
	if not top.is_empty() and sub.is_empty() \
			and not Array(entry.areas).any(func(area: String) -> bool: return area.get_slice("/", 0) == top):
		return false
	return needle.is_empty() or entry.name.to_lower().contains(needle) \
			or entry.description.to_lower().contains(needle)


func _fill_sub_areas() -> void:
	_sub_area.clear()
	var top: String = _area.get_item_metadata(_area.selected)
	_sub_area.add_item("Alle Orte")
	_sub_area.set_item_metadata(0, "")
	_sub_area.disabled = top.is_empty()
	if top.is_empty():
		return
	for area in _catalog.areas():
		if area.get_slice("/", 0) == top:
			_sub_area.add_item(FlagCatalog.area_name(area))
			_sub_area.set_item_metadata(_sub_area.item_count - 1, area)


func _index_of(button: OptionButton, key: String) -> int:
	for i in button.item_count:
		if button.get_item_metadata(i) == key:
			return i
	return 0


func _show_value(item: TreeItem, entry: FlagCatalog.Entry) -> void:
	var value := _world.flag(entry.name)
	if entry.is_counter():
		item.set_text(VALUE_COLUMN, str(value))
		item.set_editable(VALUE_COLUMN, true)
	else:
		item.set_text(VALUE_COLUMN, "ja" if value != 0 else "nein")
	var colour := COLOR_SET if value != 0 else COLOR_UNSET
	for column in COLUMNS.size():
		item.set_custom_color(column, colour)


func _tooltip(entry: FlagCatalog.Entry) -> String:
	var lines := ["%s (%s)" % [entry.name, "Zähler" if entry.is_counter() else "Ja/Nein"]]
	if not entry.set_in.is_empty():
		lines.append("gesetzt in: " + ", ".join(entry.set_in))
	if not entry.read_in.is_empty():
		lines.append("gelesen in: " + ", ".join(entry.read_in))
	return "\n".join(lines)


## Doppelklick/Enter: Ja/Nein umschalten, beim Zähler das Wertfeld öffnen
func _on_activated() -> void:
	var item := _tree.get_selected()
	var entry := _catalog.entry(item.get_metadata(0))
	if entry.is_counter():
		_tree.set_selected(item, VALUE_COLUMN)
		_tree.edit_selected(true)
		return
	_world.set_flag(entry.name, 0 if _world.is_set(entry.name) else 1)
	_show_value(item, entry)


func _on_edited() -> void:
	var item := _tree.get_edited()
	var entry := _catalog.entry(item.get_metadata(0))
	var text := item.get_text(VALUE_COLUMN).strip_edges()
	if text.lstrip("-").is_valid_int():
		_world.set_flag(entry.name, text.to_int())
	_show_value(item, entry)


## Rechtsklick vor der Liste abfangen (der Baum schluckt ihn sonst)
func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		closed.emit()


## Esc erst danach: bricht zuerst das Wertfeld eines Zählers ab, dann schließt es das Fenster
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
