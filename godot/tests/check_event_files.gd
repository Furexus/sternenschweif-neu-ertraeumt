extends Node
## Prüfung der Editor-Dateien (G6.1): Jede Ereignis- und Gesprächsdatei (`data/dsa/events/*.devt`,
## `data/dsa/dialogs/*.dtlk`, dazu eigene unter `data/events/` und `data/dialogs/`, falls vorhanden) lädt über
## `EditorFileLoader` als `EditorFile`, jeder Eintrag hat einen Einstieg und keine Ausgänge ins Leere, und
## jedes Bild eines Textknotens (`EventImage`) ist exportiert. Die Textverweise prüft `CheckTexts`. Dazu die Gespräche
## je Sprache der Originaldaten (LOKALISIERUNG.md 5c): Zusammenführen mit `assets/nlt/dialogs/`, Partnername aus
## den Originaldaten.
## Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckEventFiles.tscn

const DIRS := ["res://data/dsa/events/", "res://data/dsa/dialogs/", "res://data/events/", "res://data/dialogs/"]
## Mindestzahl der DSA-Einträge (Stand 04.11.2026: 872 Ereignisse, 194 Gespräche; Wasser-, Wegweiser-, Markt-, Truhen-, Treppen- und
## Behälterereignisse entfernt, ebenso die Gebäude- und Wohnhausereignisse und LW25, die Godot selbst erledigt)
const MIN_EVENTS := 872
const MIN_DIALOGS := 194

var _errors := 0


func _ready() -> void:
	_check_loader()
	_check_language_dialogs()
	_check_files()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_loader() -> void:
	print("Lader")
	var file: Variant = load("res://data/dsa/events/stadt_strasse.devt")
	_expect(file is EditorFile and file.kind == EditorFile.Kind.EVENTS and file.format == "nlt.events",
		"load() liefert eine EditorFile (Ereignisse)")
	var flow: EditorFlow = file.flow("strasse.S16") if file is EditorFile else null
	_expect(flow != null and flow.start().get("type") == "start", "Ereignis S16 mit Einstieg")
	var text_node := {}
	if flow != null:
		for node_id in flow.nodes:
			if flow.nodes[node_id].has("image"):
				text_node = flow.nodes[node_id]
	_expect(EventImage.path(text_node) == "res://assets/nlt/events/F_STREET.NVF/018.png"
		and EventImage.position(text_node) == EventImage.Position.TOP_LEFT, "Bild F_STREET.NVF #18, oben links")
	var dialogs: Variant = load("res://data/dsa/dialogs/kvirasim.dtlk")
	_expect(dialogs is EditorFile and dialogs.kind == EditorFile.Kind.DIALOGS
		and dialogs.flow("kvirasim.KVIR01").start().get("type") == "dialog_start", "Gespräch KVIR01")
	_expect(EditorFlow.targets({"next": {"a": "x", "b": ""}, "options": [{"next": {"o1": "y"}}]}) == PackedStringArray(["x", "y"]),
		"Ausgänge auch in Einträgen, leere zählen nicht")
	_expect(EventImage.position({"image_position": "top_center"}) == EventImage.Position.TOP_CENTER
		and EventImage.path({"image": {"file": "BSTR_FIR.BOB", "index": 0}}) == "res://assets/nlt/bob/BSTR_FIR/bob.json",
		"Bildlage oben mittig, Animation aus assets/nlt/bob")


func _check_language_dialogs() -> void:
	print("Gespräche je Sprache der Originaldaten")
	var base := {"format": "nlt.dialogs", "dialogs": [{"id": "a", "title": "A"}, {"id": "b", "title": "B"}]}
	var merged := EditorFileLoader.merge_dialogs(base, {"dialogs": [{"id": "b", "title": "B2"}, {"id": "c"}]})
	_expect(merged.dialogs.map(func(d: Dictionary) -> String: return d.id + str(d.get("title", ""))) == ["aA", "bB2", "c"]
		and base.dialogs.size() == 2 and merged.format == "nlt.dialogs",
		"Zusammenführen: gleiche ID ersetzt, neue angehängt, Grunddatei unverändert")
	_expect(NltTexts.partner_name("KVIR01.TLK") == "Peraida Hender" and NltTexts.partner_name("KVIR01") == "Peraida Hender"
		and NltTexts.partner_name("LOW48.TLK") == "", "Partnername aus tlk_names.json (Skript ja, Dialogbaum nein)")
	var dialogs: EditorFile = load("res://data/dsa/dialogs/kvirasim.dtlk")
	var runner := DialogRunner.new(dialogs, "kvirasim.KVIR01")
	_expect(runner._partner_name({"name": "Wörtlich", "dsa": {"tlk": "KVIR01.TLK"}}) == "Peraida Hender"
		and runner._partner_name({"name": "Eigener Name"}) == "Eigener Name",
		"Gesprächsskript nimmt den Namen der Originaldaten, eigene Gespräche ihren Text")
	_check_localized_args()
	# Ersetzen beim Laden: eine Sprachdatei mit einem geänderten KVIR01 (nur, wenn keine echte da ist)
	var language_file := EditorFileLoader.LANGUAGE_DIALOGS + "kvirasim.dtlk"
	if FileAccess.file_exists(language_file):
		print("  (Sprachdatei vorhanden, Ladeprobe übersprungen: %s)" % language_file)
		return
	var flow: EditorFlow = dialogs.flow("kvirasim.KVIR01")
	var changed := {"id": "kvirasim.KVIR01", "title": "Probe", "nodes": flow.nodes.duplicate(true)}
	changed.nodes.start["tolerance"] = 99
	DirAccess.make_dir_recursive_absolute(EditorFileLoader.LANGUAGE_DIALOGS)
	var file := FileAccess.open(language_file, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format": "nlt.dialogs", "version": 1, "dialogs": [changed]}))
	file.close()
	var loaded: EditorFile = ResourceLoader.load("res://data/dsa/dialogs/kvirasim.dtlk", "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(language_file)
	DirAccess.remove_absolute(EditorFileLoader.LANGUAGE_DIALOGS)   # nur, wenn leer
	_expect(loaded.flow("kvirasim.KVIR01").start().get("tolerance") == 99
		and loaded.flow("kvirasim.KVIR02") != null and loaded.flows.size() == dialogs.flows.size(),
		"Laden ersetzt KVIR01 aus assets/nlt/dialogs/, die übrigen Gespräche bleiben")


## Argumente für Texte mit anderen Platzhaltern (LOKALISIERUNG.md 5d): eine Probetabelle statt arguments.json
func _check_localized_args() -> void:
	var saved: Variant = NltTexts._arguments
	NltTexts._arguments = {}
	var args := ["{hero:select_hero_1}", "{hero:select_hero_1:er}", "{text:BINGE3.LTX#22}"]
	_expect(NltTexts.localized_args([{"file": "BINGE3.LTX", "index": 21}], args) == args,
		"ohne Tabelle (deutsche Daten) bleiben die Argumente")
	# `_arguments` ist ein Zwischenspeicher je Tabellendatei (seit G17, Texte je Sprache)
	var table_path := NltTexts.base_dir() + NltTexts.ARGUMENTS
	NltTexts._arguments = {table_path: {
		"PROBE.LTX#1": {"de": 3, "en": ["$1", "$1:his", "=3", "$2:He", "{hero:other:him}"]},
		"PROBE.LTX#2": {"de": 2, "en": []},
	}}
	_expect(NltTexts.localized_args([{"file": "PROBE.LTX", "index": 1}], args)
		== ["{hero:select_hero_1}", "{hero:select_hero_1:his}", "{text:BINGE3.LTX#22}", "{hero:select_hero_1:He}",
			"{hero:other:him}"], "Vorlage: Name, Pronomen, Argument selbst, wörtlich")
	_expect(NltTexts.localized_args([{"file": "PROBE.LTX", "index": 2}, {"file": "PROBE.LTX", "index": 1}],
		["{unfit_hero}", "{unfit_hero:seinem}", "{hero:a}", "{hero:a:er}", "7", "rest"])
		== ["{hero:a}", "{hero:a:his}", "7", "{hero:a:He}", "{hero:other:him}", "rest"],
		"mehrere Verweise: Argumente je Verweis nach der deutschen Anzahl, Rest bleibt")
	_expect(NltTexts.localized_args([{"file": "PROBE.LTX", "index": 3}], args) == args, "Text ohne Vorlage unverändert")
	var jorna := Hero.new()
	jorna.character_name = "Jorna"
	jorna.gender = Hero.Gender.FEMALE
	NltTexts._arguments = {table_path: {"DOOR.LTX#16": {"de": 1, "en": ["$1", "$1:his"]},
		"SPELLS.LTX#194": {"de": 2, "en": ["=2", "$1"]}}}
	var door := NltTexts.fill("DOOR", 16, ["Jorna"], {1: jorna})
	var child := NltTexts.fill("SPELLS", 194, ["Jorna", 25], {1: jorna})
	_expect(NltTexts._argument_table().has("DOOR.LTX#16") and ("Jorna" in door or door.is_empty())
		and ("Jorna" in child or child.is_empty()), "fill: Vorlage für Code-Texte (Held je Argument)")
	NltTexts._arguments = {}
	_expect(NltTexts.format("%s %s %d", ["a", "b", 3]) == "a b 3", "fill ohne Tabelle wie format")
	NltTexts._arguments = saved
	_expect(EventPlaceholders.english_genitive("Alrik") == "Alrik's" and EventPlaceholders.english_genitive("Tamion")
		== "Tamion's" and EventPlaceholders.english_genitive("Arbosh") == "Arbosh's"
		and EventPlaceholders.english_genitive("Talimees") == "Talimees'" and EventPlaceholders.english_genitive("ALRIK")
		== "ALRIK'S", "englischer Genitiv wie im Original")
	_expect(NltTexts.german_genitive("Arbosh") == "Arboshs" and NltTexts.german_genitive("Talimees") == "Talimees"
		and NltTexts.hero_word("Jorna", true, "gen") == "Jornas" and NltTexts.hero_word("Jorna", true, "seine") == "ihre",
		"deutscher Genitiv wie im Original (Form gen)")
	var hero := Hero.new()
	hero.character_name = "Jorna"
	hero.gender = Hero.Gender.FEMALE
	_expect(EventPlaceholders._hero_text(hero, "hims", "") + "elf" == "herself"
		and EventPlaceholders._hero_text(hero, "His", "") == "Her", "englische Pronomen weiblich (hims → hers, His → Her)")


func _check_files() -> void:
	print("Dateien")
	var counts := {EditorFile.Kind.EVENTS: 0, EditorFile.Kind.DIALOGS: 0}
	var problems := PackedStringArray()
	var missing_images := {}
	var images := 0
	var images_exported := DirAccess.dir_exists_absolute(EventImage.DIR)
	for dir in DIRS:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file_name in DirAccess.get_files_at(dir):
			if not EditorFile.EXTENSIONS.has(file_name.get_extension()):
				continue
			var file: Variant = load(dir + file_name)
			if not file is EditorFile:
				problems.append("%s: lädt nicht" % file_name)
				continue
			if dir.begins_with("res://data/dsa/"):
				counts[file.kind] += file.flows.size()
			for problem in file.problems():
				problems.append("%s: %s" % [file_name, problem])
			for flow: EditorFlow in file.flows.values():
				for node: Dictionary in flow.nodes.values():
					var image_path := EventImage.path(node)
					if image_path.is_empty() or not image_path.begins_with("res://assets/nlt/"):
						continue
					images += 1
					if images_exported and not FileAccess.file_exists(image_path):
						missing_images[image_path] = true
	_expect(counts[EditorFile.Kind.EVENTS] >= MIN_EVENTS and counts[EditorFile.Kind.DIALOGS] >= MIN_DIALOGS,
		"%d DSA-Ereignisse, %d Gespräche" % [counts[EditorFile.Kind.EVENTS], counts[EditorFile.Kind.DIALOGS]])
	_expect(problems.is_empty(), "Aufbau in Ordnung%s" % ("" if problems.is_empty() else
		" (%d Befunde: %s)" % [problems.size(), "; ".join(problems.slice(0, 6))]))
	if not images_exported:
		print("       Bilder nicht exportiert (tools/ereignisbilder_godot.py) - Bildprüfung übersprungen")
	else:
		_expect(missing_images.is_empty(), "alle %d Bilder exportiert%s" % [images,
			"" if missing_images.is_empty() else " (fehlen: %s)" % ", ".join(missing_images.keys().slice(0, 6))])


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
