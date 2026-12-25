extends Node
## Prüfung der Reisebewegung (G10.2): Tempo aus Weg, Wetter und Gruppe (`GameState.rules.travel`),
## Eilmarsch mit Schaden und Regelvariante A27, Boot, Tempostufen; `TravelController` auf der echten
## Weltkarte: Takte und Uhr, Abschnitt bekannt, Kreuzung bekannt, Weg bis zum Halt, kürzester bekannter
## Weg, Umdrehen, Gleiten zwischen den Takten, Reiselage im Spielstand. Ohne `--headless` zusätzlich ein
## Bild des Reisemodus mit roter Wegline nach `screens/travel_mode.png`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckTravel.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const SHOES := 50
const TARGET := "res://../screens/travel_mode.png"

var _errors := 0
var _rules: TravelRules


## Antwortet in Ereignissen und Fragen der Reise der Reihe nach mit `answers` (dann 0), merkt sich die Texte
class ScriptedUi extends EventUi:
	var answers: Array[int] = []
	var texts: PackedStringArray = []

	func hero_screen(_hero: Hero) -> void:
		pass

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		texts.append(text)
		if options.is_empty():
			return -1
		return clampi(answers.pop_front() if not answers.is_empty() else 0, 0, options.size() - 1)

	func choose_heroes(_title: String, candidates: Array[Hero], _maximum: int) -> Array[Hero]:
		var chosen: Array[Hero] = []
		if not candidates.is_empty():
			chosen.append(candidates[0])
		return chosen

	func ask_number(_text: String, minimum: int, _maximum: int) -> int:
		return minimum


func _ready() -> void:
	if not ResourceLoader.exists(TravelMode.WORLD_MAP):
		push_error("%s fehlt – erst python tools/reise_godot.py ausführen" % TravelMode.WORLD_MAP)
		get_tree().quit(1)
		return
	_rules = GameState.rules.travel
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.world.weather_level = 0
	_check_speed()
	_check_forced_march_rules()
	var world_map: WorldMap = load(TravelMode.WORLD_MAP).instantiate()
	add_child(world_map)
	_check_walk(world_map)
	_check_plan(world_map)
	_check_turn_back(world_map)
	_check_forced_march_walk(world_map)
	_check_rides(world_map)
	_check_display(world_map)
	_check_save()
	_check_bar_rules(world_map)
	_check_underway_rules()
	_check_underway(world_map)
	world_map.queue_free()
	await _check_debug()
	await _check_places()
	await _check_halts()
	await _check_own_group()
	await _check_turn_back_question()
	await _check_events()
	GameState.world.clear()
	if DisplayServer.get_name() != "headless":
		await _save_image()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _fail(text: String) -> void:
	_errors += 1
	push_error(text)
	print("FEHLER: ", text)


func _expect(what: String, actual: Variant, wanted: Variant) -> void:
	if actual != wanted:
		_fail("%s: %s statt %s" % [what, actual, wanted])
	else:
		print("ok     %s = %s" % [what, actual])


## Drei gesunde Helden mit Schuhen
func _group() -> Array[Hero]:
	var heroes: Array[Hero] = []
	for file in ["TJALF", "DURIN", "YAZINDA"]:
		var hero := GameState.load_hero(HEROES + file + ".tres")
		hero.set_slot(TravelDSA2.FOOT_SLOT, Database.item(SHOES))
		hero.life = hero.max_life
		heroes.append(hero)
	return heroes


func _party() -> Party:
	var party := Party.new()
	party.members = _group()
	return party


func _route(street: TravelRoute.Street, landscape := TravelRoute.Landscape.STEPPE) -> TravelRoute:
	var route := TravelRoute.new()
	route.street = street
	route.landscape = landscape
	route.length = 10
	return route


func _check_speed() -> void:
	print("Tempo")
	var heroes := _group()
	var road := _route(TravelRoute.Street.IMPERIAL_ROAD)
	_expect("Reichsstraße, Wetter 0, gesund (14 × 10 × 13 / 4)", _rules.speed(road, 0, heroes, false), 455)
	_expect("Wetterstufe 1 (Faktor 12)", _rules.speed(road, 1, heroes, false), 546)
	_expect("Wetterstufe 4 (Faktor 7)", _rules.speed(road, 4, heroes, false), 318)
	_expect("sehr schlechter Pfad (7 × 10 × 13 / 4)", _rules.speed(_route(TravelRoute.Street.VERY_BAD_PATH), 0, heroes, false), 227)
	_expect("Fluss mit dem Boot (15)", _rules.speed(_route(TravelRoute.Street.RIVER, TravelRoute.Landscape.WATER_BOAT), 0, heroes, false), 487)
	_expect("Fluss ohne Boot (6)", _rules.speed(_route(TravelRoute.Street.RIVER, TravelRoute.Landscape.WATER_FERRY), 0, heroes, false), 195)
	_expect("Eilmarsch (455 × 13 / 10)", _rules.speed(road, 0, heroes, true), 591)
	heroes[0].set_slot(TravelDSA2.FOOT_SLOT, null)
	_expect("einer barfuß (Faktor 12)", _rules.speed(road, 0, heroes, false), 420)
	heroes[0].set_slot(TravelDSA2.FOOT_SLOT, Database.item(SHOES))
	heroes[1].unconscious = true
	_expect("einer bewusstlos, LE voll (Faktor 13)", (_rules as TravelDSA2).party_factor(heroes), 13)
	heroes[1].unconscious = false
	heroes[1].petrified = true
	_expect("einer versteinert (3 < 3 × 2: Faktor 9)", (_rules as TravelDSA2).party_factor(heroes), 9)
	heroes[1].petrified = false
	for hero in heroes:
		hero.life = 1
	_expect("alle fast tot (8 × LE < LE max: Faktor 9)", (_rules as TravelDSA2).party_factor(heroes), 9)
	for hero in heroes:
		@warning_ignore("integer_division")
		hero.life = hero.max_life / 2
	_expect("alle halb (Grundwert 12)", (_rules as TravelDSA2).party_factor(heroes), 12)
	_expect("Boot ab 28", _rules.boat_speed(28, 196), 600)
	_expect("Boot 30 → 31", _rules.boat_speed(30, 31), 600)
	_expect("Boot 31 → 30", _rules.boat_speed(31, 30), 350)
	_expect("Tempostufen 50/51/200/201/450/451", [50, 51, 200, 201, 450, 451].map(_rules.speed_stage), [0, 1, 1, 2, 3, 4])


func _check_forced_march_rules() -> void:
	print("Eilmarsch")
	var heroes := _group()
	heroes[0].max_life = 30
	heroes[0].life = 14
	heroes[1].max_life = 60
	heroes[1].life = 20
	heroes[2].max_life = 30
	heroes[2].life = 20
	_expect("geschwächt (≤ ½ und < 15, oder ≤ ⅓)", _rules.forced_march_weak(heroes), [heroes[0], heroes[1]])
	heroes[2].unconscious = true
	_expect("wer nicht laufen kann (3 × 1 ≥ 3 Mitglieder)", _rules.forced_march_blockers(heroes), [heroes[2]])
	# Eilmarsch: erst unmöglich, wenn 3 × (Tote/Bewusstlose + 2 × Versteinerte) ≥ Mitgliederzahl
	var bigger: Array[Hero] = heroes.duplicate()
	bigger.append(GameState.load_hero(HEROES + "TJALF.tres"))
	_expect("ein Bewusstloser in vier: Eilmarsch möglich", _rules.forced_march_blockers(bigger), [])
	heroes[2].unconscious = false
	heroes[2].petrified = true
	_expect("ein Versteinerter in vier zählt doppelt", _rules.forced_march_blockers(bigger), [heroes[2]])
	heroes[2].petrified = false
	heroes[2].unconscious = true
	var messages: Array[String] = []
	_rules.forced_march_toll(heroes, 0.5, messages)
	_expect("Schaden bei ½", [heroes[0].life, heroes[1].life], [12, 18])
	_rules.forced_march_toll(heroes, 1.0 / 30.0, messages)
	_expect("Schaden bei 1/30", [heroes[0].life, heroes[1].life], [11, 17])
	if messages.is_empty() or not messages[0].begins_with(NltTexts.text("FEATURE", TravelDSA2.TEXT_TOLL)):
		_fail("Meldung des Eilmarschs fehlt: %s" % [messages])
	else:
		print("ok     Meldung: %s" % messages[0])


## Abschnitt 0 (Kvirasim → 92, kleine Straße, Länge 62) bis zum nächsten Halt
func _check_walk(world_map: WorldMap) -> void:
	print("Laufen")
	var controller := _controller(world_map, 1)
	_expect("Kvirasim: Richtungen bekannt", world_map.known_directions(1), world_map.graph().directions(1))
	var exit := world_map.graph().exit_towards(1, world_map.route(0).dir_from)
	var path := world_map.graph().until_stop(exit)
	var started := World.clock.now()
	var crossings := {"1/30": 0, "1/2": 0}
	controller.progressed.connect(func(route: TravelRoute, before: float, after: float) -> void:
		if route.section == 0:
			if before < 1.0 / 30.0 and 1.0 / 30.0 <= after:
				crossings["1/30"] += 1
			if before < 0.5 and 0.5 <= after:
				crossings["1/2"] += 1)
	var stops: Array[int] = []
	controller.stopped.connect(func(junction: int) -> void: stops.append(junction))
	controller.walk(exit)
	_expect("Tempo auf Abschnitt 0 (13 × 10 × 13 / 4)", controller.speed, 422)
	var ticks_first := 0
	while controller.current_route() != null and controller.current_route().section == 0:
		controller.tick()
		ticks_first += 1
	_expect("Takte für Abschnitt 0 (62000 / 422)", ticks_first, 147)
	_expect("Uhr nach Abschnitt 0", World.clock.now() - started, 147 * TravelRules.TICK_SECONDS)
	_expect("Prüfpunkte 1/30 und 1/2 je einmal", crossings, {"1/30": 1, "1/2": 1})
	var guard := 0
	while controller.walking and guard < 5000:
		controller.tick()
		guard += 1
	var last := path[-1].target
	_expect("Halt am Ende des Wegs", stops, [last])
	_expect("steht an der Kreuzung", [controller.position().junction, controller.position().section], [last, -1])
	_expect("Halt ist ein Halt", world_map.graph().is_stop(last), true)
	for exit_step in path:
		if not world_map.is_known(exit_step.route):
			_fail("Abschnitt %d nach dem Laufen nicht bekannt" % exit_step.route.section)
	_expect("Richtungen am Halt bekannt", world_map.known_directions(last), world_map.graph().directions(last))
	_expect("gelaufene Abschnitte", controller.position().walked, PackedInt32Array(path.map(
		func(e: JunctionGraph.Exit) -> int: return e.route.section)))
	controller.queue_free()


## Routenplanung: nur über bekannte Abschnitte
func _check_plan(world_map: WorldMap) -> void:
	print("Routenplanung")
	GameState.world.travel_known_sections.clear()
	var controller := _controller(world_map, 1)
	var lowangen := world_map.place_at(7).junctions
	_expect("Kvirasim → Lowangen ohne bekannte Wege", controller.walk_to(lowangen), false)
	for route in world_map.routes():
		world_map.mark_known(route)
	_expect("Kvirasim → Lowangen mit allen Wegen", controller.walk_to(lowangen), true)
	var passed: Array[int] = []
	controller.junction_passed.connect(func(junction: int) -> void: passed.append(junction))
	var guard := 0
	while controller.walking and guard < 20000:
		controller.tick()
		guard += 1
	_expect("in Lowangen angekommen", controller.position().junction in lowangen, true)
	_expect("durchlaufene Kreuzungen = Abschnitte − 1", passed.size(), controller.position().walked.size() - 1)
	print("ok     %d Takte = %.1f Tage" % [guard, guard / float(TravelController.TICKS_PER_DAY)])
	GameState.world.travel_known_sections.clear()
	controller.queue_free()


func _check_turn_back(world_map: WorldMap) -> void:
	print("Umdrehen")
	var controller := _controller(world_map, 1)
	controller.walk(world_map.graph().exit_towards(1, world_map.route(0).dir_from))
	for i in 20:
		controller.tick()
	var progress := controller.position().progress
	controller.turn_back()
	_expect("nach dem Umdrehen", [controller.position().junction, controller.position().progress], [92, 62000 - progress])
	var ticks := 0
	while controller.walking and ticks < 1000:
		controller.tick()
		ticks += 1
	_expect("zurück in Kvirasim", [controller.position().junction, ticks], [1, 20])
	controller.queue_free()


func _check_forced_march_walk(world_map: WorldMap) -> void:
	print("Eilmarsch unterwegs (A27)")
	for late in [true, false]:
		Settings.rules.forced_march_late = late
		var controller := _controller(world_map, 1)
		controller.position().forced_march = true
		controller.party.members[0].max_life = 30
		controller.party.members[0].life = 14
		controller.walk(world_map.graph().exit_towards(1, world_map.route(0).dir_from))
		var at_start := controller.speed
		var messages: Array[String] = []
		while controller.current_route() != null and controller.fraction() < TravelController.SPEED_UPDATE_POINT:
			messages.append_array(controller.tick())
		# Ein Tageswechsel unterwegs kann das Wetter ändern; ab 1/3 gilt das Wetter von jetzt
		var now := _rules.speed(controller.current_route(), World.weather.level(), controller.party.members, true)
		_expect("A27 %s: Tempo am Anfang, ab 1/3" % ("an" if late else "aus"), [at_start, controller.speed],
			[422 if late else 548, now])
		while controller.current_route() != null and controller.current_route().section == 0:
			messages.append_array(controller.tick())
		_expect("Eilmarsch-Schaden je Abschnitt (1 + 2 + 1)", controller.party.members[0].life, 10)
		_expect("Meldungen", messages.size(), 3)
		controller.queue_free()
	Settings.rules.forced_march_late = true


## Gleiten zwischen den Takten (`_process`)
func _check_display(world_map: WorldMap) -> void:
	print("Anzeige")
	var controller := _controller(world_map, 1)
	controller.ms_per_day = 14400
	controller.walk(world_map.graph().exit_towards(1, world_map.route(0).dir_from))
	var moved: Array[Vector2] = []
	controller.moved.connect(func(point: Vector2) -> void: moved.append(point))
	var start := controller.point()
	controller._process(0.15)
	_expect("ein Takt nach 100 ms (14400 / 144)", controller.position().progress, 422)
	var after_tick := controller.point()
	var shown := moved[-1]
	if not (shown.distance_to(start) > 0.0 and shown.distance_to(after_tick) > 0.0):
		_fail("Figur gleitet nicht: %s zwischen %s und %s" % [shown, start, after_tick])
	else:
		print("ok     Figur gleitet: %s zwischen %s und %s" % [shown, start, after_tick])
	_expect("Tempostufe beim Laufen", controller.speed_stage(), 3)
	controller.hold(&"menu")
	_expect("Klick aufs Pferd: Anzeige steht, der Tempotext nennt das Lauftempo", [controller.speed_stage(),
		controller.speed_stage(true)], [0, 3])
	controller.release(&"menu")
	controller.hold(&"test")
	_expect("Tempostufe beim Halt", [controller.speed_stage(), controller.speed_stage(true)], [0, 0])
	controller.queue_free()


func _check_save() -> void:
	print("Spielstand")
	var party := _party()
	party.travel = TravelPosition.new()
	party.travel.junction = 92
	party.travel.section = 12
	party.travel.backwards = true
	party.travel.progress = 1234
	party.travel.plan = PackedInt32Array([5, 6])
	party.travel.forced_march = true
	var data := SaveCodec.encode_object(party)
	var loaded := Party.new()
	SaveCodec.decode_into(loaded, JSON.parse_string(JSON.stringify(data)))
	_expect("Reiselage nach dem Laden", [loaded.travel.junction, loaded.travel.section, loaded.travel.backwards,
		loaded.travel.progress, loaded.travel.plan, loaded.travel.forced_march],
		[92, 12, true, 1234, PackedInt32Array([5, 6]), true])


## A97 (FZ-2, FZ-5): Postkutsche bis zur nächsten Kreuzung, Hundeschlitten nur im Winter – doppeltes Tempo
func _check_rides(world_map: WorldMap) -> void:
	print("Kutsche und Hundeschlitten")
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var controller := _controller(world_map, 1)
	controller.walk(world_map.graph().exits(1)[0])
	controller._update_speed()
	var normal := controller.speed
	GameState.world.set_flag(TravelController.COACH_FLAG, 1)
	controller._update_speed()
	_expect("Postkutsche: doppelt", controller.speed, normal * 2)
	var guard := 0
	while GameState.world.is_set(TravelController.COACH_FLAG) and guard < 3000:
		controller.tick()
		guard += 1
	_expect("Postkutsche: an der Kreuzung vorbei", GameState.world.is_set(TravelController.COACH_FLAG), false)
	var month := World.clock.month
	World.timers.start_timer(TravelController.DOG_SLED_TIMER, 100000)
	for winter: bool in [false, true]:
		for candidate in range(1, 13):
			World.clock.month = candidate
			if (GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER) == winter:
				break
		_expect("Hundeschlitten, Winter %s" % winter, TravelController.rides(), winter)
	Settings.rules.no_extra_probes = true
	_expect("Hundeschlitten im Original", TravelController.rides(), false)
	Settings.rules.no_extra_probes = saved
	World.clock.month = month
	World.timers.start_timer(TravelController.DOG_SLED_TIMER, 0)
	controller.free()


func _controller(world_map: WorldMap, junction: int) -> TravelController:
	# Die Uhr läuft in den Prüfungen tagelang; das Wetter soll trotzdem Stufe 0 haben
	GameState.world.weather_level = 0
	var controller := TravelController.new()
	add_child(controller)
	controller.setup(world_map, _party(), junction)
	return controller


## Reiseleiste ohne Bildschirm: Infotexte, Landschaftsbild, Pferd, Kompassrose, Textbausteine des
## Eilmarschs
func _check_bar_rules(world_map: WorldMap) -> void:
	print("Reiseleiste")
	var dice := GameState.rules.dice
	for pair: Array in [[59, 0], [60, 1], [89, 1], [90, 2]]:
		dice.forced.assign([pair[0]])
		_expect("Infotext Landschaft Wald bei W100 = %d (MMASK 30 + 3 + %d)" % pair,
			TravelBar.info_text(TravelBar.Info.LANDSCAPE, TravelRoute.Landscape.FOREST),
			NltTexts.text("MMASK", 33 + pair[1]))
	var bar: TravelBar = load("res://travel/TravelBar.tscn").instantiate()
	add_child(bar)
	var route := _route(TravelRoute.Street.FIELD_PATH, TravelRoute.Landscape.FOREST)
	bar.show_state(route, 2, false, 3)
	_expect("Landschaftsbild: Wetter nachts, Wald, Weg", [(bar.get_node("%Weather") as TextureRect).texture.resource_path.get_file(),
		(bar.get_node("%Lands") as TextureRect).texture.resource_path.get_file(),
		(bar.get_node("%Streets") as TextureRect).texture.resource_path.get_file()], ["007.png", "001.png", "001.png"])
	bar.show_state(_route(TravelRoute.Street.RIVER, TravelRoute.Landscape.WATER_BOAT), 0, true, 0)
	_expect("auf dem Wasser kein Weg", (bar.get_node("%Streets") as TextureRect).texture, null)
	var horse: TravelHorse = bar.get_node("%Horse")
	horse.stage = 4
	var front: TextureRect = horse.get_node("Front2")
	var back: TextureRect = horse.get_node("Back2")
	var before := [front.position.x, back.position.x]
	horse.advance()
	_expect("Pferd Stufe 4: Streifen vorne +3, hinten +1", [front.position.x - before[0], back.position.x - before[1]], [3.0, 1.0])
	bar.queue_free()
	var rose: CompassRose = load("res://travel/compass_rose.gd").new()
	add_child(rose)
	rose.directions = world_map.graph().directions(92)
	var shown := []
	for direction in 8:
		if rose.direction_at(CompassRose.SPIKE_POSITIONS[direction] + Vector2(6, 6)) == direction:
			shown.append(direction)
	var possible := []
	for direction in 8:
		if world_map.graph().directions(92) & (1 << direction):
			possible.append(direction)
	_expect("Kompassrose an 92: anklickbare Spitzen = mögliche Richtungen", shown, possible)
	rose.place_in(Rect2(32, 0, 528, 360), Vector2(50, 20))
	_expect("Rose weicht der Gruppe oben links aus (oben rechts)", rose.position, Vector2(32 + 528 - 51 - 10, 10))
	rose.queue_free()
	var menus := TravelMenus.new(null)
	var heroes := _group()
	_expect("Eilmarsch-Sperre für drei Helden", menus._list(heroes, TravelMenus.TEXT_BLOCKED_ONE,
		TravelMenus.TEXT_BLOCKED_FIRST, TravelMenus.TEXT_BLOCKED_LAST),
		NltTexts.format(NltTexts.text("FEATURE", 41), ["Tjalf"]) + NltTexts.format(NltTexts.text("FEATURE", 42), ["Durin"])
		+ NltTexts.format(NltTexts.text("FEATURE", 43), [heroes[2].character_name]))


## Unterwegs (G10.6), Regeln: Schuhe, Barfuß, Mittagshalt, Verfolgerkampf
func _check_underway_rules() -> void:
	print("Unterwegs: Regeln")
	var dice := GameState.rules.dice
	var heroes := _group()
	var messages: Array[String] = []
	(GameState.rules.items.own(heroes[0], TravelDSA2.FOOT_SLOT) as Armour).shoe_wear = 10
	heroes[1].set_slot(TravelDSA2.FOOT_SLOT, null)
	var life := heroes[1].life
	dice.forced.assign([1, 50])
	_rules.footwear(heroes, true, messages)
	_expect("Schuhe bei Verschleiß 10 hin, Barfuß 1 LE, Verschleiß +1 mit 1/80", [heroes[0].item_at(TravelDSA2.FOOT_SLOT),
		heroes[1].life, (heroes[2].item_at(TravelDSA2.FOOT_SLOT) as Armour).shoe_wear], [null, life - 1, 1])
	_expect("Vorlage der Schuhe unverändert", (Database.item(SHOES) as Armour).shoe_wear, 0)
	_expect("Meldungen Schuhe und barfuß", [messages[0].begins_with(NltTexts.format(NltTexts.text("FEATURE", 38), [heroes[0].genitive_name()]).left(10)),
		messages[1].begins_with(NltTexts.text("FEATURE", 66).replace("@", " ").left(20))], [true, true])
	dice.forced.clear()
	heroes = _group()
	dice.forced.assign([6, 100, 100])
	_rules.noon_weather(heroes, 4, 1, TravelRoute.Landscape.STEPPE, messages)
	_expect("Sturm ohne Kopf und Umhang: Dumpfschädel mit W100 = 6 (6 %)", heroes[0].active_disease(), Hero.Disease.NUMBSKULL)
	dice.forced.clear()
	heroes = _group()
	heroes[0].set_slot(TravelDSA2.CLOAK_SLOT, Database.item(TravelDSA2.WINTER_COAT))
	messages.clear()
	life = heroes[0].life
	dice.forced.assign([2])
	_rules.noon_weather(heroes, 0, 2, TravelRoute.Landscape.STEPPE, messages)
	_expect("Sommer im Wintermantel: Hitze, W2 − 1 = 1 LE", [messages.size() >= 1, heroes[0].life], [true, life - 1])
	dice.forced.assign([3])
	var north := _rules.pursuer_fight(0)
	dice.forced.assign([8])
	_expect("Verfolger nach Norden (W10 3 / 8)", [north, _rules.pursuer_fight(0)], [97, 91])
	dice.forced.clear()


## Unterwegs (G10.6) mit dem Controller: Wasserpause, Verfolger, Mittagshalt, Hunger
func _check_underway(world_map: WorldMap) -> void:
	print("Unterwegs")
	GameState.world.clear()
	GameState.world.weather_index = 0
	var controller := _controller(world_map, 1)
	var shown: Array[String] = []
	var _underway := TravelUnderway.new(controller, func(text: String) -> void: shown.append(text))
	var skin := Database.item(TravelDSA2.WATERSKIN).duplicate() as Food
	skin.fill = Food.Fill.EMPTY
	controller.party.members[0].add_to_backpack(skin)
	var route := world_map.route(14)
	controller.teleport_to_route(route, 0.5)
	while controller.current_route() == route and controller.fraction() < 0.7:
		controller.tick()
	var filled: Array = controller.party.members[0].backpack.values().filter(func(item: Item) -> bool:
		return item is Food and item.item_index == TravelDSA2.WATERSKIN)
	_expect("Wasserpause an Abschnitt 14: Schlauch voll, Meldung", [(filled[0] as Food).fill, shown.has(NltTexts.text("FEATURE", 83))],
		[Food.Fill.FULL, true])
	# Verfolger: Warner getroffen, Salamanderstein dabei, schon 19 nah
	GameState.world.set_flag(TravelUnderway.PURSUIT_FLAG, 1)
	controller.party.members[1].add_to_backpack(Database.item(TravelUnderway.SALAMANDER_STONE))
	GameState.world.travel_pursuers = 19
	var with_pursuers := world_map.routes().filter(func(r: TravelRoute) -> bool: return r.pursuer_step > 0)[0] as TravelRoute
	controller.teleport_to_junction(with_pursuers.from_junction)
	shown.clear()
	controller.walk(world_map.graph().exit_towards(with_pursuers.from_junction, with_pursuers.dir_from))
	while controller.current_route() == with_pursuers and controller.fraction() < 0.4:
		controller.tick()
	@warning_ignore("integer_division")
	_expect("Verfolger: Warnung und Angriff, Abstand (19 + %d − 18) / 2, ein Kampf" % with_pursuers.pursuer_step,
		[shown.has(NltTexts.text("FEATURE", 23)), shown.has(NltTexts.text("RCHEATXT", 14)), GameState.world.travel_pursuers,
		GameState.world.travel_pursuer_fights], [true, true, (19 + with_pursuers.pursuer_step - 18) / 2, 1])
	# A95 (Forum B-31): nach fünf Kämpfen ist nur im Original Schluss
	var five_fights := Settings.rules.pursuers_five_fights
	for original: bool in [true, false]:
		Settings.rules.pursuers_five_fights = original
		GameState.world.travel_pursuers = 19
		GameState.world.travel_pursuer_fights = 5
		controller.teleport_to_junction(with_pursuers.from_junction)
		shown.clear()
		controller.walk(world_map.graph().exit_towards(with_pursuers.from_junction, with_pursuers.dir_from))
		while controller.current_route() == with_pursuers and controller.fraction() < 0.4:
			controller.tick()
		_expect("A95 %s: sechster Angriff" % ("Original" if original else "modern"),
			[shown.has(NltTexts.text("RCHEATXT", 14)), GameState.world.travel_pursuer_fights], [not original, 5 if original else 6])
	Settings.rules.pursuers_five_fights = five_fights
	# Mittagshalt einmal am Tag, Hunger steigt über die Uhr
	GameState.fill_demo_group()
	var active_hero: Hero = GameState.active_heroes()[0]
	active_hero.hunger = 0
	var hunger := active_hero.hunger
	controller.teleport_to_route(world_map.route(0), 0.1)
	GameState.world.travel_noon_day = -1
	var guard := 0
	while GameState.world.travel_noon_day < 0 and guard < 400:
		controller.tick()
		guard += 1
	_expect("Mittagshalt um 12 Uhr vermerkt", [GameState.world.travel_noon_day == World.clock.elapsed_days, World.clock.hour()],
		[true, 12])
	# Stand die Uhr schon kurz vor Mittag, ist noch zu wenig Zeit vergangen: weiterreisen (höchstens etwa einen halben Tag)
	guard = 0
	while active_hero.hunger <= hunger and guard < 400:
		controller.tick()
		guard += 1
	_expect("Hunger steigt mit der Uhr (aktive Gruppe)", active_hero.hunger > hunger, true)
	_underway = null
	controller.queue_free()
	GameState.world.clear()


## Debug-Werkzeuge (G10.4): alle Wege, Beschriftung, Zeitraffer, Versetzen per Klick
func _check_debug() -> void:
	print("Debug")
	var settings := Settings.snapshot()
	GameState.fill_demo_group()
	GameState.active().travel = null
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	var visible_routes := func() -> int:
		return mode.world_map.routes().filter(func(shown: TravelRoute) -> bool: return shown.visible).size()
	_expect("sichtbare Wege zu Beginn", visible_routes.call(), 30)
	Settings.travel_reveal = true
	Settings.travel_day_ms = 1440
	mode.apply_debug()
	_expect("alle Wege sichtbar", visible_routes.call(), mode.world_map.routes().size())
	_expect("Zeitraffer", mode.controller.ms_per_day, 1440)
	Settings.travel_day_ms = 0
	mode.apply_debug()
	_expect("Zeitraffer aus: Wert der Szene", mode.controller.ms_per_day, 24000)
	_expect("Tempo aus den Optionen", mode.controller.speed_factor, 2.0)
	var normal_tick := mode.controller._tick_ms()
	Settings.travel_speed = 4.0
	mode.apply_debug()
	_expect("doppelter Faktor: halbe Zeit je Takt", mode.controller._tick_ms(), normal_tick / 2)
	Settings.travel_speed = 2.0
	mode.apply_debug()
	var route := mode.world_map.route(64)
	_expect("Versetzen auf die Route", mode.teleport_at(route.point_at(0.4)), true)
	var here := mode.controller.position()
	_expect("Lage nach dem Versetzen", [here.section, absf(mode.controller.fraction() - 0.4) < 0.02, mode.controller.walking],
		[64, true, true])
	_expect("Versetzen ins Leere", mode.teleport_at(Vector2(-100, -100)), false)
	mode.teleport_to_junction(92)
	_expect("Versetzen an Kreuzung 92", [here.junction, here.section, mode.controller.walking], [92, -1, false])
	_expect("Richtungen dort bekannt", mode.world_map.known_directions(92), mode.world_map.graph().directions(92))
	# D-07: Namen nur für besuchte Orte (an einer ihrer Kreuzungen gestanden)
	GameState.world.travel_visited_places.clear()
	mode.teleport_to_junction(12)
	var visited := mode.world_map.places().filter(func(place: TravelPlace) -> bool: return WorldMap.is_visited(place))
	_expect("D-07: nach Kreuzung 12 ist nur Tiefhusen besucht", visited.map(func(place: TravelPlace) -> String: return place.display_name),
		["Tiefhusen"])
	if DisplayServer.get_name() != "headless":
		for junction in [103, 12, 170, 1]:
			mode.teleport_to_junction(junction)
		InputManager.set_base_context(InputManager.Context.TRAVEL)
		await _shot("res://../screens/travel_place_names.png")
		InputManager.set_base_context(InputManager.Context.EXPLORATION)
		Settings.travel_labels = true
		mode.apply_debug()
		mode.teleport_to_junction(7)
		InputManager.set_base_context(InputManager.Context.TRAVEL)
		await _shot("res://../screens/travel_debug.png")
		InputManager.set_base_context(InputManager.Context.EXPLORATION)
	mode.queue_free()
	Settings.restore(settings)
	GameState.world.clear()
	await get_tree().process_frame


## Orte (G10.5): Stadt betreten mit Frage, Wegweiser, Dorf als Punktereignis, Höhle als Sonderziel,
## Sumpf hinein und hinaus; über die Hauptszene
func _check_places() -> void:
	print("Orte")
	_expect("Wegweiser Gashok 3, Tiefhusen 9, Testkarte, Lowangen",
		[TravelPlaces.signpost_junction("GASHOK", 3), TravelPlaces.signpost_junction("TIEFHUS", 9),
		TravelPlaces.signpost_junction(ExplorationMode.TEST_MAP, 0), TravelPlaces.signpost_junction("LOWANGEN", 0)], [3, 14, 1, -1])
	_expect("Ausgänge Binge 7 und Sumpf 97", [TravelPlaces.dungeon_exit("binge7"), TravelPlaces.dungeon_exit("97")], [106, 97])
	var ui := ScriptedUi.new()
	Ui.event_ui_override = ui
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	for i in 3:
		await get_tree().process_frame
	GameState.world.clear()
	GameState.active().travel = null
	# Ankunft in Kvirasim (Kreuzung 1): Frage „Stadt betreten?“ – ja
	var mode: TravelMode = SceneRouter.change_mode(&"travel", {"junction": 92})
	await get_tree().process_frame
	mode.teleport_to_junction(1)
	await get_tree().process_frame
	var party := GameState.active()
	_expect("Kvirasim betreten", [SceneRouter.current_mode, party.map, party.field, party.facing,
		party.travel.junction], [&"exploration", "KVIRASIM", Vector2i(16, 16), 2, 1])
	# Wegweiser: zurück auf die Reise an Kreuzung 1
	TravelPlaces.leave_to(TravelPlaces.signpost_junction(party.map, 0))
	await get_tree().process_frame
	_expect("Wegweiser Kvirasim → Reise an 1", [SceneRouter.current_mode, party.travel.junction, party.map],
		[&"travel", 1, TravelMode.MAP_NAME])
	# Hillhaus (22): Dorf, im Ereignis „weiterreisen“ – die Reise läuft weiter, Tagebuch
	mode = SceneRouter.current
	ui.answers.assign([1])
	var diary := GameState.world.diary.size()
	mode.teleport_to_junction(22)
	await get_tree().process_frame
	_expect("Hillhaus: weiter auf der Reise, Reisezustand 0, Tagebuch", [SceneRouter.current_mode,
		GameState.world.flag(TravelPlaces.STATE_FLAG), GameState.world.diary.size() > diary], [&"travel", 0, true])
	# Höhleneingang am Berg (171): hinein – Sonderziel 253, Blutzinnen Ebene 1
	ui.answers.assign([0])
	mode.teleport_to_junction(171)
	await get_tree().process_frame
	_expect("Höhle 171 → Blutzinnen 1", [SceneRouter.current_mode, party.map, party.field,
		GameState.world.flag(TravelPlaces.STATE_FLAG)], [&"exploration", "BLUT1", Vector2i(30, 4), 0])
	# Sumpf (44): hinein, nichts spenden – Dungeon NATURE; der Ausgang 44 führt zurück, das Ereignis verabschiedet
	TravelPlaces.leave_to(44)
	await get_tree().process_frame
	await get_tree().process_frame
	ui.answers.assign([0, 1])
	(SceneRouter.current as TravelMode).teleport_to_junction(44)
	await get_tree().process_frame
	_expect("Sumpf 44 betreten", [SceneRouter.current_mode, party.map, party.field,
		GameState.world.is_set(TravelPlaces.SWAMP_FLAG)], [&"exploration", "NATURE", Vector2i(41, 31), true])
	ui.answers.assign([1])
	TravelPlaces.leave_to(TravelPlaces.dungeon_exit("44"))
	for i in 3:
		await get_tree().process_frame
	_expect("Sumpf verlassen: Reise an 44, Merker gelöscht", [SceneRouter.current_mode, party.travel.junction,
		GameState.world.is_set(TravelPlaces.SWAMP_FLAG)], [&"travel", 44, false])
	Ui.event_ui_override = null
	main.queue_free()
	await get_tree().process_frame
	GameState.world.clear()


## Halte (G10.7): Abendfrage um 18 Uhr (weitermarschieren), Nachtlager ab 20 Uhr mit −2 auf den Schlaf
func _check_halts() -> void:
	print("Halte")
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.fill_demo_group()
	GameState.active().travel = null
	var ui := ScriptedUi.new()
	ui.answers.assign([1])
	Ui.event_ui_override = ui
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	var clock: Clock = World.clock
	clock.advance(posmod(17 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	mode.controller.teleport_to_route(mode.world_map.route(0), 0.05)
	var guard := 0
	while not mode.controller.position().evening_asked and guard < 200:
		mode.controller.tick()
		guard += 1
	await get_tree().process_frame
	_expect("Abendfrage um 18 Uhr, weitermarschiert", [clock.hour(), ui.texts.has(NltTexts.text("FEATURE", 3)),
		mode.controller.held_by(&"halt"), mode.controller.walking], [18, true, false, true])
	guard = 0
	while not mode.controller.held_by(&"camp") and guard < 200:
		mode.controller.tick()
		guard += 1
	await get_tree().process_frame
	_expect("Nachtlager um 20 Uhr, Schlaf −2", [clock.hour(), mode.controller.held_by(&"camp"),
		GameState.world.flag(CampMode.SLEEP_FLAG)], [20, true, -2])
	Ui.event_ui_override = null
	mode.queue_free()
	await get_tree().process_frame
	GameState.world.clear()


## Treffen mit der eigenen Teilgruppe (G5.6): eine abgespaltene Gruppe lagert weiter vorn im Abschnitt; in
## Reichweite (± Tempo/2) die Frage FEATURE 36, „Ja“ = Lager, dort steht sie am selben Ort; in Gegenrichtung ebenso
func _check_own_group() -> void:
	print("Eigene Teilgruppe")
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.fill_demo_group()
	GameState.active().travel = null
	var ui := ScriptedUi.new()
	Ui.event_ui_override = ui
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	var clock: Clock = World.clock
	clock.advance(posmod(8 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var route := mode.world_map.route(0)
	mode.controller.teleport_to_route(route, 0.3)
	var other_index := GameState.split_off([GameState.active().members[0]])
	var other := GameState.groups[other_index]
	other.travel.progress = roundi(route.length * TravelRules.LENGTH_UNIT * 0.4)
	other.building = CampMode.CAMP_BUILDING
	var opposite := other.travel.duplicate()
	opposite.backwards = not opposite.backwards
	opposite.junction = route.other_end(opposite.junction)
	opposite.progress = route.length * TravelRules.LENGTH_UNIT - other.travel.progress
	var guard := 0
	while not mode.controller.held_by(&"camp") and guard < 200:
		mode.controller.tick()
		await get_tree().process_frame
		guard += 1
	_expect("Teilgruppe in Reichweite: FEATURE 36, Lager, dort am selben Ort", [ui.texts.has(
		NltTexts.text("FEATURE", TravelMode.TEXT_OWN_GROUP).replace("@", " ")), mode.controller.held_by(&"camp"),
		GroupChoices.same_place(GameState.active(), other)], [true, true, true])
	other.travel = opposite
	_expect("in Gegenrichtung ebenso in Reichweite", GroupChoices.travel_meetings(mode.controller.speed),
		[[other_index, true]])
	Ui.event_ui_override = null
	mode.queue_free()
	await get_tree().process_frame
	GameState.world.clear()


## D-19: unterwegs Kompassrose mit Vor- und Gegenrichtung; Gegenrichtung bzw. Anhalten fragt, ob die Gruppe umkehrt
func _check_turn_back_question() -> void:
	print("Umkehren unterwegs")
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.fill_demo_group()
	GameState.active().travel = null
	var ui := ScriptedUi.new()
	Ui.event_ui_override = ui
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	var route := mode.world_map.route(0)
	mode.controller.teleport_to_route(route, 0.3)
	mode.controller.walking = true
	mode.controller.release(TravelMode.HOLD_WINDOW)   # ohne Eingabekontext Reise hält das Fenster
	var start := mode.controller.position().junction
	ui.answers.assign([1])
	await mode.ask_turn_back(TravelMode.TEXT_HALT_ASK)
	_expect("Anhalten, Nein: weiter in dieselbe Richtung", [ui.texts.has(I18n.t(TravelMode.TEXT_HALT_ASK)),
		mode.controller.position().junction, mode.controller.is_held()], [true, start, false])
	ui.answers.assign([0])
	await mode.ask_turn_back(TravelMode.TEXT_HALT_ASK)
	_expect("Anhalten, Ja: umgekehrt", [mode.controller.position().junction, mode.controller.walking],
		[route.other_end(start), true])
	mode.controller.release(TravelMode.HOLD_WINDOW)
	mode._update_compass()
	var ahead := mode.walking_direction()
	_expect("Kompassrose unterwegs: Vor- und Gegenrichtung", [mode._compass.visible, mode._compass.directions],
		[true, (1 << ahead) | (1 << ((ahead + 4) % 8))])
	ui.answers.assign([0])
	await mode._on_direction_chosen(ahead)
	_expect("Vorwärtsrichtung: keine Frage, keine Umkehr", mode.controller.position().junction, route.other_end(start))
	await mode._on_direction_chosen((ahead + 4) % 8)
	_expect("Gegenrichtung, Ja: wieder umgekehrt", [ui.texts.has(I18n.t(TravelMode.TEXT_TURN_BACK_ASK)),
		mode.controller.position().junction], [true, start])
	# Inventar von der Reise aus (H, Strg+E, Heldenknopf): die Reise steht, solange es offen ist (PT23; Haltegrund
	# „window“, weil oben nicht der Kontext Reise liegt)
	mode.show_heroes()
	await get_tree().process_frame
	await get_tree().process_frame
	var screen := mode.get_node("CharacterScreen") as CharacterScreen
	_expect("Inventar auf der Reise: offen, Reise steht", [screen.visible, screen._hero == GameState.active_heroes()[0],
		mode.controller.is_held()], [true, true, true])
	screen.close(true)
	await get_tree().process_frame
	# Nach einem Stufenaufstieg auf der Reise: „gleich steigern?“, Ja öffnet das Inventar des Helden (PT40)
	var riser: Hero = GameState.active_heroes()[-1]
	riser.open_attribute_raises += 1
	var router_mode := SceneRouter.current_mode
	SceneRouter.current = mode
	SceneRouter.current_mode = &"travel"
	var level_up := World.get_node("LevelUp") as LevelUpSystem
	var offered := [false, false]
	var offer := func() -> void:
		offered[1] = await level_up.offer_raise(riser)
		offered[0] = true
	offer.call()
	await get_tree().process_frame
	var question: PopupList = null
	for child in Ui.get_children():
		if child is PopupList and child.visible and not child.is_queued_for_deletion():
			question = child
	var asked := question != null and riser.character_name in question.title_text()
	if question != null:
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://../screens/level_up_question.png")
		question.chosen.emit(0)
	await get_tree().process_frame
	# Die Frage kehrt erst zurück, wenn das Inventar wieder zu ist (Playtest 20.12.2026)
	_expect("Aufstieg auf der Reise: Frage, Ja öffnet das Inventar des Helden", [asked, offered, screen.visible,
		screen._hero == riser], [true, [false, false], true, true])
	screen.close(true)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect("Aufstieg: nach dem Schließen geht es weiter", offered, [true, true])
	# „Ja, der Computer steigert automatisch“: ohne Inventar, danach die Änderungen
	riser.open_life_astral += 1
	riser.skill_increases = 5
	var by_computer := func() -> void: await level_up.offer_raise(riser)
	by_computer.call()
	await get_tree().process_frame
	var told := ""
	for step in 2:
		for child in Ui.get_children():
			if child is PopupList and child.visible and not child.is_queued_for_deletion():
				told = (child as PopupList).title_text()
				if step == 1 and DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("res://../screens/level_up_computer.png")
				(child as PopupList).chosen.emit(1)
		await get_tree().process_frame
		await get_tree().process_frame
	_expect("Aufstieg: der Computer steigert ohne Inventar", [GameState.rules.advancement.has_open_steps(riser), riser.skill_increases,
		"+1" in told, screen.visible], [false, 0, true, false])
	# Mehrere Aufsteiger der Reihe nach (Playtest 20.12.2026): Meldung und Frage des zweiten erst, wenn das Inventar des
	# ersten wieder zu ist
	var first: Hero = GameState.active_heroes()[0]
	var second: Hero = GameState.active_heroes()[1]
	for hero in [first, second]:
		hero.level = 1
		hero.adventure_points = 0
	first.adventure_points = 120
	second.adventure_points = 120
	var seen: Array[String] = await _answer_level_popups()
	var first_ok := screen.visible and screen._hero == first and seen.size() == 2 \
		and seen.all(func(text: String) -> bool: return first.character_name.to_lower() in text.to_lower()) \
		and not seen.any(func(text: String) -> bool: return second.character_name.to_lower() in text.to_lower())
	screen.close(true)
	seen = await _answer_level_popups()
	var second_ok := screen.visible and screen._hero == second and seen.size() == 2 \
		and seen.all(func(text: String) -> bool: return second.character_name.to_lower() in text.to_lower())
	screen.close(true)
	await get_tree().process_frame
	_expect("Zwei Aufsteiger der Reihe nach: erst %s mit Inventar, dann %s" % [first.character_name, second.character_name],
		[first_ok, second_ok], [true, true])
	for hero in [first, second]:
		GameState.rules.advancement.complete_automatically(hero)
	SceneRouter.current = null
	SceneRouter.current_mode = router_mode
	await get_tree().process_frame
	Ui.event_ui_override = null
	mode.queue_free()
	await get_tree().process_frame
	GameState.world.clear()


## Ereignisse (G10.8): Zufallsmarker je Strecke, Abschnittsereignis an seinem Anteil, Zufallsbegegnung je
## Routenpunkt, Reisebedingungen, Umkehr mit neuer Route, Bootsfahrt
func _check_events() -> void:
	print("Ereignisse")
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.fill_demo_group()
	GameState.active().travel = null
	var ui := ScriptedUi.new()
	Ui.event_ui_override = ui
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	World.clock.advance(posmod(8 * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS))
	var world_map := mode.world_map
	var random_markers := world_map.event_markers().filter(func(marker: TravelEventMarker) -> bool: return marker.random)
	var wrong := random_markers.filter(func(marker: TravelEventMarker) -> bool:
		var route := world_map.route(marker.section)
		return not TravelRoute.LANDSCAPE_IDS[route.landscape] in ["steppe", "forest", "river_meadow", "swamp", "mountain_valley"])
	_expect("Zufallsmarker nur auf Strecken ihrer Landschaft", [random_markers.size() > 0, wrong.size()], [true, 0])
	# SECTION Byte 8 im Spiel: Startwerte im Weltzustand (A37 = 2, A221 = 1 statt 0, F72)
	_expect("Abschnittszähler starten mit SECTION Byte 8", [world_map.route(37).event_state(), world_map.route(221).event_state(),
			world_map.route(25).event_state()], [2, 1, 0])
	# Abschnitt 3 (Wirselkraut, halbe Strecke): das Ereignis läuft bei 1/2
	var section := world_map.route(3)
	mode.controller.teleport_to_route(section, 0.45)
	while mode.controller.current_route() == section and mode.controller.fraction() < 0.5:
		mode.controller.tick()
	await _events_done(mode)
	_expect("Abschnittsereignis A3 bei der halben Strecke", mode.last_event, "reise.A3")
	# Zufallsbegegnung: ein Steppenabschnitt ohne Abschnittsereignis (Byte 8 = 0), Wurf 1 von 10000
	var steppe: TravelEventMarker = random_markers.filter(func(marker: TravelEventMarker) -> bool:
		return marker.event_id == "zufall.Steppe" and world_map.route(marker.section).event_state() == 0)[0]
	mode.last_event = ""
	mode.controller.teleport_to_route(world_map.route(steppe.section), 0.1)
	_tick_with_roll(mode, 1)
	await _events_done(mode)
	_expect("Zufallsbegegnung Steppe auf Abschnitt %d" % steppe.section, mode.last_event, "zufall.Steppe")
	# Byte 8 ≠ 0 sperrt die Zufallsbegegnung, fällt er auf 0, gibt es sie
	var steppe_b8: TravelEventMarker = random_markers.filter(func(marker: TravelEventMarker) -> bool:
		return marker.event_id == "zufall.Steppe" and world_map.route(marker.section).event_state() != 0)[0]
	var b8_route := world_map.route(steppe_b8.section)
	var seen: Array[String] = []
	for state: int in [b8_route.event_state(), 0]:
		GameState.world.set_flag(WorldState.section_state_name(b8_route.section), state)
		mode.last_event = ""
		mode.controller.teleport_to_route(b8_route, 0.1)
		_tick_with_roll(mode, 1, 20 if state == 0 else 1)
		await _events_done(mode)
		seen.append(mode.last_event)
	_expect("Zufallsbegegnung auf Abschnitt %d erst bei Byte 8 = 0" % b8_route.section, seen, ["", "zufall.Steppe"])
	# Einmalige Abschnittsereignisse laufen nur einmal: A37 setzt Byte 8 := 0, beim zweiten Durchgang nichts
	var baron := world_map.route(37)
	var baron_seen: Array[String] = []
	for i in 2:
		mode.last_event = ""
		ui.answers.assign([1, 1])
		mode.controller.teleport_to_route(baron, 0.45)
		while mode.controller.current_route() == baron and mode.controller.fraction() < 0.5:
			mode.controller.tick()
		await _events_done(mode)
		baron_seen.append(mode.last_event)
	_expect("A37 nur beim ersten Durchgang", [baron_seen, baron.event_state()], [["reise.A37", ""], 0])
	# A110: bei Byte 8 = 50 zusätzlich auf halber Strecke (Phase Mitte, F71)
	var tunnel := world_map.route(110)
	mode.last_event = ""
	ui.answers.assign([2])
	mode.controller.teleport_to_route(tunnel, 0.45)
	while mode.controller.current_route() == tunnel and mode.controller.fraction() < 0.5:
		mode.controller.tick()
	await _events_done(mode)
	_expect("A110 auf halber Strecke (Byte 8 = 50)", mode.last_event, "reise.A110")
	# Waldschrat: begegnet und nicht besiegt → im Waldabschnitt ab 1/4 (einer ohne Zufallsbegegnungen und mit
	# Abschnittsereignis erst bei 1/2)
	var forest: TravelRoute = world_map.routes().filter(func(route: TravelRoute) -> bool:
		return route.landscape == TravelRoute.Landscape.FOREST and route.event_trigger > 0 and route.event_trigger < 50)[0]
	GameState.world.set_flag(TravelUnderway.WOOD_TROLL_FLAG, 1)
	mode.last_event = ""
	mode.controller.teleport_to_route(forest, 0.2)
	while mode.controller.current_route() == forest and mode.controller.fraction() < 0.25:
		mode.controller.tick()
	await _events_done(mode)
	_expect("Waldschrat kehrt wieder in Abschnitt %d ab 1/4" % forest.section, mode.last_event, "punkt.G-Waldschrat")
	GameState.world.set_flag(TravelUnderway.WOOD_TROLL_FLAG, 0)
	# Reisebedingungen aus der Lage beim Auslösen
	mode.event_context = {"route": section, "from": section.from_junction, "fraction": 0.5, "point": "half", "heading": "n"}
	var holds := func(kind: String, values: Array) -> bool: return EventConditions._travel({"kind": kind, "values": values})
	_expect("Phase Mitte und halbe Strecke, nicht Anfang; Herkunft; Richtung; Landschaft",
		[holds.call("travel_phase", ["middle"]), holds.call("travel_phase", ["half"]), holds.call("travel_phase", ["start"]),
		holds.call("travel_from", [str(section.from_junction)]), holds.call("travel_heading", ["n"]),
		holds.call("landscape", [TravelRoute.LANDSCAPE_IDS[section.landscape]])], [true, true, false, true, true, true])
	mode.event_context = {}
	# Umkehr mit neuer Route (P48: Bootssteg 48 → 177)
	mode.controller.teleport_to_junction(48)
	mode.set_route(PackedInt32Array([48, 177]))
	mode.turn_back()
	_expect("Umkehr auf der neuen Route 48 → 177", [mode.controller.walking, mode.controller.position().target], [true, 177])
	# Bootsfahrt ab Svellmia (28) über die Anleger nach Tiefhusen (16): festes Tempo 600
	mode.controller.teleport_to_junction(28)
	_expect("Bootsfahrt 28 → 196 → 197 → 16", [mode.controller.walk_path(PackedInt32Array([28, 196, 197, 16]), true),
		mode.controller.speed, mode.controller.position().boat], [true, 600, true])
	Ui.event_ui_override = null
	mode.queue_free()
	await get_tree().process_frame
	GameState.world.clear()


## Warten, bis die Ereignis-Warteschlange des Reisemodus leer ist
func _events_done(mode: TravelMode) -> void:
	var guard := 0
	while mode.controller.held_by(&"events") and guard < 100:
		await get_tree().process_frame
		guard += 1


func _save_image() -> void:
	GameState.fill_demo_group()
	GameState.active().travel = null
	InputManager.set_base_context(InputManager.Context.TRAVEL)
	var mode: TravelMode = load("res://travel/TravelMode.tscn").instantiate()
	mode.configure({"junction": 1})
	add_child(mode)
	await get_tree().process_frame
	# Stehend in Kvirasim mit Kompassrose und dem Kreis des Originals
	await _shot("res://../screens/travel_compass.png")
	var marker: TravelPartyMarker = mode.get_node("%PartyMarker")
	_expect("stehend: Kreis (CIRCLE.NVF, 5 Bilder)", [marker.standing, marker._circle.size()], [true, 5])
	# Von Kvirasim (1) nach Süden: Abschnitt 0 ganz, dann ein Stück weiter bis zum nächsten Halt
	for route in mode.world_map.routes():
		mode.world_map.mark_known(route)
	mode.controller.walk_to(PackedInt32Array([2, 3, 4]))
	for i in 250:
		mode.controller.tick()
	await _shot(TARGET)
	_expect("unterwegs: Quadrat statt Kreis", marker.standing, not mode.controller.walking or mode.controller.is_held())
	mode.queue_free()
	InputManager.set_base_context(InputManager.Context.EXPLORATION)
	GameState.world.clear()


func _shot(target: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(target)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if image.save_png(path) != OK:
		_fail("Bild nicht gespeichert")
	else:
		print("Bild: %s" % path)


## Takten mit dem vorgegebenen Wurf `roll`, bis er verbraucht ist (höchstens `most` Takte; wo nie gewürfelt werden darf, nur einer): Das Tempo hängt vom Wetter ab,
## und ein langsamer Takt überquert keinen Kartenpunkt, dann wird für die Zufallsbegegnung nicht gewürfelt
func _tick_with_roll(mode: TravelMode, roll: int, most := 20) -> void:
	_start_of_hour()
	GameState.rules.dice.forced.assign([roll])
	for i in most:
		mode.controller.tick()
		if GameState.rules.dice.forced.is_empty():
			break
	GameState.rules.dice.forced.clear()


## Uhr auf den Anfang der nächsten Stunde, nie in die Mittagsstunde: ein Reisetakt (10 Minuten) überschreitet dann keine
## Stundengrenze, und weder ein Stundenwurf noch das Mittagswetter verbraucht den erzwungenen Wurf der Zufallsbegegnung
## (die Uhr läuft zwischen den Prüfungen in Echtzeit weiter, deshalb sonst nur manchmal)
func _start_of_hour() -> void:
	World.clock.advance(Clock.HOUR_SECONDS - posmod(World.clock.time_seconds, Clock.HOUR_SECONDS))
	while World.clock.hour() in [11, 12]:
		World.clock.advance(Clock.HOUR_SECONDS)


## Meldungen (Stufenaufstieg) schließen und „gleich steigern?“ mit Ja beantworten, bis eine Weile nichts mehr kommt;
## liefert die Texte der Reihe nach
func _answer_level_popups() -> Array[String]:
	var texts: Array[String] = []
	var quiet := 0
	while quiet < 10:
		await get_tree().process_frame
		var found := false
		for child in Ui.get_children():
			if child.is_queued_for_deletion():
				continue
			if child is PopupQuestion:
				texts.append((child.get_node("%Question") as RichTextLabel).get_parsed_text())
				(child as PopupQuestion).answered.emit(true)
				found = true
			elif child is PopupList and child.visible:
				texts.append((child as PopupList).title_text())
				(child as PopupList).chosen.emit(0)   # Meldung schließen bzw. „Ja, ich verteile selbst“
				found = true
		quiet = 0 if found else quiet + 1
	return texts
