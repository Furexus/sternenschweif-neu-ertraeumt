extends Node
## Durchsichtigkeit je Fläche (Flächenflag 0x10, Material `…__cut`, `docs/formate/NLT_FORMATE_3D.md`): Bäume,
## Zäune und Palisaden haben Cutout-Flächen, Zwergenhaus, Zelt und `FENCE2` und der Boden nicht.
##
##     Godot --headless --path godot res://tests/CheckCutout.tscn

var _errors := 0


func _ready() -> void:
	var cut := {}
	for model in ["TREE1", "BUSH", "FENCE", "PALISADE", "DWARF1", "TENT", "FENCE2", "FLOOR"]:
		cut[model] = _cutout_surfaces(model)
		print("  %s: %d Cutout-Flächen von %d" % [model, cut[model][0], cut[model][1]])
	_expect(cut.TREE1[0] > 0 and cut.TREE1[0] < cut.TREE1[1], "Baum: Laub durchsichtig, der Bodenkreis nicht")
	_expect(cut.BUSH[0] > 0 and cut.FENCE[0] > 0 and cut.PALISADE[0] > 0, "Busch, Zaun, Palisade durchsichtig")
	_expect(cut.DWARF1[0] == 0 and cut.TENT[0] == 0 and cut.FENCE2[0] == 0 and cut.FLOOR[0] == 0,
			"Zwergenhaus, Zelt, FENCE2 und Boden undurchsichtig (wie im Original)")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## [Zahl der Flächen mit Cutout, Zahl der Flächen] nach `MapLoader.apply_pixel_material`
func _cutout_surfaces(model: String) -> Array:
	var node := MeshInstance3D.new()
	node.mesh = load("res://assets/nlt/modelle/%s.obj" % model) as Mesh
	MapLoader.apply_pixel_material(node, MapLoader.matches(model, MapLoader.CUTOUT_KEYWORDS), false)
	var count := 0
	for i in node.mesh.get_surface_count():
		var material := node.get_surface_override_material(i) as BaseMaterial3D
		if material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			count += 1
	var total := node.mesh.get_surface_count()
	node.free()
	return [count, total]


func _expect(ok: bool, text: String) -> void:
	print("%s %s" % ["ok    " if ok else "FEHLER", text])
	if not ok:
		_errors += 1
