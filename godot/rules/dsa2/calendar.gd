class_name CalendarDSA2
extends CalendarRules
## Aventurischer Kalender nach DSA2 (`docs/regeln/RAST_UND_ZEIT.md` §4): 12 Monate zu 30 Tagen,
## dann 5 Namenlose Tage (Tag −5 … −1, Monat 13), 7-Tage-Woche, Feste. Tageswechsel,
## Datumstext und Jahreszeit wie im Original.

const MONTHS := 12
const MONTH_DAYS := 30
const NAMELESS_DAYS := 5
const WEEK_DAYS := 7
## Spielbeginn (neues Spiel): Rohalstag, 15. Rahja 17 Hal, 8:00, Woche 3
const START := {"time_seconds": 8 * 3600, "weekday": 0, "week": 3, "day": 15, "month": 12, "year": 17,
		"midweek_month_change": false}
## Tageszeit-Signale: 6, 8, 9, 10, 14, 20 und 22 Uhr
const SIGNAL_HOURS := [6, 8, 9, 10, 14, 20, 22]
## Tag von 7:00 bis 19:00 (Zeitanzeige)
const DAYLIGHT := Vector2i(7, 19)
## Jahreszeit je Monat (1–12): Firun–Phex Winter, Peraine–Rahja Frühling, Praios–Efferd Sommer,
## Travia–Hesinde Herbst
const SEASONS := [Season.SUMMER, Season.SUMMER, Season.SUMMER, Season.AUTUMN, Season.AUTUMN, Season.AUTUMN,
		Season.WINTER, Season.WINTER, Season.WINTER, Season.SPRING, Season.SPRING, Season.SPRING]
## Feste: Monat · 100 + Tag → Fest-ID; Name GLOBLTXT 273 + ID
const FESTIVALS := {
	101: 1, 102: 2, 103: 2, 205: 3, 215: 4, 216: 4, 301: 5, 309: 6, 316: 7, 329: 8, 330: 9,
	401: 10, 402: 11, 403: 11, 404: 12, 412: 13, 501: 14, 522: 15, 524: 16, 530: 17, 607: 18,
	630: 19, 701: 20, 730: 21, 805: 22, 830: 23, 916: 24, 924: 25, 930: 26, 1001: 27, 1018: 28,
	1101: 29, 1108: 30, 1121: 31, 1201: 32, 1202: 32, 1203: 32, 1204: 32, 1205: 32, 1206: 32,
	1207: 32, 1230: 33,
}
## Texte (GLOBLTXT): Monate 5–16, Wochentage 265–271, Datum 272, Fest 273 (+ ID), Namenlose Tage
## 307, Jahreszeiten 322–325
const TEXTS := "GLOBLTXT"
const TEXT_MONTH := 4
const TEXT_WEEKDAY := 265
const TEXT_DATE := 272
const TEXT_FESTIVAL := 273
const TEXT_NAMELESS := 307
const TEXT_SEASON := 322


func start_date() -> Dictionary:
	return START.duplicate()


## Wochentag +1 (nach dem letzten: Woche +1, nach einem Monatswechsel mitten in der Woche Woche 1);
## Tag +1, nach dem 30. Monat +1 (beginnt er an einem Wochenanfang, Woche +1, sonst merken), nach
## dem 12. Monat die Namenlosen Tage, danach 1. Praios des nächsten Jahres. Die Woche im Monat liest
## im Original niemand; sie zählt so wie dort (auch doppelt, wenn ein Monat am Rohalstag beginnt).
func next_day(clock: Clock) -> void:
	clock.weekday += 1
	if clock.weekday >= WEEK_DAYS:
		clock.weekday = 0
		if clock.midweek_month_change:
			clock.midweek_month_change = false
			clock.week = 1
		else:
			clock.week += 1
	clock.day += 1
	if clock.day == 0:
		clock.day = 1
		clock.month = 1
		clock.year += 1
	elif clock.day > MONTH_DAYS:
		clock.day = 1
		clock.month += 1
		if clock.weekday == 0:
			clock.week += 1
		else:
			clock.midweek_month_change = true
		if clock.month > MONTHS:
			clock.day = -NAMELESS_DAYS


func is_signal_hour(hour: int) -> bool:
	return hour in SIGNAL_HOURS


func is_daylight(clock: Clock) -> bool:
	return clock.hour() >= DAYLIGHT.x and clock.hour() < DAYLIGHT.y


## An den Namenlosen Tagen steht der Monat auf 13; er steht in keiner Tabelle der
## Jahreszeiten des Originals, das dann Herbst liefert
func season(clock: Clock) -> Season:
	return SEASONS[clock.month - 1] if clock.month <= MONTHS else Season.AUTUMN


func festival(clock: Clock) -> int:
	return FESTIVALS.get(clock.month * 100 + clock.day, 0)


func is_nameless_day(clock: Clock) -> bool:
	return clock.day < 0


## „Es ist Rohalstag der 15. Rahja (Frühling) im Jahre 17 Hal, 8 Uhr.“, an den Namenlosen Tagen der
## eigene Text; an einem Fest zusätzlich „Heute ist …“
func date_text(clock: Clock) -> String:
	var weekday := NltTexts.text(TEXTS, TEXT_WEEKDAY + clock.weekday)
	var text: String
	if is_nameless_day(clock):
		text = NltTexts.format(NltTexts.text(TEXTS, TEXT_NAMELESS), [weekday, clock.year, clock.hour()])
	else:
		text = NltTexts.format(NltTexts.text(TEXTS, TEXT_DATE), [weekday, clock.day,
				NltTexts.text(TEXTS, TEXT_MONTH + clock.month), NltTexts.text(TEXTS, TEXT_SEASON + season(clock)),
				clock.year, clock.hour()])
	var feast := festival(clock)
	if feast != 0:
		text += NltTexts.format(NltTexts.text(TEXTS, TEXT_FESTIVAL), [NltTexts.text(TEXTS, TEXT_FESTIVAL + feast)])
	return text


## „15. Rahja 17 Hal, 08:00“ bzw. „Namenloser Tag 3, 17 Hal, 08:00“
func short_date_text(clock: Clock) -> String:
	if is_nameless_day(clock):
		return I18n.t("Namenloser Tag %d, %d Hal, %s") % [clock.day + NAMELESS_DAYS + 1, clock.year, clock.clock_text()]
	return "%d. %s %d Hal, %s" % [clock.day, NltTexts.text(TEXTS, TEXT_MONTH + clock.month), clock.year,
			clock.clock_text()]
