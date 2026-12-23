@tool
class_name NltModel
extends Node3D
## Ein Original-Modell (`.3D`, als OBJ aus `nltmap.py export`) als freies Objekt unter `Props` einer
## Ortsszene (Fahrplan G3.4): Modell aus der Auswahlliste wählen, es erscheint im Maßstab der Karte
## mit denselben Materialregeln (Pixel-Look, Cutout, beidseitig) wie die Kacheln. Das Netz ist ein
## erzeugtes Kind ohne `owner`; in der Szene steht nur der Name. Lage, Drehung und Größe gehören dem
## Knoten selbst.

## Modellname, z. B. „TREE1“ (Datei `modelle/<model>.obj`)
@export var model := "":
	set(value):
		model = value
		_rebuild()
@export var export_dir := "res://assets/nlt/"


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.has_meta("nlt_model"):
			remove_child(child)
			child.queue_free()
	var path := MapLoader.model_path(export_dir, model)
	if model.is_empty() or not ResourceLoader.exists(path):
		return
	var node := MeshInstance3D.new()
	node.mesh = load(path) as Mesh
	node.scale = Vector3.ONE / 86.0
	node.set_meta("nlt_model", true)
	MapLoader.apply_pixel_material(node, MapLoader.matches(model, MapLoader.CUTOUT_KEYWORDS),
		MapLoader.matches(model, MapLoader.DOUBLE_SIDED_KEYWORDS))
	add_child(node)


func _validate_property(property: Dictionary) -> void:
	if property.name != "model":
		return
	var names := PackedStringArray()
	for file in ResFiles.list(export_dir + "modelle/", "obj"):
		names.append(file.get_basename())
	property.hint = PROPERTY_HINT_ENUM_SUGGESTION
	property.hint_string = ",".join(names)
