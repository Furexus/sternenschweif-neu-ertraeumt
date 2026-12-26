class_name FightRelief
extends RefCounted
## Gelände rings um das Kampffeld (`FightSurroundings`): ein frei geformtes Höhenfeld aus Stufen mit sanften Hängen und schroffen
## Kanten. Alles nur Bild: Das Brett selbst, Wege, Bäche und Mauern bleiben eben, und nichts davon ragt über das Brett. Das
## Gelände hängt nur an Zufallszahl, Thema und den ebenen Feldern, entsteht nach dem Laden also genau so wieder.
## Höhen in Bildpunkten; `y` wächst nach hinten rechts wie bei `FightFigure.cell_to_board`.

## Stützstellen je Feld
const FINE := 2
## Schwelle des Rauschens und Höhe je Stufe
const STEPS := [[0.03, 19.0], [0.20, 17.0], [0.34, 15.0]]
## Stärke und Verschiebung der Schwellen je Thema (das stärkste gilt)
const THEMES := {"mountain": [1.25, -0.07], "forest": [0.95, 0.0], "steppe": [0.85, -0.02], "river_meadow": [0.75, 0.04], "swamp": [0.45, 0.06]}
## So viele Bildpunkte darf das Gelände je Feld Abstand vom Ebenen ansteigen
const RISE := 6.0
const LEVEL := 4
## Um so viel liegen die Schwellen in einer ruhigen Umgebung höher: mehr flacher Boden
const CALM_SHIFT := 0.17
## Farbstufen: Bewuchs, zweiter Bewuchs und Felskante je Thema
const GRASS := "202C00 283800 344500 305D14 386914 518618 658241"
const DRY := "302000 493014 514114 795D20 86692C 9E7D3C AE8E4D"
const BOG := "14140C 1C241C 242418 1C3C14 244D14 4D4D28 5D5D30"
const LITTER := "181008 2C1800 3C2008 4D3408 5D4110 714914 795D20"
const GRAVEL := "24201C 383430 49453C 61594D 6D6D5D 7D826D A29692"
const HEATH := "242018 382C1C 453834 593855 593855 6D5169 866D7D"
const ROCK := "101010 28283C 413841 49495D 595D6D 717171 929292"
const WARM_ROCK := "181008 302000 514114 695538 716134 928255 B2A275"
const EARTH := "140800 241400 3C2008 512C08 65411C 715530 867145"
const COLORS := {"mountain": [GRASS, GRAVEL, ROCK], "forest": [GRASS, LITTER, ROCK], "steppe": [DRY, HEATH, WARM_ROCK],
	"river_meadow": [GRASS, DRY, EARTH], "swamp": [BOG, LITTER, EARTH]}

## Feld der ersten Stützstelle und Zahl der Stützstellen
var first := Vector2i.ZERO
var size := Vector2i.ZERO
var highest := 0.0
var theme := "forest"
var _heights := PackedFloat32Array()
var _cover := PackedFloat32Array()


## `flat`: Felder, die eben bleiben; `reach`: Felder des ganzen Bilds
func _init(number: int, themes: PackedStringArray, flat: Dictionary, reach: Rect2i) -> void:
	var known := THEMES.keys().filter(func(key: String) -> bool: return themes.has(key))
	theme = known[0] if not known.is_empty() else "forest"
	var strength: float = THEMES[theme][0]
	var shift: float = THEMES[theme][1] + lerpf(CALM_SHIFT, 0.0, FightSurroundings.fullness(number))
	first = reach.position
	size = reach.size * FINE + Vector2i.ONE
	var distance := _distances(flat, reach)
	var form := _noise(number, 0.042, 3)
	var edge := _noise(number + 1, 0.07, 1)
	var rough := _noise(number + 2, 0.3, 1)
	var patches := _noise(number + 3, 0.055, 2)
	_heights.resize(size.x * size.y)
	_cover.resize(size.x * size.y)
	var width := reach.size.x + 1
	for j in size.y:
		for i in size.x:
			@warning_ignore("integer_division")
			var at := (j / FINE) * width + i / FINE
			# Mittel der vier Nachbarfelder, damit der Fuß des Geländes nicht im Raster springt
			var right := i % FINE
			var up := (j % FINE) * width
			var d := (distance[at] + distance[at + right] + distance[at + up] + distance[at + up + right]) / 4.0
			var x := first.x + float(i) / FINE
			var y := first.y + float(j) / FINE
			_cover[j * size.x + i] = patches.get_noise_2d(x, y) - 0.4 * (1.0 - smoothstep(0.0, 3.0, d))
			if d <= 1.0:
				continue
			var value := form.get_noise_2d(x, y) - 0.6 * (1.0 - smoothstep(1.0, 6.0, d)) - shift
			var soft := 0.012 + 0.10 * smoothstep(-0.05, 0.25, edge.get_noise_2d(x, y))
			var height := 0.0
			for step: Array in STEPS:
				height += step[1] * smoothstep(step[0] - soft, step[0] + soft, value)
			height = minf(height * strength + rough.get_noise_2d(x, y) * minf(height * 0.12, 2.0), (d - 1.0) * RISE)
			_heights[j * size.x + i] = maxf(height, 0.0)
			highest = maxf(highest, height)


static func _noise(number: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = number & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


## Abstand jedes Felds zum nächsten ebenen (in Schritten, auch schräg)
static func _distances(flat: Dictionary, reach: Rect2i) -> PackedFloat32Array:
	var width := reach.size.x + 1
	var height := reach.size.y + 1
	var out := PackedFloat32Array()
	out.resize(width * height)
	out.fill(99.0)
	for field: Vector2i in flat:
		var at := field - reach.position
		if at.x >= 0 and at.y >= 0 and at.x < width and at.y < height:
			out[at.y * width + at.x] = 0.0
	for y in height:
		for x in width:
			var i := y * width + x
			var best := out[i]
			if x > 0:
				best = minf(best, out[i - 1] + 1.0)
			if y > 0:
				best = minf(best, out[i - width] + 1.0)
				if x > 0:
					best = minf(best, out[i - width - 1] + 1.0)
				if x < width - 1:
					best = minf(best, out[i - width + 1] + 1.0)
			out[i] = best
	for y in range(height - 1, -1, -1):
		for x in range(width - 1, -1, -1):
			var i := y * width + x
			var best := out[i]
			if x < width - 1:
				best = minf(best, out[i + 1] + 1.0)
			if y < height - 1:
				best = minf(best, out[i + width] + 1.0)
				if x > 0:
					best = minf(best, out[i + width - 1] + 1.0)
				if x < width - 1:
					best = minf(best, out[i + width + 1] + 1.0)
			out[i] = best
	return out


func height_at(field: Vector2) -> float:
	var at := (field - Vector2(first)) * FINE
	var cell := Vector2i(at.floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x - 1 or cell.y >= size.y - 1:
		return 0.0
	var part := at - Vector2(cell)
	var i := cell.y * size.x + cell.x
	return lerpf(lerpf(_heights[i], _heights[i + 1], part.x), lerpf(_heights[i + size.x], _heights[i + size.x + 1], part.x), part.y)


## Höhe, auf der etwas auf diesem Feld steht, in Stufen von `LEVEL`
func level(field: Vector2i) -> int:
	return roundi(height_at(Vector2(field)) / LEVEL) * LEVEL


## Steht etwas über diesen Feldern (das vorderste zuerst) gerade, und verdeckt das Gelände davor seinen Fuß nicht?
func carries(cells: Array) -> bool:
	var foot := Vector2(cells[0])
	var ground := height_at(foot)
	for cell: Vector2i in cells:
		if absf(height_at(Vector2(cell)) - ground) > (6.0 if cells.size() > 4 else 3.5):
			return false
	for side: Vector2 in [Vector2(0.5, 0), Vector2(0, -0.5), Vector2(-0.5, 0), Vector2(0, 0.5)]:
		if absf(height_at(foot + side) - ground) > 4.0:
			return false
	for down in range(4, int(highest - ground) + 1, 3):   # `down` Bildpunkte tiefer im Bild
		if height_at(foot + Vector2(down, -down) / 10.0) - ground >= down:
			return false
	return true


## Für den Bodenzeichner: r = Höhe, g = Bewuchs
func texture() -> ImageTexture:
	var data := PackedFloat32Array()
	data.resize(_heights.size() * 2)
	for i in _heights.size():
		data[i * 2] = _heights[i]
		data[i * 2 + 1] = _cover[i]
	return ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGF, data.to_byte_array()))


## Farbstufen des Themas als Bild: Zeile 0 Bewuchs, 1 zweiter Bewuchs, 2 Felskante
func ramps() -> ImageTexture:
	var image := Image.create_empty(7, 3, false, Image.FORMAT_RGB8)
	for row in 3:
		var colors := (COLORS[theme][row] as String).split(" ")
		for i in colors.size():
			image.set_pixel(i, row, Color.html(colors[i]))
	return ImageTexture.create_from_image(image)
