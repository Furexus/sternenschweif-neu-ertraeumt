class_name GodFavourText
extends RefCounted
## A84 modern (Forum D-15, Nutzerentscheidung 12.12.2026): Der Geweihte eines Tempels beschreibt im Gespräch beim
## Stichwort „Gunst von <Gott>“, wie sein Gott zur Gruppe steht (`WorldState.god_favour`) – in Worten, ohne Zahl.
## Mit A84 DSA2 gibt es das Stichwort nicht. Stufen: `docs/regeln/GEBAEUDE.md` 2 (Gunst erfragen).

## Untergrenzen der Stufen (Gunstpunkte; ein Silbertaler Opfer ist ein Punkt, ein Wunder kostet zehn): bis −1000,
## −999 bis −100, −99 bis −1, 0 bis 49, 50 bis 199, 200 bis 499, 500 bis 999, ab 1000
const STEPS: Array[int] = [-(1 << 30), -999, -99, 0, 50, 200, 500, 1000]
const TEXTS: Array[String] = [  # TR
	"»%s zürnt Euch, und das nicht wenig. Was immer Ihr getan habt – ohne große Buße werdet Ihr keine Gnade finden.«",
	"»%s ist Euch nicht wohlgesonnen. Ihr habt Euch etwas zuschulden kommen lassen, das Ihr wiedergutmachen solltet.«",
	"»Ein leiser Unmut. %s hat bemerkt, dass Ihr etwas schuldig geblieben seid.«",
	"»%s hat Euch bisher kaum beachtet. Ein Opfer könnte das ändern.«",
	"»%s ist Euch freundlich gesinnt, doch erwartet nicht zu viel. Ein kleines Wunder wäre wohl denkbar.«",
	"»%s ist Euch gewogen. Bittet in der Not, und Ihr werdet vielleicht erhört.«",
	"»%s hält große Stücke auf Euch. Ihr seid in diesem Haus stets willkommen.«",
	"»Selten habe ich jemanden gesehen, dem %s so sehr zugetan ist. Ihr steht in höchster Gunst.«",
]


## Stufe 0–7 zu einem Gunstwert
static func step(favour: int) -> int:
	var result := 0
	for i in STEPS.size():
		if favour >= STEPS[i]:
			result = i
	return result


## Die Beschreibung für den Gott `god` (Nummer wie `GameState.god_name`)
static func describe(god: int) -> String:
	var world := GameState.world
	var favour: int = world.god_favour[god] if god >= 1 and god < world.god_favour.size() else 0
	return I18n.t(TEXTS[step(favour)]) % GameState.god_name(god)
