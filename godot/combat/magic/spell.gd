class_name Spell
extends Resource
## Ein Zauberspruch (Helden und Monster), docs/regeln/KAMPF.md 14.
## Erzeugt von `tools/spells_godot.py`. Die Wirkung steht im Kampf in `CombatMagic` (DSA2 `CombatMagicDSA2`), außerhalb in
## `GameState.rules.magic` (`MagicDSA2`).

## Wer wird getroffen, aus Sicht des Zaubernden
enum Target {
	NONE,       ## kein Ziel bzw. der Zaubernde selbst (Helden: sofort, Monster: selbst)
	OPPONENTS,  ## die Gegenseite
	OWN_SIDE,   ## die eigene Seite
	ANY,        ## beide Seiten
	FIELD,      ## auch ein leeres Feld
}
## Einsatzort (Byte 5): beides, nur im Kampf, nie im Kampf
enum Usage { ANYWHERE, FIGHT_ONLY, NOT_IN_FIGHT }

## Spruchnummer (Helden 1–85, Monster 1–14)
@export var number := 0
@export var spell_name := ""
## Zauberfeld (Antimagie, Beherrschung, …; zauber.json „feld“), Gruppe im Zaubermenü des Kampfs
@export var school := ""
@export var monster := false
## Herkunft (Byte 0 der Spruchtabelle): Hexe, Druide, Magier oder eine der Elfenarten
@export var origin := Hero.HeroClass.NONE
## Eigenschaften der Probe (MU, KL, CH, FF, GE, IN, KK)
@export var trio: PackedStringArray = PackedStringArray()
## Feste AE-Kosten; −1 = variabel (eigene Berechnung im Spruch)
@export var ae_cost := -1
@export var usage := Usage.ANYWHERE
@export var target := Target.NONE
## Fernzauber (Zielwahl mit Sichtlinie), sonst Berührung (orthogonal angrenzend)
@export var ranged := false
## MR des Ziels zählt in der Probe
@export var uses_mr := false
## Darstellungsart des Magie-Treffers (KAMPFGRAFIK.md 6.1): 0 Magie-Treffer des Ziels,
## 3 Hexenknoten, 7/8 Beschwörung, sonst Glitzerregen
@export var display := 1
## Geräusch (noch nicht zugeordnet)
@export var sound := 0
## Würfelt selbst oder gar nicht: keine allgemeine Vorab-Probe
@export var own_test := false


## Skelettarius (A119 modern): der untere Wert des Regelwerks statt der 15 AE der Spruchtabelle
const SKELETTARIUS := 23
const SKELETTARIUS_COST := 7


## Feste AE-Kosten mit den Regelschaltern; −1 = variabel
func cost() -> int:
	if number == SKELETTARIUS and not monster and not Settings.rules.skelettarius_fifteen_ae:
		return SKELETTARIUS_COST
	return ae_cost


func usable_in_fight() -> bool:
	return usage != Usage.NOT_IN_FIGHT
