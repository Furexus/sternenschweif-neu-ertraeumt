class_name SpellVisuals
extends Node
## Moderne Darstellung der Kampfzauber (`Settings.spell_style`, Optionen → Bild; Entwurf und Übersicht:
## `docs/analyse/6_ENTWURF_ZAUBERDARSTELLUNG.md`). Je Spruch eine kleine Folge aus Code-Effekten: `SpellEffect` (Teilchen,
## Ringe, Säulen, Blitz), `spell_beam.gdshader` (Flammenlanze, Druckwelle) und `FigureHull` (Shader auf der Figur). Was
## länger wirkt, zeigt `StatusVisuals`. Die Figuren behalten ihre Animationen: Zauberfolge und „getroffen“ kommen aus den
## Originaldaten. Reine Anzeige, keine Regel und kein Regelwürfel.

const BEAM_SHADER := preload("res://combat/magic/spell_beam.gdshader")
const NIGHT_SHADER := preload("res://combat/magic/night.gdshader")
## Monsterspruch → Heldenspruch mit demselben Bild
const MONSTER_SPELLS := {1: 5, 2: 7, 3: 8, 4: 12, 5: 27, 6: 33, 7: 49, 8: 51, 9: 52, 10: 53, 11: 54, 12: 56, 13: 62, 14: 72}
## Eigenschaft steigern: Farbe der Säule und Kürzel
const ATTRIBUTE_COLORS := {63: Color(1.0, 0.5, 0.75), 65: Color(0.3, 0.9, 0.85), 66: Color(1.0, 0.92, 0.35),
	67: Color(0.7, 0.45, 1.0), 68: Color(1.0, 0.6, 0.2), 69: Color(0.4, 0.6, 1.0), 70: Color(1.0, 0.3, 0.25)}
const FIRE := [Color(1.0, 0.95, 0.6), Color(1.0, 0.7, 0.2), Color(0.95, 0.35, 0.08)]
const SMOKE := [Color(0.35, 0.33, 0.36, 0.8), Color(0.5, 0.48, 0.5, 0.7), Color(0.22, 0.2, 0.24, 0.8)]
const TELEPORT := [Color(0.55, 0.8, 1.0), Color(0.9, 0.97, 1.0), Color(0.45, 0.5, 1.0)]
const SHADOW := [Color(0.05, 0.0, 0.1, 0.9), Color(0.2, 0.12, 0.3, 0.8)]
## Eigene Pixelgrafiken (`tools/zauber_grafik.py`), immer 1:1
const EYE := preload("res://assets/eigen/fight/spells/eye.png")
const RETICLE := preload("res://assets/eigen/fight/spells/reticle.png")
const WEIGHT := preload("res://assets/eigen/fight/spells/weight.png")
const EVIL_EYES := preload("res://assets/eigen/fight/spells/evil_eyes.png")
const SKULL := preload("res://assets/eigen/fight/spells/horriphobus_skull.png")
const HAIL_HEIGHT := 74.0
const NIGHT_FADE := 0.8
const MAX_LIGHTS := 32

var screen: FightScreen
var _recipes := {}
var _night: Polygon2D


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen
	name = "SpellVisuals"
	_recipes = {
		1: _break_control, 4: _destroy_illusion, 5: _end_transformation, 6: _bind, 7: _bannbaladin, 8: _evil_eye,
		9: _great_greed, 10: _great_confusion, 11: _beasts.bind("paw"), 12: _horriphobus, 13: _robbery,
		15: _beasts.bind("blossom"), 16: _somnigravis, 17: _zwingtanz, 18: _furor, 19: _banish_spirits, 21: _heptagon, 22: _crows,
		23: _skelettarius, 24: _elementals, 27: _axxeleratus, 33: _balsam, 34: _saliva, 35: _klarum, 38: _adleraug,
		40: _properties, 41: _exposami, 45: _chamaeleoni, 46: _duplicatus, 48: _witch_knot, 49: _lightning,
		50: _ecliptifactus, 51: _iron_rust, 52: _fulminictus, 53: _ignifaxius, 54: _plumbumbarum, 55: _racket,
		56: _sap_of_strength, 57: _sharp_eye, 61: _arcano, 62: _armatrutz, 64: _fire_ward, 71: _hail_cloud, 72: _paralysis,
		73: _salander, 78: _burn, 80: _darkness,
	}
	_recipes[31] = _transversalis
	for number: int in ATTRIBUTE_COLORS:
		_recipes[number] = _raise.bind(ATTRIBUTE_COLORS[number])


## Moderne Darstellung gewählt?
static func modern() -> bool:
	return Settings.spell_style == Settings.SpellStyle.MODERN


func has_recipe(spell: Spell) -> bool:
	return _recipes.has(_number(spell))


static func _number(spell: Spell) -> int:
	return MONSTER_SPELLS.get(spell.number, 0) if spell.monster else spell.number


## Dauerzustände und Dunkelheit laufend mit dem Stand des Kampfs abgleichen
func _process(delta: float) -> void:
	if screen.battlefield == null:
		return
	var on := modern()
	for group: String in ["%Enemies", "%Heroes"]:
		for node in screen.battlefield.get_node(group).get_children():
			StatusVisuals.sync(node as FightFigure, on)
	_update_night(delta, on)


# --- Ablauf ----------------------------------------------------------------------------------

## Effekt eines Spruchs nach der Zauberfolge; misslungen verpuffen Funken in der Hand des Zaubernden. Beim „Kampf
## berechnen“ entfällt alles.
func play(context: Dictionary, success: bool) -> void:
	if screen.calculating:
		return
	if not success:
		await _spark(context.caster, "particles", {"mode": "burst", "count": 10, "width": 26.0, "gravity": 12.0, "life": 0.7,
			"shapes": ["dot", "dot", "spark"], "colors": [Color(0.6, 0.65, 0.8), Color(0.4, 0.42, 0.5)]}, 0.5, 0.75).finished
		return
	await _recipes[_number(context.spell)].call(context)


## Beschworenes Wesen steigt aus dem Boden: Rauch, die Figur erscheint von unten nach oben
func summon(figure: FightFigure, colors: Array = []) -> void:
	if figure == null or screen.calculating:
		return
	if colors.is_empty():
		colors = SMOKE
		var enemy := figure as FightEnemy
		if enemy != null and enemy.is_fire_spirit():
			colors = FIRE
		elif enemy != null and enemy.is_zombie():
			colors = [Color(0.3, 0.7, 0.3, 0.6), Color(0.35, 0.3, 0.2, 0.8)]
	var wide := figure.is_wide()
	if wide:   # Erzdämon (A31): das Brett bebt, er steigt aus dem Feuer
		colors = FIRE
		_quake()
		_at_foot(figure, "ring", {"from_radius": 6.0, "radius": 44.0, "thick": 2.0, "ground": true, "colors": FIRE}, 1.2)
	var hull := FigureHull.of(figure)
	hull.set_shader_parameter(&"reveal", 0.0)
	_at_foot(figure, "particles", {"mode": "rise", "count": 110 if wide else 40, "width": 62.0 if wide else 30.0,
		"height": 74.0 if wide else 34.0, "life": 0.5, "shapes": ["block", "dot"], "colors": colors}, 1.1)
	var tween := figure.create_tween()
	tween.tween_property(hull, "shader_parameter/reveal", FigureHull.height(figure) + 6.0, _seconds(0.9)).from(0.0)
	await tween.finished
	hull.set_shader_parameter(&"reveal", FigureHull.DEFAULTS[&"reveal"])


## Das Brett bebt kurz
func _quake() -> void:
	var board := _board()
	var rest := board.position
	var tween := board.create_tween()
	for i in 10:
		tween.tween_property(board, "position", rest + Vector2(SpellEffect.pick(i, 1) * 6.0 - 3.0, SpellEffect.pick(i, 2) * 4.0 - 2.0).round(),
			_seconds(0.07))
	tween.tween_property(board, "position", rest, _seconds(0.07))


## Dauer im Kampftempo
func _seconds(seconds: float) -> float:
	return seconds / maxf(Settings.fight_animation_factor(screen._computer_fight()), 0.1)


func _board() -> Node2D:
	return screen.battlefield.get_node("%Board")


## Effekt am Feld (Fußpunkt); `ground` legt ihn unter die Figuren
func _at_field(field: Vector2i, kind: String, values: Dictionary, seconds: float, lift := 0.0) -> SpellEffect:
	return _at_point(FightFigure.cell_to_board(field), kind, values, seconds, lift)


func _at_point(point: Vector2, kind: String, values: Dictionary, seconds: float, lift := 0.0) -> SpellEffect:
	var ground: bool = values.get("ground", false)
	var effect := SpellEffect.start(_board(), StringName(kind), point + Vector2(0, -lift),
		_seconds(seconds), values)
	if ground:
		_board().move_child(effect, screen.battlefield.get_node("%Grid").get_index() + 1)
	return effect


func _at_foot(figure: FightFigure, kind: String, values: Dictionary, seconds: float) -> SpellEffect:
	return _at_point(figure.foot(), kind, values, seconds)


## Effekt auf der Figur in `part` ihrer Höhe (0 Fuß, 1 Kopf)
func _spark(figure: FightFigure, kind: String, values: Dictionary, seconds: float, part := 0.55) -> SpellEffect:
	return _at_point(figure.foot(), kind, values, seconds, FigureHull.height(figure) * part)


## Höhe über dem Boden, auf die ein Strahl zielt
func _aim(context: Dictionary) -> Vector2:
	var target: FightFigure = screen._figure_at(context.field)
	if target != null and target.is_wide():
		return target.foot() + Vector2(0, -FigureHull.height(target) * 0.55)
	return FightFigure.cell_to_board(context.field) + Vector2(0, -(FigureHull.height(target) * 0.55 if target != null else 6.0))


func _hand(figure: FightFigure) -> Vector2:
	return figure.foot() + Vector2(0, -FigureHull.height(figure) * 0.7)


## „Getroffen“ aus den Originaldaten (nur Sprüche, die sie schon immer zeigen, und der Drache)
func _hit(context: Dictionary) -> void:
	var target: FightFigure = context.target
	if target != null and (context.spell.display == 0 or target is DragonEnemy):
		await target.perform("magic_hit", screen.action_fps)


## Kurzer Farbschein auf der Figur
func _flash(figure: FightFigure, color: Color, seconds := 0.45, strength := 0.9) -> void:
	if figure == null:
		return
	var hull := FigureHull.of(figure)
	hull.set_shader_parameter(&"flash_color", color)
	figure.create_tween().tween_property(hull, "shader_parameter/flash", 0.0, _seconds(seconds)).from(strength)


## Leuchtende Kugel mit Schweif vom Zaubernden zum Ziel (nur über Abstand)
func _orb(context: Dictionary, colors: Array, shapes: Array = ["spark", "dot"], arc := 0.0) -> void:
	if context.field == context.caster.cell:
		return
	var from := _hand(context.caster)
	var way := _aim(context) - from
	var seconds := clampf(way.length() / 260.0, 0.18, 0.6)
	var effect := SpellEffect.start(_board(), &"particles", from, _seconds(seconds + 0.12), {"mode": "travel", "to": way,
		"count": 26, "width": 9.0, "life": 0.62, "shapes": shapes, "colors": colors, "arc": arc})
	await effect.finished


## Strahl (Flammenlanze oder Druckwelle) zwischen zwei Brettpunkten; wartet, bis er das Ziel erreicht
func _beam(from: Vector2, to: Vector2, width: float, wave: bool) -> void:
	var margin := Vector2.ONE * (width * 2.0 + 20.0)
	var area := Rect2(from, Vector2.ZERO).expand(to)
	area = Rect2(area.position - margin, area.size + margin * 2.0)
	var beam := Polygon2D.new()
	beam.polygon = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)])
	var shader_material := ShaderMaterial.new()
	shader_material.shader = BEAM_SHADER
	var start_values := {&"from_point": from, &"to_point": to, &"head": 0.0, &"tail": 0.0, &"width": width,
		&"wave": 1.0 if wave else 0.0}
	for key: StringName in start_values:
		shader_material.set_shader_parameter(key, start_values[key])
	beam.material = shader_material
	beam.z_index = 1
	_board().add_child(beam)
	var travel := _seconds(clampf(from.distance_to(to) / 340.0, 0.15, 0.5))
	var tween := beam.create_tween()
	tween.tween_property(shader_material, "shader_parameter/head", 1.0, travel)
	tween.finished.connect(func() -> void:
		var end := beam.create_tween()
		# die Druckwelle läuft aus, die Flamme endet am Ziel
		if wave:
			end.tween_property(shader_material, "shader_parameter/head", 1.3, _seconds(0.12))
		else:
			end.tween_interval(_seconds(0.3))
		end.tween_property(shader_material, "shader_parameter/tail", 1.3 if not wave else 1.0, _seconds(0.3))
		end.tween_callback(beam.queue_free))
	await tween.finished


func _wait(seconds: float) -> void:
	await screen.get_tree().create_timer(_seconds(seconds)).timeout


# --- Schaden ---------------------------------------------------------------------------------

## 53 Ignifaxius: Flammenlanze, breiter mit der Stufe; am Ziel Stichflamme und Glut. Wirft das Spiegelamulett ihn
## zurück, kommt die Lanze wieder.
func _ignifaxius(context: Dictionary) -> void:
	var width: float = 4.0 + minf(context.caster.level(), 12) * 0.5
	var hand := _hand(context.caster)
	var aim := _aim(context)
	await _beam(hand, aim, width, false)
	if context.target == context.caster and context.field != context.caster.cell:
		_flash(screen._figure_at(context.field), Color(0.8, 0.9, 1.0))
		await _beam(aim, hand, width, false)
	var target: FightFigure = context.target
	if target == null:   # auf ein Fass: ob es Feuer fängt, zeigt `FightTerrain`
		return
	_flash(target, Color(1.0, 0.6, 0.15), 0.7)
	var foot := target.foot()
	_beam(foot + Vector2(0, 3), foot + Vector2(0, -44), width + 5.0, false)
	_at_foot(target, "particles", {"mode": "rise", "count": 70, "width": 28.0, "height": 56.0, "life": 0.45,
		"shapes": ["block", "dot", "dot"], "colors": FIRE}, 0.9)
	_at_foot(target, "particles", {"mode": "rise", "count": 26, "width": 30.0, "height": 7.0, "life": 0.5, "ground": true,
		"shapes": ["dot"], "colors": [Color(0.9, 0.3, 0.05), Color(0.6, 0.12, 0.03)]}, 2.0)
	await _hit(context)
	await _wait(0.35)


## 52 Fulminictus: nur die Luft flimmert, das Ziel wird kurz hell
func _fulminictus(context: Dictionary) -> void:
	await _beam(_hand(context.caster), _aim(context), 10.0, true)
	_flash(context.target, Color(0.9, 0.95, 1.0), 0.4, 0.75)
	_spark(context.target, "ring", {"radius": 26.0, "colors": [Color(0.85, 0.92, 1.0, 0.7)]}, 0.35)
	await _hit(context)


## 49 Blitz: ein kleiner weißer Blitz wandert zum Ziel, die Figur flackert anfangs weiß (Nutzervorgabe: kein Aufleuchten
## des ganzen Bilds)
func _lightning(context: Dictionary) -> void:
	var hand := _hand(context.caster)
	var way := _aim(context) - hand
	await SpellEffect.start(_board(), &"bolt", hand, _seconds(clampf(way.length() / 260.0, 0.25, 0.6)), {"to": way}).finished
	_flicker(context.target)
	_spark(context.target, "particles", {"mode": "burst", "count": 12, "width": 34.0, "life": 0.6,
		"shapes": ["spark", "dot"], "colors": [Color.WHITE, Color(0.7, 0.85, 1.0)]}, 0.4)
	await _hit(context)


## Weißes Flackern: viermal kurz weiß, immer schwächer
func _flicker(figure: FightFigure) -> void:
	var hull := FigureHull.of(figure)
	hull.set_shader_parameter(&"flash_color", Color.WHITE)
	var tween := figure.create_tween()
	for strength: float in [1.0, 0.95, 0.8, 0.6]:
		tween.tween_callback(hull.set_shader_parameter.bind(&"flash", strength))
		tween.tween_interval(_seconds(0.07))
		tween.tween_callback(hull.set_shader_parameter.bind(&"flash", 0.0))
		tween.tween_interval(_seconds(0.07))


## 22 Krähenruf: der Schwarm fällt ein, Federn bleiben kurz liegen
func _crows(context: Dictionary) -> void:
	_at_field(context.field, "swarm", {"count": 10 + mini(context.caster.level(), 10)}, 2.4)
	await _wait(0.8)
	_at_field(context.field, "particles", {"mode": "fall", "count": 14, "width": 46.0, "height": 44.0, "life": 0.6, "sway": 5.0,
		"shapes": ["feather"], "colors": [Color(0.2, 0.19, 0.27), Color(0.32, 0.3, 0.4)]}, 2.2)
	_flash(context.target, Color(0.7, 0.05, 0.05), 0.4, 0.5)
	await _wait(1.0)


## 55 Radau: der Hexenbesen schlägt zu
func _racket(context: Dictionary) -> void:
	_at_field(context.field, "particles", {"mode": "orbit", "count": 22, "width": 40.0, "height": 34.0, "turns": 2.0,
		"life": 0.7, "shapes": ["dot", "block"], "colors": [Color(0.75, 0.65, 0.5, 0.7), Color(0.55, 0.48, 0.38, 0.7)]}, 1.8)
	var seconds := 1.8
	_at_field(context.field, "broom", {}, seconds)
	await _wait(seconds / 3.0 * SpellEffect.BROOM_HIT)
	for i in 3:
		_flash(context.target, Color(1.0, 0.9, 0.5), 0.2, 0.5)
		await _wait(seconds / 3.0 if i < 2 else seconds / 3.0 * (1.0 - SpellEffect.BROOM_HIT))


## 71 Hagelschlag: dunkle Wolke, danach fällt der Hagel (`FightMagicView.show_hail`)
func _hail_cloud(context: Dictionary) -> void:
	_at_field(context.field, "cloud", {}, 3.4, HAIL_HEIGHT)
	await _wait(0.6)


## Die Körner fallen aus der Wolke auf alle getroffenen Felder
func hail(field: Vector2i, reach: float, seconds: float) -> void:
	await SpellEffect.start(_board(), &"hail", FightFigure.cell_to_board(field), seconds,
		{"reach": reach, "height": HAIL_HEIGHT}).finished


## Ein Pulverfass explodiert (`FightTerrain`): Blitz, Feuerball, Druckwelle bis `radius` Felder, Splitter und Rauch
func blast(field: Vector2i, radius: int) -> void:
	Audio.play_fx(Fx.THUNDER)
	_quake()
	var reach := radius * 14.0
	_at_field(field, "ring", {"radius": reach, "ground": true, "colors": [Color(1.0, 0.85, 0.4), Color(1.0, 0.5, 0.1)]}, 0.5)
	_at_field(field, "particles", {"mode": "burst", "count": 90, "width": reach * 1.7, "life": 0.6,
		"shapes": ["block", "block", "dot"], "colors": FIRE}, 0.7, 8.0)
	_at_field(field, "particles", {"mode": "burst", "count": 34, "width": reach * 2.2, "life": 0.7,
		"shapes": ["block", "dot"], "colors": [Color(0.35, 0.18, 0.08), Color(0.2, 0.1, 0.05), Color(0.5, 0.5, 0.56)]}, 0.9, 10.0)
	_at_field(field, "fireball", {"reach": reach}, 1.5)
	for figure in screen.battlefield.figures_on_board():
		if (figure.cell - field).length() <= radius + 0.3:
			_flash(figure, Color(1.0, 0.75, 0.3), 0.5)
	await _wait(1.4)


## 78 Brenne toter Stoff im Kampf: ein Funke fliegt zum Fass
func _burn(context: Dictionary) -> void:
	await _orb(context, FIRE)
	_at_field(context.field, "particles", {"mode": "rise", "count": 24, "width": 14.0, "height": 26.0, "life": 0.5,
		"shapes": ["block", "dot"], "colors": FIRE}, 0.6, 6.0)


## 13 Magischer Raub: blaue Funken ziehen vom Ziel zum Zaubernden
func _robbery(context: Dictionary) -> void:
	var from := _aim(context)
	_flash(context.target, Color(0.35, 0.55, 1.0), 0.8, 0.7)
	await SpellEffect.start(_board(), &"particles", from, _seconds(1.0), {"mode": "travel", "to": _hand(context.caster) - from,
		"count": 34, "width": 34.0, "life": 0.55, "shapes": ["spark", "dot"],
		"colors": [Color(0.4, 0.6, 1.0), Color(0.75, 0.9, 1.0)]}).finished
	_flash(context.caster, Color(0.45, 0.65, 1.0), 0.5, 0.6)
	await _hit(context)


# --- Beherrschung und Verwandlung ------------------------------------------------------------

## 1 Beherrschung brechen: die violette Hülle zerspringt
func _break_control(context: Dictionary) -> void:
	_flash(context.target, StatusVisuals.VIOLET, 0.5, 0.9)
	await _spark(context.target, "particles", {"mode": "burst", "count": 30, "width": 60.0, "gravity": 26.0, "life": 0.8,
		"shapes": ["block", "flake", "dot"], "colors": [StatusVisuals.VIOLET, Color(0.9, 0.75, 1.0)]}, 0.8).finished


## 4 Illusion zerstören: das Bild flimmert; ein Trugbild löst sich auf
func _destroy_illusion(context: Dictionary) -> void:
	await _orb(context, [Color(0.85, 0.7, 1.0), Color.WHITE])
	var target: FightFigure = context.target
	var hull := FigureHull.of(target)
	var illusion := target.has_status(&"illusion")
	var tween := target.create_tween()
	for part: float in [0.4, 0.1, 0.55, 0.15]:
		tween.tween_property(hull, "shader_parameter/dissolve", part, _seconds(0.1))
	tween.tween_property(hull, "shader_parameter/dissolve", 1.0 if illusion else 0.0, _seconds(0.3))
	await tween.finished


## 5 Verwandlung beenden: der Stein platzt ab
func _end_transformation(context: Dictionary) -> void:
	_flash(context.target, Color.WHITE, 0.6, 0.6)
	_at_foot(context.target, "column", {"width": 22.0, "colors": [Color(1.0, 0.95, 0.75)]}, 0.8)
	await _spark(context.target, "particles", {"mode": "burst", "count": 24, "width": 50.0, "gravity": 34.0, "life": 0.8,
		"shapes": ["rock", "block"], "colors": [Color(0.7, 0.7, 0.68), Color(0.5, 0.5, 0.48)]}, 0.8).finished


## 6 Bann und Fessel: Licht aus dem Boden, dann schließen sich die Ketten (`StatusVisuals`)
func _bind(context: Dictionary) -> void:
	_at_foot(context.target, "ring", {"from_radius": 30.0, "radius": 10.0, "thick": 2.0, "ground": true,
		"colors": [Color(1.0, 0.88, 0.45)]}, 0.7)
	_at_foot(context.target, "particles", {"mode": "gather", "count": 14, "width": 60.0, "life": 0.7,
		"shapes": ["chain"], "colors": [Color(1.0, 0.88, 0.45), Color(0.9, 0.7, 0.3)]}, 0.7)
	await _wait(0.35)
	await _hit(context)


## 19 Geister bannen (A121): ein Lichtkreis zieht sich zu, der Geist verweht nach oben
func _banish_spirits(context: Dictionary) -> void:
	var target: FightFigure = context.target
	const LIGHT := [Color(1.0, 1.0, 1.0), Color(0.75, 0.85, 1.0), Color(0.6, 0.65, 1.0, 0.8)]
	_at_foot(target, "ring", {"from_radius": 34.0, "radius": 8.0, "thick": 2.0, "ground": true, "colors": LIGHT}, 0.7)
	await _orb(context, LIGHT)
	_flash(target, Color(0.85, 0.9, 1.0), 0.6)
	_at_foot(target, "particles", {"mode": "rise", "count": 36, "width": 26.0, "height": 46.0, "life": 0.6,
		"shapes": ["spark", "dot", "dot"], "colors": LIGHT}, 1.0)
	await _wait(0.6)


## 7 Bannbaladin: rosa-goldener Schimmer und Herzen
func _bannbaladin(context: Dictionary) -> void:
	await _orb(context, [StatusVisuals.ROSE, StatusVisuals.GOLD], ["heart", "dot", "dot", "spark"])
	_flash(context.target, StatusVisuals.ROSE, 0.8, 0.6)
	_at_foot(context.target, "particles", {"mode": "rise", "count": 12, "width": 26.0, "height": 48.0, "life": 0.6,
		"shapes": ["heart", "spark"], "colors": [Color(1.0, 0.45, 0.55), StatusVisuals.GOLD]}, 1.1)
	await _hit(context)
	await _wait(0.2)


## 8 Böser Blick: zwei violette Augen leuchten auf
func _evil_eye(context: Dictionary) -> void:
	_spark(context.caster, "image", {"image": EVIL_EYES, "frames": 4, "hold": 2, "rise": 4.0}, 0.8, 1.2)
	await _wait(0.35)
	await _spark(context.target, "image", {"image": EVIL_EYES, "frames": 4, "hold": 2, "fps": 10.0}, 0.9, 0.85).finished
	_flash(context.target, StatusVisuals.VIOLET, 0.7, 0.85)
	await _hit(context)


## 9 Große Gier: goldene Sonnenstrahlen brechen hinter dem Ziel hervor (danach steht der Goldbarren über ihm)
func _great_greed(context: Dictionary) -> void:
	_spark(context.target, "rays", {"ground": true, "colors": [Color(1.0, 0.96, 0.7), StatusVisuals.GOLD]}, 1.5)
	_flash(context.target, StatusVisuals.GOLD, 1.0, 0.65)
	await _wait(0.6)
	await _hit(context)
	await _wait(0.3)


## 10 Große Verwirrung: Spirale über dem Kopf (bleibt als Zeichen)
func _great_confusion(context: Dictionary) -> void:
	await _orb(context, [Color(0.85, 0.75, 1.0), Color(0.6, 0.9, 0.95)])
	_spark(context.target, "particles", {"mode": "orbit", "count": 16, "width": 30.0, "height": 20.0, "turns": 2.5, "life": 0.8,
		"shapes": ["spark", "dot"], "colors": [Color(0.85, 0.75, 1.0), Color(0.6, 0.9, 0.95)]}, 0.9, 0.7)
	await _hit(context)
	await _wait(0.2)


## 11 Herr der Tiere (Pfoten), 15 Sanftmut (Blüten): grünes Licht um das Tier
func _beasts(context: Dictionary, shape: String) -> void:
	_at_foot(context.target, "ring", {"radius": 30.0, "thick": 2.0, "ground": true, "colors": [StatusVisuals.GREEN]}, 0.9)
	_at_foot(context.target, "particles", {"mode": "orbit" if shape == "paw" else "rise", "count": 12, "width": 44.0,
		"height": 26.0, "turns": 0.7, "life": 0.8, "shapes": [shape],
		"colors": [StatusVisuals.GREEN, Color(1.0, 0.75, 0.85) if shape == "blossom" else Color(0.7, 1.0, 0.6)]}, 1.2)
	_flash(context.target, StatusVisuals.GREEN, 0.9, 0.5)
	await _hit(context)
	await _wait(0.4)


## 12 Horriphobus: ein blutiger Totenschädel klappert über dem Zaubernden (Grafik des Nutzers, 2 Bilder)
func _horriphobus(context: Dictionary) -> void:
	_spark(context.caster, "particles", {"mode": "gather", "count": 24, "width": 70.0, "life": 0.6, "shapes": ["block"],
		"colors": [Color(0.15, 0.05, 0.2, 0.8), Color(0.3, 0.1, 0.35, 0.7)]}, 0.7, 1.4)
	await _spark(context.caster, "image", {"image": SKULL, "frames": 2, "opening": 0.01, "fps": 5.0, "rise": 8.0}, 1.3, 1.6).finished
	_flash(context.target, Color(0.12, 0.0, 0.2), 0.7, 0.85)
	await _hit(context)


## 16 Somnigravis: blauer Sternenstaub rieselt
func _somnigravis(context: Dictionary) -> void:
	await _orb(context, [Color(0.5, 0.65, 1.0), Color(0.85, 0.9, 1.0)], ["spark", "dot"], 26.0)
	_at_foot(context.target, "particles", {"mode": "fall", "count": 34, "width": 34.0, "height": 58.0, "life": 0.65, "sway": 3.0,
		"shapes": ["dot", "spark", "dot"], "colors": [Color(0.5, 0.65, 1.0), Color(0.9, 0.95, 1.0), Color(0.35, 0.45, 0.9)]}, 1.3)
	await _hit(context)
	await _wait(0.4)


## 17 Zwingtanz: bunte Noten; die Figur selbst bewegt sich nicht (Nutzervorgabe: keine neuen Figurenanimationen)
func _zwingtanz(context: Dictionary) -> void:
	var colors := [Color(1.0, 0.4, 0.5), Color(0.4, 0.8, 1.0), Color(1.0, 0.9, 0.35), Color(0.55, 1.0, 0.5)]
	await _orb(context, colors, ["note", "note2"], 12.0)
	_at_foot(context.target, "particles", {"mode": "burst", "count": 12, "width": 64.0, "life": 0.8,
		"shapes": ["note", "note2"], "colors": colors}, 0.9)
	await _hit(context)
	await _wait(0.2)


## 51 Eisenrost: Rostflocken rieseln von der Waffe
func _iron_rust(context: Dictionary) -> void:
	var rust := [Color(0.72, 0.36, 0.14), Color(0.5, 0.22, 0.1), Color(0.85, 0.5, 0.22)]
	await _orb(context, rust, ["flake", "dot"])
	_flash(context.target, Color(0.65, 0.32, 0.12), 0.8, 0.5)
	_at_foot(context.target, "particles", {"mode": "fall", "count": 36, "width": 26.0, "height": 34.0, "life": 0.6, "sway": 2.0,
		"shapes": ["flake", "block", "dot"], "colors": rust}, 1.2)
	await _hit(context)
	await _wait(0.4)


## 54 Plumbumbarum: ein Bleigewicht senkt sich herab (bleibt als Zeichen)
func _plumbumbarum(context: Dictionary) -> void:
	await _orb(context, [Color(0.62, 0.68, 0.78), Color(0.4, 0.44, 0.52)], ["block", "dot"])
	_spark(context.target, "image", {"image": WEIGHT, "rise": -16.0}, 0.9, 1.7)
	await _hit(context)
	await _wait(0.3)


## 72 Paralü: Stein kriecht von den Füßen nach oben, danach die Steinfigur des Originals
func _paralysis(context: Dictionary) -> void:
	await _orb(context, [Color(0.75, 0.75, 0.72), Color(0.5, 0.5, 0.48)], ["block", "rock", "dot"])
	var target: FightFigure = context.target
	await _hit(context)
	var hull := FigureHull.of(target)
	_at_foot(target, "particles", {"mode": "rise", "count": 16, "width": 26.0, "height": 8.0, "life": 0.5, "shapes": ["dot", "block"],
		"colors": [Color(0.7, 0.7, 0.68), Color(0.45, 0.45, 0.43)]}, 0.9)
	var tween := target.create_tween()
	tween.tween_property(hull, "shader_parameter/stone", FigureHull.height(target) + 3.0, _seconds(0.9)).from(0.0)
	await tween.finished
	# die Regel setzt gleich den Zustand und damit die Steinfigur; danach wieder ohne Überzug
	target.create_tween().tween_callback(hull.set_shader_parameter.bind(&"stone", -1.0)).set_delay(0.1)


## 73 Salander: grüner Wirbel, aus dem der Fliegenpilz des Originals auftaucht
func _salander(context: Dictionary) -> void:
	await _orb(context, [StatusVisuals.GREEN, Color(0.8, 1.0, 0.5)])
	var target: FightFigure = context.target
	_at_foot(target, "particles", {"mode": "orbit", "count": 60, "width": 34.0, "height": 40.0, "turns": 3.0, "life": 0.8,
		"shapes": ["block", "dot", "spark"], "colors": [StatusVisuals.GREEN, Color(0.15, 0.6, 0.25), Color(0.8, 1.0, 0.5)]}, 1.3)
	var hull := FigureHull.of(target)
	var tween := target.create_tween()
	tween.tween_property(hull, "shader_parameter/dissolve", 1.0, _seconds(0.8)).from(0.0)
	await tween.finished
	target.create_tween().tween_property(hull, "shader_parameter/dissolve", 0.0, _seconds(0.3)).set_delay(0.05)


# --- Schutz, Stärkung, Heilung ---------------------------------------------------------------

## 61 Arcano: ein blauer Runenring dreht sich um die Figur
func _arcano(context: Dictionary) -> void:
	var blue := [Color(0.45, 0.65, 1.0), Color(0.75, 0.88, 1.0)]
	_flash(context.target, blue[0], 1.0, 0.45)
	await _spark(context.target, "ring", {"from_radius": 22.0, "radius": 20.0, "runes": 10, "colors": blue}, 1.3, 0.35).finished


## 62 Armatrutz: Schuppen aus Licht legen sich an (bleiben, `StatusVisuals`)
func _armatrutz(context: Dictionary) -> void:
	_spark(context.caster, "particles", {"mode": "gather", "count": 30, "width": 60.0, "life": 0.6, "shapes": ["flake", "block"],
		"colors": [Color(0.8, 0.88, 1.0), Color(0.55, 0.65, 0.85)]}, 0.8, 0.5)
	await _wait(0.6)
	_flash(context.caster, Color(0.85, 0.92, 1.0), 0.6, 0.8)
	await _wait(0.4)


## 64 Feuerbann: kühler Flammenmantel (bleibt)
func _fire_ward(context: Dictionary) -> void:
	_flash(context.caster, Color(0.5, 0.75, 1.0), 0.8, 0.7)
	await _at_foot(context.caster, "particles", {"mode": "rise", "count": 50, "width": 26.0, "height": 44.0, "life": 0.45,
		"shapes": ["block", "dot"], "colors": [Color(0.35, 0.6, 1.0), Color(0.85, 0.95, 1.0)]}, 1.0).finished


## 27 Axxeleratus: gelbe Bahnen (die Nachbilder zeigt `StatusVisuals`)
func _axxeleratus(context: Dictionary) -> void:
	_flash(context.target, StatusVisuals.GOLD, 0.7, 0.6)
	await _at_foot(context.target, "particles", {"mode": "orbit", "count": 40, "width": 40.0, "height": 40.0, "turns": 4.0,
		"life": 0.8, "shapes": ["dot", "block"], "colors": [StatusVisuals.GOLD, Color(1.0, 1.0, 0.75)]}, 1.0).finished


## 56 Saft, Kraft: roter Dampf, danach pulsiert die Hülle
func _sap_of_strength(context: Dictionary) -> void:
	_flash(context.target, Color(1.0, 0.15, 0.1), 0.9, 0.85)
	await _at_foot(context.target, "particles", {"mode": "rise", "count": 40, "width": 28.0, "height": 56.0, "life": 0.55,
		"shapes": ["block", "dot"], "colors": [Color(1.0, 0.25, 0.15, 0.8), Color(0.7, 0.1, 0.1, 0.7), Color(0.9, 0.85, 0.85, 0.5)]},
		1.1).finished


## 46 Duplicatus: Schimmer, dann steht das Trugbild daneben (`StatusVisuals`)
func _duplicatus(context: Dictionary) -> void:
	_flash(context.target, Color(0.75, 0.88, 1.0), 0.8, 0.8)
	await _spark(context.target, "particles", {"mode": "gather", "count": 26, "width": 56.0, "life": 0.6,
		"shapes": ["spark", "dot"], "colors": [Color(0.75, 0.88, 1.0), Color.WHITE]}, 0.8).finished


## 45 Chamäleoni: die Figur verblasst (bleibt)
func _chamaeleoni(context: Dictionary) -> void:
	var hull := FigureHull.of(context.caster)
	_at_foot(context.caster, "particles", {"mode": "rise", "count": 26, "width": 28.0, "height": 44.0, "life": 0.6,
		"shapes": ["leaf", "dot"], "colors": [Color(0.5, 0.7, 0.35), Color(0.6, 0.55, 0.35)]}, 1.0)
	var tween: Tween = context.caster.create_tween()
	tween.tween_property(hull, "shader_parameter/opacity", StatusVisuals.CHAMELEON_OPACITY, _seconds(0.9))
	await tween.finished


## 57 Scharfes Auge: ein goldenes Zielkreuz zieht sich zusammen
func _sharp_eye(context: Dictionary) -> void:
	await _spark(context.target, "image", {"image": RETICLE, "frames": 5, "hold": 4, "opening": 0.45}, 1.1, 0.6).finished
	_flash(context.target, StatusVisuals.GOLD, 0.4, 0.5)


## 38 Adleraug: ein goldenes Auge öffnet sich über dem Kopf
func _adleraug(context: Dictionary) -> void:
	await _spark(context.caster, "image", {"image": EYE, "frames": 6, "hold": 3, "opening": 0.3, "rise": 6.0}, 1.4, 1.35).finished


## 41 Exposami: eine grüne Welle läuft über das Brett
func _exposami(context: Dictionary) -> void:
	for i in 3:
		_at_foot(context.caster, "ring", {"radius": 150.0, "thick": 2.0, "ground": true,
			"colors": [StatusVisuals.GREEN, Color(0.7, 1.0, 0.7)]}, 1.3)
		await _wait(0.22)
	await _wait(0.7)


## 40 Eigenschaften: ein blauer Strahl tastet das Ziel ab
func _properties(context: Dictionary) -> void:
	var target: FightFigure = context.target
	if target == null:
		return
	var hull := FigureHull.of(target)
	var high := FigureHull.height(target)
	var tween := target.create_tween()
	tween.tween_property(hull, "shader_parameter/scan", high, _seconds(0.5)).from(0.0)
	tween.tween_property(hull, "shader_parameter/scan", 0.0, _seconds(0.5))
	tween.tween_callback(hull.set_shader_parameter.bind(&"scan", -1.0))
	await tween.finished


## 63, 65–70 Eigenschaft steigern: Lichtsäule in der Farbe der Eigenschaft
func _raise(context: Dictionary, color: Color) -> void:
	_flash(context.target, color, 1.0, 0.5)
	_at_foot(context.target, "particles", {"mode": "rise", "count": 26, "width": 24.0, "height": 58.0, "life": 0.5,
		"shapes": ["spark", "dot"], "colors": [color, color.lightened(0.5)]}, 1.2)
	await _at_foot(context.target, "column", {"width": 24.0, "height": 66.0, "colors": [color.lightened(0.35), color]}, 1.2).finished


## 33 Balsam: warmes goldgrünes Licht
func _balsam(context: Dictionary) -> void:
	_flash(context.target, Color(0.75, 1.0, 0.5), 1.0, 0.45)
	_at_foot(context.target, "column", {"width": 22.0, "height": 48.0, "colors": [Color(0.9, 1.0, 0.55), Color(0.5, 0.95, 0.4)]}, 1.1)
	await _at_foot(context.target, "particles", {"mode": "rise", "count": 34, "width": 26.0, "height": 48.0, "life": 0.55,
		"shapes": ["spark", "dot"], "colors": [Color(1.0, 0.95, 0.55), Color(0.55, 1.0, 0.45)]}, 1.2).finished


## 34 Hexenspeichel: grüne Tropfen fallen auf die Wunde
func _saliva(context: Dictionary) -> void:
	_at_foot(context.target, "particles", {"mode": "fall", "count": 12, "width": 20.0, "height": 50.0, "life": 0.45, "sway": 0.0,
		"shapes": ["drop"], "colors": [Color(0.55, 0.95, 0.4), Color(0.4, 0.8, 0.35)]}, 1.0)
	await _wait(0.6)
	_flash(context.target, Color(0.6, 1.0, 0.45), 0.6, 0.5)
	await _wait(0.5)


## 35 Klarum Purum: giftgrüner Dunst entweicht und verblasst zu Weiß
func _klarum(context: Dictionary) -> void:
	_flash(context.target, Color(0.35, 0.8, 0.2), 0.8, 0.6)
	_at_foot(context.target, "particles", {"mode": "rise", "count": 30, "width": 26.0, "height": 40.0, "life": 0.6,
		"shapes": ["block"], "colors": [Color(0.4, 0.8, 0.2, 0.7), Color(0.25, 0.55, 0.15, 0.7)]}, 0.9)
	await _wait(0.6)
	await _spark(context.target, "particles", {"mode": "rise", "count": 18, "width": 30.0, "height": 34.0, "life": 0.6,
		"shapes": ["spark", "dot"], "colors": [Color.WHITE, Color(0.85, 1.0, 0.85)]}, 0.8, 0.7).finished


# --- Beschwörung und Gelände -----------------------------------------------------------------

## 18 Furor Blut: ein rotes Pentagramm brennt sich in den Boden
func _furor(context: Dictionary) -> void:
	_at_field(context.field, "sigil", {"points": 5, "radius": 28.0, "ground": true, "colors": [Color(1.0, 0.15, 0.08)]}, 2.6)
	_at_field(context.field, "particles", {"mode": "rise", "count": 40, "width": 50.0, "height": 22.0, "life": 0.4,
		"shapes": ["dot", "spark"], "colors": [Color(1.0, 0.3, 0.1), Color(0.8, 0.05, 0.05)]}, 1.6)
	await _wait(1.2)


## 21 Heptagon: siebenzackiger Stern mit kleinen Blitzen
func _heptagon(context: Dictionary) -> void:
	_at_field(context.field, "sigil", {"points": 7, "radius": 32.0, "ground": true, "colors": [Color(0.75, 0.35, 1.0)]}, 2.8)
	var center := FightFigure.cell_to_board(context.field)
	for i in 4:
		var side := Vector2.from_angle(SpellEffect.pick(i, 5) * TAU) * Vector2(32.0, 16.0)
		SpellEffect.start(_board(), &"bolt", center + side + Vector2(0, -46), _seconds(0.3), {"to": -side + Vector2(0, 44), "length": 26.0})
		await _wait(0.28)


## 24 Elementare: Feuerkreis und Flammensäule
func _elementals(context: Dictionary) -> void:
	_at_field(context.field, "ring", {"from_radius": 40.0, "radius": 16.0, "thick": 2.0, "ground": true, "colors": FIRE}, 1.4)
	_at_field(context.field, "particles", {"mode": "gather", "count": 40, "width": 90.0, "life": 0.5, "shapes": ["block", "dot"],
		"colors": FIRE}, 1.0)
	await _wait(0.8)
	var foot := FightFigure.cell_to_board(context.field)
	_beam(foot + Vector2(0, 4), foot + Vector2(0, -58), 11.0, false)
	_at_field(context.field, "particles", {"mode": "rise", "count": 90, "width": 26.0, "height": 62.0, "life": 0.4,
		"shapes": ["block", "dot", "dot"], "colors": FIRE}, 1.5)
	await _wait(0.4)


## 23 Skelettarius: grüner Nebel über der Leiche, Hände greifen aus dem Boden
func _skelettarius(context: Dictionary) -> void:
	_at_field(context.field, "particles", {"mode": "rise", "count": 60, "width": 46.0, "height": 18.0, "life": 0.7,
		"size": 2, "shapes": ["block", "dot"], "colors": [Color(0.4, 0.95, 0.4, 0.45), Color(0.25, 0.6, 0.3, 0.5)]}, 2.0)
	for i in 3:
		var hand := _at_field(context.field, "glyph", {"shape": "hand", "colors": [Color(0.7, 0.85, 0.6)], "rise": 7.0}, 1.2)
		hand.position += Vector2(-14.0 + 14.0 * i, 3.0 - absf(i - 1) * 5.0)
		await _wait(0.25)
	await _wait(0.5)


## 48 Hexenknoten: leuchtende Ranken wachsen; das Hindernis des Originals steht danach darin
func _witch_knot(context: Dictionary) -> void:
	_at_field(context.field, "vines", {}, 1.8)
	await _wait(1.0)


## 50 Ecliptifactus: der Schatten sammelt sich unter dem Zaubernden (`StatusVisuals` hält ihn)
func _ecliptifactus(context: Dictionary) -> void:
	await _at_foot(context.caster, "particles", {"mode": "gather", "count": 50, "width": 90.0, "life": 0.6, "size": 2,
		"shapes": ["block", "dot"], "colors": [Color(0.05, 0.0, 0.1, 0.9), Color(0.2, 0.12, 0.3, 0.8)]}, 1.0).finished


## 31 Transversalis: der Zaubernde löst sich in blauem Licht auf; am Ziel taucht er wieder auf (`arrive`)
func _transversalis(context: Dictionary) -> void:
	var caster: FightFigure = context.caster
	await _wait(0.35)   # erst die Geste
	_at_foot(caster, "ring", {"from_radius": 4.0, "radius": 24.0, "runes": 6, "ground": true, "colors": TELEPORT}, 0.9)
	_at_foot(caster, "column", {"width": 22.0, "height": 74.0, "colors": TELEPORT}, 0.9)
	_at_foot(caster, "particles", {"mode": "rise", "count": 40, "width": 24.0, "height": 70.0, "life": 0.5,
		"shapes": ["spark", "dot"], "colors": TELEPORT}, 1.0)
	var tween := caster.create_tween()
	tween.tween_property(FigureHull.of(caster), "shader_parameter/dissolve", 1.0, _seconds(0.6)).from(0.0)
	await tween.finished


## Auftauchen auf dem Zielfeld des Transversalis
func arrive(figure: FightFigure) -> void:
	if screen.calculating:
		FigureHull.of(figure).set_shader_parameter(&"dissolve", 0.0)
		return
	_at_foot(figure, "ring", {"from_radius": 26.0, "radius": 6.0, "runes": 6, "ground": true, "colors": TELEPORT}, 0.8)
	_at_foot(figure, "column", {"width": 22.0, "height": 74.0, "colors": TELEPORT}, 0.8)
	_at_foot(figure, "particles", {"mode": "fall", "count": 36, "width": 24.0, "height": 66.0, "life": 0.5,
		"shapes": ["spark", "dot"], "colors": TELEPORT}, 0.9)
	var tween := figure.create_tween()
	tween.tween_property(FigureHull.of(figure), "shader_parameter/dissolve", 0.0, _seconds(0.7)).from(1.0)
	await tween.finished


## 80 Dunkelheit: Schwärze strömt aus, danach bleibt die Nacht (`_update_night`)
func _darkness(context: Dictionary) -> void:
	await _spark(context.caster, "particles", {"mode": "burst", "count": 90, "width": 220.0, "life": 0.7, "size": 3,
		"shapes": ["block"], "colors": [Color(0.02, 0.0, 0.08, 0.9), Color(0.12, 0.08, 0.25, 0.8)]}, 1.0).finished


## Nacht über dem Brett, solange ein Held den Zauber Dunkelheit trägt
func _update_night(delta: float, on: bool) -> void:
	var dark := on and screen._hero_slots().any(func(slot: FightHeroSlot) -> bool:
		return slot.hero != null and slot.hero.has_spell_state(TimedEffect.Kind.DARKNESS))
	if _night == null:
		if not dark:
			return
		_night = Polygon2D.new()
		_night.name = "Night"
		_night.polygon = PackedVector2Array([Vector2(-700, -500), Vector2(1200, -500), Vector2(1200, 700), Vector2(-700, 700)])
		var shader_material := ShaderMaterial.new()
		shader_material.shader = NIGHT_SHADER
		shader_material.set_shader_parameter(&"strength", 0.0)
		_night.material = shader_material
		_board().add_child(_night)
	var night := _night.material as ShaderMaterial
	var strength: float = move_toward(night.get_shader_parameter(&"strength"), 1.0 if dark else 0.0, delta / NIGHT_FADE)
	night.set_shader_parameter(&"strength", strength)
	if strength <= 0.0:
		_night.queue_free()
		_night = null
		return
	var lights := PackedVector2Array()
	for figure in screen.battlefield.figures_on_board():
		if lights.size() < MAX_LIGHTS:
			lights.append(figure.position + Vector2(0, -16))
	night.set_shader_parameter(&"light_count", lights.size())
	lights.resize(MAX_LIGHTS)
	night.set_shader_parameter(&"lights", lights)
