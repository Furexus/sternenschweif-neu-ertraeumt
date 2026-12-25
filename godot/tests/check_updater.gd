extends Node
## Prüfung der Updatefunktion (`Updater`) an einer kleinen erfundenen Installation (`tools/update_paket.py --probe`): Versionsvergleich,
## Suche, nur fehlende Stücke laden (aus einem Ordner und über einen örtlichen Server mit Weiterleitung), zusammenbauen, tauschen,
## Aufräumen, Hauptmenü und Fenster (nur mit echtem Rendering bzw. allein mit -- --window), beschädigte Dateien, Abbruch, gesperrte Datei, Fehler der Quelle. `nlt.pck` bleibt immer unberührt.
##   Godot_console --headless --path godot res://tests/CheckUpdater.tscn

const PORT := 47813

var errors := 0
var _base := ProjectSettings.globalize_path("user://test_update")


func _ready() -> void:
	Settings.persist = false
	if "--window" in OS.get_cmdline_user_args():
		await _check_window()
		print("Fehler: %d" % errors)
		get_tree().quit(int(errors > 0))
		return
	_check_versions()
	await _check_update(_base.path_join("release"), "Ordner")
	var pid := OS.create_process("python", [_tool(), "--server", _base.path_join("release"), str(PORT)])
	await get_tree().create_timer(1.5).timeout
	await _check_update("http://127.0.0.1:%d/latest/download/" % PORT, "Server")
	OS.kill(pid)
	await _check_failures()
	if DisplayServer.get_name() != "headless":
		await _check_window()
	Updater.folder_override = ""
	Updater._delete(_base)
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _tool() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../tools/update_paket.py")


func _check_versions() -> void:
	_expect(Updater.is_newer("0.9.1.10", "0.9.1.9") and Updater.is_newer("0.10.0.0", "0.9.9.9") and not Updater.is_newer("0.9.1.9", "0.9.1.9")
		and not Updater.is_newer("0.9.1.9", "1.0.0.0") and Updater.is_newer("1.0", "0.9.1.9"), "Versionen vergleichen")
	_expect(not Updater.possible(), "in der Entwicklung kein Update")
	for path: String in ["../x", "C:/x", "a\\b", "nlt.pck", "/x", "update_neu/x"]:
		_expect(not Updater._path_ok(path), "Pfad abgelehnt: " + path)


func _fresh() -> Updater:
	_expect(OS.execute("python", [_tool(), "--probe", _base]) == 0, "Probe angelegt")
	Updater.folder_override = _base.path_join("spiel")
	var updater := Updater.new()
	updater.source = _base.path_join("release")
	add_child(updater)
	return updater


func _check_update(source: String, title: String) -> void:
	var updater := _fresh()
	updater.source = source
	_expect(not await updater.check("9.9.9.9") and updater.error.is_empty(), title + ": schon aktuell")
	_expect(await updater.check("0.0.0.1") and updater.version() == "9.9.9.9", title + ": neue Version gefunden " + updater.error)
	_expect(updater.changes("0.0.0.1").size() == 1, title + ": nur neuere Änderungen")
	var size := updater.download_size()
	_expect(size > 200000 and size < 900000, "%s: nur ein Teil wird geladen (%d Bytes)" % [title, size])
	_expect(await updater.prepare(), title + ": geladen und gebaut " + updater.error)
	_expect(updater.done_bytes == size and updater.total_bytes == size, title + ": Fortschritt bis zum Ende")
	_expect(_content("gross.bin") != _release("gross.bin"), title + ": bis zum Tausch unverändert")
	_expect(await updater.install(), title + ": getauscht " + updater.error)
	_check_result(title)
	updater.queue_free()
	await Updater.clean_up(get_tree())
	_expect(Updater.just_updated == "9.9.9.9" and not DirAccess.dir_exists_absolute(_base.path_join("spiel/update_neu")), title + ": aufgeräumt")
	updater = Updater.new()
	updater.source = source
	add_child(updater)
	_expect(await updater.check("0.0.0.1") and updater.download_size() == 0, title + ": danach fehlt nichts mehr")
	updater.queue_free()


func _check_result(title: String) -> void:
	for path: String in ["gross.bin", "gleich.bin", "leer.txt", "unter/neu.txt"]:
		_expect(FileAccess.file_exists(_base.path_join("spiel").path_join(path)) and _content(path) == _release(path), title + ": " + path)
	_expect(not FileAccess.file_exists(_base.path_join("spiel/unter/weg.txt")), title + ": entfallene Datei weg")
	_expect(_content("nlt.pck").get_string_from_utf8() == "bleibt", title + ": Originaldaten bleiben")


func _check_failures() -> void:
	# beschädigte Installation: die kaputten Stücke werden mitgeladen
	var updater := _fresh()
	var file := FileAccess.open(_base.path_join("spiel/gross.bin"), FileAccess.READ_WRITE)
	file.seek(2000000)
	file.store_string("kaputt")
	file.close()
	await updater.check("0.0.0.1")
	var expected := updater.download_size()
	_expect(await updater.prepare() and updater.total_bytes > expected and await updater.install(), "beschädigte Datei wird repariert")
	_check_result("beschädigt")
	updater.queue_free()
	# Installation ohne Liste ihrer Dateien (von Hand kopiert): Der Knopf bleibt, geladen wird alles
	updater = _fresh()
	DirAccess.remove_absolute(_base.path_join("spiel").path_join(Updater.FILE_LIST))
	_expect(Updater.possible(), "ohne Dateiliste: Update möglich")
	_expect(await updater.check("0.0.0.1") and await updater.prepare() and await updater.install(), "ohne Dateiliste: aktualisiert " + updater.error)
	for path: String in ["gross.bin", "gleich.bin", "leer.txt", "unter/neu.txt"]:
		_expect(_content(path) == _release(path), "ohne Dateiliste: " + path)
	_expect(_content("nlt.pck").get_string_from_utf8() == "bleibt" and FileAccess.file_exists(_base.path_join("spiel").path_join(Updater.FILE_LIST)),
		"ohne Dateiliste: Originaldaten bleiben, Liste angelegt")
	updater.queue_free()
	# Abbruch
	updater = _fresh()
	await updater.check("0.0.0.1")
	get_tree().create_timer(0.05).timeout.connect(func() -> void: updater.cancelled = true)
	_expect(not await updater.prepare() and updater.error.is_empty() and not DirAccess.dir_exists_absolute(_base.path_join("spiel/update_neu")),
		"Abbruch lässt nichts zurück")
	# gesperrte Datei: alles kommt zurück
	var before := _content("gross.bin")
	await updater.check("0.0.0.1")
	_expect(await updater.prepare(), "noch einmal geladen")
	var locked := FileAccess.open(_base.path_join("spiel/unter/weg.txt"), FileAccess.READ)
	_expect(not await updater.install() and not updater.error.is_empty(), "gesperrte Datei: Meldung")
	locked.close()
	_expect(_content("gross.bin") == before and FileAccess.file_exists(_base.path_join("spiel/unter/weg.txt")), "gesperrte Datei: alles wie vorher")
	# Fehler der Quelle
	updater.source = _base.path_join("gibtesnicht")
	_expect(not await updater.check("0.0.0.1") and not updater.error.is_empty(), "Quelle fehlt")
	updater.source = "http://127.0.0.1:9/"
	_expect(not await updater.check("0.0.0.1") and not updater.error.is_empty(), "keine Verbindung")
	updater.source = _base.path_join("release")
	var zip := FileAccess.open(_base.path_join("release/Probe-9.9.9.9.zip"), FileAccess.READ_WRITE)
	for at in range(0, zip.get_length(), 5000):
		zip.seek(at)
		zip.store_8(77)
	zip.close()
	await updater.check("0.0.0.1")
	_expect(not await updater.prepare() and not updater.error.is_empty() and _content("gross.bin") == before, "beschädigter Download wird erkannt")
	updater.queue_free()


## Hauptmenü mit Knopf und Fenster; Bilder screens/update_*.png (ohne --headless)
func _check_window() -> void:
	_fresh().queue_free()
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	var menu: GameMenu = main.get_node("GameMenu")
	Settings.auto_update = false
	Settings.auto_update_asked = false
	var before := Updater.requests_made
	menu.open_title()
	await get_tree().create_timer(0.5).timeout
	await _shot("ask")
	_expect(Updater.requests_made == before, "keine Verbindung vor der Antwort")
	var question: PopupQuestion = Ui.find_children("*", "PopupQuestion", true, false)[0]
	question.answered.emit(false)
	await get_tree().create_timer(0.5).timeout
	await _shot("manual")
	_expect(Settings.auto_update_asked and not Settings.auto_update, "Frage beantwortet")
	Ui.close_windows()
	await get_tree().create_timer(0.3).timeout
	await _shot("menu")
	menu.close()
	menu.open_title()   # auch bei jedem weiteren Hauptmenü nicht
	await get_tree().create_timer(1.0).timeout
	_expect(Updater.requests_made == before, "nach „Nein“ keine Verbindung")
	var window: UpdateWindow = menu.get_node("%UpdateWindow")
	window._updater.source = _base.path_join("release")
	menu.get_node("%UpdateButton").pressed.emit()
	await get_tree().create_timer(0.5).timeout
	_expect(Updater.requests_made > before, "erst der Knopf sucht")
	_expect(window.version() == "9.9.9.9" and window.get_node("%Now").visible, "Fenster bietet das Update an")
	window.get_node("%Changes").text = "[color=#ffcc73]0.9.1.9[/color]\n" + "• Beispiel für eine längere Änderung, die über mehr als eine Zeile läuft, damit man den Umbruch sieht.\n".repeat(9)
	await _shot("offer")
	window._busy = true
	window._updater.phase = Updater.Phase.DOWNLOADING
	window._updater.done_bytes = 7340032
	window._updater.total_bytes = 15728640
	window.get_node("%Now").hide()
	window.get_node("%Progress").show()
	await _shot("progress")
	window._busy = false
	window._updater.phase = Updater.Phase.IDLE
	window._updater.error = I18n.t(Updater.TEXT_NO_WRITE)
	window._show_error()
	await _shot("error")
	window.back()
	_expect(not window.visible and menu.get_node("%MainPanel").visible, "zurück im Menü")
	await _shot("menu_found")


func _shot(title: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://../screens/update_%s.png" % title)


func _content(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(_base.path_join("spiel").path_join(path))


func _release(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(_base.path_join("release/Probe-9.9.9.9").path_join(path))


func _expect(condition: bool, text: String) -> void:
	if not condition:
		errors += 1
		printerr("FEHLER: " + text)
