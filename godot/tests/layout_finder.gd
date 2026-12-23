extends Node
## Sucht im laufenden Spiel nach Texten, die nicht in ihr Fenster passen (G17.7, Layout für längere Übersetzungen): mit
## `-- --find-overflow` hängt `Settings` diesen Knoten an; er prüft alle 10 Frames jedes sichtbare Label, jeden Button,
## jedes RichTextLabel und jede OptionButton. Am besten zusammen mit `--lang=en --pseudo` (englische Originaltexte und
## eigene Texte um 40 % verlängert). Gemeldet wird einmal je Knoten und Befund nach
## user://test_logs/layout_finder.txt (angehängt; mehrere Prüfläufe nacheinander):
## - **abgeschnitten:** Label/Button mit `clip_text` oder Kürzung, deren Text breiter ist als sie selbst; umbrochene
##   Labels mit mehr Zeilen als sichtbar; RichTextLabel ohne Scrollen, deren Inhalt höher ist
## - **übersteht:** das Steuerelement ragt über das umgebende Fenster (nächster Vorfahr, der Panel, Container oder ein
##   Steuerelement mit `clip_contents` ist) bzw. über den Bildschirm hinaus
## Selbst gezeichnete Texte (`draw_string`) sieht der Sucher nicht; dafür gibt es die Bilder der Prüfszenen.

const LOG := "user://test_logs/layout_finder.txt"
## Spielraum in Pixeln (Rundung, Schatten der Zierschrift)
const SLACK := 1.0

var _seen := {}
var _frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute("user://test_logs")
	var scene := ""
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://"):
			scene = arg
	_write("== %s (%s, %s)" % [scene if not scene.is_empty() else ProjectSettings.get_setting("application/run/main_scene"),
		TranslationServer.get_locale(), Time.get_datetime_string_from_system()])


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % 10 == 0:
		_scan(get_tree().root)


func _scan(node: Node) -> void:
	if node == self or node.name == &"DebugConsole":
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Control and (node as Control).is_visible_in_tree():
		_check(node as Control)
	for child in node.get_children():
		_scan(child)


func _check(control: Control) -> void:
	var text := _text(control)
	if text.strip_edges().is_empty():
		return
	if control.size.x <= 0.0 or _hidden(control) or _in_marquee(control):
		return
	var problem := ""
	if control is Label:
		problem = _label_problem(control as Label, text)
	elif control is Button:
		var button := control as Button
		if button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			var width := _text_width(control, text) + _button_extra(button)
			if width > control.size.x + SLACK:
				problem = "abgeschnitten (Text %d px, Knopf %d px)" % [width, control.size.x]
	elif control is RichTextLabel:
		var rich := control as RichTextLabel
		if not rich.fit_content and not rich.scroll_active and rich.get_content_height() > rich.size.y + SLACK:
			problem = "abgeschnitten (Inhalt %d px hoch, Feld %d px)" % [rich.get_content_height(), rich.size.y]
	if problem.is_empty():
		problem = _outside(control)
	if problem.is_empty():
		return
	var key := "%s|%s" % [control.get_path(), problem.get_slice(" ", 0)]
	if _seen.has(key):
		return
	_seen[key] = true
	_write("%s\t%s\t%s" % [problem, text.replace("\n", " / ").left(120), str(control.get_path()).left(180)])


func _text(control: Control) -> String:
	if control is Label or control is Button or control is RichTextLabel:
		var raw: String = control.get("text")
		if control is RichTextLabel:
			return (control as RichTextLabel).get_parsed_text()
		return control.atr(raw)
	return ""


func _label_problem(label: Label, text: String) -> String:
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var visible_lines := label.get_visible_line_count()
		if visible_lines < label.get_line_count():
			return "abgeschnitten (%d von %d Zeilen sichtbar)" % [visible_lines, label.get_line_count()]
		return ""
	if label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		var width := 0.0
		for line in text.split("\n"):
			width = maxf(width, _text_width(label, line))
		if width > label.size.x + SLACK:
			return "abgeschnitten (Text %d px, Feld %d px)" % [width, label.size.x]
	return ""


func _text_width(control: Control, text: String) -> float:
	var font := control.get_theme_font(&"font")
	var size := control.get_theme_font_size(&"font_size")
	if font == null:
		return 0.0
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _button_extra(button: Button) -> float:
	var style := button.get_theme_stylebox(&"normal")
	var extra := style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT) if style != null else 0.0
	if button.icon != null:
		extra += button.icon.get_width() + button.get_theme_constant(&"h_separation")
	return extra


## Ragt das Steuerelement über sein Fenster bzw. den Bildschirm hinaus? In einer Scrollliste zählt nur die Breite und
## nur, was gerade zu sehen ist
func _outside(control: Control) -> String:
	var rect := _content_rect(control)
	var screen := control.get_viewport_rect()
	var scroll := _scroll_of(control)
	if scroll != null:
		var view := scroll.get_global_rect()
		if rect.end.y <= view.position.y or rect.position.y >= view.end.y:
			return ""
		if rect.position.x < view.position.x - SLACK or rect.end.x > view.end.x + SLACK:
			return "übersteht %s (%s in %s)" % [scroll.name, _rect_text(rect), _rect_text(view)]
		return ""
	if rect.position.x < screen.position.x - SLACK or rect.end.x > screen.end.x + SLACK \
			or rect.end.y > screen.end.y + SLACK:
		return "übersteht den Bildschirm (%s)" % _rect_text(rect)
	var frame := _frame_of(control)
	if frame == null:
		return ""
	var outer := frame.get_global_rect()
	if rect.position.x < outer.position.x - SLACK or rect.end.x > outer.end.x + SLACK \
			or rect.position.y < outer.position.y - SLACK or rect.end.y > outer.end.y + SLACK:
		return "übersteht %s (%s in %s)" % [frame.name, _rect_text(rect), _rect_text(outer)]
	return ""


## Nächster Vorfahr, der als Fenster gilt: Panel, PanelContainer, Container mit fester Größe, ScrollContainer (dort zählt
## nur die Breite nicht) oder ein Steuerelement mit `clip_contents`
func _frame_of(control: Control) -> Control:
	var parent := control.get_parent()
	while parent != null and parent is Control:
		var frame := parent as Control
		if frame is ScrollContainer:
			return null
		if frame.clip_contents or frame is Panel or frame is PanelContainer or frame is NinePatchRect:
			return frame
		parent = parent.get_parent()
	return null


## Unsichtbar über `modulate` (z. B. ein Fenster, das erst nach dem Ausmessen erscheint)
func _hidden(control: Control) -> bool:
	var node: Node = control
	while node is CanvasItem:
		if (node as CanvasItem).modulate.a <= 0.01 or (node as CanvasItem).self_modulate.a <= 0.01 and node == control:
			return true
		node = node.get_parent()
	return false


## Laufschrift (`MarqueeLabel`): langer Text läuft absichtlich durch
func _in_marquee(control: Control) -> bool:
	var node: Node = control
	while node != null:
		if node is MarqueeLabel:
			return true
		node = node.get_parent()
	return false


## Fläche, die der Text eines Labels ohne Umbruch wirklich einnimmt (große, mittig ausgerichtete Labels wie die
## Ergebnisanzeige des Würfelfensters dürfen über den Rand reichen); sonst das ganze Steuerelement
func _content_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	if not control is Label:
		return rect
	var label := control as Label
	var text := _text(label)
	var width := 0.0
	var lines := text.split("\n")
	for line in lines:
		width = minf(maxf(width, _text_width(label, line)), rect.size.x)
	var line_count := label.get_line_count() if label.autowrap_mode != TextServer.AUTOWRAP_OFF else lines.size()
	var height := minf(label.get_line_height() * line_count, rect.size.y)
	var x := rect.position.x
	match label.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (rect.size.x - width) / 2
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += rect.size.x - width
	var y := rect.position.y
	match label.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y += (rect.size.y - height) / 2
		VERTICAL_ALIGNMENT_BOTTOM:
			y += rect.size.y - height
	return Rect2(x, y, width, height)


func _scroll_of(control: Control) -> ScrollContainer:
	var parent := control.get_parent()
	while parent != null and parent is Control:
		if parent is ScrollContainer:
			return parent
		parent = parent.get_parent()
	return null


func _rect_text(rect: Rect2) -> String:
	return "%d,%d %dx%d" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func _write(line: String) -> void:
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE if FileAccess.file_exists(LOG) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
