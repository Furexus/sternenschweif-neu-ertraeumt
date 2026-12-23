class_name CombatMagic
extends RefCounted
## Zauber im Kampf als Teil des Regelwerks (G18.6, Scheibe 4; Entwurf `docs/regeln/KAMPF_REGELWERK_ENTWURF.md` §5):
## Spruchliste, Zielprüfung, Probe, Kosten und die Wirkung je Spruch. Anders als Nah- und Fernkampf liefern die Sprüche
## keine fertige Schrittfolge: viele fragen mitten im Ablauf den Spieler (AE-Menge, Eigenschaft, Ziel) oder setzen
## Figuren aufs Brett. Die Regel steuert den Ablauf und ruft die Anzeige auf – die Darstellung (Zauberfolge, Geschoss,
## Effekte, Würfelfenster) steht in `FightMagicView`, Meldungen und Auswahlen im Kampfbildschirm. Würfe macht nur die
## Regel (`GameState.rules.dice`).
##
## Ein Kampf bekommt sein Objekt von `CombatRules.new_magic(screen)`; Umsetzung für DSA2: `CombatMagicDSA2`.
##
## Ergebnis einer Wirkung wie im Original (Kontext +8): `SUCCESS` gelungen (volle Kosten), > 0 gelungen mit genau so
## vielen AE, `FAILED` misslungen (halbe Kosten), `FAILED_FREE` misslungen ohne AE, `ABORTED` Abbruch ohne AE.

const SUCCESS := -1
const FAILED := -2
const FAILED_FREE := 0
const ABORTED := -4

var screen: FightScreen
var view: FightMagicView
var dice: Dice
## Heldensprüche nach Nummer, Monstersprüche nach Nummer (Daten, `Database` hält sie seit dem Start, G18.3)
var spells := {}
var monster_spells := {}
## Nur für die Testszene (`tools/SpellLab.tscn`): jeder Spruch gelingt ohne Probe, kostet keine AE und ist für jede
## Zauberklasse frei
var training := false


func _init(fight_screen: FightScreen) -> void:
	screen = fight_screen
	view = FightMagicView.new(fight_screen)
	dice = GameState.rules.dice
	spells = Database.hero_spells_by_number()
	monster_spells = Database.monster_spells()


## BP, die ein Spruch kostet
func cast_bp() -> int:
	return _missing("cast_bp")


## Sprüche, die der Held im Kampf sprechen kann
func castable(_slot: FightHeroSlot) -> Array[Spell]:
	_missing("castable")
	return []


## Warum ein Spruch im Zaubermenü gesperrt ist; OK = sprechbar
enum Block { OK, NOT_IN_FIGHT, NOT_ALLOWED, TOO_LOW, NO_ASTRAL }


## Alle Sprüche für das Zaubermenü, auch die gesperrten (`block_reason`)
func menu_spells(slot: FightHeroSlot) -> Array[Spell]:
	return castable(slot)


## Grund, warum `slot` den Spruch jetzt nicht sprechen kann
func block_reason(_slot: FightHeroSlot, _spell: Spell) -> Block:
	return Block.OK


## Im Kampf wirkbar?
func usable_in_fight(spell: Spell) -> bool:
	return spell.usable_in_fight()


## Geht ein Spruch, der sonst ohne Probe gelingt, durch die Vorab-Probe (Regelvariante)?
func probed_lightning(_spell: Spell) -> bool:
	return false


## AE-Spalte der Zauberliste
func cost_text(_spell: Spell) -> String:
	return ""


## Tooltip eines Heldenspruchs
func description(spell: Spell) -> String:
	return Database.spell_description(spell.number)


## Zielart eines Spruchs im Kampf (sonst `Spell.target`)
func fight_target(spell: Spell) -> Spell.Target:
	return spell.target


## Flächenzauber: die Felder, die er von `field` aus trifft; leer bei jedem anderen Spruch
func area_of(_spell: Spell, _field: Vector2i) -> Array[Vector2i]:
	return []


## Rückfrage, bevor der Spruch auf `field` gesprochen wird ("" = keine)
func confirm_text(_caster: FightFigure, _spell: Spell, _field: Vector2i) -> String:
	return ""


## Ein Gegner ist an der Reihe: Zustände können sich lösen. Liefert true, wenn er danach handeln kann.
func release_states(_enemy: FightEnemy) -> bool:
	return true


## Ein gefesselter Held will laufen: kommt er frei?
func break_bonds(_slot: FightHeroSlot) -> bool:
	return false


## Reichen die AE (feste Kosten)?
func affordable(_caster: FightFigure, _spell: Spell) -> bool:
	return false


## 0 oder die FIGHT.LTX-Nummer der Meldung, warum `target` auf `field` kein gültiges Ziel ist
func check_target(_caster: FightFigure, _spell: Spell, _target: FightFigure, _field: Vector2i) -> int:
	return _missing("check_target")


## Spruch sprechen: Probe, Darstellung, Wirkung, Kosten
func cast(_caster: FightFigure, _spell: Spell, _target: FightFigure, _field: Vector2i, _auto := false) -> void:
	_missing("cast")


## Zauber aus einem Gegenstand; false, wenn der Kampf den Spruch nicht kennt
func cast_item(_caster: FightFigure, _number: int, _target: FightFigure) -> bool:
	return false


## Meldung über Gegner, die im Lauf der Runde erscheinen (Exposami)
func arrivals_text() -> String:
	return ""


## Schatten (Ecliptifactus nach Regelwerk, A7): Kosten für `rounds` Kampfrunden
func shadow_cost(_rounds: int) -> int:
	return 0


## Probe auf drei Eigenschaften (WUERFELMECHANIK.md) mit drei sichtbaren W20 im linken Würfelfenster:
## gelungen, wenn die Summe der Eigenschaften − (Wurfsumme + Zuschlag) + 1 > 0 (Auswertung `GameState.rules.checks`);
## `forced_failure` lässt sie misslingen. Auch für die Selbstbeherrschung des Schattens.
func roll_trio(figure: FightFigure, title: String, trio: PackedStringArray, handicap: int,
		forced_failure := false) -> bool:
	var rolls: Array[int] = [dice.roll(20), dice.roll(20), dice.roll(20)]
	var attributes := 0
	for key in trio:
		attributes += figure.attribute(key)
	var success := GameState.rules.checks.trio_result(attributes, rolls, handicap) > 0 and not forced_failure
	await view.show_trio(figure, title, rolls, success)
	return success


## Fehlende LE einer Figur (Heilzauber, Wahl der KI)
func missing_life(figure: FightFigure) -> int:
	if figure is FightHeroSlot:
		return (figure as FightHeroSlot).hero.missing_life()
	var enemy := figure as FightEnemy
	return enemy.max_life - enemy.life


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return 0
