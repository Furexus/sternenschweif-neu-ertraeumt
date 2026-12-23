extends Node
## Autoload `Ambience`: Umgebungsgeräusche als Schleife auf dem Bus „Ambience“ (Nutzerwunsch 19.12.2026, im Original
## nicht vorhanden; `docs/formate/AUDIO.md` 6). Wer gerade bestimmt, was klingt, meldet sich als Quelle an
## (`set_source`: Erkundung, Reise, Lager; `set_kind`: Gebäude); die zuletzt angemeldete gilt, bis ihr Knoten den Baum
## verlässt. Jede Quelle liefert eine Art (`KINDS`, z. B. „village_day“), wahlweise mit Zusätzen („+wolves“).
##
## - Wechselt die Art, blendet die Schleife sanft über (`FADE`).
## - Varianten (`ambience_tavern_1`, `_2` …) wechseln reihum beim nächsten Vorkommen der Art, nicht mittendrin –
##   außer in Dungeons und im Sumpf (`drift`): dort gleiten sie alle paar Minuten langsam ineinander.
## - Seltene Einzelklänge (`occasional`): Waffenklirren beim Waffenhändler (kurzer Ausschnitt, ein- und ausgeblendet),
##   Wolfsgeheul nachts.
## - Arten mit eigener Musik (`music_db`, Taverne) senken solange die Musik ab (`Music.set_duck`, PT44).
## Pegel und Ein/Aus je Klang aus dem erweiterten Tonmenü (`SoundEntry.play_volume_db`, `is_enabled`).

## Überblenden beim Wechsel der Art und beim langsamen Gleiten in Dungeons (Sekunden)
const FADE := 2.5
const DRIFT_FADE := 12.0
## Abstand des Gleitens in Dungeons (Sekunden, zufällig dazwischen)
const DRIFT_SECONDS := Vector2(150.0, 300.0)
const SILENT_DB := -60.0
## Musik leiser, solange die Tavernengeräusche (mit Musikern) laufen (PT44; Art mit `music_db`). Testspieler 23.12.2026: −18 dB war zu leise
const TAVERN_MUSIC_DB := -8.0
## Wie oft die Quelle befragt wird (Sekunden)
const CHECK_SECONDS := 1.0
## Tag für die Umgebungsgeräusche: 7 ≤ Stunde < 19 (wie der Himmel, `SkyState`)
const DAY_BEGIN_HOUR := 7
const DAY_END_HOUR := 19

## Seltene Einzelklänge: Reihe im Klangkatalog, Abstand (Sekunden, zufällig dazwischen), Länge eines Ausschnitts
## (0 = ganz) und Ein-/Ausblenden
const WOLVES := {"sounds": "ambience_wolves", "every": Vector2(90.0, 240.0), "clip": 0.0, "fade": 0.5}
const WEAPONS := {"sounds": "ambience_weapon_shop", "every": Vector2(25.0, 60.0), "clip": 4.0, "fade": 1.0}
## Zusätze hinter „+“ in einer Art
const EXTRAS := {"wolves": WOLVES}

## Arten: Schleifen (Reihen im Klangkatalog; alle Varianten bilden einen Vorrat), `drift` (Varianten gleiten ineinander),
## `occasional` (seltene Einzelklänge). Eine leere Schleifenliste ist Stille.
const KINDS := {
	"silence": {"loops": []},
	"village_day": {"loops": ["ambience_village_day"]},
	"village_day_sunny": {"loops": ["ambience_village_day", "weather_sunny"]},
	"village_night": {"loops": ["ambience_village_night"]},
	"city_day": {"loops": ["ambience_city_day"]},
	"city_night": {"loops": ["ambience_village_night"]},
	"swamp": {"loops": ["ambience_swamp"], "drift": true},
	"dungeon_binge": {"loops": ["ambience_dungeon_binge"], "drift": true},
	"dungeon_blutzinnen": {"loops": ["ambience_dungeon_blutzinnen"], "drift": true},
	"dungeon_phex_temple": {"loops": ["ambience_dungeon_phex_temple"], "drift": true},
	"dungeon_nameless_temple": {"loops": ["ambience_dungeon_nameless_temple"], "drift": true},
	"tavern": {"loops": ["ambience_tavern"], "music_db": TAVERN_MUSIC_DB},
	"inn": {"loops": ["ambience_inn"]},
	"merchant": {"loops": ["ambience_merchant"]},
	"weapon_shop": {"loops": ["ambience_merchant"], "occasional": WEAPONS},
	"smith": {"loops": ["ambience_smith"]},
	"market_stall": {"loops": ["ambience_market_stall"]},
	"temple": {"loops": ["ambience_temple"]},
	"weather_sunny": {"loops": ["weather_sunny"]},
	"weather_wind": {"loops": ["weather_wind"]},
	"weather_rain_light": {"loops": ["weather_rain_light"]},
	"weather_rain_heavy": {"loops": ["weather_rain_heavy"]},
	"weather_snow": {"loops": ["weather_snow_wind"]},
}

## Erkundung: Art je Karte (Name der Ortsszene) bzw. Dungeon-Präfix; Städte ohne Eintrag gelten als Dorf
const CITIES: PackedStringArray = ["LOWANGEN", "GASHOK"]
## Nachts kein Wolfsgeheul (mitten in der großen Stadt)
const NO_WOLVES: PackedStringArray = ["LOWANGEN"]
const DUNGEONS := {"BINGE": "dungeon_binge", "BLUT": "dungeon_blutzinnen", "PHEXTEMP": "dungeon_phex_temple",
	"FINAL": "dungeon_nameless_temple"}

## Gebäude: Art je `BuildingEntrance.Type` (Läden nach `ShopData.Kind`); ohne Eintrag Stille
const BUILDINGS := {BuildingEntrance.Type.TEMPLE: "temple", BuildingEntrance.Type.TAVERN: "tavern",
	BuildingEntrance.Type.INN: "inn", BuildingEntrance.Type.SMITH: "smith", BuildingEntrance.Type.MARKET: "market_stall",
	BuildingEntrance.Type.HEALER: "merchant", BuildingEntrance.Type.DEPOT: "merchant"}

## Wetterstufen der Reise: ab dieser leichter, ab der nächsten starker Niederschlag; ab `WIND_LEVEL` Wind
const WIND_LEVEL := 1
const RAIN_LEVEL := 3
const HEAVY_RAIN_LEVEL := 4

## Angemeldete Quellen: [Knoten, Callable → String]
var _sources: Array = []
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _clip_player: AudioStreamPlayer
## Die laufende Art (mit Zusätzen) und ihre Variante
var _kind := ""
var _entry: SoundEntry
## Nächste Variante je Art
var _next := {}
var _check_left := 0.0
var _drift_left := 0.0
var _occasional_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = &"Ambience"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
	_clip_player = AudioStreamPlayer.new()
	_clip_player.bus = &"Ambience"
	add_child(_clip_player)


## `source_owner` bestimmt ab jetzt die Umgebungsgeräusche: `resolver` liefert die Art (wird jede Sekunde gefragt)
func set_source(source_owner: Node, resolver: Callable) -> void:
	clear_source(source_owner)
	_sources.append([source_owner, resolver])
	_check_left = 0.0


## Feste Art für `source_owner` (Gebäude)
func set_kind(source_owner: Node, kind: String) -> void:
	set_source(source_owner, func() -> String: return kind)


func clear_source(source_owner: Node) -> void:
	_sources = _sources.filter(func(source: Array) -> bool: return source[0] != source_owner)
	_check_left = 0.0


## Die laufende Art (für Prüfungen), "" = keine
func current_kind() -> String:
	return _kind


## Die laufende Schleife (für Prüfungen), null = Stille
func current_entry() -> SoundEntry:
	return _entry


func _process(delta: float) -> void:
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_SECONDS
		var wanted := _wanted_kind()
		if wanted != _kind:
			_switch(wanted)
		# Musik absenken, solange eine Schleife mit eigener Musik hörbar läuft
		var audible := _entry != null and Settings.ambience_on and Settings.ambience_volume > 0.0
		Music.set_duck(float(_definition(_kind).get("music_db", 0.0)) if audible else 0.0)
	if _kind.is_empty():
		return
	var definition := _definition(_kind)
	if definition.get("drift", false):
		_drift_left -= delta
		if _drift_left <= 0.0:
			_drift_left = randf_range(DRIFT_SECONDS.x, DRIFT_SECONDS.y)
			var entry := _next_entry(_kind)
			if entry != null and entry != _entry:
				_fade_to(entry, DRIFT_FADE)
	var occasional: Dictionary = _occasional(_kind)
	if not occasional.is_empty():
		_occasional_left -= delta
		if _occasional_left <= 0.0:
			_occasional_left = randf_range(occasional.every.x, occasional.every.y)
			_play_occasional(occasional)


func _wanted_kind() -> String:
	while not _sources.is_empty():
		var source: Array = _sources[-1]
		var source_owner: Variant = source[0]
		if is_instance_valid(source_owner) and (source_owner as Node).is_inside_tree():
			return str((source[1] as Callable).call())
		_sources.pop_back()
	return ""


func _switch(kind: String) -> void:
	var same_base := kind.get_slice("+", 0) == _kind.get_slice("+", 0)
	_kind = kind
	var occasional := _occasional(kind)
	if not occasional.is_empty():
		_occasional_left = randf_range(occasional.every.x, occasional.every.y)
	if same_base and _entry != null:
		return   # nur die Zusätze haben gewechselt
	_drift_left = randf_range(DRIFT_SECONDS.x, DRIFT_SECONDS.y)
	_fade_to(_next_entry(kind), FADE)


static func _definition(kind: String) -> Dictionary:
	return KINDS.get(kind.get_slice("+", 0), {})


## Seltene Einzelklänge der Art (aus der Art selbst oder einem Zusatz)
static func _occasional(kind: String) -> Dictionary:
	var parts := kind.split("+")
	for i in range(1, parts.size()):
		if EXTRAS.has(parts[i]):
			return EXTRAS[parts[i]]
	return _definition(kind).get("occasional", {})


## Die nächste eingeschaltete Variante der Art reihum (null = Stille)
func _next_entry(kind: String) -> SoundEntry:
	var base := kind.get_slice("+", 0)
	var pool: Array[SoundEntry] = []
	for prefix: String in _definition(base).get("loops", []):
		for entry in SoundLibrary.get_default().variants(prefix):
			if entry.is_enabled() and entry.stream() != null:
				pool.append(entry)
	if pool.is_empty():
		return null
	var index: int = int(_next.get(base, 0)) % pool.size()
	_next[base] = index + 1
	return pool[index]


## Zur Schleife `entry` überblenden (null = ausblenden)
func _fade_to(entry: SoundEntry, seconds: float) -> void:
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	_entry = entry
	if old.playing:
		var out := create_tween()
		out.tween_property(old, "volume_db", SILENT_DB, seconds)
		out.tween_callback(old.stop)
	new.stop()
	if entry == null:
		return
	var stream := entry.stream().duplicate() as AudioStream
	AudioLoop.set_looping(stream, true)
	new.stream = stream
	new.volume_db = SILENT_DB
	new.play()
	create_tween().tween_property(new, "volume_db", entry.play_volume_db(), seconds)


## Ein seltener Einzelklang: ganz oder ein Ausschnitt mit Ein- und Ausblenden
func _play_occasional(occasional: Dictionary) -> void:
	var entry := Audio.next_variant(occasional.sounds)
	if entry == null or _clip_player.playing:
		return
	var stream := entry.stream()
	var length := stream.get_length()
	var clip: float = occasional.clip
	var start := randf_range(0.0, maxf(length - clip, 0.0)) if clip > 0.0 else 0.0
	var duration := minf(clip, length) if clip > 0.0 else length
	var fade: float = minf(occasional.fade, duration / 3.0)
	_clip_player.stream = stream
	_clip_player.volume_db = SILENT_DB
	_clip_player.play(start)
	var tween := create_tween()
	tween.tween_property(_clip_player, "volume_db", entry.play_volume_db(), fade)
	tween.tween_interval(maxf(duration - 2.0 * fade, 0.0))
	tween.tween_property(_clip_player, "volume_db", SILENT_DB, fade)
	tween.tween_callback(_clip_player.stop)


# --- Arten der Spielmodi ---------------------------------------------------------------------------------------------

func is_day() -> bool:
	var hour := World.clock.hour()
	return hour >= DAY_BEGIN_HOUR and hour < DAY_END_HOUR


## Erkundung: Dungeon bzw. Sumpf nach der Karte, sonst Stadt oder Dorf nach Tageszeit (Dorf bei schönem Wetter auch
## mit Vogelgezwitscher); nachts in Städten und Dörfern Wolfsgeheul (außer `NO_WOLVES`)
func location_kind(map_name: String, place: SkyState.Place) -> String:
	var upper := map_name.to_upper()
	if place == SkyState.Place.SWAMP:
		return "swamp"
	if place == SkyState.Place.DUNGEON:
		for prefix: String in DUNGEONS:
			if upper.begins_with(prefix):
				return DUNGEONS[prefix]
		return "silence"
	var city := upper in CITIES
	if is_day():
		if city:
			return "city_day"
		return "village_day_sunny" if World.weather.level() == 0 else "village_day"
	var kind := "city_night" if city else "village_night"
	return kind if upper in NO_WOLVES else kind + "+wolves"


## Reise und Lager: nach Wetter (Wetterstufe 0–4, im Winter Schnee statt Regen); nachts bei gutem Wetter die Nacht
## der Dörfer (Grillen, Käuzchen), im Lager dazu Wolfsgeheul
func travel_kind(camp := false) -> String:
	var level := World.weather.level()
	var kind := "weather_sunny"
	if level >= RAIN_LEVEL:
		var winter := GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER
		kind = "weather_snow" if winter else ("weather_rain_heavy" if level >= HEAVY_RAIN_LEVEL else "weather_rain_light")
	elif level >= WIND_LEVEL:
		kind = "weather_wind"
	elif not is_day():
		kind = "village_night"
	return kind + "+wolves" if camp and not is_day() else kind


## Gebäude: Art nach Gebäudeart (Läden: Marktstand, Waffenhändler oder Händler)
func building_kind(type: BuildingEntrance.Type, data: BuildingData) -> String:
	if type == BuildingEntrance.Type.SHOP:
		var shop := data as ShopData
		if shop != null and shop.index == TradeDSA2.MARKET_SHOP:
			return "market_stall"
		return "weapon_shop" if shop != null and shop.kind == ShopData.Kind.WEAPONS else "merchant"
	return BUILDINGS.get(type, "silence")
