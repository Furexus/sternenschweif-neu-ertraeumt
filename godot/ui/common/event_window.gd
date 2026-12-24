class_name EventWindow
extends NinePatchRect
## Ereignisfenster (G6.2, Regeln wie im Original in `docs/formate/EREIGNISFENSTER.md`): Titel, Text, Bild
## und Antworten in einem Fenster des Originals (POPUP.NVF). Das Bild steht oben links (gerahmt), der
## Text fließt die ersten ⌈h / 8⌉ + 1 Zeilen rechts daran vorbei und läuft darunter über die volle
## Breite; „oben rechts“ spiegelt das, „oben mittig“ setzt das Bild über den Text. Das Fenster ist
## 224 Pixel breit und wird bei mehr als 21 Zeilen in Schritten von 64 Pixeln breiter. Passt es dann
## nicht in den Bildschirm, scrollt der Text (neben bzw. unter dem Bild, das stehen bleibt).
##
## `show_event()` liefert den Index der gewählten Antwort, ohne Antworten −1 nach einem Klick; mit
## `input_length` > 0 eine Texteingabe (String, null = abgebrochen).

signal _done(result: Variant)
## Der Text scrollt (zu lang für den Bildschirm); dann schließt das Fenster nicht von selbst
var _scrolling := false

## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var OPTION: PackedScene:
	get:
		return load("res://ui/common/PopupOption.tscn")
## Breiten des Originals: 5, 7, 9 Einheiten zu 32 Pixeln + 64
const WIDTHS: Array[int] = [224, 288, 352]
## Innenrand (Text ab x + 16, y + 16 wie im Original x + 15 mit 1 Pixel Rahmen) und Rand unten
const INSET := 16
const BOTTOM := 14
## Zeilenhöhe der Schrift des Originals
const LINE := 8
## Mehr Zeilen machen das Fenster breiter
const MAX_LINES := 21
## Abstand zwischen Bild und Text: Bildbreite + 6 ab Textbeginn, also 5 hinter dem Rahmen
const IMAGE_GAP := 6
## Antworten beginnen 12 Pixel weiter rechts als der Text (Original x + 0x1C)
const OPTION_INDENT := 12
## Mitte der 3D-Ansicht (`docs/formate/3D_UI.md`: 460 × 258 ab 0,0)
const VIEW_CENTER := Vector2(230, 129)
const TITLE_COLOR := Color(1, 0.8, 0.45)

var _flow := FlowText.new()
var _scroll := ScrollContainer.new()
var _picture := TextureRect.new()
var _picture_frame := ColorRect.new()
## Laufende Animation statt des Standbilds (ACE oder BOB, `EventImage.animation`)
var _animation: Control = null
var _options := VBoxContainer.new()
var _entry := LineEdit.new()
var _cancelable := false
var _waiting := false


func _ready() -> void:
	ModalShield.guard(self)
	_picture_frame.color = Color.BLACK
	_picture_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_flow)
	_options.add_theme_constant_override(&"separation", 0)
	_entry.text_submitted.connect(func(text: String) -> void: _done.emit(text))
	for child: Control in [_picture_frame, _picture, _scroll, _options, _entry]:
		add_child(child)


## `image`: Textknoten mit `image`/`image_position` (`EventImage`) oder leer; `options`:
## [{"text", "disabled", "tooltip"}]
func show_event(title: String, text: String, image: Dictionary, options: Array, cancelable := false,
		input_length := 0) -> Variant:
	hide()
	_cancelable = cancelable or input_length > 0
	var image_texture := EventImage.texture(image)
	if _animation != null:
		_animation.queue_free()
	_animation = EventImage.animation(image)
	var image_size := Vector2i(image_texture.get_size()) if image_texture != null else Vector2i.ZERO
	if _animation != null:
		image_size = Vector2i(_animation.size)
		add_child(_animation)
	var position_kind := EventImage.position(image)
	var font := get_theme_font(&"font", &"Label")
	var font_size := get_theme_font_size(&"font_size", &"Label")
	_flow.font = font
	_flow.font_size = font_size
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	for i in options.size():
		var option: PopupOption = OPTION.instantiate()
		option.own_text = options[i].text
		option.disabled = options[i].get("disabled", false)
		option.tooltip_text = options[i].get("tooltip", "")
		option.pressed.connect(func() -> void: _done.emit(i))
		_options.add_child(option)
	_entry.visible = input_length > 0
	_entry.max_length = input_length
	_entry.text = ""
	_layout(title, text, image_texture, image_size, position_kind, PackedStringArray(options.map(func(option: Dictionary) -> String:
		return option.text)), input_length > 0)
	show()
	if input_length > 0:
		_entry.grab_focus()
	_waiting = true
	# Ohne Antworten schließt das Fenster nach der Textdarstellung, außer es scrollt (langer Text)
	var seconds := Settings.text_duration(_flow.lines.size()) if options.is_empty() and input_length == 0 \
		and not _scrolling else 0.0
	if seconds > 0.0:
		var shown_text := text
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if is_instance_valid(self) and _waiting and visible and shown_text == text:
				_done.emit(-1))
	var result: Variant = await _done
	_waiting = false
	hide()
	if _animation != null:
		_animation.queue_free()
		_animation = null
	return result


## Breite wie im Original: die schmalste, bei der höchstens 21 Zeilen herauskommen und jede Antwort in
## eine Zeile passt; passt eine Antwort auch in der breitesten Form nicht, bricht sie um
func _layout(title: String, text: String, image_texture: Texture2D, image_size: Vector2i, kind: EventImage.Position,
		option_texts: PackedStringArray, input: bool) -> void:
	var has_image := image_size != Vector2i.ZERO
	var indent := image_size.x + IMAGE_GAP if has_image and kind != EventImage.Position.TOP_CENTER else 0
	var image_lines := 0
	if has_image:
		@warning_ignore("integer_division")
		image_lines = image_size.y / LINE + (1 if image_size.y % LINE == 0 else 2)
	var screen := get_viewport_rect().size
	var width := WIDTHS[0]
	var lines: Array = []
	var text_lines := 0
	var option_rows: Array[int] = []
	var option_lines := 0
	var option_room := 0
	for candidate in WIDTHS:
		width = candidate
		lines = _flow.wrap(title, text, width - 2 * INSET, indent, image_lines, kind)
		text_lines = _text_lines(lines, image_lines, kind)
		option_room = width - 2 * INSET - OPTION_INDENT - _option_icon_space()
		option_rows.assign(Array(option_texts).map(func(option: String) -> int:
			return maxi(_flow.wrap("", option, option_room, 0, 0, EventImage.Position.TOP_LEFT).size(), 1)))
		option_lines = option_rows.reduce(func(sum: int, rows: int) -> int: return sum + rows, 0) + (1 if input else 0)
		if text_lines + option_lines <= MAX_LINES and option_rows.all(func(rows: int) -> bool: return rows == 1):
			break
	for i in option_rows.size():
		var option: PopupOption = _options.get_child(i)
		option.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if option_rows[i] > 1 else TextServer.AUTOWRAP_OFF
		option.custom_minimum_size = Vector2(option_room + _option_icon_space(), option_rows[i] * LINE)
	var inner := width - 2 * INSET
	var max_text_height := int(screen.y) - INSET - BOTTOM - option_lines * LINE - 4
	var scrolling := text_lines * LINE > max_text_height
	_scrolling = scrolling
	if scrolling:
		# Text neben (bzw. unter) dem stehenden Bild, das ganze Fenster so hoch wie der Bildschirm
		lines = _flow.wrap(title, text, inner - (indent if kind != EventImage.Position.TOP_CENTER else 0),
			0, 0, EventImage.Position.TOP_LEFT)
	_flow.lines = lines
	_flow.custom_minimum_size = Vector2(inner - (indent if scrolling else 0), lines.size() * LINE)
	var text_top := INSET + (image_lines * LINE if scrolling and kind == EventImage.Position.TOP_CENTER else 0)
	var text_height := mini(text_lines * LINE, max_text_height) if not scrolling \
		else max_text_height - (image_lines * LINE if kind == EventImage.Position.TOP_CENTER else 0)
	var text_left := INSET + (indent if scrolling and kind == EventImage.Position.TOP_LEFT else 0)
	_scroll.position = Vector2(text_left, text_top)
	_scroll.size = Vector2(inner - (indent if scrolling and kind != EventImage.Position.TOP_CENTER else 0),
		maxi(text_height, LINE))
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if scrolling else ScrollContainer.SCROLL_MODE_DISABLED
	var height := INSET + (max_text_height if scrolling else text_lines * LINE) + option_lines * LINE + BOTTOM
	if scrolling and kind == EventImage.Position.TOP_CENTER:
		height = int(screen.y)
	_picture.visible = image_texture != null
	_picture_frame.visible = has_image
	if has_image:
		_picture.texture = image_texture
		_picture.size = Vector2(image_size)
		var x := INSET
		match kind:
			EventImage.Position.TOP_RIGHT:
				x = width - INSET - image_size.x
			EventImage.Position.TOP_CENTER:
				@warning_ignore("integer_division")
				x = (width - image_size.x) / 2
		_picture.position = Vector2(x, INSET)
		if _animation != null:
			_animation.position = _picture.position
		_picture_frame.position = _picture.position - Vector2.ONE
		_picture_frame.size = _picture.size + Vector2(2, 2)
		if kind == EventImage.Position.TOP_RIGHT and scrolling:
			_scroll.position.x = INSET
	var options_top: float = text_top + (_scroll.size.y if scrolling else float(text_lines * LINE))
	_options.position = Vector2(INSET + OPTION_INDENT, options_top)
	_options.size = Vector2(inner - OPTION_INDENT, option_lines * LINE)
	_entry.position = Vector2(INSET + OPTION_INDENT, options_top + (option_lines - 1) * LINE)
	_entry.size = Vector2(inner - OPTION_INDENT, LINE + 2)
	size = Vector2(width, mini(height, int(screen.y)))
	position = (VIEW_CENTER - size / 2).clamp(Vector2.ZERO, (screen - size).max(Vector2.ZERO)).round()


## Platz für das Symbol vor einer Antwort (Bild und Abstand)
func _option_icon_space() -> int:
	if _options.get_child_count() == 0:
		return 0
	var option: PopupOption = _options.get_child(0)
	return (option.icon.get_width() if option.icon != null else 0) + option.get_theme_constant(&"h_separation")


## Zeilen bis unter Text und Bild (das Bild belegt seine Einzugszeilen auch bei kurzem Text)
static func _text_lines(lines: Array, image_lines: int, kind: EventImage.Position) -> int:
	if kind == EventImage.Position.TOP_CENTER:
		return lines.size()
	return maxi(lines.size(), image_lines)


func _input(event: InputEvent) -> void:
	if not visible or not _waiting or InputManager.under_menu(self):
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var right := mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT
	var left := mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	var cancel := right or event.is_action_pressed(&"ui_cancel")
	if _options.get_child_count() == 0 and not _entry.visible:
		if cancel or event.is_action_pressed(&"ui_accept") or (left and not _over_scrollbar(mouse)):
			get_viewport().set_input_as_handled()
			_done.emit(-1)
	elif cancel and _cancelable:
		get_viewport().set_input_as_handled()
		if _entry.visible:
			_done.emit(null)
		else:
			_done.emit(-1)


func _over_scrollbar(mouse: InputEventMouseButton) -> bool:
	var bar := _scroll.get_v_scroll_bar()
	return bar.visible and bar.get_global_rect().has_point(mouse.global_position)


## Text mit Fluss um das Bild: Zeilen aus Wörtern mit Lage und Farbe, gezeichnet in der Schrift des
## Originals; `{rot}…{/rot}` färbt rot, „\n“ bricht um
class FlowText extends Control:
	var font: Font
	var font_size := 8
	## [[{"text", "x", "color"}, …], …] je Zeile
	var lines: Array = []:
		set(value):
			lines = value
			queue_redraw()

	func _draw() -> void:
		var ascent := font.get_ascent(font_size)
		for row in lines.size():
			for word: Dictionary in lines[row]:
				draw_string(font, Vector2(word.x, row * LINE + ascent), word.text, HORIZONTAL_ALIGNMENT_LEFT,
					-1, font_size, word.color)

	## Zeilen für die Innenbreite `inner`; die ersten `indent_lines` Zeilen sind um `indent` schmaler
	## (links bzw. bei TOP_RIGHT rechts), bei TOP_CENTER beginnen sie erst darunter
	func wrap(title: String, text: String, inner: int, indent: int, indent_lines: int,
			kind: EventImage.Position) -> Array:
		var rows: Array = []
		if kind == EventImage.Position.TOP_CENTER:
			for i in indent_lines:
				rows.append([])
			indent = 0
		var paragraphs: Array = []
		if not title.is_empty():
			paragraphs.append([title, TITLE_COLOR])
			paragraphs.append(["", Color.WHITE])
		for paragraph in text.split("\n"):
			paragraphs.append([paragraph, Color.WHITE])
		var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		for paragraph: Array in paragraphs:
			var row: Array = []
			var x := 0.0
			for token: Array in _tokens(paragraph[0], paragraph[1]):
				var word: String = token[0]
				var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				var glued: bool = token[2]
				var narrow := rows.size() < indent_lines and indent > 0
				var room := inner - (indent if narrow else 0)
				if not row.is_empty() and not glued and x + space + width > room:
					rows.append(_place(row, narrow, indent, kind))
					row = []
					x = 0.0
				if not row.is_empty() and not glued:
					x += space
				row.append({"text": word, "x": x, "color": token[1]})
				x += width
			rows.append(_place(row, rows.size() < indent_lines and indent > 0, indent, kind))
		return rows

	static func _place(row: Array, narrow: bool, indent: int, kind: EventImage.Position) -> Array:
		if narrow and kind == EventImage.Position.TOP_LEFT:
			for word: Dictionary in row:
				word.x += indent
		return row

	## Wörter als [Text, Farbe, ohne Leerzeichen davor]; Farbmarken des Originals (`{rot}`, `{gelb}` …,
	## `NltTexts.COLORS`) schalten um, auch mitten im Wort, `{/rot}` zurück; `{{` ist eine Klammer
	static func _tokens(text: String, color: Color) -> Array:
		var tokens: Array = []
		var current := color
		for part in text.replace("{{", "\u0001").split(" ", false):
			var word := part
			var first := tokens.size()
			while true:
				var cut := -1
				var mark := ""
				for candidate: String in NltTexts.COLORS.keys().map(func(color_name: String) -> String: return "{%s}" % color_name) \
						+ [NltTexts.COLOR_END]:
					var at := word.find(candidate)
					if at >= 0 and (cut < 0 or at < cut):
						cut = at
						mark = candidate
				if cut < 0:
					break
				if cut > 0:
					tokens.append([word.left(cut).replace("\u0001", "{"), current, tokens.size() > first])
				current = color if mark == NltTexts.COLOR_END else NltTexts.COLORS[mark.substr(1, mark.length() - 2)]
				word = word.substr(cut + mark.length())
			if not word.is_empty():
				tokens.append([word.replace("\u0001", "{"), current, tokens.size() > first])
		return tokens
