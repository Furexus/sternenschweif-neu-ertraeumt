extends Node
## Himmel, Licht, Wetter und Zeitanzeige (G3.5a–e, `docs/regeln/HIMMEL_UND_LICHT.md`): `SkyState` zu festen
## Uhrzeiten und Ortsarten, Zeitanzeige (Bild, Sonnenstand), dazu Bilder der Erkundung zu mehreren
## Tageszeiten und Wetterlagen klassisch und modern nach screens/sky_*.png, Klick auf die Zeitanzeige. Braucht echtes Rendering:
##
##     Godot --path godot res://tests/CheckSky.tscn

const NEEDS_RENDERING := true
const OUTPUT := "res://../screens/sky_%s.png"
const H := SkyState.TICKS_PER_HOUR

var _errors := 0


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllen HUD und Kampf die Gruppe nicht mehr selbst
	_check_state()
	_check_party_light()
	await _check_pictures()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Licht der Gruppe und Grundwerte je Dungeon
func _check_party_light() -> void:
	var hero := Hero.new()
	var torch: Item = load("res://assets/nlt/items/022 - Fackel.tres")
	var lantern: Item = load("res://assets/nlt/items/249 - Laterne.tres")
	_expect(PartyLight.of_hero(hero) == 0, "Licht: ohne Lichtquelle 0")
	hero.add_to_backpack(torch)
	_expect(PartyLight.of_hero(hero) == PartyLight.TORCH_LIGHT, "Licht: brennende Fackel 2")
	hero.add_to_backpack(lantern)
	_expect(PartyLight.of_hero(hero) == PartyLight.MAX_LIGHT, "Licht: Fackel + Laterne = 5 (höchstens 5)")
	var other := Hero.new()
	other.add_to_backpack(torch)
	_expect(PartyLight.level([hero, other]) == PartyLight.MAX_LIGHT, "Licht der Gruppe: höchstens 5")
	other.spell_states[TimedEffect.Kind.DARKNESS] = 1
	_expect(PartyLight.level([hero, other]) == PartyLight.DARKNESS, "Dunkelheit eines Helden: −5 für die Gruppe")
	var map: MapLoader = (load(MapLoader.location_path("BINGE3")) as PackedScene).instantiate()
	_expect(map.shade_of_dungeon() == Vector2i(12, 28) and MapLoader.info("FINAL1").dungeon_shade == Vector2i(16, 31),
		"Grundwerte: BINGE3 %s, FINAL1 (16, 31)" % map.shade_of_dungeon())
	var dark := SkyState.compute(12 * H, SkyState.Place.DUNGEON, 0, map.shade_of_dungeon())
	var lit := SkyState.compute(12 * H, SkyState.Place.DUNGEON, 5, map.shade_of_dungeon())
	_expect(dark.shade_near == 22 and lit.shade_near == 12, "BINGE3: ohne Licht 22, mit Licht 5 → 12")
	map.free()


func _check_state() -> void:
	var city := SkyState.Place.CITY
	var s := SkyState.compute(7 * H, city)
	_expect(not s.daylight and s.stars and s.shade_near == 20 and s.shade_far == 31, "7:00 Stadt: noch Nacht (20 → 31, Sterne)")
	s = SkyState.compute(7 * H + 1, city)
	_expect(s.daylight and s.twilight == 15 and s.stars and s.shade_far == 30, "7:00 + 1 Tick: Dämmerung 15, Sterne, fern 30")
	@warning_ignore("integer_division")
	s = SkyState.compute(7 * H + H / 2, city)
	_expect(s.twilight == 7 and not s.stars and s.shade_far == 14, "7:30: Dämmerung 7, keine Sterne")
	s = SkyState.compute(12 * H, city)
	_expect(s.twilight == -1 and s.shade_near == 16 and s.shade_far == 0 and not s.stars, "12:00: Dunst 16 → 0")
	s = SkyState.compute(18 * H + 45 * 90, city)
	_expect(s.twilight == 11 and s.stars, "18:45: Dämmerung 11 mit Sternen")
	s = SkyState.compute(19 * H, city)
	_expect(s.daylight and s.twilight == 15, "19:00: letzte Dämmerungsstufe")
	s = SkyState.compute(2 * H, SkyState.Place.SWAMP, 2)
	_expect(s.stars and s.shade_near == 26 and s.shade_far == 28, "Sumpf nachts mit Licht 2: 26 → 28")
	s = SkyState.compute(12 * H, SkyState.Place.DUNGEON, 0, Vector2i(6, 28))
	_expect(not s.stars and s.shade_near == 16 and s.shade_far == 28, "Dungeon: Grundwerte + 10")
	s = SkyState.compute(7 * H, city)
	_expect(s.display_day and s.display_step == 0 and s.display_sprite() == SkyState.DisplayFrame.SUNRISE
		and s.display_height() == 18, "Zeitanzeige 7:00: Sonnenaufgang links unten")
	s = SkyState.compute(13 * H, city)
	_expect(s.display_step == 37 and s.display_sprite() == SkyState.DisplayFrame.SUN and s.display_height() == 1,
		"Zeitanzeige 13:00: Sonne oben")
	s = SkyState.compute(1 * H, city)
	@warning_ignore("integer_division")
	_expect(not s.display_day and s.display_step == 6 * H / SkyState.DISPLAY_STEP
		and s.display_sprite() == SkyState.DisplayFrame.MOON, "Zeitanzeige 1:00: Mond, Schritt seit 19 Uhr")


## Bilder: [Name, Darstellung, Stunde, Wetterstufe, Monat (8 = Winter), Begrenzer]
const PICTURES := [
	["klassisch_0600", Settings.SkyStyle.CLASSIC, 6.0, 0, 12, true],
	["klassisch_0730", Settings.SkyStyle.CLASSIC, 7.5, 0, 12, true],
	["klassisch_1200", Settings.SkyStyle.CLASSIC, 12.0, 0, 12, true],
	["klassisch_1845", Settings.SkyStyle.CLASSIC, 18.75, 0, 12, true],
	["klassisch_2200", Settings.SkyStyle.CLASSIC, 22.0, 0, 12, true],
	["modern_0715_klar", Settings.SkyStyle.MODERN, 7.25, 0, 12, true],
	["modern_1200_klar", Settings.SkyStyle.MODERN, 12.0, 0, 12, true],
	["modern_1200_klar_ohne_begrenzer", Settings.SkyStyle.MODERN, 12.0, 0, 12, false],
	["modern_1200_bewoelkt", Settings.SkyStyle.MODERN, 12.0, 2, 12, true],
	["modern_1200_regen", Settings.SkyStyle.MODERN, 12.0, 3, 12, true],
	["modern_1500_gewitter", Settings.SkyStyle.MODERN, 15.0, 4, 12, true],
	["modern_1830_leicht_bewoelkt", Settings.SkyStyle.MODERN, 18.5, 1, 12, true],
	["modern_2200_klar", Settings.SkyStyle.MODERN, 22.0, 0, 12, true],
	["modern_1200_schnee", Settings.SkyStyle.MODERN, 12.0, 3, 8, true],
]


func _check_pictures() -> void:
	var saved := [Settings.sky_style, Settings.palette_limit, World.clock.month, GameState.world.weather_index,
		GameState.world.weather_level]
	var exploration: ExplorationMode = load("res://locations/ExplorationMode.tscn").instantiate()
	add_child(exploration)
	var sky: LocationSky = exploration.get_node("Screen/View3D/Sky")
	for picture: Array in PICTURES:
		Settings.sky_style = picture[1]
		World.clock.time_seconds = int(picture[2] * 3600)
		GameState.world.weather_index = 0
		GameState.world.weather_level = picture[3]
		World.clock.month = picture[4]
		Settings.palette_limit = picture[5]
		# Niederschlag der vorigen Aufnahme fallen lassen (Regen lebt 0,8 s, Schnee 7 s)
		await get_tree().create_timer(1.0).timeout
		sky._next_flash = 0.0
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		_expect(image.save_png(ProjectSettings.globalize_path(OUTPUT % picture[0])) == OK, "Bild " + picture[0])
		var environment := sky.environment
		var material: ShaderMaterial = environment.sky.sky_material
		match picture[0]:
			"klassisch_2200":
				_expect(environment.background_mode == Environment.BG_SKY and environment.fog_enabled
					and environment.fog_light_color == Color.BLACK, "klassisch 22:00: schwarzer Nebel zur Ferne")
			"modern_1200_klar":
				_expect(material.get_shader_parameter("day") == 1.0 and material.get_shader_parameter("cloud_coverage") == 0.0
					and sky.camera.get_node_or_null("PaletteLimit") != null and (sky.camera.get_node("PaletteLimit") as Node3D).visible
					and sky._limit.get_shader_parameter("extra_count") == sky.steps.gradient(0),
					"modern 12:00 klar: Tag, keine Wolken, Begrenzer mit %d Zusatzfarben des Himmels" % sky.steps.gradient(0))
			"modern_1200_regen":
				_expect(sky.weather_effects.rain.emitting and not sky.weather_effects.snow.emitting, "Wetterstufe 3: Regen")
			"modern_1500_gewitter":
				_expect(material.get_shader_parameter("flash") > 0.0, "Wetterstufe 4: Blitz")
			"modern_2200_klar":
				_expect(material.get_shader_parameter("day") == 0.0 and not sky.weather_effects.rain.emitting,
					"modern 22:00: Nacht mit Sternen, kein Regen")
			"modern_1200_schnee":
				_expect(sky.weather_effects.snow.emitting and not sky.weather_effects.rain.emitting, "Winter: Schnee statt Regen")
	Settings.sky_style = saved[0]
	Settings.palette_limit = saved[1]
	World.clock.month = saved[2]
	GameState.world.weather_index = saved[3]
	GameState.world.weather_level = saved[4]
	World.clock.time_seconds = 22 * 3600
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	(exploration.get_node("Hud/TimeDisplay") as TimeDisplay)._gui_input(click)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % "zeitmenu"))
	var menu: PopupList = null
	for child in Ui.get_children():
		if child is PopupList and child.visible:
			menu = child
	var entries: Array = menu.find_children("*", "PopupOption", true, false).map(func(o: PopupOption) -> String: return o.text) \
		if menu != null else []
	_expect(entries.size() >= 3 and entries[0] == LogoMenu.TEXT_DATE_TIME
		and (not GameState.world.game_started or NltTexts.text("GLOBLTXT", LogoMenu.TEXT_DIARY) in entries),
		"Klick auf die Zeitanzeige: Menü mit Datum, Spiel-Optionen, Tagebuch, Credits (%s)" % [entries])
	if menu != null:
		menu.chosen.emit(0)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT % "datum"))
	_expect(Ui.get_children().any(func(child: Node) -> bool: return child is PopupList and child.visible),
		"… Datum und Uhrzeit (screens/sky_datum.png)")


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
