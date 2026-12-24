class_name Automap
extends CanvasLayer
## Automap (Meilenstein 2): 2D-Draufsicht der Karte, per M-Taste
## ein-/ausgeblendet.
##
## Die Kacheln kommen aus der Layout-Szene der geladenen Karte (`MapLayout`, Ebene `Grid`,
## `docs/formate/KARTENSZENEN.md`): Dort wird im 2D-Editor gemalt, die Automap zeigt dieselben
## Kacheln mit demselben TileSet an und ist selbst keine Datenquelle. Ihre Ebene `Layer` ist nur
## die Anzeige (mit Fog-of-War).
##
## Rechtsklick öffnet die Automap-Optionen (Titel TJOLMAR.LTX 30): Automap beenden, Karte weiter betrachten und –
## nicht im Original – „Integrierte Automap“: die Karte in 1:1-Pixeln auf der Fläche der Icon-Sockel, zentriert auf
## die Gruppe, während man weiter durch die 3D-Ansicht läuft. Solange sie liegt, gehen die Icons nicht; ein Klick
## auf sie fragt „Integrierte Automap beenden?“, M öffnet die große Automap (und beendet die integrierte), im
## Rechtsklick-Menü der 3D-Ansicht ersetzt „Integrierte Automap beenden“ den Punkt „Automap“ (`LocationMenu`).
## In Gebäuden ist sie ausgeblendet (die Sockel gehören dort dem Gebäude).
##
## Komposition statt Gott-Skript: dieses Skript zeichnet die Karte
## und besitzt die Markierung (weisser Rahmen), meldet eine geaenderte
## Markierung aber nur per Signal (marker_changed). Wie das aussieht
## - Text, Sichtbarkeit, Position -, entscheiden InfoLabel und
## KoordinatenLabel in ihren eigenen Skripten (automap_info_label.gd,
## automap_coordinates_label.gd); dieses Skript kennt die beiden Knoten
## nicht einmal.

## Blickrichtung -> Nachbarfeld. 0=Nord 1=Ost 2=Sued 3=West - dieselbe
## Reihenfolge wie player.gd (DIRECTION_VECTOR) und tools/pfeile.py.
## Musik der Automap (AUTOMAP.XMI, G3.8)
const AUTOMAP_MUSIC := 43
## Rand des Pergaments um die Felder der Karte: so viele Felder, mindestens so viele Pixel (Karte ungezoomt)
const PAPER_BORDER_FIELDS := 2.0
const PAPER_BORDER_MIN := 24.0
const DIRECTION_VECTOR: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
]

## TileMapLayer, in der die Kacheln der Karte angezeigt werden (bekommt TileSet und Zellen beim
## Start aus der Layout-Szene).
@export var layer_path: NodePath = ^"Frame/View/Layer"
## Control, ueber das die Karte skaliert und zentriert wird (nicht die Ebene selbst, die bleibt
## bei Position 0 und Skalierung 1).
@export var view_path: NodePath = ^"Frame/View"

@export_group("Spielermarkierung")
## Ebene, auf der waehrend des Spiels der Pfeil fuer Standort und
## Blickrichtung gezeichnet wird. Eigene Ebene, damit sie die Kacheln der
## Welt nicht ueberschreibt; Inhalt wird im Spiel gesetzt, im Editor
## dort Gezeichnetes wird beim Start ueberschrieben.
@export var player_layer_path: NodePath = ^"Frame/View/Player"
## Spieler, dessen Position gezeigt wird. Leer = keine Markierung, kein
## automatisches Aufdecken (siehe Aufdeckung weiter unten) und keine
## Zentrierung auf den Spieler.
@export var player_path: NodePath

@export_group("Aufdeckung")
## Deckt Felder erst auf, wenn der Spieler sie betreten oder direkt
## angeschaut hat (wie im Original) - fuer Debugging ausschaltbar: false
## zeigt sofort die komplette Karte (fruehere, einfache Darstellung).
## Unentdeckte Felder werden dabei nicht etwa abgedunkelt/eingefaerbt,
## sondern echt nicht gezeichnet (siehe _redraw_layer): die Ebene
## selbst enthaelt im Spiel nur die Kacheln aufgedeckter Felder, der
## Rest bleibt leer und zeigt einfach den Automap-Hintergrund (Rahmen).
## Das vollstaendige Kachelbild bleibt in _all_tiles erhalten (siehe
## _collect_tiles), damit aufgedeckte Kacheln wieder erscheinen
## koennen.
@export var reveal_enabled: bool = true:
	set(v):
		reveal_enabled = v
		if is_inside_tree():
			_redraw_layer()

@export_group("Anzeige")
## Vergroesserungsfaktor der Kacheln auf dem Bildschirm (1 = Kachelpixel 1:1). Per Mausrad in
## Schritten von zoom_step veraenderbar (siehe _handle_mouse_button).
@export_range(0.5, 8.0, 0.5) var zoom: float = 1.0:
	set(v):
		zoom = v
		if is_inside_tree():
			_fit()
## Vergroesserung/Verkleinerung je Mausrad-Schritt.
@export var zoom_step: float = 0.5
@export var zoom_min: float = 0.5
@export var zoom_max: float = 8.0

@export_group("Marker")
## Karte (map_loader.gd): Layout-Szene mit den Kacheln, Kartengrenzen und INF-Beschriftungen.
@export var map_path: NodePath
## Weisser Rahmen um das angeklickte Feld.
@export var marker_path: NodePath = ^"Frame/Marker"

## Meldet eine neue/geaenderte Feldmarkierung. `field_rect` ist das
## Bildschirmrechteck des markierten Feldes (fuer alles, was ueber dem
## Feld positioniert werden will, z. B. InfoLabel); bei aktiv == false
## sind feld/field_rect/info bedeutungslos. Wird bei jedem Klick UND bei
## jeder Neuzentrierung (Zoom/Verschieben/Spielerbewegung) ausgeloest, da
## sich die Bildschirmposition des markierten Feldes dabei mitaendert.
signal marker_changed(is_active: bool, field: Vector2i, field_rect: Rect2, info: String)

@onready var _tile_layer: TileMapLayer = get_node_or_null(layer_path)
@onready var _view: Control = get_node_or_null(view_path)
@onready var _player_layer: TileMapLayer = get_node_or_null(player_layer_path)
@onready var _map: Node = get_node_or_null(map_path)
@onready var _marker: Panel = get_node_or_null(marker_path)

## Vector2i -> true, welche Felder schon sichtbar sind; mit Karte das Dictionary des Ortszustands
## (`GameState.location`), so steht es gleich im Spielstand
var _revealed: Dictionary = {}
var _all_tiles: Dictionary = {} # Vector2i -> [Quelle, Atlaskoordinate], vollstaendiges Kachelbild
var _has_player := false
var _player_field := Vector2i.ZERO
var _player_facing := 0

## Manuelle Verschiebung per mittlerer Maustaste (zusaetzlich zur
## Zentrierung auf den Spieler). Wird bei jedem Oeffnen der Karte
## zurueckgesetzt, siehe _unhandled_input.
var _pan_offset := Vector2.ZERO
var _panning := false

var _marked := false
var _marked_field := Vector2i.ZERO
var _marker_info := ""

## Integrierte Automap (auf der Fläche der Icon-Sockel) an; der Zoom der großen Karte davor
var integrated := false
var _zoom_before := 1.0
var _frame_alpha := 1.0
## Ein Menü bzw. eine Frage der Automap ist offen (Linksklick daneben schließt das Menü, die Karte bleibt)
var _asking := false

const TEXT_FILE := "TJOLMAR"  # NO_TRANSLATE
const TEXT_OPTIONS_TITLE := 30
const TEXT_LEAVE := "Automap beenden"
const TEXT_KEEP := "Karte weiter betrachten"
const TEXT_INTEGRATED := "Integrierte Automap"
const TEXT_END_INTEGRATED := "Integrierte Automap beenden"
const TEXT_END_INTEGRATED_QUESTION := "Integrierte Automap beenden?"


func _ready() -> void:
	if _tile_layer == null:
		push_error("Automap: TileMapLayer unter %s nicht gefunden" % layer_path)
		return
	visible = false
	if _map != null:
		_revealed = GameState.location(_map.map).revealed
	_collect_tiles()
	_place_paper()
	_redraw_layer()
	if _map != null:
		_map.cell_changed.connect(_on_cell_changed)
	_setup_marker()
	_connect_player()
	_fit()
	get_window().size_changed.connect(_fit)
	InputManager.action_pressed.connect(_on_action)
	tree_exiting.connect(func() -> void: InputManager.pop_context(InputManager.Context.AUTOMAP))


## Taste `automap` (Input Map, M): oeffnet die Karte aus der 3D-Ansicht, schliesst sie wieder;
## Esc (`game_menu`) schliesst sie ebenfalls (das Spielmenue oeffnet erst die 3D-Ansicht)
func _on_action(action: StringName, context: InputManager.Context) -> void:
	if action != &"automap" and action != &"game_menu":
		return
	if context == InputManager.Context.EXPLORATION and action == &"automap":
		# M bei integrierter Automap: die große Karte öffnet, die integrierte endet
		if integrated:
			end_integrated()
		visible = true
		Music.push(MusicTrack.by_id(AUTOMAP_MUSIC))
		InputManager.push_context(InputManager.Context.AUTOMAP)
		_pan_offset = Vector2.ZERO   # jedes Oeffnen zentriert neu auf den Spieler
		_redraw_layer()              # auch Felder, die nicht das Gehen aufgedeckt hat (Penetrizzel)
		_fit()
	elif context == InputManager.Context.AUTOMAP:
		close()


## Die große Automap schließen
func close() -> void:
	if not visible or integrated:
		return
	visible = false
	Music.pop()
	InputManager.pop_context(InputManager.Context.AUTOMAP)


## Integrierte Automap: die große Karte schließt, die kleine liegt auf den Icon-Sockeln (Pixel 1:1)
func start_integrated() -> void:
	close()
	var hud := _hud()
	if hud == null or _view == null:
		return
	integrated = true
	_zoom_before = zoom
	_frame_alpha = (_view.get_parent() as ColorRect).color.a
	zoom = 1.0
	_pan_offset = Vector2.ZERO
	var frame: Control = _view.get_parent()
	var area := hud.icon_area()
	frame.set_anchors_preset(Control.PRESET_TOP_LEFT)
	frame.position = area.position
	frame.size = area.size
	frame.clip_contents = true
	# deckend schwarz, damit die Sockel nicht durchscheinen; ohne Pergament (Nutzerwunsch 21.12.2026)
	(frame as ColorRect).color.a = 1.0
	_place_paper()
	_show_labels(false)
	visible = true
	_redraw_layer()
	_fit()


func end_integrated() -> void:
	if not integrated:
		return
	integrated = false
	visible = false
	var frame: Control = _view.get_parent()
	frame.clip_contents = false
	(frame as ColorRect).color.a = _frame_alpha
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 0
	frame.offset_top = 0
	frame.offset_right = 0
	frame.offset_bottom = 0
	_show_labels(true)
	_place_paper()
	zoom = _zoom_before
	_fit()


## Markierung und Beschriftungen nur in der großen Karte
func _show_labels(on: bool) -> void:
	for label_name in ["Marker", "InfoLabel", "CoordinatesLabel", "HintLabel"]:
		var label := _view.get_parent().get_node_or_null(label_name) as CanvasItem
		if label != null:
			label.visible = on and (label_name != "Marker" or _marked)
	if not on:
		marker_changed.emit(false, _marked_field, Rect2(), "")


func _hud() -> Hud:
	var found := get_tree().root.find_children("*", "Hud", true, false)
	return found[0] as Hud if not found.is_empty() else null


## In Gebäuden liegt die integrierte Karte nicht über den Sockeln
func _process(_delta: float) -> void:
	if integrated:
		var frame: Control = _view.get_parent()
		frame.visible = BuildingScreen.current == null


## Spielermarkierung an die Bewegungen des Spielers haengen; dasselbe
## Signal treibt auch das Aufdecken und das Nachziehen der Kamera.
func _connect_player() -> void:
	if player_path.is_empty():
		return
	var player: Node = get_node_or_null(player_path)
	if player == null:
		push_warning("Automap: Spieler unter %s nicht gefunden - "
			% player_path + "keine Standortmarkierung/Aufdeckung.")  # NO_TRANSLATE
		return
	if _player_layer != null:
		_player_layer.clear()   # im Editor Gezeichnetes ist nur Vorschau
	_has_player = true
	player.moved.connect(_player_moved)
	# _ready() des Spielers lief schon (Kinder vor Eltern), das erste
	# Signal ist also durch - Startposition direkt uebernehmen.
	_player_moved(player.field, player.facing)


## Wird bei jeder Drehung/Bewegung des Spielers ausgeloest: deckt das
## Standfeld und das angeschaute Nachbarfeld auf, zeichnet die
## Standortmarkierung neu und zentriert die Ansicht nach.
func _player_moved(field: Vector2i, facing: int) -> void:
	_player_field = field
	_player_facing = facing
	_reveal(field, facing)
	mark_player(field, facing)
	_fit()


## Zeichnet den Pfeil fuer Standort und Blickrichtung. Die Atlasspalte des
## Pfeil-Kachelsatzes ist die Blickrichtung (0=N 1=E 2=S 3=W, siehe
## tools/pfeile.py).
func mark_player(field: Vector2i, facing: int) -> void:
	if _player_layer == null or _player_layer.tile_set == null:
		return
	_player_layer.clear()
	_player_layer.set_cell(field, 0, Vector2i(clampi(facing, 0, 3), 0))


## Deckt das Standfeld und das in Blickrichtung angrenzende Feld auf (z. B.
## Spieler auf 1,1 schaut nach 2,1 -> 2,1 gilt ebenfalls als aufgedeckt).
## Bei reveal_enabled == false passiert hier nichts - _redraw_layer
## zeigt in dem Fall ohnehin die komplette Karte.
func _reveal(field: Vector2i, facing: int) -> void:
	if not reveal_enabled:
		return
	var view_field := field + DIRECTION_VECTOR[facing]
	if _revealed.has(field) and _revealed.has(view_field):
		return                       # nichts Neues -> kein Neuzeichnen noetig
	_revealed[field] = true
	_revealed[view_field] = true
	_redraw_layer()


## Uebernimmt TileSet und vollstaendiges Kachelbild (Feld -> [Quelle, Atlaskoordinate]) aus der
## Layout-Szene der Karte; _redraw_layer zeigt davon nur die aufgedeckten Felder. Muss VOR dem
## ersten _redraw_layer laufen.
func _collect_tiles() -> void:
	_all_tiles.clear()
	if _tile_layer == null or _map == null or _map.layout == null:
		push_warning("Automap: keine Karte unter %s - nichts anzuzeigen." % map_path)
		return
	var grid: TileMapLayer = _map.layout.grid()
	_tile_layer.tile_set = grid.tile_set
	for cell in grid.get_used_cells():
		_all_tiles[cell] = [grid.get_cell_source_id(cell), grid.get_cell_atlas_coords(cell)]


## Pergament unter der ganzen Karte (Papier des Inventars, Nutzerwunsch 21.12.2026): deckt alle Felder der Karte samt
## Rand, aufgedeckt oder nicht; zoomt und verschiebt sich mit der Karte. Außerhalb bleibt der halbdurchsichtige Rahmen.
## Die integrierte Automap bleibt schwarz.
func _place_paper() -> void:
	var paper := _view.get_node_or_null(^"Paper") as Control if _view != null else null
	if paper == null:
		return
	paper.visible = not integrated and not _all_tiles.is_empty() and _tile_layer.tile_set != null
	if not paper.visible:
		return
	var tile := Vector2(_tile_layer.tile_set.tile_size)
	var used := Rect2i(_all_tiles.keys()[0], Vector2i.ONE)
	for cell: Vector2i in _all_tiles:
		used = used.expand(cell).expand(cell + Vector2i.ONE)
	var border := Vector2(maxf(tile.x * PAPER_BORDER_FIELDS, PAPER_BORDER_MIN), maxf(tile.y * PAPER_BORDER_FIELDS,
		PAPER_BORDER_MIN))
	paper.position = Vector2(used.position) * tile - border
	paper.size = Vector2(used.size) * tile + border * 2.0


## Eine Kachel der Karte hat sich geaendert (z. B. Tuer geoeffnet): ins Kachelbild uebernehmen
func _on_cell_changed(field: Vector2i) -> void:
	var grid: TileMapLayer = _map.layout.grid()
	_all_tiles[field] = [grid.get_cell_source_id(field), grid.get_cell_atlas_coords(field)]
	_redraw_layer()


## Zeichnet die Ebene aus _all_tiles neu: nur aufgedeckte Felder bekommen
## ihre echte Kachel, alles andere bleibt leer - unentdeckte Felder werden
## also nicht abgedunkelt, sondern schlicht nicht gezeichnet (zeigt den
## Automap-Hintergrund). Bei ausgeschalteter Aufdeckung stehen alle Felder
## aus _all_tiles wieder da (fruehere, einfache Darstellung). Die Karten
## sind klein genug (staedtische Groessenordnung), dass ein volles
## Neuzeichnen bei jeder Bewegung keine Rolle spielt.
func _redraw_layer() -> void:
	if _tile_layer == null:
		return
	_tile_layer.clear()
	for cell in _all_tiles:
		if not reveal_enabled or _revealed.has(cell):
			_tile_layer.set_cell(cell, _all_tiles[cell][0], _all_tiles[cell][1])


## Richtet den weissen Markierungsrahmen ein - im Skript statt in der .tscn,
## damit die Szene keine handgepflegte Theme-Ressource braucht. InfoLabel
## und KoordinatenLabel richten sich in ihren eigenen Skripten ein.
func _setup_marker() -> void:
	if _marker == null:
		return
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color.WHITE
	style.set_border_width_all(2)
	_marker.add_theme_stylebox_override("panel", style)


func _input(event: InputEvent) -> void:
	# _input() statt _unhandled_input(): Bildschirm/Ansicht3D (der
	# SubViewportContainer der 3D-Ansicht) hat Standard-Mausfilter STOP und
	# wuerde Mausklicks/-rad sonst abfangen, bevor sie als "unhandled"
	# hier ankommen. _input() laeuft vor jeder GUI-Verarbeitung. Die Taste
	# zum Oeffnen kommt ueber den InputManager (`_on_action`).
	if not visible:
		return
	if integrated:
		_integrated_input(event)
		return
	if _asking:
		# Linksklick neben das Menü: es schließt, die Karte bleibt
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var popup := _open_popup()
			if popup != null and not popup.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				popup.chosen.emit(-1)
		return
	# ein Fenster darüber (Spiel beenden?, Pause, Konsole) bekommt seine Klicks selbst
	if event is InputEventMouse and not _panning and not InputManager.pointer_free(event.position):
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
	elif event is InputEventMouseMotion and _panning:
		_pan_offset += event.relative
		_fit()
		get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_MIDDLE:
			_panning = event.pressed
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				zoom = clampf(zoom + zoom_step, zoom_min, zoom_max)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				zoom = clampf(zoom - zoom_step, zoom_min, zoom_max)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_click_tile(event.position)
			get_viewport().set_input_as_handled()
		MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			if event.pressed:
				_options()


## Automap-Optionen (Rechtsklick in der großen Karte)
func _options() -> void:
	_asking = true
	var chosen := await Ui.choose(NltTexts.text(I18n.t(TEXT_FILE), TEXT_OPTIONS_TITLE), [I18n.t(TEXT_LEAVE), I18n.t(TEXT_KEEP), I18n.t(TEXT_INTEGRATED)])
	_asking = false
	match chosen:
		0:
			close()
		2:
			start_integrated()


## Integrierte Karte: Klicks auf ihre Fläche fragen nach dem Beenden (die Icons darunter gehen nicht), alle anderen
## gehen weiter an das Spiel
func _integrated_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	# nur, wenn nichts darüber liegt: Inventar und Fenster überdecken die kleine Karte
	if click == null or not InputManager.pointer_free(click.position) or InputManager.is_open(InputManager.Context.CHARACTER_SCREEN):
		return
	var frame: Control = _view.get_parent()
	if not frame.is_visible_in_tree() or not frame.get_global_rect().has_point(click.position):
		return
	get_viewport().set_input_as_handled()
	if not click.pressed or _asking or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	_asking = true
	var stop := await Ui.confirm(I18n.t(TEXT_END_INTEGRATED_QUESTION))
	_asking = false
	if stop:
		end_integrated()


func _open_popup() -> PopupList:
	for child in Ui.get_children():
		if child is PopupList and child.visible:
			return child
	return null


## Ermittelt aus einer Bildschirmposition das Feld darunter und markiert es,
## sofern es aufgedeckt (oder Aufdeckung abgeschaltet) und innerhalb der
## Kartengrenzen liegt. Ausserhalb/verdeckt geklickt -> vorhandene
## Markierung bleibt unveraendert stehen.
func _click_tile(screen_pos: Vector2) -> void:
	if _tile_layer == null or _tile_layer.tile_set == null or _view == null:
		return
	var tile := Vector2(_tile_layer.tile_set.tile_size)
	var local_pos := (screen_pos - _view.position) / zoom
	var field := Vector2i(int(floor(local_pos.x / tile.x)), int(floor(local_pos.y / tile.y)))
	if reveal_enabled and not _revealed.has(field):
		return
	if _map != null \
			and (field.x < 0 or field.y < 0 or field.x >= int(_map.width) or field.y >= int(_map.height)):
		return
	_marked = true
	_marked_field = field
	_marker_info = _map.label_at(field.x, field.y) if _map != null else ""
	_place_marker()


## Positioniert den Rahmen der Markierung neu und meldet die aktuelle
## Feldmarkierung per Signal - noetig nach jedem Klick, aber auch nach
## Zoom/Verschieben/Spielerbewegung, da sich die Bildschirmposition des
## markierten Feldes dabei mitaendert. Was mit der Meldung angezeigt wird
## (Text, Position, Sichtbarkeit), entscheiden die Empfaenger selbst.
func _place_marker() -> void:
	if integrated:
		if _marker != null:
			_marker.visible = false
		return
	if _marker != null:
		_marker.visible = _marked
	if not _marked or _tile_layer == null or _tile_layer.tile_set == null:
		marker_changed.emit(false, _marked_field, Rect2(), "")
		return
	var tile := Vector2(_tile_layer.tile_set.tile_size)
	var top_left: Vector2 = _view.position + Vector2(_marked_field) * tile * zoom
	var dimensions := tile * zoom
	if _marker != null:
		_marker.position = top_left
		_marker.size = dimensions
	marker_changed.emit(true, _marked_field, Rect2(top_left, dimensions), _marker_info)


## Zentriert die Karte so, dass das Spielerfeld (bzw. ohne gebundenen
## Spieler die Kartenmitte) exakt in der Bildschirmmitte liegt, plus die
## manuelle Verschiebung per mittlerer Maustaste. Skaliert und verschiebt
## den Ansicht-Control, nicht die Ebene.
func _fit() -> void:
	if _view == null or _tile_layer == null or _tile_layer.tile_set == null:
		return
	_view.scale = Vector2.ONE * zoom
	var tile := Vector2(_tile_layer.tile_set.tile_size)
	# Mitte der Fläche der Karte: ganzer Bildschirm bzw. die Icon-Sockel (integriert)
	var screen_rect: Vector2 = (_view.get_parent() as Control).size if integrated else get_viewport().get_visible_rect().size
	var center_field: Vector2
	if _has_player:
		center_field = Vector2(_player_field) + Vector2(0.5, 0.5)
	else:
		var used := _tile_layer.get_used_rect()
		if used.size == Vector2i.ZERO:
			return
		center_field = Vector2(used.position) + Vector2(used.size) * 0.5
	_view.position = (screen_rect * 0.5 - center_field * tile * zoom).floor() + _pan_offset
	_place_marker()
