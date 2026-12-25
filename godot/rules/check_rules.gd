class_name CheckRules
extends RefCounted
## Schnittstelle der Proben (`Ruleset.checks`). Ein Ergebnis > 0 heißt gelungen; der Betrag ist
## der Überschuss (z. B. geheilte LE). Eigenschaften gibt der Aufrufer als Kürzel ("MU", "JZ" …).
## Die Umsetzung für DSA2 ist `ChecksDSA2`.

## Ergebnis einer Probe, die auf jeden Fall misslingt (zwei 20er, unbekanntes Talent …)
const FAILED := -99

## Eine gewürfelte Probe (Eigenschaft, Talent, Zauber) mit {"title": „Held: Probe Wert“, "values": die Würfe,
## "result"}; `Ui.begin_shown_checks` zeigt sie in Gebäuden als Würfelfenster
signal checked(entry: Dictionary)
## Jede gewürfelte Probe, auch die stillen der Ereignisse (Würfelprotokoll `RollLog`)
signal probed(title: String, values: Array[int], success: bool, result: int)

var dice: Dice
## > 0: Proben melden sich nicht über `checked` (Ereignisse zeigen ihre Proben selbst, `EventHeroes.roll`)
var quiet := 0
## Bei der laufenden Probe gilt schon ein Ergebnis von 0 als Erfolg (`succeeded`, `at_zero`; Ereignisproben mit dem Feld
## `at_zero`), damit Würfelprotokoll und Fenster dasselbe melden wie das Ereignis
var counts_zero := false


func _init(ruleset_dice: Dice) -> void:
	dice = ruleset_dice


## Probe melden: immer über `probed`, über `checked` nur, wenn jemand zuhört und nicht `quiet`
func report(title: String, values: Array[int], result: int) -> void:
	probed.emit(title, values, succeeded(result, counts_zero), result)
	if quiet == 0 and checked.get_connections().size() > 0:
		checked.emit({"title": title, "values": values, "result": result})


## Gelungen? `at_zero`: die Stelle, an der das Original schon ein Ergebnis von 0 als Erfolg zählt
## (Regelvariante A10)
func succeeded(result: int, _at_zero := false) -> bool:
	return result > 0


## Chance (0–1), dass `attribute` gelingt (Protokolle, `CampLog`)
func attribute_chance(_character: Character, _abbr: String, _handicap: int) -> float:
	_missing("attribute_chance")
	return 0.0


## Chance (0–1), dass `skill` gelingt
func skill_chance(_hero: Hero, _skill_name: String, _difficulty: int) -> float:
	_missing("skill_chance")
	return 0.0


## Probe auf eine Eigenschaft (gute wie schlechte) mit Zuschlag `handicap`
func attribute(_character: Character, _abbr: String, _handicap: int) -> int:
	return _missing("attribute")


## Probe auf drei Eigenschaften `trio` mit Zuschlag `handicap`
func trio(_character: Character, _trio: PackedStringArray, _handicap: int) -> int:
	return _missing("trio")


## Ergebnis einer Probe auf drei Eigenschaften aus schon geworfenen Würfeln (der Kampf zeigt sie
## in Würfelfenstern)
func trio_result(_attribute_sum: int, _rolls: Array[int], _handicap: int) -> int:
	return _missing("trio_result")


## Talentprobe mit Erschwernis `difficulty` (negativ = Erleichterung)
func skill(_hero: Hero, _skill_name: String, _difficulty: int) -> int:
	return _missing("skill")


## Zielwert einer Talentprobe mit nur einem Würfel (Fernkampf); `attribute` liefert den Wert zu
## einem Eigenschaftskürzel (Held oder Kampffigur)
func single_target(_attribute: Callable, _skill_value: int, _handicap: int) -> int:
	return _missing("single_target")


## Ergebnis einer Probe mit nur einem Würfel gegen den Zielwert `target`
func single_result(_target: int, _roll: int) -> int:
	return _missing("single_result")


## Zuschlag einer Zauberprobe: Erschwernis `modifier`, Zauberwert, bei Sprüchen gegen die
## Magieresistenz die MR des Ziels
func spell_handicap(_spell: Spell, _spell_value: int, _target_mr: int, _modifier: int) -> int:
	return _missing("spell_handicap")


## Zauberprobe außerhalb des Kampfs
func spell(_caster: Hero, _spell: Spell, _modifier := 0, _target_mr := 0) -> int:
	return _missing("spell")


## Der Held, der für eine Talentprobe am besten (`best` = true) bzw. am schlechtesten geeignet ist,
## unter den verfügbaren; null, wenn keiner verfügbar ist
func hero_for_skill(_heroes: Array[Hero], _skill_name: String, _best: bool) -> Hero:
	_missing("hero_for_skill")
	return null


## Der verfügbare Held mit der höchsten Eigenschaft `abbr`
func hero_with_best_attribute(_heroes: Array[Hero], _abbr: String) -> Hero:
	_missing("hero_with_best_attribute")
	return null


func _missing(method: String) -> int:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
	return FAILED
