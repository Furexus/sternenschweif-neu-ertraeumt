class_name LocalizedTextures
extends RefCounted
## Bilder mit Text je Sprache (G17, LOKALISIERUNG.md 5k). Eine Variante liegt unter `<Wurzel>/lang/<sprache>/` mit
## demselben Pfad wie das Bild, das sie ersetzt:
##
##   res://assets/nlt/lang/en/ui/game_over/death.png   ersetzt   res://assets/nlt/ui/game_over/death.png
##   res://assets/eigen/lang/en/ui/character_screen/weapon_filler.png   ersetzt   …/eigen/ui/character_screen/…
##
## Die Originalvarianten schreibt `tools/bilder_sprachen.py` (nur Bilder, die sich in der anderen Fassung
## unterscheiden), eigene Varianten liegen im Repo. `apply()` lädt beim Start und nach jedem Sprachwechsel in jede
## betroffene Textur die Bilddaten der passenden Sprache (CompressedTexture2D.load), an Ort und Stelle: Szenen,
## Ressourcen und Code, die das Bild über seinen Pfad laden, zeigen so ohne eigene Anpassung die richtige Fassung.
## Die Texturen bleiben dafür geladen (`_textures`), sonst lüde ein späteres `load()` wieder die Vorgabe.

const ROOTS: Array[String] = ["res://assets/nlt/", "res://assets/eigen/"]
const LANG_DIR := "lang/"

## Originalpfad -> {Sprache: Pfad der Variante}
static var _variants := {}
## Originalpfad -> geladene Textur (hält sie im Cache)
static var _textures := {}
static var _scanned := false
static var _applied := ""


## Varianten der aktuellen Sprache einsetzen bzw. zur Vorgabe zurückkehren
static func apply() -> void:
	_scan()
	var lang := TranslationServer.get_locale().get_slice("_", 0)
	if lang == _applied:
		return
	_applied = lang
	for original: String in _variants:
		var texture := _texture(original)
		if texture == null:
			continue
		var source: String = _variants[original].get(lang, original)
		var imported := _imported_path(source)
		if imported.is_empty() or texture.load(imported) != OK:
			push_warning("LocalizedTextures: %s lässt sich nicht laden" % source)


## Gibt es für `path` eine Variante (Prüfungen)?
static func has_variant(path: String, lang: String) -> bool:
	_scan()
	return _variants.get(path, {}).has(lang)


static func _texture(original: String) -> CompressedTexture2D:
	if not _textures.has(original):
		var resource: Resource = load(original) if ResourceLoader.exists(original) else null
		_textures[original] = resource if resource is CompressedTexture2D else null
	return _textures[original]


## Pfad der importierten Bilddaten (`.ctex`) aus der `.import`-Datei; auch im exportierten Spiel vorhanden
static func _imported_path(path: String) -> String:
	var config := ConfigFile.new()
	if config.load(path + ".import") != OK:
		return ""
	return str(config.get_value("remap", "path", ""))


static func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	for root in ROOTS:
		var base := root + LANG_DIR
		if not DirAccess.dir_exists_absolute(base):
			continue
		for lang in DirAccess.get_directories_at(base):
			_collect(base + lang + "/", root, lang)


## Alle Bilder unter `dir` (rekursiv; im exportierten Spiel stehen nur die `.import`-Dateien im Paket)
static func _collect(dir: String, original_dir: String, lang: String) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_collect(dir + sub + "/", original_dir + sub + "/", lang)
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".png.import"):
			continue
		var name := file.trim_suffix(".import")
		var original := original_dir + name
		if ResourceLoader.exists(original):
			if not _variants.has(original):
				_variants[original] = {}
			_variants[original][lang] = dir + name
