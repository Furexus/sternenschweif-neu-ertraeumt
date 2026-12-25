class_name FightDonkeyFlight
extends RefCounted
## Der Packesel ist im Kampf durchgegangen (Nutzerwunsch 25.12.2026): Danach suchen ihn die Helden. Meist finden sie ihn wieder,
## selten (`LOST` %) bleibt er verschwunden und mit ihm alles, was er trug. Beides erzählt ein Text nach Landschaft und Wetter
## aus `data/texts/pack_donkey_flight.json`.

const FILE := "res://data/texts/pack_donkey_flight.json"
## So oft (%) finden sie ihn nicht mehr
const LOST := 10
const TEXT_LOST_EMPTY := "Ihr habt Euren Packesel verloren."
const TEXT_LOST_LOADED := "Ihr habt Euren Packesel verloren und mit ihm seine Last: %s."
const TERRAINS := {"steppe": "steppe", "forest": "forest", "river_meadow": "river", "swamp": "swamp", "mountains": "mountains",
	"mountain_valley": "mountains", "water_boat": "water", "water_ferry": "water"}
const DUNGEON := "dungeon"
const ANY_WEATHER := "any"

static var _texts := {}


static func run(screen: FightScreen, party: Party) -> void:
	var where := terrain(screen)
	var weather := weather_of(where)
	if GameState.rules.dice.about(I18n.t("Packesel wiederfinden")).roll(100) > LOST:
		await Ui.message(text("found", where, weather))
		return
	var goods := party.donkey.entries
	party.donkey = null
	GameState.groups_changed.emit()
	var loss := I18n.t(TEXT_LOST_EMPTY) if goods.is_empty() else I18n.t(TEXT_LOST_LOADED) % LootPanel.describe(goods)
	await Ui.message(text("lost", where, weather) + "\n\n" + loss)


## Landschaft des Kampfs: unterwegs die des Wegs, sonst Ort, Sumpf oder unter Tage
static func terrain(screen: FightScreen) -> String:
	var landscape := screen._travel_landscape()
	var outdoors := FightDecor.is_outdoors(screen.battlefield, screen.map_name, landscape)
	if not landscape.is_empty():
		var travelled: String = TERRAINS.get(landscape, "steppe")
		return travelled if outdoors or travelled == "water" else DUNGEON
	match MapLoader.info(screen.map_name).place if not screen.map_name.is_empty() else SkyState.Place.CITY:
		SkyState.Place.DUNGEON:
			return DUNGEON
		SkyState.Place.SWAMP:
			return "swamp"
	return "town"


## Wetter der Welt, auch wenn das Kampffeld keines zeigt (Einteilung wie `FightWeather.choose`)
static func weather_of(where: String) -> String:
	if where == DUNGEON:
		return ANY_WEATHER
	var level: int = World.weather.level()
	if level >= 3:
		return "snow" if GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER else "rain"
	return "clouds" if level > 0 else "clear"


static func text(outcome: String, where: String, weather: String) -> String:
	if _texts.is_empty():
		_texts = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return I18n.t((_texts[outcome][where][weather] as Array).pick_random())
