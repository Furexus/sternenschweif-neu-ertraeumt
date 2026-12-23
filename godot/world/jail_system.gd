class_name JailSystem
extends Node
## Kerker (Teil des Autoloads `World`): um 8 Uhr zählen die Hafttage herunter (`CityGuard.daily`; das Original
## ruft es im 5-Minuten-Takt, wenn das 8-Uhr-Signal steht – korrigiert 04.11.2026, vorher Mitternacht);
## wer frei kommt, steht mit seiner Gruppe vor dem Kerker, GL411 geht an `EventBus.message`.
##
## `CityGuard` fragt es über die Dienste der Ereignisschicht (`EventBus.request`, G18.10): ein fester Verweis zöge beim
## Laden von `World` über die Ereignisse und den Reisemodus wieder `World` nach (Ladezyklus).

## Stunde des Signals, mit dem die Hafttage herunterzählen
const RELEASE_HOUR := 8


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).time_signal.connect(_on_time_signal)


func _on_time_signal(hour: int) -> void:
	if hour != RELEASE_HOUR:
		return
	if await EventBus.request(&"jail_daily"):
		EventBus.message.emit(await EventBus.request(&"jail_released_text"))
