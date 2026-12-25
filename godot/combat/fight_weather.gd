class_name FightWeather
extends Node2D
## Wetter auf dem Kampffeld (A123, Nutzerwunsch 22.12.2026): Regen und Schnee fallen nur auf die sichtbaren Felder – als
## stünden dieselben Felder unsichtbar noch einmal weiter oben und das Wetter fiele von dort senkrecht herab –, bei
## bedecktem Himmel ziehen Wolkenschatten über den Boden (`FightGround.clouds`). Reine Anzeige, bewusst zurückhaltend.
##
## Regelvariante `fight_weather`: „DSA2“ nichts, „Nur Schnee“ verschneite Kampffelder ohne Teilchen, „Modern“ alles.
## Drinnen und unter Tage gibt es kein Wetter.

enum Kind { CLEAR, CLOUDS, RAIN, HEAVY_RAIN, SNOW }

## Teilchen je Wetter
const COUNT := {Kind.RAIN: 100, Kind.HEAVY_RAIN: 200, Kind.SNOW: 140}
## Wolkenschatten je Wetter (0–1)
const SHADOW := {Kind.CLEAR: 0.0, Kind.CLOUDS: 1.0, Kind.RAIN: 0.7, Kind.HEAVY_RAIN: 0.9, Kind.SNOW: 0.35}
## Höchstens so viele Teilchen mehr, wenn die Umgebung des Bretts mit im Bild ist
const MAX_MORE := 4.0
## So hoch über den Feldern beginnt der Niederschlag (Pixel)
const HEIGHT := 92.0
## Verschneites Feld bei trockenem Wetter: so oft schneit es trotzdem (Prozent)
const SNOWFALL_CHANCE := 35
const RAIN_COLOR := Color(0.72, 0.82, 0.95, 0.58)
const SPLASH_COLOR := Color(0.80, 0.88, 1.0, 0.55)
const SNOW_COLOR := Color(0.97, 0.98, 1.0, 0.88)
const SOUNDS := {Kind.RAIN: "weather_rain_light", Kind.HEAVY_RAIN: "weather_rain_heavy", Kind.SNOW: "weather_snow_wind"}
## Im Kampf leiser als in der 3D-Ansicht
const SOUND_DB := -6.0

## Wettertester (`tools/SpellLab.tscn`): Wetter und Schnee vorgeben; −1 = wie im Spiel
static var forced_kind := -1
static var forced_snow := -1

var kind := Kind.CLEAR
var _spots: PackedVector2Array = []
var _time := 0.0
## Zahl der Teilchen; sichtbarer Bereich mit der Umgebung des Bretts (`FightSurroundings`)
var _count := 0
static var surroundings := Rect2()
var _sound: AudioStreamPlayer


static func on_board() -> bool:
	return Settings.rules.fight_weather == RuleOptions.BoardWeather.MODERN


## Verschneite Kampffelder erlaubt (Modern und „Nur Schnee“)?
static func snowy_boards() -> bool:
	return Settings.rules.fight_weather != RuleOptions.BoardWeather.ORIGINAL


## Wetter beim Kampfbeginn: aus der Wetterstufe der Welt; `saved` ≥ 0 kommt aus dem Spielstand
static func choose(outdoors: bool, snowy: bool, saved := -1) -> Kind:
	if forced_kind >= 0:
		return forced_kind as Kind
	if not outdoors or not on_board():
		return Kind.CLEAR
	if saved >= 0:
		return saved as Kind
	var level: int = World.weather.level()
	if GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER:
		if level >= 3 or snowy and randi_range(1, 100) <= SNOWFALL_CHANCE:
			return Kind.SNOW
		return Kind.CLOUDS if level > 0 else Kind.CLEAR
	return [Kind.CLEAR, Kind.CLOUDS, Kind.CLOUDS, Kind.RAIN, Kind.HEAVY_RAIN][clampi(level, 0, 4)]


## Wetter über das Brett legen (ersetzt vorhandenes)
static func show_on(scene: FightScene, weather: Kind) -> FightWeather:
	var board: Node2D = scene.get_node("%Board")
	var node := board.get_node_or_null("Weather") as FightWeather
	if node == null:
		node = FightWeather.new()
		node.name = "Weather"
		board.add_child(node)
	node._start(scene, weather)
	return node


func _start(scene: FightScene, weather: Kind) -> void:
	kind = weather
	_spots.clear()
	var board: Node2D = scene.get_node("%Board")
	board.move_child(self, -1)   # über den Figuren, unter der Oberfläche
	var view := Rect2(-board.position, FightGround.SIZE).grow_individual(-8, 0, -8, 0)
	for cell: Vector2i in (scene.get_node("%Grid") as TileMapLayer).get_used_cells():
		var at := FightFigure.cell_to_board(FightScene.to_field(cell))
		if view.has_point(at):   # manche Bretter haben Felder jenseits des Bildausschnitts
			_spots.append(at)
	_count = COUNT.get(kind, 0)
	if scene.has_node(FightSurroundings.NAME):   # A130: es regnet auch rings um das Brett
		var inside := maxi(_spots.size(), 1)
		var board_set := {}
		for field in scene.board_fields():
			board_set[field] = true
		for field in FightSurroundings.outer_fields(surroundings, board_set):
			_spots.append(FightFigure.cell_to_board(field))
		_count = roundi(_count * minf(float(_spots.size()) / inside, MAX_MORE))
	var ground := scene.get_node("%Ground") as FightGround
	ground.fields = scene.board_fields()
	ground.clouds = SHADOW[kind]
	set_process(COUNT.has(kind))
	queue_redraw()
	_play_sound()


func _play_sound() -> void:
	if _sound != null:
		_sound.queue_free()
		_sound = null
	if not SOUNDS.has(kind):
		return
	var entry := Audio.next_variant(SOUNDS[kind])
	if entry == null:
		return
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Ambience"
	_sound.stream = entry.stream().duplicate()
	AudioLoop.set_looping(_sound.stream, true)
	_sound.volume_db = entry.play_volume_db() + SOUND_DB
	add_child(_sound)
	_sound.play()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _spots.is_empty():
		return
	match kind:
		Kind.RAIN, Kind.HEAVY_RAIN:
			_draw_rain()
		Kind.SNOW:
			_draw_snow()


## Fußpunkt des `i`-ten Teilchens in seinem `round`-ten Fall: ein zufälliges Feld, darin ein zufälliger Punkt der Raute
func _spot(i: int, fall: int) -> Vector2:
	var n := i * 31 + fall * 977
	var a := SpellEffect.pick(n, 1) - 0.5
	var b := SpellEffect.pick(n, 2) - 0.5
	return _spots[int(SpellEffect.pick(n, 3) * _spots.size()) % _spots.size()] + Vector2((a + b) * 10.0, (a - b) * 5.0)


func _draw_rain() -> void:
	for i in _count:
		var speed := 1.9 + SpellEffect.pick(i, 4) * 0.6
		var t := _time * speed + SpellEffect.pick(i, 5) * 7.0
		var foot := _spot(i, int(t))
		var part := fmod(t, 1.0) * 1.15
		if part < 1.0:
			var high := (1.0 - part) * HEIGHT
			var at := (foot + Vector2(high * 0.12, -high)).floor()
			var color := RAIN_COLOR
			color.a *= minf(part * 5.0, 1.0)
			draw_line(at + Vector2(0.5, 0), at + Vector2(1.1, -5.0), color, 1.0)
		else:   # Aufschlag: zwei Bildpunkte links und rechts
			var out := floorf((part - 1.0) * 20.0)
			var at := foot.floor()
			draw_rect(Rect2(at.x - 1.0 - out, at.y - 1.0, 1, 1), SPLASH_COLOR)
			draw_rect(Rect2(at.x + 1.0 + out, at.y - 1.0, 1, 1), SPLASH_COLOR)


func _draw_snow() -> void:
	for i in _count:
		var speed := 0.20 + SpellEffect.pick(i, 4) * 0.12
		var t := _time * speed + SpellEffect.pick(i, 5) * 7.0
		var foot := _spot(i, int(t))
		var part := fmod(t, 1.0)
		var high := (1.0 - part) * HEIGHT
		var sway := sin(_time * (0.9 + SpellEffect.pick(i, 6)) + i) * minf(high * 0.08, 3.0)
		var at := (foot + Vector2(sway, -high)).floor()
		var color := SNOW_COLOR
		color.a *= minf(minf(part * 6.0, (1.0 - part) * 12.0 + 0.35), 1.0)
		draw_rect(Rect2(at, Vector2(1, 1) if i % 4 else Vector2(2, 1)), color)
		if i % 9 == 0:
			draw_rect(Rect2(at + Vector2(0, -1), Vector2(2, 1)), color)
