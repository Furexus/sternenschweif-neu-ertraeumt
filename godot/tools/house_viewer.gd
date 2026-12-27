class_name HouseViewer
extends Node
## Häuserschau: das normale Spiel mit eigenen Varianten der Häuser (`assets/eigen/buildings/`, `tools/haeuser_grafik.py`)
## anstelle der Originalhäuser. Im Editor `tools/HouseViewer.tscn` mit F6 starten und wie gewohnt durch die Stadt laufen; H
## wechselt zwischen allen neuen Häusern, jedem zweiten neuen (zum Vergleichen) und den Originalen, K reist in die nächste
## Stadt (`towns`; das zweistöckige Haus steht in Lowangen und Tiefhusen, nicht in Kvirasim). Karte und Feld im
## Inspector. Das Spiel selbst benutzt die Varianten noch nicht; Einstellungen und Spielstände bleiben unberührt.

enum Show { ALL, EVERY_SECOND, ORIGINAL }
const SHOW_NAMES := ["alle neu", "jedes zweite neu", "alle original"]   # NO_TRANSLATE

@export var map := "KVIRASIM"
@export var field := Vector2i(11, 9)
@export_enum("Nord:0", "Ost:1", "Süd:2", "West:3") var facing := 2
## Modell des Originals -> eigene Häuser; gibt es mehrere, entscheidet das Feld (immer gleich verteilt)
@export var houses: Dictionary[String, Array] = {}
## Städte für die Taste K
@export var towns: Array[String] = ["KVIRASIM", "LOWANGEN", "TIEFHUS", "GASHOK", "TJOLMAR", "FINSTER"]
@export var show_houses := Show.EVERY_SECOND

@onready var _hint: Label = $Hint/Label


func _ready() -> void:
	Settings.persist = false
	get_tree().node_added.connect(_on_node_added)
	add_child(load("res://main/Main.tscn").instantiate())
	for i in 10:
		await get_tree().process_frame
	if GameState.active_heroes().is_empty():
		GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": map, "field": field, "facing": facing})
	_show_hint()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_H:
		show_only(wrapi(show_houses + 1, 0, Show.size()))
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_K:
		map = towns[(towns.find(map) + 1) % towns.size()]
		SceneRouter.change_mode(&"exploration", {"map": map})
		get_viewport().set_input_as_handled()


func show_only(which: Show) -> void:
	show_houses = which
	for node: Node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if node.has_meta(&"original_house"):
			_dress(node as MeshInstance3D)
	_show_hint()


## Neue Kacheln der Karte: Häuser merken, sobald ihr Netz steht
func _on_node_added(node: Node) -> void:
	var house := node as MeshInstance3D
	if house != null and house.has_meta(&"field") and houses.has(String(house.name).get_slice("_", 0)):
		house.set_meta(&"original_house", true)
		_dress(house)


func _dress(house: MeshInstance3D) -> void:
	var at: Vector2i = house.get_meta(&"field")
	var changed := show_houses == Show.ALL or (show_houses == Show.EVERY_SECOND and (at.x + at.y) % 2 == 0)
	var choice: Array = houses[String(house.name).get_slice("_", 0)]
	var own := house.get_node_or_null(^"OwnHouse") as MeshInstance3D
	if own == null:
		# eigener Knoten: am Original tauscht `TextureAnimation` Texturen aus (Feuer der Schmiede)
		own = MeshInstance3D.new()
		own.name = "OwnHouse"
		own.mesh = choice[floori((at.x * 3 + at.y * 5) / 2.0) % choice.size()]
		house.add_child(own)
		use_materials(own, true)
	own.visible = changed
	house.layers = 0 if changed else 1


## Materialien wie die der Karte; die feineren eigenen Texturen mit Mipmaps wie die großen Texturen des Spiels
static func use_materials(house: MeshInstance3D, own: bool) -> void:
	MapLoader.apply_pixel_material(house, false, false)
	if not own:
		return
	for i in house.mesh.get_surface_count():
		var material := house.get_surface_override_material(i) as BaseMaterial3D
		if material != null:
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
			material.cull_mode = BaseMaterial3D.CULL_BACK


func _show_hint() -> void:
	_hint.text = "H: Häuser wechseln (%s)   K: nächste Stadt" % SHOW_NAMES[show_houses]   # NO_TRANSLATE
