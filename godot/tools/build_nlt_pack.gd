extends Node
## Baut `nlt.pck` (G18.11, `NltPack`): alles Erzeugte unter `NltPack.DIRS` in importierter Form – je importierter
## Datei ihre `.import`-Datei und die Ergebnisse unter `.godot/imported/`, die übrigen Dateien (JSON, Szenen,
## Ressourcen, Texte) roh; in `NltPack.RAW_DIRS` dazu die Bilder roh. Läuft im Editor-Programm (headless, nach dem
## Import), weil nur dort die importierten Dateien liegen:
##
##   Godot_console --headless --path godot res://tools/BuildNltPack.tscn -- --out=../build/nlt.pck
##
## Ohne `--out` nach `user://nlt.pck` (dort sucht das Spiel zuerst). Exitcode 0 = ok.

var _added := 0
var _bytes := 0


func _ready() -> void:
	var out := "user://" + NltPack.FILE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if not out.begins_with("user://") and not out.begins_with("res://") and out.is_relative_path():
		out = ProjectSettings.globalize_path("res://").path_join(out).simplify_path()
	out = ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var packer := PCKPacker.new()
	if packer.pck_start(out) != OK:
		push_error("BuildNltPack: %s lässt sich nicht anlegen" % out)
		get_tree().quit(1)
		return
	var failed := 0
	for dir in NltPack.DIRS:
		failed += _add_dir(packer, "res://" + dir)
	failed += _add_uid_cache(packer)
	if packer.flush() != OK:
		failed += 1
	print("%d Dateien, %.1f MB -> %s (%d Fehler)" % [_added, _bytes / 1048576.0, out, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _add_dir(packer: PCKPacker, dir: String) -> int:
	var failed := 0
	var access := DirAccess.open(dir)
	if access == null:
		push_error("BuildNltPack: Ordner %s fehlt" % dir)
		return 1
	for sub in access.get_directories():
		failed += _add_dir(packer, dir.path_join(sub))
	for file in access.get_files():
		var path := dir.path_join(file)
		if file.ends_with(".uid"):
			continue
		if file.ends_with(".import"):
			failed += _add_import(packer, path)
		elif not FileAccess.file_exists(path + ".import") or _raw(path):
			failed += _add(packer, path)
	return failed


## Eine importierte Datei: ihre .import-Datei und alle Ergebnisse (`dest_files`); Importer „skip“ = die Datei roh
func _add_import(packer: PCKPacker, import_path: String) -> int:
	var config := ConfigFile.new()
	if config.load(import_path) != OK:
		return 1
	if config.get_value("remap", "importer", "") == "skip":
		return _add(packer, import_path.trim_suffix(".import"))
	var failed := _add(packer, import_path)
	for dest: String in config.get_value("deps", "dest_files", []):
		failed += _add(packer, dest)
	return failed


func _raw(path: String) -> bool:
	for dir in NltPack.RAW_DIRS:
		if path.begins_with("res://" + dir) and path.get_extension().to_lower() == "png":
			return true
	return false


func _add(packer: PCKPacker, path: String) -> int:
	var source := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(path):
		push_error("BuildNltPack: %s fehlt" % path)
		return 1
	if packer.add_file(path, source) != OK:
		push_error("BuildNltPack: %s nicht ins Paket" % path)
		return 1
	_added += 1
	var file := FileAccess.open(path, FileAccess.READ)
	_bytes += file.get_length() if file != null else 0
	return 0


## Die UIDs der Dateien im Paket (aus `.godot/uid_cache.bin` dieses Projekts) als `NltPack.UID_CACHE` mitgeben: Das Spiel
## kennt nur die UIDs seines eigenen Exports, beim Spieler entstehen die Dateien mit anderen (`NltPack.mount` meldet
## sie an). Format wie Godots Cache: Anzahl (32 Bit), je Eintrag ID (64 Bit), Länge (32 Bit), Pfad (UTF-8).
func _add_uid_cache(packer: PCKPacker) -> int:
	var cache := FileAccess.open("res://.godot/uid_cache.bin", FileAccess.READ)
	if cache == null:
		push_error("BuildNltPack: .godot/uid_cache.bin fehlt (erst --import)")
		return 1
	var entries: Array = []
	var count := cache.get_32()
	for i in count:
		var id := cache.get_64()
		var path := cache.get_buffer(cache.get_32()).get_string_from_utf8()
		for dir in NltPack.DIRS:
			if path.begins_with("res://" + dir):
				entries.append([id, path])
				break
	var temporary := ProjectSettings.globalize_path("user://nlt_uid_cache.bin")
	var out := FileAccess.open(temporary, FileAccess.WRITE)
	out.store_32(entries.size())
	for entry: Array in entries:
		var bytes: PackedByteArray = String(entry[1]).to_utf8_buffer()
		out.store_64(entry[0])
		out.store_32(bytes.size())
		out.store_buffer(bytes)
	out.close()
	if packer.add_file(NltPack.UID_CACHE, temporary) != OK:
		return 1
	_added += 1
	return 0
