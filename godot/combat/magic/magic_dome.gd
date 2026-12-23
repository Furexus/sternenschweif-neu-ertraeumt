class_name MagicDome
extends Polygon2D
## Schutzkuppel des Gardianum (A2) über einer Kampffigur: eine durchsichtige blaue Halbkugel (`dome.gdshader`). Sie
## hängt an der Figur und wandert mit ihr. Unter ihr leuchten die Gitterlinien der geschützten begehbaren Felder blau.
## - „Modern“: eine Kuppel mit `FIELDS` Feldern Radius um den Zaubernden, solange der Schild hält (`update`);
## - „Global“ (wie in der Schicksalsklinge): beim Zaubern und Abfangen kurz eine kleine Kuppel je Held (`flash`).

const SHADER := preload("res://combat/magic/dome.gdshader")
const GRID_SHADER := preload("res://combat/magic/dome_grid.gdshader")
## 3 Schritt = 3 m, ein Feld ist rund einen halben Meter breit
const FIELDS := 6
## Kleine Kuppel um eine einzelne Figur („Global“), in Feldern
const SMALL_FIELDS := 1.6
## Ein Kreis von einem Feld Radius ist auf dem Brett 10 · √2 px breit (`FightFigure.cell_to_board`)
const FIELD_PIXELS := 14.142
const RISE_SECONDS := 0.7
const FLARE_SECONDS := 0.6
const FADE_SECONDS := 0.4
const NODE_NAME := ^"MagicDome"

## Stärke beim Aufbau: Bezug für die Blässe einer angeschlagenen Kuppel
var full_strength := 1
## Blaues Gitter der geschützten Felder: eigene Ebene über `%Grid` mit denselben Kacheln (nur „Modern“)
var _grid: TileMapLayer
var _grid_cell := Vector2i(-999, -999)


func _init(fields: float) -> void:
	var radius := fields * FIELD_PIXELS
	polygon = PackedVector2Array([Vector2(-radius, -radius), Vector2(radius, -radius), Vector2(radius, radius / 2.0),
		Vector2(-radius, radius / 2.0)])
	var shader_material := ShaderMaterial.new()
	shader_material.shader = SHADER
	shader_material.set_shader_parameter(&"radius", radius)
	# alle hier setzen: ein nie gesetzter Wert lässt sich nicht animieren
	shader_material.set_shader_parameter(&"rise", 0.0)
	shader_material.set_shader_parameter(&"flare", 0.0)
	shader_material.set_shader_parameter(&"power", 1.0)
	material = shader_material
	z_index = 1


func _process(_delta: float) -> void:
	var figure := get_parent() as FightFigure
	visible = figure == null or figure.is_alive()
	if _grid != null:
		_grid.visible = is_visible_in_tree()
		_grid.modulate.a = modulate.a
		if figure != null and figure.cell != _grid_cell:
			_fill_grid(figure.cell)


func _exit_tree() -> void:
	if _grid != null:
		_grid.queue_free()
		_grid = null


## Gitter anlegen: gleich über dem Raster des Bretts, unter Wegmarken und Figuren
func _add_grid(figure: FightFigure) -> void:
	var node: Node = figure
	while node != null and not node is FightScene:
		node = node.get_parent()
	if node == null:
		return
	var board_grid: TileMapLayer = node.get_node("%Grid")
	_grid = TileMapLayer.new()
	_grid.name = "DomeGrid"
	_grid.tile_set = board_grid.tile_set
	var grid_material := ShaderMaterial.new()
	grid_material.shader = GRID_SHADER
	_grid.material = grid_material
	board_grid.add_sibling(_grid)
	_fill_grid(figure.cell)


## Nur begehbare Felder in der Kuppel, die auch ein Rasterfeld haben
func _fill_grid(center: Vector2i) -> void:
	_grid_cell = center
	var node := _grid.get_parent().get_parent() as FightScene
	var board_grid: TileMapLayer = node.get_node("%Grid")
	_grid.clear()
	for field in node.walkable_fields():
		var tile := FightScene.to_cell(field)
		if covers(center, field) and board_grid.get_cell_source_id(tile) >= 0:
			_grid.set_cell(tile, board_grid.get_cell_source_id(tile), board_grid.get_cell_atlas_coords(tile))


## Steht `field` in der Kuppel um `center`? Alles im Kreis zählt, Helden wie Gegner
static func covers(center: Vector2i, field: Vector2i) -> bool:
	return (field - center).length_squared() <= FIELDS * FIELDS


## Kuppel an den Schild der Figur anpassen: aufbauen, beim Abfangen aufleuchten, verlöschen
static func update(figure: FightFigure, before: int) -> void:
	if not figure.is_inside_tree() or Engine.is_editor_hint():
		return
	var dome := figure.get_node_or_null(NODE_NAME) as MagicDome
	if figure.gardianum <= 0 or Settings.rules.gardianum != RuleOptions.Gardianum.MODERN:
		if dome != null:
			dome.name = &"FadingDome"
			dome.flare()
			dome.fade()
		return
	if dome == null:
		dome = MagicDome.new(FIELDS)
		dome.name = NODE_NAME.get_concatenated_names()
		figure.add_child(dome)
		dome._add_grid(figure)
		dome.rise()
	elif figure.gardianum < before:
		dome.flare()
	dome.full_strength = maxi(dome.full_strength, figure.gardianum)
	(dome.material as ShaderMaterial).set_shader_parameter(&"power", float(figure.gardianum) / dome.full_strength)


## Kurz aufblitzende kleine Kuppel um eine Figur
static func flash(figure: FightFigure) -> void:
	var dome := MagicDome.new(SMALL_FIELDS)
	figure.add_child(dome)
	dome.rise(RISE_SECONDS / 2.0)
	dome.flare()
	dome.fade(RISE_SECONDS)


func rise(seconds := RISE_SECONDS) -> void:
	create_tween().tween_property(material, "shader_parameter/rise", 1.0, seconds).from(0.0)


func flare() -> void:
	create_tween().tween_property(material, "shader_parameter/flare", 0.0, FLARE_SECONDS).from(1.0)


func fade(delay := 0.0) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)

