@tool
class_name EditorFileLoader
extends ResourceFormatLoader
## Lädt die Dateien des Ereigniseditors (`.devt`, `.evt`, `.dtlk`, `.tlk`; JSON) als `EditorFile` (G6.1).
## Als globale Klasse meldet Godot den Lader von selbst an; `load()` und `ResourceLoader.exists()` gehen
## damit wie bei jeder Ressource. Die Dateien liegen unverändert im Projekt, der Editor schreibt sie direkt.
##
## Gespräche je Sprache der Originaldaten (LOKALISIERUNG.md 5c): Liegt zu `res://data/dsa/dialogs/<name>.dtlk`
## eine gleichnamige Datei in `res://assets/nlt/dialogs/` (Pipeline `tools/gespraeche_godot.py`, nur bei anderen
## als den deutschen Daten), ersetzt jedes ihrer Gespräche das mit derselben ID.

const DSA_DIALOGS := "res://data/dsa/dialogs/"
const LANGUAGE_DIALOGS := "res://assets/nlt/dialogs/"


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(EditorFile.EXTENSIONS.keys())


func _handles_type(type: StringName) -> bool:
	return type == &"Resource"


func _get_resource_type(path: String) -> String:
	return "Resource" if EditorFile.EXTENSIONS.has(path.get_extension().to_lower()) else ""


func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return FileAccess.get_open_error() if FileAccess.get_open_error() != OK else ERR_FILE_CORRUPT
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("%s: kein gültiges JSON" % path)
		return ERR_PARSE_ERROR
	var override := language_dir() + path.get_file()
	if path.begins_with(DSA_DIALOGS) and FileAccess.file_exists(override):
		var language: Variant = JSON.parse_string(FileAccess.get_file_as_string(override))
		if language is Dictionary:
			data = merge_dialogs(data, language)
		else:
			push_error("%s: kein gültiges JSON" % override)
	return EditorFile.from_json(whole_numbers(data), EditorFile.EXTENSIONS[path.get_extension().to_lower()])


## Ordner der Gespräche mit eigenem Aufbau in der Textsprache des Spiels (`NltTexts.language()`): die der
## eingerichteten Daten in `LANGUAGE_DIALOGS`, die einer weiteren Fassung in `LANGUAGE_DIALOGS/<sprache>/`; deutsch
## gelten die Gespräche im Repo (LOKALISIERUNG.md 5c, 5j)
static func language_dir() -> String:
	var lang := NltTexts.language()
	if lang == NltTexts.original_language():
		return LANGUAGE_DIALOGS
	return "" if lang == "de" else LANGUAGE_DIALOGS + lang + "/"


## Gesprächsdatei `base` mit den Gesprächen aus `language` (gleiche ID ersetzt, neue angehängt)
static func merge_dialogs(base: Dictionary, language: Dictionary) -> Dictionary:
	var result := base.duplicate()
	var dialogs: Array = (base.get("dialogs", []) as Array).duplicate()
	var position := {}
	for i in dialogs.size():
		position[str(dialogs[i].get("id", ""))] = i
	for dialog: Variant in language.get("dialogs", []):
		if not dialog is Dictionary:
			continue
		var id := str(dialog.get("id", ""))
		if position.has(id):
			dialogs[position[id]] = dialog
		else:
			dialogs.append(dialog)
	result["dialogs"] = dialogs
	return result


## JSON kennt nur Kommazahlen; ganzzahlige werden zu `int` (sonst ist z. B. `6 in [6.0]` falsch und
## Heldentyp-, Gegenstands- und Kampfnummern passen nie)
static func whole_numbers(value: Variant) -> Variant:
	if value is float and is_equal_approx(value, roundf(value)) and absf(value) < 1e15:
		return int(value)
	if value is Array:
		return (value as Array).map(whole_numbers)
	if value is Dictionary:
		var result := {}
		for key: Variant in value:
			result[key] = whole_numbers(value[key])
		return result
	return value
