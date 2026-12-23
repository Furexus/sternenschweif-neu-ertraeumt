@tool
class_name LocationSky
extends Node
## Himmel und Licht der 3D-Ansicht (G3.5b/d/e, `docs/regeln/HIMMEL_UND_LICHT.md`). Liest jedes Bild den
## Umgebungszustand (`SkyState`: Uhr, Ortsart der Karte, Wetter) und stellt danach die Kinder
## `Environment` (WorldEnvironment), `Light` und `WeatherEffects` ein. Zwei Darstellungen, umschaltbar in
## den Einstellungen (`Settings.sky_style`):
##
## - **klassisch:** wie im Original – BLUESKY als flaches, mitdrehendes Bild, Dämmerung in 16 Stufen,
##   nachts schwarz mit Sternen (`night_sky`), Dungeons schwarz. Das Licht folgt der Lichttabelle des
##   Originals: Helligkeit aus dem Wert nah, zur Ferne hin Godots Tiefennebel (Dunst bzw. Schwarz).
## - **modern:** eigener Himmel (`modern_sky.gdshader`): Farbverlauf nach Sonnenstand mit Orange und Rot in
##   der Dämmerung, Sonne, Mond, Sterne, Wolken nach Wetterstufe. Sonne bzw. Mond geben das
##   Richtungslicht, der Dunst zur Ferne hat die Farbe des Horizonts. Ab Wetterstufe 3 Regen, im Winter
##   Schnee, auf Stufe 4 Gewitter mit Blitzen. Dungeons wie klassisch.
##
## In beiden Modi kann der Palettenbegrenzer (`Settings.palette_limit`) die Farben der 3D-Ansicht auf die
## Szenenpalette des Orts beschränken (`MapLoader.palette_name`). Er ist ein Vollbild-Viereck vor der Kamera
## (`palette_limit_3d.gdshader`), das über die Tiefe den Himmel erkennt: Himmelspixel des modernen Himmels dürfen
## außer der Ortspalette Zusatzfarben nehmen (`steps`, `SkySteps`: je Wetterstufe Farben entlang des Verlaufs, der
## Wolken und von Hand, auf Wunsch gedithert; einstellbar in `SkyPreview.tscn`).
##
## Läuft auch im Editor (`@tool`, für `SkyPreview.tscn`); dort rechnet es nur, wenn jemand `apply` ruft.

## Zeilen des 3D-Fensters im Original; der klassische Himmel rechnet in diesen Pixeln
const ORIGINAL_ROWS := 134.0
## Unveränderte Farbe in der Lichttabelle; je Stufe darüber bzw. darunter 1/16 zum Schwarz bzw. Dunst
const NEUTRAL := float(SkyState.NEUTRAL_SHADE)
## Sonne: Aufgang 7 Uhr im Osten, Untergang 19 Uhr im Westen (Tag des Originals), mittags im Süden
const SUNRISE_HOUR := 7.0
const DAY_HOURS := 12.0
## Wetterstufe 0–4: Bedeckung, Dunkelheit der Wolken, Licht (Anteil), Niederschlag
const CLOUD_COVERAGE: Array[float] = [0.0, 0.3, 0.55, 0.9, 1.0]
const CLOUD_DARKNESS: Array[float] = [0.0, 0.0, 0.1, 0.45, 0.7]
const WEATHER_LIGHT: Array[float] = [1.0, 1.0, 0.92, 0.75, 0.6]
const PRECIPITATION: Array[float] = [0.0, 0.0, 0.0, 0.5, 1.0]
## Ab dieser Wetterstufe Gewitter (nicht im Winter)
const STORM_LEVEL := 4
## Namen der Wetterstufen (für Debug-Konsole und Beschreibung)
const LEVEL_NAMES: PackedStringArray = ["klar", "leicht bewölkt", "bewölkt", "Regen", "Unwetter"]  # NO_TRANSLATE (Debug)

## Debug-Konsole (`weather`): feste Werte statt der Wetterstufe, gelten für jeden Himmel, bis `clear_overrides`;
## Schlüssel `clouds`, `darkness`, `light`, `rain` (0–1), `storm`, `snow` (bool)
static var overrides := {}
const PALETTE_DIR := "res://assets/nlt/ui/palettes/"

@export var map_path: NodePath = ^"../Map"
@export var camera_path: NodePath = ^"../Player/Camera3D"
## Der Container der 3D-Ansicht; trägt den Palettenbegrenzer
@export var screen_path: NodePath = ^"../.."

@export_group("Licht")
## Umgebungs- und Richtungslicht bei unveränderter Farbe (Wert nah 16)
@export var ambient_energy := 1.0
@export var light_energy := 0.5
## Farbe des Dunsts zur Ferne hin (Stadt tagsüber)
@export var haze_color := Color(0.93, 0.84, 0.82)
## Entfernung in Metern, bei der der Fernwert der Lichttabelle erreicht ist (eine Kachel = 2 m), außer in Dungeons
@export_range(2.0, 100.0, 0.5) var shade_distance := 20.0
## Ebenso in Dungeons mit DSA2-Licht: Der Renderer nimmt je Bildspalte Tiefe / 16 als Index der Lichttabelle,
## ab Tiefe 496 die letzte Stufe – 496 / 86 ≈ 5,8 m, knapp drei Felder (die „schwarze Wand“ des Originals; Einheit der
## Tiefe als Originaleinheiten gedeutet, passt zu Bildern des Originals)
@export_range(1.0, 40.0, 0.1) var dungeon_shade_distance := 496.0 / 86.0

@export_group("Klassisch")
## Tageshimmel des Originals (`BLUESKY.RAW`, aus der Pipeline)
@export_file("*.png") var day_sky_path := "res://assets/nlt/texturen/bluesky.png"
## Sternenhimmel (ersetzt die 100 Sternpunkte des Originals), Pixel für Pixel auf den Fensterpixeln gekachelt
@export var night_sky: Texture2D = preload("res://assets/eigen/sky/starry.png")
## Weiterwandern des Tageshimmels in Pixeln des Originals je Sekunde
@export_range(0.0, 20.0, 0.1) var drift_speed := 2.0
## Sumpf tagsüber: einfarbiger Himmel, Farbe 0x9E der Sumpfpalette NATPAL = #E3E3E3 (G15.1)
@export var swamp_sky_color := Color8(0xE3, 0xE3, 0xE3)

@export_group("Modern")
## Farben des Himmels (Zenit, Horizont) bei Tag und Nacht, der Dämmerung und von Sonne und Mond
@export var day_zenith := Color(0.16, 0.32, 0.72)
@export var day_horizon := Color(0.62, 0.74, 0.9)
@export var night_zenith := Color(0.01, 0.015, 0.05)
@export var night_horizon := Color(0.04, 0.06, 0.14)
@export var dusk_horizon := Color(0.98, 0.5, 0.18)
@export var dusk_glow := Color(0.85, 0.2, 0.12)
@export var sun_color := Color(1.0, 0.95, 0.75)
@export var moon_color := Color(0.85, 0.88, 0.95)
## Licht nachts: Umgebung (Anteil am Tag) und Mondlicht
@export_range(0.0, 1.0, 0.01) var night_ambient := 0.35
@export var night_ambient_color := Color(0.55, 0.62, 0.9)
@export_range(0.0, 1.0, 0.01) var moon_energy := 0.15
## Dunst zur Ferne (Dichte am Ende von `shade_distance` · 1,5), mehr bei Regen
@export_range(0.0, 1.0, 0.01) var modern_haze := 0.3
@export_range(0.0, 1.0, 0.01) var rain_haze := 0.3

@export_group("Farbstufen")
## Zusatzfarben des modernen Himmels je Wetterstufe (mit Palettenbegrenzer); `SkyPreview.tscn` stellt sie ein
@export var steps: SkySteps = preload("res://locations/sky/sky_steps.tres")
## Palettenbegrenzer auch ohne `Settings` (Vorschau im Editor) und Palette der Vorschau
@export var preview_palette := ""

@export_group("Gewitter")
## Sekunden zwischen zwei Blitzen (zufällig dazwischen) und Dauer eines Blitzes
@export var lightning_interval := Vector2(4.0, 12.0)
@export_range(0.05, 1.0, 0.01) var lightning_duration := 0.25
## Zusätzliches Umgebungslicht beim Blitz
@export_range(0.0, 5.0, 0.1) var lightning_energy := 1.5

## Der zuletzt angewendete Zustand
var state: SkyState

var _classic := ShaderMaterial.new()
var _modern := ShaderMaterial.new()
var _classic_sky := Sky.new()
var _modern_sky := Sky.new()
var _limit := ShaderMaterial.new()
var _limit_quad: MeshInstance3D
var _drift := 0.0
var _day_texture: Texture2D
## Gewitter: Zeit bis zum nächsten Blitz, Restdauer des aktuellen
var _next_flash := 0.0
var _flash_left := 0.0
var _rng := RandomNumberGenerator.new()
## Modernes Dungeonlicht an der Kamera (angelegt beim ersten Gebrauch)
var _dungeon_lights: DungeonLights

@onready var environment: Environment = ($Environment as WorldEnvironment).environment
@onready var light: DirectionalLight3D = $Light
@onready var weather_effects: WeatherEffects = $WeatherEffects
@onready var map: MapLoader = get_node_or_null(map_path)
@onready var camera: Camera3D = get_node_or_null(camera_path)
@onready var screen: CanvasItem = get_node_or_null(screen_path)


func _ready() -> void:
	_classic.shader = preload("res://locations/sky/classic_sky.gdshader")
	if ResourceLoader.exists(day_sky_path):
		_day_texture = load(day_sky_path)
	_classic.set_shader_parameter("day_sky", _day_texture)
	_classic.set_shader_parameter("night_sky", night_sky)
	_classic.set_shader_parameter("rows", ORIGINAL_ROWS)
	_classic_sky.sky_material = _classic
	_modern.shader = preload("res://locations/sky/modern_sky.gdshader")
	_modern.set_shader_parameter("night_sky", night_sky)
	_modern_sky.sky_material = _modern
	_limit.shader = preload("res://locations/sky/palette_limit_3d.gdshader")
	_limit.render_priority = Material.RENDER_PRIORITY_MIN
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 0.0
	environment.fog_sky_affect = 0.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_next_flash = _rng.randf_range(lightning_interval.x, lightning_interval.y)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_drift += drift_speed * delta
	_flash_left = maxf(_flash_left - delta, 0.0)
	if map != null:
		apply(SkyState.now(map.sky_place(), PartyLight.for_map(map.map, GameState.active().members),
			map.shade_of_dungeon()), delta)
	weather_effects.follow(camera)


## Palettenbegrenzer an oder aus (im Spiel `Settings.palette_limit`, ohne Karte – Vorschau – `preview_palette`)
func _limit_wanted() -> bool:
	if Engine.is_editor_hint() or map == null:
		return not preview_palette.is_empty()
	return Settings.palette_limit


## Modernes Dungeonlicht für diesen Zustand? (Palettenbegrenzer wie eingestellt – mit ihm bleiben die Fugen der Wände
## dunkel, Nutzerwunsch 28.11.2026)
func _modern_dungeon(sky_state: SkyState) -> bool:
	return sky_state != null and sky_state.place == SkyState.Place.DUNGEON and not Engine.is_editor_hint() \
		and Settings.dungeon_light == Settings.DungeonLight.MODERN and camera != null


## Himmel und Licht nach `sky_state` einstellen (Prüfszenen rufen das mit festen Zuständen);
## `delta` lässt das Gewitter weiterlaufen
func apply(sky_state: SkyState, delta := 0.0) -> void:
	state = sky_state
	_apply_palette()
	var style_modern := Engine.is_editor_hint() or Settings.sky_style == Settings.SkyStyle.MODERN
	var modern := style_modern and sky_state.place != SkyState.Place.DUNGEON
	var modern_materials := _modern_dungeon(sky_state)
	if modern_materials != MapLoader.modern_materials and map != null:
		MapLoader.set_modern_materials(map.get_parent(), modern_materials)
	if not Engine.is_editor_hint() and Settings.hd_textures != MapLoader.large_textures and map != null:
		MapLoader.set_large_textures(map.get_parent(), Settings.hd_textures)
	if modern_materials:
		_apply_classic(sky_state)
		_apply_dungeon_lights(delta)
		return
	_set_dungeon_effects(false)
	if _dungeon_lights != null:
		_dungeon_lights.off()
	if not modern:
		if not Engine.is_editor_hint():
			weather_effects.show_weather(0.0, false)
		_apply_light(sky_state.shade_near, sky_state.shade_far)
		_apply_classic(sky_state)
		return
	_apply_modern(sky_state, _storm(sky_state, delta))


## Helligkeit des Tageshimmels im klassischen Modus: in der Dämmerung je Stufe 1/16 dunkler, nachts aus
static func day_amount(sky_state: SkyState) -> float:
	if not sky_state.daylight:
		return 0.0
	return 1.0 - sky_state.twilight / 16.0 if sky_state.twilight >= 0 else 1.0


## Richtung zur Sonne nach der Uhrzeit (Godot: Norden −Z, Osten +X); nachts unter dem Horizont
static func sun_direction(ticks: int) -> Vector3:
	var hours := float(ticks) / SkyState.TICKS_PER_HOUR
	var angle := (hours - SUNRISE_HOUR) / DAY_HOURS * PI
	return Vector3(cos(angle), sin(angle) * 0.85, sin(angle) * 0.55).normalized()


## Palettenbegrenzer: Vollbild-Viereck vor der Kamera (wird beim ersten Mal angelegt)
func _apply_palette() -> void:
	if camera == null:
		return
	var palette := map.palette_name() if map != null else preview_palette
	var path := PALETTE_DIR + palette + "_lut.png"
	var wanted := _limit_wanted() and ResourceLoader.exists(path)
	if _limit_quad == null and wanted:
		_limit_quad = MeshInstance3D.new()
		_limit_quad.name = "PaletteLimit"
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_limit_quad.mesh = quad
		_limit_quad.extra_cull_margin = 16384.0
		_limit_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_limit_quad.material_override = _limit
		camera.add_child(_limit_quad)
		_limit_quad.position = Vector3(0, 0, -1)
	if _limit_quad != null:
		_limit_quad.visible = wanted
	if screen != null:
		screen.material = null
	if wanted and _limit.get_meta("lut", "") != path:
		_limit.set_shader_parameter("lut", load(path))
		_limit.set_meta("lut", path)


func _apply_light(near: int, far: int) -> void:
	light.light_color = Color.WHITE
	light.rotation_degrees = Vector3(-50, -30, 0)
	environment.ambient_light_color = Color.WHITE
	var brightness := _linear(1.0 - (near - NEUTRAL) / NEUTRAL)
	environment.ambient_light_energy = ambient_energy * brightness
	light.light_energy = light_energy * brightness
	var amount := 0.0
	if far < NEUTRAL:
		environment.fog_light_color = haze_color
		amount = (NEUTRAL - far) / NEUTRAL
	elif far > NEUTRAL:
		# Schwarz: was die Helligkeit nah schon abzieht, braucht der Nebel nicht mehr
		environment.fog_light_color = Color.BLACK
		amount = clampf(1.0 - _linear(1.0 - (far - NEUTRAL) / NEUTRAL) / maxf(brightness, 0.0001), 0.0, 1.0)
	environment.fog_enabled = amount > 0.0
	environment.fog_density = amount
	environment.fog_depth_begin = 0.0
	environment.fog_depth_end = dungeon_shade_distance if state != null and state.place == SkyState.Place.DUNGEON \
		else shade_distance


## Effekte des modernen Dungeonlichts: Umgebungsverdeckung in Ecken und Fugen (SSAO), ein leichtes Glühen heller
## Stellen, ein Hauch schwarzen Dunsts zur Ferne – das Licht läuft weich aus statt an einer festen Grenze
func _set_dungeon_effects(on: bool) -> void:
	environment.ssao_enabled = on
	environment.glow_enabled = on
	if not on:
		return
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 2.0
	environment.ssao_power = 1.5
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.fog_enabled = true
	environment.fog_light_color = Color.BLACK
	environment.fog_density = 0.85
	environment.fog_depth_begin = 4.0
	environment.fog_depth_end = _dungeon_lights.base_range * 1.6 if _dungeon_lights != null else 20.0


## Abdunklung der Lichttabelle als Lichtstärke: Das Original verringert die Palettenwerte (Bildschirmhelligkeit), Godot
## rechnet Licht linear – ein Viertel der Bildschirmhelligkeit ist linear etwa 0,25^2,2 (28.11.2026; vorher wirkte die
## dunkelste Stufe noch halb hell). Aufhellung über 1 (Dunst, Flim Flam) bleibt linear.
static func _linear(value: float) -> float:
	return pow(maxf(value, 0.0), 2.2) if value < 1.0 else value


## Modernes Dungeonlicht: nur die Lichter der Gruppe (`DungeonLights`), kein Umgebungs- und Richtungslicht, kein
## Nebel – ohne Licht ganz schwarz; in Binge 2–4 mit brennenden Relieffackeln ein schwaches warmes Umgebungslicht
func _apply_dungeon_lights(delta: float) -> void:
	if _dungeon_lights == null:
		_dungeon_lights = DungeonLights.new()
		_dungeon_lights.name = "DungeonLights"
		camera.add_child(_dungeon_lights)
	var members: Array = GameState.active().members if GameState.active() != null else []
	_dungeon_lights.apply(PartyLight.sources(members), delta)
	light.light_energy = 0.0
	_set_dungeon_effects(true)
	var relief := map != null and PartyLight.relief_burning(map.map)
	environment.ambient_light_color = _dungeon_lights.relief_color
	environment.ambient_light_energy = _dungeon_lights.relief_ambient if relief else 0.0


func _apply_classic(sky_state: SkyState) -> void:
	if sky_state.place == SkyState.Place.DUNGEON or (sky_state.place == SkyState.Place.SWAMP and sky_state.daylight):
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = swamp_sky_color if sky_state.place == SkyState.Place.SWAMP else Color.BLACK
		return
	environment.background_mode = Environment.BG_SKY
	environment.sky = _classic_sky
	var fov := deg_to_rad(camera.fov if camera != null else 70.0)
	_classic.set_shader_parameter("columns_per_radian", _columns_per_radian(ORIGINAL_ROWS, fov, _day_texture))
	_set_star_parameters(_classic)
	# starr um ganze Fensterpixel verschieben (keine Schlieren, siehe classic_sky.gdshader)
	var size := _view_size()
	var scale := size.y / ORIGINAL_ROWS
	var yaw := camera.global_rotation.y if camera != null else 0.0
	_classic.set_shader_parameter("view_size", size)
	_classic.set_shader_parameter("shift_pixels", roundf((_drift - yaw * _columns_per_radian(ORIGINAL_ROWS, fov,
		_day_texture)) * scale))
	_classic.set_shader_parameter("drift", _drift)
	_limit.set_shader_parameter("extra_count", 0)
	_classic.set_shader_parameter("day_amount", day_amount(sky_state) if sky_state.place == SkyState.Place.CITY else 0.0)
	_classic.set_shader_parameter("dither", sky_state.twilight == SkyState.TWILIGHT_LAST)
	_classic.set_shader_parameter("stars_amount", 1.0 if sky_state.stars else 0.0)


func _apply_modern(sky_state: SkyState, flash: float) -> void:
	var sun := sun_direction(sky_state.ticks)
	var day := smoothstep(-0.12, 0.12, sun.y)
	var dusk := 1.0 - smoothstep(0.0, 0.3, absf(sun.y + 0.03))
	var weather := values(sky_state.weather_level, sky_state.winter)
	environment.background_mode = Environment.BG_SKY
	environment.sky = _modern_sky
	for parameter: String in ["day_zenith", "day_horizon", "night_zenith", "night_horizon", "dusk_horizon",
			"dusk_glow", "sun_color", "moon_color"]:
		_modern.set_shader_parameter(parameter, get(parameter))
	_modern.set_shader_parameter("sun_direction", sun)
	_modern.set_shader_parameter("moon_direction", -sun)
	_modern.set_shader_parameter("day", day)
	_modern.set_shader_parameter("dusk", dusk)
	_modern.set_shader_parameter("cloud_coverage", weather.clouds)
	_modern.set_shader_parameter("cloud_darkness", weather.darkness)
	_modern.set_shader_parameter("flash", flash)
	_set_star_parameters(_modern)
	# gerader Verlauf; Zusatzfarben des Himmels für den Begrenzer
	var fov := deg_to_rad(camera.fov if camera != null else 70.0)
	_modern.set_shader_parameter("top_height", sin(fov * 0.5))
	_modern.set_shader_parameter("horizon_v", 0.5)
	var extras := extra_colors(clampi(sky_state.weather_level, 0, SkySteps.LEVELS - 1), day, dusk, weather)
	var padded := extras.duplicate()
	padded.resize(SkySteps.MAX_COLORS)
	_limit.set_shader_parameter("extra_colors", padded)
	_limit.set_shader_parameter("extra_count", extras.size())
	_limit.set_shader_parameter("dither", steps != null and steps.dithered(sky_state.weather_level))
	# Licht: Sonne bzw. Mond, Umgebung nach Tageszeit und Wetter, Dunst in der Farbe des Horizonts
	var weather_light: float = weather.light
	var horizon := night_horizon.lerp(day_horizon, day).lerp(dusk_horizon, dusk * 0.6)
	var body := sun if sun.y > 0.0 else -sun
	light.look_at_from_position(Vector3.ZERO, -body, Vector3.UP if absf(body.y) < 0.99 else Vector3.FORWARD)
	light.light_color = moon_color.lerp(sun_color.lerp(dusk_horizon, dusk), day)
	light.light_energy = lerpf(moon_energy, light_energy * 1.2, day) * weather_light * (1.0 - weather.clouds * 0.5)
	environment.ambient_light_color = night_ambient_color.lerp(Color.WHITE.lerp(dusk_horizon, dusk * 0.35), day)
	environment.ambient_light_energy = ambient_energy * lerpf(night_ambient, 1.0, day) * weather_light \
		+ lightning_energy * flash
	environment.fog_enabled = true
	environment.fog_light_color = horizon * lerpf(1.0, 0.6, weather.darkness)
	environment.fog_density = clampf(modern_haze + rain_haze * weather.rain, 0.0, 1.0)
	environment.fog_depth_end = shade_distance * 1.5
	if not Engine.is_editor_hint():
		weather_effects.show_weather(weather.rain, weather.snow)


## Zusatzfarben des Himmels (sRGB, als Vector3 für den Begrenzer) für Wetterstufe `level` bei `day`/`dusk` und
## den Wetterwerten: gleichmäßig entlang des Verlaufs Horizont → Zenit (in der Dämmerung zusätzlich zur Sonne hin
## getönt), zwischen Wolkenschatten und -licht, dazu die von Hand eingetragenen – so, wie `modern_sky.gdshader` sie
## mischt (linear, dann sRGB)
func extra_colors(level: int, day: float, dusk: float, weather: Dictionary) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if steps == null:
		return result
	var coverage: float = weather.clouds
	var darkness: float = weather.darkness
	var top := sin(deg_to_rad(camera.fov if camera != null else 70.0) * 0.5)
	var overcast := func(c: Color) -> Color:
		var grey := Color(c.r * (1.0 - darkness) * 0.8, c.g * (1.0 - darkness) * 0.82, c.b * (1.0 - darkness) * 0.86)
		return c.lerp(grey, coverage * 0.5)
	var count := steps.gradient(level)
	for i in count:
		var height := top * (float(i) / maxf(count - 1, 1))
		var day_color := _lin(day_horizon).lerp(_lin(day_zenith), pow(height, 0.6))
		var night_color := _lin(night_horizon).lerp(_lin(night_zenith), pow(height, 0.5))
		var color: Color = night_color.lerp(day_color, day)
		result.append(_srgb(overcast.call(color)))
		if dusk > 0.05:
			var low := 1.0 - smoothstep(0.0, 0.45, height)
			result.append(_srgb(overcast.call(color.lerp(_lin(dusk_horizon), dusk * low))))
	var clouds := steps.clouds(level)
	if clouds > 0 and coverage > 0.0:
		var lit := (_lin(night_horizon) * 2.0).lerp(_lin(Color.WHITE).lerp(_lin(dusk_horizon), dusk * 0.8), day)
		var shadow := _lin(night_zenith).lerp(_lin(Color(0.45, 0.48, 0.55)) * Color.WHITE.lerp(_lin(dusk_glow) * 1.4,
			dusk * 0.5), day)
		for i in clouds:
			var cloud := shadow.lerp(lit, float(i) / maxf(clouds - 1, 1)) * (1.0 - darkness * 0.8)
			result.append(_srgb(overcast.call(cloud)))
	for color in steps.manual(level):
		result.append(Vector3(color.r, color.g, color.b))
	return result.slice(0, SkySteps.MAX_COLORS)


static func _lin(c: Color) -> Color:
	return c.srgb_to_linear()


static func _srgb(c: Color) -> Vector3:
	var s := Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0)).linear_to_srgb()
	return Vector3(s.r, s.g, s.b)


## Wie der moderne Himmel eine Wetterstufe darstellt: Bewölkung, Wolkendunkelheit, Licht (Anteil),
## Niederschlag (0–1), Gewitter, Schnee statt Regen; mit den Werten der Debug-Konsole (`overrides`)
static func values(level: int, winter: bool) -> Dictionary:
	level = clampi(level, 0, CLOUD_COVERAGE.size() - 1)
	var result := {"clouds": CLOUD_COVERAGE[level], "darkness": CLOUD_DARKNESS[level], "light": WEATHER_LIGHT[level],
		"rain": PRECIPITATION[level], "storm": level >= STORM_LEVEL and not winter, "snow": winter}
	result.merge(overrides, true)
	return result


## Beschreibung der Darstellung einer Wetterstufe im modernen Himmel (Debug-Konsole)
static func describe(level: int, winter: bool) -> String:
	var weather := values(level, winter)
	var parts := PackedStringArray(["Wolken %d %%" % roundi(weather.clouds * 100.0)])
	if weather.darkness > 0.0:
		parts.append("Wolken %d %% dunkler" % roundi(weather.darkness * 100.0))
	parts.append("Licht %d %%" % roundi(weather.light * 100.0))
	if weather.rain > 0.0:
		parts.append("%s %d %% mit Dunst" % ["Schnee" if weather.snow else "Regen", roundi(weather.rain * 100.0)])  # NO_TRANSLATE
	if weather.storm:
		parts.append("Gewitter mit Blitzen und Donner")  # NO_TRANSLATE
	return ", ".join(parts)


## Gewitter (Wetterstufe 4, nicht im Winter): in zufälligen Abständen ein Blitz; liefert dessen Helligkeit
## 0–1 (zweimal aufflackernd)
func _storm(sky_state: SkyState, delta: float) -> float:
	if not values(sky_state.weather_level, sky_state.winter).storm:
		_flash_left = 0.0
		return 0.0
	_next_flash -= delta
	if _next_flash <= 0.0:
		_flash_left = lightning_duration
		_next_flash = _rng.randf_range(lightning_interval.x, lightning_interval.y)
		if not Engine.is_editor_hint():
			weather_effects.lightning()
	if _flash_left <= 0.0:
		return 0.0
	var t := 1.0 - _flash_left / lightning_duration
	return maxf(1.0 - t * 2.5, 0.0) + 0.7 * maxf(1.0 - absf(t - 0.6) * 6.0, 0.0)


## Größe der 3D-Ansicht in Pixeln
func _view_size() -> Vector2:
	return get_viewport().get_visible_rect().size


## Sterne beider Himmel: flach in Fensterpixeln, Versatz nach Blickwinkel
func _set_star_parameters(material: ShaderMaterial) -> void:
	var fov := deg_to_rad(camera.fov if camera != null else 70.0)
	var size := _view_size()
	material.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	material.set_shader_parameter("yaw", camera.global_rotation.y if camera != null else 0.0)
	material.set_shader_parameter("star_rows", size.y)
	material.set_shader_parameter("star_columns_per_radian", _columns_per_radian(size.y, fov, night_sky))


## Pixeldichte eines Himmelsbilds wie die der Szene (`rows` Pixel über den senkrechten Blickwinkel
## `fov`), gerundet, damit eine volle Drehung eine ganze Zahl von Bildbreiten ist (keine Naht hinten)
static func _columns_per_radian(rows: float, fov: float, texture: Texture2D) -> float:
	var width := float(texture.get_width()) if texture != null else 208.0
	var turns := maxf(1.0, roundf(TAU * rows / fov / width))
	return turns * width / TAU
