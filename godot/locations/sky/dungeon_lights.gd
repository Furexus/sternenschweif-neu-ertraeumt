class_name DungeonLights
extends Node3D
## Modernes Licht in Dungeons (Nutzerwunsch 28.11.2026, Optionen → Bild, `Settings.dungeon_light`; kein Vorbild im
## Original): Statt der Lichttabelle nach Entfernung (`SkyState`, `docs/regeln/HIMMEL_UND_LICHT.md` §3) leuchten die
## Lichtquellen der Gruppe als 3D-Lichter an der Kamera (`PartyLight.sources`):
## - Fackel: orange, flackernd, leicht rechts unten (in der Hand);
## - Laterne: warmes Gelb, ruhiger;
## - Zauberstab (ab Stabzauber 2): kühles Weiß;
## - Flim Flam: ganz leicht bläuliches Weiß, ruhig, über den Köpfen.
## Je mehr Quellen, desto heller und weiter, aber nur mäßig (`extra_per_source`, höchstens `max_extra`); schon eine
## Quelle zeigt den Gang bis etwa `base_range`. Ohne Licht (oder mit dem Zauber Dunkelheit) ist es ganz schwarz.
## Brennen in Binge 2–4 die Fackeln am Relief (`binge2_relief_torches_burning`), erhellt ein schwaches warmes Umgebungslicht die Gänge
## (Deutung: das Original zählt dann das Licht der Gruppe nicht, die Gänge gelten als beleuchtet).
##
## `LocationSky` legt den Knoten an die Kamera und ruft `apply` in jedem Bild.

const TORCH := &"torch"
const LANTERN := &"lantern"
const STAFF := &"staff"
const FLIM_FLAM := &"flim_flam"
## Reihenfolge der Lichter (Farbe, Lage relativ zur Kamera, Flackern)
const KINDS: Array[StringName] = [TORCH, LANTERN, STAFF, FLIM_FLAM]

@export var torch_color := Color(1.0, 0.86, 0.7)
@export var lantern_color := Color(1.0, 0.92, 0.78)
@export var staff_color := Color(0.94, 0.96, 1.0)
@export var flim_flam_color := Color(0.92, 0.95, 1.0)
@export var relief_color := Color(1.0, 0.85, 0.7)
## Helligkeit und Reichweite (m, eine Kachel = 2 m) einer einzelnen Quelle
@export_range(0.0, 8.0, 0.05) var base_energy := 2.6
@export_range(2.0, 40.0, 0.5) var base_range := 14.0
@export_range(0.1, 4.0, 0.05) var attenuation := 1.5
## Je weitere Quelle so viel mehr Helligkeit und Reichweite (Anteil), höchstens `max_extra`
@export_range(0.0, 1.0, 0.01) var extra_per_source := 0.12
@export_range(0.0, 2.0, 0.01) var max_extra := 0.5
## Flackern der Fackel (Anteil der Helligkeit) und Tempo
@export_range(0.0, 0.5, 0.01) var flicker_amount := 0.14
@export_range(0.5, 20.0, 0.5) var flicker_speed := 6.0
## Laterne flackert schwächer (Anteil des Fackelflackerns)
@export_range(0.0, 1.0, 0.01) var lantern_flicker := 0.3
## Flim Flam schimmert langsam und weich (magisches Licht): Helligkeit, ein Hauch Farbe und ein leichtes Schweben
@export_range(0.0, 0.5, 0.01) var flim_flam_shimmer := 0.1
@export_range(0.05, 5.0, 0.05) var flim_flam_speed := 0.7
@export var flim_flam_shimmer_color := Color(0.85, 0.92, 1.0)
@export_range(0.0, 0.5, 0.01) var flim_flam_drift := 0.12
## Umgebungslicht in Binge 2–4, solange die Fackeln am Relief brennen
@export_range(0.0, 1.0, 0.01) var relief_ambient := 0.22

var _lights := {}
var _rest := {}
var _time := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 1.0
	_noise.seed = 1994
	var offsets := {TORCH: Vector3(0.35, -0.3, -0.2), LANTERN: Vector3(-0.3, -0.25, -0.2),
		STAFF: Vector3(-0.2, 0.2, -0.3), FLIM_FLAM: Vector3(0.0, 0.6, 0.2)}
	for kind in KINDS:
		var light := OmniLight3D.new()
		light.name = String(kind).to_pascal_case()
		light.position = offsets[kind]
		_rest[kind] = offsets[kind]
		# Fackel und Laterne in der Hand werfen weiche Schatten (Tiefe), die Lichter über den Köpfen nicht
		light.shadow_enabled = kind in [TORCH, LANTERN]
		light.shadow_blur = 2.0
		light.visible = false
		add_child(light)
		_lights[kind] = light


## Lichter nach den Quellen der Gruppe stellen (`PartyLight.sources`: Art → Anzahl); `delta` lässt die Fackel flackern
func apply(sources: Dictionary, delta: float) -> void:
	_time += delta
	var count := 0
	for kind: StringName in sources:
		count += int(sources[kind])
	var extra := minf(extra_per_source * maxi(count - 1, 0), max_extra)
	for kind in KINDS:
		var light: OmniLight3D = _lights[kind]
		var number := int(sources.get(kind, 0))
		light.visible = number > 0
		if number <= 0:
			continue
		# Alle Quellen zusammen geben `base_energy` · (1 + extra); jede Art ihren Anteil
		var energy := base_energy * (1.0 + extra) * number / count
		match kind:
			TORCH:
				energy *= 1.0 + flicker_amount * _flicker(0.0)
				light.light_color = torch_color
			LANTERN:
				energy *= 1.0 + flicker_amount * lantern_flicker * _flicker(40.0)
				light.light_color = lantern_color
			STAFF:
				light.light_color = staff_color
			FLIM_FLAM:
				var wave := _flicker_slow(80.0)
				energy *= 1.0 + flim_flam_shimmer * wave
				light.light_color = flim_flam_color.lerp(flim_flam_shimmer_color, 0.5 + 0.5 * wave)
				light.position = _rest[kind] + Vector3(_flicker_slow(120.0), _flicker_slow(160.0), 0.0) * flim_flam_drift
		light.light_energy = energy
		light.omni_range = base_range * (1.0 + extra)
		light.omni_attenuation = attenuation


## Flackern −1 … 1 (Rauschen, `offset` trennt die Quellen)
func _flicker(offset: float) -> float:
	return _noise.get_noise_1d(_time * flicker_speed + offset)


## Langsames, weiches Schwanken −1 … 1 (Flim Flam)
func _flicker_slow(offset: float) -> float:
	return clampf(_noise.get_noise_1d(_time * flim_flam_speed + offset) * 1.6, -1.0, 1.0)


## Alle Lichter aus (DSA2-Licht, Städte)
func off() -> void:
	for light: OmniLight3D in _lights.values():
		light.visible = false
