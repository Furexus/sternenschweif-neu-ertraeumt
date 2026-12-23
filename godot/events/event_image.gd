class_name EventImage
extends RefCounted
## Bild eines Textknotens (`image`: `{"file", "index"}`, Lage `image_position`) für das Ereignisfenster
## (G6.1/G6.2, Regeln in `docs/formate/EREIGNISFENSTER.md`). Die Bilder exportiert
## `tools/ereignisbilder_godot.py` nach `assets/nlt/events/<DATEI>/<nnn>.png`; Animationen (`.BOB` unter `assets/nlt/bob/`,
## `BobPlayer`; `.ACE` unter `assets/nlt/ace/`, `AcePlayer`, `index` = Gruppe) laufen im Fenster im Kreis.

## Lage im Fenster; Vorgabe oben links wie im Original
enum Position { TOP_LEFT, TOP_RIGHT, TOP_CENTER }

const DIR := "res://assets/nlt/events/"
const BOB_DIR := "res://assets/nlt/bob/"
const POSITIONS := {"top_left": Position.TOP_LEFT, "top_right": Position.TOP_RIGHT, "top_center": Position.TOP_CENTER}


## Pfad des Bilds bzw. der Animation (`bob.json`); leer = Knoten ohne Bild
static func path(node: Dictionary) -> String:
	var image: Variant = node.get("image")
	if image is String:
		return image
	if not image is Dictionary or str(image.get("file", "")).is_empty():
		return ""
	var file := str(image.file).to_upper()
	if file.ends_with(".BOB"):
		return BOB_DIR + file.get_basename() + "/bob.json"
	if file.ends_with(".ACE"):
		return AcePlayer.DIR % file.get_basename() + file.get_basename() + ".json"
	return DIR + "%s/%03d.png" % [file, int(image.get("index", 0))]


static func is_animation(node: Dictionary) -> bool:
	return path(node).ends_with(".json")


## Die laufende Animation des Knotens als Control (null = keine oder fehlt); ihre Größe steht in `size`
static func animation(node: Dictionary) -> Control:
	if not is_animation(node) or not FileAccess.file_exists(path(node)):
		return null
	var image: Dictionary = node.image
	var file := str(image.file).to_upper().get_basename()
	if path(node).ends_with("bob.json"):
		var bob := BobPlayer.new()
		if not bob.play(file):
			bob.free()
			return null
		return bob
	var ace := AcePlayer.new()
	if not ace.start(file, int(image.get("index", 0))):
		ace.free()
		return null
	return ace


## Standbild des Knotens (null = keins oder Animation)
static func texture(node: Dictionary) -> Texture2D:
	var image_path := path(node)
	if image_path.is_empty() or is_animation(node) or not ResourceLoader.exists(image_path):
		return null
	return load(image_path)


## Lage des Bilds; unbekannte Werte gelten als oben links
static func position(node: Dictionary) -> Position:
	return POSITIONS.get(node.get("image_position", "top_left"), Position.TOP_LEFT)
