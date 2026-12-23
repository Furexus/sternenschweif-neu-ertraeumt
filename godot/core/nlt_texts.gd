class_name NltTexts
## Alle Spieltexte des Originals (G1.6, tools/texte_godot.py → res://assets/nlt/texts/). Die Texte
## selbst liegen nicht im Repo; Szenen, Skripte und die Editor-Dateien (.devt, .dtlk) verweisen nur
## auf Datei und Nummer.
##
## - LTX: `text("FIGHT", 3)` oder `text("FIGHT.LTX", 3)` (alle 112 Dateien, `<NAME>.json`)
## - TLK: `text("LOW02.TLK", 5)` (Gesprächsdateien, `tlk/<NAME>.json`, Nummern wie im Ereigniseditor)
## - Verweise der Editor-Dateien: `resolve(node.text_ref, node.text_args)` hängt die Texte aneinander
##   und füllt die C-Formate (`%s`, `%d`, `%ld`, `%X` …) der Reihe nach (`format`)
## - Platzhalter in `text_args` (`{hero:check_1}` …) löst `expand` auf: `{text:DATEI.LTX#n|a|b}`
##   selbst, alle anderen über den mitgegebenen Resolver (der Ereignisablauf kennt die Knoten)
## - Gesprächsthemen (`topics.json`, TOPICS.TOP) und allgemeine Antworten (`common_answers.json`,
##   XDIALOG.DAT mit TALKS_nn.LTX/STDTALKS.LTX): `topic_name`, `common_answers`, `common_answer`
##
## Texte mit Bezug zu einem Gebäude oder Bildschirm (Heiler, Schmied, Laden …) holt die zuständige
## Klasse hier über ihre Datei und Textnummern, als Konstanten bei sich (wie `FightScreen` mit FIGHT).

## Rote Schrift des Originals (`{rot}`), wie im Ereignisfenster
const RED := Color(1, 0.33, 0.25)
## Farbmarken des Originals (Bytes 0xF1–0xF4, Palette 0xFD, 0xF9, 0xFC, 0xE7) und ihre
## Farben; `{/rot}` (0xF0) beendet jede Farbe
const COLORS := {"rot": RED, "gelb": Color("ffff00"), "gruen": Color("00ff00"), "braun": Color("a25930")}
const COLOR_END := "{/rot}"
const ROOT := "res://assets/nlt/texts/"
const TLK_DIR := "tlk/"
const TOPICS := "topics"
const COMMON_ANSWERS := "common_answers"
## Partnername je Gesprächsskript (NAME-Zeile der TLK, `{"KVIR01": "Peraida Hender"}`)
const TLK_NAMES := "tlk_names.json"
## Argumente der Texte mit anderen Platzhaltern als deutsch (nur bei anderen Originaldaten, `tools/texte_godot.py`
## aus tools/daten/ltx_argumente_<sprache>.json, LOKALISIERUNG.md 5d)
const ARGUMENTS := "arguments.json"
const NO_BREAK_SPACE := " "
## Allgemeine Antwortlisten der Gespräche (Editor `common_answer.list`) → [Satz in
## `common_answers.json` (-1 = das Thema selbst), Art]. Die Sonderlisten 100 („mehr weiß ich
## nicht“) und 102 (Abweisung, wenn der Ärger die Geduld erreicht hat), IGNORANCE = Thema 99.
const ANSWER_LISTS := {
	&"true": [-1, "true"],
	&"false": [-1, "false"],
	&"ignorance": [99, "true"],
	&"not_more": [100, "true"],
	&"refuse": [102, "true"],
}

## Pronomen: männliche Form (wie im Editor) → weibliche; deutsch und englisch (`hims` für „%self“), EventPlaceholders
const FEMININE := {"er": "sie", "ihn": "sie", "ihm": "ihr", "sein": "ihr", "seine": "ihre",
	"seinen": "ihren", "seinem": "ihrem", "seiner": "ihrer", "seines": "ihres", "der": "die",  # NO_TRANSLATE
	"he": "she", "him": "her", "his": "her", "himself": "herself", "hims": "hers"}

static var _files := {}
static var _topic_numbers := {}
static var _tlk_names := {}
static var _arguments := {}
static var _original_language := ""
## Textsprache je Oberflächensprache (Zwischenspeicher; `language()`)
static var _language_of := {}
static var _argument := RegEx.create_from_string("^([$=])(\\d+)(?::(.+))?$")
static var _hero_argument := RegEx.create_from_string("^\\{(hero:[^:{}]+|[a-z_]+)(?::[^{}]*)?\\}$")
static var _format := RegEx.create_from_string("%(-?)(0?)(\\d*)l?([sdiuxXc%])")
static var _placeholder := RegEx.create_from_string("\\{([a-z_]+)(?::([^{}]*))?\\}")


## Text `index` aus `file` ("FIGHT", "FIGHT.LTX" oder "LOW02.TLK"); "" wenn Datei oder Text
## fehlen. „^“ ist im Original ein geschütztes Leerzeichen zwischen Zahl und Einheit („%d^Kampfrunden“).
static func text(file: String, index: int) -> String:
	var texts := texts_of(file)
	if index < 0 or index >= texts.size():
		return ""
	# „|“ (exportiert als \r) ist im Original ein Umbruch nur fuer die feste Fensterbreite; hier
	# bricht der Text selbst um
	return str(texts[index]).replace("^", NO_BREAK_SPACE).replace("\r", " ")


## Text in der Sprache der eingerichteten Daten, unabhängig von der Textsprache (zum Vergleich mit Namen, die die
## Pipeline aus den Hauptdaten in Ressourcen geschrieben hat)
static func original_text(file: String, index: int) -> String:
	var path := ROOT + file.to_upper() + ".json"
	if not _files.has(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) 				if FileAccess.file_exists(path) else null
		_files[path] = data if data is Array else []
	var texts: Array = _files[path]
	return str(texts[index]).replace("^", NO_BREAK_SPACE).replace("", " ") if index >= 0 and index < texts.size() else ""


## Alle Texte einer Datei (leer, wenn sie fehlt)
static func texts_of(file: String) -> Array:
	var key := file.to_upper()
	if key.ends_with(".LTX"):
		key = key.get_basename()
	elif key.ends_with(".TLK"):
		key = TLK_DIR + key.get_basename()
	return _json(key)


## Verweisliste der Editor-Dateien (`[{"file": "BLUT1.LTX", "index": 14}, …]`) als ein Text,
## `%`-Formate der Reihe nach mit `args` gefüllt; Platzhalter in `args` löst `expand` mit `resolver` auf.
static func resolve(text_ref: Array, args: Array = [], resolver := Callable()) -> String:
	var joined := ""
	for ref: Dictionary in text_ref:
		joined += text(ref.get("file", ""), int(ref.get("index", -1)))
	args = localized_args(text_ref, args)
	var values := args.map(func(arg: Variant) -> Variant:
		return expand(arg, resolver) if arg is String else arg)
	return format(joined, values)


## Die Argumente (`text_args`, in der Reihenfolge der deutschen Texte) für die Sprache der eingerichteten
## Originaldaten: je Verweis mit einer Vorlage aus `arguments.json` umgestellt (`$n` Held des deutschen Arguments n,
## `$n:his` sein Pronomen, `=n` das Argument selbst, sonst wörtlich); ohne Vorlage unverändert
static func localized_args(text_ref: Array, args: Array) -> Array:
	var table := _argument_table()
	if table.is_empty():
		return args
	var result := []
	var position := 0
	var changed := false
	for ref: Dictionary in text_ref:
		var key := "%s#%d" % [str(ref.get("file", "")).to_upper(), int(ref.get("index", -1))]
		if not key.contains(".LTX#"):
			key = key.replace("#", ".LTX#")
		var entry: Variant = table.get(key)
		var count: int = int(entry.de) if entry is Dictionary else _placeholder_count(
				text(ref.get("file", ""), int(ref.get("index", -1))))
		var part := args.slice(position, position + count)
		position += count
		if entry is Dictionary:
			result.append_array(_apply_template(entry.en, part))
			changed = true
		else:
			result.append_array(part)
	if not changed:
		return args
	result.append_array(args.slice(position))
	return result


## Text `index` aus `file` mit den Argumenten des deutschen Texts gefüllt (für GDScript-Aufrufer statt `text % args`);
## bei anderen Originaldaten nach der Vorlage aus `arguments.json` umgestellt. `heroes` ordnet deutschen Argumenten
## (1-basiert) ihren Helden zu: `$n` wird dessen Name, `$n:his` sein Pronomen, `$n:'s` sein englischer Genitiv
## (`hero_word`); ohne Held bleibt das Argument selbst
static func fill(file: String, index: int, args: Array, heroes := {}) -> String:
	var raw := text(file, index)
	var entry: Variant = _argument_table().get("%s.LTX#%d" % [file.to_upper().trim_suffix(".LTX"), index])
	if not entry is Dictionary:
		return format(raw, args)
	var result := []
	for piece: Variant in entry.en:
		var found := _argument.search(str(piece))
		if found == null:
			result.append(piece)
			continue
		var number := found.get_string(2).to_int()
		var arg: Variant = args[number - 1] if number <= args.size() else ""
		var hero: Object = heroes.get(number)
		if found.get_string(1) == "=" or hero == null:
			result.append(arg)
		else:
			# Held ohne Typbezug (core hängt von nichts ab): Name und weibliche Formen über get/call
			result.append(hero_word(str(hero.get("character_name")), bool(hero.call("uses_female_forms")),
					found.get_string(3)))
	return format(raw, result)


## Name, Pronomen (Form des Editors, z. B. `er`, `Er`, `his`; weiblich über FEMININE) oder englischer Genitiv (`'s`)
static func hero_word(name: String, female: bool, form: String) -> String:
	if form.is_empty():
		return name
	if form == "'s":
		return english_genitive(name)
	if form.to_lower() == "gen":
		return german_genitive(name)
	var lower := form.to_lower()
	var word: String = FEMININE.get(lower, lower) if female else lower
	return word.capitalize() if form[0] != lower[0] else word


## Deutscher Genitiv wie im Original: Name + „s“ („S“ nach einem Großbuchstaben), nach s/S unverändert
## (Platzhalterform `{hero:knoten:gen}`, LOKALISIERUNG.md 5e)
static func german_genitive(name: String) -> String:
	if name.is_empty():
		return name
	var last := name[-1]
	if last == "s" or last == "S":
		return name
	return name + ("S" if last == last.to_upper() and last != last.to_lower() else "s")


## Englischer Genitiv wie in der englischen Fassung: Name + „'s“ („'S“ nach einem Großbuchstaben), nach s/S nur „'“
## (Platzhalterform `{hero:knoten:'s}`, LOKALISIERUNG.md 5d)
static func english_genitive(name: String) -> String:
	if name.is_empty():
		return name
	var last := name[-1]
	if last == "s" or last == "S":
		return name + "'"
	return name + ("'S" if last == last.to_upper() and last != last.to_lower() else "'s")


static func _apply_template(template: Array, args: Array) -> Array:
	var result := []
	for piece: Variant in template:
		var found := _argument.search(str(piece))
		if found == null:
			result.append(piece)
			continue
		var number := found.get_string(2).to_int()
		var arg: Variant = args[number - 1] if number <= args.size() else ""
		if found.get_string(1) == "=":
			result.append(arg)
			continue
		var hero := _hero_argument.search(str(arg))
		if hero == null:
			result.append(arg)
			continue
		var form := found.get_string(3)
		result.append("{%s%s}" % [hero.get_string(1), (":" + form) if not form.is_empty() else ""])
	return result


static func _placeholder_count(raw: String) -> int:
	var count := 0
	for found in _format.search_all(raw):
		if found.get_string(4) != "%":
			count += 1
	return count


static func _argument_table() -> Dictionary:
	var path := base_dir() + ARGUMENTS
	if not _arguments.has(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) \
				if FileAccess.file_exists(path) else null
		_arguments[path] = data.get("texte", {}) if data is Dictionary else {}
	return _arguments[path]


## Füllt die C-Formate des Originals (`%s`, `%d`, `%ld`, `%X`, `%03d`, `%%` …) der Reihe nach mit
## `args`; fehlt ein Wert, bleibt die Stelle leer. Anders als GDScripts `%` versteht das auch `%ld`.
static func format(raw: String, args: Array) -> String:
	var result := ""
	var last := 0
	var next := 0
	for found in _format.search_all(raw):
		result += raw.substr(last, found.get_start() - last)
		last = found.get_end()
		var kind := found.get_string(4)
		if kind == "%":
			result += "%"
			continue
		var value: Variant = args[next] if next < args.size() else ""
		next += 1
		var piece := _format_value(value, kind)
		var width := found.get_string(3).to_int()
		if found.get_string(1) == "-":
			piece = piece.rpad(width)
		elif found.get_string(2) == "0" and kind != "s":
			piece = piece.lpad(width, "0")
		else:
			piece = piece.lpad(width)
		result += piece
	return result + raw.substr(last)


static func _format_value(value: Variant, kind: String) -> String:
	match kind:
		"s":
			return str(value)
		"c":
			return String.chr(int(value)) if value is int else str(value)
		"x":
			return "%x" % int(value)
		"X":
			return "%X" % int(value)
	return str(int(value)) if value is int or value is float else str(value)


## Platzhalter `{name:argument}` in einem Text des Ereigniseditors: `{text:DATEI.LTX#n|a|b}` (ein
## anderer Originaltext, mit Argumenten) löst NltTexts selbst auf, alle anderen `resolver`
## (`func(name: String, argument: String) -> String`). Ohne Resolver bleiben sie stehen;
## Farbmarken (`{rot}`, `{gelb}` …) bleiben immer.
static func expand(raw: String, resolver := Callable()) -> String:
	var result := ""
	var last := 0
	for found in _placeholder.search_all(raw):
		var name := found.get_string(1)
		var argument := found.get_string(2)
		var replacement := found.get_string()
		if name == "text":
			var parts := argument.split("|")
			var ref := parts[0].split("#")
			if ref.size() == 2:
				var args := Array(parts.slice(1)).map(func(arg: String) -> String: return expand(arg, resolver))
				replacement = format(text(ref[0], ref[1].to_int()), args)
		elif not COLORS.has(name) and resolver.is_valid():
			replacement = str(resolver.call(name, argument))
		result += raw.substr(last, found.get_start() - last) + replacement
		last = found.get_end()
	return result + raw.substr(last)


## Text für ein `RichTextLabel` mit BBCode: Farbmarken des Originals (`{rot}`/`{gelb}`/… bis `{/rot}`) werden zu
## `[color]`, eckige Klammern bleiben Text (`[lb]`), `{{` → `{`
static func bbcode(raw: String) -> String:
	var escaped := raw.replace("[", "[lb]")
	for name: String in COLORS:
		escaped = escaped.replace("{%s}" % name, "[color=#%s]" % (COLORS[name] as Color).to_html(false))
	return escaped.replace(COLOR_END, "[/color]").replace("{{", "{")


## Text ohne Farbmarken (`{rot}…{/rot}`) und mit echten geschweiften Klammern (`{{` → `{`), für
## Anzeigen ohne Farbe
static func plain(raw: String) -> String:
	var stripped := raw.replace(COLOR_END, "")
	for name: String in COLORS:
		stripped = stripped.replace("{%s}" % name, "")
	return stripped.replace("{{", "{")


## Ein Name mit Einzahl- und Mehrzahlendung wie in MONNAMES.LTX und ITEMS.LTX: „Ork..s.“ → „Ork“ bzw.
## „Orks“, „Streit.axt.äxte“ → „Streitaxt“ bzw. „Streitäxte“
static func noun(raw: String, plural := false) -> String:
	var parts := raw.split(".")
	if parts.size() < 3:
		return raw
	return parts[0] + parts[2 if plural else 1]


## Anzeigename des Gesprächsthemas (`elves` → „Elfen“; Kennung wie `WorldState.known_topics`)
## Sprache der eingerichteten Originaldaten (Hauptdaten unter `ROOT`): "en" (Star Trail) oder "de" – wie die
## Gegenprobe der Pipeline (`tools/quellen.py`): GLOBLTXT Text 1 ist „Novice“ bzw. „Anfänger“
static func original_language() -> String:
	if _original_language.is_empty():
		var path := ROOT + "GLOBLTXT.json"
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_original_language = "en" if data is Array and data.size() > 1 and str(data[1]) == "Novice" else "de"
	return _original_language


## Sprache der Originaltexte, die das Spiel gerade zeigt: die der Oberfläche, wenn die Pipeline die Texte in ihr hat
## (weitere Fassung beim Spieler, `texts/<sprache>/`, LOKALISIERUNG.md 5j), sonst die der eingerichteten Daten. Gilt
## auch für Regeln der Sprache selbst (Artikel der Gegenstände, Argumentvorlagen)
static func language() -> String:
	var ui := TranslationServer.get_locale().get_slice("_", 0)
	if not _language_of.has(ui):
		var available := ui == original_language() or FileAccess.file_exists(ROOT + ui + "/GLOBLTXT.json")
		_language_of[ui] = ui if available else original_language()
	return _language_of[ui]


## Namen aus GLOBLTXT in der Sprache der Originaltexte (für Anzeigen; die Schlüssel im Spiel bleiben deutsch):
## Eigenschaften MU … KK 308–314, negative AG … JZ 315–321, Talente 75 + Nummer (0–51), Heldensprüche 133 + Nummer
const GLOBL_ATTRIBUTES := {"MU": 308, "KL": 309, "CH": 310, "FF": 311, "GE": 312, "IN": 313, "KK": 314,
	"AG": 315, "HA": 316, "RA": 317, "GG": 318, "TA": 319, "NG": 320, "JZ": 321}
const GLOBL_SKILLS := 75
const GLOBL_SPELLS := 133


static func attribute_name(abbr: String) -> String:
	return text("GLOBLTXT", GLOBL_ATTRIBUTES[abbr]) if GLOBL_ATTRIBUTES.has(abbr) else abbr


static func skill_name(engine_index: int) -> String:
	return text("GLOBLTXT", GLOBL_SKILLS + engine_index)


static func spell_name(number: int) -> String:
	return text("GLOBLTXT", GLOBL_SPELLS + number)


## Ordner der Originaltexte in der Sprache `language()`
static func base_dir() -> String:
	var lang := language()
	return ROOT if lang == original_language() else ROOT + lang + "/"


## Partnername eines Gesprächsskripts ("KVIR01.TLK" oder "KVIR01") in der Sprache der eingerichteten
## Originaldaten; "" für Dialogbäume (sie verweisen mit `name_ref` auf ihren Text) und wenn die Datei fehlt
static func partner_name(tlk: String) -> String:
	var path := base_dir() + TLK_NAMES
	if not _tlk_names.has(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) \
				if FileAccess.file_exists(path) else null
		_tlk_names[path] = data if data is Dictionary else {"": ""}
	var name := str(_tlk_names[path].get(tlk.to_upper().trim_suffix(".TLK"), ""))
	return name.replace("^", NO_BREAK_SPACE)


## Automap-Beschriftungen je Karte in der Textsprache ({Karte: {"x,y": Text}}, `tools/texte_godot.py`)
static func map_labels() -> Dictionary:
	var path := base_dir() + "map_labels.json"
	if not _tlk_names.has(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) 				if FileAccess.file_exists(path) else null
		_tlk_names[path] = data if data is Dictionary else {}
	return _tlk_names[path]


static func topic_name(topic: StringName) -> String:
	var number := topic_number(topic)
	return _json(TOPICS)[number].name if number >= 0 else ""


## Nummer des Gesprächsthemas in TOPICS.TOP (0-99), -1 wenn unbekannt
static func topic_number(topic: StringName) -> int:
	if _topic_numbers.is_empty():
		var topics := _json(TOPICS)
		for i in topics.size():
			_topic_numbers[StringName(topics[i].id)] = i
	return _topic_numbers.get(topic, -1)


## Kennung des Gesprächsthemas mit der Nummer `number` (TOPICS.TOP), "" wenn es sie nicht gibt
static func topic_id(number: int) -> StringName:
	var topics := _json(TOPICS)
	return StringName(topics[number].id) if number >= 0 and number < topics.size() else &""


## Allgemeine Antworten einer Liste (`ANSWER_LISTS`, bei `true`/`false` zum Thema `topic`) bzw. mit
## `list` = `question` die Fragen der Helden zum Thema
static func common_answers(list: StringName, topic: StringName = &"") -> Array:
	var number := topic_number(topic)
	var kind := "question"
	if list != &"question":
		if not ANSWER_LISTS.has(list):
			return []
		if ANSWER_LISTS[list][0] >= 0:
			number = ANSWER_LISTS[list][0]
		kind = ANSWER_LISTS[list][1]
	var sets := _json(COMMON_ANSWERS)
	if number < 0 or number >= sets.size():
		return []
	return sets[number][kind]


## Eine zufällige allgemeine Antwort (wie das Original: gleich verteilt über die Liste), "" wenn leer
static func common_answer(list: StringName, topic: StringName = &"") -> String:
	var answers := common_answers(list, topic)
	if answers.is_empty():
		return ""
	return str(answers.pick_random()).replace("^", NO_BREAK_SPACE).replace("\r", " ")


## Alle Textdateien auf einmal lesen (Programmstart, `Startup.warm_up`): die LTX unter `ROOT`, die Gespräche unter
## `ROOT/tlk/`; danach liest kein Text mehr eine Datei
static func preload_all() -> void:
	for sub in ["", "tlk/"]:
		for file_name in ResFiles.list(base_dir() + sub, "json"):
			_json(sub + file_name.get_basename())


static func _json(key: String) -> Array:
	var path := base_dir() + key + ".json"
	if not _files.has(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) \
				if FileAccess.file_exists(path) else null
		_files[path] = data if data is Array else []
	return _files[path]
