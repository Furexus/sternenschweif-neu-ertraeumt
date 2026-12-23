class_name SpellEffect
extends Node2D
## Ein kurzer Zaubereffekt auf dem Kampfbrett (moderne Zauberdarstellung, `SpellVisuals`), ganz in Code gezeichnet:
## Teilchen, Ringe, Säulen, Blitz, Schwarm, große Zeichen. `kind` wählt die Zeichenfunktion, `values` ihre Werte, `t`
## läuft in `seconds` von 0 bis 1; danach verschwindet der Knoten und meldet `finished`.

signal finished

var kind := &""
var seconds := 1.0
var values := {}
var t := 0.0


static func start(parent: Node, effect_kind: StringName, at: Vector2, duration: float, effect_values := {}) -> SpellEffect:
	var effect := SpellEffect.new()
	effect.kind = effect_kind
	effect.position = at
	effect.seconds = maxf(duration, 0.01)
	effect.values = effect_values
	effect.z_index = 0 if effect_values.get("ground", false) else 1
	parent.add_child(effect)
	return effect


func _process(delta: float) -> void:
	t += delta / seconds
	if t >= 1.0:
		set_process(false)
		finished.emit()
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	match kind:
		&"particles": _draw_particles()
		&"ring": _draw_ring()
		&"sigil": _draw_sigil()
		&"column": _draw_column()
		&"bolt": _draw_bolt()
		&"swarm": _draw_swarm()
		&"glyph": _draw_glyph()
		&"image": _draw_image()
		&"rays": _draw_rays()
		&"hail": _draw_hail()
		&"broom": _draw_broom()
		&"vines": draw_vines(self, clampf(t * 1.6, 0.0, 1.0), _fade())
		&"cloud": _draw_cloud()
		&"fireball": _draw_fireball()


## Feste Zufallszahl je Teilchen: reine Darstellung, keine Regelwürfel
static func pick(i: int, k: int) -> float:
	var x := sin(i * 127.1 + k * 311.7 + 17.3) * 43758.5453
	return x - floorf(x)


func _color(i: int) -> Color:
	var colors: Array = values.get("colors", [Color.WHITE])
	return colors[i % colors.size()]


## Explosion: Ballen aus Pixelscheiben quellen bis `reach` auseinander, erst weißglühend, dann Flammen, dann Rauch, der
## aufsteigt und sich auflöst
func _draw_fireball() -> void:
	var reach: float = values.get("reach", 42.0)
	var grow := 1.0 - pow(1.0 - clampf(t * 3.0, 0.0, 1.0), 3.0)
	var heat: Array = [Color(1.0, 1.0, 0.88), Color(1.0, 0.9, 0.42), Color(1.0, 0.62, 0.14), Color(0.86, 0.27, 0.06),
		Color(0.45, 0.13, 0.07), Color(0.44, 0.39, 0.4), Color(0.33, 0.3, 0.33), Color(0.22, 0.2, 0.23)]
	for i in 26:
		var angle := pick(i, 1) * TAU
		var far := sqrt(pick(i, 2)) * reach * grow
		var lift := maxf(t - 0.25, 0.0) * (30.0 + 34.0 * pick(i, 3))
		var center := Vector2(cos(angle) * far, sin(angle) * far * 0.5 - 8.0 - (1.0 - far / reach) * 16.0 * grow - lift).round()
		var size := reach * (0.2 + 0.2 * pick(i, 4)) * grow * (1.0 - smoothstep(0.55, 1.0, t))
		# außen kühlt es zuerst ab
		var age := clampf(t * 1.9 + far / reach * 0.22 + pick(i, 5) * 0.12 - 0.1, 0.0, 1.0)
		var step := mini(int(age * heat.size()), heat.size() - 2)
		var shade := Color(1, 1, 1, 1.0 - smoothstep(0.6, 1.0, t) * 0.6).darkened(0.25 * pick(i, 6) if step >= 4 else 0.0)
		_disc(center, size, heat[step + 1] * shade)
		_disc(center + Vector2(-size * 0.2, -size * 0.25).round(), size * 0.62, heat[step] * shade)


## Scheibe ohne Kantenglättung
func _disc(center: Vector2, size: float, color: Color) -> void:
	var rows := int(size)
	for y in range(-rows, rows + 1):
		var half := roundf(sqrt(maxf(size * size - y * y, 0.0)))
		if half > 0.0:
			draw_rect(Rect2(center.x - half, center.y + y, half * 2.0, 1), color)


## Weiches Ausblenden im letzten Viertel
func _fade() -> float:
	return clampf((1.0 - t) * 4.0, 0.0, 1.0)


## Teilchen. `mode`: rise steigt auf, fall fällt herab, burst fliegt auseinander, gather zieht sich zusammen, travel fliegt
## nach `to`, orbit kreist
func _draw_particles() -> void:
	var count: int = values.get("count", 16)
	var shapes: Array = values.get("shapes", ["dot"])
	var width: float = values.get("width", 24.0)
	var high: float = values.get("height", 40.0)
	var life: float = values.get("life", 0.5)
	for i in count:
		var age := (t - pick(i, 1) * (1.0 - life)) / life
		if age < 0.0 or age > 1.0:
			continue
		var at := Vector2.ZERO
		match values.get("mode", "rise"):
			"rise":
				at = Vector2((pick(i, 2) - 0.5) * width + sin(age * 6.0 + i) * 1.5,
					(pick(i, 3) - 0.5) * width * 0.4 - age * high * (0.6 + 0.4 * pick(i, 4)))
			"fall":
				at = Vector2((pick(i, 2) - 0.5) * width + sin(age * 5.0 + i) * float(values.get("sway", 1.5)),
					(pick(i, 3) - 0.5) * width * 0.3 - high * (1.0 - age))
			"burst", "gather":
				var way := 1.0 - pow(1.0 - age, 2.0)
				if values.mode == "gather":
					way = 1.0 - age * age
				at = Vector2.from_angle(pick(i, 2) * TAU) * Vector2(1.0, 0.75) * width * 0.5 * (0.35 + 0.65 * pick(i, 3)) * way \
					+ Vector2(0, float(values.get("gravity", 0.0)) * age * age)
			"travel":
				var to: Vector2 = values.get("to", Vector2.ZERO)
				at = to * age + to.orthogonal().normalized() * sin(age * PI) * (pick(i, 2) - 0.5) * width \
					+ Vector2(0, -float(values.get("arc", 0.0)) * sin(age * PI))
			"orbit":
				var angle := pick(i, 2) * TAU + t * TAU * float(values.get("turns", 1.0))
				at = Vector2(cos(angle) * width * 0.5, sin(angle) * width * 0.2 - high * (0.3 + 0.6 * pick(i, 3)))
		var alpha := minf(1.0, (1.0 - age) * 2.5)
		PixelGlyphs.draw(self, shapes[i % shapes.size()], at, Color(_color(i), _color(i).a * alpha), values.get("size", 1))


## Ellipse am Boden (2:1), Radius von `from_radius` bis `radius`; `runes` setzt Zeichen auf den Umfang
func _draw_ring() -> void:
	var radius := lerpf(values.get("from_radius", 0.0), values.get("radius", 20.0), 1.0 - pow(1.0 - t, 2.0))
	var steps := maxi(12, int(radius * 5.0))
	for i in steps:
		var angle := i * TAU / steps
		var at := (Vector2(cos(angle), sin(angle) * 0.5) * radius).round()
		var color := _color(i / 3)
		draw_rect(Rect2(at, Vector2.ONE * float(values.get("thick", 1.0))), Color(color, color.a * _fade()))
	var runes: int = values.get("runes", 0)
	for i in runes:
		var angle := i * TAU / runes + t * 2.5
		PixelGlyphs.draw(self, "rune%d" % (i % 4 + 1), Vector2(cos(angle), sin(angle) * 0.5) * radius + Vector2(0, -4),
			Color(_color(0), _fade()))


## Stern mit `points` Zacken im Kreis, brennt sich Linie für Linie in den Boden
func _draw_sigil() -> void:
	var points: int = values.get("points", 5)
	var radius: float = values.get("radius", 24.0)
	var drawn := clampf(t * 2.2, 0.0, 1.0)
	var skip := points / 2
	var glow := 0.75 + 0.25 * sin(t * 40.0)
	var color := Color(_color(0) * glow, _fade())
	for i in points:
		var part := clampf(drawn * points - i, 0.0, 1.0)
		if part <= 0.0:
			continue
		var a := _corner(i * skip, points, radius)
		var b := _corner((i + 1) * skip, points, radius)
		_pixel_line(a, a.lerp(b, part), color)
	var steps := int(radius * 5.0)
	for i in int(steps * drawn):
		var angle := i * TAU / steps - PI / 2.0
		draw_rect(Rect2((Vector2(cos(angle), sin(angle) * 0.5) * radius * 1.12).round(), Vector2.ONE), color)


func _corner(i: int, points: int, radius: float) -> Vector2:
	var angle := i * TAU / points - PI / 2.0
	return Vector2(cos(angle), sin(angle) * 0.5) * radius


func _pixel_line(a: Vector2, b: Vector2, color: Color, thick := 1.0) -> void:
	var steps := maxi(1, int(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in steps + 1:
		draw_rect(Rect2(a.lerp(b, float(i) / steps).round(), Vector2.ONE * thick), color)


## Lichtsäule um eine Figur: wächst, flimmert streifenweise, verblasst
func _draw_column() -> void:
	var half := int(float(values.get("width", 20.0)) / 2.0)
	var high: float = float(values.get("height", 56.0)) * clampf(t * 3.0, 0.0, 1.0)
	for x in range(-half, half + 1):
		var foot := sqrt(maxf(0.0, 1.0 - float(x * x) / float(half * half + 1))) * half * 0.5
		var stripe := 0.55 + 0.45 * pick(x + 40, int(t * 14.0))
		var color := _color(absi(x) / 3)
		var rows := 6
		for row in rows:
			var alpha := 0.42 * stripe * (1.0 - float(row) / rows) * _fade()
			draw_rect(Rect2(x, foot - high * (row + 1) / rows, 1, high / rows), Color(color, alpha))


## Kleiner Blitz: ein gezackter weißer Strich wandert zu `to`
func _draw_bolt() -> void:
	var to: Vector2 = values.get("to", Vector2.ZERO)
	var reach := maxf(to.length(), 1.0)
	var length: float = minf(values.get("length", 34.0), reach)
	var front := t * (reach + length)
	var side := to.orthogonal() / reach
	var beat := int(t * seconds * 24.0)
	var last := Vector2.INF
	var knots := 7
	for i in knots + 1:
		var along := clampf(front - length * (1.0 - float(i) / knots), 0.0, reach)
		var jag := 0.0 if along <= 0.0 or along >= reach else (pick(i, beat) - 0.5) * 11.0
		var at := to / reach * along + side * jag
		if last != Vector2.INF:
			_pixel_line(last + Vector2(0, 1), at + Vector2(0, 1), Color(0.55, 0.75, 1.0, 0.7))
			_pixel_line(last, at, Color.WHITE)
			if i == 4:
				_pixel_line(at, at + side * (6.0 if pick(beat, 3) > 0.5 else -6.0) + to / reach * 5.0, Color(0.8, 0.9, 1.0))
		last = at


## Krähenschwarm: fliegt von links oben ein, kreist um das Ziel (Position), zieht rechts oben ab
func _draw_swarm() -> void:
	var count: int = values.get("count", 14)
	for i in count:
		var angle := pick(i, 2) * TAU + t * TAU * (1.6 + pick(i, 3))
		var around := Vector2(cos(angle) * (12.0 + 12.0 * pick(i, 4)), sin(angle) * 8.0 - 26.0 + 22.0 * (pick(i, 5) - 0.5))
		var late := pick(i, 1) * 0.12
		var inward := clampf((t - late) / 0.28, 0.0, 1.0)
		var outward := clampf((t - 0.75 - late * 0.6) / 0.18, 0.0, 1.0)
		var at := Vector2(-170, -150).lerp(around, 1.0 - pow(1.0 - inward, 2.0)).lerp(Vector2(190, -170), outward * outward)
		if inward <= 0.0:
			continue
		var up := fposmod(t * seconds * 7.0 + pick(i, 6), 1.0) < 0.5
		PixelGlyphs.draw(self, "crow_up" if up else "crow_down", at + Vector2(0, 1), Color(0.0, 0.0, 0.0))
		PixelGlyphs.draw(self, "crow_up" if up else "crow_down", at, Color(0.36, 0.35, 0.5))


## Ein Zeichen: erscheint, steigt um `rise`, bleibt, verblasst; `zoom` lässt es von groß nach klein schnappen
func _draw_glyph() -> void:
	var size: int = values.get("size", 1)
	if values.get("grow", false):
		size = clampi(int(t * 3.0 * size) + 1, 1, size)
	elif values.get("zoom", 0) > 0:
		size = maxi(size, int(values.zoom) - int(t * 2.5 * values.zoom))
	var at := Vector2(0, -float(values.get("rise", 0.0)) * minf(1.0, t * 2.0))
	if values.get("shake", false):
		at.x += roundf(sin(t * 60.0) * 1.5)
	var color := _color(0)
	PixelGlyphs.draw(self, values.get("shape", "star"), at, Color(color, color.a * _fade() * minf(1.0, t * 6.0)), size)


## Einzelbild eines Streifens (`tools/zauber_grafik.py`) mittig auf `at`, immer 1:1; `mirrored` spiegelt es
static func draw_frame(canvas: CanvasItem, strip: Texture2D, frames: int, frame: int, at: Vector2, color := Color.WHITE,
		mirrored := false) -> void:
	var extent := Vector2(strip.get_width() / float(frames), strip.get_height())
	var place := (at - extent / 2.0).round()
	# eine negative Breite spiegelt das Bild an Ort und Stelle
	canvas.draw_texture_rect_region(strip, Rect2(place, Vector2(-extent.x if mirrored else extent.x, extent.y)),
		Rect2(Vector2(extent.x * clampi(frame, 0, frames - 1), 0), extent), color)


## Bild aus `frames` Einzelbildern: läuft im ersten Teil (`opening`) bis zum Bild `hold` durch und wechselt danach
## zwischen den übrigen, `fps` Bilder je Sekunde; steigt um `rise`, `shake` lässt es zittern
func _draw_image() -> void:
	var frames: int = values.get("frames", 1)
	var hold: int = values.get("hold", 0)
	var opening: float = values.get("opening", 0.35)
	var frame := int(t / opening * (hold + 1)) if t < opening else hold + int((t - opening) * seconds * float(values.get("fps", 6.0))) \
		% (frames - hold)
	var at := Vector2(0, -float(values.get("rise", 0.0)) * minf(1.0, t * 2.0))
	if values.get("shake", false):
		at.x += roundf(sin(t * 60.0) * 1.5)
	draw_frame(self, values.image, frames, frame, at, Color(1, 1, 1, _fade() * minf(1.0, t * 6.0)))


## Sonnenstrahlen aus der Figur heraus: abwechselnd lange und kurze, drehen sich langsam
func _draw_rays() -> void:
	var count: int = values.get("count", 14)
	var reach: float = values.get("radius", 46.0)
	var grown := 1.0 - pow(1.0 - minf(1.0, t * 2.2), 2.0)
	for i in count:
		var dir := Vector2.from_angle(i * TAU / count + t * 0.7)
		var length := reach * grown * (1.0 if i % 2 == 0 else 0.62) * (0.92 + 0.08 * sin(t * 30.0 + i * 2.0))
		for step in range(int(reach * 0.18), int(length)):
			var part := step / reach
			var half := int(lerpf(2.6, 0.0, part))
			for side in range(-half, half + 1):
				draw_rect(Rect2((dir * step + dir.orthogonal() * side).round(), Vector2.ONE),
					Color(_color(0 if side == 0 else 1), (0.75 - part * 0.6) * _fade()))


## Hagelschlag: Körner fallen sichtbar aus der Wolke (`height` Pixel über dem Feld) auf die Raute der getroffenen Felder
## (`reach` Felder um die Mitte) und springen am Boden auf
func _draw_hail() -> void:
	var reach: float = values.get("reach", 1.5)
	var high: float = values.get("height", 74.0)
	for i in int(values.get("count", 150)):
		var begin := pick(i, 1) * 0.86
		var age := (t - begin) * seconds / (0.34 + 0.12 * pick(i, 4))
		if age < 0.0 or age > 1.6:
			continue
		var u := (pick(i, 2) - 0.5) * 2.0 * reach
		var v := (pick(i, 3) - 0.5) * 2.0 * reach
		var ground := Vector2(10.0 * (u + v), 5.0 * (u - v))
		var big := pick(i, 5) > 0.55
		if age < 1.0:
			var at := (ground + Vector2(-12.0 * (1.0 - age), -high * (1.0 - age * age))).round()
			# kurzer Schweif, dann das Korn
			draw_rect(Rect2(at + Vector2(0, -5), Vector2(1, 4)), Color(0.75, 0.85, 1.0, 0.35))
			draw_rect(Rect2(at, Vector2.ONE * (3.0 if big else 2.0)), Color(0.62, 0.72, 0.88))
			draw_rect(Rect2(at, Vector2.ONE * (2.0 if big else 1.0)), Color(0.96, 0.98, 1.0))
		else:
			var hop := (age - 1.0) / 0.6
			for side: float in [-1.0, 1.0]:
				draw_rect(Rect2((ground + Vector2(side * hop * 5.0, -sin(hop * PI) * 5.0)).round(), Vector2.ONE),
					Color(0.92, 0.96, 1.0, 1.0 - hop))


const BROOM := preload("res://assets/eigen/fight/spells/broom.png")
const BROOM_FRAMES := 9
## Anteil eines Schlags fürs Ausholen; danach saust der Besen herab und bleibt kurz liegen
const BROOM_BACKSWING := 0.45
const BROOM_HIT := 0.65


## Radau: der Besen holt aus und schlägt zu, dreimal von wechselnden Seiten (`tools/zauber_grafik.py`, je Winkel ein Bild)
func _draw_broom() -> void:
	var strike := t * 3.0
	var right := int(strike) % 2 == 0
	var side := 1.0 if right else -1.0
	var part := fposmod(strike, 1.0)
	var swing := 0.0
	if part < BROOM_BACKSWING:
		swing = 0.25 * (1.0 - part / BROOM_BACKSWING)
	else:
		swing = clampf((part - BROOM_BACKSWING) / (BROOM_HIT - BROOM_BACKSWING), 0.0, 1.0)
	var alpha := minf(1.0, part * 8.0) * clampf((1.0 - part) * 8.0, 0.0, 1.0)
	draw_frame(self, BROOM, BROOM_FRAMES, roundi(swing * (BROOM_FRAMES - 1)), Vector2(side * 24.0, -26.0), Color(1, 1, 1, alpha), not right)
	if part > BROOM_HIT:
		var burst := (part - BROOM_HIT) / (1.0 - BROOM_HIT)
		for i in 7:
			PixelGlyphs.draw(self, "spark" if i % 2 == 0 else "dot", Vector2(0, -24) + Vector2.from_angle(i * TAU / 7.0 + strike)
				* burst * 16.0, Color(1.0, 0.95, 0.5, 1.0 - burst))


## Dunkle Wolke (Hagelschlag) über dem Feld
func _draw_cloud() -> void:
	var grown := clampf(t * 4.0, 0.0, 1.0)
	for i in 16:
		var at := Vector2((pick(i, 1) - 0.5) * 64.0 * grown + sin(t * 5.0 + i) * 2.0, (pick(i, 2) - 0.5) * 12.0)
		var radius := roundf(5.0 + 6.0 * pick(i, 3))
		var shade := 0.2 + 0.22 * pick(i, 4)
		for row in range(-int(radius) / 2, int(radius) / 2 + 1):
			var half := roundf(sqrt(maxf(0.0, 1.0 - pow(row * 2.0 / radius, 2.0))) * radius)
			draw_rect(Rect2((at + Vector2(-half, row)).round(), Vector2(half * 2.0, 1)), Color(shade, shade, shade * 1.25, 0.6 * _fade()))


## Leuchtende Ranken rund um ein Feld (Hexenknoten), `grown` 0 … 1; auch als Dauerzustand (`StatusVisuals`)
static func draw_vines(canvas: CanvasItem, grown: float, alpha: float) -> void:
	for i in 7:
		var foot := Vector2.from_angle(i * TAU / 7.0) * Vector2(9.0, 4.0)
		var length := int(grown * (12.0 + 8.0 * pick(i, 1)))
		for step in length:
			var at := foot * (1.0 - step * 0.02) + Vector2(sin(step * 0.55 + i) * 2.5, -step)
			var color := Color(0.35, 0.95, 0.35) if step % 4 == 0 else Color(0.12, 0.5, 0.16)
			canvas.draw_rect(Rect2(at.round(), Vector2.ONE), Color(color, alpha))
			if step % 6 == 5:
				canvas.draw_rect(Rect2((at + Vector2(1 if i % 2 == 0 else -2, 0)).round(), Vector2(2, 1)), Color(0.5, 1.0, 0.4, alpha))
