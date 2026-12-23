extends Node
## Prüfung von Uhr, Kalender, Wetter und Zeitgebern (G2.4): Spielbeginn, Tageswechsel über
## Monatsende, Namenlose Tage und Jahreswechsel, Wochentage und Woche im Monat, Feste, Jahreszeit,
## Datumstext, Stunden-/Tageszeit-/Tagessignale, Tag und Nacht, Wetterfortschreibung, Zeitgeber mit
## „keine Magie“ und den Zählern der Ereignisse. Zahlen nach RAST_UND_ZEIT.md §4. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckCalendar.tscn

var _errors := 0
var _clock: Clock
var _calendar: CalendarDSA2


func _ready() -> void:
	_clock = World.clock
	_calendar = GameState.rules.calendar
	GameState.new_game()
	_clock.reset()
	_check_start()
	_check_days()
	_check_signals()
	_check_weather()
	_check_timers()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_start() -> void:
	print("Spielbeginn")
	_expect(_clock.day == 15 and _clock.month == 12 and _clock.year == 17 and _clock.weekday == 0
			and _clock.week == 3 and _clock.clock_text() == "08:00", "Rohalstag, 15. Rahja 17 Hal, 8:00, Woche 3")
	var text := _calendar.date_text(_clock)
	var parts := [NltTexts.text("GLOBLTXT", 265), NltTexts.text("GLOBLTXT", 16), NltTexts.text("GLOBLTXT", 323), "17", "8"]
	_expect(not NltTexts.text("GLOBLTXT", 265).is_empty() and parts.all(func(part: String) -> bool: return part in text),
			"Datumstext mit Wochentag, Monat Rahja, Jahreszeit Frühling, Jahr, Stunde")
	_expect(_calendar.season(_clock) == CalendarRules.Season.SPRING and _calendar.festival(_clock) == 0, "Frühling, kein Fest")


func _check_days() -> void:
	print("Tageswechsel")
	_clock.advance(15 * Clock.DAY_SECONDS)
	_expect(_clock.day == 30 and _clock.month == 12 and _clock.weekday == 1 and _calendar.festival(_clock) == 33,
			"30. Rahja: Feuertag, Fest 33")
	_expect(NltTexts.text("GLOBLTXT", 273 + 33) in _calendar.date_text(_clock), "Festname GLOBLTXT 273 + ID")
	_clock.advance(Clock.DAY_SECONDS)
	_expect(_clock.day == -5 and _clock.month == 13 and _calendar.season(_clock) == CalendarRules.Season.AUTUMN
			and _calendar.festival(_clock) == 0, "erster Namenloser Tag: Tag −5, Monat 13, Herbst wie im Original")
	_expect(_calendar.date_text(_clock).begins_with(NltTexts.format(NltTexts.text("GLOBLTXT", 307), [
			NltTexts.text("GLOBLTXT", 265 + _clock.weekday), 17, 8]).left(10)), "eigener Datumstext der Namenlosen Tage")
	_clock.advance(5 * Clock.DAY_SECONDS)
	_expect(_clock.day == 1 and _clock.month == 1 and _clock.year == 18 and _calendar.festival(_clock) == 1
			and _calendar.season(_clock) == CalendarRules.Season.SUMMER, "1. Praios 18 Hal: Sommersonnenwende, Sommer")
	_expect(_clock.weekday == (0 + 21) % 7 and _clock.elapsed_days == 21, "Wochentag läuft ohne Rücksicht auf Monate durch")
	# Monatsbeginn mitten in der Woche: beim nächsten Wochenanfang Woche 1
	_clock.weekday = 3
	_clock.day = 30
	_clock.month = 2
	_clock.week = 4
	_clock.advance(Clock.DAY_SECONDS)
	_expect(_clock.month == 3 and _clock.day == 1 and _clock.midweek_month_change, "Monatswechsel am Windstag gemerkt")
	_clock.advance(3 * Clock.DAY_SECONDS)
	_expect(_clock.weekday == 0 and _clock.week == 1 and not _clock.midweek_month_change, "nächste Woche ist Woche 1")


func _check_signals() -> void:
	print("Signale")
	_clock.time_seconds = 0
	var hours: Array[int] = []
	var signals: Array[int] = []
	var days := [0]
	var on_hour := func(hour: int) -> void: hours.append(hour)
	var on_signal := func(hour: int) -> void: signals.append(hour)
	var on_day := func() -> void: days[0] += 1
	_clock.hour_passed.connect(on_hour)
	_clock.time_signal.connect(on_signal)
	_clock.day_passed.connect(on_day)
	_clock.advance(Clock.DAY_SECONDS + 30 * 60)
	_clock.hour_passed.disconnect(on_hour)
	_clock.time_signal.disconnect(on_signal)
	_clock.day_passed.disconnect(on_day)
	_expect(hours.size() == 24 and hours[0] == 1 and hours[-1] == 0 and days[0] == 1, "24 Stundensignale, ein Tageswechsel")
	_expect(signals == [6, 8, 9, 10, 14, 20, 22], "Tageszeiten 6, 8, 9, 10, 14, 20, 22 Uhr")
	_clock.time_seconds = 7 * 3600
	var day := _calendar.is_daylight(_clock)
	_clock.time_seconds = 19 * 3600
	_expect(day and not _calendar.is_daylight(_clock), "Tag von 7 bis 19 Uhr")
	_expect(Clock.ticks(60) == 90 and Clock.ticks(Clock.DAY_SECONDS) == 129600, "90 Ticks je Minute, 129600 je Tag")


func _check_weather() -> void:
	print("Wetter")
	var world := GameState.world
	world.weather_index = -1
	var dice := GameState.rules.dice
	dice.forced.assign([7, 3])
	_clock.month = 4
	_expect(World.weather.level() == WeatherDSA2.LEVELS[8] and world.weather_index == 8,
			"Anfang: Index W10 = 7, dann W5 3 → +1 = 8, Stufe %d" % WeatherDSA2.LEVELS[8])
	_clock.month = 1
	dice.forced.assign([5])
	World.weather._on_day_passed()
	_expect(world.weather_index == 0, "Sommer: 8 + 5 − 2 − 1 = 10 → 0")
	_clock.month = 7
	dice.forced.assign([1])
	World.weather._on_day_passed()
	_expect(world.weather_index == 0 and world.weather_level == WeatherDSA2.LEVELS[0], "Winter: 0 + 1 − 2 + 1 = 0")
	dice.forced.clear()


func _check_timers() -> void:
	print("Zeitgeber")
	var timers := World.timers
	var hero := GameState.load_hero("res://assets/nlt/characters/pre-made/heroes/CALDRIN.tres")
	var spell := Database.spell("Blitz")
	timers.start_timer(TimerSystem.NO_MAGIC, 5400)
	_expect(GameState.rules.checks.spell(hero, spell) == ChecksDSA2.SPELL_BLOCKED, "keine Magie: Zauberprobe misslingt ohne Wurf")
	_clock.advance(30 * 60)
	_expect(timers.remaining(TimerSystem.NO_MAGIC) == 2700, "nach 30 Minuten noch 2700 Ticks")
	_clock.advance(3600)
	_expect(not timers.is_running(TimerSystem.NO_MAGIC) and not GameState.world.timers.has(TimerSystem.NO_MAGIC),
			"abgelaufen, Eintrag weg")
	GameState.rules.dice.forced.assign([1, 1, 1])
	_expect(GameState.rules.checks.spell(hero, spell) != ChecksDSA2.SPELL_BLOCKED, "danach wieder Magie")
	GameState.rules.dice.forced.clear()
	GameState.world.set_flag(&"lowangen_well_healing_timer", 129600)
	_clock.advance(12 * 3600)
	_expect(GameState.world.flag(&"lowangen_well_healing_timer") == 64800, "Zähler im Zeitgeberfeld läuft mit (Brunnen Lowangen)")
	_clock.advance(13 * 3600)
	_expect(GameState.world.flag(&"lowangen_well_healing_timer") == 0, "und hört bei 0 auf")


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
