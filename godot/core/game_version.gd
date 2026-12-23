class_name GameVersion
extends RefCounted
## Spielversion (Nutzerentscheidung 19.12.2026): vier Zahlen Haupt.Groß.Mittel.Klein, Quelle ist die Projekteinstellung
## `application/config/version` (`project.godot`). Kleinste Änderungen zählen die letzte Zahl hoch, mittlere die dritte,
## große die zweite, massive die erste; große und massive nur nach Rückfrage. Die Exportvoreinstellungen tragen dieselbe
## Zahl als Datei- und Produktversion der EXE (`tools/version.py` hält sie gleich). Steht im Titelbild unten links.

const SETTING := "application/config/version"


## Die Version als Text, z. B. „0.8.0.0“
static func text() -> String:
	return str(ProjectSettings.get_setting(SETTING, "0.0.0.0"))


## Die vier Zahlen
static func parts() -> PackedInt32Array:
	var result := PackedInt32Array()
	for part in text().split("."):
		result.append(part.to_int())
	return result
