extends Node
## Prüfung der GIF-Aufnahme (Debug-Konsole, F11): `GifWriter` (Kopf, Farbtabelle, LZW für exakte Farben
## und den Farbwürfel) und `GifRecorder` (ein Lauf über das Spielbild, 640 × 360). Schreibt
## screens/check_gif_exact.gif, screens/check_gif_cube.gif und eine Aufnahme nach user://gifs/ (die
## Pfade stehen in der Ausgabe; Prüfung der Bilder von außen mit PIL). Echtes Rendering.
##
##     Godot --path godot res://tests/CheckGif.tscn

const NEEDS_RENDERING := true
const OUTPUT := "res://../screens/check_gif_%s.gif"

var _errors := 0


func _ready() -> void:
	var exact: Array[Image] = []
	for i in 3:
		var frame := Image.create(64, 32, false, Image.FORMAT_RGB8)
		frame.fill(Color(0.2, 0.1 * i, 0.5))
		frame.fill_rect(Rect2i(8 * i, 4, 16, 16), Color.WHITE)
		exact.append(frame)
	var data := GifWriter.encode(exact, 10)
	_expect(data.slice(0, 6).get_string_from_ascii() == "GIF89a" and data[data.size() - 1] == 0x3B,
		"Kopf GIF89a und Abschluss")
	_save(data, "exact")
	var gradient: Array[Image] = []
	var image := Image.create(320, 60, false, Image.FORMAT_RGB8)
	for x in 320:
		for y in 60:
			image.set_pixel(x, y, Color.from_hsv(x / 320.0, 0.8, 0.4 + y / 120.0))
	gradient.append(image)
	_save(GifWriter.encode(gradient, 10), "cube")
	var label := Label.new()
	label.text = "GIF"
	add_child(label)
	var recorder := GifRecorder.new()
	add_child(recorder)
	recorder.report.connect(func(text: String) -> void: print("       " + text))
	var tween := create_tween().set_loops()
	tween.tween_property(label, "position", Vector2(500, 300), 1.0)
	tween.tween_property(label, "position", Vector2.ZERO, 1.0)
	await recorder.record(10, 8)
	_expect(not recorder.recording, "Aufnahme mit 10 fps, 8 Bildern fertig")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _save(data: PackedByteArray, suffix: String) -> void:
	var file := FileAccess.open(ProjectSettings.globalize_path(OUTPUT % suffix), FileAccess.WRITE)
	file.store_buffer(data)
	file.close()


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
