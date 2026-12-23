class_name FightRecord
extends RefCounted
## Aufzeichnung eines Prüflaufs von `CheckFightScreen` (G18.5, Code-Durchsicht §10.2): jeder Wurf der Regelwürfel
## (`Dice.rolled`: Bereich und Wert, in Reihenfolge) und am Ende der Zustand aller Figuren (LE, AE, Zustände, Feld,
## geflohen, AP, Gegenstände) und die Kasse. Vor dem Herauslösen der Kampfregeln (G18.6) einmal als Grundlage
## aufgezeichnet, nach jeder Scheibe erneut; beide müssen gleich sein – der Beweis, dass sich am Kampf nichts geändert
## hat. Gespeichert als JSON unter `user://fight_records/<Name>/<Gruppe>.json`.
##
##     Godot --path godot res://tests/CheckFightScreen.tscn -- --check=melee --record=vorher
##     python tools/kampf_aufzeichnung.py vergleiche vorher nachher

const DIR := "user://fight_records"

var rolls: Array = []
var _dice: Dice


func start() -> void:
	_dice = GameState.rules.dice
	_dice.rolled.connect(_on_rolled)


func _on_rolled(low: int, high: int, value: int) -> void:
	rolls.append([low, high, value])


## Endzustand des Kampfbildschirms `screen`
static func state_of(screen: FightScreen) -> Dictionary:
	var figures: Array = []
	for node in screen.battlefield.get_node("%Heroes").get_children() + screen.battlefield.get_node("%Enemies").get_children():
		var figure := node as FightFigure
		if figure == null:
			continue
		var entry := {"name": String(figure.name), "cell": [figure.cell.x, figure.cell.y], "fled": figure.fled,
			"statuses": _sorted_keys(figure.statuses)}
		if figure is FightHeroSlot:
			var hero: Hero = (figure as FightHeroSlot).hero
			if hero == null:
				continue
			entry.merge({"hero": hero.character_name, "le": hero.life, "ae": hero.astral_energy, "dead": hero.dead,
				"unconscious": hero.unconscious, "ap": hero.adventure_points, "items": _items(hero),
				"poisons": _sorted_keys(hero.poisons), "diseases": _sorted_keys(hero.diseases)})
		elif figure is FightEnemy:
			var enemy := figure as FightEnemy
			entry.merge({"le": enemy.life, "ae": enemy.astral_energy, "missiles": enemy.missiles_left,
				"throws": enemy.throws_left})
		figures.append(entry)
	return {"figures": figures, "money": GameState.active().money_heller, "round": screen.round_number}


static func _sorted_keys(values: Dictionary) -> Array:
	var keys := values.keys().map(func(key: Variant) -> String: return str(key))
	keys.sort()
	return keys


static func _items(hero: Hero) -> Array:
	var result: Array = []
	for slot in hero.body.keys() + hero.backpack.keys():
		var item := hero.item_at(slot)
		if item != null:
			result.append("%s=%d×%d%s" % [slot, item.item_index, hero.count_at(slot), " gebrochen" if item.broken else ""])
	result.sort()
	return result


## Aufzeichnung schreiben; liefert den Pfad
func save(label: String, group: String, screen: FightScreen) -> String:
	_dice.rolled.disconnect(_on_rolled)
	var dir := DIR.path_join(label)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(group + ".json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"group": group, "rolls": rolls, "state": state_of(screen)}, "\t"))
	return ProjectSettings.globalize_path(path)
