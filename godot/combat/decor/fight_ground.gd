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


func _init() -> void:
	var shade := ShaderMaterial.new()
	shade.shader = SHADER
	material = shade
	hide()


func _ready() -> void:
	_show()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color.WHITE)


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
	visible = snow or clouds > 0.0 or not kinds.is_empty()
	if not visible:
		return
	var board := {}
	for field in fields:
		board[field] = true
	var size := FightScene.BOARD_SIZE + Vector2i.ONE * 2 * MARGIN
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RG8)
	for x in size.x:
		for y in size.y:
			var field := Vector2i(x, y) - Vector2i.ONE * MARGIN
			var kind := kind_at(field)
			var on_board := board.has(field)
			if kind == Kind.NONE and not on_board:
				for step in FightFigure.STEPS:   # Fluss und Weg laufen über den Rand hinaus
					if kinds.has(field + step):
						kind = kinds[field + step]
			image.set_pixel(x, y, Color8(kind, 255 if on_board else 0, 0))
	var shade := material as ShaderMaterial
	shade.set_shader_parameter(&"fields", ImageTexture.create_from_image(image))
	shade.set_shader_parameter(&"snow", 1.0 if snow else 0.0)
	shade.set_shader_parameter(&"frozen", 1.0 if frozen else 0.0)
	shade.set_shader_parameter(&"clouds", clouds)
