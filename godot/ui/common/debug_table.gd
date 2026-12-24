class_name DebugTable
extends NinePatchRect
## Auswahltabelle fuer die Debug-Konsole (Gegenstaende, Kaempfe, Karten): Spalten mit Kopfzeile,
## optional ein Bild je Zeile, scrollbar (Mausrad, Scrollbalken), Auswahl per Klick oder
## Eingabe. Das Filterfeld über der Tabelle zeigt nur Zeilen, in denen der Text vorkommt (alle Spalten,
## Groß-/Kleinschreibung egal). Rechtsklick oder Esc bricht ab. Kein Fenster des Originals.

signal chosen(index: int)

## Bilder in der Tabelle hoechstens so breit
const ICON_WIDTH := 16
## Abstand rechts neben dem laengsten Text einer Spalte
const COLUMN_PADDING := 8


var _filter := LineEdit.new()
var _rows: Array[TreeItem] = []


func _ready() -> void:
	ModalShield.guard(self)
	%Tree.item_selected.connect(func() -> void: chosen.emit(%Tree.get_selected().get_metadata(0)))
	_filter.placeholder_text = "Filter ..."
	_filter.clear_button_enabled = true
	_filter.text_changed.connect(_apply_filter)
	_filter.text_submitted.connect(func(_text: String) -> void: _choose_single_match())
	%Title.add_sibling(_filter)


## `rows`: je Zeile ein Array mit so vielen Texten wie `columns`; `icons` (optional): je Zeile ein
## Bild in Spalte `icon_column`. Liefert den Zeilenindex, -1 = Abbruch.
func choose(title: String, columns: PackedStringArray, rows: Array, icons: Array = [],
		icon_column := 1, filter := "") -> int:
	%Title.text = title
	var tree: Tree = %Tree
	tree.clear()
	tree.columns = columns.size()
	tree.column_titles_visible = true
	var widths := _column_widths(tree, columns, rows)
	var icon_space := ICON_WIDTH + 4 if not icons.is_empty() else 0
	var total := 0
	for i in columns.size():
		widths[i] += icon_space if i == icon_column else 0
		total += widths[i]
	# jede Spalte so breit wie ihr längster Text; reicht die Breite nicht, scrollt die Tabelle waagrecht,
	# sonst bekommt die letzte Spalte den Rest
	for i in columns.size():
		tree.set_column_title(i, columns[i])
		tree.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i, widths[i])
		tree.set_column_expand(i, i == columns.size() - 1 and total < tree.size.x)
		tree.set_column_clip_content(i, false)
	var root := tree.create_item()
	_rows.clear()
	for r in rows.size():
		var item := tree.create_item(root)
		_rows.append(item)
		item.set_metadata(0, r)
		for c in columns.size():
			item.set_text(c, str(rows[r][c]))
			item.set_tooltip_text(c, str(rows[r][c]))
		if r < icons.size() and icons[r] != null:
			item.set_icon(icon_column, icons[r])
			item.set_icon_max_width(icon_column, ICON_WIDTH)
	_filter.text = filter
	_apply_filter(filter)
	show()
	if filter.is_empty():
		tree.grab_focus()
	else:
		_filter.grab_focus()
	var index: int = await chosen
	hide()
	return index


## Nur Zeilen zeigen, in denen `text` vorkommt
func _apply_filter(text: String) -> void:
	var wanted := text.strip_edges().to_lower()
	var tree: Tree = %Tree
	for item in _rows:
		var line := ""
		for c in tree.columns:
			line += item.get_text(c).to_lower() + " "
		item.visible = wanted.is_empty() or wanted in line


## Enter im Filterfeld: bleibt genau eine Zeile übrig, ist sie gewählt
func _choose_single_match() -> void:
	var shown := _rows.filter(func(item: TreeItem) -> bool: return item.visible)
	if shown.size() == 1:
		chosen.emit(shown[0].get_metadata(0))


## Breite des laengsten Texts je Spalte (Kopf eingeschlossen) in Pixeln, mit etwas Abstand
func _column_widths(tree: Tree, columns: PackedStringArray, rows: Array) -> PackedInt32Array:
	var font := tree.get_theme_font("font")
	var font_size := tree.get_theme_font_size("font_size")
	var widths := PackedInt32Array()
	for c in columns.size():
		var width := font.get_string_size(columns[c], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		for row: Array in rows:
			width = maxf(width, font.get_string_size(str(row[c]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		widths.append(int(width) + COLUMN_PADDING + 2 * tree.get_theme_constant("h_separation"))
	return widths


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		chosen.emit(-1)
