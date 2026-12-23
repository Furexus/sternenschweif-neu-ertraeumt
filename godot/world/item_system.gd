class_name ItemSystem
extends Node
## Gegenstände, die mit der Zeit etwas tun (Teil des Autoloads `World`): nach
## `GameState.rules.items` je Zeitschritt (DSA2: jede Viertelstunde brennen Fackeln und Laternen ab).


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).advanced.connect(_on_advanced)


func _on_advanced(before: int, after: int, _seconds: int) -> void:
	var rules := GameState.rules.items
	for _i in Clock.crossings(before, after, rules.time_step_seconds()):
		for hero in GameState.all_heroes():
			rules.time_step(hero)
