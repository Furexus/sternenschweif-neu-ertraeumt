extends Node3D
## Regressionstest fuer die Kachelrotation (PROJEKTSTAND.md, siebte
## Fund-Runde). Misst, in welche Weltrichtung die Front eines Kachelmodells
## nach der Rotation durch map_loader.gd zeigt, und vergleicht das mit der
## Eingangsrichtung aus CYB.
##
## Die Modellfront liegt in den .3D-Rohdaten bei -z (verifiziert an
## TENT/TEMPLE/TAVERN/INN/SHOP ueber die einfarbigen Tuer-Markerflaechen
## und die Front-/Seitentexturnamen von SHOP.3D).
##
## Aufruf (Exitcode 0 = alles korrekt, 1 = Abweichungen):
##     Godot --headless --path godot res://tests/CheckAlignment.tscn
##
## Die Proben decken bewusst alle vier Richtungswerte ab: mit richtung 0/2
## allein bleibt ein Vorzeichenfehler unsichtbar (0 Grad == -0 Grad,
## +180 Grad == -180 Grad), genau deshalb fiel der Fehler lange nicht auf.

const SKY := {0: "Nord", 1: "Ost", 2: "Sued", 3: "West"}


func _ready() -> void:
	# Kein await auf "geladen": Godot ruft _ready() der Kinder VOR dem des
	# Elternknotens auf, das Signal ist hier also laengst gefeuert.
	var map: Node3D = $Map
	var samples := {
		"TEMPLE.3D": Vector2i(16, 8),
		"TAVERN.3D (West)": Vector2i(16, 9),
		"TAVERN.3D (Ost)": Vector2i(10, 9),
		"TENT.3D (Sued)": Vector2i(12, 7),
		"TENT.3D (Nord)": Vector2i(13, 9),
		"STONEH1.3D (West)": Vector2i(6, 1),
	}
	print("--- Ausrichtungspruefung ---")
	var errors := 0
	for caption in samples:
		var field: Vector2i = samples[caption]
		var node := _find_node(map, field)
		if node == null:
			print("%-20s FEHLT auf Feld %s" % [caption, field])
			errors += 1
			continue
		# Modellfront -z im lokalen Raum -> Weltrichtung
		var front: Vector3 = node.global_transform.basis * Vector3(0, 0, -1)
		var measured := _direction_of(front)
		var expected: int = node.get_meta("rotation")
		var ok: bool = measured == expected
		if not ok:
			errors += 1
		print("%-20s Feld %-9s Front zeigt nach %-5s | CYB sagt %-5s | %s" % [
			caption, str(field), SKY[measured], SKY[expected],
			"OK" if ok else "FALSCH"])
	print("--- %s ---" % ("alle korrekt" if errors == 0 else "%d Abweichungen" % errors))
	get_tree().quit(0 if errors == 0 else 1)


func _find_node(map: Node3D, field: Vector2i) -> MeshInstance3D:
	for kind in map.get_children():
		if kind is MeshInstance3D and kind.has_meta("field") \
				and kind.get_meta("field") == field \
				and not kind.name.begins_with("boden"):
			return kind
	return null


## Weltvektor -> Himmelsrichtung. Godot +Z entspricht Karten-Y, das nach
## Sueden waechst; +X ist Osten.
func _direction_of(v: Vector3) -> int:
	if absf(v.z) > absf(v.x):
		return 2 if v.z > 0.0 else 0
	return 1 if v.x > 0.0 else 3
