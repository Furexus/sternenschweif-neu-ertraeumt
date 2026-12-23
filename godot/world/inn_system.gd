class_name InnSystem
extends Node
## Herbergen (Teil des Autoloads `World`): beim Tageswechsel nach `GameState.rules.inn` (gebuchte
## Tage zählen herunter, freie Betten der belagerten Herbergen neu).


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).day_passed.connect(_on_day_passed)


func _on_day_passed() -> void:
	GameState.rules.inn.daily(GameState.world)
