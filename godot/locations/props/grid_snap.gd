@tool
class_name GridSnap
extends Node
## Als Kind eines Objekts unter `Props` (Fahrplan G3.4): Im Editor rastet das Objekt auf die
## Feldmitte (2 m je Feld) und, wenn gewünscht, auf 90°-Schritte um die Hochachse ein. Die Höhe
## bleibt frei. Abschaltbar.

@export var enabled := true
@export var snap_rotation := true


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or not enabled:
		return
	var target := get_parent() as Node3D
	var map := MapLoader.of(target)
	if target == null or map == null:
		return
	var local := map.to_local(target.global_position)
	var center := map.field_center(map.field_at(local))
	var snapped_position := Vector3(center.x, local.y, center.z)
	if not local.is_equal_approx(snapped_position):
		target.global_position = map.to_global(snapped_position)
	if snap_rotation:
		var turn := snappedf(target.rotation.y, PI / 2)
		if not is_equal_approx(target.rotation.y, turn):
			target.rotation.y = turn
