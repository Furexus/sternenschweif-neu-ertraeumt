class_name Dice
extends RefCounted
## Würfel des Regelwerks (`Ruleset.dice`): alle Zufallswürfe der Spiellogik laufen hierüber,
## gleichverteilt wie die Würfe des Originals (proben.json). Ein eigener
## Zufallsgenerator, dessen Seed und Zustand im Spielstand stehen (`to_save`/`from_save`): Nach dem
## Laden fallen dieselben Würfe, Fehlerberichte lassen sich so nachstellen. Reine Darstellung
## (Würfeldrehung, Tonhöhe, Effektfarbe, Wortwahl) nutzt weiter Godots globalen Zufall.
##
## Prüfungen und der Debug-Befehl `force` legen Würfe vorher fest (`forced`); die kommen bei `roll`,
## `sum` und `between` zuerst, auf den Bereich des Wurfs begrenzt.

## Jeder Wurf von `roll`, `sum` und `between` (z. B. für das Lagerprotokoll `CampLog`)
signal rolled(low: int, high: int, value: int)
## Ein ganzer Wurf (bei `sum` alle Würfel zusammen) mit seiner Beschriftung (`about`, "" = keine) fürs Würfelprotokoll
## (`RollLog`): `up_to` bzw. `from` = er trifft bis bzw. ab diesem Wert (-1 = keine Schwelle, nur eine Menge)
signal logged(what: String, up_to: int, from: int, low: int, high: int, values: Array[int], modifier: int)
## Eine beschriftete Auswahl (`pick`)
signal picked(what: String, value: Variant)

## Beschriftung für Würfe, die nicht ins Protokoll gehören (Heldenerschaffung, reine Wortwahl)
const UNLOGGED := "-"

## Vorgegebene Würfe, der Reihe nach verbraucht (Prüfungen, Debug-Befehl `force`)
var forced: Array[int] = []
## Würfe mitschreiben (`start_recording`/`stop_recording`), z. B. für das Würfelfenster einer Probe
var _recorded: Array[int] = []
var _recording := false
## Beschriftung des nächsten Wurfs (`about`)
var _what := ""
var _up_to := -1
var _from := -1

## Geheimer Wurf: Solange an, erfährt das Würfelprotokoll nichts (A97, AS-4: der Spieler soll nicht wissen, ob es gelang)
var secret := false

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Wofür der nächste Wurf ist: `dice.about("…", 20).roll(100)`. `up_to` bzw. `from`: Er trifft bis bzw. ab diesem Wert.
## Gilt nur für den einen folgenden Wurf (`roll`, `sum`, `between`, `pick`).
func about(what: String, up_to := -1, from := -1) -> Dice:
	_what = what
	_up_to = up_to
	_from = from
	return self


## Ein Würfel mit `sides` Seiten: 1 bis `sides`
func roll(sides: int) -> int:
	return between(1, sides)


## `count` Würfel mit `sides` Seiten plus `modifier` (z. B. 2W6+2)
func sum(count: int, sides: int, modifier := 0) -> int:
	var total := modifier
	var values: Array[int] = []
	for i in count:
		values.append(_next(1, sides))
		total += values[-1]
	_report(1, sides, values, modifier)
	return total


## Gleichverteilt zwischen `low` und `high` (beide eingeschlossen)
func between(low: int, high: int) -> int:
	var value := _next(low, high)
	_report(low, high, [value], 0)
	return value


func _next(low: int, high: int) -> int:
	var value := clampi(forced.pop_front(), low, high) if not forced.is_empty() else _rng.randi_range(low, high)
	if _recording:
		_recorded.append(value)
	rolled.emit(low, high, value)
	return value


func _report(low: int, high: int, values: Array[int], modifier: int) -> void:
	var what := _what
	_what = ""
	if what != UNLOGGED and not secret:
		logged.emit(what, _up_to, _from, low, high, values, modifier)


## Ab jetzt jeden Wurf mitschreiben
func start_recording() -> void:
	_recorded.clear()
	_recording = true


## Mitschreiben beenden; liefert die Würfe seit `start_recording`
func stop_recording() -> Array[int]:
	_recording = false
	return _recorded.duplicate()


## Ein zufälliges Element (null bei leerer Liste). Wie `chance` nicht vorgebbar: Auswahlen sind
## keine sichtbaren Würfe und verbrauchen `forced` nicht.
func pick(values: Array) -> Variant:
	var what := _what
	_what = ""
	if values.is_empty():
		return null
	var value: Variant = values[_rng.randi_range(0, values.size() - 1)]
	if not what.is_empty() and what != UNLOGGED and not secret:
		picked.emit(what, value)
	return value


## Trifft mit Wahrscheinlichkeit 1 zu `one_in` ein (z. B. 2 = halbe-halbe); nicht vorgebbar
func chance(one_in: int) -> bool:
	return _rng.randi_range(1, one_in) == 1


## Neuer zufälliger Seed: beim Programmstart und bei jedem neuen Spiel aus dem Menü (`NewGameFlow`); Bot und
## Prüfszenen setzen danach ihren festen Seed (`set_seed`)
func new_seed() -> void:
	_rng.randomize()


## Fester Seed, z. B. für reproduzierbare Prüfungen
func set_seed(value: int) -> void:
	_rng.seed = value


## Seed und Zustand für den Spielstand, als Text (64 Bit passen nicht verlustfrei in eine JSON-Zahl)
func to_save() -> Dictionary:
	return {"seed": str(_rng.seed), "state": str(_rng.state)}


## Zustand aus dem Spielstand; ohne Angaben (älterer Spielstand) bleibt der jetzige
func from_save(data: Dictionary) -> void:
	if data.has("seed"):
		_rng.seed = str(data.seed).to_int()
	if data.has("state"):
		_rng.state = str(data.state).to_int()
