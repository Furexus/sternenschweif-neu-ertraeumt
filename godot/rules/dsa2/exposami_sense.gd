class_name ExposamiSense
extends RefCounted
## Exposami außerhalb des Kampfs (A98 modern, Nutzerentscheidung 15.12.2026, `docs/analyse/4_VORSCHLAEGE_ZAUBER.md`
## Z-12): Einen Tag lang (Zeitgeber `exposami`, gesetzt von `MagicDSA2`) spürt die Gruppe lebende Wesen. Beim Betreten
## eines Dungeons mit Gefangenen nennt ein Text, dass dort jemand eingesperrt lebt, und die grobe Richtung vom Standort
## der Gruppe aus (Norden = kleines y). Die Hinterhalte der Reise stehen in den Ereignissen, die Kampfrunde und die
## Anzeige der Gegnerwellen im Kampfbildschirm.

const TIMER := &"exposami"
## Ein Tag
const SECONDS := 24 * 3600
## Gefangene je Karte: [Feld, Merker (alle müssen 0 sein), Text mit %s für die Richtung]; Sonderfälle in `_applies`
const PRISONERS := {
	"FINAL1": [[Vector2i(1, 12), [&"final1_ice_well_state"], TEXT_WARRIOR]],
	"BLUT2": [[Vector2i(1, 16), [&"blut2_thurazz_talked", &"blut2_praiodan_talked"], TEXT_CELLS],
		[Vector2i(2, 37), [&"blut2_spider_nest_destroyed"], TEXT_SPIDERS]],
	"FINAL3": [[Vector2i(23, 8), [&"final1_final_fight_won"], TEXT_DWARF]],
	"BINGE3": [[Vector2i(14, 1), [&"binge3_kobold_met"], TEXT_KOBOLD]],
	"BLUT1": [[Vector2i(25, 17), [&"blut1_dog_cage_state"], TEXT_DOGS]],
}
## Die Gruppe sitzt selbst im Kerker der Blutzinnen: dann kein Hinweis auf die Nachbarzellen
const BLUT2_PRISON := &"blut2_imprisonment_running"
## Bis zu diesen Abständen (Felder) „ganz nahe“ bzw. ohne Zusatz, darüber „weit“
const NEAR := 4
const MIDDLE := 14

const TEXT_WARRIOR := "Kaum habt Ihr das Gewölbe betreten, tastet der Exposami durch Stein und Dunkelheit. %s glimmt ein menschliches Leben – schwach und langsam, als schliefe dort jemand einen sehr tiefen, sehr kalten Schlaf. Es regt sich nicht."
const TEXT_CELLS := "Der Exposami zeigt Euch die Festung wie ein Netz aus Lichtern: unruhige Wachen überall. %s rühren sich zwei Lebensfunken kaum vom Fleck – eingesperrt, so scheint es: der eine wild und kräftig wie ein Ork, der andere ein Mensch, erschöpft, aber zäh."
const TEXT_SPIDERS := "%s spürt Ihr ein Gewimmel aus vielen kleinen, kalten Leben – und mitten darin ein großes."
const TEXT_DWARF := "%s spürt Ihr einen Zwerg. Sein Leben brennt hell vor Zorn, doch er bewegt sich nicht – gefesselt? Neben ihm ist etwas, das sich anfühlt wie ein Loch in der Welt."
const TEXT_KOBOLD := "%s huscht etwas Lebendiges, klein und quirlig – und Ihr habt das ungute Gefühl, dass es längst weiß, dass Ihr kommt."
const TEXT_DOGS := "%s spürt Ihr ein Knäuel unruhiger Tierleben, dicht an dicht und eingesperrt: Hunde, viele Hunde."
## Richtung: nahe, mittel, weit; die Himmelsrichtung im Dativ
const TEXT_NEAR := "Ganz nahe im %s"
const TEXT_MIDDLE := "Im %s"
const TEXT_FAR := "Weit im %s"
const TEXT_DIRECTIONS: Array[String] = [  # TR
	"Norden", "Nordosten", "Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten",
]


## Wirkt Exposami gerade (Schalter A98 modern, Zeitgeber läuft)?
static func active() -> bool:
	return not Settings.rules.exposami_without_effect and World.timers.is_running(TIMER)


## Die Gruppe hat die Karte `map` auf `field` betreten: die Gefangenen in der Nähe melden
static func on_arrival(map: String, field: Vector2i) -> void:
	if not active():
		return
	var lines: Array[String] = []
	for entry: Array in PRISONERS.get(map.to_upper(), []):
		if _applies(map.to_upper(), entry[1]):
			lines.append(I18n.t(entry[2]) % direction(field, entry[0]))
	if not lines.is_empty():
		await Ui.message("\n\n".join(lines))


static func _applies(map: String, flags: Array) -> bool:
	if map == "BLUT2" and GameState.world.flag(BLUT2_PRISON) != 0:
		return false
	return flags.all(func(flag: StringName) -> bool: return GameState.world.flag(flag) == 0)


## „Im Westen“, „Weit im Nordosten“ … von `from` nach `to` (Norden = kleines y)
static func direction(from: Vector2i, to: Vector2i) -> String:
	var delta := to - from
	var sector := posmod(roundi(atan2(float(delta.x), float(-delta.y)) / (PI / 4.0)), 8)
	var reach := maxi(absi(delta.x), absi(delta.y))
	var form := TEXT_NEAR if reach <= NEAR else (TEXT_MIDDLE if reach <= MIDDLE else TEXT_FAR)
	return I18n.t(form) % I18n.t(TEXT_DIRECTIONS[sector])
