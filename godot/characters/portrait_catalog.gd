class_name PortraitCatalog
extends RefCounted
## Heldenportraits (G13.1): die Bilder des Originals und eigene Bilder des Spielers.
##
## **Original** (`tools/erschaffung_godot.py`): CHEADS.NVF/CHEADS2.NVF als `heads/NNN.png` und `NNN_wounded.png`,
## groß (eigene Grafik) `assets/eigen/portraits/neutral/NNN.png` und
## `assets/eigen/portraits/wounded/NNN.png`. Welche Nummern zu welcher Klasse und welchem
## Geschlecht gehören, steht in zwei Tabellen des Originals, die die Portraitwahl der Erschaffung liest:
## erstes männliches Bild je Bildgruppe und erstes weibliches; das letzte weibliche ist eins
## vor dem ersten männlichen der nächsten Gruppe. Bildgruppe = Klasse, die drei Elfen teilen sich Gruppe 10. Die Bilder
## 123–134 gehören keiner Klasse (Totenschädel 123, Gast-NPCs, Verwandlungen).
##
## **Eigene Bilder** (*.png, *.jpg) liegen im Ordner `portraits` (neben dem Spiel, sonst `user://portraits`). Eine Datei
## mit der Endung `_bruised` vor dem Punkt ist das Bild für den angeschlagenen Zustand zur gleichnamigen Datei ohne
## Endung; fehlt es, gilt das normale Bild auch angeschlagen.
##
## Ein Held merkt sich seine Bilder als Quelle (`Hero.portrait_source`, `portrait_wounded_source`): `nlt:NNN` bzw.
## `custom:<Datei>`. Daraus setzt `apply` die Texturen; so stehen eigene Bilder als Dateiname im Spielstand und in
## `.d2c`-Dateien, nie als Bilddaten.

const HEADS := "res://assets/nlt/characters/heads/%03d.png"
const HEADS_WOUNDED := "res://assets/nlt/characters/heads/%03d_wounded.png"
const HEADS_LARGE := "res://assets/eigen/portraits/neutral/%03d.png"
const HEADS_LARGE_WOUNDED := "res://assets/eigen/portraits/wounded/%03d.png"
const CLASS_PICTURES := "res://assets/nlt/characters/classes/%02d.png"
const SKULL := 123
const NLT_PREFIX := "nlt:"
const CUSTOM_PREFIX := "custom:"
const BRUISED_SUFFIX := "_bruised"
const EXTENSIONS: PackedStringArray = ["png", "jpg", "jpeg"]
const USER_DIR := "user://portraits"
const PORTABLE_DIR := "portraits"

## Erstes männliches bzw. weibliches Bild (Index = Bildgruppe 0–10; 0 = keine Klasse); Ende der letzten Gruppe = `SKULL`
const MALE_FIRST: Array[int] = [0, 0, 12, 24, 36, 48, 60, 72, 83, 95, 107]
const FEMALE_FIRST: Array[int] = [0, 6, 18, 30, 42, 54, 68, 74, 91, 101, 115]
const ELF_GROUP := 10

## Anderer Ordner für eigene Bilder (Prüfungen)
static var directory_override := ""
static var _custom_cache := {}


## Bildgruppe einer Klasse (die drei Elfen teilen sich eine)
static func group(hero_class: int) -> int:
	return clampi(hero_class, 0, ELF_GROUP)


## Die Bildnummern einer Klasse für ein Geschlecht (divers: beide)
static func heads(hero_class: int, gender: Hero.Gender) -> Array[int]:
	var result: Array[int] = []
	var g := group(hero_class)
	if g == 0:
		return result
	if gender != Hero.Gender.FEMALE:
		for i in range(MALE_FIRST[g], FEMALE_FIRST[g]):
			result.append(i)
	if gender != Hero.Gender.MALE:
		var end := MALE_FIRST[g + 1] if g + 1 < MALE_FIRST.size() else SKULL
		for i in range(FEMALE_FIRST[g], end):
			result.append(i)
	return result


## Alle Bildnummern, die zu einer Klasse gehören
static func all_heads() -> Array[int]:
	var result: Array[int] = []
	for i in SKULL:
		result.append(i)
	return result


## Klasse (Bildgruppe; Elfen = 10) und Geschlecht eines Originalbilds; Klasse 0 außerhalb der Tabellen
static func class_of(index: int) -> int:
	for g in range(MALE_FIRST.size() - 1, 0, -1):
		if index >= MALE_FIRST[g] and index < SKULL:
			return g
	return 0


static func gender_of(index: int) -> Hero.Gender:
	var g := class_of(index)
	return Hero.Gender.FEMALE if g > 0 and index >= FEMALE_FIRST[g] else Hero.Gender.MALE


## Ganzkörperbild der Klasse (0 = noch keine Klasse)
static func class_picture(hero_class: int) -> Texture2D:
	var path := CLASS_PICTURES % clampi(hero_class, 0, 12)
	return load(path) if ResourceLoader.exists(path) else null


## --- Quellen -------------------------------------------------------------------------------------

static func nlt_source(index: int) -> String:
	return NLT_PREFIX + "%03d" % index


static func custom_source(file_name: String) -> String:
	return CUSTOM_PREFIX + file_name


static func is_custom(source: String) -> bool:
	return source.begins_with(CUSTOM_PREFIX)


## Bildnummer einer Originalquelle, -1 sonst
static func nlt_index(source: String) -> int:
	return source.trim_prefix(NLT_PREFIX).to_int() if source.begins_with(NLT_PREFIX) else -1


## Textur einer Quelle: normal bzw. angeschlagen (`wounded`), klein bzw. groß (`large`, nur Original)
static func texture(source: String, wounded := false, large := false) -> Texture2D:
	if source.begins_with(NLT_PREFIX):
		var index := nlt_index(source)
		var path := (HEADS_LARGE_WOUNDED if wounded else HEADS_LARGE) if large else (HEADS_WOUNDED if wounded else HEADS)
		path = path % index
		return load(path) if ResourceLoader.exists(path) else null
	if is_custom(source):
		return custom_texture(source.trim_prefix(CUSTOM_PREFIX)) if not large else null
	return null


## Das Standardbild „angeschlagen“ zu einer Quelle: beim Original dieselbe Nummer aus CHEADS2, bei eigenen Bildern die
## `_bruised`-Datei, sonst das Bild selbst
static func default_wounded(source: String) -> String:
	if is_custom(source):
		var file := source.trim_prefix(CUSTOM_PREFIX)
		var bruised := bruised_name(file)
		return custom_source(bruised) if FileAccess.file_exists(directory().path_join(bruised)) else source
	return source


## Texturen eines Helden aus seinen Quellen setzen (Original: normal, angeschlagen, beide auch groß; Totenbild
## immer). Ein eigenes Bild hat kein großes.
static func apply(hero: Hero) -> void:
	if hero.portrait_source.is_empty():
		return
	hero.portrait = texture(hero.portrait_source)
	hero.portrait_large = texture(hero.portrait_source, false, true)
	var wounded := hero.portrait_wounded_source
	if wounded.is_empty():
		wounded = default_wounded(hero.portrait_source)
	var wounded_texture := texture(wounded, wounded.begins_with(NLT_PREFIX))
	hero.portrait_wounded = wounded_texture if wounded_texture != null else hero.portrait
	hero.portrait_wounded_large = texture(wounded, true, true) if wounded.begins_with(NLT_PREFIX) else null
	if hero.portrait_dead == null:
		hero.portrait_dead = texture(nlt_source(SKULL))


## --- Eigene Bilder -------------------------------------------------------------------------------

## Ordner der eigenen Bilder (wird bei Bedarf angelegt)
static func directory() -> String:
	var path := directory_override
	if path.is_empty():
		path = USER_DIR
		var portable := OS.get_executable_path().get_base_dir().path_join(PORTABLE_DIR)
		if not OS.has_feature("editor") and DirAccess.dir_exists_absolute(portable):
			path = portable
	DirAccess.make_dir_recursive_absolute(path)
	return path


static func bruised_name(file_name: String) -> String:
	return file_name.get_basename() + BRUISED_SUFFIX + "." + file_name.get_extension()


static func is_bruised(file_name: String) -> bool:
	return file_name.get_basename().ends_with(BRUISED_SUFFIX)


## Eigene Bilder im Ordner: die normalen (ohne `_bruised`) bzw. mit `bruised = true` nur die angeschlagenen
static func custom_files(bruised := false) -> PackedStringArray:
	var result := PackedStringArray()
	for file in DirAccess.get_files_at(directory()):
		if file.get_extension().to_lower() in EXTENSIONS and is_bruised(file) == bruised:
			result.append(file)
	result.sort()
	return result


## Ein eigenes Bild laden (ohne Cache des Ressourcenladers; Bilder aus `user://` sind nur Daten)
static func custom_texture(file_name: String) -> Texture2D:
	if file_name.is_empty() or file_name.contains("/") or file_name.contains("\\"):
		return null
	var path := directory().path_join(file_name)
	if _custom_cache.has(path):
		return _custom_cache[path]
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	var result := ImageTexture.create_from_image(image)
	_custom_cache[path] = result
	return result


## Eine Bilddatei in den Ordner übernehmen; liefert den Dateinamen dort ("" bei Fehler). `bruised_for`: als
## angeschlagenes Bild zu dieser Datei (Name mit `_bruised`). Ein vorhandener Name bekommt eine Nummer.
static func import_file(path: String, bruised_for := "") -> String:
	var extension := path.get_extension().to_lower()
	if not extension in EXTENSIONS:
		return ""
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return ""
	var base := bruised_name(bruised_for).get_basename() if not bruised_for.is_empty() \
		else path.get_file().get_basename().validate_filename()
	if bruised_for.is_empty() and base.ends_with(BRUISED_SUFFIX):
		base = base.trim_suffix(BRUISED_SUFFIX)
	var file_name := base + "." + extension
	var number := 2
	while bruised_for.is_empty() and FileAccess.file_exists(directory().path_join(file_name)):
		file_name = "%s_%d.%s" % [base, number, extension]
		number += 1
	if DirAccess.copy_absolute(path, directory().path_join(file_name)) != OK:
		return ""
	_custom_cache.erase(directory().path_join(file_name))
	return file_name


## Ein eigenes Bild löschen, mit seinem angeschlagenen Bild
static func delete_custom(file_name: String) -> void:
	for name in [file_name, bruised_name(file_name)]:
		var path := directory().path_join(name)
		_custom_cache.erase(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
