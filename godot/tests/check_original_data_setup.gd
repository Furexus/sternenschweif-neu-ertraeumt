extends Node
## Bildschirm „Originaldaten einrichten“ (G18.11 c): Aufbau ohne Originaldaten (nur eigene Schriften), Quellen,
## Aufruf des Hilfsprogramms, Auswertung seiner Zeilen und ein echter Lauf von `einrichtung.py --nur-pruefen` über die
## Originaldaten dieses Rechners (falls vorhanden). Ohne --headless Bild nach screens/original_data_setup.png.
##
##     Godot --path godot res://tests/CheckOriginalDataSetup.tscn

const NEEDS_RENDERING := true
const OUTPUT_WARNING := "res://../screens/original_data_warning.png"
const OUTPUT := "res://../screens/original_data_setup.png"

var _errors := 0


func _ready() -> void:
	var setup: OriginalDataSetup = load("res://ui/setup/OriginalDataSetup.tscn").instantiate()
	add_child(setup)
	await _frames(3)
	_expect(setup.theme != null and setup.theme.default_font.resource_path.begins_with("res://assets/eigen/"),
		"eigene Schriften, nichts aus assets/nlt")
	_expect(setup._buttons.size() == 4 and setup._buttons[2].disabled, "vier Knöpfe, Einrichten ohne Quelle gesperrt")
	_expect(setup._warning != null and setup._warning.visible, "Hinweis zum Urheberrecht liegt über dem Bildschirm")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT_WARNING))
	var ok := setup._warning.find_children("*", "Button", true, false)
	_expect(ok.size() == 1, "Hinweis mit einem Knopf")
	if ok.size() == 1:
		(ok[0] as Button).pressed.emit()
	await _frames(2)
	_expect(setup._warning == null, "„Verstanden“ schließt den Hinweis")
	var helper := OriginalDataSetup.helper(PackedStringArray(["X:/Spiel"]))
	_expect(helper[-1] == "X:/Spiel" and (helper[0] == "python" and helper[1].ends_with("tools/einrichtung.py")),
		"Hilfsprogramm in der Entwicklung: python tools/einrichtung.py (%s)" % " ".join(helper))
	var repo := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	setup._add_source(repo.path_join("gamedata"))
	setup._add_source(repo.path_join("CD/iso"))
	setup._add_source(repo.path_join("CD/iso"))
	_expect(setup.sources.size() == 2 and not setup._buttons[2].disabled, "zwei Quellen (doppelt zählt einmal)")
	for line in ["SCHRITT 1/5 Originaldaten suchen und prüfen", "FEHLT gamedata/SCHWEIF.EXE", "FERTIG fertig"]:
		setup._show(line)
	var log_text := setup._log.get_parsed_text()
	_expect("fehlt: gamedata/SCHWEIF.EXE" in log_text and "Originaldaten suchen" in log_text, "Zeilen ausgewertet")
	setup._show("SCHRITT 3/5 Pipeline (einige Minuten)")
	setup._show("TEIL 11/42 Gegenstände und ihre Icons")
	_expect(setup._progress.value > 8.0 and setup._progress.value < 88.0 and "Gegenstände" in setup._progress_text.text,
		"Fortschritt in der Pipeline: %.0f %% (%s)" % [setup._progress.value, setup._progress_text.text])
	setup._show("LOG ok (3.2 s) [x]")
	_expect("ok (3.2 s) [x]" in setup._log.get_parsed_text(), "Protokollzeile der Pipeline gezeigt, Klammern bleiben")
	setup._show("FERTIG fertig")
	_expect(setup._progress.value == 100.0, "fertig: 100 %")
	# nur mit unseren Daten (CD-Abbilder in CD/iso); ein Arbeitsordner der GOG-Ausgabe hat die Musik als OGG
	if DirAccess.dir_exists_absolute(repo.path_join("gamedata")) and DirAccess.dir_exists_absolute(repo.path_join("CD/iso")):
		var codes := []
		setup._run(OriginalDataSetup.helper(setup.sources + PackedStringArray(["--nur-pruefen"])),
			func(code: int) -> void: codes.append(code))
		var waited := 0.0
		while codes.is_empty() and waited < 60.0:
			await get_tree().create_timer(0.2).timeout
			waited += 0.2
		_expect(codes == [0] and "alle 21 Dateien gefunden" in setup._log.get_parsed_text(),
			"einrichtung.py --nur-pruefen über gamedata und CD/iso: alle 21 Dateien (%s)" % [codes])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT))
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(condition: bool, text: String) -> void:
	print("%s %s" % ["ok    " if condition else "FEHLER", text])
	if not condition:
		_errors += 1
