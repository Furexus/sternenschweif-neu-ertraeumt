extends Node
## Licht in Dungeons (Nutzerwunsch 28.11.2026, `Settings.dungeon_light`, `DungeonLights`, `docs/regeln/HIMMEL_UND_LICHT.md`
## §3 und §5): in Binge 2 (langer Gang ab (9,6) nach Süden) je Lichtmodus und Lichtquelle ein Bild nach screens/dungeon_light_*.png und die
## mittlere Helligkeit der 3D-Ansicht. DSA2: Lichttabelle bis knapp drei Felder (Tiefennebel bis 496/86 m). Modern:
## ohne Licht ganz schwarz, Fackel warm, Flim Flam leicht bläulich, mehr Quellen etwas heller. Echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckDungeonLight.tscn

const NEEDS_RENDERING := true
const TORCH := 22
const LANTERN := 249

var _errors := 0
var _sky: LocationSky


func _ready() -> void:
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	GameState.fill_demo_group()
	var mode: Node = SceneRouter.change_mode(&"exploration", {"map": "BINGE2", "field": Vector2i(9, 6), "facing": 2})
	await _frames(10)
	_sky = mode.find_child("Sky", true, false) as LocationSky
	_expect(_sky != null, "LocationSky in der Erkundung")
	GameState.world.set_flag(PartyLight.RELIEF_FLAG, 0)
	var heroes := GameState.active_heroes()
	var saved := Settings.dungeon_light
	_clear_light(heroes)
	_expect(PartyLight.sources(heroes).is_empty(), "ohne Fackel und Zauber keine Lichtquelle")
	# DSA2: Tiefennebel bis knapp drei Felder
	Settings.dungeon_light = Settings.DungeonLight.CLASSIC
	var classic_dark := await _shot("classic_none")
	_expect(is_equal_approx(_sky.environment.fog_depth_end, 496.0 / 86.0) and _sky.environment.fog_enabled,
		"DSA2: Lichttabelle bis 496/86 m (%.2f m)" % _sky.environment.fog_depth_end)
	_expect(_sky._limit_quad == null or _sky._limit_quad.visible == Settings.palette_limit, "DSA2: Palettenbegrenzer nach Einstellung")
	heroes[0].add_to_backpack(Database.item(TORCH), 1)
	var classic_torch := await _shot("classic_torch")
	_expect(classic_torch > classic_dark, "DSA2: mit Fackel heller (%.3f > %.3f)" % [classic_torch, classic_dark])
	# Modern
	Settings.dungeon_light = Settings.DungeonLight.MODERN
	_clear_light(heroes)
	var modern_none := await _shot("modern_none")
	# mit Palettenbegrenzer die dunkelste Farbe der Ortspalette (nicht ganz #000000)
	_expect(modern_none < 0.03 and _sky.environment.ambient_light_energy == 0.0,
		"Modern ohne Licht ganz schwarz (%.4f)" % modern_none)
	heroes[0].add_to_backpack(Database.item(TORCH), 1)
	var modern_torch := await _shot("modern_torch")
	var lights := _sky.get_node_or_null(^"../Player/Camera3D/DungeonLights")
	var torch_light: OmniLight3D = lights.get_node("Torch") if lights != null else null
	_expect(torch_light != null and torch_light.visible and torch_light.light_color.r > torch_light.light_color.b,
		"Modern mit Fackel: warmes Licht")
	_expect(_sky._limit_quad == null or _sky._limit_quad.visible == Settings.palette_limit, "Modern: Palettenbegrenzer nach Einstellung")
	_expect(modern_torch > 0.05, "Modern mit Fackel ist der Gang zu sehen (%.3f)" % modern_torch)
	_clear_light(heroes)
	GameState.rules.conditions.add_effect(heroes[1], TimedEffect.Kind.LIGHT, "", 1, 3600, [])
	var modern_flim := await _shot("modern_flim_flam")
	var flim: OmniLight3D = lights.get_node("FlimFlam") if lights != null else null
	_expect(flim != null and flim.visible and flim.light_color.b > flim.light_color.r and modern_flim > 0.05,
		"Modern mit Flim Flam: bläulich-weißes Licht (%.3f)" % modern_flim)
	heroes[0].add_to_backpack(Database.item(TORCH), 1)
	heroes[2].add_to_backpack(Database.item(LANTERN), 1)
	var modern_three := await _shot("modern_three")
	_expect(modern_three > modern_flim and modern_three < modern_flim * 2.0,
		"Modern: drei Quellen etwas heller, nicht viel (%.3f zu %.3f)" % [modern_three, modern_flim])
	_expect(MapLoader.modern_materials, "Modern: Material ohne Licht auf sehr dunklen Farben")
	# Brennend erhaltene Fackel (Ereignis, Debug): volle Brenndauer 10 Viertelstunden, nicht nach der ersten
	_clear_light(heroes)
	heroes[0].add_to_backpack(Database.item(TORCH), 1)
	World.clock.advance(2 * 3600)
	var after_two := PartyLight.sources(heroes).has(DungeonLights.TORCH)
	World.clock.advance(3600)
	_expect(after_two and not PartyLight.sources(heroes).has(DungeonLights.TORCH),
		"brennend erhaltene Fackel brennt 2,5 Stunden (nach 2 h %s, nach 3 h aus)" % after_two)
	# Dunkelheit löscht jedes Licht
	GameState.rules.conditions.add_effect(heroes[3], TimedEffect.Kind.DARKNESS, "", 1, 3600, [])
	_expect(PartyLight.sources(heroes).is_empty(), "Zauber Dunkelheit: keine Lichtquelle")
	_clear_light(heroes)
	Settings.dungeon_light = Settings.DungeonLight.CLASSIC
	await _frames(3)
	_expect(not MapLoader.modern_materials, "DSA2: Standardmaterial")
	Settings.dungeon_light = saved
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Fackeln und Laternen weg, Flim Flam und Dunkelheit aus
func _clear_light(heroes: Array[Hero]) -> void:
	for hero in heroes:
		for slot in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot)
			if item != null and item.item_index in [TORCH, LANTERN, PartyLight.MAGIC_STAFF]:
				hero.set_slot(slot, null)
		for effect in hero.timed_effects.duplicate():
			if effect.kind in [TimedEffect.Kind.LIGHT, TimedEffect.Kind.DARKNESS]:
				hero.timed_effects.erase(effect)
		hero.spell_states.erase(TimedEffect.Kind.LIGHT)
		hero.spell_states.erase(TimedEffect.Kind.DARKNESS)


## Bild nach screens/dungeon_light_<name>.png; mittlere Helligkeit der 3D-Ansicht (Mitte des Bilds ohne Leisten)
func _shot(label: String) -> float:
	await _frames(12)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://../screens/dungeon_light_%s.png" % label))
	var size := image.get_size()
	var total := 0.0
	var count := 0
	for y in range(int(size.y * 0.12), int(size.y * 0.62), 4):
		for x in range(int(size.x * 0.16), int(size.x * 0.6), 4):
			total += image.get_pixel(x, y).get_luminance()
			count += 1
	return total / maxi(count, 1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
