class_name DecorFade
extends RefCounted
## Bäume, Mauern und Dekoration weichen vor verdeckten Figuren zurück (Nutzerwunsch 22.12.2026): Rund um eine Figur, die
## spürbar verdeckt ist, werden die Objekte davor fast durchsichtig, mit weichem Rand (`decor_fade.gdshader`). Verglichen
## werden die Bilder, nicht die Felder. Was hinter der Figur steht, bleibt.

const SHADER := preload("res://combat/decor/decor_fade.gdshader")
## Ab diesem Anteil verdeckter Bildpunkte gilt eine Figur als verdeckt
const COVERED := 0.15
const SPEED := 4.0
const MOST := 24
## Rand um das Bild der Figur
const MARGIN := Vector2(9, 8)
const SAMPLE := 2
const LAYERS: Array[String] = ["%Objects", "%Masonry", "%Decor"]
## Ebenen am Boden: nur am Bildrand abgeschnitten
const FLAT_LAYERS: Array[String] = ["Board/FlatObjects", "Board/FlatDecor"]
const NO_LIMITS := Vector4(-100000, -100000, 100000, 100000)

const SLICE_USEC := 3000

## Kachelsatz → umgerechneter Kachelsatz (`prepared`)
static var _prepared := {}

var _scene: FightScene
var _material: ShaderMaterial
var _flat_material: ShaderMaterial
var _view := NO_LIMITS
var _dirty := true
## Je Kachel [Fußpunkt y, Lage auf dem Brett, Lage im Atlas, Bildpunkte]
var _tiles: Array = []
## Figur → Stärke 0–1 und [Schlüssel der letzten Lage, verdeckt]
var _strength := {}
var _last := {}


func update(scene: FightScene, delta: float) -> void:
	if scene != _scene:
		_attach(scene)
	if _dirty:
		_collect()
	var spots: Array[Vector4] = []
	var radii: Array[Vector2] = []
	var on_board := scene.figures_on_board()
	for figure in on_board:
		var goal := 1.0 if is_covered(figure) else 0.0
		var strength: float = _strength.get(figure, 0.0)
		if strength != goal:
			strength = move_toward(strength, goal, SPEED * delta)
			_strength[figure] = strength
		if strength > 0.0 and spots.size() < MOST:
			var area := FightCover.area(figure)
			var to_canvas := (figure.get_parent() as Node2D).get_global_transform()
			var middle := to_canvas * area.get_center()
			spots.append(Vector4(middle.x, middle.y, (to_canvas * figure.position).y, strength * strength * (3.0 - 2.0 * strength)))
			radii.append((area.size / 2.0 + MARGIN) * to_canvas.get_scale())
	_material.set_shader_parameter(&"count", spots.size())
	var view := view_limits(scene)
	if view != _view:
		_view = view
		for material: ShaderMaterial in [_material, _flat_material]:
			material.set_shader_parameter(&"view", view)
	if not spots.is_empty():
		spots.resize(MOST)
		radii.resize(MOST)
		_material.set_shader_parameter(&"spots", spots)
		_material.set_shader_parameter(&"radii", radii)
	# wer das Brett verlassen hat, kann schon gelöscht sein: nur die übrigen behalten
	if _last.size() > on_board.size():
		var strength_left := {}
		var last_left := {}
		for figure in on_board:
			strength_left[figure] = _strength.get(figure, 0.0)
			last_left[figure] = _last[figure]
		_strength = strength_left
		_last = last_left


## Rand des Kampfbilds auf der Leinwand (links, oben, rechts, unten): Bäume und Mauern enden links und rechts an den 320
## Bildpunkten des Originals, nach oben und unten dürfen sie hinausragen (Nutzervorgabe 25.12.2026); mit der Umgebung (A130) ohne Grenze
static func view_limits(scene: FightScene) -> Vector4:
	if scene.has_node(FightSurroundings.NAME):
		return NO_LIMITS
	var area := scene.get_global_transform() * Rect2(Vector2.ZERO, FightGround.SIZE)
	return Vector4(area.position.x, NO_LIMITS.y, area.end.x, NO_LIMITS.w)


## Liegt ein spürbarer Teil der Figur unter Objekten oder Dekoration, die vor ihr stehen?
func is_covered(figure: FightFigure) -> bool:
	var key := [figure.animation, figure.frame, figure.position]
	var last: Array = _last.get(figure, [])
	if not last.is_empty() and last[0] == key:
		return last[1]
	var covered := share(figure) >= COVERED
	_last[figure] = [key, covered]
	return covered


## Verdeckter Anteil der Figur (0–1)
func share(figure: FightFigure) -> float:
	var mask := FightCover.mask(figure)
	if mask == null:
		return 0.0
	var area := FightCover.area(figure)
	var front := _tiles.filter(func(tile: Array) -> bool:
		return tile[0] > figure.position.y and (tile[1] as Rect2).intersects(area))
	if front.is_empty():
		return 0.0
	var drawn := 0
	var hidden := 0
	for y in range(0, mask.get_size().y, SAMPLE):
		for x in range(0, mask.get_size().x, SAMPLE):
			if not mask.get_bit(x, y):
				continue
			drawn += 1
			var at := area.position + Vector2(x, y) + Vector2(0.5, 0.5)
			for tile: Array in front:
				var rect: Rect2 = tile[1]
				if rect.has_point(at) and (tile[3] as BitMap).get_bitv(tile[2] + Vector2i(at - rect.position)):
					hidden += 1
					break
	return float(hidden) / drawn if drawn > 0 else 0.0


func _attach(scene: FightScene) -> void:
	_scene = scene
	_dirty = true
	_strength.clear()
	_last.clear()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_flat_material = ShaderMaterial.new()
	_flat_material.shader = SHADER
	_view = NO_LIMITS
	for layer_name: String in FLAT_LAYERS:
		var flat := scene.get_node_or_null(layer_name) as TileMapLayer
		if flat != null and flat.material == null:
			flat.material = _flat_material
	for layer_name: String in LAYERS:
		var layer := scene.get_node_or_null(layer_name) as TileMapLayer
		if layer == null or layer.tile_set == null:
			continue
		layer.tile_set = prepared(layer.tile_set)
		layer.material = _material
		layer.changed.connect(func() -> void: _dirty = true)


## Kachelsatz für den Shader: je Kachel ihre Zeile im Atlas als Farbe. Das Umrechnen dauert rund 0,3 s, deshalb nur einmal je
## Kachelsatz (Kachelsätze ändern sich im Spiel nicht); `FightPreloader` macht es schon vor dem ersten Kampf, dann mit `tree`
## in kleinen Portionen
static func prepared(original: TileSet) -> TileSet:
	if not _prepared.has(original):
		var tile_set := _copy(original)
		for i in tile_set.get_source_count():
			var source := tile_set.get_source(tile_set.get_source_id(i)) as TileSetAtlasSource
			for k in source.get_tiles_count():
				_mark(source, k)
		_keep(original, tile_set)
	return _prepared[original]


static func prepare_slowly(original: TileSet, tree: SceneTree) -> void:
	if _prepared.has(original):
		return
	var tile_set := _copy(original)
	var start := Time.get_ticks_usec()
	for i in tile_set.get_source_count():
		var source := tile_set.get_source(tile_set.get_source_id(i)) as TileSetAtlasSource
		for k in source.get_tiles_count():
			_mark(source, k)
			if Time.get_ticks_usec() - start > SLICE_USEC:
				await tree.process_frame
				start = Time.get_ticks_usec()
	if not _prepared.has(original):   # ein Kampf kann schneller gewesen sein
		_keep(original, tile_set)


static func _copy(original: TileSet) -> TileSet:
	var tile_set := original.duplicate(true) as TileSet
	for i in tile_set.get_source_count():
		var id := tile_set.get_source_id(i)
		var source := tile_set.get_source(id) as TileSetAtlasSource
		# ohne Polsterung: Der Shader rechnet mit den Zeilen des Atlas, wie er in der Datei steht
		source.use_texture_padding = false
		source.texture = (original.get_source(id) as TileSetAtlasSource).texture
	return tile_set


static func _mark(source: TileSetAtlasSource, index: int) -> void:
	var coords := source.get_tile_id(index)
	var region := source.get_tile_texture_region(coords)
	var tile := source.get_tile_data(coords, 0)
	# Farbwerte über 1 schneidet Godot ab, deshalb in zwei Teilen: Zeile innerhalb von 1024 (r), volle 1024 (g, Achtel)
	var row := region.position.y + region.size.y / 2.0 + tile.texture_origin.y
	tile.modulate = Color(fmod(row, 1024.0) / 1024.0, floorf(row / 1024.0) / 8.0, 1)


static func _keep(original: TileSet, tile_set: TileSet) -> void:
	_prepared[original] = tile_set
	_prepared[tile_set] = tile_set   # schon umgerechnet


func _collect() -> void:
	_dirty = false
	_tiles.clear()
	_last.clear()
	for layer_name: String in LAYERS:
		var layer := _scene.get_node_or_null(layer_name) as TileMapLayer
		if layer == null or layer.tile_set == null:
			continue
		for cell in layer.get_used_cells():
			var source := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
			var coords := layer.get_cell_atlas_coords(cell)
			var region := source.get_tile_texture_region(coords)
			var foot := layer.map_to_local(cell)
			var origin: Vector2 = source.get_tile_data(coords, 0).texture_origin
			_tiles.append([foot.y, Rect2(foot - origin - Vector2(region.size) / 2.0, region.size), region.position,
				_bits(source.texture)])


static var _atlas_bits := {}

static func _bits(texture: Texture2D) -> BitMap:
	if not _atlas_bits.has(texture):
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		var bits := BitMap.new()
		bits.create_from_image_alpha(image, 0.5)
		_atlas_bits[texture] = bits
	return _atlas_bits[texture]
