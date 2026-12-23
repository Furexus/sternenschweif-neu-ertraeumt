class_name Hailstorm
extends RefCounted
## Hexenfluch Hagelschlag (A99 modern, Nutzerentscheidung 15.12.2026, `docs/analyse/4_VORSCHLAEGE_ZAUBER.md` Z-03): Der
## Spruch 71 (im Original Mutabili, ohne Wirkung) wird zum ersten Flächenzauber. Er gehört zur eigenen Gruppe
## „Hexenflüche“, nur Hexen können ihn sprechen und steigern; im Kampf trifft er auf ein beliebiges Feld (keine Sichtlinie nötig) und schlägt
## auf 3 × 3 Feldern jeden – Gegner wie Helden – mit 1W6+4 SP. Die Werte des Spruchs setzt `Database` ein, die Wirkung
## steht in `CombatMagicDSA2`, das Bild in `FightMagicView.show_hail`.

const NUMBER := 71
## Schlüssel der Zaubergruppe (wie `Spell.school`), angezeigt als `TEXT_SCHOOL`
const SCHOOL := "Hexenflüche"  # NO_TRANSLATE
## Feste Kosten (eigene Festlegung): etwas mehr als ein Ignifaxius mit 2W6, weil er mehrere trifft
const COST := 8
## Halbe Kantenlänge der Fläche: 1 = 3 × 3 Felder um das Zielfeld
const RADIUS := 1
## Schaden je Getroffenem: 1W6 + 4
const DAMAGE_DICE := 1
const DAMAGE_BONUS := 4
## Probe wie bei den Hexenflüchen des Regelwerks: Mut, Intuition, Charisma
const TRIO: PackedStringArray = ["MU", "IN", "CH"]

const TEXT_NAME := "Hagelschlag"
const TEXT_SCHOOL := "Hexenflüche"
const TEXT_DESCRIPTION := "Hexenfluch, nur für Hexen. Hagelkörner so groß wie Taubeneier prasseln auf 3 × 3 Felder um das Zielfeld und treffen jeden, der dort steht, Freund wie Feind: 1W6+4 SP. Kosten 8 AE."
const TEXT_NOBODY := "Der Hagel prasselt auf leeren Boden."


## Ist der Hagelschlag an Stelle des Mutabili im Spiel (Schalter A99 modern)?
static func active() -> bool:
	return Settings.rules != null and not Settings.rules.mutabili_original


## Der Spruch mit den Werten des Hagelschlags (aus dem Mutabili der Referenzdaten; `spell_name` bleibt der Schlüssel
## von `Hero.spells`)
static func make(base: Spell) -> Spell:
	var spell: Spell = base.duplicate()
	spell.school = SCHOOL
	spell.origin = Hero.HeroClass.WITCH
	spell.trio = TRIO
	spell.ae_cost = COST
	spell.usage = Spell.Usage.FIGHT_ONLY
	spell.target = Spell.Target.FIELD
	spell.ranged = true
	spell.uses_mr = false
	spell.own_test = false
	return spell


## Darf `hero` den Spruch sprechen bzw. steigern? Modern nur Hexen; jeder andere Spruch immer
static func allowed(hero: Hero, spell: Spell) -> bool:
	return spell == null or spell.number != NUMBER or spell.monster or not active() \
		or hero.hero_class == Hero.HeroClass.WITCH


## Felder der Fläche um `center`
static func area(center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in range(-RADIUS, RADIUS + 1):
		for dy in range(-RADIUS, RADIUS + 1):
			out.append(center + Vector2i(dx, dy))
	return out
