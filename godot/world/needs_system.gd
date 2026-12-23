class_name NeedsSystem
extends Node
## Bedürfnisse der Helden (Teil des Autoloads `World`): zu jeder vollen Stunde Hunger und Durst nach
## `GameState.rules.needs`, jeder Held mit seiner Gruppe und deren Lage (`situation`), nicht im Kerker. Meldungen gehen
## an `EventBus.message`.


func _ready() -> void:
	(get_parent().get_node("Clock") as Clock).hour_passed.connect(_on_hour_passed)


## Rastbremse: die Herberge setzt sie, solange die Gruppe schläft, später auch das Lager
var slowdown := 0


## Lage der Gruppe eines Helden: im Gebäude bzw. in der Herberge (`Party.building`), Rastbremse, in einer Stadt
## (die Karte ist eine der sechs Städte bzw. die Testkarte; auf der Reise steht dort die Weltkarte,
## in Dungeons die Dungeonkarte; P18).
func situation(hero: Hero) -> NeedsRules.Situation:
	var result := NeedsRules.Situation.new()
	var group: Party = GameState.groups[hero.group - 1] if hero.group >= 1 and hero.group <= GameState.groups.size() \
		else GameState.active()
	result.in_building = group.building != 0
	result.in_inn = group.building == BuildingEntrance.Type.INN
	result.in_town = is_town(group.map)
	result.slowdown = slowdown
	return result


## Ist `map` eine Stadt? (Ortsart der Ortsszene: die sechs Städte des Originals und die Testkarte)
static func is_town(map: String) -> bool:
	return MapLoader.is_city(map)


func _on_hour_passed(_hour: int) -> void:
	var messages: Array[String] = []
	for hero in GameState.all_heroes():
		# Im Kerker kein Hunger und Durst (nur ohne Hafttage)
		if hero.jail_days == 0:
			GameState.rules.needs.hour(hero, GameState.group_of(hero), situation(hero), messages)
	for text in messages:
		EventBus.message.emit(text)
