class_name MusicTrack
extends Resource
## Ein Musikstück (G3.8, `docs/formate/AUDIO.md`). Die Stücke des Originals stehen als
## `audio/music/dsa/<NNN>_<NAME>.tres` im Repo (Nummer = Eintrag in FX.DAT, angelegt von
## `tools/audio_godot.py`); eigene Stücke sind weitere Ressourcen dieser Klasse.
##
## Gespielt wird die eigene Fassung (`stream_path`, z. B. eine Neukomposition der MIDI-Vorlage), sonst
## die CD-Spur des Originals (`cd`, `cd_track`, aus SONGTABL.DAT); gibt es keine von beiden, bleibt es
## still. Für dynamische Musik können weitere Spuren (`layers`) gleichzeitig mitlaufen
## (AudioStreamSynchronized, Lautstärke je Spur über `Music.set_layer_volume`); mit `bpm` und
## `beats_per_bar` wechselt `Music` auf Wunsch erst auf dem nächsten Schlag bzw. Takt.

const MUSIC_DIR := "res://audio/music/dsa/"
const CD_FORMAT := "res://assets/nlt/music/cd%d_track%02d.mp3"

## Nummer im Original (Eintrag in FX.DAT, 1–47); 0 = eigenes Stück
@export var id := 0
@export var title := ""
## Eigene Fassung; hat Vorrang vor der CD-Spur, sobald die Datei existiert
@export_file("*.mp3", "*.ogg", "*.wav") var stream_path := ""
## CD-Spur der CD-Fassung (0 = keine); `cd` 0 = auf beiden CDs, sonst nur auf CD 1 bzw. 2
@export var cd := 0
@export var cd_track := 0
## Vorlage für die Neukomposition (wird nicht eingebunden) und Zahl ihrer Stücke (STATUS und TAVERN haben 8)
@export var midi := ""
@export var midi_songs := 1
## Weitere Fassungen für die Sequenzen 1–7 einer XMI mit mehreren Stücken (Index = Sequenz, 0 bleibt leer: das ist
## `stream_path`). STATUS und TAVERN: 1/2 Flöte gut/schlecht, 3/4 Harfe gut/schlecht, 5/6 Laute gut/schlecht,
## 7 ohne Instrument (nie gespielt); `SEQUENCE_…`, `Music.play_variant`, `AUDIO.md` §1. Fehlt die Datei, bleibt das
## Stück (beim Musizieren klingt dann das Geräusch des Originals).
@export_file("*.mp3", "*.ogg", "*.wav") var variant_paths: PackedStringArray = PackedStringArray()
@export var loop := true
## Lautstärke dieses Stücks in dB (0 = wie die Datei), abgestimmt im Klangtest (`tools/SoundBoard.tscn`)
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0

@export_group("Dynamisch")
## Weitere Spuren, die synchron zur ersten laufen (z. B. Schlagzeug, Streicher), anfangs mit
## `layer_volumes_db`
@export var layers: Array[AudioStream] = []
@export var layer_volumes_db: PackedFloat32Array = PackedFloat32Array()
## Tempo und Takt für Wechsel auf Schlag bzw. Takt (0 = unbekannt, Wechsel sofort)
@export var bpm := 0.0
@export_range(1, 16) var beats_per_bar := 4

static var _by_id := {}


## Das Stück des Originals mit dieser Nummer (null = keins)
static func by_id(track_id: int) -> MusicTrack:
	if _by_id.is_empty():
		for file in ResFiles.list(MUSIC_DIR, "tres"):
			_by_id[file.get_slice("_", 0).to_int()] = load(MUSIC_DIR + file)
	return _by_id.get(track_id)


## Pfad der CD-Spur (leer = keine): MP3 aus den CD-Abbildern, sonst OGG (GOG-Ausgabe, ohne Umwandlung übernommen)
func cd_path() -> String:
	if cd_track <= 0:
		return ""
	var path := CD_FORMAT % [maxi(cd, 1), cd_track]
	if not ResourceLoader.exists(path) and ResourceLoader.exists(path.get_basename() + ".ogg"):
		return path.get_basename() + ".ogg"
	return path


## Sequenzen von STATUS und TAVERN je Instrument (Gegenstand → [gelungen, misslungen])
const INSTRUMENT_SEQUENCES := {46: [1, 2], 37: [3, 4], 95: [5, 6]}
## Stücke mit diesen Sequenzen (STATUS 5, TAVERN 6)
const INSTRUMENT_TRACKS: Array[int] = [5, 6]


## Läuft gerade ein Stück mit Instrument-Sequenzen (STATUS, TAVERN)?
static func instruments_playing() -> bool:
	return Music.current != null and Music.current.id in INSTRUMENT_TRACKS


## Sequenz des Instruments `item_index` (gelungen bzw. misslungen); 0 = kein Instrument
static func instrument_sequence(item_index: int, good: bool) -> int:
	return INSTRUMENT_SEQUENCES[item_index][0 if good else 1] if INSTRUMENT_SEQUENCES.has(item_index) else 0


## Gibt es eine eigene Fassung der Sequenz `variant`? (0 = das Stück selbst)
func has_variant(variant: int) -> bool:
	return variant == 0 or (variant < variant_paths.size() and ResourceLoader.exists(variant_paths[variant]))


## Der abspielbare Klang: eigene Fassung, sonst CD-Spur, mit den dynamischen Spuren; null = still. `variant` > 0:
## die Fassung dieser Sequenz (`variant_paths`), ohne dynamische Spuren
func make_stream(variant := 0, looping := true) -> AudioStream:
	if variant > 0:
		if not has_variant(variant):
			return null
		var other := (load(variant_paths[variant]) as AudioStream).duplicate() as AudioStream
		AudioLoop.set_looping(other, loop and looping)
		return other
	var path := stream_path if ResourceLoader.exists(stream_path) else cd_path()
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var base := (load(path) as AudioStream).duplicate() as AudioStream
	AudioLoop.set_looping(base, loop)
	if layers.is_empty():
		return base
	var synchronized := AudioStreamSynchronized.new()
	synchronized.stream_count = layers.size() + 1
	synchronized.set_sync_stream(0, base)
	for i in layers.size():
		var layer := layers[i].duplicate() as AudioStream
		AudioLoop.set_looping(layer, loop)
		synchronized.set_sync_stream(i + 1, layer)
		synchronized.set_sync_stream_volume(i + 1, layer_volumes_db[i] if i < layer_volumes_db.size() else 0.0)
	return synchronized


## Sekunden je Takt (0 = Tempo unbekannt)
func bar_length() -> float:
	return 60.0 / bpm * beats_per_bar if bpm > 0.0 else 0.0
