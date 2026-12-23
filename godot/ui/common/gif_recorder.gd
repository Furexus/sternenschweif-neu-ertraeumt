class_name GifRecorder
extends Node
## GIF-Aufnahme des Spielbilds (Debug-Konsole, F11 = Aktion `gif_capture`, nur im Debug-Modus): nimmt
## `Settings.gif_frames` Bilder mit `Settings.gif_fps` auf, immer 640 × 360, und schreibt sie im
## Hintergrund als GIF (`GifWriter`) nach `user://gifs/`. Meldungen gehen an `report`.

signal report(text: String)

const DIR := "user://gifs/"
const SIZE := Vector2i(640, 360)

var recording := false


func record(fps: int, frame_count: int) -> void:
	if recording:
		return
	recording = true
	fps = clampi(fps, 1, 50)
	frame_count = clampi(frame_count, 1, 500)
	report.emit("GIF: %d Bilder mit %d fps ..." % [frame_count, fps])
	var frames: Array[Image] = []
	var interval := 1000.0 / fps
	var start := Time.get_ticks_msec()
	while frames.size() < frame_count:
		if Time.get_ticks_msec() - start >= frames.size() * interval:
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			if image.get_size() != SIZE:
				image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_NEAREST)
			frames.append(image)
		else:
			await get_tree().process_frame
	var delay := roundi(100.0 / fps)
	var task := WorkerThreadPool.add_task(func() -> void: _write(frames, delay))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	recording = false


func _write(frames: Array[Image], delay: int) -> void:
	var data := GifWriter.encode(frames, delay)
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR + "gif_%s.gif" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		report.emit.call_deferred("GIF nicht gespeichert: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_buffer(data)
	file.close()
	@warning_ignore("integer_division")
	report.emit.call_deferred("GIF gespeichert (%d KB): %s" % [data.size() / 1024, ProjectSettings.globalize_path(path)])
