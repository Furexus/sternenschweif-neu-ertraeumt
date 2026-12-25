class_name FightHouse
extends Sprite2D
## Dach eines Hauses neben dem Kampffeld (`FightSurroundings`, A130): ein Walmdach über den beiden sichtbaren Wänden, die als
## Mauerstücke danebenstehen. Gezeichnet in Bildpunkten mit wenigen Farbstufen wie die übrige Dekoration.

## Höhe der Wände (wie in den Mauerstücken) und der Dachüberstand in Bildpunkten
const WALL := 39
const EAVES := 4
const STEP := 4
const COLORS := [
	["3c140a", "5a2010", "782e18", "924024", "ac5634"],   # Ziegel
	["1c1c24", "2c2c38", "3e3e4c", "525262", "6a6a7c"],   # Schiefer
	["2c1c0a", "463010", "5e441c", "785a2a", "927440"],   # Stroh, Schindeln
]
const SNOW := ["8080a0", "a0a0bc", "bcbcd4", "d8d8e8", "f2f2fa"]


## Bereich des ganzen Hauses in Brettkoordinaten: vordere Ecke `corner`, `size` Felder nach −x und +y
static func area(corner: Vector2i, size: Vector2i) -> Rect2:
	var foot := FightFigure.cell_to_board(corner) + Vector2(0, 5)
	var left := size.x * 10 + 10
	var right := size.y * 10 + 10
	var top := WALL + 5 * (size.x + size.y + 2) / 2.0 + _rise(size)
	return Rect2(foot.x - left - EAVES, foot.y - top, left + right + 2 * EAVES, top)


static func _rise(size: Vector2i) -> float:
	return 5.0 * (size.x + size.y + 2) / 2.0 + 10.0


func setup(corner: Vector2i, size: Vector2i, seed_value: int, snow: bool) -> void:
	centered = false
	var place := area(corner, size)
	position = place.position
	var foot := FightFigure.cell_to_board(corner) + Vector2(0, 5) - place.position - Vector2(0, WALL - 3)
	var n := size.x + 1.0
	var m := size.y + 1.0
	# Traufe: vorn, links, rechts, hinten; First über der längeren Seite
	var front := foot + Vector2(0, 2)
	var left := front + Vector2(-10 * n - EAVES, -5 * n - 2)
	var right := front + Vector2(10 * m + EAVES, -5 * m - 2)
	var back := left + right - front
	var middle := (left + right) / 2.0
	var half := absf(n - m) / 2.0
	var ridge := Vector2(-10, -5) * half if n > m else Vector2(10, -5) * half
	var up := Vector2(0, -_rise(size))
	var a := middle + ridge + up
	var b := middle - ridge + up
	var near := b if n > m else a   # Firstende auf der Seite der jeweiligen Wand
	var image := Image.create_empty(int(place.size.x) + 1, int(place.size.y) + 1, false, Image.FORMAT_RGBA8)
	var colors: Array = COLORS[seed_value % COLORS.size()]
	# hintere Flächen nur, wo sie über die vorderen ragen
	_fill(image, PackedVector2Array([left, back, right, a, b]), (SNOW if snow else colors), 0.1, Vector2(0, 1), seed_value)
	_fill(image, PackedVector2Array([left, front, near if n <= m else b, a]) if n > m else PackedVector2Array([left, front, b]),
		SNOW if snow else colors, 0.62, front - left, seed_value)
	_fill(image, PackedVector2Array([front, right, a, b]) if n <= m else PackedVector2Array([front, right, b]),
		SNOW if snow else colors, 0.36, right - front, seed_value + 7)
	texture = ImageTexture.create_from_image(image)


## Fläche mit Reihen parallel zur Traufe (`along`) und leichtem Korn
static func _fill(image: Image, points: PackedVector2Array, colors: Array, light: float, along: Vector2, seed_value: int) -> void:
	var hull := Geometry2D.convex_hull(points)
	var bounds := Rect2(points[0], Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var slope := along.y / along.x if absf(along.x) > 0.01 else 0.0
	for y in range(maxi(0, int(bounds.position.y)), mini(image.get_height(), int(bounds.end.y) + 1)):
		for x in range(maxi(0, int(bounds.position.x)), mini(image.get_width(), int(bounds.end.x) + 1)):
			if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), hull):
				continue
			var row := floori(y - floorf((x - points[0].x) / 2.0) * 2.0 * slope)
			var line := posmod(row, STEP)
			@warning_ignore("integer_division")
			var course := floori(float(row) / STEP)
			var gap := posmod(x + (course & 1) * 3, 6) == 0
			var value := light + (-0.22 if line == STEP - 1 else 0.08 if line == 0 else 0.0) - (0.12 if gap else 0.0)
			value += (float(hash(Vector3i(floori((x + (course & 1) * 3) / 6.0), course, seed_value)) % 100) / 100.0 - 0.5) * 0.2
			image.set_pixel(x, y, Color(colors[clampi(int(value * 5.0), 0, 4)]))
