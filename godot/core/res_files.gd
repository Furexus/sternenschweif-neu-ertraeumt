class_name ResFiles
extends RefCounted
## Dateien eines Ordners unter `res://` (G18.3, Code-Durchsicht L3). Im exportierten Spiel heißen umgewandelte Dateien
## `….tres.remap`, importierte Bilder und Modelle stehen nur noch als `.import`; `DirAccess.get_files_at` sieht dann
## andere Namen als im Editor. `ResourceLoader.list_directory` (Godot 4.4) liefert in beiden Fällen die Namen, unter
## denen man die Dateien laden kann. Alle Ordnerlisten unter `res://` gehen über diese Klasse; für `user://`
## (Spielstände) bleibt `DirAccess`.


## Dateinamen in `dir` (ohne Ordner, sortiert), nur mit der Endung `extension` (ohne Punkt; leer = alle Dateien)
static func list(dir: String, extension := "") -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return names
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			continue
		if extension.is_empty() or entry.get_extension() == extension:
			names.append(entry)
	names.sort()
	return names


## Wie `list`, aber mit vollem Pfad
static func paths(dir: String, extension := "") -> PackedStringArray:
	var result := PackedStringArray()
	var base := dir if dir.ends_with("/") else dir + "/"
	for file_name in list(dir, extension):
		result.append(base + file_name)
	return result
