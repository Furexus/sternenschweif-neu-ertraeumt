extends Node
## Abgleich der Kampfbelohnung aller Kämpfe 0–170 mit `tools/daten/kampf_daten.json` (G11.9): AP beim ersten und
## beim wiederholten Sieg über die Gegner der Kampfszene (`FightScreen.split_ap`, KAMPF.md 16.3), Beute und Geld der Szene.
##
##     Godot --headless --path godot res://tests/CheckFightAp.tscn

const DATA := "res://../tools/daten/kampf_daten.json"

var _errors := 0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(DATA)))
	var screen := FightScreen.new()
	var checked := 0
	# die Tabelle gibt das Original wieder: Verfolgerkämpfe wie im Original (A95)
	var five_fights := Settings.rules.pursuers_five_fights
	Settings.rules.pursuers_five_fights = true
	for fight: Dictionary in data.kaempfe:
		var number := int(fight.nr)
		var path := SceneRouter.fight_scene(number)
		if path.is_empty():
			_fail("Kampf %d: keine Szene" % number)
			continue
		var scene: FightScene = (load(path) as PackedScene).instantiate()
		var enemies: Array[FightEnemy] = []
		for node in scene.get_node("%Enemies").get_children():
			if node is FightEnemy:
				enemies.append(node)
		GameState.world.defeated_monsters.clear()
		var first: Dictionary = await screen.split_ap(enemies, [], number)
		var again: Dictionary = await screen.split_ap(enemies, [], number)
		var ap: Dictionary = fight.get("ap", {})
		if first.total != int(ap.get("erster_sieg", -1)) or again.total != int(ap.get("wiederholt", -1)):
			_fail("Kampf %d %s: AP %d/%d statt %s/%s" % [number, fight.name, first.total, again.total,
					ap.get("erster_sieg"), ap.get("wiederholt")])
		var loot: Array = fight.get("beute", []).map(func(entry: Dictionary) -> int: return int(entry.item))
		var money: Dictionary = fight.get("geld", {})
		var heller := int(money.get("dukaten", 0)) * 100 + int(money.get("silber", 0)) * 10 + int(money.get("heller", 0))
		if Array(scene.loot) != loot or scene.money != heller:
			_fail("Kampf %d %s: Beute %s / %d H statt %s / %d H" % [number, fight.name, scene.loot, scene.money, loot, heller])
		scene.free()
		checked += 1
	screen.free()
	GameState.world.defeated_monsters.clear()
	print("%d Kämpfe geprüft" % checked)
	Settings.rules.pursuers_five_fights = five_fights
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _fail(message: String) -> void:
	print("FEHLER %s" % message)
	_errors += 1
