@tool
class_name FightGround
extends Node2D
## Boden des Kampffelds (A122, docs/formate/KAMPFSZENEN.md 6): Flüsse, Teiche und Sumpflöcher mit Ufer, Furten, Feldwege,
## Pflaster, im Winter Schnee. Je Feld eine Art; `fight_ground.gdshader` zeichnet daraus alles mit weichen Übergängen.
## Begehbar bleibt jedes Feld; wer in tiefes Wasser geht, muss schwimmen (`FightSwimming`).

## HOLE: im Eis eingebrochen (`frozen`)
enum Kind { NONE, WATER, FORD, SWAMP, DIRT, COBBLES, HOLE }

const NAMES := {"~water": Kind.WATER, "~ford": Kind.FORD, "~swamp": Kind.SWAMP, "~dirt": Kind.DIRT, "~cobbles": Kind.COBBLES,
	"~hole": Kind.HOLE}
const DEEP: Array[Kind] = [Kind.WATER, Kind.SWAMP, Kind.HOLE]
const SHADER := preload("res://combat/decor/fight_ground.gdshader")
const SIZE := Vector2(320, 200)
## Ein Feld Rand um das Brett, damit Flüsse am Rand nicht enden
const MARGIN := 1

@export var snow := false:
	set(value):
		snow = value
		_show()

## Im Winter draußen: Wasser und Sumpf sind zugefroren (A124), nur Löcher (`Kind.HOLE`) bleiben offen
@export var frozen := false:
	set(value):
		frozen = value
		_show()
## Stärke der Wolkenschatten (`FightWeather`)
var clouds := 0.0:
	set(value):
		clouds = value
		_show()

## Feld → Kind; `fields` = Felder des Bretts
@export var kinds := {}
@export var fields: Array[Vector2i] = []
## Umgebung des Bretts (`FightSurroundings`): gezeichneter Bereich in Bildkoordinaten, Feld → Kind außerhalb, Helligkeit dort
var _view := Rect2(Vector2.ZERO, SIZE)
var _outer := {}
var _outer_dim := 1.0
## Die gezeigten Felder des Bretts bei erweitertem Bild (manche Bretter haben Felder jenseits des alten Bildausschnitts, die zur Umgebung zählen)
var _ship := false
var _board := {}


func _init() -> void:
	var shade := ShaderMaterial.new()
	shade.shader = SHADER
	material = shade
	hide()


func _ready() -> void:
	_show()


func _draw() -> void:
	draw_rect(_view, Color.WHITE)


func clear() -> void:
	kinds.clear()
	snow = false
	frozen = false


## {"name": "~water", "fields": [[x, y], …]}
func add(scene: FightScene, entry: Dictionary) -> void:
	fields = scene.board_fields()
	for field: Array in entry.fields:
		kinds[Vector2i(int(field[0]), int(field[1]))] = NAMES[entry.name]
	_show()


## Boden außerhalb des Bretts zeichnen (nur Anzeige); mit dem Bereich des Originals wieder nur das Brett
func set_surroundings(outer: Dictionary, view: Rect2, dim: float, board: Dictionary, ship := false) -> void:
	_ship = ship
	_board = board
	_outer = outer
	_view = view
	_outer_dim = dim
	_show()


func kind_at(field: Vector2i) -> Kind:
	return kinds.get(field, Kind.NONE)


## Offenes tiefes Wasser oder Sumpf; zugefroren nur noch die Löcher
func is_deep(field: Vector2i) -> bool:
	var kind := kind_at(field)
	return kind == Kind.HOLE or kind in DEEP and not frozen


## Eis, das einen trägt – meistens
func is_ice(field: Vector2i) -> bool:
	return frozen and kind_at(field) in DEEP and not is_deep(field)


func has_deep_water() -> bool:
	return kinds.keys().any(is_deep)


func _show() -> void:
	visible = snow or clouds > 0.0 or not kinds.is_empty() or not _outer.is_empty()
	if not visible:
		return
	var board := {}
	for field in fields:
		board[field] = true
	var extended := _view.size != SIZE
	if extended:
		board = _board
	var first := -Vector2i.ONE * MARGIN
	var size := FightScene.BOARD_SIZE + Vector2i.ONE * 2 * MARGIN
	if extended:
		var reach := Rect2i(first, size).merge(FightSurroundings._reach(_view))
		first = reach.position
		size = reach.size
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	for x in size.x:
		for y in size.y:
			var field := Vector2i(x, y) + first
			var on_board := board.has(field)
			if extended:
				image.set_pixel(x, y, Color8(kind_at(field) if on_board else int(_outer.get(field, Kind.NONE)), 255, 0 if on_board else 255))
				continue
			var kind := kind_at(field)
			if kind == Kind.NONE and not on_board:
				for step in FightFigure.STEPS:   # Fluss und Weg laufen über den Rand hinaus
					if kinds.has(field + step):
						kind = kinds[field + step]
			image.set_pixel(x, y, Color8(kind, 255 if on_board else 0, 0))
	var shade := material as ShaderMaterial
	shade.set_shader_parameter(&"fields", ImageTexture.create_from_image(image))
	shade.set_shader_parameter(&"corner", first)
	shade.set_shader_parameter(&"outer_dim", _outer_dim)
	shade.set_shader_parameter(&"snow", 1.0 if snow else 0.0)
	shade.set_shader_parameter(&"frozen", 1.0 if frozen else 0.0)
	shade.set_shader_parameter(&"clouds", clouds)
	shade.set_shader_parameter(&"at_sea", _ship)
	if _ship:
		shade.set_shader_parameter(&"hull", FightSurroundings.hull())
		shade.set_shader_parameter(&"upper", Vector2(FightSurroundings.SHIP_CABIN + 1, FightSurroundings.UPPER))
	queue_redraw()
