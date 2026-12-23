class_name PixelGlyphs
extends RefCounted
## Kleine Pixelbilder der modernen Zauberdarstellung (`SpellEffect`, `StatusVisuals`), als Text gezeichnet statt als
## Bilddatei. `#` volle Farbe, `+` heller, `o` dunkler, `.` durchsichtig; die Farbe kommt beim Zeichnen dazu.

const SHAPES := {
	"dot": ["#"],
	"block": ["##", "##"],
	"spark": [".#.", "#+#", ".#."],
	"star": ["..#..", ".#+#.", "#+++#", ".#+#.", "..#.."],
	"heart": [".##.##.", "#+##+##", "#######", ".#####.", "..###..", "...#..."],
	"coin": [".###.", "#++##", "#+#o#", "##oo#", ".###."],
	"note": ["...##", "...#.", "...#.", ".###.", ".###."],
	"note2": ["..####", "..#..#", "..#..#", "###.##", "###.##"],
	"paw": [".#.#.", "#.#.#", ".....", ".###.", "#####", ".#.#."],
	"blossom": [".#.#.", "##+##", ".+o+.", "##+##", ".#.#."],
	"feather": ["....#", "..##.", ".##..", "##...", "o...."],
	"leaf": ["..##", ".#+#", "#+#.", "o#.."],
	"flake": ["#.", "o#"],
	"drop": ["..#..", ".###.", "#+###", "#####", ".###."],
	"z": ["#####", "...#.", "..#..", ".#...", "#####"],
	"z_small": ["###", ".#.", "###"],
	"crow_up": ["#.....#", "##...##", ".##.##.", "..###..", "...#..."],
	"crow_down": ["...#...", "..###..", ".#####.", "##...##", "#.....#"],
	"broom": ["#........", ".#.......", "..#......", "...#.....", "....#.+..", ".....##+.", "....+#+++", ".....+++o",
		"......+oo"],
	"eyes": ["##...##", "#+#.#+#", ".##.##."],
	"eye": ["...#######...", ".##..+++..##.", "#...+#o#+...#", "#...+ooo+...#", "#...+#o#+...#", ".##..+++..##.",
		"...#######..."],
	"spiral": ["..####..", ".#....#.", "#..##..#", "#.#..#.#", "#.#....#", "#..####.", ".#......", "..###..."],
	"weight": ["..###..", "..#.#..", ".#####.", ".#+###.", "#++####", "#+#####", "#######"],
	"reticle": ["....#....", "..##.##..", ".#..#..#.", ".#.....#.", "#.#.#.#.#", ".#.....#.", ".#..#..#.", "..##.##..",
		"....#...."],
	"skull_face": ["...#######...", ".###########.", ".###########.", "#############", "#..###.###..#", "#+..##.##..+#",
		"##..##.##..##", "######.######", ".####...####.", ".###########.", "..#.#.#.#.#..", "..#.#.#.#.#..",
		"...#######..."],
	"hand": ["#.#.#", "#.#.#", "#####", ".###.", ".###.", ".##.."],
	"rune1": ["#.#", "##.", "#.#", "#.#"],
	"rune2": ["###", ".#.", "#.#", "..#"],
	"rune3": ["#..", "##.", "#.#", "#.."],
	"rune4": [".#.", "###", ".#.", ".#."],
	"chain": [".##.", "#..#", "#..#", ".##."],
	"rock": [".##.", "#+##", "##o#", ".#o."],
	"wave_hit": ["#...#", ".#.#.", "..+..", ".#.#.", "#...#"],
}

static var _textures := {}


static func texture(shape: String) -> Texture2D:
	if not _textures.has(shape):
		var rows: Array = SHAPES[shape]
		var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				match rows[y][x]:
					"#": image.set_pixel(x, y, Color(0.8, 0.8, 0.8))
					"+": image.set_pixel(x, y, Color.WHITE)
					"o": image.set_pixel(x, y, Color(0.45, 0.45, 0.45))
		_textures[shape] = ImageTexture.create_from_image(image)
	return _textures[shape]


## Bild mittig auf `at` zeichnen, auf ganze Pixel gerundet; `size` vergrößert ganzzahlig
static func draw(canvas: CanvasItem, shape: String, at: Vector2, color: Color, size := 1) -> void:
	var image := texture(shape)
	var extent := image.get_size() * size
	canvas.draw_texture_rect(image, Rect2((at - extent / 2.0).round(), extent), false, color)
