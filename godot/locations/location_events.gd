class_name LocationEvents
extends Node
## Löst die Ereignisse der Auslöser-Ebenen (`EventTrigger`) in der 3D-Ansicht aus (Fahrplan G5.2,
## `docs/formate/KARTENSZENEN.md` „Ereignisauslöser“). `ExplorationMode` legt den Knoten an:
## - Feldwechsel auf ein gemaltes Feld: an der Feldgrenze (`crossing`, wie Wasser und Wegweiser;
##   `MapLoader.crossing_event` hält die Gruppe dort an), das Original wechselt das Feld auf halbem Weg;
## - „jeder Feldwechsel“ (ganze Karte), danach „Blick auf“ das Feld voraus: wenn die Gruppe nach einem
##   Schritt bzw. einer Drehung steht (`Player.settled`), je Stellung nur einmal;
## - Schritt gegen ein gemaltes Feld (`bump`, aus `ExplorationMode._door_ahead`; die Tipp-Häuser mit Bezug
##   Standfeld macht `DwellingVisit`);
## - Betreten der Karte (`arrive`), wenn die Gruppe von einer anderen Karte kommt;
## - Feldobjekte (G5.3): Blick auf eine Truhe (`Chest`) bzw. einen Behälter (`Stash`, außer „nur per Auslöser“)
##   leert sie, Blick auf eine Treppe (`Stairs`) wechselt den Ort, Blick auf einen Hebel (`Lever`) legt ihn um; das
##   Betreten einer Falle (`Trap`) bzw. eines Teleporters (`Teleporter`) löst sie aus;
## - zurückgelassene Questgegenstände (`LeftItems`, Forum B-35): beim Betreten ihres Felds kommt die Frage, ob die
##   Gruppe sie mitnimmt.
##
## Voraussetzungen und Wiederholung prüft das Ereignis selbst (Startknoten, Bedingungen); die Chance eines
## Zufallsereignisses (Startknoten `trigger.chance` in Prozent, z. B. der Straßenverteiler mit 2 %) würfelt
## dieser Knoten mit W100. Jedes Ereignis bekommt das auslösende Feld in `tmp_field_x`/`tmp_field_y` (gleich
## `tmp_x`/`tmp_y`).
## Prüfszenen (`res://tests/…`) lassen Zufallsereignisse und „jeder Feldwechsel“ aus, damit sie gleich
## ablaufen (`random_enabled`; eine Prüfung schaltet es für sich ein).

## Bild des Kerkers und wie lange es steht
const CELL_IMAGE := "res://assets/nlt/events/CELL.AIF/000.png"
const CELL_SECONDS := 3.0

## Zufallsereignisse und Auslöser „ganze Karte“ (aus in den Prüfszenen)
static var random_enabled := not Array(OS.get_cmdline_args()).any(
	func(arg: String) -> bool: return arg.begins_with("res://tests/"))
## Kam das laufende bzw. letzte Ereignis von einem Auslöser „ganze Karte“ (Straßenereignis)? Auch solange der Laden
## offen ist, den es geöffnet hat
static var whole_map_event := false
## Ereignis-ID → [Datei, Chance in Prozent] (einmal gelesen)
static var _flows := {}

var map: MapLoader
var player: Player
## Läuft gerade ein Ereignis (keine zweiten gleichzeitig)
var busy := false
## Stellung beim letzten `settled` (Feld, Blick), damit Blick und Feldwechsel je Stellung einmal kommen
var _last_field := Vector2i(-1, -1)
var _last_facing := -1


func setup(new_map: MapLoader, new_player: Player) -> void:
	map = new_map
	player = new_player
	_last_field = player.field
	_last_facing = player.facing
	player.settled.connect(_on_settled)
	# Ereignisse der Auslöser „jeder Feldwechsel“ schon jetzt nachschlagen (beim Betreten der Karte statt beim
	# ersten Schritt: Dateien laden, Chance lesen)
	for trigger in map.event_triggers(EventTrigger.ENTER, player.field, player.facing):
		if trigger.whole_map:
			flow_info(trigger.event_id)


## Die Gruppe steht an der Grenze zu `target` (Feldwechsel auf ein gemaltes Feld)
func crossing(target: Vector2i, facing: int) -> void:
	for trigger in map.event_triggers(EventTrigger.ENTER, target, facing):
		if not trigger.whole_map:
			await _run(trigger, target)


## Schritt gegen das gesperrte Feld `target` mit Blick `facing`
func bump(target: Vector2i, facing: int) -> void:
	var at := player.field
	for trigger in map.event_triggers(EventTrigger.BUMP, target, facing):
		if trigger.origin == EventTrigger.Origin.TARGET:
			await _run(trigger, target)
			if not _still(at, facing):
				return


## Die Gruppe hat die Karte betreten
func arrive() -> void:
	for trigger in map.event_triggers(EventTrigger.ARRIVE, player.field, player.facing):
		await _run(trigger, player.field)
	# A98 modern: Exposami spürt die Gefangenen dieser Karte
	if ExposamiSense.active() and not busy:
		busy = true
		await ExposamiSense.on_arrival(GameState.active().map, player.field)
		busy = false


func _on_settled(at: Vector2i, looking: int) -> void:
	if at == _last_field and looking == _last_facing:
		return
	var stepped := at != _last_field
	_last_field = at
	_last_facing = looking
	if stepped:
		# Zurückgelassenes auf diesem Feld (Forum B-35) wieder anbieten; `place_key` nimmt das Feld der Gruppe
		if LeftItems.any_here() and not busy:
			busy = true
			await LeftItems.offer_here(Ui.event_ui())
			busy = false
			if not _still(at, looking):
				return
		for trigger in map.event_triggers(EventTrigger.ENTER, at, looking):
			if trigger.whole_map and random_enabled:
				await _run(trigger, at)
				if not _still(at, looking):
					return
		for object: FieldObject in map.objects_at(at):
			if object.faces(looking) and (object is Trap or object is Teleporter):
				await _use(object)
				if not _still(at, looking):
					return
	var ahead := at + Player.DIRECTION_VECTOR[looking]
	for trigger in map.event_triggers(EventTrigger.LOOK, ahead, looking):
		await _run(trigger, ahead)
		if not _still(at, looking):
			return
	var chest := map.chest_at(ahead)
	if chest != null and not chest.trigger_only:
		await _use(chest)
		if not _still(at, looking):
			return
	for object: FieldObject in map.objects_at(ahead):
		if object.faces(looking) and (object is Lever or object is Stash and not (object as Stash).trigger_only):
			await _use(object)
			if not _still(at, looking):
				return


## Schritt nach vorn auf `target` mit Blick `facing` (`Player.step_hook`): Eine Treppe nimmt die Gruppe erst, wenn sie
## auf sie zugeht, nicht schon beim Hinschauen (Nutzerwunsch 19.12.2026; vorher löste der Blick aus). Liefert true, wenn
## der Schritt die Treppe benutzt (die Gruppe bleibt dann stehen)
func step_ahead(target: Vector2i, facing: int) -> bool:
	if busy or map == null or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return false
	for object: FieldObject in map.objects_at(target):
		if object is Stairs and object.faces(facing):
			_use(object)
			return true
	return false


## Steht die Gruppe noch so wie beim Auslösen? Hat ein Ereignis sie versetzt oder gedreht (z. B. FK1 durchs Portal der
## Finsterkoppen in die Halle), gelten die übrigen Auslöser der alten Stellung nicht mehr – sonst schickte FK5, das auf
## demselben Portalfeld liegt, die eben eingelassene Gruppe gleich wieder hinaus
func _still(at: Vector2i, looking: int) -> bool:
	return is_inside_tree() and player != null and player.field == at and player.facing == looking


## Ein Feldobjekt benutzen (nicht, solange ein Ereignis läuft oder ein Fenster offen ist): Truhe öffnen und leeren,
## Behälter leeren, Treppe nehmen, Hebel umlegen, Falle auslösen, Teleporter
func _use(object: Node2D) -> void:
	if busy or not is_inside_tree() or InputManager.is_open(InputManager.Context.POPUP):
		return
	busy = true
	if object is Chest:
		await ChestLock.open(object, GameState.active().members)
	elif object is Stash:
		await EventPlaceNodes.take_stash(object, Ui.event_ui(), GameState.active_heroes())
	elif object is Stairs:
		await (object as Stairs).use()
	elif object is Lever:
		if await (object as Lever).pull():   # A97 (Z-01): von Hand oder mit Motoricus
			_toggle(object)
	elif object is Trap:
		await (object as Trap).spring()
		busy = false
		await _check_group()
		return
	elif object is Teleporter:
		await _teleport(object)
	busy = false


## Hebel umlegen: Stellung, Merker, Grafik
func _toggle(lever: Lever) -> void:
	lever.on = not lever.on
	if lever.flag != &"":
		GameState.world.set_flag(lever.flag, 1 if lever.on else 0)
	lever.show_state(map)


## Teleporter: auf eines der Ziele (zufällig), dann drehen; ein Wirbel dreht vorher die Ansicht
func _teleport(teleporter: Teleporter) -> void:
	var dice := GameState.rules.dice
	var target := teleporter.cell
	var chosen := -1
	if not teleporter.targets.is_empty():
		chosen = dice.about(I18n.t("Teleporter: Ziel")).roll(teleporter.targets.size()) - 1
		target = teleporter.targets[chosen]
	var facing := posmod(player.facing + teleporter.turn, 4)
	if chosen >= 0 and chosen < teleporter.target_facings.size() and teleporter.target_facings[chosen] >= 0:
		facing = teleporter.target_facings[chosen]
	if teleporter.random_facing:
		facing = dice.about(I18n.t("Teleporter: Blickrichtung")).roll(4) - 1
	if teleporter.spin:
		Audio.play_fx(EventPlaceNodes.VORTEX_SOUND)
		await EventPlaceNodes.view_spin(EventPlaceNodes.VIEW_SPIN_SECONDS)
		Audio.play_fx(EventPlaceNodes.VORTEX_SOUND)
	_last_field = target
	_last_facing = facing
	EventLocation.travel("", target, facing)


## Ein Ereignis starten (nicht, solange ein anderes läuft oder ein Fenster offen ist)
func _run(trigger: EventTrigger, field: Vector2i) -> void:
	if busy or not is_inside_tree() or InputManager.is_open(InputManager.Context.POPUP):
		return
	var info := flow_info(trigger.event_id)
	if info.is_empty():
		push_warning("LocationEvents: Ereignis %s fehlt in den Editor-Dateien" % trigger.event_id)
		return
	var chance: float = info[1]
	if chance > 0.0 and (not random_enabled or GameState.rules.dice.about(I18n.t("Zufallsereignis %s") % RollLog.event_name((load(info[0]) as EditorFile).flow(str(trigger.event_id))),
			floori(chance)).roll(100) > chance):
		return
	var file: EditorFile = load(info[0])
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(file, trigger.event_id, heroes[0] if not heroes.is_empty() else null)
	runner.temp["tmp_field_x"] = field.x
	runner.temp["tmp_field_y"] = field.y
	# Die Dungeon-Ereignisse fragen das Feld als `tmp_x`/`tmp_y` ab
	runner.temp["tmp_x"] = field.x
	runner.temp["tmp_y"] = field.y
	busy = true
	whole_map_event = trigger.whole_map
	await runner.run()
	busy = false
	whole_map_event = whole_map_event and BuildingScreen.current != null and is_instance_valid(BuildingScreen.current) \
			and BuildingScreen.current.visible
	await _check_group()


## Der Kerker im Fenster der 3D-Ansicht (CELL.AIF), wie im Original vor dem Wechsel der Gruppe
func _show_cell() -> void:
	var screen := EventLocation.building_screen()
	if screen != null and ResourceLoader.exists(CELL_IMAGE) and not Ui.skip_presentations:
		await screen.show_still(load(CELL_IMAGE), CELL_SECONDS)


## Kann die aktive Gruppe nach einem Ereignis nichts mehr tun, eine andere aber schon: umschalten
## (`GroupChoices`); nach dem Kerker übernimmt die erste freie Gruppe (`CityGuard`)
func _check_group() -> void:
	if not is_inside_tree():
		return
	# Nach dem Kerker (`CityGuard`): die erste Gruppe mit einem freien Helden, sonst warten bis zur Freilassung
	if GameState.world.jail_switch_pending:
		await _show_cell()
	var free := CityGuard.after_event()
	if free >= 0:
		# Dieselbe Gruppe kam frei und steht schon vor dem Kerker
		if free != GameState.active_group:
			map.store_fields()
			GroupChoices.enter(free)
		return
	# Leer geworden (der letzte Held fiel in den Schacht oder ging mit der Predigerin, Bugfix-Fassung 363): zur nächsten
	# Gruppe, auch wenn dort niemand handeln kann; ohne weitere Gruppe ist das Spiel zu Ende. Das Original hing hier
	if not GameState.active().has_members():
		map.store_fields()
		await GroupChoices.leave_empty_group()
		return
	if not GroupChoices.must_switch():
		return
	var target := await GroupChoices.switch(null, true)
	if target >= 0 and is_inside_tree():
		map.store_fields()
		GroupChoices.enter(target)


## [Datei, Chance in Prozent] eines Ereignisses, leer = unbekannt
static func flow_info(event_id: String) -> Array:
	if not _flows.has(event_id):
		var path := EventCatalog.path_of(event_id)
		if path.is_empty():
			return []
		var file := load(path) as EditorFile
		var flow := file.flow(event_id)
		if flow == null:
			for flow_id: String in file.flows:
				if flow_id.get_slice(".", 1) == event_id:
					flow = file.flows[flow_id]
		if flow == null:
			return []
		var trigger: Variant = flow.start().get("trigger")
		var chance := float(trigger.get("chance", 0.0)) if trigger is Dictionary and trigger.get("chance") != null else 0.0
		_flows[event_id] = [path, chance]
	return _flows[event_id]
