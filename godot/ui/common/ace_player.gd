class_name AcePlayer
extends Control
## Spielt eine ACE-Animation der Spielabläufe einmal ab (z. B. die Götteranimation GOD/GODDESS im Tempel)
## bzw. im Kreis (`start`, Animationen im Ereignisfenster). Die Bilder liegen nach `tools/ace_godot.py`
## unter `assets/nlt/ace/<NAME>/`: `NNN.png` (Index 0 durchsichtig; weitere Gruppen in `gN/`) und `<NAME>.json`
## mit der Leinwand und je Bild dem Versatz darauf.
##
##     var player := AcePlayer.new()
##     parent.add_child(player)
##     await player.play("GOD", 12.0)

signal finished

const DIR := "res://assets/nlt/ace/%s/"

## Prüfszenen schalten die Wiedergabe ab (sie kehrt dann sofort zurück)
static var enabled := true

## Bilder je Sekunde. Die Abspielrate des Originals ist nicht gemessen; 12 ist eine Schätzung.
var fps := 12.0
var _frames: Array[Texture2D] = []
var _offsets: Array[Vector2] = []
var _rect := TextureRect.new()
var _index := 0
var _time := 0.0
var _playing := false
var _looping := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP
	add_child(_rect)
	set_process(false)


## Die Animation `animation` laden und abspielen; kehrt zurück, wenn das letzte Bild gezeigt wurde.
## Liefert false, wenn es sie nicht gibt.
func play(animation: String, frames_per_second := 12.0) -> bool:
	if not enabled or not _load(animation):
		return false
	fps = frames_per_second
	_begin(false)
	await finished
	return true


## Die Animation `animation` nur laden (erstes Bild steht), abspielen mit `play_loaded`; false, wenn es sie nicht gibt
func load_only(animation: String) -> bool:
	if not _load(animation):
		return false
	_index = 0
	_show()
	return true


## Die mit `load_only` geladene Animation einmal abspielen; kehrt nach dem letzten Bild oder nach `stop` zurück
func play_loaded(frames_per_second := 12.0) -> void:
	if not enabled or _frames.is_empty():
		return
	fps = frames_per_second
	_begin(false)
	await finished


## Die Wiedergabe beenden (wer auf `play`/`play_loaded` wartet, kehrt zurück)
func stop() -> void:
	if not _playing:
		return
	_playing = false
	set_process(false)
	finished.emit()


## Die Animation `animation` (Gruppe `group`) laden und im Kreis abspielen, bis der Spieler entfernt wird; false, wenn es
## sie nicht gibt. Das erste Bild steht auch dann, wenn die Wiedergabe abgeschaltet ist.
func start(animation: String, group := 0, frames_per_second := 12.0) -> bool:
	if not _load(animation, group):
		return false
	fps = frames_per_second
	_begin(true)
	return true


func _begin(looping: bool) -> void:
	_looping = looping
	_index = 0
	_time = 0.0
	_show()
	_playing = enabled
	set_process(enabled)


func _process(delta: float) -> void:
	if not _playing:
		return
	_time += delta
	var step := int(_time * fps)
	if step <= _index:
		return
	_index = step
	if _index >= _frames.size() and _looping:
		_time = fmod(_time, _frames.size() / fps)
		_index = int(_time * fps) % _frames.size()
	elif _index >= _frames.size():
		_playing = false
		set_process(false)
		finished.emit()
		return
	_show()


func _show() -> void:
	_rect.texture = _frames[_index]
	_rect.position = _offsets[_index]


func _load(animation: String, group := 0) -> bool:
	var dir := DIR % animation
	var path := dir + animation + ".json"
	if not FileAccess.file_exists(path):
		return false
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var groups: Array = json.get("groups", [json])
	group = clampi(group, 0, groups.size() - 1)
	var data: Dictionary = groups[group]
	if group > 0:
		dir += "g%d/" % group
	_frames.clear()
	_offsets.clear()
	for i in (data.frames as Array).size():
		var texture := load(dir + "%03d.png" % i) as Texture2D
		if texture == null:
			return false
		_frames.append(texture)
		_offsets.append(Vector2(data.frames[i].dx, data.frames[i].dy))
	custom_minimum_size = Vector2(data.width, data.height)
	size = custom_minimum_size
	return not _frames.is_empty()
