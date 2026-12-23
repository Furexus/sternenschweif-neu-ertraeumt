class_name TalkSystem
extends Node
## Gespräche (Teil des Autoloads `World`): die Abklingzähler der Tavernengäste (`WorldState.talk_cooldowns`) zählen
## stündlich herunter, wie in der Stundenroutine des Originals.


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).hour_passed.connect(_on_hour_passed)


func _on_hour_passed(_hour: int) -> void:
	count_down(GameState.world)


## Eine Stunde: jeder laufende Zähler eins weniger, abgelaufene fallen heraus
static func count_down(world: WorldState) -> void:
	for id: StringName in world.talk_cooldowns.keys():
		var left: int = world.talk_cooldowns[id] - 1
		if left <= 0:
			world.talk_cooldowns.erase(id)
		else:
			world.talk_cooldowns[id] = left
