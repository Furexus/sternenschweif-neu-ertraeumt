class_name CalendarRules
extends RefCounted
## Schnittstelle des Kalenders (`Ruleset.calendar`, G2.4): Spielbeginn, Tageswechsel, Namen,
## Feste, Jahreszeit, Tageszeit. Den Zustand (Uhrzeit, Datum) hält die Uhr `World.clock`; sie
## fragt hier, was ein Tageswechsel ändert. Die Umsetzung für DSA2 ist `CalendarDSA2`.

enum Season { WINTER, SPRING, SUMMER, AUTUMN }


## Startwerte der Uhr für ein neues Spiel: Feldname der `Clock` → Wert
func start_date() -> Dictionary:
	_missing("start_date")
	return {}


## Ein Tag ist vergangen: Wochentag, Datum (und was der Kalender sonst führt) an der Uhr weiterzählen
func next_day(_clock: Clock) -> void:
	_missing("next_day")


## Stunden, zu denen die Uhr ein Tageszeit-Signal gibt (`Clock.time_signal`)
func is_signal_hour(_hour: int) -> bool:
	_missing("is_signal_hour")
	return false


## Tag (für Landschaftsbilder, Ereignisse) oder Nacht
func is_daylight(_clock: Clock) -> bool:
	_missing("is_daylight")
	return true


func season(_clock: Clock) -> Season:
	_missing("season")
	return Season.SUMMER


## Fest des Tages (0 = keins)
func festival(_clock: Clock) -> int:
	return _missing("festival")


## Datum als Text, wie ihn das Spiel anzeigt
func date_text(_clock: Clock) -> String:
	return _missing_text("date_text")


## Kurzform für Listen (z. B. Spielstände)
func short_date_text(_clock: Clock) -> String:
	return _missing_text("short_date_text")


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return 0


func _missing_text(method: String) -> String:
	_missing(method)
	return ""
