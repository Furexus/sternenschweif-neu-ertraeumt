class_name CreationHistory
extends RefCounted
## Verlauf der Charaktererschaffung für „Rückgängig“ und „Vorwärts“ (Nutzerwunsch 26.12.2026): nach jeder Änderung ein Stand
## der ganzen Heldenleiste, zurück bis zum Anfang. Zum Stand gehört der Zustand der Würfel: Wer einen Wurf zurücknimmt und
## wiederholt, bekommt dasselbe Ergebnis – zurücknehmen verbessert keinen Wurf.

const MAX_STEPS := 1000

## Stände: {heroes: je Platz {} oder HeroFile-Inhalt, sources: je Platz Pfad, current, dice, naming}
var _steps: Array[Dictionary] = []
var _at := -1


func clear() -> void:
	_steps.clear()
	_at = -1


func can_undo() -> bool:
	return _at > 0


func can_redo() -> bool:
	return _at < _steps.size() - 1


## Stand festhalten, wenn sich etwas geändert hat. Buchstaben eines Namens zählen zusammen als ein Schritt; das bloße
## Ansehen der Kampfwerte ist keiner
func record(slots: Array, sources: Array, current: int) -> void:
	var heroes: Array = slots.map(func(slot: HeroCreation) -> Dictionary:
		return HeroFile.encode(slot.hero).duplicate(true) if slot != null else {})
	var step := {"heroes": heroes, "sources": sources, "current": current, "dice": GameState.rules.dice.to_save(), "naming": false}
	if _at < 0:
		_steps = [step]
		_at = 0
		return
	var last := _steps[_at]
	if last.heroes == heroes:
		last.sources = sources
		return
	if _without(last.heroes, false) == _without(heroes, false):
		step.naming = last.naming
		_steps[_at] = step
		return
	step.naming = _without(last.heroes, true) == _without(heroes, true)
	_steps.resize(_at + 1)
	if step.naming and last.naming:
		_steps[_at] = step
		return
	_steps.append(step)
	if _steps.size() > MAX_STEPS:
		_steps.pop_front()
	_at = _steps.size() - 1


## Einen Schritt zurück (−1) oder vor (+1): der Stand, der dann gilt; `changed` ist der Platz, an dem sich etwas ändert
func move(direction: int) -> Dictionary:
	var target := _at + direction
	if target < 0 or target >= _steps.size():
		return {}
	var before := _steps[_at]
	_at = target
	var step := _steps[_at].duplicate()
	step["changed"] = step.current
	for i in (step.heroes as Array).size():
		if step.heroes[i] != before.heroes[i] and not (step.heroes[i] as Dictionary).is_empty():
			step["changed"] = i
			break
	GameState.rules.dice.from_save(step.dice)
	return step


## Die Helden ohne das, was für sich kein Schritt ist: „Kampfwerte angesehen“ und (`names`) der Name
static func _without(heroes: Array, names: bool) -> Array:
	return heroes.map(func(data: Dictionary) -> Dictionary:
		if data.is_empty():
			return data
		var copy := data.duplicate(true)
		if copy.hero.get("creation") is Dictionary:
			copy.hero.creation.erase("weapons_done")
		if names:
			copy.erase("name")
			copy.hero.erase("character_name")
		return copy)
