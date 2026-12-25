extends Node
## Einstieg des Spiels (`docs/GODOT_FAHRPLAN.md` 2.3). Meldet den `ModeSlot` beim
## `SceneRouter` an, haengt das Spielmenue (Esc, Laden/Speichern) ein und startet den Titel (G9.2:
## Titelbild, Hinweise, Studio, dann das Hauptmenue `GameMenu.open_title`).
##
## Ohne Titel, direkt in Kvirasim: wenn die Hauptszene nicht selbst die laufende Szene ist (Pruefszenen haengen
## sie ein) oder mit `-- --skip-title` (z. B. Screenshot-Laeufe).

## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var GAME_MENU: PackedScene:
	get:
		return load("res://ui/menus/GameMenu.tscn")
static var TITLE: PackedScene:
	get:
		return load("res://ui/title/TitleSequence.tscn")
const SKIP_TITLE := "--skip-title"
## Frage beim ersten Start (eigene Texte)
const TEXT_WINDOW_TITLE := "Sternenschweif – Neu erträumt"
const TEXT_WINDOW_QUESTION := "Wie soll das Spiel starten?\n\nDas lässt sich jederzeit in den Optionen (Seite „Bild“) ändern."
const TEXT_FULLSCREEN := "Vollbild"
const TEXT_WINDOWED := "Fenster"

@onready var _mode_slot: Node = $ModeSlot


func _ready() -> void:
	# Allererster Start (Nutzerwunsch 19.12.2026): Vollbild oder Fenster? Nur als laufende Hauptszene, nicht in Prüfungen
	if not Settings.window_mode_chosen and get_tree().current_scene == self and DisplayServer.get_name() != "headless" \
			and SKIP_TITLE not in OS.get_cmdline_user_args():
		await _ask_window_mode()
	if Updater.possible() and get_tree().current_scene == self:
		Updater.clean_up(get_tree())   # Reste des letzten Updates, im Hintergrund
	# Ohne Originaldaten (ausgeliefertes Spiel ohne `nlt.pck`, G18.11): nur der Bildschirm „Originaldaten einrichten“
	if not NltPack.available():
		add_child((load("res://ui/setup/OriginalDataSetup.tscn") as PackedScene).instantiate())
		return
	# Vorladen hinter dem Titelbild (G18.3); erst beim Start geladen, damit die Hauptszene nicht über alle
	# Spielklassen hinweg kompiliert werden muss (Ladezyklen)
	var milliseconds: float = load("res://core/startup.gd").warm_up()
	print_verbose("Startup.warm_up: %.0f ms" % milliseconds)
	var menu := GAME_MENU.instantiate()
	menu.name = "GameMenu"
	add_child(menu)
	# Wächter über das Spielende (G13.2); erst beim Start geladen wie oben
	var game_over: Node = load("res://ui/game_over/game_over.gd").new()
	game_over.name = "GameOver"
	add_child(game_over)
	SceneRouter.slot = _mode_slot
	if get_tree().current_scene == self:
		if DisplayServer.get_name() != "headless":   # nicht im Bot: dort laufen viele Spiele gleichzeitig
			add_child((load("res://combat/fight_preloader.gd") as GDScript).new())
		# Protokoll der vorgefertigten Helden (`helden.txt` im Benutzerordner); in Prüfszenen nicht
		load("res://characters/hero_report.gd").write()
	if get_tree().current_scene != self or SKIP_TITLE in OS.get_cmdline_user_args():
		# Ohne Titel (Prüfszenen, Screenshot-Läufe): mit der Startgruppe in Kvirasim. Sonst füllt sie nur „Neues Spiel“
		# (G18.4: HUD und Kampf füllen nichts mehr nebenbei)
		GameState.fill_demo_group()
		SceneRouter.change_mode(&"exploration")
		return
	_run_title(menu)


func _run_title(menu: GameMenu) -> void:
	menu.locked = true
	var title: TitleSequence = TITLE.instantiate()
	add_child(title)
	await title.play()
	title.queue_free()
	menu.open_title()


## Vollbild oder Fenster, einmal beim ersten Start: als Fenster des Betriebssystems, wo es das gibt (Windows, macOS),
## sonst als schlichter Godot-Dialog (ohne Originaldaten, also ohne die Pixelschrift)
func _ask_window_mode() -> void:
	var chosen := [-1]
	var question := tr(TEXT_WINDOW_QUESTION)
	var buttons := PackedStringArray([tr(TEXT_FULLSCREEN), tr(TEXT_WINDOWED)])
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG):
		DisplayServer.dialog_show(tr(TEXT_WINDOW_TITLE), question, buttons, func(index: int) -> void: chosen[0] = index)
	else:
		var dialog := ConfirmationDialog.new()
		dialog.title = tr(TEXT_WINDOW_TITLE)
		dialog.dialog_text = question
		dialog.ok_button_text = buttons[0]
		dialog.cancel_button_text = buttons[1]
		dialog.confirmed.connect(func() -> void: chosen[0] = 0)
		dialog.canceled.connect(func() -> void: chosen[0] = 1)
		add_child(dialog)
		dialog.popup_centered()
	while chosen[0] < 0:
		await get_tree().process_frame
	Settings.fullscreen = chosen[0] == 0
	Settings.window_mode_chosen = true
	Settings.save_settings()
	Settings.apply_display()
