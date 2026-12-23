class_name SoundEntry
extends Resource
## Ein Klang im Klangkatalog (`SoundLibrary`, `docs/formate/AUDIO.md`): Name, Kategorie, Datei und die
## Lautstärke, mit der er gespielt wird. Die Lautstärke stimmt man im Klangtest
## (`tests/SoundBoard.tscn`) ab; sie gilt überall, wo der Klang läuft.

## Nummer in FX.DAT (0 = eigener Klang)
@export var id := 0
## Sprechender Name: Bereich und Zweck (hero_hurt_male, fight_dog_hit, weather_rain_light …)
@export var name := ""
## Gruppe im Klangtest (Held, Kampf, Zauber, Erkundung, Ereignisse, Reise, Taverne, Oberfläche, Wetter,
## Schritte, Unbekannt)
@export var category := ""
@export_file("*.wav", "*.ogg", "*.mp3") var path := ""
## Lautstärke dieses Klangs in dB (0 = wie die Datei)
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0
## Bus: „SFX“ (Geräusche) bzw. „Ambience“ (Umgebungsgeräusche, eigener Regler im Optionsbildschirm)
@export var bus := &"SFX"

var _stream: AudioStream


## Klang des Originals (Nummer in FX.DAT) statt eines eigenen (Voreinstellung „Nur DSA2-Sounds“)
func is_original() -> bool:
	return id > 0


## Im erweiterten Tonmenü eingeschaltet (`Settings.sounds_off`)?
func is_enabled() -> bool:
	return not name in Settings.sounds_off


## Pegel des Spielers 0–1,5 (1 = 100 %, `Settings.sound_levels`)
func level() -> float:
	return float(Settings.sound_levels.get(name, 100)) / 100.0


## Lautstärke beim Abspielen: die des Katalogs und der Pegel des Spielers
func play_volume_db() -> float:
	return volume_db + linear_to_db(maxf(level(), 0.0001))


func is_ambience() -> bool:
	return bus == &"Ambience"


## Die Datei (null = fehlt, z. B. vor dem Export)
func stream() -> AudioStream:
	if _stream == null and ResourceLoader.exists(path):
		_stream = load(path)
	return _stream
