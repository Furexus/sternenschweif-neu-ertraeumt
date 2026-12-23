class_name HeroReport
extends RefCounted
## Protokoll der vorgefertigten Helden (Testspieler 23.12.2026: „Standardgruppe fehlt“): schreibt beim Start des Spiels
## `helden.txt` in den Benutzerordner (Windows: `%APPDATA%\Sternenschweif\helden.txt`). Darin steht, aus welchem Paket die
## Helden kommen, welche Dateien da sind, ob sich jede laden lässt (sonst mit den fehlenden Verweisen) und was das Spiel
## danach anbietet. Ordner stehen ohne Benutzernamen darin, damit sich die Datei weitergeben lässt.

const FILE := "user://helden.txt"

static var _lines := PackedStringArray()


## Alles prüfen und die Datei neu schreiben; liefert, wie viele Helden der Startgruppe sich laden lassen
static func write() -> int:
	_lines = PackedStringArray()
	_add("Sternenschweif – Neu erträumt: Protokoll der vorgefertigten Helden")  # NO_TRANSLATE
	_add("Spielversion %s, %s, %s" % [ProjectSettings.get_setting("application/config/version", "?"), OS.get_name(),
		Time.get_datetime_string_from_system(false, true)])
	_add("")
	_add("1. Datenpaket nlt.pck (aus den Originaldaten gebaut; das erste vorhandene zählt)")  # NO_TRANSLATE
	var places := NltPack.candidates()
	for i in places.size():
		var place: String = ["im Benutzerordner", "neben dem Programm"][i]  # NO_TRANSLATE
		if FileAccess.file_exists(places[i]):
			_add("   %s: vorhanden, %.1f MB, vom %s%s" % [place, FileAccess.open(places[i], FileAccess.READ).get_length() / 1048576.0,  # NO_TRANSLATE
				Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(places[i]), true) + " UTC",
				"  <- benutzt" if places[i] == NltPack.mounted_path else ""])
		else:
			_add("   %s: nicht vorhanden" % place)  # NO_TRANSLATE
	if NltPack.mounted_path.is_empty():
		_add("   kein Paket benutzt (Entwicklung: Daten liegen im Projekt)")  # NO_TRANSLATE
	var content := GameContent.active()
	var dir := content.start_heroes_dir
	_add("")
	_add("2. Startgruppe („Neues Spiel“ -> „Vorgefertigte Gruppe“), im Original aus GAMES/START.GAM")  # NO_TRANSLATE
	var list_path := dir.path_join(content.start_heroes_file)
	_add("   Liste %s: %s" % [content.start_heroes_file,
		"vorhanden" if FileAccess.file_exists(list_path) else "FEHLT, es gilt die eingebaute Liste"])  # NO_TRANSLATE
	var loaded := 0
	var party := content.start_hero_files()
	for stem in party:
		loaded += int(_check_hero(dir.path_join(stem + ".tres")))
	_add("   Ergebnis: %d von %d Helden ladbar" % [loaded, party.size()])  # NO_TRANSLATE
	_add("")
	_add("3. Weitere vorgefertigte Helden (im Original GAMES/*.CHR; die GOG-Ausgabe hat keine)")  # NO_TRANSLATE
	var others := 0
	for path in ResFiles.paths(dir, "tres"):
		if path.get_file().get_basename() not in party:
			others += 1
			_check_hero(path)
	if others == 0:
		_add("   keine")  # NO_TRANSLATE
	_add("")
	_add("4. Heldenerschaffung -> „Laden“ (Dateien .d2c)")  # NO_TRANSLATE
	for entry in HeroFile.list():
		_add("   %s: %s%s" % [entry.file, "vorgefertigt" if entry.premade else "eigener Held",  # NO_TRANSLATE
			", UNLESBAR" if entry.broken else ""])
	_add("   Ergebnis: %d vorgefertigte" % HeroFile.premade_paths().size())
	_save()
	return loaded


## Eine Zeile anhängen (was der Spieler gewählt hat)
static func note(text: String) -> void:
	if _lines.is_empty():
		return   # in dieser Sitzung nicht geschrieben (Prüfszenen)
	_add("[%s] %s" % [Time.get_time_string_from_system(), text])
	_save()


static func _check_hero(path: String) -> bool:
	var file := path.get_file()
	if not ResourceLoader.exists(path):
		_add("   %s: DATEI FEHLT" % file)
		return false
	var hero := load(path) as Hero
	if hero != null:
		_add("   %s: ok (%s, Stufe %d)" % [file, hero.character_name, hero.level])  # NO_TRANSLATE
		return true
	_add("   %s: LÄSST SICH NICHT LADEN" % file)  # NO_TRANSLATE
	for dependency in ResourceLoader.get_dependencies(path):
		# „uid::typ::pfad“ bzw. nur der Pfad
		var target := dependency.get_slice("::", dependency.get_slice_count("::") - 1)
		if not ResourceLoader.exists(target):
			_add("      es fehlt: %s" % target)
	return false


static func _add(line: String) -> void:
	_lines.append(line)


static func _save() -> void:
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file != null:
		file.store_string("\r\n".join(_lines) + "\r\n")
