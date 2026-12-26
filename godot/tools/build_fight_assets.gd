extends Node
## Baut aus godot/assets/nlt/fight/manifest.json (tools/kampf_godot.py) die TileSets der
## Kampfszenen, je Kampffigur eine IsoFigure (iso_chars/<figur>/<figur>.tres), je Gegnerart aus
## MONSTER.DAT eine Enemy-Ressource (enemies/NNN_<figur>.tres) und je Kampf aus FIGHT.LST eine
## Szene unter res://combat/fights/dsa/.
##
## Aufruf (vorher einmal --import, damit die PNGs importiert sind):
##   Godot_console --headless --path godot --import
##   Godot_console --headless --path godot res://tools/BuildFightAssets.tscn
## Läuft als Szene (nicht mit -s), weil die Skripte der Kämpfe auf die Autoloads (GameState …) verweisen.
##
## Alles entsteht bei jedem Lauf neu: Die Kampfszenen sind reine Pipeline-Ausgabe (Nutzerentscheidung 12.11.2026,
## G18.7), Handarbeit daran ist nicht zulässig.
##
## Brettgeometrie: isometrisch, Layout DIAMOND_RIGHT, Zellgröße 20×10. Damit liegen Nachbarn
## genau wie im Original 10 px / 5 px versetzt; die 22×11-Rasterraute überlappt ihre Nachbarn
## dadurch von selbst um 2 px waagerecht und 1 px senkrecht (kein Code beim Malen nötig).
## Godot-Zelle (gx, gy) = Original-Feld (x = gy, y = gx): Godots x-Achse läuft nach rechts oben
## (Original y), seine y-Achse nach rechts unten (Original x).
## Je TileSet ein Atlas (wie bei der Automap): Raster aus unit × unit Pixeln, jede Kachel belegt
## size_in_atlas Einheiten; texture_origin legt ihr Bild so, dass seine linke obere Ecke bei
## Fußpunkt + top_left (Manifest) liegt.

const ROOT := "res://assets/nlt/fight/"
const TILESETS := ROOT + "tilesets/"
const SCENES := "res://combat/fights/dsa/"
const ENEMIES := ROOT + "enemies/"
const MUSIC_DIR := "res://audio/music/dsa/"
## Werte von FightScene.Special (ohne Klassenbezug, damit das Skript ohne die Autoloads übersetzt)
const SPECIAL := {"dragon": 1, "fire_demon": 2}
## Bilder je Sekunde der Figurenanimationen (Original-Takt noch nicht ermittelt)
const ANIMATION_SPEED := 8.0
## Diese Animationen laufen in Schleife, alle anderen einmal
const LOOPED := ["stand", "stand_bow", "stand_spear"]
const SIZES := {"klein": Enemy.Size.SMALL, "mittel": Enemy.Size.MEDIUM, "gross": Enemy.Size.LARGE,
		"riesig": Enemy.Size.HUGE}

var manifest: Dictionary
var unit: int
## MONSTER.DAT-Index → Enemy
var enemy_types := {}


func _ready() -> void:
	var text := FileAccess.get_file_as_string(ROOT + "manifest.json")
	manifest = JSON.parse_string(text)
	if manifest == null:
		push_error("manifest.json fehlt – erst tools/kampf_godot.py ausführen")
		get_tree().quit(1)
		return
	unit = manifest.unit
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TILESETS))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCENES))
	var board := _tileset("board", manifest.board.keys().map(func(k): return _with_marker(k)),
			func(e): return {"marker": e.marker})
	var floor_set := _tileset("floor", manifest.floor, func(e): return {"background": e.background})
	var objects := _tileset("objects", manifest.objects.keys().map(func(k): return _with_nr(k)),
			func(e): return {"fightobj": e.nr, "flat": e.flat, "see_through": e.see_through,
				"footprint": _footprint(e.footprint)})
	for figure_name in manifest.figures:
		build_figure(ROOT, figure_name)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENEMIES))
	for data in manifest.enemies:
		enemy_types[int(data.index)] = _build_enemy(data)
	var failed := 0
	for fight in manifest.fights:
		failed += int(_build_fight(fight, board, floor_set, objects) != OK)
	print("%d Figuren, %d Gegnerarten, %d Kampfszenen nach %s (%d Fehler)"
			% [manifest.figures.size(), enemy_types.size(), manifest.fights.size(), SCENES, failed])
	get_tree().quit(1 if failed else 0)


## IsoFigure aus iso_chars/<figur>/<figur>.json: alle Bilder bekommen über den AtlasTexture-Rand
## dieselbe Größe (Hülle aller Bilder der Figur), origin = linke obere Ecke der Hülle.
static func build_figure(root: String, figure_name: String) -> void:
	var folder := root + "iso_chars/%s/" % figure_name
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + figure_name + ".json"))
	var lo := Vector2(INF, INF)
	var hi := -lo
	for anim in data.animations.values():
		for dir in anim.values():
			for f in dir.frames:
				var tl := Vector2(f.top_left[0], f.top_left[1])
				lo = lo.min(tl)
				hi = hi.max(tl + Vector2(f.size[0], f.size[1]))
	# Sammelbild aller Animationen (eigene Figuren, tools/figuren_bogen.py); ohne `sheet` je Bild eine Datei
	var sheet: Texture2D = load(root + data.sheet) if data.has("sheet") else null
	var pictures := {}   # gleiche Bilder an gleicher Stelle nur einmal
	var figure := IsoFigure.new()
	figure.remove_animation(&"default")
	figure.origin = lo
	figure.ace_name = data.ace
	figure.kind = str(data.get("kind", ""))
	figure.sprite_id = int(data.sprite_id) if data.get("sprite_id") != null else -1
	for anim_name in data.animations:
		for dir in data.animations[anim_name]:
			var animation := StringName(anim_name if dir == "-" else "%s_%s" % [anim_name, dir])
			figure.add_animation(animation)
			figure.set_animation_speed(animation, ANIMATION_SPEED)
			figure.set_animation_loop(animation, anim_name in LOOPED)
			var frame_index := 0
			for f in data.animations[anim_name][dir].frames:
				if int(f.get("marker", 0)) != 0:
					if not figure.markers.has(animation):
						figure.markers[animation] = {}
					figure.markers[animation][frame_index] = int(f.marker)
				frame_index += 1
				var key := str(f.get("region"), f.size, f.top_left)
				if sheet != null and pictures.has(key):
					figure.add_frame(animation, pictures[key])
					continue
				var tex := AtlasTexture.new()
				tex.atlas = sheet if sheet != null else load(root + f.file)
				tex.region = Rect2(0, 0, f.size[0], f.size[1])
				if sheet != null:
					tex.region.position = Vector2(f.region[0], f.region[1])
				pictures[key] = tex
				var tl := Vector2(f.top_left[0], f.top_left[1]) - lo
				tex.margin = Rect2(tl, hi - lo - tex.region.size)
				figure.add_frame(animation, tex)
	ResourceSaver.save(figure, folder + figure_name + ".tres")


func _dice(d: Dictionary) -> DiceRoll:
	var roll := DiceRoll.new()
	roll.count = d.count
	roll.sides = d.sides
	roll.modifier = d.modifier
	return roll


func _build_enemy(d: Dictionary) -> Enemy:
	var e := Enemy.new()
	e.monster_id = d.index
	e.display_name = d.name
	if d.figure:
		e.figure = load(ROOT + "iso_chars/%s/%s.tres" % [d.figure, d.figure])
	if d.portrait:
		e.portrait = load(ROOT + d.portrait)
	e.level = d.level
	e.size = SIZES[d.size]
	e.is_animal = d.is_animal
	e.armed = bool(d.get("armed", 0))
	e.two_cell = d.two_cell
	for key in d.attributes:
		e.attributes[key] = _dice(d.attributes[key])
	e.life = _dice(d.le)
	e.astral = _dice(d.ae)
	e.armour = _dice(d.armour)
	e.magic_resistance = _dice(d.magic_resistance)
	e.attacks_per_round = d.attacks_per_round
	e.attack = d.at
	e.parry = d.pa
	e.damage_1 = _dice(d.damage_1)
	e.damage_2 = _dice(d.damage_2)
	e.movement_points = d.bp
	e.flee_at_life = d.flee_at_le
	e.missiles = d.missiles
	e.missile_damage = _dice(d.missile_damage)
	e.throwing_weapons = d.throwing_weapons
	e.throwing_damage = _dice(d.throwing_damage)
	e.spell_type = d.spell_type
	e.immune_to_mundane_weapons = d.immune_to_mundane_weapons
	e.immunity_flags = d.immunity_flags
	e.ap_reward = d.ap_reward
	var path := ENEMIES + "%03d_%s.tres" % [d.index, d.figure if d.figure else "no_figure"]
	ResourceSaver.save(e, path)
	return load(path)


## Zusatzfelder großer Objekte (Original-Feldversatz x, y) als PackedVector2Array
func _footprint(offsets: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for o in offsets:
		out.append(Vector2(o[0], o[1]))
	return out


## Brett-Kachel mit ihrem Namen (grid, placeable, path, out_of_reach, blocked, highlight) als
## Custom Data "marker", damit Skripte sie ohne feste Atlaskoordinaten finden
func _with_marker(key: String) -> Dictionary:
	var e: Dictionary = manifest.board[key].duplicate()
	e["marker"] = key
	return e


func _with_nr(key: String) -> Dictionary:
	var e: Dictionary = manifest.objects[key].duplicate()
	e["nr"] = int(key)
	return e


## Ein TileSet mit einer Atlas-Quelle (ID 0) aus atlas/<name>.png; data(e) liefert die
## Custom-Data-Werte einer Kachel.
func _tileset(tileset_name: String, entries: Array, data: Callable) -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_RIGHT
	ts.tile_size = Vector2i(manifest.cell_size[0], manifest.cell_size[1])
	var src := TileSetAtlasSource.new()
	src.texture = load(ROOT + manifest.atlases[tileset_name])
	src.texture_region_size = Vector2i(unit, unit)
	ts.add_source(src, 0)
	var layers := {}
	for e in entries:
		var values: Dictionary = data.call(e)
		for key in values:
			if not layers.has(key):
				layers[key] = ts.get_custom_data_layers_count()
				ts.add_custom_data_layer()
				ts.set_custom_data_layer_name(layers[key], key)
				ts.set_custom_data_layer_type(layers[key], typeof(values[key]))
		var coords := Vector2i(e.atlas[0], e.atlas[1])
		var size := Vector2i(e.size_in_atlas[0], e.size_in_atlas[1])
		src.create_tile(coords, size)
		var td := src.get_tile_data(coords, 0)
		# Godot zeichnet die Kachel bei Zellmitte − Platzgröße/2 − texture_origin
		td.texture_origin = -size * unit / 2 - Vector2i(e.top_left[0], e.top_left[1])
		for key in values:
			td.set_custom_data(key, values[key])
	var path := TILESETS + "fight_" + tileset_name + ".tres"
	ResourceSaver.save(ts, path)
	return load(path)










## Musikstück des Originals nach Nummer (`audio/music/dsa/<NNN>_<NAME>.tres`); ohne Klassenbezug, damit das Skript
## ohne die Autoloads übersetzt
func _music(track_id: int) -> Resource:
	for file in DirAccess.get_files_at(MUSIC_DIR):
		file = file.trim_suffix(".remap")
		if file.ends_with(".tres") and file.get_slice("_", 0).to_int() == track_id:
			return load(MUSIC_DIR + file)
	return null


func _scene_path(fight: Dictionary) -> String:
	return SCENES + "fight_%03d_%s.tscn" % [fight.nr, fight.name.to_lower()]


func _build_fight(fight: Dictionary, board: TileSet, floor_set: TileSet, objects: TileSet) -> Error:
	# Der Bau der Szene ist gemeinsam mit den dynamischen Kämpfen (FightSceneBuilder, Kampf 171 im Spiel)
	var root := FightSceneBuilder.build(fight, enemy_types, board, floor_set, objects,
		_music(int(fight.music)) if fight.has("music") else null)
	if fight.has("special"):
		root.special = SPECIAL[str(fight.special)]
	# Beute und Geld (G11.8)
	root.loot.assign(fight.get("loot", []).map(func(item: Variant) -> int: return int(item)))
	root.money = int(fight.get("money", 0))
	# Eigene Dekoration (A122): Verteilung fest aus der Kampfnummer, im Editor sichtbar
	var decor := FightDecor.board(int(fight.nr))
	root.decor_themes = PackedStringArray(decor.get("themes", []))
	root.shuffle_decor = decor.get("shuffle", false)
	root.decor_version = FightDecor.VERSION
	if not decor.is_empty() and not decor.get("none", false):
		FightDecor.apply(root, FightDecor.plan(root, root.decor_themes, int(fight.nr), decor.get("place", [])))
	var packed := PackedScene.new()
	packed.pack(root)
	var path := _scene_path(fight)
	var err := ResourceSaver.save(packed, path)
	if err != OK:
		push_error("%s: %s" % [path, error_string(err)])
	root.free()
	return err
