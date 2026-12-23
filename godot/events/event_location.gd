class_name EventLocation
extends RefCounted
## Wo die Gruppe gerade ist, für die Ereignisse: die laufende Erkundung (`SceneRouter`), ihre Karte und
## die Spielfigur; ohne Erkundung (Prüfläufe, Kampf) null. Ortswechsel und Blickrichtung.


static func exploration() -> Node:
	return SceneRouter.current if SceneRouter.current_mode == &"exploration" and is_instance_valid(SceneRouter.current) else null


## Nur Prüfläufe (Pfadläufer G15.12): eine geladene Ortsszene ohne laufende Erkundung (Türen, Behälter)
static var map_override: MapLoader = null


static func map() -> MapLoader:
	var mode := exploration()
	if mode == null and is_instance_valid(map_override):
		return map_override
	return mode.get_node_or_null("Screen/View3D/Map") as MapLoader if mode != null else null


static func player() -> Player:
	var mode := exploration()
	return mode.get_node_or_null("Screen/View3D/Player") as Player if mode != null else null


static func building_screen() -> BuildingScreen:
	var mode := exploration()
	return mode.get_node_or_null("BuildingScreen") as BuildingScreen if mode != null else null


## Das Gebäude vor der Gruppe betreten (wie der Schritt nach vorn) und warten, bis sie wieder draußen
## ist; false, wenn dort keins ist
static func enter_front() -> bool:
	var current := map()
	var screen := building_screen()
	if current == null or screen == null:
		return false
	var ahead: Vector2i = player().field + Player.DIRECTION_VECTOR[player().facing]
	var entrance := current.entrance_at(ahead)
	if entrance == null or not await screen.enter_entrance(entrance):
		return false
	if screen.visible:
		await screen.left
	return true


## Die Gruppe auf eine Karte, ein Feld und eine Blickrichtung setzen (`facing` < 0 = Blick behalten).
## Gleiche Karte: nur die Figur versetzen; andere Karte: Erkundung neu laden. Ohne Erkundung nur die
## Werte der Gruppe.
static func travel(map_name: String, field: Vector2i, facing: int) -> void:
	var party := GameState.active()
	if facing < 0:
		facing = party.facing
	var target := MapLoader.scene_map(map_name) if not map_name.is_empty() else party.map
	var current := map()
	# Dieselbe Karte: nur versetzen. Die Testkarte steht für den Ort, dessen Ereignisse sie zeigt; zwei Karten eines
	# Ereignisorts (Binge-Ebene 6A/6B) sind dagegen verschiedene Szenen.
	var same := map_name.is_empty() or current != null and (current.map == target
			or current.map == MapLoader.TEST_MAP and MapLoader.place_of(current.map) == MapLoader.place_of(target))
	if current != null and player() != null and same:
		player().place(field, facing)
		return
	party.field = field
	party.facing = facing
	# Die Karte stellt die neue Erkundung selbst um: so erkennt sie die Ankunft (Auslöser „Betreten der Karte“)
	if SceneRouter.slot != null:
		SceneRouter.change_mode(&"exploration", {"map": target, "field": field, "facing": facing})
	else:
		party.map = target


## Blickrichtung setzen (0 N, 1 O, 2 S, 3 W)
static func face(facing: int) -> void:
	var party := GameState.active()
	party.facing = posmod(facing, 4)
	if player() != null:
		player().place(player().field, party.facing)
