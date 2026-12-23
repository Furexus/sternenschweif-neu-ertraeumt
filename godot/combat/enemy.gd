class_name Enemy
extends Resource
## Gegnerart aus MONSTER.DAT (tools/daten/monster.json, docs/regeln/KAMPF.md): alle
## kampfrelevanten Werte als Vorlage. Viele Werte sind Würfelformeln; ein konkreter Gegner im Kampf
## würfelt sie beim Erzeugen aus (`FightEnemy.prepare`). Erzeugt von
## res://tools/build_fight_assets.gd.

enum Size { SMALL, MEDIUM, LARGE, HUGE }
## Ab dieser Nummer eigene Gegnerarten (`combat/enemies/`); ihr Name steht in den Übersetzungsdateien
const OWN_FIRST := 200

@export_group("Identität")
## Eintrag in MONSTER.DAT
@export var monster_id := 0
@export var display_name := ""
@export var figure: IsoFigure
## Bild im Kampfmenü (MONPICS.NVF)
@export var portrait: Texture2D
@export var level := 1
@export var size := Size.MEDIUM
@export var is_animal := false
## Bewaffnet (MONSTER.DAT 0x03, Gegnerblatt +3): nur dann wirkt Eisenrost
@export var armed := false
## Belegt ein zweites Feld hinter sich (KAMPF.md 8.3)
@export var two_cell := false
## Seitenlänge des Platzes großer Gegner: 2 = 2 × 2 Felder (Erzdämon, Bären, Spinnendämon), 3 = 3 × 3 (Mammut);
## siehe `FightFigure.square`
@export_range(1, 3) var span := 1

## Name in der Textsprache: `display_name` stammt aus MONNAMES.LTX der Hauptdaten; in einer anderen Textsprache
## (beide Fassungen, LOKALISIERUNG.md 5j) der Singular aus deren MONNAMES. Eigene Namen (z. B. ARKANDOR) bleiben.
func localized_name() -> String:
	if monster_id >= OWN_FIRST:
		return I18n.t(display_name)
	if NltTexts.language() == NltTexts.original_language():
		return display_name
	var own := NltTexts.original_text("MONNAMES", monster_id)
	if own.is_empty() or _singular(own) != display_name:
		return display_name
	var other := NltTexts.text("MONNAMES", monster_id)
	return _singular(other) if not other.is_empty() else display_name


## Grundform eines MONNAMES-Texts („Ork..s.“ → „Ork“, wie `items.singular` der Pipeline)
static func _singular(text: String) -> String:
	var parts := text.split(".")
	return parts[0] + parts[1] if parts.size() >= 2 else parts[0]


@export_group("Eigenschaften")
## Schlüssel wie Character.ATTRIBUTES: MU, KL, CH, FF, GE, IN, KK
@export var attributes: Dictionary[String, DiceRoll] = {}

@export_group("Energien und Schutz")
@export var life: DiceRoll
@export var astral: DiceRoll
@export var armour: DiceRoll
@export var magic_resistance: DiceRoll

@export_group("Kampf")
@export var attacks_per_round := 1
@export var attack := 0
@export var parry := 0
@export var damage_1: DiceRoll
@export var damage_2: DiceRoll
## Bewegungspunkte je Runde
@export var movement_points := 0
## Flieht, sobald die LE darunter fällt
@export var flee_at_life := 0

@export_group("Fernkampf")
@export var missiles := 0
@export var missile_damage: DiceRoll
## Die Schüsse kommen aus dem eigenen Leib (Hornsplitter der Morfu): statt eines Pfeils fliegt ein kleines Geschoss
@export var natural_missiles := false
@export var throwing_weapons := 0
@export var throwing_damage: DiceRoll

@export_group("Magie und Immunitäten")
## Zauberart des Gegners (255 = zaubert nicht)
@export var spell_type := 255
@export var immune_to_mundane_weapons := false
@export var immunity_flags := 0
## Lebensraub (eigene Gegnerart Vampir, A97): ein Treffer an einem Helden saugt zusätzlich diesen Wurf an LE, und der
## Gegner heilt sich um denselben Betrag; null = kein Lebensraub
@export var life_drain: DiceRoll
## Giftbiss (Haubenotter, A121): ein Treffer an einem Helden kostet zusätzlich diesen Wurf an LE, der Rüstungsschutz hilft
## dagegen nicht; null = kein Gift
@export var venom: DiceRoll

## Geist (Nachtalp, A121): halb durchsichtig und flackernd (`FigureHull`), seine Berührung geht durch jede Rüstung, und
## „Geister bannen“ vertreibt ihn auch im Kampf
@export var ethereal := false
## Satt (Nachtalp): hat er durch seinen Lebensraub so viele LE getrunken, verschwindet er; 0 = nie
@export var sated_at := 0
## Ansturm (Warzennashorn): zusätzlicher Schaden, wenn er in derselben Phase mindestens
## `CombatDSA2.CHARGE_FIELDS` Felder gelaufen ist; null = kein Ansturm
@export var charge: DiceRoll
## Gestank (Tatzelwurm): so viel schlechter sind AT und PA der Helden im Nahkampf gegen ihn
@export var stench := 0

@export_group("Belohnung")
## Abenteuerpunkte für den Sieg
@export var ap_reward := 0
