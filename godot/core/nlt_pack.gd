class_name NltPack
extends RefCounted
## Das zweite Paket mit allem, was aus den Originaldaten entsteht (G18.11, CODE_DURCHSICHT 10.3): Das ausgelieferte
## Spiel enthält `assets/nlt/` und die Kampfszenen nicht; beim Spieler entsteht `nlt.pck` (`tools/BuildNltPack.tscn`),
## das Spiel hängt es beim Start ein (`mount`, aus `Settings` vor allen anderen Autoloads). Die Dateien erscheinen
## dann unter denselben Pfaden wie in der Entwicklung; der Spielcode ändert sich nicht.

const FILE := "nlt.pck"
## Stand der erzeugten Daten. Wer ihn erhöht, muss dafür sorgen, dass das Spiel ein älteres Paket erkennt und die Einrichtung
## wieder anbietet; der Updater weist vorher darauf hin (`Updater.needs_new_data`)
const DATA_VERSION := 1
## Ordner, deren Inhalt das Paket trägt (relativ zu res://)
const DIRS: PackedStringArray = ["assets/nlt/", "combat/fights/dsa/"]
## Ordner, deren Bilder das Spiel auch roh liest (`Image.load_from_file`: Portraitkatalog, Portraitwahl)
const RAW_DIRS: PackedStringArray = ["assets/nlt/characters/"]
## UIDs der Dateien im Paket (`tools/build_nlt_pack.gd`): beim Spieler entstehen sie mit anderen als in unserem Export
const UID_CACHE := "res://assets/nlt/uid_cache.bin"
## Eine Datei, die nur das Paket bzw. die Pipeline liefert
const PROBE := "res://assets/nlt/texts/"

## Pfad des eingehängten Pakets, leer = keins (Entwicklung: die Dateien liegen direkt im Projekt)
static var mounted_path := ""


## Wo das Paket gesucht wird: im Benutzerordner, sonst neben dem Programm
static func candidates() -> PackedStringArray:
	return PackedStringArray(["user://" + FILE, OS.get_executable_path().get_base_dir().path_join(FILE)])


## Das Paket einhängen, falls die Originaldaten nicht schon im Projekt liegen; liefert, ob sie danach da sind
static func mount() -> bool:
	if available():
		return true
	for path in candidates():
		if FileAccess.file_exists(path) and ProjectSettings.load_resource_pack(path):
			mounted_path = path
			_register_uids()
			print_verbose("NltPack: %s eingehängt" % path)
			return available()
	return false


## Liegen die erzeugten Daten vor (im Projekt oder aus dem Paket)?
static func available() -> bool:
	return DirAccess.dir_exists_absolute(PROBE)


## Die UIDs aus dem Paket anmelden (sonst findet Godot Verweise per UID nicht und nimmt mit einer Warnung den Pfad)
static func _register_uids() -> void:
	var cache := FileAccess.open(UID_CACHE, FileAccess.READ)
	if cache == null:
		return
	var count := cache.get_32()
	for i in count:
		var id := cache.get_64()
		var path := cache.get_buffer(cache.get_32()).get_string_from_utf8()
		if ResourceUID.has_id(id):
			ResourceUID.set_id(id, path)
		else:
			ResourceUID.add_id(id, path)
