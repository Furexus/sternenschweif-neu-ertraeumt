class_name PopupList
extends NinePatchRect
## Auswahlliste im Popup-Fenster des Originals (POPUP.NVF), z. B. Zaubersprüche oder Würfelzahl.
## `choose()` zeigt Titel und Einträge und liefert den gewählten Index, −1 bei Rechtsklick oder
## Esc (irgendwo auf dem Bildschirm).
##
## Das Fenster passt sich dem Inhalt an: so breit wie der längste Eintrag samt Spalten (zwischen
## `min_width` und `max_width`, der Titel bricht um), so hoch wie alle Einträge bis `max_height`;
## darüber scrollt es mit dem Scrollbalken des Originals (Theme). Danach bleibt es im Bildschirm.
## Ohne Einträge ist es ein reiner Hinweis, den jeder Klick schließt.

signal chosen(index: int)

## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var OPTION: PackedScene:
	get:
		return load("res://ui/common/PopupOption.tscn")
## Ränder des Fensters (Margin in PopupList.tscn) und Breite des Scrollbalkens (POPUP.NVF 15/16)
const FRAME := Vector2(32, 30)
const SCROLLBAR := 13.0

@export var min_width := 160.0
@export var max_width := 400.0
@export var max_height := 300.0
## Mitten im Bildschirm statt an der gesetzten Position
@export var centered := false

## Wartet gerade auf eine Auswahl (für Prüfläufe, die Klicks nachstellen)
var waiting := false
## Wurde gerade ein Hinweis weggeklickt, nimmt der nächste erst nach `CLICK_GRACE_MS` Klicks an – sonst schloss der
## zweite Klick eines schnellen Doppelklicks gleich den folgenden Hinweis (Lager, „alte Einstellungen“, PT11)
static var _click_closed_ms := -100000
const CLICK_GRACE_MS := 300


## Einträge: [{"text": "Fulminictus", "columns": ["12", "(var)"], "disabled": false,
## "tooltip": "…"}, …]; statt "columns" geht auch '~' im Text für eine Spalte ("Angriff~(3)").
## `header`: Kopfzeile über den Spalten, z. B. ["Zauber", "ZfW", "AE"] (nicht wählbar).
func choose(title: String, entries: Array, header := PackedStringArray()) -> int:
	# Unsichtbar, bis die Größe stimmt; erst dann nimmt die Liste Klicks an
	hide()
	waiting = false
	%Title.text = NltTexts.bbcode(title)
	%Title.visible = not title.is_empty()
	for child in %Entries.get_children():
		%Entries.remove_child(child)
		child.queue_free()
	if not header.is_empty():
		var head: PopupOption = OPTION.instantiate()
		head.own_text = header[0]
		head.columns = header.slice(1)
		head.disabled = true
		head.icon = null
		head.focus_mode = Control.FOCUS_NONE
		%Entries.add_child(head)
	for i in entries.size():
		var option: PopupOption = OPTION.instantiate()
		option.own_text = entries[i].text
		option.columns = PackedStringArray(entries[i].get("columns", []))
		option.disabled = entries[i].get("disabled", false)
		option.tooltip_text = entries[i].get("tooltip", "")
		option.pressed.connect(chosen.emit.bind(i))
		%Entries.add_child(option)
	_fit()
	show()
	waiting = true
	var index: int = await chosen
	waiting = false
	hide()
	# Klick (Geräusch 0x49) bei jeder Wahl in einer Auswahlliste, auch beim Abbrechen;
	# bloße Meldungen ohne Einträge klicken nicht
	if not entries.is_empty():
		Audio.play_fx(Fx.CLICK)
	return index


## Der angezeigte Titel bzw. Hinweis ohne Farbmarken (Prüfläufe)
func title_text() -> String:
	return (%Title as RichTextLabel).get_parsed_text()


## Spaltenbreiten angleichen, Größe nach dem Inhalt setzen, im Bildschirm halten
func _fit() -> void:
	var options := %Entries.get_children()
	var widths := PackedFloat32Array()
	var content := 0.0
	if not options.is_empty():
		var sample: PopupOption = options[0]
		var font := sample.get_theme_font("font")
		var font_size := sample.get_theme_font_size("font_size")
		for option: PopupOption in options:
			var cells := option.all_columns()
			for i in cells.size():
				var w := font.get_string_size(cells[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				if i >= widths.size():
					widths.append(w)
				else:
					widths[i] = maxf(widths[i], w)
		var columns_width := 0.0
		for w in widths:
			columns_width += w + PopupOption.COLUMN_GAP
		for option: PopupOption in options:
			option.column_widths = widths
			content = maxf(content, option.get_combined_minimum_size().x + columns_width + PopupOption.COLUMN_GAP)
	# Titel direkt über die Schrift messen: Während der Berechnung ist das Fenster unsichtbar, und
	# unsichtbare Container ordnen ihre Kinder nicht an
	var title: RichTextLabel = %Title
	var title_font := title.get_theme_font("font")
	var title_size := title.get_theme_font_size("font_size")
	var title_width := 0.0
	if title.visible:
		title_width = title_font.get_multiline_string_size(title.get_parsed_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var width := clampf(maxf(content + SCROLLBAR, title_width) + FRAME.x, min_width, max_width)
	# Einträge brechen nicht um: Ist einer breiter als `max_width`, wird das Fenster breiter (bis zum Bildschirmrand),
	# sonst ragt die Liste samt Titel über den Rahmen hinaus (lange Antworten in der Taverne)
	width = minf(maxf(width, content + SCROLLBAR + FRAME.x), get_viewport_rect().size.x)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = width - FRAME.x
	var height: float = FRAME.y + %Entries.get_combined_minimum_size().y
	if title.visible:
		height += title_font.get_multiline_string_size(title.get_parsed_text(), HORIZONTAL_ALIGNMENT_LEFT, width - FRAME.x,
				title_size).y + title.get_parent().get_theme_constant("separation")
	size = Vector2(width, minf(height, max_height))
	var screen := get_viewport_rect().size
	if centered:
		position = (screen - size) / 2
	position = position.clamp(Vector2.ZERO, (screen - size).max(Vector2.ZERO)).round()


func _ready() -> void:
	ModalShield.guard(self)


func _input(event: InputEvent) -> void:
	if not visible or InputManager.under_menu(self):
		return
	var right_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_RIGHT
	var left_click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT
	if right_click or event.is_action_pressed(&"ui_cancel") \
			or (left_click and %Entries.get_child_count() == 0
				and Time.get_ticks_msec() - _click_closed_ms >= CLICK_GRACE_MS):
		get_viewport().set_input_as_handled()
		if left_click:
			_click_closed_ms = Time.get_ticks_msec()
		chosen.emit(-1)
