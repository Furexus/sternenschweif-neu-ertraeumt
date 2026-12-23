class_name SoundLibrary
extends Resource
## Klangkatalog (G3.8, `docs/formate/AUDIO.md`): alle Geräusche mit Name, Kategorie, Datei und Lautstärke,
## die des Originals (Nummer in FX.DAT) wie die eigenen. `audio/sounds.tres` legt `tools/audio_godot.py`
## an; danach pflegt man ihn im Klangtest (`tests/SoundBoard.tscn`) oder im Inspector.

const PATH := "res://audio/sounds.tres"

@export var entries: Array[SoundEntry] = []

static var _loaded: SoundLibrary
var _by_id := {}
var _by_name := {}


## Der Katalog des Spiels (leer, wenn es ihn noch nicht gibt)
static func get_default() -> SoundLibrary:
	if _loaded == null:
		_loaded = load(PATH) if ResourceLoader.exists(PATH) else SoundLibrary.new()
	return _loaded


func by_id(id: int) -> SoundEntry:
	if _by_id.is_empty():
		for entry in entries:
			if entry.id > 0:
				_by_id[entry.id] = entry
	return _by_id.get(id)


func by_name(sound_name: String) -> SoundEntry:
	if _by_name.is_empty():
		for entry in entries:
			_by_name[entry.name] = entry
	return _by_name.get(sound_name)


## Die Reihe `<prefix>_1`, `<prefix>_2` … (Varianten eines Klangs, z. B. starker Regen), auch ausgeschaltete
func variants(prefix: String) -> Array[SoundEntry]:
	var result: Array[SoundEntry] = []
	var n := 1
	while by_name("%s_%d" % [prefix, n]) != null:
		result.append(by_name("%s_%d" % [prefix, n]))
		n += 1
	if result.is_empty() and by_name(prefix) != null:
		result.append(by_name(prefix))
	return result


## Kategorien in der Reihenfolge ihres ersten Auftretens
func categories() -> PackedStringArray:
	var result := PackedStringArray()
	for entry in entries:
		if not entry.category in result:
			result.append(entry.category)
	return result


func save() -> Error:
	return ResourceSaver.save(self, PATH)
