extends Node
## Prüfung der Spieltexte (G1.6): Jeder Textverweis der DSA-Ereignisse und -Gespräche
## (`text_ref`, `name_ref`, `title_ref`, `ui_text_refs` in `data/dsa/events/*.devt` und
## `data/dsa/dialogs/*.dtlk`) löst sich über `NltTexts` zu einem Text auf, die `%`-Formate passen zu
## `text_args`, jedes Gesprächsthema hat einen Namen und jede allgemeine Antwortliste Texte. Dazu
## C-Formate und Platzhalter. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckTexts.tscn

const DIRS := ["res://data/dsa/events/", "res://data/dsa/dialogs/"]
const REF_KEYS := ["text_ref", "name_ref", "title_ref"]

var _errors := 0
var _refs := 0
var _missing: Array[String] = []
var _arg_mismatch: Array[String] = []
var _topics := {}
var _answer_lists := {}


func _ready() -> void:
	if NltTexts.texts_of("FIGHT").is_empty():
		print("Keine Texte exportiert (tools/texte_godot.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	_check_format()
	_check_files()
	_check_references()
	_check_topics()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_format() -> void:
	print("Formate und Platzhalter")
	_expect(NltTexts.format("%s hat %d LE", ["Alrik", 12]) == "Alrik hat 12 LE", "%s und %d")
	_expect(NltTexts.format("%ld Heller, %03d, %X, %-4s|, 100%%", [70000, 7, 255, "ab"])
			== "70000 Heller, 007, FF, ab  |, 100%", "%ld, %03d, %X, %-4s, %%")
	_expect(NltTexts.format("%s und %s", ["A"]) == "A und ", "fehlender Wert bleibt leer")
	var resolver := func(tag: String, argument: String) -> String: return "<%s:%s>" % [tag, argument]
	_expect(NltTexts.expand("{hero:check_1:er} {rot}x{/rot}", resolver) == "<hero:check_1:er> {rot}x{/rot}",
			"Platzhalter über den Resolver, Farbmarken bleiben")
	_expect(NltTexts.expand("{text:FIGHT.LTX#3}") == NltTexts.text("FIGHT", 3) and not NltTexts.text("FIGHT", 3).is_empty(),
			"{text:DATEI.LTX#n}")
	_expect(NltTexts.plain("{rot}A{/rot} {{b}") == "A {b}", "plain: ohne Farbmarken, {{ → {")
	_expect(NltTexts.plain("{gelb}A{/rot}{gruen}B{/rot}{braun}C{/rot}") == "ABC", "plain: alle vier Farben")
	_expect(NltTexts.bbcode("x {gelb}1{/rot} [y]") == "x [color=#ffff00]1[/color] [lb]y]",
		"bbcode: gelb → [color], eckige Klammer bleibt Text")
	var lost := NltTexts.text("GLOBLTXT", 388)
	_expect("{gelb}" in lost and not "\u2265" in lost, "GLOBLTXT 388 mit {gelb} statt „≥“ (Export neu)")
	_expect(NltTexts.text("FIGHT.LTX", 3) == NltTexts.text("fight", 3), "Dateiname mit und ohne .LTX, Groß/klein egal")


func _check_files() -> void:
	print("Dateien")
	for file in ["HEALER", "SMITH", "SHOP", "INN", "TAVERN", "TEMPLE", "MIRACLE", "BROTHEL", "MARKET", "DEPOT",
			"CAMP", "CHEST", "DIARY", "DISKMENU", "GENTEXT", "MONNAMES", "STDTALKS", "TALKS_00", "XDIALOG"]:
		if NltTexts.texts_of(file).is_empty():
			_expect(false, "%s.LTX exportiert" % file)
	_expect(not NltTexts.text("LOW02.TLK", 0).is_empty(), "Gesprächstext LOW02.TLK #0")


func _check_references() -> void:
	print("Verweise der Editor-Dateien")
	for dir in DIRS:
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() in ["devt", "dtlk"]:
				var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + file))
				_walk(data, file)
	_expect(_refs > 5000, "%d Verweise gelesen" % _refs)
	_expect(_missing.is_empty(), "jeder Verweis hat einen Text (%d fehlen%s)"
			% [_missing.size(), "" if _missing.is_empty() else ": " + ", ".join(_missing.slice(0, 8))])
	_expect(_arg_mismatch.is_empty(), "Formate passen zu text_args (%d nicht%s)"
			% [_arg_mismatch.size(), "" if _arg_mismatch.is_empty() else ": " + ", ".join(_arg_mismatch.slice(0, 8))])


func _walk(value: Variant, file: String) -> void:
	if value is Array:
		for entry: Variant in value:
			_walk(entry, file)
		return
	if not value is Dictionary:
		return
	var node: Dictionary = value
	for key: String in REF_KEYS:
		if node.has(key):
			_check_ref(node[key], node.get("text_args", []), file, key == "text_ref")
	# Auswahlfragen der Knoten (`item_handover`, `loot`): ihre Formate füllt der Knoten selbst
	if node.has("ui_text_refs"):
		for refs: Variant in node.ui_text_refs.values():
			_check_ref(refs, [], file, false)
	match node.get("type", ""):
		"topics":
			for entry: Dictionary in node.entries:
				_topics[StringName(entry.topic)] = file
		"learn_topic":
			_topics[StringName(node.topic)] = file
		"common_answer":
			# zutreffend/falsch ohne Thema: das gerade gefragte Thema, erst im Spiel bekannt
			if node.topic == "" and node.list in ["true", "false"]:
				return
			_answer_lists["%s/%s" % [node.list, node.topic]] = [StringName(node.list), StringName(node.topic)]
	for key: Variant in node:
		if node[key] is Array or node[key] is Dictionary:
			_walk(node[key], file)


func _check_ref(refs: Variant, args: Array, file: String, check_args: bool) -> void:
	if not refs is Array:
		return
	_refs += 1
	var joined := ""
	for ref: Dictionary in refs:
		var text := NltTexts.text(ref.file, int(ref.index))
		if text.is_empty() and NltTexts.texts_of(ref.file).size() <= int(ref.index):
			_missing.append("%s: %s #%d" % [file, ref.file, ref.index])
		joined += text
	if not check_args:
		return
	var formats := RegEx.create_from_string("%-?0?\\d*l?[sdiuxXc]").search_all(joined.replace("%%", "")).size()
	if formats != args.size():
		_arg_mismatch.append("%s: %s (%d Formate, %d Argumente)" % [file, NltTexts.resolve(refs).left(30), formats, args.size()])


func _check_topics() -> void:
	print("Gesprächsthemen und allgemeine Antworten")
	_expect(NltTexts.topic_name(&"elves") == "Elfen" and NltTexts.topic_number(&"mill") == 57, "Thema elves, mill = 57")
	var unknown := _topics.keys().filter(func(topic: StringName) -> bool: return NltTexts.topic_number(topic) < 0)
	_expect(unknown.is_empty(), "%d Themen der Gespräche haben einen Namen%s"
			% [_topics.size(), "" if unknown.is_empty() else " (unbekannt: %s)" % ", ".join(unknown)])
	var empty := _answer_lists.keys().filter(func(key: String) -> bool:
		return NltTexts.common_answers(_answer_lists[key][0], _answer_lists[key][1]).is_empty())
	_expect(empty.is_empty(), "%d allgemeine Antwortlisten haben Texte%s"
			% [_answer_lists.size(), "" if empty.is_empty() else " (leer: %s)" % ", ".join(empty)])
	_expect(NltTexts.common_answers(&"question", &"kvirasim").size() == 1
			and NltTexts.common_answers(&"true", &"kvirasim").size() == 4, "Kvirasim: 1 Frage, 4 Antworten (TALKS_00)")
	_expect(NltTexts.common_answers(&"refuse").size() == 8 and not NltTexts.common_answer(&"not_more").is_empty(),
			"Sonderlisten: Abweisung (8), mehr weiß ich nicht")


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
