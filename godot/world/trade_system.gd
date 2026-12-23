class_name TradeSystem
extends Node
## Läden und Märkte (Teil des Autoloads `World`): beim Tageswechsel nach `GameState.rules.trade`
## (DSA2: verärgerte Händler beruhigt, Liefertage der Läden und Tagesangebot der Märkte neu). Der Tageswechsel des Originals
## löscht außerdem die Hausverbote der Tempel und Schmieden – die der Tavernen, Herbergen und
## Bordelle bleiben.


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).day_passed.connect(_on_day_passed)


func _on_day_passed() -> void:
	GameState.rules.trade.daily(GameState.world, get_parent().get_node("Clock") as Clock)
	GameState.world.banned_temples.clear()
	GameState.world.banned_smiths.clear()
