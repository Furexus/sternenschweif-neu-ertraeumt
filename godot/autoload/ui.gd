extends CanvasLayer
## Autoload `Ui`: Fenster ueber allem, mit `await` (`docs/GODOT_FAHRPLAN.md` 2.2). Ersetzt
## Meldung, Ja/Nein-Frage, Auswahl und Zahleneingabe des Originals. Der Fensterstapel kommt
## mit G4.
##
##     await Ui.message("Text")                       # Klick schliesst
##     if await Ui.confirm("Wirklich?"): …             # Ja/Nein, Rechtsklick/Esc = Nein
##     var i := await Ui.choose("Welches?", ["A", "B"])  # Index, -1 = Abbruch
##     var n := await Ui.number("Wie viele?", 1, 30)     # Zahl, Ui.CANCELLED = Abbruch
##     var k := await Ui.split("Pfeile teilen", 12)     # an die Maus, Ui.CANCELLED = Abbruch
##     var v := await Ui.slider("Hunger", 0, 100, 40)    # Wert, Ui.CANCELLED = Abbruch
##     var r := await Ui.table("Gegenstand", ["Nr", "Name"], rows, icons)   # Debug-Tabelle
##     await Ui.flag_list()                             # Merkerliste (Debug)

## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var POPUP_QUESTION: PackedScene:
	get:
		return load("res://ui/common/PopupQuestion.tscn")
static var POPUP_LIST: PackedScene:
	get:
		return load("res://ui/common/PopupList.tscn")
static var POPUP_NUMBER: PackedScene:
	get:
		return load("res://ui/common/PopupNumber.tscn")
static var POPUP_SPLIT: PackedScene:
	get:
		return load("res://ui/common/PopupSplit.tscn")
static var DEBUG_TABLE: PackedScene:
	get:
		return load("res://ui/common/DebugTable.tscn")
static var EVENT_WINDOW: PackedScene:
	get:
		return load("res://ui/common/EventWindow.tscn")
static var DIALOG_TALK: PackedScene:
	get:
		return load("res://ui/dialog/DialogTalk.tscn")
static var DIARY_SCREEN: PackedScene:
	get:
		return load("res://ui/diary/DiaryScreen.tscn")
static var DICE_WINDOW: PackedScene:
	get:
		return load("res://combat/dice/DiceWindow.tscn")
## Bereich der 3D-Ansicht (`docs/formate/3D_UI.md`), in dessen Ecken Proben gewürfelt werden, und Abstand
## zum Rand
const VIEW_RECT := Rect2(0, 0, 460, 258)
const CORNER_MARGIN := 6
## Lage eines Würfelfensters bzw. Hinweises (Feld `dice_position` der Probenknoten)
const CORNERS: PackedStringArray = ["top_left", "top_right", "bottom_left", "bottom_right"]
const TEXT_CHECK_SUCCESS := "geschafft!"
const TEXT_CHECK_FAILURE := "nicht geschafft!"
## Farben des Hinweises (wie die Fenster des Originals)
const NOTICE_BACKGROUND := Color(0.25, 0.1, 0.03, 0.95)
const NOTICE_BORDER := Color(1, 0.8, 0.64)
## So lange bleiben Würfelfenster und Hinweis nach dem Ergebnis stehen
const CHECK_HOLD_SECONDS := 0.8
## Abstand der Würfelfenster, wenn mehrere Helden zugleich würfeln
const CHECKS_GAP := 2.0
static var DEBUG_FLAGS: PackedScene:
	get:
		return load("res://ui/common/DebugFlags.tscn")
static var POPUP_THEME: Theme:
	get:
		return load("res://ui/themes/popup_theme.tres")
## Feste Breite der Fenster und Innenrand (Rahmen) - der Text bricht darin um
## Rueckgabe von `number`, `slider` und `split` bei Rechtsklick/Esc (kleiner als jeder Wert)
const CANCELLED := -1000000
## Hinweis bei einer anderen Taste in Zwischensequenzen (`show_skip_hint`): Text, Standzeit, Ausblenden in Sekunden
const TEXT_SKIP_HINT := "Enter oder linker Mausklick spult vor"
const SKIP_HINT_SECONDS := 1.5
const SKIP_HINT_FADE := 1.0
## Vorgabe der nächsten Zahleneingabe (`number`), gilt einmal; `CANCELLED` = leeres Feld
var next_number_preset := CANCELLED
const WIDTH := 240
const MARGIN := 32
const SCREEN := Vector2(640, 360)
## Höchste Höhe einer Ja/Nein-Frage; darüber scrollt der Text (wie `PopupList.max_height`)
const QUESTION_MAX_HEIGHT := 300.0
## Rand des Popup-Fensters um ein Dokumentbild (Breite 2 × 16, Höhe 16 + 14)
const DOCUMENT_FRAME := Vector2(32, 30)
## Standbilder der Diskettenfassung für fehlende Videos (`tools/spielende_godot.py`)
const VIDEO_STILLS := "res://assets/nlt/video/stills/%s.png"
## Mindestzeit eines Standbilds ohne Klick
const STILL_MIN_SECONDS := 6.0

## Wie viele Fenster gerade offen sind
## Meta an Popups, die `dismiss_menus` schließen darf
const DISMISSABLE := &"dismissable"
var open_windows := 0
## Proben der Regeln sichtbar würfeln (`begin_shown_checks`): Tiefe, angemeldete Proben, gemeldete Würfe
var _shown_checks := 0
var _shown_source: CheckRules = null
var _pending_checks: Array = []
## Schwarzblende (`fade`), liegt unter den Fenstern
var _fade: ColorRect = null


## Rückfragen der Regeln (G18.10, S6): die aktive Umsetzung; Prüfläufe und ein Bot setzen eine eigene ein
var dialogs: Dialogs = Dialogs.new()
## Fenster der Ereignisse: gesetzt, bekommt jeder neue Ereignislauf diese statt einer neuen `EventUi` (Prüfläufe)
var event_ui_override: EventUi = null


## Bot und Zufallsläufe (G18.12): Videos, Zwischensequenzen und Blenden enden sofort
var skip_presentations := false


## Ist eine eigene Umsetzung der Rückfragen eingesetzt (Bot, Prüfläufe), beantwortet sie auch die Fenster, die Ui
## direkt öffnet (Gebäude, Menüs); die Standardumsetzung `Dialogs` zeigt dagegen genau diese Fenster
func _scripted() -> bool:
	return dialogs.get_script() != Dialogs


## Fenster für einen neuen Ereignislauf (`EventRunner`, Lager, Reise, Beute)
func event_ui() -> EventUi:
	return event_ui_override if event_ui_override != null else EventUi.new()


func _ready() -> void:
	layer = 100


## Solange ein Fenster wartet, gehoert die Tastatur ihm (`InputManager.Context.POPUP`)
func _window_opened() -> void:
	open_windows += 1
	InputManager.push_context(InputManager.Context.POPUP)


func _window_closed() -> void:
	open_windows -= 1
	InputManager.pop_context(InputManager.Context.POPUP)


## Ab jetzt jede Probe der Regeln (`CheckRules.checked`) sichtbar würfeln, z. B. solange die Gruppe in einem
## Gebäude ist (Feilschen, Zechen, Taschendieb, Musizieren …; im Original ohne Würfelfenster). Die Würfe
## sammeln sich und rollen vor dem nächsten Fenster (`flush_checks`), mehrere Helden zugleich nebeneinander.
## Ereignisse zeigen ihre Proben selbst. Paarweise mit `end_shown_checks`.
func begin_shown_checks() -> void:
	_shown_checks += 1
	if _shown_checks == 1:
		_shown_source = GameState.rules.checks
		_shown_source.checked.connect(_on_checked)


func end_shown_checks() -> void:
	_shown_checks = maxi(_shown_checks - 1, 0)
	if _shown_checks == 0 and _shown_source != null:
		_shown_source.checked.disconnect(_on_checked)
		_shown_source = null
		_pending_checks.clear()


func _on_checked(entry: Dictionary) -> void:
	_pending_checks.append({"title": entry.title, "values": entry.values,
		"success": _shown_source.succeeded(entry.result)})


## Gesammelte Proben würfeln (Optionen `Settings.check_dice`, `check_dice_sound`); die Fenster rufen das selbst. Eine
## Rückfrage des Spielmenüs würfelt sie nicht aus, sie warten auf das nächste Fenster des Spiels (F175)
func flush_checks() -> void:
	if _pending_checks.is_empty() or _menu_open:
		return
	var entries := _pending_checks.duplicate()
	_pending_checks.clear()
	if not Settings.check_dice:
		if Settings.check_dice_sound:
			Audio.play_sound(DiceWindow.ROLL_SOUND, 1.0, DiceWindow.ROLL_SOUND_GAP)
		return
	if entries.size() == 1:
		await check_roll(entries[0].title, 20, entries[0].values, entries[0].success, CORNERS[0], Settings.check_dice_sound)
	else:
		await check_rolls(entries, 20, CORNERS[0], Settings.check_dice_sound)


## Hinweis mit festem Zeilenumbruch, mittig; ein Klick schliesst ihn, mit `timeout` (Sekunden) auch die Zeit –
## ohne Angabe nach der Textdarstellung (`Settings.text_duration`, Zeilen des Hinweises).
func message(text: String, timeout := 0.0, dismissable := false) -> void:
	if _scripted():
		await dialogs.message(text, timeout)
		return
	await flush_checks()
	var popup: PopupList = POPUP_LIST.instantiate()
	if dismissable:
		popup.set_meta(DISMISSABLE, true)
	popup.theme = POPUP_THEME
	popup.min_width = WIDTH
	popup.max_width = WIDTH
	popup.centered = true
	add_child(popup)
	_window_opened()
	if timeout <= 0.0:
		var font := POPUP_THEME.default_font if POPUP_THEME.default_font != null else ThemeDB.fallback_font
		var size := POPUP_THEME.default_font_size if POPUP_THEME.default_font_size > 0 else 8
		var height := font.get_multiline_string_size(NltTexts.plain(text), HORIZONTAL_ALIGNMENT_LEFT, WIDTH - MARGIN,
			size).y
		timeout = Settings.text_duration(maxi(int(height / maxf(font.get_height(size), 1.0)), 1))
	if timeout > 0.0:
		# Nur schwach festhalten: Ist die Meldung vorher weggeklickt und freigegeben, meldete eine erfasste
		# Variable beim Ablauf „Lambda capture at index 0 was freed“
		var popup_ref: WeakRef = weakref(popup)
		get_tree().create_timer(timeout).timeout.connect(func() -> void:
			var open := popup_ref.get_ref() as PopupList
			if open != null and open.visible:
				open.chosen.emit(-1))
	await popup.choose(text, [])
	_window_closed()
	popup.queue_free()


## Ja/Nein-Frage mit festem Zeilenumbruch, mittig; liefert true bei Ja.
func confirm(text: String) -> bool:
	if _scripted():
		return await dialogs.confirm(text)
	await flush_checks()
	var popup: PopupQuestion = POPUP_QUESTION.instantiate()
	popup.theme = POPUP_THEME
	popup.modulate.a = 0.0   # unsichtbar, bis Größe und Lage stimmen (sonst einen Frame lang links oben)
	add_child(popup)
	_window_opened()
	var question: RichTextLabel = popup.get_node("%Question")
	question.text = NltTexts.bbcode(text)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size.x = WIDTH - MARGIN
	await get_tree().process_frame
	var height: float = (popup.get_node("Margin") as Control).get_combined_minimum_size().y
	if height > QUESTION_MAX_HEIGHT:
		# Sehr lange Fragen scrollen (Scrollbalken des Originals), Ja und Nein bleiben sichtbar (PT28)
		question.fit_content = false
		question.scroll_active = true
		question.custom_minimum_size.y = question.size.y - (height - QUESTION_MAX_HEIGHT)
		await get_tree().process_frame
		height = popup.get_node("Margin").get_combined_minimum_size().y
	popup.size = Vector2(WIDTH, height)
	popup.position = ((SCREEN - popup.size) / 2).round()
	popup.modulate.a = 1.0
	var yes := await popup.ask_text(text)
	_window_closed()
	popup.queue_free()
	return yes


## Ein Dokument als Bild in originaler Pixelgröße, mittig im Standard-Popup-Fenster; ein Klick oder
## eine Taste schließt es
func document(image: Texture2D) -> void:
	var catcher := Control.new()   # fängt Klick und Taste auf dem ganzen Bildschirm
	catcher.size = SCREEN
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.focus_mode = Control.FOCUS_ALL
	var frame := NinePatchRect.new()
	frame.texture = load("res://assets/nlt/ui/popup/popup_frame.png")
	frame.patch_margin_left = 32
	frame.patch_margin_top = 16
	frame.patch_margin_right = 32
	frame.patch_margin_bottom = 12
	frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = image.get_size() + DOCUMENT_FRAME
	frame.position = ((SCREEN - frame.size) / 2).round()
	var picture := TextureRect.new()
	picture.texture = image
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(DOCUMENT_FRAME.x / 2, 16)
	frame.add_child(picture)
	catcher.add_child(frame)
	add_child(catcher)
	_window_opened()
	catcher.grab_focus()
	var closed := [false]
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton or event is InputEventKey) and event.pressed:
			closed[0] = true)
	while not closed[0]:
		await get_tree().process_frame
	_window_closed()
	catcher.queue_free()


## Auswahl aus `options` (Texte) unter dem Titel `title`, mittig; liefert den Index, -1 bei
## Rechtsklick/Esc. `tooltips`: Index → Hinweis beim Überfahren (etwa warum ein Eintrag gesperrt ist). `at`: als
## Kontextmenü mit der linken oberen Ecke an diesem Punkt (z. B. der Maus) und so schmal wie die Einträge, statt mittig.
func choose(title: String, options: Array, disabled: Array = [], tooltips: Dictionary = {},
		at := Vector2(-1, -1)) -> int:
	if _scripted():
		return await dialogs.choose(title, options, disabled)
	await flush_checks()
	var popup: PopupList = POPUP_LIST.instantiate()
	popup.theme = POPUP_THEME
	popup.min_width = WIDTH
	popup.max_width = WIDTH
	popup.centered = true
	if at.x >= 0.0:
		popup.min_width = 0.0
		popup.centered = false
		popup.position = at
	# Menüs ohne Überschrift (Kontextmenüs, Logo-Menü) schließt ein Wechsel ins Inventar (`dismiss_menus`)
	if title.is_empty():
		popup.set_meta(DISMISSABLE, true)
	add_child(popup)
	_window_opened()
	var entries: Array = []
	for i in options.size():
		entries.append({"text": options[i], "disabled": i in disabled, "tooltip": tooltips.get(i, "")})
	var index := await popup.choose(title, entries)
	_window_closed()
	popup.queue_free()
	return index


## Fenster mit Kippschaltern (`PopupToggles`), mittig; `entries` und Ergebnis wie dort, leer = abgebrochen
func toggles(title: String, entries: Array, start_text: String) -> Dictionary:
	if _scripted():
		var all := {}
		if await dialogs.confirm(title):
			for entry: Dictionary in entries:
				all[entry.key] = true
		return all
	await flush_checks()
	var popup: PopupToggles = load("res://ui/common/PopupToggles.tscn").instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var place := func() -> void: popup.position = ((SCREEN - popup.size) / 2).round()
	popup.resized.connect(place)
	place.call()
	var answer := await popup.ask(title, entries, start_text)
	_window_closed()
	popup.queue_free()
	return answer


## Zahleneingabe von `minimum` bis `maximum`, mittig; liefert die Zahl, `CANCELLED` bei
## Rechtsklick/Esc.
func number(question: String, minimum: int, maximum: int) -> int:
	var preset := next_number_preset
	next_number_preset = CANCELLED
	if _scripted():
		return await dialogs.number(question, minimum, maximum)
	var popup: PopupNumber = POPUP_NUMBER.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var label: RichTextLabel = popup.get_node("%Question")
	label.text = NltTexts.bbcode(question)
	label.custom_minimum_size.x = WIDTH - MARGIN
	await get_tree().process_frame
	popup.size = Vector2(WIDTH, popup.get_node("Margin").get_combined_minimum_size().y)
	popup.position = ((SCREEN - popup.size) / 2).round()
	var value := await popup.ask(question, minimum, maximum, preset)
	_window_closed()
	popup.queue_free()
	return value


## Stapel von `total` Stueck teilen (Schieberegler, beide Teile einstellbar), mittig; liefert die
## Stueckzahl fuer die Maus (1 bis total - 1), `CANCELLED` bei Rechtsklick/Esc.
func split(title: String, total: int) -> int:
	var popup: PopupSplit = POPUP_SPLIT.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var label: RichTextLabel = popup.get_node("%Title")
	label.text = NltTexts.bbcode(title)
	label.custom_minimum_size.x = WIDTH - MARGIN
	await get_tree().process_frame
	popup.size = Vector2(WIDTH, popup.get_node("Margin").get_combined_minimum_size().y)
	popup.position = ((SCREEN - popup.size) / 2).round()
	var taken := await popup.ask(title, total)
	_window_closed()
	popup.queue_free()
	return taken


## `total` Punkte mit dem Schieberegler auf zwei benannte Teile verteilen (PT49: LE/AE beim Aufstieg), mittig; liefert
## den linken Teil (0 bis total), `CANCELLED` bei Rechtsklick/Esc. Eine Umsetzung der Rückfragen (Bot) bekommt die
## Zahlenfrage nach dem linken Teil.
func distribute(title: String, total: int, left_name: String, right_name: String, left: int) -> int:
	if _scripted():
		return await dialogs.number(title, 0, total)
	var popup: PopupSplit = POPUP_SPLIT.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var label: RichTextLabel = popup.get_node("%Title")
	label.text = NltTexts.bbcode(title)
	label.custom_minimum_size.x = WIDTH - MARGIN
	await get_tree().process_frame
	popup.size = Vector2(WIDTH, popup.get_node("Margin").get_combined_minimum_size().y)
	popup.position = ((SCREEN - popup.size) / 2).round()
	var result := await popup.ask_parts(title, total, left_name, right_name, left)
	_window_closed()
	popup.queue_free()
	return result


## Einen Wert von `minimum` bis `maximum` mit Schieberegler und Zahlenfeld einstellen (Debug-
## Konsole), mittig; liefert den Wert, `CANCELLED` bei Rechtsklick/Esc.
func slider(title: String, minimum: int, maximum: int, value: int) -> int:
	var popup: PopupSplit = POPUP_SPLIT.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var label: RichTextLabel = popup.get_node("%Title")
	label.text = NltTexts.bbcode(title)
	label.custom_minimum_size.x = WIDTH - MARGIN
	await get_tree().process_frame
	popup.size = Vector2(WIDTH, popup.get_node("Margin").get_combined_minimum_size().y)
	popup.position = ((SCREEN - popup.size) / 2).round()
	var result := await popup.ask_value(title, minimum, maximum, value)
	_window_closed()
	popup.queue_free()
	return result


## Ereignisfenster (`EventWindow`, Regeln des Originals): Titel, Text, Bild des Textknotens `image`
## (`EventImage`) und Antworten [{"text", "disabled", "tooltip"}]; liefert den Index der Antwort, −1
## ohne Antworten bzw. bei Abbruch (`cancelable`). Mit `input_length` > 0 eine Texteingabe darunter:
## liefert den Text, null bei Abbruch.
func event_window(title: String, text: String, image: Dictionary = {}, options: Array = [],
		cancelable := false, input_length := 0) -> Variant:
	await flush_checks()
	var popup: EventWindow = EVENT_WINDOW.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	var result: Variant = await popup.show_event(title, text, image, options, cancelable, input_length)
	_window_closed()
	popup.queue_free()
	return result


## Musik des Tagebuchs (DIARY) und des Gesprächsfensters (XDIALOG)
const DIARY_MUSIC := 47
const DIALOG_MUSIC := 9


## Das Tagebuch (G6.7, `DiaryScreen`) aufschlagen und warten, bis es geschlossen wird
func diary() -> void:
	await flush_checks()
	var screen: DiaryScreen = DIARY_SCREEN.instantiate()
	add_child(screen)
	_window_opened()
	# Musik 47 (DIARY) wie im Original, danach wieder das vorige Stück
	Music.push(MusicTrack.by_id(DIARY_MUSIC))
	await screen.open()
	await screen.closed
	Music.pop()
	_window_closed()
	screen.queue_free()


## Szene eines Ereignisses mit großem Bild öffnen (`EventScene`); null, wenn es die Animation nicht gibt
func open_event_scene(bob_file: String) -> EventScene:
	if skip_presentations:
		return null
	await flush_checks()
	var scene := EventScene.new()
	add_child(scene)
	_window_opened()
	if await scene.open(bob_file):
		return scene
	close_event_scene(scene)
	return null


func close_event_scene(scene: EventScene) -> void:
	_window_closed()
	Audio.stop_speech()
	scene.queue_free()


## Gesprächsfenster öffnen (`DialogRunner`, G6.6); es bleibt offen, bis `close_dialog_talk` es schließt
func open_dialog_talk() -> DialogTalk:
	await flush_checks()
	var talk: DialogTalk = DIALOG_TALK.instantiate()
	add_child(talk)
	_window_opened()
	# Musik 9 (XDIALOG) wie im Original, bis das Gespräch endet
	Music.push(MusicTrack.by_id(DIALOG_MUSIC))
	return talk


## Beim Laden eines Spielstands (29.11.2026): alle offenen Fenster schließen (Ereignis, Meldung, Liste, Gespräch,
## Würfel); ein fortgesetztes Ereignis bzw. Gespräch öffnet seine Fenster neu. Die Eingabe gehört danach wieder dem Modus
func close_windows() -> void:
	for child in get_children():
		if child is DialogTalk:
			close_dialog_talk(child)
		elif child is EventWindow or child is EventScene or child is PopupList or child is DiceWindow:
			child.queue_free()
	open_windows = 0
	InputManager.clear_layers()


## Solange das Spielmenü offen ist, sind die Fenster darunter (Ereignis, Gespräch, Liste …) nicht zu sehen: Sie lägen sonst
## über dem Menü und fingen seine Klicks (F106)
var _hidden_windows: Array[Node] = []
## Solange das Spielmenü offen ist, beginnen keine Proben, und eine laufende gibt den Ablauf erst danach frei (F175)
var _menu_open := false
signal _menu_closed


func _wait_for_menu() -> void:
	while _menu_open:
		await _menu_closed


func hide_windows() -> void:
	_menu_open = true
	for child in get_children():
		if child != _fade and (child is CanvasItem or child is CanvasLayer) and child.get(&"visible"):
			child.set(&"visible", false)
			_hidden_windows.append(child)


## Hat das Spielmenü selbst ein Fenster geöffnet (Rückfrage, Meldung, Voraussetzungen)? Die ausgeblendeten Fenster
## darunter, z. B. ein wartendes Ereignis, zählen nicht (F173)
func window_above_menu() -> bool:
	return open_windows > 0 and get_children().any(func(child: Node) -> bool:
		return child != _fade and child.get(&"visible") == true and not child.is_queued_for_deletion() \
			and not InputManager.under_menu(child))


func show_windows() -> void:
	for child: Variant in _hidden_windows:
		if is_instance_valid(child) and not (child as Node).is_queued_for_deletion():
			(child as Node).set(&"visible", true)
	_hidden_windows.clear()
	_menu_open = false
	_menu_closed.emit()


## Kontextmenüs und reine Hinweise (`DISMISSABLE`) ohne Wahl schließen, z. B. wenn der Spieler ins Inventar wechselt
## (Playtest PT9: das Menü der Zeitanzeige blieb sonst über dem Inventar stehen)
func dismiss_menus() -> void:
	for child in get_children():
		if child is PopupList and child.has_meta(DISMISSABLE) and not child.is_queued_for_deletion():
			(child as PopupList).chosen.emit(-1)


## Alle offenen Rückfragen, Auswahlen und Meldungen ohne Antwort schließen (Fenster, das sie gestellt hat, geht zu;
## Playtest PT10: Textfenster des Inventars blieben nach dem Schließen stehen)
func dismiss_popups() -> void:
	for child in get_children():
		if child.is_queued_for_deletion():
			continue
		if child is PopupList:
			(child as PopupList).chosen.emit(-1)
		elif child is PopupQuestion:
			(child as PopupQuestion).answered.emit(false)
		elif child is PopupNumber:
			(child as PopupNumber).answered.emit(CANCELLED)


func close_dialog_talk(talk: DialogTalk) -> void:
	if not is_instance_valid(talk) or talk.is_queued_for_deletion():
		return
	talk.visible = false
	Music.pop()
	_window_closed()
	talk.queue_free()


## Probe sichtbar würfeln (Ereignisse, `EventUi.show_check`): Würfelfenster wie im Kampf in einer Ecke der
## 3D-Ansicht (`corner`, `CORNERS`), Titel, die gewürfelten Augen, danach „geschafft!“ bzw. „nicht
## geschafft!“
func check_roll(title: String, sides: int, values: Array[int], success: bool, corner: String, sound := true) -> void:
	await _wait_for_menu()
	var window: DiceWindow = DICE_WINDOW.instantiate()
	add_child(window)
	window.roll_sound = sound
	window.open(title, true)
	window._resize(values.size())
	window.position = _corner_position(window.size, corner)
	await window.roll(sides, values)
	await window.show_result(I18n.t(TEXT_CHECK_SUCCESS) if success else I18n.t(TEXT_CHECK_FAILURE), DiceWindow.check_style(success))
	await get_tree().create_timer(CHECK_HOLD_SECONDS).timeout
	await _wait_for_menu()
	if is_instance_valid(window):   # beim Laden schon geschlossen
		window.queue_free()


## Mehrere Proben zugleich (`EventUi.show_checks`): je Eintrag {"title", "values", "success"} ein Würfelfenster,
## alle würfeln gleichzeitig; von der Ecke aus nebeneinander und untereinander. Die Fenster werden so klein
## gebaut, dass alle in die 3D-Ansicht passen (die Schrift bleibt in Originalgröße).
func check_rolls(entries: Array, sides: int, corner: String, sound := true) -> void:
	await _wait_for_menu()
	var windows: Array[DiceWindow] = []
	for i in entries.size():
		var window: DiceWindow = DICE_WINDOW.instantiate()
		add_child(window)
		window.roll_sound = sound and i == 0
		window.open(entries[i].title, true)
		window._resize(entries[i].values.size())
		windows.append(window)
	# Raster mit der größten Kantenlänge (höchstens die des Fensters), bei der alle Fenster hineinpassen
	var room := VIEW_RECT.size - Vector2(2 * CORNER_MARGIN, 2 * CORNER_MARGIN)
	var largest := 0.0
	for window in windows:
		largest = maxf(largest, window.size.x)
	var columns := windows.size()
	var edge := 0.0
	for rows in range(1, windows.size() + 1):
		var cols := ceili(float(windows.size()) / rows)
		var fit := floorf(minf(largest, minf((room.x - (cols - 1) * CHECKS_GAP) / cols,
			(room.y - (rows - 1) * CHECKS_GAP) / rows)))
		if fit > edge:
			edge = fit
			columns = cols
	for i in windows.size():
		windows[i].single_size = mini(windows[i].single_size, int(edge))
		windows[i].multi_size = mini(windows[i].multi_size, int(edge))
		windows[i]._resize(entries[i].values.size())
	var cell := Vector2(edge, edge) + Vector2(CHECKS_GAP, CHECKS_GAP)
	var origin := _corner_position(Vector2(edge, edge), corner)
	var step := Vector2(-cell.x if corner.ends_with("right") else cell.x, -cell.y if corner.begins_with("bottom") else cell.y)
	for i in windows.size():
		@warning_ignore("integer_division")
		windows[i].position = (origin + Vector2(i % columns, i / columns) * step).round()
	for i in windows.size():
		if i < windows.size() - 1:
			windows[i].roll(sides, entries[i].values)
		else:
			await windows[i].roll(sides, entries[i].values)
	for i in windows.size():
		if i < windows.size() - 1:
			windows[i].show_result(I18n.t(TEXT_CHECK_SUCCESS) if entries[i].success else I18n.t(TEXT_CHECK_FAILURE),
				DiceWindow.check_style(entries[i].success))
		else:
			await windows[i].show_result(I18n.t(TEXT_CHECK_SUCCESS) if entries[i].success else I18n.t(TEXT_CHECK_FAILURE),
				DiceWindow.check_style(entries[i].success))
	await get_tree().create_timer(CHECK_HOLD_SECONDS).timeout
	await _wait_for_menu()
	for window: Variant in windows:
		if is_instance_valid(window):
			(window as DiceWindow).queue_free()


## Kurzer Hinweis in einer Ecke der 3D-Ansicht (z. B. „Verdeckte Probe“), blendet sich wieder aus
func corner_notice(text: String, corner: String) -> void:
	var label := Label.new()
	label.theme = POPUP_THEME
	label.text = text
	var panel := PanelContainer.new()
	panel.theme = POPUP_THEME
	var style := StyleBoxFlat.new()
	style.bg_color = NOTICE_BACKGROUND
	style.border_color = NOTICE_BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(3)
	panel.add_theme_stylebox_override(&"panel", style)
	panel.add_child(label)
	add_child(panel)
	await get_tree().process_frame
	panel.position = _corner_position(panel.size, corner)
	var tween := create_tween()
	tween.tween_interval(CHECK_HOLD_SECONDS)
	tween.tween_property(panel, "modulate:a", 0.0, 0.3)
	await tween.finished
	panel.queue_free()


func _corner_position(window_size: Vector2, corner: String) -> Vector2:
	var right := corner.ends_with("right")
	var bottom := corner.begins_with("bottom")
	return Vector2(VIEW_RECT.end.x - CORNER_MARGIN - window_size.x if right else VIEW_RECT.position.x + CORNER_MARGIN,
		VIEW_RECT.end.y - CORNER_MARGIN - window_size.y if bottom else VIEW_RECT.position.y + CORNER_MARGIN).round()


## Auswahltabelle mit Spalten und Bildern (Debug-Konsole), fast bildschirmgross, mit Filterfeld
## (`filter`: Anfangstext); liefert den Zeilenindex, -1 bei Rechtsklick/Esc.
func table(title: String, columns: PackedStringArray, rows: Array, icons: Array = [], filter := "") -> int:
	var popup: DebugTable = DEBUG_TABLE.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	popup.position = ((SCREEN - popup.size) / 2).round()
	var index := await popup.choose(title, columns, rows, icons, 1, filter)
	_window_closed()
	popup.queue_free()
	return index


## Merkerliste (Debug-Konsole, `DebugFlags`): alle Merker mit ihren Werten in `GameState.world`,
## filterbar und umschaltbar; kehrt zurück, wenn das Fenster geschlossen wird.
func flag_list(search := "") -> void:
	var popup: DebugFlags = DEBUG_FLAGS.instantiate()
	popup.theme = POPUP_THEME
	add_child(popup)
	_window_opened()
	popup.position = ((SCREEN - popup.size) / 2).round()
	await popup.open(Database.flags(), GameState.world, search)
	_window_closed()
	popup.queue_free()


## Ein Video bildfüllend abspielen (`path`: .ogv), mit Sprachproben `speech` (CD-Fassung) und Untertitel `subtitle`
## (Option „Sprache als Text“). Ein Klick oder eine Taste beendet es; liefert true, wenn mit Esc oder Rechtsklick
## abgebrochen wurde (z. B. das ganze Intro überspringen). Fehlt das Video, zeigt es stattdessen das Standbild der
## Diskettenfassung, falls es eins gibt (`VIDEO_STILLS`, z. B. OUTRO01 → OUTRO1.AIF), mit dem Untertitel als Text
## (dort immer, wie im Original), bis zum Klick bzw. nach der Textdarstellung.
## `cues`: Sätze zu festen Zeiten ({"at": Sekunden, "speech": Probe oder −1, "text"}); ihr Text steht unabhängig von der
## Option im Bild, und das letzte Bild bleibt stehen, bis der letzte Satz verklungen bzw. gelesen ist.
func video(path: String, speech: Array = [], subtitle := "", cues: Array = []) -> bool:
	if skip_presentations:
		return false
	if not ResourceLoader.exists(path):
		var still := VIDEO_STILLS % path.get_file().get_basename()
		if ResourceLoader.exists(still):
			return await _still(load(still), subtitle)
		push_warning("Ui.video: %s fehlt (python tools/video_godot.py)" % path)
		return false
	var screen := ColorRect.new()
	screen.color = Color.BLACK
	screen.size = SCREEN
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.focus_mode = Control.FOCUS_ALL
	# Bildfüllend im Seitenverhältnis 320 × 200 bzw. in Originalgröße (`Settings.native_animation_size`): Pixel 1:1, mittig
	var frame: Container = CenterContainer.new()
	if not Settings.native_animation_size:
		var aspect := AspectRatioContainer.new()
		aspect.ratio = 640.0 / 400.0
		frame = aspect
	frame.size = SCREEN
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var player := VideoStreamPlayer.new()
	player.stream = load(path)
	player.expand = not Settings.native_animation_size
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(player)
	screen.add_child(frame)
	if not subtitle.is_empty() and Settings.subtitles:
		screen.add_child(_subtitle_label(subtitle))
	# Unter dem Bild: die Videos haben oben und unten schwarze Balken
	var cue_label := _subtitle_label("")
	cue_label.position.y = SCREEN.y - CUE_HEIGHT
	cue_label.size.y = CUE_HEIGHT
	cue_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cue_label.add_theme_color_override(&"font_color", EventScene.TEXT_COLOR)
	screen.add_child(cue_label)
	add_child(screen)
	_window_opened()
	screen.grab_focus()
	var stop := [false, false]   # beendet, abgebrochen
	screen.gui_input.connect(func(event: InputEvent) -> void:
		var skip := skip_of(event)
		if skip == Skip.NEXT or skip == Skip.CANCEL:
			stop[0] = true
			stop[1] = skip == Skip.CANCEL
		elif skip == Skip.HINT:
			show_skip_hint(screen))
	player.play()
	var voices := speech.duplicate()
	var voice: AudioStreamPlayer = null
	var waiting_cues := cues.duplicate()
	var reading := 0.0
	while (player.is_playing() or reading > 0.0 or not waiting_cues.is_empty()) and not stop[0]:
		reading -= get_process_delta_time()
		if not waiting_cues.is_empty() and (player.stream_position >= waiting_cues[0].at or not player.is_playing()):
			var cue: Dictionary = waiting_cues.pop_front()
			cue_label.text = str(cue.text).replace("\r", " ").replace("\n", " ")
			var length := Audio.speech_length(int(cue.speech), true)
			reading = length if length > 0.0 else str(cue.text).length() * CUE_SECONDS_PER_CHAR
			if length > 0.0 and not Settings.muted:
				voice = Audio.play_speech(int(cue.speech), true)
		if (voice == null or not voice.playing) and not voices.is_empty() and not Settings.muted:
			voice = Audio.play_speech(int(voices.pop_front()), true)
		await get_tree().process_frame
	player.stop()
	if voice != null and stop[0]:
		voice.stop()
	_window_closed()
	screen.queue_free()
	return stop[1]


## Standbild statt Video (Diskettenfassung): Bild mittig und skaliert, Text unten
func _still(texture: Texture2D, text: String) -> bool:
	var screen := ColorRect.new()
	screen.color = Color.BLACK
	screen.size = SCREEN
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.focus_mode = Control.FOCUS_ALL
	var picture := TextureRect.new()
	picture.texture = texture
	picture.size = SCREEN
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if Settings.native_animation_size \
		else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(picture)
	if not text.is_empty():
		screen.add_child(_subtitle_label(text))
	add_child(screen)
	_window_opened()
	screen.grab_focus()
	var stop := [false, false]
	screen.gui_input.connect(func(event: InputEvent) -> void:
		var skip := skip_of(event)
		if skip == Skip.NEXT or skip == Skip.CANCEL:
			stop[0] = true
			stop[1] = skip == Skip.CANCEL
		elif skip == Skip.HINT:
			show_skip_hint(screen))
	var seconds := maxf(STILL_MIN_SECONDS, Settings.text_duration(maxi(1, ceili(text.length() / 60.0))))
	if Settings.text_speed == Settings.Speed.CLICK:
		seconds = INF
	var left := seconds
	while left > 0.0 and not stop[0]:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_window_closed()
	screen.queue_free()
	return stop[1]


## Schwarzer Balken unter dem Bild eines Videos (28 von 200 Zeilen)
const CUE_HEIGHT := 50.0
## Lesezeit eines Satzes zum Video ohne Sprachprobe
const CUE_SECONDS_PER_CHAR := 0.06


func _subtitle_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme = POPUP_THEME
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(MARGIN, SCREEN.y - 64)
	label.size = Vector2(SCREEN.x - 2 * MARGIN, 60)
	label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	return label


## Esc oder Rechtsklick: ganze Folge abbrechen
static func _is_cancel(event: InputEvent) -> bool:
	return event is InputEventKey and event.keycode == KEY_ESCAPE \
		or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT


## Was eine Eingabe in Zwischensequenzen, Videos und Standbildern bewirkt (Playtest PT17): Nur ein linker Mausklick und
## Enter spulen vor, Esc und Rechtsklick brechen die ganze Folge ab; jede andere Taste zeigt nur den Hinweis
## (`show_skip_hint`), damit ein versehentlicher Tastendruck nichts überspringt
enum Skip { NONE, HINT, NEXT, CANCEL }


static func skip_of(event: InputEvent) -> Skip:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return Skip.NEXT
			MOUSE_BUTTON_RIGHT:
				return Skip.CANCEL
		return Skip.NONE
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				return Skip.NEXT
			KEY_ESCAPE:
				return Skip.CANCEL
		return Skip.HINT
	return Skip.NONE


## Hinweis oben links, wie man vorspult; blendet aus (Deckkraft auf 0). Ein Hinweis je Bildschirm, erneut gezeigt
## beginnt er wieder voll
func show_skip_hint(on: Control) -> void:
	var label: Label = on.get_node_or_null(^"SkipHint")
	if label == null:
		label = Label.new()
		label.name = "SkipHint"
		label.theme = POPUP_THEME
		label.text = I18n.t(TEXT_SKIP_HINT)
		label.position = Vector2(CORNER_MARGIN, CORNER_MARGIN)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override(&"font_shadow_color", Color.BLACK)
		on.add_child(label)
	label.modulate.a = 1.0
	var tween: Tween = label.get_meta(&"fade") if label.has_meta(&"fade") else null
	if tween != null and tween.is_valid():
		tween.kill()
	tween = label.create_tween()
	tween.tween_interval(SKIP_HINT_SECONDS)
	tween.tween_property(label, ^"modulate:a", 0.0, SKIP_HINT_FADE)
	label.set_meta(&"fade", tween)


## Zwischensequenz `sequence` (Variante `variant`) bildschirmfüllend abspielen (`CutscenePlayer`); kehrt am Ende zurück.
## Fehlt der Export, sofort (Hinweis im Log; `tools/zwischensequenzen_godot.py`).
func cutscene(sequence: String, variant := 0) -> void:
	if skip_presentations:
		return
	if not CutscenePlayer.exists(sequence):
		push_warning("Ui.cutscene: %s fehlt (python tools/zwischensequenzen_godot.py)" % sequence)
		return
	var player := CutscenePlayer.new()
	add_child(player)
	_window_opened()
	await player.play(sequence, variant)
	_window_closed()
	player.queue_free()


## `seconds` lang nichts tun, damit ein Bild stehen bleibt; Klick, Enter oder Esc beendet es
func hold(seconds: float) -> void:
	if skip_presentations:
		return
	var screen := Control.new()
	screen.size = SCREEN
	screen.focus_mode = Control.FOCUS_ALL
	add_child(screen)
	_window_opened()
	screen.grab_focus()
	var stop := [false]
	screen.gui_input.connect(func(event: InputEvent) -> void:
		screen.accept_event()
		stop[0] = stop[0] or skip_of(event) in [Skip.NEXT, Skip.CANCEL])
	var left := seconds
	while left > 0.0 and not stop[0]:
		await get_tree().process_frame
		left -= get_process_delta_time()
	_window_closed()
	screen.queue_free()


## Vergrößerung einer Animation mitten im Bild
const ACE_SCALE := 2.0


## Die ACE-Animation `animation` einmal mitten über dem Bildschirm abspielen (Destructibo: ENTZAUB); ein Klick oder eine
## Taste beendet sie. In Prüfszenen ohne Zeit (`EquipAnimation.instant`)
func ace(animation: String) -> void:
	if skip_presentations or EquipAnimation.instant:
		return
	var screen := Control.new()
	screen.size = SCREEN
	screen.focus_mode = Control.FOCUS_ALL
	var player := AcePlayer.new()
	screen.add_child(player)
	add_child(screen)
	if player.load_only(animation):
		_window_opened()
		screen.grab_focus()
		player.scale = Vector2.ONE * Settings.animation_scale(ACE_SCALE)
		player.position = ((SCREEN - player.size * player.scale) / 2).round()
		screen.gui_input.connect(func(event: InputEvent) -> void:
			if skip_of(event) != Skip.NONE:
				screen.accept_event()
				player.stop())
		await player.play_loaded()
		_window_closed()
	screen.queue_free()


## Bildschirm in `seconds` nach Schwarz ausblenden (`to_black`) bzw. wieder einblenden; das Schwarz bleibt bis zum
## Einblenden stehen (Knoten „Medien/Effekte“, Kobold B3-12)
func fade(to_black: bool, seconds := 0.6) -> void:
	if skip_presentations:
		return
	if _fade == null:
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.size = SCREEN
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_fade)
		move_child(_fade, 0)
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0 if to_black else 0.0, maxf(seconds, 0.01))
	await tween.finished


## Liegt ein ganzer Bildschirm aus `run_scene` über dem Spiel?
func has_screen() -> bool:
	return get_children().any(func(child: Node) -> bool:
		return child is CanvasLayer and (child as CanvasLayer).visible and child.has_signal(&"finished") \
			and not child.is_queued_for_deletion())


## Eine Godot-Szene über allem zeigen (Ereignisknoten „Godot-Szene“, z. B. das Aufdeckspiel PT23) und warten, bis sie ihr
## Signal `finished(result)` sendet; liefert das Ergebnis. Eine Szene ohne dieses Signal wird gleich wieder geschlossen.
func run_scene(scene: Node) -> Variant:
	if not scene.has_signal(&"finished"):
		push_warning("Ui.run_scene: %s hat kein Signal finished" % scene.name)
		scene.free()
		return null
	add_child(scene)
	_window_opened()
	var result: Variant = await scene.finished
	_window_closed()
	scene.queue_free()
	return result
