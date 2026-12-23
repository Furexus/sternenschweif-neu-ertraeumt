class_name TownFight
extends RefCounted
## Kampf mit eigenen Gegnern auf dem Brett eines Originalkampfs (G16.1, Überfälle auf ein Lager in der Stadt; kein
## Vorbild im Original): Brett, Hindernisse und Startplätze der Helden kommen aus dem Kampf `board` (Kampf-Manifest,
## z. B. 157 HOLDUP auf STADT1), die Gegner aus `groups` auf dessen Gegnerplätzen der Reihe nach – höchstens so viele,
## wie der Kampf Plätze hat. Beute und Geld des Vorbilds entfallen, dafür die des Überfalls (`loot`, `money`). Gestartet wird wie der dynamische Kampf (Nummer 171
## mit fertiger Szene, `CampMode`).
##
##     var scene := TownFight.scene(157, [{"monster": 89, "count": 4}])

## Gegnergruppen [{monster, count}] auf dem Brett von Kampf `board` als Bauplan für `FightSceneBuilder`; leer, wenn es
## den Kampf nicht gibt
static func plan(board: int, groups: Array, loot: Array = [], money := 0) -> Dictionary:
	for fight: Dictionary in FightSceneBuilder.manifest().get("fights", []):
		if int(fight.get("nr", -1)) != board:
			continue
		var result := fight.duplicate(true)
		var slots: Array = fight.get("enemies", [])
		result.nr = DynamicFight.NUMBER
		result.name = "TOWN_%03d" % board
		result.loot = loot.duplicate()
		result.money = money
		result.enemies = []
		for group: Dictionary in groups:
			for i in int(group.get("count", 0)):
				if result.enemies.size() >= slots.size():
					break
				var slot: Dictionary = slots[result.enemies.size()]
				result.enemies.append({"monster": int(group.monster), "x": int(slot.x), "y": int(slot.y),
					"facing": int(slot.get("facing", 0)), "round": 0})
		return result
	return {}


## Die fertige Kampfszene (null ohne Manifest oder Kampf)
static func scene(board: int, groups: Array, loot: Array = [], money := 0) -> PackedScene:
	var fight := plan(board, groups, loot, money)
	if fight.is_empty():
		return null
	var root := FightSceneBuilder.build(fight)
	root.loot.assign(fight.loot)
	root.money = int(fight.money)
	root.decor_themes = PackedStringArray(FightDecor.board(board).get("themes", []))
	root.set_meta(&"plan", fight)   # zum Speichern im Kampf (FightSave)
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed
