extends Node
## Ausgang verlorener und geflohener Kämpfe (`FightAftermath`, KAMPF.md 16.2) über die Hauptszene: Kampfbeginn ohne
## handlungsfähigen Helden, Tod der Zurückgelassenen, versprengte Gruppe nach der Flucht aus einem Dungeon, Flucht im Freien,
## Niederlage mit einer zweiten Gruppe. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckFightAftermath.tscn

const DUNGEON := "BLUT3"
const MONSTER := 1
const PATIENCE_MS := 20000

var _errors := 0
var _result := -2
var _city_field := Vector2i.ZERO


## Meldungen verschwinden sofort
class SilentDialogs extends Dialogs:
	func message(_text: String, _timeout := 0.0) -> void:
		pass

	func confirm(_text: String) -> bool:
		return false

	func choose(_title: String, _options: Array, _disabled := [], _tooltips := {}) -> int:
		return 0


func _ready() -> void:
	if not ResourceLoader.exists(MapLoader.layout_path(DUNGEON)):
		print("Keine Kartenszenen - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	Ui.dialogs = SilentDialogs.new()
	await _check_helpless()
	await _check_dungeon_flight()
	await _check_solo_flight()
	await _check_outdoor_flight()
	await _check_second_group()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## F135: niemand kann handeln – der Kampf endet beim Aufbau, das Spiel läuft weiter (alle tot, F136)
func _check_helpless() -> void:
	await _place(DUNGEON)
	for hero in GameState.active().members:
		hero.life = 3
		hero.unconscious = true
	await _fight()
	await _await_end()
	_expect(_result == FightScreen.Result.DEFEAT, "Kampf ohne handlungsfähigen Helden endet als Niederlage (%d)" % _result)
	_expect(GameState.active().members.all(func(hero: Hero) -> bool: return hero.dead), "alle Bewusstlosen sind tot")
	_expect(GameOver.evaluate() == GameOver.Reason.DEAD, "das Spiel ist zu Ende")


## F136/F137: vier fliehen, einer liegt bewusstlos, einer ist tot
func _check_dungeon_flight() -> void:
	await _place(DUNGEON)
	var party := GameState.active()
	var heroes := party.members.duplicate()
	var start := party.field
	var money := party.money_heller
	var screen := await _fight()
	for slot in screen._hero_slots():
		var place := heroes.find(slot.hero)
		if place == 0:
			slot.hero.life = 2
			slot.hero.unconscious = true
		elif place == 1:
			GameState.rules.conditions.damage(slot.hero, slot.hero.life, [] as Array[String])
		else:
			slot.fled = true
	screen._check_end()
	await _await_end()
	_expect(_result == FightScreen.Result.FLED, "Flucht (%d)" % _result)
	_expect((heroes[0] as Hero).dead, "der zurückgelassene Bewusstlose ist tot")
	_expect(GameState.used_groups().size() == 5, "Tote zusammen, vier Geflohene einzeln: %d Gruppen" % GameState.used_groups().size())
	_expect(GameState.active().members == [heroes[2]], "gespielt wird mit dem ersten Geflohenen")
	var grave := GameState.groups[(heroes[0] as Hero).group - 1]
	_expect(grave.members == [heroes[0], heroes[1]] and grave.field == start, "die Toten liegen auf dem Kampffeld %s" % start)
	var fields: Array[Vector2i] = []
	for i in range(2, 6):
		fields.append(GameState.groups[(heroes[i] as Hero).group - 1].field)
	var map := EventLocation.map()
	_expect(fields.all(func(field: Vector2i) -> bool: return field != start and map.walkable(field.x, field.y)),
		"die Geflohenen stehen auf begehbaren Feldern: %s (Kampf auf %s)" % [fields, start])
	_expect(EventLocation.player().field == fields[0], "die Ansicht steht beim ersten Geflohenen")
	var sum := 0
	for i in GameState.used_groups():
		sum += GameState.groups[i].money_heller
	_expect(sum == money, "die Kasse geht nicht verloren (%d von %d)" % [sum, money])


## Einzelner Kämpfer flieht, die übrigen sahen zu: sie bleiben stehen und werden weiter gespielt
func _check_solo_flight() -> void:
	await _place(DUNGEON)
	var heroes := GameState.active().members.duplicate()
	var start := GameState.active().field
	var screen := await _fight({"only_heroes": [heroes[0]]})
	for slot in screen._hero_slots():
		slot.fled = true
	screen._check_end()
	await _await_end()
	_expect(GameState.used_groups().size() == 2 and GameState.active().members.size() == 5 and GameState.active().field == start
		and heroes.all(func(hero: Hero) -> bool: return not hero.dead), "Zweikampf: nur der Kämpfer ist versprengt, niemand stirbt")


## Außerhalb der Dungeons bleibt die Gruppe zusammen
func _check_outdoor_flight() -> void:
	await _place("KVIRASIM")
	var heroes := GameState.active().members.duplicate()
	_city_field = GameState.active().field
	var screen := await _fight({}, 1)
	for slot in screen._hero_slots():
		if slot.hero == heroes[0]:
			slot.hero.life = 2
			slot.hero.unconscious = true
		else:
			slot.fled = true
	screen._check_end()
	await _await_end()
	_expect(GameState.used_groups().size() == 1 and GameState.active().members.size() == 6 and (heroes[0] as Hero).dead
		and not (heroes[1] as Hero).dead, "in der Stadt: Gruppe zusammen, der Zurückgelassene tot")


## Niederlage, aber in einer anderen Gruppe kann noch jemand handeln: mit ihr geht es weiter
func _check_second_group() -> void:
	await _place(DUNGEON)
	var heroes := GameState.active().members.duplicate()
	var other := GameState.split_off([heroes[5]])
	GameState.groups[other].map = "KVIRASIM"
	GameState.groups[other].field = _city_field
	var screen := await _fight()
	for slot in screen._hero_slots():
		GameState.rules.conditions.damage(slot.hero, slot.hero.life, [] as Array[String])
	screen._check_end()
	await _await_end()
	_expect(GameState.active_group == other and EventLocation.map() != null and EventLocation.map().map == "KVIRASIM",
		"nach der Niederlage geht es mit der anderen Gruppe weiter (Gruppe %d)" % GameState.active_group)
	_expect(GameOver.evaluate() == GameOver.Reason.NONE, "kein Spielende")


func _place(map: String) -> void:
	GameState.guest = null
	for group in GameState.groups:
		group.members.clear()
	GameState.active_group = 0
	GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": map, "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)


func _fight(options := {}, number := DynamicFight.NUMBER) -> FightScreen:
	_result = -2
	if number == DynamicFight.NUMBER:
		options = options.merged({"scene": DynamicFight.scene_here([{"monster": MONSTER, "count": 1, "band": 0, "round": 0}])})
	_run(number, options)
	await _frames(3)
	return SceneRouter.current as FightScreen


func _run(number: int, options: Dictionary) -> void:
	_result = await SceneRouter.fight(number, options)


func _await_end() -> void:
	var until := Time.get_ticks_msec() + PATIENCE_MS
	while _result == -2 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if _result == -2:
		_expect(false, "der Kampf kehrt nicht zurück")
	await _frames(5)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print(("ok      " if condition else "FEHLER  ") + text)
	if not condition:
		_errors += 1
