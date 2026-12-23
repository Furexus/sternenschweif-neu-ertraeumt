extends Node
## Sucht im laufenden Spiel nach deutschen Anzeigetexten (G17, Abnahme Englisch): mit `-- --find-german` hängt
## `Settings` diesen Knoten an und er durchsucht alle 10 Frames den ganzen Szenenbaum – Texte von Label, Button,
## RichTextLabel, LineEdit/TextEdit (Platzhalter), OptionButton/PopupMenu/ItemList-Einträge, Fenstertitel,
## `tooltip_text` und die selbst gezeichneten Tooltips der Bildschirme (`_tooltip_for`/`tooltip_for` für jedes
## Bedienfeld in `_targets` bzw. `targets()`). Jeder Fund (Text, Knotenpfad, Szene) landet einmal in
## user://test_logs/german_finder.txt (angehängt; mehrere Prüfläufe nacheinander).

const LOG := "user://test_logs/german_finder.txt"
## Deutsch sieht ein Text aus, wenn er Umlaute/ß enthält oder eines dieser Wörter („ nicht: die englischen
## Originaltexte benutzen dasselbe Zeichen der Pixelschrift)
const WORDS := ["der", "die", "das", "und", "oder", "nicht", "kein", "keine", "ein", "eine", "einen", "mit", "für",
	"ist", "sind", "wird", "werden", "auf", "aus", "bei", "nach", "zum", "zur", "vom", "beim", "im", "wenn", "noch",
	"alle", "Held", "Helden", "Gruppe", "Probe", "Kampf", "Waffe", "Zauber", "Talent", "Spiel", "Zurück", "Abbrechen",
	"Speichern", "Laden", "Beenden", "Weiter", "Seite", "Stufe", "Wert", "Gewicht", "Größe", "Ja", "Nein", "Schließen"]

var _seen := {}
var _regex := RegEx.new()
var _frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_regex.compile("[äöüÄÖÜß]|\\b(" + "|".join(WORDS) + ")\\b")
	DirAccess.make_dir_recursive_absolute("user://test_logs")
	_write("== %s (%s)" % [ProjectSettings.get_setting("application/run/main_scene"), Time.get_datetime_string_from_system()])


func _process(_delta: float) -> void:
	_frame += 1
	if _frame % 10 == 0:
		_scan(get_tree().root)


func _exit_tree() -> void:
	_scan(get_tree().root)


func _scan(node: Node) -> void:
	if node == self or node.name == &"DebugConsole":
		return
	if node is Control or node is Window:
		for text in _texts(node):
			_check(text, node)
	for child in node.get_children():
		_scan(child)


func _texts(node: Node) -> Array[String]:
	var out: Array[String] = []
	# angezeigt wird, was Godot daraus übersetzt (atr beachtet auto_translate_mode)
	for property in ["text", "tooltip_text", "placeholder_text", "title"]:
		if property in node and node.get(property) is String:
			out.append(node.atr(node.get(property)))
	if node is OptionButton or node is PopupMenu or node is ItemList:
		for i in node.item_count:
			out.append(node.atr(node.get_item_text(i)))
			if node is PopupMenu or node is ItemList:
				out.append(node.atr(node.get_item_tooltip(i)))
	# selbst gezeichnete Tooltips der Bildschirme (Charakterbildschirm, Erschaffung)
	var tip_method := "_tooltip_for" if node.has_method("_tooltip_for") else ("tooltip_for" if node.has_method("tooltip_for") else "")
	if not tip_method.is_empty() and node.is_visible_in_tree():
		var keys: Array = []
		if "_targets" in node:
			for target: Dictionary in node.get("_targets"):
				keys.append(target.get("key", ""))
		for page in node.find_children("*", "", true, false):
			if page.has_method("targets") and page is CanvasItem and page.is_visible_in_tree():
				for target: Dictionary in page.call("targets"):
					keys.append(target.get("key", ""))
		for key: String in keys:
			if not key.is_empty():
				out.append(str(node.call(tip_method, key)))
	return out


func _check(text: String, node: Node) -> void:
	if text.strip_edges().is_empty() or _seen.has(text) or _regex.search(text) == null:
		return
	_seen[text] = true
	_write("%s\t%s" % [text.replace("\n", " / ").left(200), str(node.get_path()).left(160)])


func _write(line: String) -> void:
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE if FileAccess.file_exists(LOG) else FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
