class_name WeatherEffects
extends Node3D
## Niederschlag in der 3D-Ansicht (G3.5e, G3.8): Regen (`Rain`) bzw. im Winter Schnee (`Snow`) als
## Partikel um die Kamera, dazu die Geräusche als Schleife auf dem Bus „Ambience“ (leichter und starker
## Regen, Schneewind) und Donner nach einem Blitz (über `Audio`). `LocationSky` setzt die Stärke nach der
## Wetterstufe (`show_weather`) und meldet Blitze (`lightning`). Aussehen, Menge und Fallgeschwindigkeit
## stehen an den Partikelknoten. Die Klänge kommen mit Datei und Lautstärke aus dem Klangkatalog
## (`SoundLibrary`, Reihen unten, `assets/eigen/audio/ambient/weather/`, `docs/formate/AUDIO.md`). Hat eine Reihe
## mehrere Varianten, kommt bei jedem neuen Einsetzen des Wetters die nächste (nicht mittendrin).

## Lautstärke einer Schleife, die gerade nicht spielt, und Dauer des Überblendens
const SILENT_DB := -60.0
const FADE := 1.5

## Reihen im Klangkatalog: Schleifen für Regen, starken Regen, Schneewind; Donner (reihum einer je Blitz)
@export var rain_sound_name := "weather_rain_light"
@export var heavy_rain_sound_name := "weather_rain_heavy"
@export var snow_sound_name := "weather_snow_wind"
@export var thunder_sound_name := "weather_thunder"
## Verzögerung des Donners nach dem Blitz in Sekunden (zufällig dazwischen)
@export var thunder_delay := Vector2(0.4, 2.5)

## Reihe je Abspieler
var _series := {}

@onready var rain: GPUParticles3D = $Rain
@onready var snow: GPUParticles3D = $Snow
@onready var rain_sound: AudioStreamPlayer = $RainSound
@onready var heavy_rain_sound: AudioStreamPlayer = $HeavyRainSound
@onready var snow_sound: AudioStreamPlayer = $SnowSound


func _ready() -> void:
	for pair in [[rain_sound, rain_sound_name], [heavy_rain_sound, heavy_rain_sound_name], [snow_sound, snow_sound_name]]:
		var player: AudioStreamPlayer = pair[0]
		_series[player] = pair[1]
		player.volume_db = SILENT_DB


## `amount` 0–1 (0 = kein Niederschlag, 0,5 Regen, 1 starker Regen), `as_snow`: Schnee statt Regen
func show_weather(amount: float, as_snow: bool) -> void:
	_set_amount(rain, 0.0 if as_snow else amount)
	_set_amount(snow, amount if as_snow else 0.0)
	_sound(rain_sound, not as_snow and amount > 0.0 and amount < 1.0)
	_sound(heavy_rain_sound, not as_snow and amount >= 1.0)
	_sound(snow_sound, as_snow and amount > 0.0)


## Ein Blitz: nach kurzer Zeit der Donner
func lightning() -> void:
	await get_tree().create_timer(randf_range(thunder_delay.x, thunder_delay.y)).timeout
	Audio.play_variant(thunder_sound_name)


## Der Kamera folgen (die Partikel selbst fallen in Weltkoordinaten)
func follow(camera: Camera3D) -> void:
	if camera != null:
		global_position = camera.global_position


static func _set_amount(particles: GPUParticles3D, amount: float) -> void:
	particles.emitting = amount > 0.0
	particles.amount_ratio = clampf(amount, 0.0, 1.0)


## Schleife ein- bzw. ausblenden
func _sound(player: AudioStreamPlayer, on: bool) -> void:
	if player.has_meta("on") and player.get_meta("on") == on:
		return
	player.set_meta("on", on)
	var volume := SILENT_DB
	if on:
		# beim Einsetzen die nächste Variante der Reihe
		var entry := Audio.next_variant(_series[player])
		if entry == null:
			return
		player.stream = entry.stream().duplicate()
		AudioLoop.set_looping(player.stream, true)
		volume = entry.play_volume_db()
		player.play()
	elif not player.playing:
		return
	var tween := create_tween()
	tween.tween_property(player, "volume_db", volume, FADE)
	if not on:
		tween.tween_callback(player.stop)
