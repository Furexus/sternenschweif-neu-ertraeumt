class_name TravelBar
extends Control
## Reiseleiste rechts (80 × 360, `docs/regeln/REISE.md` §6): der Rahmen MMASK.NVF in Originalbreite,
## oben wie im Original Logo, Zeitanzeige, Landschaftsbild und Pferd, die Knopfleiste ganz unten,
## dazwischen Holz. Das Landschaftsbild liegt in drei Ebenen übereinander: Himmel nach
## Wetterstufe (nachts + 5), Landschaft, Weg.
##
## Linksklick auf Himmel, Landschaft, Weg und Pferd meldet `info_requested` (Infotexte MMASK.LTX), aufs
## Logo `logo_pressed` (Spiel-Optionen), auf die Knöpfe `options_pressed` (Wanderer, Reiseoptionen)
## bzw. `heroes_pressed` (Helden anschauen); der dritte Knopf hat auf der Reise keine Aufgabe.

signal info_requested(kind: Info)
signal logo_pressed
signal options_pressed
signal heroes_pressed

## Infotexte: MMASK-Index = Basis + 3 × Wert + Variante
enum Info { SPEED, WEATHER, LANDSCAPE, ROAD }
const INFO_BASES := {Info.SPEED: 0, Info.WEATHER: 15, Info.LANDSCAPE: 30, Info.ROAD: 54}

const IMAGE_DIR := "res://assets/nlt/ui/travel/"
const ICON_DIR := "res://assets/nlt/ui/icons/"
## Höhe des Rahmens oben (bis unter das Pferd) und der Knopfleiste unten im 80 × 200-Original
const TOP_HEIGHT := 175
const BUTTONS_TOP := 175
const BUTTONS_HEIGHT := 25
## Holz der Knöpfe ohne Nieten, gekachelt als Füllung zwischen Pferd und Knöpfen
const WOOD_REGION := Rect2(6, 180, 14, 14)
## Seitliche Goldleiste des Rahmens (für den Kartenrahmen links)
const BORDER_REGION := Rect2(0, 60, 4, 40)
## Klickflächen im Original (Leiste bei x = 240), hier ohne den Versatz; Knöpfe unten angepasst
const LOGO_RECT := Rect2(0, 2, 80, 25)
const SKY_RECT := Rect2(4, 56, 72, 30)
const ROAD_RECT := Rect2(30, 116, 17, 17)
const LANDSCAPE_RECT := Rect2(4, 56, 72, 77)
const HORSE_RECT := Rect2(4, 137, 72, 33)
## Knöpfe: Wanderer (ICONS 53) und Helden (ICONS 52)
const BUTTON_X: Array[int] = [1, 28, 55]
const BUTTON_ICONS: Array[int] = [53, 52]
const BUTTON_SIZE := 24
## Landschaftsbild je Landschaft (Steppe, Wald, Flussaue und Sumpf, Gebirge, Bergtal, Wasser)
const LANDS_FRAMES := {TravelRoute.Landscape.STEPPE: 0, TravelRoute.Landscape.FOREST: 1,
	TravelRoute.Landscape.RIVER_MEADOW: 2, TravelRoute.Landscape.SWAMP: 2, TravelRoute.Landscape.MOUNTAINS: 3,
	TravelRoute.Landscape.MOUNTAIN_VALLEY: 4, TravelRoute.Landscape.WATER_BOAT: 5, TravelRoute.Landscape.WATER_FERRY: 5}
## Wegbild nach Straßentyp: 0–1 → 0, 2–3 → 1, 4–5 → 2, ab 6 keins
const STREET_FRAMES: Array[int] = [0, 0, 1, 1, 2, 2, -1, -1, -1]
const NIGHT_WEATHER := 5

var _mask: Texture2D

@onready var _weather: TextureRect = %Weather
@onready var _lands: TextureRect = %Lands
@onready var _streets: TextureRect = %Streets
@onready var _horse: TravelHorse = %Horse


func _ready() -> void:
	_mask = _load(IMAGE_DIR + "mmask/000.png")
	(%Top as TextureRect).texture = region(Rect2(0, 0, 80, TOP_HEIGHT))
	(%Wood as TextureRect).texture = wood_texture()
	(%Buttons as TextureRect).texture = region(Rect2(0, BUTTONS_TOP, 80, BUTTONS_HEIGHT))
	for i in BUTTON_ICONS.size():
		var icon := TextureRect.new()
		icon.texture = _load(ICON_DIR + "%03d.png" % BUTTON_ICONS[i])
		icon.position = Vector2(BUTTON_X[i], size.y - BUTTONS_HEIGHT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)


## Ausschnitt des Rahmens MMASK.NVF
func region(rect: Rect2) -> Texture2D:
	if _mask == null:
		_mask = _load(IMAGE_DIR + "mmask/000.png")
	if _mask == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = _mask
	atlas.region = rect
	return atlas


## Holz der Knöpfe als kachelbare Textur
func wood_texture() -> Texture2D:
	return _tile(WOOD_REGION)


## Goldleiste des Rahmens als kachelbare Textur
func border_texture() -> Texture2D:
	return _tile(BORDER_REGION)


## Zustand zeigen: Abschnitt (Landschaft, Weg; null = kein Weg), Wetterstufe, Tag/Nacht, Tempostufe
func show_state(route: TravelRoute, weather_level: int, day: bool, speed_stage: int) -> void:
	_weather.texture = _load(IMAGE_DIR + "weather/%03d.png" % (weather_level + (0 if day else NIGHT_WEATHER)))
	_lands.texture = null
	_streets.texture = null
	if route != null:
		_lands.texture = _load(IMAGE_DIR + "lands/%03d.png" % LANDS_FRAMES.get(route.landscape, 0))
		var street := STREET_FRAMES[clampi(route.street, 0, STREET_FRAMES.size() - 1)]
		if street >= 0 and LANDS_FRAMES.get(route.landscape, 0) != LANDS_FRAMES[TravelRoute.Landscape.WATER_BOAT]:
			_streets.texture = _load(IMAGE_DIR + "streets/%03d.png" % street)
	_horse.stage = speed_stage


## Infotext des Originals: Basis + 3 × Wert + Variante (W100: unter 60 → 0, unter 90 → 1, sonst 2)
static func info_text(kind: Info, value: int) -> String:
	var roll := GameState.rules.dice.about(Dice.UNLOGGED).between(1, 100)
	var variant := 0 if roll < 60 else (1 if roll < 90 else 2)
	return NltTexts.text("MMASK", INFO_BASES[kind] + 3 * value + variant)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var point := click.position
	var buttons_top := size.y - BUTTONS_HEIGHT
	if LOGO_RECT.has_point(point):
		logo_pressed.emit()
	elif ROAD_RECT.has_point(point):
		info_requested.emit(Info.ROAD)
	elif SKY_RECT.has_point(point):
		info_requested.emit(Info.WEATHER)
	elif LANDSCAPE_RECT.has_point(point):
		info_requested.emit(Info.LANDSCAPE)
	elif HORSE_RECT.has_point(point):
		info_requested.emit(Info.SPEED)
	elif Rect2(BUTTON_X[0], buttons_top, BUTTON_SIZE, BUTTON_SIZE).has_point(point):
		options_pressed.emit()
	elif Rect2(BUTTON_X[1], buttons_top, BUTTON_SIZE, BUTTON_SIZE).has_point(point):
		heroes_pressed.emit()
	else:
		return
	accept_event()


func _tile(rect: Rect2) -> Texture2D:
	if _mask == null:
		_mask = _load(IMAGE_DIR + "mmask/000.png")
	if _mask == null:
		return null
	return ImageTexture.create_from_image(_mask.get_image().get_region(Rect2i(rect)))


static func _load(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null
