class_name TravelUnderway
extends RefCounted
## Was unterwegs von selbst geschieht (G10.6, `docs/regeln/REISE.md` §5), an den Prüfpunkten eines
## Abschnitts (Anteile in Laufrichtung, `TravelController.progressed`):
## - Beginn, 1/30, 1/2, 29/30: Schuhwerk (`rules.travel.footwear`), bei 1/30 und 29/30 mit Barfußschaden;
## - 1/3: Verfolger mit dem Salamanderstein (Warnung ab 18, Angriff ab 20, höchstens 5 Kämpfe);
## - 3/5: Wasserpause an den Flussabschnitten, wenn die Gruppe einen Wasserschlauch trägt (30 Minuten);
## - einmal am Tag zwischen 12 und 13 Uhr: Mittagshalt mit Wetterkrankheiten und Hitze.
## Hunger, Durst, Gifte, Krankheiten und das Wetter laufen über die Uhr (`World`), die jeder Takt vorstellt.
## Bei 1/3 außerdem die Rondra-Priesterin (Ereignis G-Rondra, G10.8); in Waldabschnitten ab 1/4 der
## wiederkehrende Waldschrat (Ereignis G-Waldschrat, G10.8b).

## Prüfpunkte des Schuhwerks und welche davon Barfußschaden bringen
const FOOTWEAR_POINTS: Array[float] = [1.0 / 30.0, 0.5, 29.0 / 30.0]
const BAREFOOT_POINTS: Array[float] = [1.0 / 30.0, 29.0 / 30.0]
const PURSUER_POINT := 1.0 / 3.0
const WATER_POINT := 3.0 / 5.0
const NOON_HOUR := 12
## Verfolger: Warnung, Angriff, Abzug nach dem Angriff, höchstens so viele Kämpfe; Salamanderstein
const PURSUER_WARN := 18
const PURSUER_ATTACK := 20
const PURSUER_MAX_FIGHTS := 5
const SALAMANDER_STONE := 279
const PURSUIT_FLAG := &"reise_warner_met_pursuit_started"
## A97 (T-26): modern übernimmt das Ereignis die Begegnung (Fährtensuchen, Hinterhalt oder Verstecken); der ausgewürfelte
## Kampf steht im Merker (Kampfknoten `enemies` = "pursuers")
const PURSUER_EVENT := "eigen.Verfolger"
const PURSUER_FIGHT_FLAG := &"reise_pursuer_fight_number"
## Rondra-Priesterin: „Leihgabe“ aktiv (`reise_rondra_blessing_active`), in A0 getroffen (`reise_a0_rondra_priestess_met`), ihr Ereignis
const RONDRA_BLESSING := &"reise_rondra_blessing_active"
const RONDRA_MET := &"reise_a0_rondra_priestess_met"
const RONDRA_EVENT := "punkt.G-Rondra"
## Waldschrat: begegnet und nicht besiegt (`reise_wood_troll_pursuing`), Reisezustand 0, Waldabschnitt, ab 1/4
const WOOD_TROLL_FLAG := &"reise_wood_troll_pursuing"
const WOOD_TROLL_EVENT := "punkt.G-Waldschrat"
const WOOD_TROLL_POINT := 1.0 / 4.0
## A97 (Z-09): Sturm auf dem Svellt – Bootsfahrt bei (gespürter) Wetterstufe 4, bei 1/3 eines Abschnitts, einmal je Fahrt
## mit 30 %; der Merker gilt, bis die Gruppe wieder zu Fuß unterwegs ist
const SVELLT_STORM_EVENT := "punkt.G-Svelltsturm"
const SVELLT_STORM_FLAG := &"reise_svellt_storm_rolled"
const SVELLT_STORM_WEATHER := 4
const SVELLT_STORM_PERCENT := 30
## Wasserpause: 30 Minuten
const WATER_SECONDS := 30 * 60
## FEATURE 23 „Die Verfolger nähern sich.“, FEATURE 83 Wasserpause; RCHEATXT 14 Angriff
const TEXT_PURSUERS_NEAR := 23
const TEXT_WATER := 83
const TEXT_PURSUERS_ATTACK := 14

var controller: TravelController
## Fenster für die Meldungen (Ankunft und Ereignisse benutzen dieselben)
var show: Callable
## Ein Ereignis der Editor-Dateien starten (Rondra-Priesterin, Waldschrat), mit seiner ID
var start_event: Callable
## Richtung, in der die Gruppe den laufenden Abschnitt betreten hat (Quadrant der Verfolger)
var _entry_direction := 0


func _init(travel_controller: TravelController, show_messages: Callable, event_starter := Callable()) -> void:
	controller = travel_controller
	show = show_messages
	start_event = event_starter
	controller.section_started.connect(_on_section_started)
	controller.progressed.connect(_on_progressed)


## Was bei einem Abschnitt zu Beginn geschieht: Verfolger kommen näher, Schuhe
func _on_section_started(route: TravelRoute) -> void:
	var here := controller.position()
	_entry_direction = route.direction_at(here.junction)
	var world := GameState.world
	if world.flag(PURSUIT_FLAG) == 1 and _heroes().any(func(hero: Hero) -> bool:
			return hero != null and GameState.rules.items.carries(hero, SALAMANDER_STONE)):
		world.travel_pursuers += route.pursuer_step
	if not here.boat:
		world.set_flag(SVELLT_STORM_FLAG, 0)
		var messages: Array[String] = []
		GameState.rules.travel.footwear(_heroes(), false, messages)
		_report(messages)


func _on_progressed(route: TravelRoute, before: float, after: float) -> void:
	var messages: Array[String] = []
	var rules := GameState.rules.travel
	var crossed := func(point: float) -> bool: return before < point and point <= after
	if not controller.position().boat:
		for point in FOOTWEAR_POINTS:
			if crossed.call(point):
				rules.footwear(_heroes(), point in BAREFOOT_POINTS, messages)
	if crossed.call(WATER_POINT) and rules.water_pause_at(route.section) and rules.refill_waterskins(_heroes()):
		messages.append(NltTexts.text("FEATURE", TEXT_WATER))
		World.clock.advance(WATER_SECONDS)
	_noon(route, messages)
	if crossed.call(WOOD_TROLL_POINT):
		_wood_troll(route)
	var fight := -1
	if crossed.call(PURSUER_POINT):
		fight = _pursuers(messages)
		_rondra()
		_svellt_storm()
	_report(messages, fight)


## Mittagshalt einmal am Tag (zwischen 12 und 13 Uhr)
func _noon(route: TravelRoute, messages: Array[String]) -> void:
	var clock: Clock = World.clock
	var world := GameState.world
	if clock.hour() != NOON_HOUR or world.travel_noon_day == clock.elapsed_days:
		return
	world.travel_noon_day = clock.elapsed_days
	GameState.rules.travel.noon_weather(_heroes(), World.weather.felt_level(), GameState.rules.calendar.season(clock),
		route.landscape, messages)


const TRACKLESS_AP := 10
const TEXT_TRACKLESS_PURSUERS := "Irgendwo hinter Euch suchen die Verfolger den Boden ab, schwärmen aus, rufen einander zu – und finden nichts. Wo Ihr gegangen seid, hat der Spurlos-Zauber jeden Abdruck getilgt. Fluchend ziehen sie in die falsche Richtung weiter. (Jeder Held erhält 10 AP.)"


## Verfolger bei 1/3 des Abschnitts; liefert den Kampf, −1 = keiner. Höchstens fünf Kämpfe nur mit A95 wie im Original
## (Forum B-31); modern greifen sie an, solange die Gruppe den Stein trägt.
func _pursuers(messages: Array[String]) -> int:
	var world := GameState.world
	if Settings.rules.pursuers_five_fights and world.travel_pursuer_fights >= PURSUER_MAX_FIGHTS:
		return -1
	if world.travel_pursuers >= PURSUER_WARN:
		messages.append(NltTexts.text("FEATURE", TEXT_PURSUERS_NEAR))
	if world.travel_pursuers < PURSUER_ATTACK:
		return -1
	# A97 (Z-11): Spurlos – die Verfolger verlieren die Spur, kein Kampf; 10 AP für jeden Helden
	if MagicDSA2.trackless():
		@warning_ignore("integer_division")
		world.travel_pursuers = (world.travel_pursuers - PURSUER_WARN) / 2
		messages.append(TranslationServer.translate(I18n.t(TEXT_TRACKLESS_PURSUERS)))
		for hero in _heroes():
			if hero != null and not hero.dead:
				hero.adventure_points += TRACKLESS_AP
		return -1
	@warning_ignore("integer_division")
	world.travel_pursuers = (world.travel_pursuers - PURSUER_WARN) / 2
	world.travel_pursuer_fights += 1
	var fight := GameState.rules.travel.pursuer_fight(_entry_direction)
	if not Settings.rules.no_extra_probes and start_event.is_valid():
		world.set_flag(PURSUER_FIGHT_FLAG, fight)
		start_event.call(PURSUER_EVENT)
		return -1
	messages.append(NltTexts.text("RCHEATXT", TEXT_PURSUERS_ATTACK))
	return fight


## Die Rondra-Priesterin (REISE.md §5 Nr. 6): bei 1/3, solange ihre „Leihgabe“ wirkt, sie in A0
## getroffen wurde und die Gruppe den Salamanderstein trägt; das Ereignis nimmt die Leihgabe zurück
func _rondra() -> void:
	var world := GameState.world
	if start_event.is_valid() and world.flag(RONDRA_BLESSING) == 1 and world.flag(RONDRA_MET) == 1 \
			and _heroes().any(func(hero: Hero) -> bool: return hero != null and GameState.rules.items.carries(hero, SALAMANDER_STONE)):
		start_event.call(RONDRA_EVENT)


## A97 (Z-09): Sturm auf dem Svellt, einmal je Bootsfahrt mit 30 %, wenn die Gruppe das Unwetter spürt
func _svellt_storm() -> void:
	var world := GameState.world
	if not start_event.is_valid() or Settings.rules.no_extra_probes or not controller.position().boat \
			or world.flag(SVELLT_STORM_FLAG) != 0 or World.weather.felt_level() != SVELLT_STORM_WEATHER:
		return
	world.set_flag(SVELLT_STORM_FLAG, 1)
	if GameState.rules.dice.about(I18n.t("Sturm auf dem Svellt"), SVELLT_STORM_PERCENT).roll(100) <= SVELLT_STORM_PERCENT:
		start_event.call(SVELLT_STORM_EVENT)


## Der Waldschrat kehrt wieder (REISE.md §5 Nr. 7): einmal je Waldabschnitt ab 1/4 der Strecke
func _wood_troll(route: TravelRoute) -> void:
	var world := GameState.world
	if start_event.is_valid() and world.flag(WOOD_TROLL_FLAG) == 1 and route.landscape == TravelRoute.Landscape.FOREST \
			and world.flag(TravelPlaces.STATE_FLAG) == 0 and not controller.position().boat:
		start_event.call(WOOD_TROLL_EVENT)


## Meldungen zeigen (die Reise steht solange); danach gegebenenfalls der Kampf, der auf die Reise zurückführt
func _report(messages: Array[String], fight := -1) -> void:
	if messages.is_empty() and fight < 0:
		return
	controller.hold(&"underway")
	for message in messages:
		await show.call(message)
	controller.release(&"underway")
	if fight >= 0 and SceneRouter.slot != null:
		SceneRouter.fight(fight, {"fight_param": 1})   # Überfall: die Gegner beginnen


func _heroes() -> Array[Hero]:
	return controller.party.members
