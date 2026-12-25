class_name HeroFile
extends RefCounted
## Heldendateien `.d2c` (G13.1): ein Held zum Weitergeben, Sichern und Laden in der Charaktererschaffung – ein eigenes
## Format statt `.CHR`, das die Originaldateien belegen. JSON wie der Spielstand (`SaveCodec`: alle `@export`-Felder des
## Helden, Gegenstände als Pfad), dazu Kopf mit Format, Version, Name und Klasse:
##
##     {"format": "sternenschweif.hero", "version": 1, "name": "Durin", "class": 6, "complete": true, "hero": {…}}
##
## Auch halbfertige Helden lassen sich sichern; ihr Zwischenstand steht in `Hero.creation`. Eigene Portraits stehen als
## Dateiname (`Hero.portrait_source`), nie als Bilddaten.
##
## **Ordner:** `characters` neben dem Spiel, sonst `user://characters`. Dazu kommen die vorgefertigten Helden als
## schreibgeschützte Dateien (`PREMADE_DIR`, erzeugt aus den `.tres` der Pipeline, `tools/BuildPremadeHeroes.tscn`); ihre
## Namen lassen sich nicht überschreiben.

const FORMAT := "sternenschweif.hero"
const VERSION := 1
const EXTENSION := "d2c"
const USER_DIR := "user://characters"
const PORTABLE_DIR := "characters"
const PREMADE_DIR := "res://assets/nlt/characters/pre-made/d2c/"
## Felder, die zur Lage im Spiel gehören, nicht zum Helden: beim Laden zurück auf die Vorgabe
const PLACEMENT_FIELDS: PackedStringArray = ["group", "group_position", "temple", "jail_days", "npc_id"]

## Anderer Ordner (Prüfungen)
static var directory_override := ""


static func directory() -> String:
	var path := directory_override
	if path.is_empty():
		path = USER_DIR
		var portable := OS.get_executable_path().get_base_dir().path_join(PORTABLE_DIR)
		if not OS.has_feature("editor") and DirAccess.dir_exists_absolute(portable):
			path = portable
	DirAccess.make_dir_recursive_absolute(path)
	return path


## Inhalt einer Datei für `hero`
static func encode(hero: Hero) -> Dictionary:
	var data := SaveCodec.encode_object(hero)
	for field in PLACEMENT_FIELDS:
		data.erase(field)
	return {"format": FORMAT, "version": VERSION, "name": hero.character_name, "class": int(hero.hero_class),
		"complete": hero.creation.is_empty(), "hero": data}


## Ein neuer Held aus dem Inhalt einer Datei; null, wenn das Format nicht passt
static func decode(data: Dictionary) -> Hero:
	if data.get("format", "") != FORMAT or not data.get("hero") is Dictionary:
		return null
	var hero := Hero.new()
	SaveCodec.decode_into(hero, data.hero)
	for field in PLACEMENT_FIELDS:
		hero.set(field, 0)
	return hero


## Dateiname zu einem Wunschnamen (ohne Endung, als Dateiname tauglich)
static func file_name_for(wanted: String) -> String:
	var base := wanted.strip_edges().validate_filename()
	return base + "." + EXTENSION if not base.is_empty() else ""


## Gehört der Name einem vorgefertigten Helden? (Die lassen sich nicht überschreiben.)
static func is_premade_name(file_name: String) -> bool:
	var wanted := file_name.get_basename().to_lower()
	for path in premade_paths():
		if path.get_file().get_basename().to_lower() == wanted:
			return true
	return false


static func save(hero: Hero, file_name: String) -> Error:
	if file_name.is_empty() or is_premade_name(file_name):
		return ERR_INVALID_PARAMETER
	var file := FileAccess.open(directory().path_join(file_name), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(encode(hero), "\t"))
	return OK


## Held aus einer Datei (Pfad in `user://`, im Spielordner oder `res://` für die vorgefertigten); null bei Fehler
static func load_file(path: String) -> Hero:
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var hero := decode(data) if data is Dictionary else null
	if hero != null and path.begins_with(PREMADE_DIR):
		_share_purse(hero, path.get_file().get_basename())
	return hero


## Die Helden der Startgruppe tragen in ihren Dateien jeder die ganze Startkasse; einzeln geladen bringt jeder nur seinen
## Anteil mit (F156, wie im Tempel: `GameState.fill_temple_pool`)
static func _share_purse(hero: Hero, stem: String) -> void:
	var files := GameContent.active().start_hero_files()
	if stem in files:
		@warning_ignore("integer_division")
		hero.money_heller /= files.size()


static func delete(file_name: String) -> Error:
	if is_premade_name(file_name):
		return ERR_UNAUTHORIZED
	return DirAccess.remove_absolute(directory().path_join(file_name))


## Die vorgefertigten Heldendateien (keine Ressourcen, darum `DirAccess`: liegen auch im Export unverändert im Paket)
static func premade_paths() -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(PREMADE_DIR):
		for file in DirAccess.get_files_at(PREMADE_DIR):
			if file.get_extension().to_lower() == EXTENSION:
				result.append(PREMADE_DIR + file)
	result.sort()
	return result


## Alle Heldendateien: zuerst die eigenen (neueste zuerst), dann die vorgefertigten. Je Eintrag `path`, `file`, `name`,
## `class` (Hero.HeroClass), `complete`, `premade`, `modified` (Unix-Zeit, eigene); unlesbare mit `broken = true`
static func list() -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	for file in DirAccess.get_files_at(directory()):
		if file.get_extension().to_lower() == EXTENSION:
			var path := directory().path_join(file)
			var entry := _info(path)
			entry["modified"] = FileAccess.get_modified_time(path)
			own.append(entry)
	own.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.modified > b.modified)
	for path in premade_paths():
		var entry := _info(path)
		entry["premade"] = true
		own.append(entry)
	return own


static func _info(path: String) -> Dictionary:
	var entry := {"path": path, "file": path.get_file(), "premade": false, "broken": true, "name": path.get_file(),
		"class": 0, "complete": false, "modified": 0}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if data is Dictionary and data.get("format", "") == FORMAT:
		entry.merge({"broken": false, "name": str(data.get("name", "")), "class": int(data.get("class", 0)),
			"complete": bool(data.get("complete", false))}, true)
	return entry


## Die vorgefertigten Helden als `.d2c` schreiben (Pipeline, `tools/BuildPremadeHeroes.tscn`): je `.tres` aus
## `heroes_dir` eine Datei in `target_dir`; `portraits` = Heldenname (Dateistamm) → Bildnummer in CHEADS.NVF
## (`tools/daten/vorgefertigte_portraits.json`), damit die Portraitwahl das Bild kennt
static func write_premade(heroes_dir: String, target_dir: String, portraits: Dictionary) -> int:
	DirAccess.make_dir_recursive_absolute(target_dir)
	var count := 0
	for path in ResFiles.paths(heroes_dir, "tres"):
		var hero := GameState.load_hero(path)
		if hero == null:
			continue
		var stem := path.get_file().get_basename()
		if portraits.has(stem):
			hero.portrait_source = PortraitCatalog.nlt_source(int(portraits[stem]))
		hero.creation = {}
		var file := FileAccess.open(target_dir.path_join(stem + "." + EXTENSION), FileAccess.WRITE)
		if file == null:
			continue
		file.store_string(JSON.stringify(encode(hero), "\t"))
		count += 1
	return count
