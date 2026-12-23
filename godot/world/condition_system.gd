class_name ConditionSystem
extends Node
## Zustände der Helden (Teil des Autoloads `World`), nach `GameState.rules.conditions`: Zeitwirkungen
## und Sperren laufen mit jeder vergangenen Sekunde ab, Gifte in ihren Schritten (DSA2: alle 5
## Minuten), zu jeder vollen Stunde das Stündliche (Kettenhemd, Rausch), beim Tageswechsel die
## Krankheiten (mit der Gruppe des Helden für die Ansteckung). Ein Tollwutanfall öffnet die Auswahl,
## wie die Gruppe eingreift (`RabiesAttack`). Meldungen gehen an `EventBus.message`.


func _ready() -> void:
	var clock := get_parent().get_node("Clock") as Clock
	clock.advanced.connect(_on_advanced)
	clock.hour_passed.connect(_on_hour_passed)
	clock.day_passed.connect(_on_day_passed)
	EventBus.rabies_attack.connect(_on_rabies_attack)


func _on_advanced(before: int, after: int, seconds: int) -> void:
	var rules := GameState.rules.conditions
	var messages: Array[String] = []
	var heroes := GameState.all_heroes()
	for hero in heroes:
		rules.elapse_time(hero, seconds, messages)
	for _i in Clock.crossings(before, after, rules.poison_step_seconds()):
		for hero in heroes:
			rules.poison_tick(hero, messages)
	_send(messages)


func _on_hour_passed(hour: int) -> void:
	var messages: Array[String] = []
	for hero in GameState.all_heroes():
		GameState.rules.conditions.hourly(hero, hour, messages)
	_send(messages)


func _on_day_passed() -> void:
	var messages: Array[String] = []
	for hero in GameState.all_heroes():
		GameState.rules.conditions.daily(hero, GameState.group_of(hero), messages)
	PackDonkey.rest_all()
	_send(messages)


func _on_rabies_attack(hero: Hero) -> void:
	await RabiesAttack.run(hero)


func _send(messages: Array[String]) -> void:
	for text in messages:
		EventBus.message.emit(text)
