class_name PseudoTranslation
extends Translation
## Pseudolokalisierung (G17.7, `docs/LOKALISIERUNG.md` §4): jede eigene Übersetzung (bzw. der deutsche Quelltext)
## erscheint mit Akzentbuchstaben, um `ratio` verlängert und in « » eingefasst. So fallen fest verdrahtete Texte (ohne
## Akzente), abgeschnittene Texte (ohne »), zu enge Fenster und fehlende Glyphen auf.
##
## Statt Godots eingebauter Pseudolokalisierung, weil diese auch Platzhalter wie `{name}` und BBCode verändert (dann
## schlägt `format` fehl) und kombinierende Zeichen erzeugt. Eingeschaltet mit `-- --pseudo` (Prüfläufe, `Settings`) oder
## dem Debug-Befehl `lang pseudo on|off`. Originaltexte (NltTexts) bleiben, wie sie sind.

## Akzentbuchstaben (alle in der Pixelschrift, `tools/schrift_zusatz.py`)
const ACCENTS := {
	"A": "Å", "C": "Ç", "D": "Ď", "E": "É", "G": "Ĝ", "H": "Ĥ", "I": "Í", "J": "Ĵ", "K": "Ķ", "L": "Ĺ", "N": "Ñ",
	"O": "Ö", "R": "Ŕ", "S": "Š", "T": "Ť", "U": "Ü", "W": "Ŵ", "Y": "Ý", "Z": "Ž",
	"a": "á", "c": "ç", "d": "ď", "e": "é", "g": "ĝ", "h": "ĥ", "i": "í", "j": "ĵ", "k": "ķ", "l": "ĺ", "n": "ñ",
	"o": "ô", "r": "ř", "s": "š", "t": "ť", "u": "ü", "w": "ŵ", "y": "ÿ", "z": "ž",
}
const PREFIX := "«"
const SUFFIX := "»"

## Die eingehängte Pseudoübersetzung (null = aus) und die Übersetzungen, die sie solange vertritt
static var _active: PseudoTranslation
static var _replaced: Array[Translation] = []
static var _protect: RegEx

## Verlängerung (0.4 = +40 %, wie Übersetzungen aus dem Deutschen schlimmstenfalls wachsen)
var ratio := 0.4


static func enabled() -> bool:
	return _active != null


## Ein- bzw. ausschalten (für die eingestellte Sprache; nach einem Sprachwechsel erneut aufrufen)
static func set_enabled(on: bool, expansion := 0.4) -> void:
	if _active != null:
		TranslationServer.remove_translation(_active)
		for translation in _replaced:
			TranslationServer.add_translation(translation)
		_replaced.clear()
		_active = null
	if on:
		var current := TranslationServer.get_locale()
		# die Übersetzungen dieser Sprache vertreten (sonst nimmt Godot womöglich sie statt der Pseudoübersetzung)
		var inner := TranslationServer.get_translation_object(current)
		while inner != null and not inner is PseudoTranslation and not _replaced.has(inner):
			_replaced.append(inner)
			TranslationServer.remove_translation(inner)
			inner = TranslationServer.get_translation_object(current)
		_active = PseudoTranslation.new()
		_active.locale = current
		_active.ratio = expansion
		TranslationServer.add_translation(_active)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.root.propagate_notification(Node.NOTIFICATION_TRANSLATION_CHANGED)


func _get_message(src_message: StringName, context: StringName) -> StringName:
	var text := String(src_message)
	for translation in _replaced:
		var found := String(translation.get_message(src_message, context))
		if not found.is_empty():
			text = found
			break
	return StringName(pseudo(text, ratio))


func _get_plural_message(src_message: StringName, src_plural_message: StringName, n: int,
		context: StringName) -> StringName:
	var text := String(src_message if n == 1 else src_plural_message)
	for translation in _replaced:
		var found := String(translation.get_plural_message(src_message, src_plural_message, n, context))
		if not found.is_empty():
			text = found
			break
	return StringName(pseudo(text, ratio))


## Text verfremden: Buchstaben mit Akzent, jedes Wort um `expansion` verlängert (mit seinen eigenen Buchstaben, damit
## der Umbruch an Leerzeichen bleibt), « » außen. Platzhalter ({name}, %s, %d …), BBCode-Marken und Zeilenumbrüche
## bleiben unverändert.
static func pseudo(text: String, expansion := 0.4) -> String:
	var stripped := text.strip_edges()
	# schon verfremdet (Code übersetzt mit tr(), das Steuerelement übersetzt dasselbe noch einmal)
	if stripped.is_empty() or (stripped.begins_with(PREFIX) and stripped.ends_with(SUFFIX)):
		return text
	if _protect == null:
		_protect = RegEx.new()
		_protect.compile("\\{[^{}]*\\}|%[-+ 0#]*\\d*(\\.\\d+)?[a-zA-Z%]|\\[/?[a-z_]+[^\\]]*\\]|\\n")
	var out := ""
	var last := 0
	for found in _protect.search_all(text):
		out += _words(text.substr(last, found.get_start() - last), expansion) + found.get_string()
		last = found.get_end()
	out += _words(text.substr(last), expansion)
	return PREFIX + out + SUFFIX


static func _words(part: String, expansion: float) -> String:
	var out := ""
	var word := ""
	for i in part.length() + 1:
		var c := part[i] if i < part.length() else " "
		if c.to_lower() != c.to_upper():
			word += c
			continue
		if not word.is_empty():
			var extra := int(round(word.length() * expansion))
			var longer := word + (word.repeat(1 + ceili(float(extra) / maxi(word.length(), 1)))).substr(0, extra).to_lower()
			for letter in longer:
				out += ACCENTS.get(letter, letter)
			word = ""
		if i < part.length():
			out += c
	return out
