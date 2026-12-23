class_name ExplorationMode
extends Node
## Erkundungsmodus (`docs/GODOT_FAHRPLAN.md` 2.3): 3D-Ansicht mit Gruppenfigur und HUD.
##
## In der Szene stehen nur die 3D-Ansicht und das HUD; im Editor zeigt sie die Karte als
## 3D-Vorschau (`map_loader.gd`). Automap und Charakterbildschirm sind eigene Szenen, die
## dieses Skript beim Instanzieren einhaengt, unter den Namen "Automap" und
## "CharacterScreen" - die Knotenpfade von Karte, Spieler und HUD zeigen dorthin.
##
## Aufloesung: die 3D-Ansicht rendert nur in das Fenster, das die Rahmengrafik dafuer
## vorsieht (`VIEW_AREA`, `hud.gd`). Das ganze Spiel arbeitet auf einem 640x360-Raster, das
## Godot ganzzahlig hochskaliert (`project.godot`, `display/window/stretch`).

## Bereich, den die Rahmengrafik fuer die 3D-Ansicht freilaesst (siehe
## `godot/assets/eigen/ui/3d_ui/hud_frame.png`).
const VIEW_AREA := Rect2i(0, 0, 460, 258)
## Die bemalte Testkarte (`locations/maps/testmap.tscn`, eine leicht geaenderte Kvirasim-Karte)
const TEST_MAP := MapLoader.TEST_MAP

## Texte der Gebäudedienste, die beim Betreten der Karte schon geladen werden
const BUILDING_TEXTS: PackedStringArray = ["TEMPLE", "MIRACLE", "TAVERN", "INN", "SHOP", "SMITH", "HEALER",
	"DEPOT", "BROTHEL"]

## Automap (Taste M) und Charakterbildschirm, beim Start eingehaengt
@export var automap_scene: PackedScene
@export var character_screen_scene: PackedScene
## Ladebildschirm, solange die Gebäude der Karte vorgeladen werden
@export var loading_screen_scene: PackedScene = preload("res://ui/common/LoadingScreen.tscn")
## Die Uhr läuft in Stadt und Dungeon in Echtzeit (Entscheidung E4, `RAST_UND_ZEIT.md` §2): so viele
## Sekunden je Spielminute, 0 = aus. Das Original zählt 90 Ticks je Minute, einen je Schleifendurchlauf;
## bei etwa 30 Durchläufen je Sekunde sind das 3 s (3 Minuten je Spielstunde). Sie steht, solange die
## Automap, ein Fenster oder ein Bildschirm offen ist (im Original frieren Menüs sie ein).
@export var realtime_seconds_per_minute := 3.0

## Gewaehlte Karte (`configure`)
var _map := TEST_MAP
## Eine Tür fragt gerade (`_door_ahead`)
var _door_busy := false
## Echtzeit seit der letzten Spielminute (`_process`)
var _realtime := 0.0

@onready var screen: SubViewportContainer = $Screen
@onready var view: SubViewport = $Screen/View3D


## Gleich nach dem Instanzieren (die Exporte sind dann gesetzt), damit Automap und
## Charakterbildschirm schon vor `_ready` der Kinder und auch vor dem Einhaengen in den Baum
## erreichbar sind (Pruefszenen greifen direkt nach `instantiate()` darauf zu).
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		_use_location(_map)
		_add_runtime_children()


## Karte vor dem Einhaengen waehlen (`SceneRouter.change_mode(&"exploration", {"map": …})`):
## `TEST_MAP` ist die bemalte Testkarte, jeder andere Name die Layout-Szene einer Originalkarte
## (`locations/maps/`, `MapLoader.layout_path`); die Automap zeigt deren Kacheln. Mit `field`
## (und `facing`) steht die Gruppe dort, sonst am Startplatz der Karte (`start_field` der Ortsszene, wie im
## Original), bei der Testkarte am Startpfeil, sonst auf einem begehbaren Feld (`player.gd`).
func configure(options: Dictionary) -> void:
	var map := MapLoader.scene_map(options.get("map", ""))   # auch Spielstände mit einem Namen ohne eigene Szene
	if not map.is_empty() and GameState.active().map == options.get("map", ""):
		GameState.active().map = map
	if not map.is_empty() and map != _map:
		_map = map
		_use_location(map)
	var player: Player = get_node("Screen/View3D/Player")
	if options.has("field"):
		player.start_field = options.field
		player.start_facing = options.get("facing", 0)
		player.use_start_marker = false
	elif MapLoader.info(_map).start_field.x >= 0:
		var info := MapLoader.info(_map)
		player.start_field = info.start_field
		player.start_facing = info.start_facing
		player.use_start_marker = false
	elif _map != TEST_MAP:
		player.start_field = Player.FIND_START
		player.start_facing = 0


## Statt des allgemeinen Kartenknotens `Map` der Szene die Ortsszene der Karte (`MapLoader`
## `location_path`: Kartenname und eigene 3D-Objekte unter `Props`); gibt es keine, baut der
## allgemeine Knoten die Karte
func _use_location(map: String) -> void:
	var current: MapLoader = get_node("Screen/View3D/Map")
	var path := MapLoader.location_path(map)
	if not ResourceLoader.exists(path):
		current.map = map
		return
	var location := (load(path) as PackedScene).instantiate() as MapLoader
	current.replace_by(location)
	location.name = "Map"
	current.free()


## Name der geladenen Karte (`TEST_MAP`: die bemalte Testkarte)
func map_name() -> String:
	return _map


func _add_runtime_children() -> void:
	if character_screen_scene != null and not has_node("CharacterScreen"):
		var character_screen := character_screen_scene.instantiate()
		character_screen.name = "CharacterScreen"
		add_child(character_screen)
	if automap_scene != null and not has_node("Automap"):
		var automap := automap_scene.instantiate()
		automap.name = "Automap"
		automap.player_path = ^"../Screen/View3D/Player"
		automap.map_path = ^"../Screen/View3D/Map"
		add_child(automap)


## Echtzeituhr: je `realtime_seconds_per_minute` eine Spielminute, nur in der 3D-Ansicht ohne offene Fenster
func _process(delta: float) -> void:
	if realtime_seconds_per_minute <= 0.0 or not InputManager.is_active(InputManager.Context.EXPLORATION) \
			or get_tree().paused:
		return
	_realtime += delta
	if _realtime >= realtime_seconds_per_minute:
		_realtime -= realtime_seconds_per_minute
		World.clock.advance(60)


func _ready() -> void:
	var player: Player = get_node("Screen/View3D/Player")
	player.blocked.connect(_door_ahead)
	player.step_hook = func(target: Vector2i, looking: int) -> bool:
		var handler := get_node_or_null("LocationEvents") as LocationEvents
		return handler != null and handler.step_ahead(target, looking)
	player.crossing.connect(_crossing)
	player.moved.connect(_remember_position)
	EventBus.party_to_entrance.connect(_to_entrance)
	var arrived := GameState.active().map != _map
	_remember_position(player.field, player.facing)
	var building: BuildingScreen = get_node("BuildingScreen")
	building.hud = get_node("Hud")
	building.position = VIEW_AREA.position
	building.size = VIEW_AREA.size
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.stretch = true
	screen.position = VIEW_AREA.position
	screen.size = VIEW_AREA.size
	_add_view_mouse(player)
	_add_compass(player, building)
	_add_location_menu(player)
	var events := _add_location_events(player)
	var map: MapLoader = get_node("Screen/View3D/Map")
	Music.play(map.music_track())
	Ambience.set_source(self, func() -> String:
		return Ambience.location_kind(GameState.active().map, map.sky_place()))
	await _prepare_buildings()
	# wie im Original erst nach dem Ereignis, das die Gruppe hierher versetzt hat (es setzt danach noch Merker)
	while arrived and is_inside_tree() and InputManager.event_lock > 0:
		await get_tree().process_frame
	if arrived and is_inside_tree():
		events.arrive()


## Die Ereignisse der Auslöser-Ebenen (`LocationEvents`)
func _add_location_events(player: Player) -> LocationEvents:
	var events := LocationEvents.new()
	events.name = "LocationEvents"
	add_child(events)
	events.setup(get_node("Screen/View3D/Map"), player)
	return events


## Die Pfeil-Mauszeiger über der 3D-Ansicht (`ViewMouse`), gleich über dem Bild, unter Gebäude und HUD
func _add_view_mouse(player: Player) -> void:
	var view_mouse := ViewMouse.new()
	view_mouse.name = "ViewMouse"
	view_mouse.player = player
	view_mouse.position = VIEW_AREA.position
	view_mouse.size = VIEW_AREA.size
	add_child(view_mouse)
	move_child(view_mouse, screen.get_index() + 1)


## Der Kompass oben mittig über der Ansicht (`Compass`), im HUD unmittelbar vor dem Rahmen: das HUD liegt davor
func _add_compass(player: Player, building: BuildingScreen) -> void:
	var hud := get_node("Hud")
	var compass := Compass.new()
	compass.name = "Compass"
	compass.player = player
	compass.hidden_by = building
	compass.city = (get_node("Screen/View3D/Map") as MapLoader).place == SkyState.Place.CITY
	hud.add_child(compass)
	hud.move_child(compass, hud.get_node("Frame").get_index())
	compass.place_over(VIEW_AREA)


## Stadt- bzw. Dungeon-Optionen in den HUD-Sockeln und per Rechtsklick (`LocationMenu`)
func _add_location_menu(player: Player) -> void:
	var menu := LocationMenu.new()
	menu.name = "LocationMenu"
	menu.mode = self
	menu.hud = get_node("Hud")
	menu.map = get_node("Screen/View3D/Map")
	add_child(menu)
	player.moved.connect(menu.update_icons)
	(get_node("ViewMouse") as ViewMouse).right_clicked.connect(menu.open_list)
	(get_node("BuildingScreen") as BuildingScreen).left.connect(menu.update_icons)


## Die Animationen aller Gebäude der Karte im Hintergrund vorladen (sonst ruckelt das erste
## Betreten), dazu die Texte der Dienste. Solange zeigt ein Ladebildschirm den Fortschritt, und die
## Erkundung nimmt keine Eingaben an.
func _prepare_buildings() -> void:
	for file in BUILDING_TEXTS:
		NltTexts.texts_of(file)
	var names: Array[String] = []
	for entrance in (get_node("Screen/View3D/Map") as MapLoader).entrances():
		var bob := BuildingScreen.bob_name_for(entrance.building_type, entrance.building_data())
		if not bob.is_empty() and not bob in names and not BobPlayer.is_prepared(bob):
			names.append(bob)
	if names.is_empty() or loading_screen_scene == null:
		return
	var loading := loading_screen_scene.instantiate() as LoadingScreen
	add_child(loading)
	InputManager.push_context(InputManager.Context.POPUP)
	await BobPlayer.prepare(names, get_tree(), loading.set_progress)
	InputManager.pop_context(InputManager.Context.POPUP)
	loading.queue_free()


## Transversalis: die Karte neu laden, die Gruppe steht wieder am Eingang (Startpfeil)
func _to_entrance() -> void:
	if SceneRouter.slot != null and SceneRouter.current == self:
		SceneRouter.change_mode.call_deferred(&"exploration", {"map": _map})


## Vor dem Speichern: Zustand der Feldobjekte in den Ortszustand (`SaveSerializer.capture`)
func store_state() -> void:
	var map_loader: MapLoader = get_node("Screen/View3D/Map")
	map_loader.store_fields()


## Die aktive Gruppe steht jetzt hier (`Party`: Karte, Feld, Blick; für den Spielstand); eigene
## Objekte mit `Interactable` auf dem Feld melden das
func _remember_position(field: Vector2i, facing: int) -> void:
	for interactable: Interactable in (get_node("Screen/View3D/Map") as MapLoader).interactables_at(field):
		interactable.stepped_on.emit(facing)
	var party := GameState.active()
	party.map = _map
	party.field = field
	party.facing = facing


## Die Gruppe steht an der Grenze zu einem Feld mit Ereignis beim Feldwechsel: Wegweiser (Stadt verlassen?
## Bei Nein geht sie aufs Feld, wie im Original nach dem Feldwechsel), Wasser (Schwimmprobe W1/SU-15) bzw. ein
## Ereignis der Auslöser-Ebenen („Feldwechsel auf“, `LocationEvents`)
func _crossing(target: Vector2i) -> void:
	var map: MapLoader = get_node("Screen/View3D/Map")
	var player: Player = get_node("Screen/View3D/Player")
	var entrance := map.entrance_at(target)
	if entrance != null and entrance.building_type == BuildingEntrance.Type.SIGNPOST:
		if await BuildingScreen.leave_by_signpost(entrance):
			return
	else:
		var water := map.water_event(target)
		if not water.is_empty():
			var heroes := GameState.active_heroes()
			await EventRunner.start(water[0], water[1], heroes[0] if not heroes.is_empty() else null)
		if is_instance_valid(player) and player.is_inside_tree():
			await (get_node("LocationEvents") as LocationEvents).crossing(target, player.facing)
	if is_instance_valid(player) and player.is_inside_tree():
		player.finish_crossing(true)


## Versucht die Gruppe, von der Eingangsseite in ein Gebäude hineinzugehen, betritt sie es
## (`BuildingEntrance` des Felds, `BuildingScreen`); ein Wohnhaus ohne Eingang weist sie ab oder gibt einen Tipp
## (`DwellingVisit`). Bei einer geschlossenen Tür fragt `DoorLock`, wie sie sie öffnen will;
## geht sie auf, setzt die Karte die offene Kachel ein. Wie im Original reicht Anschauen nicht, erst
## der (nicht ausgeführte) Schritt nach vorn löst das aus.
func _door_ahead(field: Vector2i) -> void:
	var map: MapLoader = get_node("Screen/View3D/Map")
	var player_facing: int = (get_node("Screen/View3D/Player") as Player).facing
	for interactable: Interactable in map.interactables_at(field):
		interactable.bumped.emit(player_facing)
	var entrance := map.entrance_at(field)
	var player: Player = get_node("Screen/View3D/Player")
	if entrance != null and entrance.enterable_from(player.facing) and not _door_busy \
			and InputManager.is_active(InputManager.Context.EXPLORATION):
		_door_busy = true
		if await DwellingVisit.redirect(map, entrance):
			_door_busy = false
			return
		var entered: bool = await (get_node("BuildingScreen") as BuildingScreen).enter_entrance(entrance)
		_door_busy = false
		if entered:
			return
	if DwellingVisit.is_front(map, field, player.facing) and not _door_busy \
			and InputManager.is_active(InputManager.Context.EXPLORATION):
		_door_busy = true
		await DwellingVisit.visit(get_node("BuildingScreen"), map, player.field, player.facing)
		_door_busy = false
		return
	if not _door_busy and InputManager.is_active(InputManager.Context.EXPLORATION):
		_door_busy = true
		await (get_node("LocationEvents") as LocationEvents).bump(field, player.facing)
		_door_busy = false
		if not is_inside_tree():
			return
	var door := map.door_at(field)
	if door == null or door.is_open() or _door_busy \
			or not InputManager.is_active(InputManager.Context.EXPLORATION):
		return
	_door_busy = true
	if await DoorLock.try_open(door, GameState.active().members):
		await map.open_door(door)
	_door_busy = false
