class_name Clock
extends Node
## Spieluhr (Teil des Autoloads `World`, `docs/regeln/RAST_UND_ZEIT.md` §2 und §4). Wer Zeit
## verstreichen lässt, ruft `advance` auf; die Systeme der Welt hören auf die Signale. Was ein
## Tageswechsel am Datum ändert, Namen, Feste und Jahreszeit kennt der Kalender des Regelwerks
## (`GameState.rules.calendar`, für DSA2 `CalendarDSA2`).
##
## Das Original zählt Ticks (90 je Minute, 129600 je Tag); die Uhr hier Sekunden, 1 Tick = 2/3 s
## (`ticks`). Zeitgeber und Ereignisse, die Werte des Originals tragen, rechnen in Ticks.

const DAY_SECONDS := 86400
const HOUR_SECONDS := 3600
## 3 Ticks je 2 Sekunden
const TICKS_PER_TWO_SECONDS := 3
## Diese Felder stehen im Spielstand (`SaveSerializer`, Block `TIME` des Originals): Uhrzeit,
## Wochentag, Woche im Monat, Datum, Merker „Monatswechsel mitten in der Woche“ und die vergangenen
## Tage (für `now`)
const SAVED: PackedStringArray = ["time_seconds", "weekday", "week", "day", "month", "year",
		"midweek_month_change", "elapsed_days"]

## Zeit ist vergangen: `before`/`after` sind Sekunden seit Spielbeginn (`now()`), `seconds` die
## Differenz. Ein Sprung kommt in Schritten bis zur nächsten vollen Stunde, jeder vor deren Tages-,
## Stunden- und Tageszeitsignalen; so laufen Gifte, Zeitwirkungen und Zeitgeber in der richtigen
## Reihenfolge zu Hunger, Durst und Krankheiten.
signal advanced(before: int, after: int, seconds: int)
## Eine volle Stunde ist erreicht (0–23)
signal hour_passed(hour: int)
## Eine der Tageszeiten des Kalenders ist erreicht (DSA2: 6, 8, 9, 10, 14, 20, 22 Uhr)
signal time_signal(hour: int)
## Ein neuer Tag hat begonnen (Datum schon weitergezählt)
signal day_passed

## Sekunden seit Mitternacht
var time_seconds: int = 0
## Wochentag 0–6, Woche im Monat, Tag (DSA2 an den Namenlosen Tagen −5 … −1), Monat, Jahr
var weekday: int = 0
var week: int = 1
var day: int = 1
var month: int = 1
var year: int = 0
## Ein Monat hat mitten in der Woche begonnen
var midweek_month_change := false
## Vergangene Tage seit Spielbeginn
var elapsed_days: int = 0


func _ready() -> void:
	reset()


## Zurück auf den Spielbeginn des Regelwerks (neues Spiel)
func reset() -> void:
	elapsed_days = 0
	var start := GameState.rules.calendar.start_date()
	for property: String in start:
		set(property, start[property])


## Sekunden seit Spielbeginn
func now() -> int:
	return elapsed_days * DAY_SECONDS + time_seconds


## Ticks des Originals zu Sekunden seit Spielbeginn bzw. einer Sekundenzahl
static func ticks(seconds: int) -> int:
	@warning_ignore("integer_division")
	return seconds * TICKS_PER_TWO_SECONDS / 2


func hour() -> int:
	@warning_ignore("integer_division")
	return time_seconds / HOUR_SECONDS


## Zeit weiterlaufen lassen: in Schritten bis zur nächsten vollen Stunde, je Schritt `advanced`, dann
## gegebenenfalls Tages-, Stunden- und Tageszeitsignal
func advance(seconds: int) -> void:
	var remaining := seconds
	while remaining > 0:
		var before := now()
		var to_hour := HOUR_SECONDS - time_seconds % HOUR_SECONDS
		var step := mini(remaining, to_hour)
		time_seconds += step
		remaining -= step
		var new_day := time_seconds >= DAY_SECONDS
		if new_day:
			time_seconds = 0
			elapsed_days += 1
			GameState.rules.calendar.next_day(self)
		advanced.emit(before, before + step, step)
		if step < to_hour:
			break
		if new_day:
			day_passed.emit()
		hour_passed.emit(hour())
		if GameState.rules.calendar.is_signal_hour(hour()):
			time_signal.emit(hour())


## „hh:mm“
func clock_text() -> String:
	@warning_ignore("integer_division")
	var minutes := (time_seconds % HOUR_SECONDS) / 60
	return "%02d:%02d" % [hour(), minutes]


## Wie viele Vielfache von `step` zwischen `before` (ausschließlich) und `after` liegen
static func crossings(before: int, after: int, step: int) -> int:
	@warning_ignore("integer_division")
	return after / step - before / step
