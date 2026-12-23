class_name SkyState
extends RefCounted
## Umgebungszustand der 3D-Ansicht (G3.5a, `docs/regeln/HIMMEL_UND_LICHT.md`): aus Uhrzeit, Ortsart,
## Lichtquelle und Wetter, wie das Original Himmel, Licht und Zeitanzeige wählt. Beide Darstellungen
## (`LocationSky`, klassisch und modern) und die Zeitanzeige im HUD (`TimeDisplay`) lesen ihn.
## Gerechnet wird in Ticks seit Mitternacht (90 je Minute, `Clock.ticks`).

enum Place {
	## Stadt: Himmel der Städte
	CITY,
	## Sümpfe des Vergessens (Dungeon 4): tags einfarbiger Himmel, nachts Sterne
	SWAMP,
	## jeder andere Dungeon: schwarz, Licht nach Lichtquelle
	DUNGEON,
}

const TICKS_PER_HOUR := 5400
## Tag am Himmel: 7:00 < Uhr ≤ 19:00
const DAY_BEGIN := 7 * TICKS_PER_HOUR
const DAY_END := 19 * TICKS_PER_HOUR
## Dazwischen Dunst ohne Dämmerung: 8:00–18:00
const HAZE_BEGIN := 8 * TICKS_PER_HOUR
const HAZE_END := 18 * TICKS_PER_HOUR
## Dämmerung in 16 Stufen zu 340 Ticks; ab Stufe 11 Sterne
const TWILIGHT_STEP := 340
const TWILIGHT_LAST := 15
const STARS_FROM := 11
## Lichttabelle: 16 = unveränderte Farbe, kleiner = Dunst, größer = dunkler
const NEUTRAL_SHADE := 16
const MAX_SHADE := 31
## Zeitanzeige: Sonne bzw. Mond rücken alle 853 Ticks einen Schritt weiter, Höhe aus einer Tabelle
const DISPLAY_STEP := 853
const DISPLAY_ARC: Array[int] = [18, 17, 16, 15, 14, 13, 12, 11, 11, 10, 9, 9, 8, 8, 7, 7, 6, 6, 5, 5,
	4, 4, 4, 3, 3, 3, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4,
	5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 11, 11, 12, 13, 14, 15, 16, 17, 18, 18]
## Bilder in TIMEDISP.NVF
enum DisplayFrame { DAY_SKY, DAY_FRONT, NIGHT_SKY, NIGHT_FRONT, SUNRISE, SUN, SUNSET, MOON }

var place := Place.CITY
var ticks := 0
## Tag am Himmel (7:00 < Uhr ≤ 19:00)
var daylight := false
## Dämmerungsstufe 0–15 (7–8 Uhr fallend, 18–19 Uhr steigend), sonst −1
var twilight := -1
## Sterne am Himmel
var stars := false
## Lichttabelle: Wert nah und fern (0–31, `NEUTRAL_SHADE` = unverändert)
var shade_near := NEUTRAL_SHADE
var shade_far := NEUTRAL_SHADE
## Wetterstufe 0–4 und Winter (für den modernen Himmel, G3.5d/e; das Original zeigt sie hier nicht)
var weather_level := 0
var winter := false
## Zeitanzeige: Tag (7:00 ≤ Uhr < 19:00) und Schritt 0–75 seit 7 bzw. 19 Uhr
var display_day := false
var display_step := 0


## `light`: Lichtquelle der Gruppe (im Original abgezogen als 2 × Licht);
## `dungeon_shade`: Grundwerte des Dungeons nah/fern
static func compute(time_ticks: int, location: Place, light := 0, dungeon_shade := Vector2i(6, 28),
		weather := 0, is_winter := false) -> SkyState:
	var state := SkyState.new()
	state.place = location
	state.ticks = time_ticks
	state.weather_level = weather
	state.winter = is_winter
	state.daylight = time_ticks > DAY_BEGIN and time_ticks <= DAY_END
	match location:
		Place.CITY:
			if state.daylight:
				if time_ticks < HAZE_BEGIN:
					@warning_ignore("integer_division")
					state.twilight = mini((HAZE_BEGIN - time_ticks) / TWILIGHT_STEP, TWILIGHT_LAST)
				elif time_ticks > HAZE_END:
					@warning_ignore("integer_division")
					state.twilight = mini((time_ticks - HAZE_END) / TWILIGHT_STEP, TWILIGHT_LAST)
				state.shade_near = NEUTRAL_SHADE
				state.shade_far = 2 * state.twilight if state.twilight >= 0 else 0
				state.stars = state.twilight >= STARS_FROM
			else:
				# Verlauf: 20 + 12 · i / 32 über die 32 Einträge
				state.shade_near = 20
				state.shade_far = MAX_SHADE
				state.stars = true
		Place.SWAMP:
			state.shade_near = NEUTRAL_SHADE if state.daylight else 30 - 2 * light
			state.shade_far = 0 if state.daylight else 28
			state.stars = not state.daylight
		Place.DUNGEON:
			state.shade_near = mini(dungeon_shade.x + 10 - 2 * light, MAX_SHADE)
			state.shade_far = dungeon_shade.y
	state.display_day = time_ticks >= DAY_BEGIN and time_ticks < DAY_END
	var since := time_ticks - DAY_BEGIN
	if not state.display_day:
		since = time_ticks - DAY_END
		if since < 0:
			since += 24 * TICKS_PER_HOUR
	@warning_ignore("integer_division")
	state.display_step = since / DISPLAY_STEP
	return state


## Zustand jetzt: Uhr und Wetter der Welt
static func now(location: Place, light := 0, dungeon_shade := Vector2i(6, 28)) -> SkyState:
	var clock: Clock = World.clock
	return compute(Clock.ticks(clock.time_seconds), location, light, dungeon_shade, World.weather.level(),
		GameState.rules.calendar.season(clock) == CalendarRules.Season.WINTER)


## Bild für Sonne bzw. Mond der Zeitanzeige
func display_sprite() -> DisplayFrame:
	if not display_day:
		return DisplayFrame.MOON
	if display_step < 6:
		return DisplayFrame.SUNRISE
	return DisplayFrame.SUN if display_step < 69 else DisplayFrame.SUNSET


## Höhe der Sonne bzw. des Monds in der Zeitanzeige (Pixel von oben)
func display_height() -> int:
	return DISPLAY_ARC[clampi(display_step, 0, DISPLAY_ARC.size() - 1)]
