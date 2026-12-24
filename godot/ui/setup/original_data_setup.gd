class_name OriginalDataSetup
extends Control
## Bildschirm „Originaldaten einrichten“ (G18.11 c): erscheint statt des Titels, wenn `nlt.pck` fehlt (`Main`). Der
## Spieler nennt die Quellen - den Ordner des installierten Spiels, Ordner mit CD-Abbildern (`.bin/.cue`) oder ein
## Laufwerk mit eingelegter CD (die Audiospuren liest die Einrichtung dann sofort, damit die zweite CD danach
## eingelegt werden kann). „Einrichten“ startet das Hilfsprogramm (`tools/einrichtung.py`, ausgeliefert als
## `einrichtung/einrichtung.exe` neben dem Spiel), zeigt seinen Fortschritt und startet das Spiel danach neu.
##
## Ohne Originaldaten gibt es weder die Pixelschrift noch die Fenstergrafiken - der Bildschirm nutzt nur die eigene
## Schrift CelticTime aus `assets/eigen/fonts/` (gemeinfrei) und schlichte Kästen.

const FONT_PATH := "res://assets/eigen/fonts/CelticTime_ger.ttf"
## Schriftgrößen (CelticTime ist für 16 px gebaut, nur ganze Vielfache; 16 ist in Fenstergröße zu klein)
const TITLE_SIZE := 64
const TEXT_SIZE := 32
const SMALL_SIZE := 32
## Farben: Grund, Rahmen, Knöpfe und Mulden (Liste, Protokoll, Balken) im Holz- und Goldton
const BACK_COLOR := Color(0.05, 0.04, 0.035)
const FRAME_COLOR := Color(0.12, 0.095, 0.075)
const WELL_COLOR := Color(0.06, 0.05, 0.04)
const BUTTON_COLOR := Color(0.26, 0.19, 0.12)
const BORDER_COLOR := Color(0.6, 0.45, 0.22)
const BORDER_DARK := Color(0.3, 0.23, 0.14)
const GOLD := Color(0.949, 0.851, 0.149)
const PROGRESS_COLOR := Color(0.58, 0.42, 0.14)
const TEXT_COLOR := Color(0.92, 0.88, 0.8)

## Zeilen des Hilfsprogramms (`einrichtung.py`): SCHRITT, TEIL, LOG, FEHLT, ANDERS, FERTIG, FEHLER
const PREFIXES: PackedStringArray = ["SCHRITT", "TEIL", "LOG", "FEHLT", "ANDERS", "FERTIG", "FEHLER"]
## Anteil der fünf Schritte des Hilfsprogramms am Fortschrittsbalken (Prozent bis zum Ende des Schritts); die Pipeline
## (Schritt 3) braucht fast die ganze Zeit und rückt mit ihren eigenen Schritten (`TEIL i/n`) vor
const STEP_END: Array[float] = [0.0, 3.0, 8.0, 88.0, 99.0, 100.0]
## Farben: Hinweis zum Urheberrecht, Protokollzeilen der Pipeline
const WARNING_COLOR := Color(0.36, 0.035, 0.03)
const WARNING_BORDER := Color(0.85, 0.22, 0.15)
const LOG_COLOR := "#9a8f80"

var sources: PackedStringArray = []
var _log: RichTextLabel
var _list: ItemList
var _progress: ProgressBar
var _progress_text: Label
var _warning: Control
## Laufender Schritt des Hilfsprogramms (1–5, 0 = keiner)
var _step := 0
var _buttons: Array[Button] = []
var _dialog: FileDialog
var _drive_mode := false
## Laufendes Hilfsprogramm: Prozess, Protokolldatei (`--protokoll`) und wie weit sie gelesen ist
var _pid := -1
var _log_path := ""
var _log_read := 0
var _on_done: Callable


## Hinweis zum Urheberrecht, vor der Einrichtung (Nutzerwunsch 19.12.2026)
const TEXT_WARNING_TITLE := "Hinweis zum Urheberrecht"
const TEXT_WARNING := "„Das Schwarze Auge: Sternenschweif“ (Attic, 1994) ist kommerzielle Software – weder Freeware noch Abandonware. Das Spiel ist bis heute käuflich zu erwerben, die Rechte daran bestehen weiter.\n\nDieser Port enthält keine Originaldaten: keine Grafiken, keine Musik, keine Klänge. Ohne eine eigene, rechtmäßig erworbene Fassung von Sternenschweif ist er nicht spielbar.\n\nDer Port verwendet keinen Programmcode von Sternenschweif. Er ist ein funktionaler Nachbau, der die Daten aus deiner Installation liest.\n\nBitte gib die erzeugten Spieldaten nicht weiter."
const TEXT_WARNING_OK := "Verstanden"

## Einleitung (die Einrichtung erkennt die deutsche Fassung Sternenschweif und die englische Star Trail)
const TEXT_INTRO := "Dieses Spiel enthält keine Daten des Originals. Zeige ihm dein Sternenschweif: den Ordner des installierten Spiels (mit SCHWEIF.EXE) und die beiden CDs - als Abbilder (.bin/.cue) in einem Ordner oder eingelegt im Laufwerk. Lege eine CD ein und füge das Laufwerk hinzu, dann die zweite. Die Einrichtung prüft alle Dateien und baut daraus die Daten des Spiels (einige Minuten)."

func _ready() -> void:
	# Schrift in Fenstergröße statt in der hochskalierten Pixelauflösung des Spiels (das Spiel startet
	# nach der Einrichtung ohnehin neu)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	theme = _make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = BACK_COLOR
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(FRAME_COLOR, BORDER_COLOR, 3, 40))
	margin.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	frame.add_child(box)
	box.add_child(_title(I18n.t("Originaldaten einrichten")))
	box.add_child(_rule())
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.text = I18n.t(TEXT_INTRO)
	box.add_child(text)
	_list = ItemList.new()
	_list.custom_minimum_size.y = 120
	_list.add_theme_font_size_override("font_size", SMALL_SIZE)
	box.add_child(_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for entry: Array in [[I18n.t("Ordner hinzufügen …"), _add_folder], [I18n.t("CD-Laufwerk hinzufügen …"), _add_drive],
			[I18n.t("Einrichten"), _start], [I18n.t("Beenden"), get_tree().quit]]:
		var button := Button.new()
		button.text = entry[0]
		button.pressed.connect(entry[1])
		row.add_child(button)
		_buttons.append(button)
		if _buttons.size() == 2:
			# Abstand zwischen den Quellen und dem, was mit ihnen geschieht
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(gap)
	box.add_child(_rule())
	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 16)
	box.add_child(progress_row)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(320, 44)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.show_percentage = true
	progress_row.add_child(_progress)
	_progress_text = Label.new()
	_progress_text.custom_minimum_size.x = 560
	_progress_text.clip_text = true
	_progress_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	progress_row.add_child(_progress_text)
	var open_log := Button.new()
	open_log.text = I18n.t("Protokoll öffnen")
	open_log.tooltip_text = I18n.t("Die Protokolldatei der Einrichtung im Texteditor öffnen.")
	open_log.pressed.connect(func() -> void:
		if FileAccess.file_exists(_log_path):
			OS.shell_open(_log_path))
	progress_row.add_child(open_log)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", SMALL_SIZE)
	_log.add_theme_font_size_override("bold_font_size", SMALL_SIZE)
	_log.add_theme_stylebox_override("normal", _box(WELL_COLOR, BORDER_DARK, 2, 16))
	box.add_child(_log)
	_dialog = FileDialog.new()
	_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.dir_selected.connect(_on_dir_selected)
	add_child(_dialog)
	_update_buttons()
	_show_warning()


## Alles in CelticTime (Pixelschrift, nur ganze Vielfache von 16 px): Titel 64, alles andere 32;
## flache Kästen mit Rahmen im Holz- und Goldton des Spiels
func _make_theme() -> Theme:
	var result := Theme.new()
	result.default_font = load(FONT_PATH)
	result.default_font_size = TEXT_SIZE
	result.set_color("font_color", "Label", TEXT_COLOR)
	result.set_color("default_color", "RichTextLabel", TEXT_COLOR)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fill: Color = {"normal": BUTTON_COLOR, "hover": BUTTON_COLOR.lightened(0.15),
			"pressed": BUTTON_COLOR.darkened(0.3), "disabled": BUTTON_COLOR.darkened(0.45),
			"focus": Color(0, 0, 0, 0)}[state]
		var border: Color = GOLD if state in ["hover", "focus"] else (BORDER_DARK if state == "disabled" else BORDER_COLOR)
		var style := _box(fill, border, 2, 0)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		if state == "focus":
			style.draw_center = false
		result.set_stylebox(state, "Button", style)
	result.set_color("font_color", "Button", TEXT_COLOR)
	result.set_color("font_hover_color", "Button", GOLD)
	result.set_color("font_pressed_color", "Button", GOLD)
	result.set_color("font_focus_color", "Button", TEXT_COLOR)
	result.set_color("font_disabled_color", "Button", TEXT_COLOR.darkened(0.55))
	result.set_stylebox("panel", "ItemList", _box(WELL_COLOR, BORDER_DARK, 2, 12))
	result.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	result.set_color("font_color", "ItemList", TEXT_COLOR)
	result.set_stylebox("background", "ProgressBar", _box(WELL_COLOR, BORDER_DARK, 2, 0))
	result.set_stylebox("fill", "ProgressBar", _box(PROGRESS_COLOR, BORDER_COLOR, 2, 0))
	result.set_font_size("font_size", "ProgressBar", SMALL_SIZE)
	result.set_color("font_color", "ProgressBar", Color.WHITE)
	result.set_color("font_outline_color", "ProgressBar", Color.BLACK)
	result.set_constant("outline_size", "ProgressBar", 6)
	result.set_stylebox("panel", "TooltipPanel", _box(FRAME_COLOR, BORDER_COLOR, 2, 10))
	result.set_font_size("font_size", "TooltipLabel", SMALL_SIZE)
	return result


static func _box(fill: Color, border: Color, width: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_content_margin_all(padding)
	return style


func _title(text: String) -> Label:
	var title := Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	title.add_theme_color_override("font_color", GOLD)
	return title


## Dünne goldene Trennlinie
func _rule() -> Control:
	var line := ColorRect.new()
	line.color = BORDER_COLOR
	line.custom_minimum_size.y = 2
	return line


## Roter Hinweis zum Urheberrecht über dem Bildschirm; „Verstanden“ schließt ihn (er kommt bei jedem Start, solange die
## Originaldaten fehlen)
func _show_warning() -> void:
	_warning = ColorRect.new()
	(_warning as ColorRect).color = Color(0, 0, 0, 0.8)
	_warning.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_warning)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warning.add_child(center)
	var panel := PanelContainer.new()
	var style := _box(WARNING_COLOR, WARNING_BORDER, 4, 48)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 16
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	panel.add_child(box)
	var title := _title(I18n.t(TEXT_WARNING_TITLE))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(title)
	var line := _rule()
	line.color = WARNING_BORDER
	box.add_child(line)
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = minf(1200.0, get_viewport_rect().size.x - 200.0)
	text.text = I18n.t(TEXT_WARNING)
	text.add_theme_color_override("font_color", Color(1.0, 0.93, 0.88))
	box.add_child(text)
	var ok := Button.new()
	ok.text = I18n.t(TEXT_WARNING_OK)
	ok.custom_minimum_size.x = 240
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func() -> void:
		_warning.queue_free()
		_warning = null)
	box.add_child(ok)
	ok.grab_focus.call_deferred()


## Aufruf des Hilfsprogramms: ausgeliefert `einrichtung/einrichtung.exe` neben dem Spiel (bzw. ohne Programmdatei
## `python einrichtung/tools/einrichtung.py`, `tools/einrichtung_paket.py`), in der Entwicklung `python tools/einrichtung.py`
static func helper(args: PackedStringArray) -> PackedStringArray:
	var exe_dir := OS.get_executable_path().get_base_dir()
	var shipped := exe_dir.path_join("einrichtung/einrichtung.exe")
	if FileAccess.file_exists(shipped):
		return PackedStringArray([shipped]) + args
	var shipped_script := exe_dir.path_join("einrichtung/tools/einrichtung.py")
	if FileAccess.file_exists(shipped_script):
		return PackedStringArray(["python", shipped_script]) + args
	var script := ProjectSettings.globalize_path("res://").path_join("../tools/einrichtung.py").simplify_path()
	return PackedStringArray(["python", script]) + args


func _add_folder() -> void:
	_drive_mode = false
	_dialog.title = I18n.t("Ordner mit dem Spiel oder den CD-Abbildern")
	_dialog.popup_centered_ratio(0.6)


func _add_drive() -> void:
	_drive_mode = true
	_dialog.title = I18n.t("Laufwerk mit der eingelegten CD")
	_dialog.popup_centered_ratio(0.6)


func _on_dir_selected(dir: String) -> void:
	if not _drive_mode:
		_add_source(dir)
		return
	# Laufwerk: die Audiospuren jetzt lesen (die CD ist gleich wieder draußen), Ergebnis in den Benutzerordner
	var cache := ProjectSettings.globalize_path("user://einrichtung/cd")
	_run(helper(PackedStringArray(["--rippen", dir.left(2), "--ziel", cache])), func(code: int) -> void:
			if code == 0:
				_add_source(cache)
				_line(I18n.t("CD gelesen. Lege jetzt die andere CD ein und füge das Laufwerk noch einmal hinzu.")))


func _add_source(dir: String) -> void:
	if dir not in sources:
		sources.append(dir)
		_list.add_item(dir)
	_update_buttons()


func _start() -> void:
	_run(helper(sources), func(code: int) -> void:
		if code == 0:
			_line("[b]%s[/b] %s" % [I18n.t("Fertig."), I18n.t("Das Spiel startet neu.")])
			await get_tree().create_timer(1.5).timeout
			OS.set_restart_on_exit(true)
			get_tree().quit()
		elif code == 2:
			_line(I18n.t("Es fehlen Dateien (siehe oben). Füge weitere Ordner oder die andere CD hinzu."))
		else:
			_line(I18n.t("Die Einrichtung ist fehlgeschlagen. Hänge deiner Fehlermeldung bitte diese Datei an:") + " " + _log_path))


## Hilfsprogramm starten und seine Zeilen zeigen (es schreibt sie in eine Protokolldatei, die der Bildschirm alle
## 0,2 s weiterliest); `done(exitcode)` danach
func _run(command: PackedStringArray, done: Callable) -> void:
	_log_path = ProjectSettings.globalize_path("user://einrichtung/protokoll.txt")
	DirAccess.make_dir_recursive_absolute(_log_path.get_base_dir())
	if FileAccess.file_exists(_log_path):
		DirAccess.remove_absolute(_log_path)
	_log_read = 0
	_step = 0
	_set_progress(0.0, "")
	command = command + PackedStringArray(["--protokoll", _log_path])
	_line("> " + " ".join(command))
	_pid = OS.create_process(command[0], command.slice(1))
	if _pid <= 0:
		_line("[color=salmon]%s[/color]" % I18n.t("Das Hilfsprogramm lässt sich nicht starten."))
		return
	_on_done = done
	_set_busy(true)
	while OS.is_process_running(_pid):
		await get_tree().create_timer(0.2).timeout
		_read_log()
	_read_log()
	_set_busy(false)
	_on_done.call(OS.get_process_exit_code(_pid))


func _read_log() -> void:
	var file := FileAccess.open(_log_path, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	var lines := text.substr(_log_read).split("\n")
	# die letzte Zeile ist vielleicht noch nicht fertig geschrieben
	for i in lines.size() - 1:
		_show(lines[i])
		_log_read += lines[i].length() + 1


func _show(line: String) -> void:
	var kind := line.get_slice(" ", 0)
	var rest := line.substr(kind.length() + 1)
	match kind:
		"SCHRITT":
			_step = rest.get_slice("/", 0).to_int()
			_set_progress(STEP_END[clampi(_step - 1, 0, 5)], rest.substr(rest.find(" ") + 1))
			_line(rest)
		"TEIL":
			# Schritt der Pipeline i/n: innerhalb von Schritt 3
			var counts := rest.get_slice(" ", 0)
			var part := counts.get_slice("/", 0).to_float()
			var total := maxf(1.0, counts.get_slice("/", 1).to_float())
			var start := STEP_END[2]
			_set_progress(start + (STEP_END[3] - start) * (part - 1.0) / total, rest.substr(counts.length() + 1))
			_line("   " + rest)
		"LOG":
			_line("[color=%s]      %s[/color]" % [LOG_COLOR, rest.replace("[", "[lb]")])
		"FEHLT":
			_line("[color=salmon]%s[/color] " % I18n.t("fehlt:") + rest)
		"ANDERS":
			_line("[color=salmon]%s[/color] " % I18n.t("andere Fassung:") + rest)
		"FERTIG":
			if _step > 0:
				_set_progress(100.0, I18n.t("Fertig."))
			_line("[color=palegreen]%s[/color]" % rest)
		"FEHLER":
			_line("[color=salmon]%s[/color]" % rest)


func _set_progress(percent: float, text: String) -> void:
	_progress.value = percent
	_progress_text.text = text


func _line(text: String) -> void:
	_log.append_text(text + "\n")


func _set_busy(busy: bool) -> void:
	for button in _buttons.slice(0, 3):
		button.disabled = busy
	if not busy:
		_update_buttons()


func _update_buttons() -> void:
	_buttons[2].disabled = sources.is_empty()
