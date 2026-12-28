@tool
class_name MapLoader
extends Node3D
## Baut die 3D-Welt einer Karte aus ihrer Layout-Szene (`MapLayout`, Fahrplan G3.1,
## `docs/formate/KARTENSZENEN.md`): je Zelle der Ebene `Grid` das Modell aus der Custom-Data des
## TileSets (`model`, `rotation`, `has_floor`), Begehbarkeit aus `walkable`, Waende an Feldkanten
## aus `walls` (Palisaden). Tueren sind Feldobjekte der Layout-Szene (`Door` unter `Fields`): Eine
## geschlossene sperrt ihr Feld, `open_door` setzt ihre offene Kachel ein.
##
## Jeder Ort hat eine eigene 3D-Szene (Fahrplan G3.2/G3.3, `content/dsa/locations/<KARTE>.tscn`,
## erzeugt von `tools/karten_godot.py`): ein `MapLoader` mit dem Kartennamen und darunter `Props`
## fuer eigene 3D-Objekte. Die Erkundung laedt diese Szene (`ExplorationMode.configure`).
##
## Laeuft auch im Editor (`@tool`): Die Szene zeigt die Karte als 3D-Vorschau. Die erzeugten Knoten
## (mit Meta `field`) bekommen keinen `owner` und werden nicht gespeichert; eigene Kinder wie `Props`
## schon. Neu gebaut wird, sobald die 2D-Kartenszene (oder eine Szene, von der sie erbt) gespeichert
## wird, beim Wechsel der Karte im Inspector und mit dem Knopf „Neu bauen“.
##
## Modelle und Texturen kommen aus `nltmap.py export` (`export_dir`):
##     modelle/FLOOR.obj  …
##     texturen/floor.png …
##
## Eine Rasterzelle ist 172 Modelleinheiten breit. skala rechnet das auf
## Godot-Einheiten (Meter) um: 172 * (1.0/86.0) = 2 m Kantenlaenge (siehe
## CLAUDE.md, Abschnitt Godot-Konventionen).

## Die bemalte Testkarte (eine leicht geaenderte Kvirasim-Karte, Wunsch des Nutzers)
const TEST_MAP := "testmap"
const TEST_MAP_SCENE := "res://locations/maps/testmap.tscn"
## Layout-Szenen der Originalkarten (`tools/karten_godot.py`)
const MAPS_DIR := "res://locations/maps/"
## Wandbits je Feldkante in Blickrichtungs-Reihenfolge (0=N 1=O 2=S 3=W, wie player.gd)
const WALL_BITS: Array[int] = [1, 2, 4, 8]
## Modelle, um die man nicht herumkommt: ihr Feld ist begehbar, die Einrichtung füllt es aber aus. Man kommt von keiner Seite
## hinein (wer schon darauf steht, etwa aus einem älteren Spielstand, kommt noch heraus).
const FULL_MODELS: PackedStringArray = ["BUSH.3D", "N_TREE.3D", "F1BUSH.3D", "F1CHEST.3D", "F2CHEST.3D", "Z1CHEST.3D", "Z2CHEST1.3D",
	"Z2STATUE.3D"]
## Modelle, an deren Seite es nicht weitergeht (Bits in der Lage des ungedrehten Modells): Brückenränder, die Brüstung der
## Empore, die Wand mit den Totenköpfen und das gefallene Gitter, der Rand des Sumpfs hinter den Ausgängen
const CLOSED_SIDES := {"BRIDGE.3D": 2 | 8, "K6CHOIR1.3D": 1, "F1WALL4.3D": 2, "N_EXIT2.3D": 4, "N_EXIT3.3D": 4}
## … davon nur von innen: wer (aus einem älteren Spielstand) außerhalb der Sumpfkarte steht, kommt noch zurück
const ONE_WAY_MODELS: PackedStringArray = ["N_EXIT2.3D", "N_EXIT3.3D"]

## Voreinstellungen der Materialregeln (`cutout_keywords`, `double_sided_keywords`; auch `NltModel`)
## Durchsichtig ist, was das Modell selbst sagt (Flächenflag 0x10, Material `…__cut`, `tools/nlt3d.py`); die Liste
## erzwingt zusätzlich Cutout für ganze Modelle (leer wie im Original, zum Ausprobieren)
const CUTOUT_KEYWORDS: PackedStringArray = []
## Endung der Materialnamen mit durchsichtigem Index 0
const CUT_SUFFIX := "__cut"
## Flächen, die im Modell etwas hinter ihrer eigenen Wand liegen: so weit rücken sie vor (Einheiten des Originals)
const BEHIND_WALL := {"k3rathol": 2.0}
const DOUBLE_SIDED_KEYWORDS: PackedStringArray = ["DOOR", "SEC"]
## Ortsszenen je Karte (im Repo: nur Kartenname und eigene Objekte)
const LOCATIONS_DIR := "res://content/dsa/locations/"
## So oft schaut die Vorschau im Editor nach, ob die Kartenszene gespeichert wurde (Sekunden)
const EDITOR_POLL := 1.0

## Kartenname: `TEST_MAP` oder eine Originalkarte (`MAPS_DIR`/<map>.tscn); im Editor baut ein
## Wechsel die Vorschau neu
@export var map: String = TEST_MAP:
	set(value):
		if value == map:
			return
		map = value
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()
@export_tool_button("Neu bauen", "Reload") var rebuild_action := rebuild
## Hinweis: hiess im urspruenglichen Entwurf "basis" - das ist der Name des
## eingebauten Transform3D-Felds (Node3D.transform.basis) und sollte als
## Bezeichner vermieden werden.
@export var export_dir: String = "res://assets/nlt/"
@export var scale_factor: float = 1.0 / 86.0
## Notausgang: dreht das Vorzeichen der Kachelrotation zurueck auf
## +richtung * 90 Grad. Der Standard (false) ist die verifizierte Variante,
## siehe _build_grid().
@export var reverse_direction: bool = false

@export_group("Boden")
## Feinjustierung der Bodenhoehe in Godot-Metern (z. B. gegen Z-Fighting).
## Boden liegt sonst exakt bei floor_height() = -60 * skala, siehe dort.
@export var floor_offset: float = 0.0
## Farbe der Platzhalter-Bodenplatte, falls die Karte kein *FLOOR*-Modell
## enthaelt (Fallback, siehe _add_floor_plate).
@export var floor_fallback_color: Color = Color(0.30, 0.32, 0.22)

@export_group("Cutout-Transparenz")
## Modellnamen (Teilstring, gross/klein egal), deren Textur mit
## Alpha-Scissor gerendert wird: Index-0-Pixel (siehe nlt.py) werden
## durchsichtig statt schwarz. Betrifft freistehende Objekte (Baeume,
## Zaeune, Figuren-Cutouts) - siehe NLT_FORMATE.md Abschnitt 3 (ROH):
## "Index 0 ist bei freistehenden Objekten faktisch transparent, in
## Wandtexturen dagegen eine echte Farbe". Deshalb keine globale Regel,
## sondern diese von Hand gepflegte Liste - bei Bedarf im Inspector oder
## hier erweitern.
@export var cutout_keywords: PackedStringArray = CUTOUT_KEYWORDS
## Modellnamen (Teilstring), die von beiden Seiten sichtbar sind: Tuerfluegel und Geheimtueren sind
## eine einzelne Flaeche, von der Rueckseite sonst unsichtbar (die Originalengine zeichnet sie
## beidseitig).
@export var double_sided_keywords: PackedStringArray = DOUBLE_SIDED_KEYWORDS
## Modelle, die trotz CYB-Eintrag NICHT als normales Kachel-Mesh eingebaut
## werden (z. B. BLUESKY.3D - eine sehr grosse Kulissen-Geometrie, die als
## einzelnes Tile-Objekt wie eine verzerrte Kugel aussieht statt wie ein
## Himmel). Die Kachel bekommt trotzdem ihre Bodenplatte.
@export var excluded_models: PackedStringArray = PackedStringArray(["BLUESKY"])

@export_group("Ort")
## Werte je Karte (G18.9, CODE_DURCHSICHT S2/E3): Die Ortsszene (`content/dsa/locations/<KARTE>.tscn`) trägt sie;
## `tools/karten_godot.py` schreibt die Werte des Originals beim Anlegen hinein. Eine eigene Karte braucht keinen
## Eintrag in einem Skript. Ohne Ortsszene gelten die Voreinstellungen (Dungeon ohne Musik).
## Ortsart für Himmel, Licht, Schritte, Lager und Hunger (G3.5, `SkyState.Place`)
@export_enum("Stadt", "Sumpf", "Dungeon") var place: int = SkyState.Place.DUNGEON
## Ort für Ereignisse und Ortsbedingungen (Großbuchstaben); leer = der Kartenname. Die Testkarte (ein abgewandeltes
## Kvirasim) gilt als KVIRASIM
@export var event_place := ""
## Startplatz, wenn niemand ein Feld vorgibt (Kartenwechsel der Debug-Konsole, Ortswechsel ohne Feld); (−1, −1) =
## keiner (Startpfeil der Layout-Szene bzw. ein begehbares Feld). Blick 0 N 1 O 2 S 3 W
@export var start_field := Vector2i(-1, -1)
@export_range(0, 3) var start_facing := 0
## Dungeonnummer des Originals (`DUNGEONS.md`; Zauber wie Transversalis); 0 = kein Dungeon
@export var dungeon_number := 0
## Im Dungeon: Grundwerte der Lichttabelle nah/fern (16 = unverändert, 31 = fast schwarz)
@export var dungeon_shade := Vector2i(12, 28)
## Szenenpalette für den Palettenbegrenzer (`Settings.palette_limit`, G3.5d) und das Kampfbrett: Name einer Palette
## aus `tools/palette_godot.py` (TOWNPAL, NATPAL, BIN1PAL, BING2PAL, FIN1PAL–FIN3PAL, PHEXTEMP, BLUT); leer = alle
@export var palette := ""
## Musik des Orts (G3.8)
@export var music: MusicTrack
## Ereignis beim Betreten eines Wasserfelds (Modell WATER.3D): Editor-Datei und Kennung; leer = keins
@export_file("*.devt") var water_event_file := ""
@export var water_event_id := ""
## Gesprächsthemen dieses Orts (Nutzerwunsch 20.11.2026): welche Themen bei Gesprächsbeginn angeboten bzw. verboten
## sind und welche Merker dabei gesetzt werden, je mit Bedingungen (`DialogTopicList`). Leer = die Vorgabe
## `GameContent.default_topics`
@export var topics: DialogTopicList

@export_group("Bewegliche Teile")
## Bilder je Sekunde der Bewegungen (Türflügel, Bojen, Bach; `ModelAnimation`, G3.6)
@export_range(1.0, 60.0, 1.0) var animation_fps := 20.0

## Wasserkachel der Städte und des Sumpfs (begehbar, `tools/begehbarkeit.json`)
const WATER_MODEL := "WATER"
## Werte, die `info` aus einer Ortsszene liest
const INFO_KEYS: PackedStringArray = ["place", "event_place", "start_field", "start_facing", "dungeon_number",
	"dungeon_shade", "palette", "music", "water_event_file", "water_event_id", "topics"]

const CELL := 172.0
## Spalten des Automap-Atlas: Kachelnummer n liegt bei (n % 16, n / 16) (`docs/formate/KARTENSZENEN.md`)
const ATLAS_COLUMNS := 16
## .3D-Modelle kodieren "Boden" bei Datei-Y = +60 (siehe NLT_FORMATE_3D.md).
## nlt3d.py kehrt Y und X beim OBJ-Export um (v -x -y z) - in Godot liegt
## der Boden also bei Y = -60, nicht +60. (Ursache des "Spieler/Boden
## schwebt"-Fehlers: die erste Fassung hatte hier faelschlich +60.)
const FLOOR_Y := -60.0

var width: int
var height: int
## Die geladene Layout-Szene (nicht im Baum: sie ist 2D und wuerde sonst in die 3D-Ansicht
## zeichnen); die Automap zeigt ihre Ebene `Grid`
var layout: MapLayout

signal loaded
## Die Kachel eines Feldes hat sich geaendert (`set_cell_tile`, z. B. geoeffnete Tuer)
signal cell_changed(field: Vector2i)

## Feld -> Kacheldaten {model, rotation, walkable, has_floor, walls}
var _cells: Dictionary[Vector2i, Dictionary] = {}
## Feld -> Tuer (Knoten der Layout-Szene)
var _doors: Dictionary[Vector2i, Door] = {}
## Gebäudeeingänge der Layout-Szene je Feld (`BuildingEntrance`), und ob ein Marktstand gerade Markt hat
var _entrances: Dictionary[Vector2i, BuildingEntrance] = {}
var _stalls_open: Dictionary[Vector2i, bool] = {}
## Auslöser der Ereignisse (`EventTrigger` unter `Events` der Layout-Szene)
var _triggers: Array[EventTrigger] = []
## Lagerregeln der Karte (`CampZone` unter `Camp`, G5.7)
var _camp_zones: Array[CampZone] = []
## Truhen der Layout-Szene je Feld (`Chest`)
var _chests: Dictionary[Vector2i, Chest] = {}
## Weitere Feldobjekte (`FieldObject`: Treppe, Behälter, Falle, Teleporter, Hebel) je Feld
var _objects: Dictionary[Vector2i, Array] = {}
var _model_cache := {}          # Modellname -> Mesh
var _wall_cache := {}           # "Modell/Wandbits" -> Mesh mit nur diesen Waenden
var _frame_cache := {}          # Modellname -> Keyframes als Meshes (ModelAnimation)
## Animierte Texturen dieser Karte (null, solange keine Kachel gebaut ist)
var textures: TextureAnimation
var _default_floor_file := ""  # erstes *FLOOR*-Modell dieser Karte, falls vorhanden
var _empty_floor_mesh: PlaneMesh  # Fallback, falls kein *FLOOR*-Modell existiert
## Eigene Objekte unter `Props`: gesperrte Felder (`Blocker`) und Auslöser je Feld (`Interactable`)
var _blocked: Dictionary[Vector2i, bool] = {}
var _interactables: Dictionary[Vector2i, Array] = {}
## Editor: Stand der Kartenszene beim letzten Bau und Zeit seit der letzten Nachschau
var _editor_stamp := ""
var _poll_time := 0.0


## Pfad der Layout-Szene zu einem Kartennamen
## Die Originalkarten (Kartenszenen in `MAPS_DIR` ohne die Testkarte), alphabetisch
static func map_names() -> PackedStringArray:
	var names := PackedStringArray()
	for file in ResFiles.list(MAPS_DIR, "tscn"):
		if file.get_basename() != TEST_MAP:
			names.append(file.get_basename())
	return names


## Alte Kartennamen aus Spielständen: Ebene 6 der Binge war bis Dezember 2026 eine Szene `BINGE6`; im Original gibt
## es sie zweimal (6A Becken leer, 6B voll), jetzt auch im Port (KARTENSZENEN.md)
const MAP_ALIASES := {"BINGE6": "BINGE6A"}


## Szenenname zu einem Kartennamen aus Ereignissen bzw. Daten (`MAP_ALIASES`)
static func scene_map(map_name: String) -> String:
	return MAP_ALIASES.get(map_name.to_upper(), map_name)


static func layout_path(map_name: String) -> String:
	return TEST_MAP_SCENE if map_name == TEST_MAP else MAPS_DIR + map_name + ".tscn"


## Pfad eines Original-Modells (`nltmap.py export`)
static func model_path(directory: String, file: String) -> String:
	return directory + "modelle/" + file.get_basename() + ".obj"


## Das Feld unter einer Position in der Ortsszene (Feldmitte = Feld · 2 m) bzw. die Mitte eines Felds
func field_at(local_position: Vector3) -> Vector2i:
	var step := CELL * scale_factor
	return Vector2i(roundi(local_position.x / step), roundi(local_position.z / step))


func field_center(field: Vector2i) -> Vector3:
	return Vector3(field.x * CELL, 0.0, field.y * CELL) * scale_factor


## Ortsart dieser Karte für Himmel und Licht
func sky_place() -> SkyState.Place:
	return place as SkyState.Place


## Szenenpalette des Orts (`palette`; leer = alle Farben)
func palette_name() -> String:
	return palette if not palette.is_empty() else "ALL"


## Ort einer Karte für Musik und Ereignisse (Ortsbedingungen): `event_place` der Ortsszene, sonst der Kartenname in
## Großbuchstaben
static func place_of(map_name: String) -> String:
	var value: String = info(map_name).event_place
	return value.to_upper() if not value.is_empty() else map_name.to_upper()


## Musik des Orts
func music_track() -> MusicTrack:
	return music


## Werte der Ortsszene einer Karte, ohne sie zu laden (für Stellen, die nur den Namen kennen: Kampfpalette, Hunger,
## Startplatz, Zauber). Ohne Ortsszene die Voreinstellungen. Schlüssel wie `INFO_KEYS`, dazu `exists`.
static func info(map_name: String) -> Dictionary:
	var path := location_path(map_name)
	if _info_cache.has(path):
		return _info_cache[path]
	var out := {"exists": false}
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	var node: Node = scene.instantiate() if scene != null else MapLoader.new()
	for key in INFO_KEYS:
		out[key] = node.get(key)
	out.exists = scene != null
	node.free()
	_info_cache[path] = out
	return out


## Unveränderliche Werte der Ortsszenen je Pfad (Lesepuffer von `info`, kein Spielzustand)
static var _info_cache := {}


## Ist die Karte eine Stadt? (Ortsart der Ortsszene)
static func is_city(map_name: String) -> bool:
	return info(map_name).place == SkyState.Place.CITY


## Pfad der Ortsszene zu einem Kartennamen
static func location_path(map_name: String) -> String:
	return LOCATIONS_DIR + map_name + ".tscn"


## Ist `layout` schon gesetzt (Pruefszenen: im Speicher geaenderte Ebene), gilt das statt `map`
func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		_editor_stamp = _layout_stamp()
	elif not _stalls_open.is_empty():
		World.clock.advanced.connect(_on_clock_advanced)
	set_process(Engine.is_editor_hint())


func _build() -> void:
	if layout == null:
		var path := layout_path(map)
		if not ResourceLoader.exists(path):
			push_error("Karte %s nicht gefunden (%s) - 'tools/karten_godot.py' schon gelaufen?" % [map, path])
			return
		# im Editor frisch von der Platte, damit eben gespeicherte Aenderungen ankommen
		var cache := ResourceLoader.CACHE_MODE_IGNORE_DEEP if Engine.is_editor_hint() else ResourceLoader.CACHE_MODE_REUSE
		layout = (ResourceLoader.load(path, "", cache) as PackedScene).instantiate() as MapLayout
	_restore_fields()
	_collect_doors()
	_collect_entrances()
	_collect_triggers()
	_collect_camp_zones()
	_collect_chests()
	_collect_props()
	_read_cells(layout.grid())
	_apply_location_changes()
	_default_floor_file = _find_default_floor()
	_build_grid()
	_show_levers()
	_show_figures()
	loaded.emit()


## Alles aus der Kartenszene neu bauen (Editor: nach dem Speichern der Kartenszene, Kartenwechsel,
## Knopf); eigene Kinder (`Props`) bleiben
func rebuild() -> void:
	for node in get_children():
		if node.has_meta("field") or node.has_meta("figure"):
			remove_child(node)
			node.queue_free()
	if layout != null:
		layout.free()
		layout = null
	width = 0
	height = 0
	_build()
	_editor_stamp = _layout_stamp()


## Im Editor: gespeicherte Kartenszene (oder eine, von der sie erbt) → neu bauen
func _process(delta: float) -> void:
	_poll_time += delta
	if _poll_time < EDITOR_POLL:
		return
	_poll_time = 0.0
	var stamp := _layout_stamp()
	if stamp != _editor_stamp:
		rebuild()


## Aenderungszeiten der Kartenszene und der Szenen, die sie einbindet bzw. von denen sie erbt
func _layout_stamp() -> String:
	var path := layout_path(map)
	var stamp := ""
	for file in [path] + Array(ResourceLoader.get_dependencies(path)):
		var file_path := String(file).get_slice("::", String(file).get_slice_count("::") - 1)
		if file_path.ends_with(".tscn") and FileAccess.file_exists(file_path):
			stamp += "%s:%d;" % [file_path, FileAccess.get_modified_time(file_path)]
	return stamp


## Kartenauswahl im Inspector: die Testkarte und alle erzeugten Kartenszenen
func _validate_property(property: Dictionary) -> void:
	if property.name != "map":
		return
	var names := PackedStringArray([TEST_MAP])
	names.append_array(map_names())
	property.hint = PROPERTY_HINT_ENUM_SUGGESTION
	property.hint_string = ",".join(names)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and layout != null:
		layout.free()


func _exit_tree() -> void:
	store_fields()
	if not Engine.is_editor_hint() and GameState.world.flag_changed.is_connected(_on_figure_flag):
		GameState.world.flag_changed.disconnect(_on_figure_flag)


## Feldobjekte (Knoten unter `Fields` mit einer Liste `PERSISTENT`, z. B. `Door`) in den
## Ortszustand des Spielstands schreiben (`GameState.location`); beim Verlassen der Karte und vor
## dem Speichern
func store_fields() -> void:
	if Engine.is_editor_hint() or layout == null or layout.get_node_or_null("Fields") == null:
		return
	var state := GameState.location(map)
	for child in layout.get_node("Fields").get_children():
		var names := _persistent(child)
		if not names.is_empty():
			state.objects[child.name] = SaveCodec.encode_object(child, names)


## Gegenstück zu `store_fields`: gespeicherte Zustände einsetzen, bevor die Türen eingesammelt werden
func _restore_fields() -> void:
	if Engine.is_editor_hint() or layout.get_node_or_null("Fields") == null:
		return
	var state := GameState.location(map)
	for child in layout.get_node("Fields").get_children():
		if state.objects.has(child.name):
			SaveCodec.decode_into(child, state.objects[child.name], _persistent(child))
		if child is Stash:
			(child as Stash).take_pending()


## Die Konstante `PERSISTENT` eines Feldobjekts (leer = nichts zu speichern)
static func _persistent(node: Node) -> PackedStringArray:
	var script: Script = node.get_script()
	if script == null:
		return PackedStringArray()
	return script.get_script_constant_map().get("PERSISTENT", PackedStringArray())


## Tueren der Layout-Szene einsammeln; schon offene (Spielstand) bekommen gleich ihre offene Kachel
func _collect_doors() -> void:
	_doors.clear()
	var fields := layout.get_node_or_null("Fields")
	if fields == null:
		return
	for child in fields.get_children():
		if child is Door:
			_doors[child.cell] = child
			if child.is_open() and child.open_tile.x >= 0:
				layout.grid().set_cell(child.cell, 0, child.open_tile)


## Gebäudeeingänge einsammeln; Marktstände merken sich, ob gerade Markt ist (Modell, `_cell_model`)
func _collect_entrances() -> void:
	_entrances.clear()
	_stalls_open.clear()
	var fields := layout.get_node_or_null("Fields")
	if fields == null:
		return
	for child in fields.get_children():
		if child is BuildingEntrance:
			_entrances[child.cell] = child
			if child.is_market_stall():
				_stalls_open[child.cell] = Engine.is_editor_hint() or child.is_open(World.clock)


## Truhen einsammeln (`Chest` unter `Fields`)
func _collect_chests() -> void:
	_chests.clear()
	_objects.clear()
	var fields := layout.get_node_or_null("Fields")
	if fields == null:
		return
	for child in fields.get_children():
		if child is Chest:
			_chests[child.cell] = child
		elif child is FieldObject:
			if not _objects.has(child.cell):
				_objects[child.cell] = []
			_objects[child.cell].append(child)


## Ereignisauslöser einsammeln (Fahrplan G5.2, `EventTrigger`)
func _collect_triggers() -> void:
	_triggers.clear()
	var events := layout.get_node_or_null("Events")
	if events == null:
		return
	for child in events.get_children():
		if child is EventTrigger and not (child as EventTrigger).event_id.is_empty():
			_triggers.append(child)


## Lagerregeln einsammeln (G5.7, `CampZone`)
func _collect_camp_zones() -> void:
	_camp_zones.clear()
	var camp := layout.get_node_or_null("Camp")
	if camp == null:
		return
	for child in camp.get_children():
		if child is CampZone:
			_camp_zones.append(child)


## Die Lagerregel auf `field` der Karte `map_name`, ohne dass die Karte geladen ist (Lager, `CampMode`); die Szene
## wird dazu kurz geöffnet
static func camp_zone_in(map_name: String, field: Vector2i) -> CampZone:
	if not ResourceLoader.exists(layout_path(map_name)):
		return null
	var scene: Node = (load(layout_path(map_name)) as PackedScene).instantiate()
	var camp := scene.get_node_or_null("Camp")
	var found: CampZone = null
	if camp != null:
		for zone in camp.get_children():
			if zone is CampZone and not zone.whole_map and zone.covers(field):
				found = zone
				break
		if found == null:
			for zone in camp.get_children():
				if zone is CampZone and zone.whole_map:
					found = zone
					break
	if found != null:
		found = found.duplicate()
	scene.free()
	return found


## Die Lagerregel auf `field`: eine Ebene, die das Feld bemalt, vor der für die ganze Karte; null = keine (kein Vorfall)
func camp_zone_at(field: Vector2i) -> CampZone:
	for zone in _camp_zones:
		if not zone.whole_map and zone.covers(field):
			return zone
	for zone in _camp_zones:
		if zone.whole_map:
			return zone
	return null


## Eigene Objekte unter `Props` einsammeln: ein `Blocker` sperrt das Feld seines Objekts, ein
## `Interactable` meldet sich dort (`interactables_at`)
func _collect_props() -> void:
	_blocked.clear()
	_interactables.clear()
	var props := get_node_or_null("Props")
	if props == null:
		return
	for node in props.find_children("*", "", true, false):
		var owner_node := node.get_parent() as Node3D
		if owner_node == null or not (node is Blocker or node is Interactable):
			continue
		var field := field_at(to_local(owner_node.global_position))
		if node is Blocker:
			_blocked[field] = true
		else:
			if not _interactables.has(field):
				_interactables[field] = []
			_interactables[field].append(node)


## Alle Gebäudeeingänge der Karte
func entrances() -> Array[BuildingEntrance]:
	var result: Array[BuildingEntrance] = []
	result.assign(_entrances.values())
	return result


## Die `Interactable` eigener Objekte auf einem Feld
func interactables_at(field: Vector2i) -> Array:
	return _interactables.get(field, [])


## Die Ortsszene, zu der ein Knoten gehört (z. B. ein Objekt unter `Props`); null außerhalb
static func of(node: Node) -> MapLoader:
	var current := node
	while current != null and not current is MapLoader:
		current = current.get_parent()
	return current as MapLoader


## Markt auf- und abbauen: Hat sich für einen Stand etwas geändert, sein Feld neu bauen
func _on_clock_advanced(_before: int, _after: int, _seconds: int) -> void:
	for field: Vector2i in _stalls_open:
		var open := _entrances[field].is_open(World.clock)
		if open != _stalls_open[field]:
			_stalls_open[field] = open
			_rebuild_cell(field)


## Kacheldaten je Feld aus der Custom-Data des TileSets; Zellen mit negativen Koordinaten zaehlen
## nicht (die Welt spannt bei (0,0) auf)
func _read_cells(grid: TileMapLayer) -> void:
	_cells.clear()
	var skipped := 0
	for cell in grid.get_used_cells():
		var tile := grid.get_cell_tile_data(cell)
		if cell.x < 0 or cell.y < 0 or tile == null:
			skipped += 1
			continue
		_cells[cell] = _cell_data(tile)
		width = maxi(width, cell.x + 1)
		height = maxi(height, cell.y + 1)
	if skipped > 0:
		push_warning("Karte %s: %d Zellen ausserhalb des gueltigen Bereichs ignoriert." % [map, skipped])


func _cell_data(tile: TileData) -> Dictionary:
	return {"model": String(tile.get_custom_data("model")),
		"rotation": int(tile.get_custom_data("rotation")),
		"walkable": bool(tile.get_custom_data("walkable")),
		"has_floor": bool(tile.get_custom_data("has_floor")),
		"walls": int(tile.get_custom_data("walls"))}


## Godot-Y, auf der der begehbare Boden tatsaechlich liegt - fuer player.gd,
## damit Kamera/Spieler nicht ueber bzw. unter dem sichtbaren Boden schweben.
func floor_height() -> float:
	return FLOOR_Y * scale_factor + floor_offset


func _find_default_floor() -> String:
	for cell: Dictionary in _cells.values():
		if String(cell.model).to_upper().contains("FLOOR"):
			return cell.model
	return ""


func _build_grid() -> void:
	for field: Vector2i in _cells:
		_build_cell(field)


## Neue Kachel fuer ein Feld (Tuer geoeffnet, Kartenaenderung): Ebene und Kacheldaten aendern, die
## 3D-Knoten dieses Feldes neu bauen, `cell_changed` melden (die Automap zeichnet nach)
func set_cell_tile(field: Vector2i, source: int, atlas: Vector2i) -> void:
	var grid := layout.grid()
	grid.set_cell(field, source, atlas)
	var tile := grid.get_cell_tile_data(field)
	if tile == null:
		_cells.erase(field)
	else:
		_cells[field] = _cell_data(tile)
	_rebuild_cell(field)
	cell_changed.emit(field)


## Grundwerte der Lichttabelle dieses Dungeons (`dungeon_shade`)
func shade_of_dungeon() -> Vector2i:
	return dungeon_shade


## Modelldatei eines Feldes in Großbuchstaben („WATER.3D“), leer ohne Kachel
func model_at(field: Vector2i) -> String:
	return String(_cells.get(field, {}).get("model", "")).to_upper()


## Kachelnummer eines Feldes (Kachelbyte des Originals = Index im Automap-Atlas der Quelle 0); −1 ohne
## Kachel oder bei eigenen Kacheln (Palisadenkanten, Quelle 1)
func tile_index(field: Vector2i) -> int:
	var grid := layout.grid() if layout != null else null
	if grid == null or grid.get_cell_source_id(field) != 0:
		return -1
	var atlas := grid.get_cell_atlas_coords(field)
	return atlas.y * ATLAS_COLUMNS + atlas.x


## Kachelnummer (Index im Automap-Atlas) einer Karte setzen bzw. entfernen (−1), dauerhaft im Ortszustand
## (Ereignisse, `map_change`); die geladene Karte zeigt es sofort
func change_tile(field: Vector2i, tile: int) -> void:
	GameState.location(map).tiles[field] = tile
	_set_tile(field, tile)
	_rebuild_cell(field)
	cell_changed.emit(field)


## Kachelnummer eines Feldes (−1 = leer)
func tile_at(field: Vector2i) -> int:
	var coords := layout.grid().get_cell_atlas_coords(field)
	return coords.y * ATLAS_COLUMNS + coords.x if coords.x >= 0 else -1


## Ein Feld wieder so wie in der Kartenszene (nimmt eine Kartenänderung zurück, z. B. das Skelett in FINAL2)
func restore_tile(field: Vector2i) -> void:
	GameState.location(map).tiles.erase(field)
	var original := load(layout_path(map)) as PackedScene
	var fresh := original.instantiate() as MapLayout if original != null else null
	if fresh == null:
		return
	var coords := fresh.grid().get_cell_atlas_coords(field)
	fresh.free()
	_set_tile(field, coords.y * ATLAS_COLUMNS + coords.x if coords.x >= 0 else -1)
	_rebuild_cell(field)
	cell_changed.emit(field)


## Begehbarkeit eines Feldes dauerhaft ändern (Ereignisse, `map_change` mit `walkable`/`blocked`)
func change_walkable(field: Vector2i, walkable_now: bool) -> void:
	GameState.location(map).walkable[field] = walkable_now


func _set_tile(field: Vector2i, tile: int) -> void:
	var grid := layout.grid()
	if tile < 0:
		grid.erase_cell(field)
		_cells.erase(field)
		return
	@warning_ignore("integer_division")
	grid.set_cell(field, 0, Vector2i(tile % ATLAS_COLUMNS, tile / ATLAS_COLUMNS))
	var data := grid.get_cell_tile_data(field)
	if data != null:
		_cells[field] = _cell_data(data)


## Kartenänderungen aus dem Ortszustand einsetzen (vor dem Bauen)
func _apply_location_changes() -> void:
	if Engine.is_editor_hint():
		return
	var state := GameState.location(map)
	for field in state.tiles:
		_set_tile(field, state.tiles[field])


## Die 3D-Knoten eines Feldes neu bauen
func _rebuild_cell(field: Vector2i) -> void:
	for node in get_children():
		if node.get_meta("field", Vector2i(-1, -1)) == field:
			remove_child(node)
			node.queue_free()
	if _cells.has(field):
		_build_cell(field)


func _build_cell(field: Vector2i) -> void:
	var entry: Dictionary = _cells[field]
	var file: String = entry.model
	# Marktstand außerhalb der Marktzeit: das leere Zelt
	if _stalls_open.has(field) and not _stalls_open[field]:
		file = _entrances[field].closed_model
	# Bodenplatte fuer Felder OHNE eigenes Bodenmodell: Modelle wie
	# PALISADE.3D oder FENCE2.3D decken nicht die ganze Kachel mit
	# Boden ab, darunter waere sonst ein Loch. Ob die Originalengine
	# Boden + Objekt tatsaechlich zweischichtig rendert, ist nicht
	# untersucht - reine Verlegenheitsloesung fuer M1. has_floor kommt
	# direkt aus den .3D-Rohdaten (nlt3d.hat_bodenflaeche(): irgendeine
	# Flaeche komplett auf Bodenhoehe) statt aus einer Namensliste -
	# betrifft z. B. auch TREE1.3D/BUSH.3D, die ihren Bodenkreis schon
	# selbst mitbringen. Ohne diese Pruefung: zwei Bodenflaechen exakt
	# uebereinander (Z-Fighting, siehe PROJEKTSTAND.md).
	if not entry.has_floor:
		_add_floor_plate(field)
	if file.is_empty() or file.get_basename().to_upper() in excluded_models:
		return                   # leere Kachel (Modell-ID 0) bzw. Kulisse
	# Kanten-Waende (Palisaden): vom Kasten des Originals nur die Waende dieser Kanten, von
	# beiden Seiten sichtbar
	var mesh := _get_mesh(file) if entry.walls == 0 else _get_wall_mesh(file, entry.walls)
	if mesh == null:
		return
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.name = "%s_%d_%d" % [file.get_basename(), field.x, field.y]
	_configure_material(node, file, entry.walls != 0 or matches(file, double_sided_keywords))
	# CYB-Eingangsrichtung 0=N 1=O 2=S 3=W, Modellfront liegt bei -z
	# (= Nord, da Karten-Y nach Sueden waechst und auf Godot +Z geht).
	# Godots Y-Rotation um theta bildet (0,0,-1) auf (-sin, 0, -cos)
	# ab, dreht also mit wachsendem theta nach Westen - deshalb das
	# Minus. Mit +richtung * 90 zeigten Ost/West genau verkehrt herum
	# (Tempel/Taverne in Kvirasim), was 523 von 575 Feldern nicht
	# auffiel, weil sie richtung 0 (0 Grad) oder 2 (180 Grad) haben -
	# dort ist das Vorzeichen wirkungslos. Siehe PROJEKTSTAND.md,
	# siebte Fund-Runde.
	var degrees := -int(entry.rotation) * 90.0
	if reverse_direction:
		degrees = -degrees
	node.rotation.y = deg_to_rad(degrees)
	node.position = Vector3(field.x * CELL, 0.0, field.y * CELL) * scale_factor
	node.scale = Vector3.ONE * scale_factor
	node.set_meta("field", field)
	node.set_meta("rotation", entry.rotation)
	if file.get_basename().to_upper() in WIDE_VIEWS:
		node.set_meta(&"wide_view", node.scale)
		node.set_meta(&"wide_meshes", [mesh, _full_picture_mesh(file)])
		_size_view(node, large_textures)
	add_child(node)
	if entry.walls == 0:
		_add_animation(node, file)
	_animate_textures(node, file)


## Animierte Texturen und Feuer (`TextureAnimation`): ein Knoten je Karte, angelegt mit der ersten Kachel; nicht im Editor
func _animate_textures(node: MeshInstance3D, file: String) -> void:
	if Engine.is_editor_hint() or node == null:
		return
	if textures == null:
		textures = TextureAnimation.new()
		textures.name = "TextureAnimation"
		textures.map_name = map.to_upper()
		add_child(textures)
	textures.add(node, file)


## Bewegliche Teile: hat das Modell eine Bildfolge, hängt eine `ModelAnimation` darunter
func _add_animation(node: MeshInstance3D, file: String) -> void:
	if not _frame_cache.has(file):
		_frame_cache[file] = ModelAnimation.frames_of(export_dir, file)
	var frames: Array[Mesh] = _frame_cache[file]
	if frames.is_empty():
		return
	var animation := ModelAnimation.new()
	animation.name = "Animation"
	node.add_child(animation)
	animation.setup(frames, not ModelAnimation.is_triggered(file), animation_fps)


## Die Bewegung der Kachel eines Feldes (null = keine)
func animation_at(field: Vector2i) -> ModelAnimation:
	for node in get_children():
		if node.get_meta("field", Vector2i(-1, -1)) == field and node.has_node("Animation"):
			return node.get_node("Animation") as ModelAnimation
	return null


## Bodenplatte fuer Felder ohne eigenes Bodenmodell (siehe Aufruferkommentar
## in _build_grid).
## Nutzt nach Moeglichkeit das echte *FLOOR*-Modell der Karte (gleiche
## Textur wie im Original, z. B. FLOOR.3D -> floor.raw), sonst eine
## einfarbige Platzhalterplatte.
func _add_floor_plate(field: Vector2i) -> void:
	var node: MeshInstance3D
	if _default_floor_file != "":
		var mesh := _get_mesh(_default_floor_file)
		if mesh != null:
			node = MeshInstance3D.new()
			node.mesh = mesh
			_configure_material(node, _default_floor_file)
			node.position = Vector3(field.x * CELL, 0.0, field.y * CELL) * scale_factor \
				+ Vector3(0.0, floor_offset, 0.0)
			node.scale = Vector3.ONE * scale_factor
	if node == null:
		# Fallback: kein *FLOOR*-Modell in dieser Karte gefunden.
		if _empty_floor_mesh == null:
			var dimensions := CELL * scale_factor
			_empty_floor_mesh = PlaneMesh.new()
			_empty_floor_mesh.size = Vector2(dimensions, dimensions)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = floor_fallback_color
			_empty_floor_mesh.material = mat
		node = MeshInstance3D.new()
		node.mesh = _empty_floor_mesh
		node.position = Vector3(field.x * CELL * scale_factor, floor_height(), field.y * CELL * scale_factor)
	node.name = "boden_%d_%d" % [field.x, field.y]
	node.set_meta("field", field)
	add_child(node)


func _get_mesh(file: String) -> Mesh:
	if not _model_cache.has(file):
		_model_cache[file] = _load_mesh(file)
	return _model_cache[file]


## Nur die Waende eines Kastenmodells (PALISADE.3D), die auf den Kanten aus `walls` liegen (Bits
## N/O/S/W, `WALL_BITS`): Dreiecke, deren Ecken alle auf derselben Kantenebene liegen, z = -86
## (Nord), x = +86 (Ost), z = +86 (Sued) bzw. x = -86 (West). Ungedreht, die Kacheln haben
## Richtung 0.
func _get_wall_mesh(file: String, walls: int) -> Mesh:
	var key := "%s/%d" % [file, walls]
	if _wall_cache.has(key):
		return _wall_cache[key]
	var source := _get_mesh(file)
	var result: ArrayMesh = null
	if source != null:
		result = ArrayMesh.new()
		for surface in source.get_surface_count():
			var tool := SurfaceTool.new()
			tool.create_from(source, surface)
			tool.deindex()
			var arrays := tool.commit_to_arrays()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var keep := PackedInt32Array()
			for i in range(0, vertices.size(), 3):
				var edges := _edges_of(vertices[i]) & _edges_of(vertices[i + 1]) & _edges_of(vertices[i + 2])
				if edges & walls:
					keep.append_array([i, i + 1, i + 2])
			if keep.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = keep
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(surface))
	_wall_cache[key] = result
	return result


## Wandbits der Kantenebenen, auf denen ein Modellpunkt liegt
func _edges_of(vertex: Vector3) -> int:
	var edge := CELL / 2.0
	return (WALL_BITS[0] if is_equal_approx(vertex.z, -edge) else 0) \
		| (WALL_BITS[1] if is_equal_approx(vertex.x, edge) else 0) \
		| (WALL_BITS[2] if is_equal_approx(vertex.z, edge) else 0) \
		| (WALL_BITS[3] if is_equal_approx(vertex.x, -edge) else 0)


## Modell eines Ausblicks (`WIDE_VIEWS`), dessen Flächen je ihre ganze Textur zeigen; das Original schneidet etwas ab
func _full_picture_mesh(file: String) -> Mesh:
	var key := file + "/full"
	if _wall_cache.has(key):
		return _wall_cache[key]
	var source := _get_mesh(file)
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var material := source.surface_get_material(surface) as BaseMaterial3D
		if material != null and material.albedo_texture != null \
				and material.albedo_texture.resource_path.get_file().get_basename() in WIDE_VIEW_PICTURES:
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var area := Rect2(uvs[0], Vector2.ZERO)
			for uv in uvs:
				area = area.expand(uv)
			for i in uvs.size():
				uvs[i] = (uvs[i] - area.position) / area.size
			arrays[Mesh.ARRAY_TEX_UV] = uvs
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, material)
	_wall_cache[key] = result
	return result


func _load_mesh(file: String) -> Mesh:
	var path := model_path(export_dir, file)
	if not ResourceLoader.exists(path):
		push_warning("Modell fehlt: " + path)
		return null
	return load(path) as Mesh


## Die per OBJ/MTL importierten Materialien nutzen sonst Godots Standard
## (linear gefiltert + Mipmaps + undurchsichtig). Pixel-Look laut CLAUDE.md:
## Nearest, keine Mipmaps. Cutout-Transparenz nur fuer Modelle aus
## cutout_keywords (siehe dort). Immer als Surface-Override gesetzt,
## damit die importierte Ressource selbst unangetastet bleibt. `double_sided`: von beiden Seiten
## sichtbar (einzelne Kanten-Waende).
func _configure_material(node: MeshInstance3D, file: String, double_sided := false) -> void:
	apply_pixel_material(node, _is_cutout(file), double_sided)


## Alle Flächen von beiden Seiten zeichnen (kein Backface-Culling). Viele Modelle sind einzelne Flächen (Gitter,
## Zelte, Zäune) oder nicht einheitlich gewunden und wären von einer Seite unsichtbar; `double_sided` gilt dann für
## alle. Abschalten nur zum Vergleichen (`tests/CheckDoubleSided.tscn`).
static var all_double_sided := true


## Modernes Dungeonlicht (`LocationSky`): Original-Modelle tragen dann `dungeon_light_material.gdshader` (sehr dunkle
## Texturfarben bekommen kein Licht) statt ihres Standardmaterials; neue Modelle übernehmen den Stand
static var modern_materials := false
const MODERN_SHADER := preload("res://locations/sky/dungeon_light_material.gdshader")


## Alle Original-Modelle unter `root` auf das moderne Dungeonmaterial (`on`) bzw. zurück auf ihr Standardmaterial
static func set_modern_materials(root: Node, on: bool) -> void:
	modern_materials = on
	if root == null:
		return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		_use_materials(node as MeshInstance3D)


const TEXTURE_DIR := "/texturen/"
const LARGE_TEXTURE_DIR := "/texturen_gross/"
## Stand der großen Texturen (`Settings.hd_textures`), den alle Modelle gerade zeigen
static var large_textures := false


## Dieselbe Textur in der gewünschten Größe: groß aus `texturen_gross/` (Vorlage plus eigene Ebene,
## `tools/texturen_gross.py`), sonst das Original; ohne große Fassung bleibt sie, wie sie ist
static func sized_texture(texture: Texture2D, large: bool) -> Texture2D:
	if texture == null:
		return null
	var path := texture.resource_path
	var wanted := path.replace(TEXTURE_DIR, LARGE_TEXTURE_DIR) if large else path.replace(LARGE_TEXTURE_DIR, TEXTURE_DIR)
	return load(wanted) if wanted != path and ResourceLoader.exists(wanted) else texture


static func is_large(texture: Texture2D) -> bool:
	return texture != null and texture.resource_path.contains(LARGE_TEXTURE_DIR)


static func size_material(material: Material, large: bool) -> void:
	if material is BaseMaterial3D:
		var base := material as BaseMaterial3D
		base.albedo_texture = sized_texture(base.albedo_texture, large)
		# die großen Texturen würden in der Ferne ohne Mipmaps flimmern; die kleinen bleiben wie im Original
		base.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC if is_large(base.albedo_texture) \
			else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	elif material is ShaderMaterial:
		var shader := material as ShaderMaterial
		var texture := sized_texture(shader.get_shader_parameter(&"albedo_texture") as Texture2D, large)
		shader.set_shader_parameter(&"albedo_texture", texture)
		shader.set_shader_parameter(&"mipmaps", is_large(texture))


## Ausblicke aus einem Dungeon ins Freie (Bild auf der Feldkante). Vom Feld davor sähe man links und rechts noch einen
## Streifen Mauer; mit den großen Texturen rückt das Bild deshalb so weit auf die Gruppe zu, dass es die Ansicht ausfüllt
const WIDE_VIEWS: Array[String] = ["Z1EXIT", "B1PORTAL"]
const WIDE_VIEW_PICTURES: Array[String] = ["b1city01", "z1exit1", "z1exit2"]
## Eine Feldbreite (172 Einheiten) füllt vom Feld davor genau die 460 Punkte breite Ansicht, ein Texturpunkt ist dann ein
## Bildpunkt (Größen in `tools/texturen_aussicht.py`; 258 Punkte Höhe, 70° Blickwinkel): Abstand 68,885 statt 86 Einheiten.
## Die Höhe gibt um 0,3 % nach, damit 120 Einheiten genau 320 Punkte sind
const WIDE_VIEW_SCALE := Vector3(1.0, 0.99709, 1.19901)


static func _size_view(node: MeshInstance3D, large: bool) -> void:
	node.scale = (node.get_meta(&"wide_view") as Vector3) * (WIDE_VIEW_SCALE if large else Vector3.ONE)
	node.mesh = (node.get_meta(&"wide_meshes") as Array)[1 if large else 0]


## Alle Original-Modelle unter `root` auf große Texturen (`on`) bzw. zurück auf die des Originals; neue übernehmen den Stand
static func set_large_textures(root: Node, on: bool) -> void:
	large_textures = on
	if root == null:
		return
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if not node.has_meta(&"pixel_materials"):
			continue
		if node.has_meta(&"wide_view"):
			_size_view(node as MeshInstance3D, on)
		for key: StringName in [&"pixel_materials", &"modern_materials"]:
			for material: Material in node.get_meta(key):
				size_material(material, on)
	for animation: Node in root.find_children("*", "TextureAnimation", true, false):
		(animation as TextureAnimation).set_large_textures(on)


static func _use_materials(node: MeshInstance3D) -> void:
	if not node.has_meta(&"pixel_materials"):
		return
	var standard: Array = node.get_meta(&"pixel_materials")
	var modern: Array = node.get_meta(&"modern_materials")
	for i in standard.size():
		node.set_surface_override_material(i, modern[i] if modern_materials and modern[i] != null else standard[i])


## Die Materialregeln fuer ein Original-Modell (auch fuer `NltModel` unter `Props`)
static func apply_pixel_material(node: MeshInstance3D, cutout: bool, double_sided: bool) -> void:
	double_sided = double_sided or all_double_sided
	var mesh := node.mesh
	if mesh == null:
		return
	var standard: Array = []
	var modern: Array = []
	standard.resize(mesh.get_surface_count())
	modern.resize(mesh.get_surface_count())
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i)
		if not (mat is BaseMaterial3D):
			continue
		var copy: BaseMaterial3D = mat.duplicate()
		var cut := cutout or String(mat.resource_name).ends_with(CUT_SUFFIX)
		copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# Hebel, Rattenlöcher, Geflecht … liegen genau in der Ebene ihrer Wand: Es gilt die Reihenfolge der Flächen im Modell,
		# sonst entscheidet der Zufall, was vorn liegt
		copy.render_priority = mini(i, Material.RENDER_PRIORITY_MAX)
		if BEHIND_WALL.has(String(mat.resource_name).get_slice("_", 0)):
			copy.grow = true
			copy.grow_amount = BEHIND_WALL[String(mat.resource_name).get_slice("_", 0)]
		size_material(copy, large_textures)
		if double_sided:
			copy.cull_mode = BaseMaterial3D.CULL_DISABLED
		if copy.albedo_texture == null:
			# Einfarbige Flaeche ohne Textur (siehe NLT_FORMATE_3D.md,
			# "Einfarbige Flaeche") liegt bei Tueren direkt ueber der
			# eigentlichen Tuertextur - vermutlich ein Marker der
			# Originalengine (Kollision/Sublocs-Ziel), keine sichtbare
			# Flaeche. Geometrie bleibt erhalten (fuer spaetere
			# Tuer-/Interaktionserkennung per Raycast), nur unsichtbar.
			copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			copy.albedo_color.a = 0.0
		elif cut:
			copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			copy.alpha_scissor_threshold = 0.5
		node.set_surface_override_material(i, copy)
		standard[i] = copy
		if copy.albedo_texture != null and copy.cull_mode == BaseMaterial3D.CULL_DISABLED:
			var shader := ShaderMaterial.new()
			shader.shader = MODERN_SHADER
			shader.render_priority = copy.render_priority
			if copy.grow:
				shader.set_shader_parameter("grow", copy.grow_amount)
			shader.set_shader_parameter("albedo_texture", copy.albedo_texture)
			shader.set_shader_parameter("albedo", copy.albedo_color)
			shader.set_shader_parameter("scissor", cut)
			shader.set_shader_parameter("mipmaps", is_large(copy.albedo_texture))
			modern[i] = shader
	node.set_meta(&"pixel_materials", standard)
	node.set_meta(&"modern_materials", modern)
	if modern_materials:
		_use_materials(node)


func _is_cutout(file: String) -> bool:
	return matches(file, cutout_keywords)


## Enthält der Modellname eines der Stichwörter?
static func matches(file: String, keywords: PackedStringArray) -> bool:
	var model_name := file.get_basename().to_upper()
	for word in keywords:
		if model_name.contains(String(word).to_upper()):
			return true
	return false


## --- Abfragen fuer die Spiellogik -----------------------------------------

## Die Ereignisauslöser, die bei `kind` (`EventTrigger.ENTER`, `LOOK`, `BUMP`, `ARRIVE`) auf `field` mit
## Blickrichtung `facing` auslösen; `standing` ist das Feld der Gruppe (für `EventTrigger.Origin.STANDING`).
## Ein Ereignis mit mehreren Ebenen kommt höchstens einmal.
func event_triggers(kind: int, field: Vector2i, facing: int, standing := Vector2i(-1, -1)) -> Array[EventTrigger]:
	var result: Array[EventTrigger] = []
	var seen := {}
	for trigger in _triggers:
		var cell := standing if trigger.origin == EventTrigger.Origin.STANDING else field
		if not trigger.only_models.is_empty() and not model_at(field) in trigger.only_models:
			continue
		if not seen.has(trigger.event_id) and trigger.fires(kind, cell, facing):
			seen[trigger.event_id] = true
			result.append(trigger)
	return result


## Alle Ereignisauslöser der Karte
func all_event_triggers() -> Array[EventTrigger]:
	return _triggers.duplicate()


## Truhe auf einem Feld oder null
func chest_at(field: Vector2i) -> Chest:
	return _chests.get(field)


## Hebel zeigen ihre Stellung (Drehung bzw. Kachel; nach dem Spielstand)
func _show_levers() -> void:
	for objects: Array in _objects.values():
		for object: FieldObject in objects:
			if object is Lever:
				(object as Lever).show_state(self)


## Figuren (`Figure`): ihr Modell auf ihrem Feld, sichtbar nach ihrem Merker; folgt jeder Änderung des Merkers
func _show_figures() -> void:
	var figures: Array[Figure] = []
	for objects: Array in _objects.values():
		for object: FieldObject in objects:
			if object is Figure and not (object as Figure).model.is_empty():
				figures.append(object)
	for figure in figures:
		var mesh := _get_mesh(figure.model)
		if mesh == null:
			continue
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.name = "Figure_%s_%d_%d" % [figure.model.get_basename(), figure.cell.x, figure.cell.y]
		_configure_material(node, figure.model)
		var degrees := -figure.turn * 90.0
		node.rotation.y = deg_to_rad(-degrees if reverse_direction else degrees)
		node.position = Vector3(figure.cell.x * CELL, 0.0, figure.cell.y * CELL) * scale_factor
		node.scale = Vector3.ONE * scale_factor
		node.set_meta("figure", figure)
		node.visible = figure.shown()
		add_child(node)
		_animate_textures(node, figure.model)
		if figure.blocks and figure.shown():
			_blocked[figure.cell] = true
	if not figures.is_empty() and not Engine.is_editor_hint() \
			and not GameState.world.flag_changed.is_connected(_on_figure_flag):
		GameState.world.flag_changed.connect(_on_figure_flag)


func _on_figure_flag(flag_name: StringName, _value: int) -> void:
	for node in get_children():
		if not node.has_meta("figure"):
			continue
		var figure: Figure = node.get_meta("figure")
		if figure.flag == flag_name:
			(node as Node3D).visible = figure.shown()


## Das Modell eines Feldes drehen (0 N, 1 O, 2 S, 3 W), z. B. Hebel (Byte 3 der Objektschicht)
func set_cell_rotation(field: Vector2i, turn: int) -> void:
	for node in get_children():
		if node.get_meta("field", Vector2i(-1, -1)) == field and node.has_meta("rotation"):
			var degrees := -turn * 90.0
			if reverse_direction:
				degrees = -degrees
			(node as Node3D).rotation.y = deg_to_rad(degrees)
			node.set_meta("rotation", turn)


## Feldobjekte (`FieldObject`) auf einem Feld
func objects_at(field: Vector2i) -> Array:
	return _objects.get(field, [])


## Behälter mit diesem Vorrat (`Stash.stock`, Knoten `loot` der Ereignisse) oder null
func stash_named(stock: String) -> Stash:
	for objects: Array in _objects.values():
		for object: FieldObject in objects:
			if object is Stash and (object as Stash).stock == stock:
				return object
	return null


## Truhe mit dieser Nummer (`Chest.chest_number`, Engine-Funktion `chest(n)`) oder null
func chest_numbered(number: int) -> Chest:
	for chest: Chest in _chests.values():
		if chest.chest_number == number:
			return chest
	return null


## Gebäudeeingang auf einem Feld oder null
func entrance_at(field: Vector2i) -> BuildingEntrance:
	return _entrances.get(field)


## Hat `field` ein Ereignis beim Feldwechsel, an dessen Grenze die Gruppe anhält (`Player.crossing`)? Auch
## Auslöser-Ebenen „Feldwechsel auf“ mit gemalten Feldern (nicht „ganze Karte“) für Blickrichtung `facing`
## Wegweiser (Ortstyp 15, „Feldwechsel auf das Feld“; kein Editor-Ereignis) und Wasser (Ereignis W1 bzw. SU-15)
func crossing_event(field: Vector2i, facing := -1) -> bool:
	var entrance := entrance_at(field)
	if entrance != null and entrance.building_type == BuildingEntrance.Type.SIGNPOST:
		return true
	if not water_event(field).is_empty():
		return true
	return event_triggers(EventTrigger.ENTER, field, facing).any(
		func(trigger: EventTrigger) -> bool: return not trigger.whole_map)


## Kachelmodell eines Felds ohne Endung in Großbuchstaben (GRASS, WATER …; leer = keins), für die Schritte
func ground_model(field: Vector2i) -> String:
	var cell: Dictionary = _cells.get(field, {})
	return String(cell.get("model", "")).get_basename().to_upper()


## Ereignis beim Betreten eines Wasserfeldes (Modell WATER.3D; Original: in den Städten W1, Kachelmodell 3;
## im Sumpf SU-15, Kacheltyp 10): `[Datei, Kennung]` der Ortsszene, leer ohne Wasser bzw. ohne Ereignis
func water_event(field: Vector2i) -> Array:
	var cell: Dictionary = _cells.get(field, {})
	if String(cell.get("model", "")).get_basename().to_upper() != WATER_MODEL or water_event_id.is_empty():
		return []
	return [water_event_file, water_event_id]


## Begehbarkeit kommt aus der Custom-Data `walkable` (in der Pipeline aus
## tools/begehbarkeit.json bzw. docs/formate/MAD_BEARBEITEN.md Abschnitt 4 -
## Fallback-Heuristik, ungeprueft im laufenden Spiel).
func walkable(x: int, y: int) -> bool:
	var changed: Dictionary = GameState.location(map).walkable if not Engine.is_editor_hint() else {}
	if changed.has(Vector2i(x, y)):
		return changed[Vector2i(x, y)]
	if _blocked.has(Vector2i(x, y)):
		return false
	var door := door_at(Vector2i(x, y))
	if door != null and not door.is_open():
		return false
	var cell: Dictionary = _cells.get(Vector2i(x, y), {})
	return cell.get("walkable", false)


## Alle Türen der Karte (Feldobjekte `Door`)
func doors() -> Array[Door]:
	var result: Array[Door] = []
	result.assign(_doors.values())
	return result


## Tuer auf einem Feld oder null
func door_at(field: Vector2i) -> Door:
	return _doors.get(field)


## Offene Tuer sichtbar machen: Fluegel bewegen (mit dem Geraeusch der Dungeontueren, `Fx.DOOR_OPEN`),
## dann ihre offene Kachel einsetzen (Fluegel oben, begehbar)
func open_door(door: Door) -> void:
	var animation := animation_at(door.cell)
	if animation != null and animation.is_inside_tree():
		Audio.play_fx(Fx.DOOR_OPEN)
		await animation.play_once()
	if door.open_tile.x >= 0:
		set_cell_tile(door.cell, 0, door.open_tile)
	door.opened.emit(door)


## Wandbits eines Feldes (N=1 O=2 S=4 W=8), 0 = keine Kanten-Wand
func walls_at(field: Vector2i) -> int:
	var cell: Dictionary = _cells.get(field, {})
	return cell.get("walls", 0)


## Kann man von `from` ins Nachbarfeld `to` gehen? Das Ziel muss begehbar sein, und auf der
## gemeinsamen Kante darf keine Wand stehen - weder auf der Seite von `from` noch auf der von `to`
## (`walls`, `CLOSED_SIDES`); Felder, die ihr Modell ausfüllt (`FULL_MODELS`), betritt man nicht.
func can_move(from: Vector2i, to: Vector2i) -> bool:
	if not walkable(to.x, to.y):
		return false
	var direction := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT].find(to - from)
	if direction < 0:
		return true
	if model_at(to) in FULL_MODELS:
		return false
	return (walls_at(from) | closed_sides_at(from)) & WALL_BITS[direction] == 0 \
		and (walls_at(to) | (0 if model_at(to) in ONE_WAY_MODELS else closed_sides_at(to))) & WALL_BITS[(direction + 2) % 4] == 0


## Seiten eines Feldes, an denen das Modell nicht weitergehen lässt (`CLOSED_SIDES`, mit der Kachel gedreht; Bits wie `walls`)
func closed_sides_at(field: Vector2i) -> int:
	var cell: Dictionary = _cells.get(field, {})
	var sides: int = CLOSED_SIDES.get(model_at(field), 0)
	var turned := 0
	for side in 4:
		if sides & WALL_BITS[side]:
			turned |= WALL_BITS[posmod(side + int(cell.rotation), 4)]
	return turned


## Zusatzkarten mit den Beschriftungen einer anderen Karte (wie `ZUSATZ_KARTEN` in tools/nltmap.py)
const ADDED_MAPS := {"BINGE6A": "BINGE6", "BINGE6B": "BINGE6"}


## INF-Beschriftung eines Feldes - nur fuer die Automap-Markierung (M2), die 3D-Ansicht zeigt sie
## nicht. Leerer String, wenn fuer dieses Feld keine existiert (die meisten Felder haben keine).
## In einer anderen Textsprache als die der eingerichteten Daten (beide Fassungen, LOKALISIERUNG.md 5j) gilt die
## Beschriftung aus `map_labels.json` dieser Sprache.
func label_at(x: int, y: int) -> String:
	if layout == null:
		return ""
	var own: String = layout.labels.get(Vector2i(x, y), "")
	if own.is_empty() or NltTexts.language() == NltTexts.original_language():
		return own
	var labels: Dictionary = NltTexts.map_labels().get(ADDED_MAPS.get(map, map), {})
	return labels.get("%d,%d" % [x, y], own)


## Startfeld und Blickrichtung aus dem Startpfeil der Layout-Szene ({field, facing}), leer ohne
## Pfeil. Der erste Pfeil gilt; die Atlasspalte ist die Blickrichtung (0=N 1=O 2=S 3=W).
func start_marker() -> Dictionary:
	var start := layout.start_layer() if layout != null else null
	if start == null or start.get_used_cells().is_empty():
		return {}
	var cells := start.get_used_cells()
	if cells.size() > 1:
		push_warning("Karte %s: %d Startpfeile gesetzt, es gilt der erste (%s)." % [map, cells.size(), cells[0]])
	return {"field": cells[0], "facing": clampi(start.get_cell_atlas_coords(cells[0]).x, 0, 3)}
