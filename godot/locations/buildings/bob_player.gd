class_name BobPlayer
extends Control
## Spielt eine BOB-Animation des Originals ab (Hauptbild mit laufenden Teilanimationen, z. B. die
## Händler in den Gebäuden; `docs/formate/NLT_FORMATE_ERGAENZUNG.md` Abschnitt 9). Die Bilder
## liegen nach `tools/gebaeude_godot.py` unter `assets/nlt/bob/<NAME>/`: `base.png`, je
## Teilanimation `part_N.png` (Einzelbilder nebeneinander) und `bob.json` (Lage, Größe,
## Abspielliste als [Bild, Standzeit in Ticks]). Jede Teilanimation läuft für sich im Kreis.
##
##     var player := BobPlayer.new()
##     player.play("GSHOP_M")
##
## Damit das erste Betreten eines Gebäudes nicht ruckelt, lädt die Erkundung beim Betreten einer
## Karte die Animationen aller Gebäude vor (`prepare`, im Hintergrund); geladene Animationen bleiben
## im Zwischenspeicher.

const DIR := "res://assets/nlt/bob/%s/"

## Name der laufenden Animation ("" = keine)
var bob_name := ""
## Länge eines Ticks der Standzeiten in Sekunden (Original vermutlich 1/70 s)
var _tick := 0.014
var _time := 0.0
## Je Teilanimation: {"rect": TextureRect, "atlas": AtlasTexture, "w": int, "steps": Array, "cycle": int}
var _parts: Array[Dictionary] = []
## Geladene Animationen: Name → {"data": bob.json, "textures": Dateiname → Texture2D}
static var _cache: Dictionary[String, Dictionary] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Die Animationen `names` in den Zwischenspeicher laden, die Bilder im Hintergrund; `progress`
## bekommt den Anteil 0–1. Kehrt zurück, wenn alles da ist.
static func prepare(names: Array[String], tree: SceneTree, progress := Callable()) -> void:
	var pending: Dictionary[String, String] = {}   # Bildpfad → Animation
	for bob_file in names:
		if _cache.has(bob_file) or not FileAccess.file_exists(DIR % bob_file + "bob.json"):
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR % bob_file + "bob.json"))
		_cache[bob_file] = {"data": data, "textures": {}}
		for file in _texture_files(data):
			pending[DIR % bob_file + file] = bob_file
			ResourceLoader.load_threaded_request(DIR % bob_file + file)
	var total := pending.size()
	while not pending.is_empty():
		for path: String in pending.keys():
			if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_cache[pending[path]].textures[path.get_file()] = ResourceLoader.load_threaded_get(path)
				pending.erase(path)
		if progress.is_valid():
			progress.call(1.0 - float(pending.size()) / total)
		if not pending.is_empty():
			await tree.process_frame


static func is_prepared(bob_file: String) -> bool:
	return _cache.has(bob_file)


static func _texture_files(data: Dictionary) -> Array[String]:
	var files: Array[String] = ["base.png"]
	for part: Dictionary in data.parts:
		files.append(String(part.texture))
	return files


## Die Animation `name` laden (bzw. aus dem Zwischenspeicher) und von vorn abspielen; false, wenn es
## sie nicht gibt. `script` wählt eine der Abspiellisten einer Teilanimation (`scripts` in bob.json, nur SMAGIER.BOB hat
## mehrere; die Schwarzmagier-Szene schaltet sie um), sonst gilt `steps`.
func play(bob_file: String, script := 0) -> bool:
	stop()
	if not _cache.has(bob_file):
		var path := DIR % bob_file
		if not FileAccess.file_exists(path + "bob.json"):
			push_warning("BobPlayer: %s fehlt (tools/gebaeude_godot.py)" % path)
			return false
		var loaded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + "bob.json"))
		var loaded_textures := {}
		for file in _texture_files(loaded):
			loaded_textures[file] = load(path + file)
		_cache[bob_file] = {"data": loaded, "textures": loaded_textures}
	var data: Dictionary = _cache[bob_file].data
	var textures: Dictionary = _cache[bob_file].textures
	# Lädt `prepare` die Bilder noch im Hintergrund (z. B. ein Gebäude, das gleich beim Spielstart öffnet), fehlen sie
	# hier noch: dann sofort laden (wartet auf das Laden im Hintergrund)
	for file in _texture_files(data):
		if textures.get(file) == null:
			textures[file] = load(DIR % bob_file + file)
	bob_name = bob_file
	_tick = data.get("tick_ms", 14) / 1000.0
	size = Vector2(data.w, data.h)
	custom_minimum_size = size
	_add_rect(textures["base.png"], Vector2.ZERO, size)
	for part: Dictionary in data.parts:
		var atlas := AtlasTexture.new()
		atlas.atlas = textures[part.texture]
		atlas.region = Rect2(0, 0, part.w, part.h)
		var rect := _add_rect(atlas, Vector2(part.x, part.y), Vector2(part.w, part.h))
		var steps: Array = part.steps
		var scripts: Array = part.get("scripts", [])
		if script > 0 and script < scripts.size():
			steps = scripts[script]
		var cycle := 0
		for step: Array in steps:
			cycle += int(step[1])
		_parts.append({"rect": rect, "atlas": atlas, "w": int(part.w), "steps": steps,
			"cycle": maxi(1, cycle)})
	_time = 0.0
	_show_frames()
	return true


func stop() -> void:
	for child in get_children():
		child.queue_free()
	_parts.clear()
	bob_name = ""


func _process(delta: float) -> void:
	if _parts.is_empty():
		return
	_time += delta
	_show_frames()


## Je Teilanimation das Bild, das nach der verstrichenen Zeit an der Reihe ist
func _show_frames() -> void:
	var ticks := int(_time / _tick)
	for part in _parts:
		var rest: int = ticks % int(part.cycle)
		var frame := 0
		for step: Array in part.steps:
			if rest < int(step[1]):
				frame = int(step[0])
				break
			rest -= int(step[1])
		var region: Rect2 = part.atlas.region
		region.position.x = maxi(0, frame) * int(part.w)
		part.atlas.region = region


func _add_rect(texture: Texture2D, at: Vector2, rect_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = at
	rect.size = rect_size
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect
