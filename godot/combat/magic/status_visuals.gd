class_name StatusVisuals
extends Node2D
## Dauerzustände einer Kampffigur sichtbar machen (moderne Zauberdarstellung): Umriss und Färbung über `FigureHull`, kleine
## Zeichen über dem Kopf, Ketten, Ranken, Trugbilder, Nachbilder. Liest nur `statuses` und `modifiers` der Figur und
## braucht deshalb weder Meldungen der Regeln noch einen Platz im Spielstand. `SpellVisuals` legt je Figur einen Knoten an.

const NODE_NAME := ^"StatusVisuals"
## Quellen von Werteänderungen, an denen ein Zauber zu erkennen ist (`FightFigure.add_modifier`)
const CONFUSION := &"confusion"
const LEADEN := &"leaden"
const ARMATRUTZ := &"armatrutz"
const VIOLET := Color(0.75, 0.35, 1.0)
const ROSE := Color(1.0, 0.62, 0.66)
const GREEN := Color(0.4, 0.95, 0.45)
const GOLD := Color(1.0, 0.85, 0.3)
## Nachbilder beim Axxeleratus: Abstand und Dauer in Sekunden
const TRAIL_STEP := 0.05
const TRAIL_SECONDS := 0.28
const GOLD_BAR := preload("res://assets/eigen/fight/spells/gold_bar.png")
const GOLD_BAR_FRAMES := 6
## Chamäleoni: Deckung der Figur schwankt um diesen Wert
const CHAMELEON_OPACITY := 0.65
const CHAMELEON_SWING := 0.15
## Duplicatus: Das Trugbild tritt in wechselnde Richtungen heraus (nie weiter als so) und verschmilzt wieder
const TWIN_WAYS: Array[Vector2] = [Vector2(-9, 1), Vector2(8, -2), Vector2(-6, -4), Vector2(9, 2), Vector2(-8, 3), Vector2(6, -4)]
const TWIN_SECONDS := 2.6
## Ab dieser Breite der Füße (Pixel) gilt eine Figur als breit: Vierbeiner und Zweifeldgegner werden vorn und hinten
## gefesselt
const WIDE_STANCE := 26
## Höhe der Kette über den Sohlen
const ANKLE := 5.0

var figure: FightFigure
## Zeichnet hinter der Figur (Trugbilder, Nachbilder, Schatten)
var _back: Node2D
var _active := {}
var _time := 0.0
var _trail: Array[Dictionary] = []
var _trail_wait := 0.0


static func of(target: FightFigure) -> StatusVisuals:
	return target.get_node_or_null(NODE_NAME) as StatusVisuals


## Knoten der Figur anlegen, abgleichen bzw. entfernen
static func sync(target: FightFigure, modern: bool) -> void:
	var node := of(target)
	var wanted := active_states(target) if modern and target.is_alive() else {}
	if node == null:
		if wanted.is_empty():
			return
		node = StatusVisuals.new()
		node.name = NODE_NAME.get_concatenated_names()
		node.figure = target
		target.add_child(node)
	if wanted != node._active:
		node._active = wanted
		node._apply_hull()


## Die sichtbaren Zustände: Name → true
static func active_states(target: FightFigure) -> Dictionary:
	var out := {}
	if target.has_status(&"petrified") or target.has_status(&"fly_agaric"):
		return out   # eigene Figur des Originals
	for status: StringName in [&"bewitched", &"pacified", &"banned", &"fleeing", &"greedy", &"asleep", &"dancing", &"blinded",
			&"axxeleratus", &"berserk", &"duplicatus", &"duplicatus2", &"chameleon", &"fire_ward", &"knotted",
			&"concentrating", &"ecliptifactus"]:
		if target.statuses.has(status):
			out[status] = true
	if not out.has(&"fire_ward") and target is FightHeroSlot and (target as FightHeroSlot).hero != null \
			and (target as FightHeroSlot).hero.has_spell_state(TimedEffect.Kind.FIRE_WARD):
		out[&"fire_ward"] = true
	for m in target.modifiers:
		var source := StringName(str(m.get("source", "")))
		if source in [CONFUSION, LEADEN, ARMATRUTZ]:
			out[source] = true
	if out.has(&"pacified") and target is FightEnemy and (target as FightEnemy).enemy.is_animal:
		out[&"tame"] = true
	return out


func _ready() -> void:
	z_index = 1
	_back = Node2D.new()
	_back.name = "Back"
	_back.show_behind_parent = true
	_back.draw.connect(_draw_back)
	# eigener Elternknoten: die Zeichen liegen über allen Figuren, die Trugbilder nur hinter der eigenen
	figure.add_child.call_deferred(_back)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(_back):
			_back.queue_free())


## Umriss, Färbung und Deckung: der wichtigste Zustand gibt die Farbe
func _apply_hull() -> void:
	var hull := FigureHull.of(figure)
	var rim := Color(0, 0, 0, 0)
	var pulse := 0.0
	var tint := Color(0, 0, 0, 0)
	if _active.has(&"bewitched"):
		rim = Color(VIOLET, 0.95)
		pulse = 3.0
	elif _active.has(&"berserk"):
		rim = Color(1.0, 0.15, 0.08, 1.0)
		pulse = 7.0
	elif _active.has(&"tame"):
		rim = Color(GREEN, 0.6)
		pulse = 1.6
	elif _active.has(&"pacified"):
		rim = Color(ROSE, 0.65)
		pulse = 1.6
	elif _active.has(&"axxeleratus"):
		rim = Color(GOLD, 0.55)
		pulse = 9.0
	if _active.has(&"berserk"):
		tint = Color(1.0, 0.3, 0.2, 0.25)
	elif _active.has(&"chameleon"):
		tint = Color(0.5, 0.6, 0.35, 0.35)
	hull.set_shader_parameter(&"rim_color", rim)
	hull.set_shader_parameter(&"rim_pulse", pulse)
	hull.set_shader_parameter(&"tint", tint)
	hull.set_shader_parameter(&"opacity", CHAMELEON_OPACITY if _active.has(&"chameleon") else 1.0)
	hull.set_shader_parameter(&"scales", 0.75 if _active.has(ARMATRUTZ) else 0.0)
	hull.set_shader_parameter(&"flames", 0.4 if _active.has(&"fire_ward") else 0.0)
	queue_redraw()
	if _back != null:
		_back.queue_redraw()


func _process(delta: float) -> void:
	if _active.is_empty() and _trail.is_empty():
		return
	_time += delta
	if _active.has(&"chameleon"):
		FigureHull.of(figure).set_shader_parameter(&"opacity", CHAMELEON_OPACITY + CHAMELEON_SWING * sin(_time * 2.2))
	for ghost in _trail.duplicate():
		ghost.age += delta
		if ghost.age > TRAIL_SECONDS:
			_trail.erase(ghost)
	if _active.has(&"axxeleratus") and figure.is_playing():
		_trail_wait -= delta
		if _trail_wait <= 0.0:
			_trail_wait = TRAIL_STEP
			_trail.append({"image": _image(), "at": figure.position + figure.offset, "age": 0.0})
	queue_redraw()
	_back.queue_redraw()


func _image() -> Texture2D:
	var frames := figure.sprite_frames
	if frames == null or not frames.has_animation(figure.animation) or frames.get_frame_count(figure.animation) == 0:
		return null
	return frames.get_frame_texture(figure.animation, mini(figure.frame, frames.get_frame_count(figure.animation) - 1))


## Trugbild neben der Figur; im Wasser nur, was darüber ragt
func _draw_twin(image: Texture2D, shift: Vector2) -> void:
	var size := image.get_size()
	if FightWaterline.depth(figure) > 0.0:
		size.y = clampf(FightWaterline.SURFACE - figure.offset.y, 0.0, size.y)
	_back.draw_texture_rect_region(image, Rect2(figure.offset + shift, size), Rect2(Vector2.ZERO, size), Color(0.75, 0.85, 1.0, 0.6))


func _draw_back() -> void:
	if not figure.is_alive():
		return
	for ghost in _trail:
		if ghost.image != null:
			_back.draw_texture(ghost.image, ghost.at - figure.position,
				Color(1.0, 0.85, 0.35, 0.4 * (1.0 - ghost.age / TRAIL_SECONDS)))
	var image := _image()
	if image != null and (_active.has(&"duplicatus") or _active.has(&"duplicatus2")):
		_draw_twin(image, twin_offset(_time))
		if _active.has(&"duplicatus2"):
			_draw_twin(image, twin_offset(_time + TWIN_SECONDS * 1.5))
	if _active.has(&"banned"):
		_draw_chains(_back, true)
	# wabernder Schatten nur beim Ecliptifactus aus DSA2; nach Regelwerk kämpft eine schwarze Figur mit
	if _active.has(&"ecliptifactus"):
		var reach := 15.0 + 3.0 * sin(_time * 4.0)
		for row in range(-6, 7):
			var half := roundf(sqrt(maxf(0.0, 1.0 - pow(row / 6.5, 2.0))) * reach)
			_back.draw_rect(Rect2(-half, row, half * 2.0, 1), Color(0.02, 0.0, 0.06, 0.75))


## Lage des Trugbilds: heraus, wieder hinein, dann in eine andere Richtung
static func twin_offset(time: float) -> Vector2:
	var turn := time / TWIN_SECONDS
	return (TWIN_WAYS[int(turn) % TWIN_WAYS.size()] * sin(fposmod(turn, 1.0) * PI)).round()


func _draw() -> void:
	if not figure.is_alive() or _active.is_empty():
		return
	var high := FigureHull.height(figure)
	if _active.has(&"knotted"):
		SpellEffect.draw_vines(self, 1.0, 0.95)
	if _active.has(&"banned"):
		_draw_chains(self, false)
	if _active.has(&"concentrating"):   # der Schatten sammelt sich noch
		_draw_orbit(["block", "dot"], 8, 15.0, 5.0, 3.0, 2.4, [Color(0.05, 0.0, 0.1), Color(0.22, 0.13, 0.34)])
	if _active.has(&"dancing"):
		_draw_orbit(["note", "note2"], 4, 15.0, 5.0, high * 0.75, 1.6,
			[Color(1.0, 0.4, 0.5), Color(0.4, 0.8, 1.0), Color(1.0, 0.9, 0.35), Color(0.55, 1.0, 0.5)])
	if _active.has(&"blinded"):
		_draw_orbit(["star"], 3, 8.0, 2.5, high + 2.0, 3.2, [Color(1.0, 0.97, 0.65)])
	if _active.has(&"asleep"):
		for i in 3:
			var age := fposmod(_time * 0.45 + i / 3.0, 1.0)
			PixelGlyphs.draw(self, "z" if age > 0.45 else "z_small", Vector2(4.0 + age * 9.0, -high * 0.8 - age * 16.0),
				Color(0.75, 0.85, 1.0, minf(1.0, (1.0 - age) * 3.0)))
	# Zeichen nebeneinander über dem Kopf
	var signs: Array = []
	if _active.has(&"bewitched"):
		signs.append(["eyes", VIOLET])
	if _active.has(&"tame"):
		signs.append(["paw", GREEN])
	elif _active.has(&"pacified"):
		signs.append(["heart", Color(1.0, 0.4, 0.5)])
	if _active.has(CONFUSION):
		signs.append(["spiral", Color(0.95, 0.85, 1.0)])
	if _active.has(LEADEN):
		signs.append(["weight", Color(0.62, 0.68, 0.78)])
	if _active.has(&"greedy") and _active.has(&"fleeing"):
		signs.append(["gold_bar", Color.WHITE])
	elif _active.has(&"fleeing"):
		signs.append(["drop", Color(0.55, 0.8, 1.0)])
	for i in signs.size():
		var at := Vector2((i - (signs.size() - 1) / 2.0) * 10.0, -high - 7.0 + roundf(sin(_time * 2.5 + i) * 1.4))
		if signs[i][0] == "spiral":
			draw_set_transform(at.round(), floorf(_time * 5.0) * PI / 2.0)
			PixelGlyphs.draw(self, "spiral", Vector2.ZERO, signs[i][1])
			draw_set_transform(Vector2.ZERO)
		elif signs[i][0] == "gold_bar":
			SpellEffect.draw_frame(self, GOLD_BAR, GOLD_BAR_FRAMES, int(_time * 7.0) % GOLD_BAR_FRAMES, at - Vector2(0, 2))
		else:
			PixelGlyphs.draw(self, signs[i][0], at, signs[i][1])


## Zeichen auf einer flachen Bahn in der Höhe `high`
func _draw_orbit(shapes: Array, count: int, wide: float, deep: float, high: float, speed: float, colors: Array) -> void:
	for i in count:
		var angle := _time * speed + i * TAU / count
		var behind := sin(angle) < -0.3
		PixelGlyphs.draw(self, shapes[i % shapes.size()], Vector2(cos(angle) * wide, sin(angle) * deep - high),
			Color(colors[i % colors.size()], 0.45 if behind else 1.0))


## Leuchtende Kette eng um die Füße, nicht größer als die Figur: `behind` zeichnet den hinteren Bogen (hinter der Figur),
## sonst den vorderen. Breite und Lage kommen aus dem Bild der Figur; Vierbeiner und Zweifeldgegner bekommen je eine
## Schlinge vorn und hinten, dazwischen hängt die Kette durch.
func _draw_chains(canvas: CanvasItem, behind: bool) -> void:
	var stance := _stance()
	var glow := 0.8 + 0.2 * sin(_time * 3.0)
	var wide := stance.size.x >= WIDE_STANCE
	var half := clampf(stance.size.x / 2.0 + 1.0, 5.0, 11.0) if not wide else clampf(stance.size.x * 0.17, 5.0, 9.0)
	var middles: Array[float] = [stance.get_center().x]
	if wide:
		middles = [stance.position.x + half, stance.end.x - half]
	for middle in middles:
		var last := Vector2.INF
		var steps := int(half * 2.0)
		for i in steps + 1:
			var angle := PI * i / steps
			var at := Vector2(middle - cos(angle) * half, stance.end.y - ANKLE + sin(angle) * half * (-0.4 if behind else 0.4)).round()
			if at != last:
				_draw_link(canvas, at, i, glow * (0.7 if behind else 1.0))
			last = at
	if wide and not behind:
		var from := middles[0] + half
		var to := middles[1] - half
		for x in range(int(from), int(to) + 1):
			var part := (x - from) / maxf(to - from, 1.0)
			_draw_link(canvas, Vector2(x, roundf(stance.end.y - ANKLE + sin(part * PI) * 4.0)), x, glow)


## Kettenglied: abwechselnd ein breites helles und ein schmales dunkles Stück, mit dunklem Rand
func _draw_link(canvas: CanvasItem, at: Vector2, i: int, glow: float) -> void:
	var broad := posmod(i, 4) < 2
	canvas.draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 4 if broad else 3)), Color(0.05, 0.03, 0.0, 0.9))
	canvas.draw_rect(Rect2(at, Vector2(1, 2 if broad else 1)),
		Color(glow, 0.9 * glow, 0.5 * glow) if broad else Color(0.8 * glow, 0.62 * glow, 0.28 * glow))


static var _stances := {}


## Bereich der Füße im Bild der Figur, vom Fußpunkt aus gemessen (die untersten Pixelzeilen mit deckenden Pixeln)
func _stance() -> Rect2:
	var image := _image()
	if image == null:
		return Rect2(-7, -8, 14, 8)
	if not _stances.has(image):
		var pixels := image.get_image()
		if pixels.is_compressed():
			pixels.decompress()
		var used := pixels.get_used_rect()
		var feet := pixels.get_region(Rect2i(0, maxi(used.end.y - 9, 0), pixels.get_width(), 9)).get_used_rect()
		# das Bild eines Atlasausschnitts kommt ohne seinen durchsichtigen Rand
		var margin := (image as AtlasTexture).margin.position if image is AtlasTexture else Vector2.ZERO
		_stances[image] = Rect2(margin + Vector2(feet.position.x, used.end.y - 9), Vector2(feet.size.x, 9))
	var stance: Rect2 = _stances[image]
	return Rect2(stance.position + figure.offset - Vector2(0, FightWaterline.depth(figure)), stance.size)
