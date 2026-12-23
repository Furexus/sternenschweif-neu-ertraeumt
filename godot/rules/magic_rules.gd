class_name MagicRules
extends RefCounted
## Schnittstelle der Magie außerhalb des Kampfs (`Ruleset.magic`, G2.8): das Magie-Menü (Meditation,
## Zauber sprechen, Stabzauber), einen Spruch sprechen mit Probe, Wirkung und AE, Zauber aus
## Gegenständen und die Alchemie. Dazu die Kosten- und AE-Regeln, die der Kampf mitbenutzt
## (`CombatMagic`). Die Umsetzung für DSA2 ist `MagicDSA2`.
##
## Wo Fenster nötig sind, nimmt jede Funktion ein `ui` (`message`, `confirm`, `choose`, `number` wie
## `Ui`, das ohne Angabe gilt).

## Ergebnis eines Spruchs wie im Original (Zauberkontext +8): gelungen mit den Tabellenkosten,
## misslungen (halbe Kosten), misslungen ohne AE, abgebrochen ohne AE; > 0 = gelungen mit genau so
## vielen AE
const SUCCESS := -1
const FAILED := -2
const FAILED_FREE := 0
const ABORTED := -4

## Wo alchimistisch gebraut wird: im Lager oder in der Herberge (Gebäudetyp 3), dort mit `days`
## gebuchten Tagen (-1 = kein Zimmer) und der Schlafqualität des Zimmers (`RestRules.inn_quality`)
class Lodging:
	var inn := false
	var days := -1
	var quality := 0

var dice: Dice
var checks: CheckRules
var conditions: ConditionRules


func _init(ruleset_dice: Dice, ruleset_checks: CheckRules, ruleset_conditions: ConditionRules) -> void:
	dice = ruleset_dice
	checks = ruleset_checks
	conditions = ruleset_conditions


# --- Magie-Menü und Sprüche ----------------------------------------------------------------------

## Magie-Menü einer Rast (Herberge, Lager): Meditation, Zauber sprechen, Stabzauber. Liefert, ob die
## Rast damit verbraucht ist (Stabzauber) – dann geht dort heute keine Magie mehr.
func magic_menu(_hero: Hero, _ui: Object = null) -> bool:
	_missing("magic_menu")
	return false


## „Zauber sprechen“ (Charakterbildschirm, Magie-Menü): Spruch wählen, Ziel wählen, sprechen
func cast_menu(_hero: Hero, _ui: Object = null) -> void:
	_missing("cast_menu")


## `spell` von `hero` auf `target` (ein Held der Gruppe, sonst der Zaubernde selbst) sprechen:
## Probe, Wirkung, AE, Meldung. Liefert das Ergebnis (`SUCCESS` …).
func cast(_hero: Hero, _spell: Spell, _target: Hero = null, _ui: Object = null, _event := false, _event_cost := 0,
		_modifier := 0) -> int:
	_missing("cast")
	return ABORTED


## Zauber aus einem Gegenstand außerhalb des Kampfs (Ring, Amulett): ohne Probe und ohne AE
func cast_from_item(_hero: Hero, _spell_number: int, _ui: Object = null) -> void:
	_missing("cast_from_item")


## Meditation: Lebens- in Astralenergie wandeln. Liefert, ob sie stattfand.
func meditate(_hero: Hero, _ui: Object = null) -> bool:
	_missing("meditate")
	return false


## Den nächsten Stabzauber auf den Zauberstab legen. Liefert, ob es versucht wurde.
func enchant_staff(_hero: Hero, _ui: Object = null) -> bool:
	_missing("enchant_staff")
	return false


# --- Kosten (auch für den Kampf) -----------------------------------------------------------------

## AE, die ein Spruch nach seinem `result` kostet. `hero`: der Zaubernde, falls ein Held (Magierstab),
## `failed_cost`: was ein misslungener Spruch selbst vorgibt (0 = halbe Tabellenkosten)
func spell_cost(_hero: Hero, _spell: Spell, _result: int, _failed_cost := 0) -> int:
	_missing("spell_cost")
	return 0


## Der Held gibt `amount` AE aus (nie unter 0)
func spend_astral(_hero: Hero, _amount: int) -> void:
	_missing("spend_astral")


## Einen Gegenstand untersuchen lassen (Akademie in Lowangen, Ereignisknoten „Item identifizieren“): was ein sicher
## gelungener Analüs erkennt; liefert den Befund als Text
func identify(_item: Item) -> String:
	_missing("identify")
	return ""


## Klarum Purum: was das Heilen aller Gifte des Helden kostet (0 = nicht vergiftet), und es tun
func poison_cure_cost(_hero: Hero) -> int:
	_missing("poison_cure_cost")
	return 0


func cure_poisons(_hero: Hero) -> void:
	_missing("cure_poisons")


## Hexenspeichel: darf `points` LE heilen, wer `astral` AE hat?
func witch_saliva_allowed(_points: int, _astral: int) -> bool:
	_missing("witch_saliva_allowed")
	return false


# --- Alchemie ------------------------------------------------------------------------------------

## Alchemie anwenden (Talent): Rezept wählen und brauen. Liefert, ob gebraut wurde.
func alchemy(_hero: Hero, _lodging: Lodging, _ui: Object = null) -> bool:
	_missing("alchemy")
	return false


## Die Rezepte (Nummer in der Rezepttabelle), nach denen der Held brauen kann
func recipes(_hero: Hero) -> Array[int]:
	_missing("recipes")
	return []


## Ein Brauvorgang: Zutaten und AE verbrauchen, Probe; liefert die Meldung. `aborted`: abgebrochen
## (gilt als misslungen).
func brew(_hero: Hero, _recipe: int, _aborted := false) -> String:
	_missing("brew")
	return ""


func _missing(method: String) -> void:
	push_error("%s: %s fehlt im Regelwerk" % [get_script().resource_path.get_file(), method])
