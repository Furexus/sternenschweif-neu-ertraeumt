class_name UpdateWindow
extends Control
## Fenster der Updatefunktion im Hauptmenü (`Updater`): sucht, zeigt von welcher auf welche Version und was sich geändert hat, lädt mit
## Fortschrittsbalken, tauscht und startet das Spiel neu.

signal closed

const TEXT_SEARCHING := "Suche nach einer neuen Version …"
const TEXT_CURRENT := "Du hast die neueste Version (%s)."
const TEXT_FROM_TO := "Version %s → %s"
const TEXT_SIZE := "Zu laden: %.1f MB. Danach startet das Spiel neu. Spielstände, Einstellungen und die eingerichteten Originaldaten bleiben."
const TEXT_NEW_DATA := "Zu laden: %.1f MB. Danach startet das Spiel neu und liest die Originaldaten einmal neu ein. Spielstände und Einstellungen bleiben."
const TEXT_COMPARING := "Vergleiche die vorhandenen Dateien …"
const TEXT_LOADING := "Lade %.1f von %.1f MB"
const TEXT_BUILDING := "Baue die neuen Dateien zusammen …"
const TEXT_INSTALLING := "Tausche die Dateien, gleich startet das Spiel neu …"
const TEXT_BY_HAND := "Von Hand geht es auf der Seite des Projekts:\n%s"
const TEXT_CANCEL := "Abbrechen"
const TEXT_LATER := "Später"
const TEXT_BACK := "Zurück"

var _updater: Updater
var _found := false
var _busy := false


func _ready() -> void:
	_updater = Updater.new()
	add_child(_updater)
	ModalShield.guard(self)
	%Now.pressed.connect(_start)
	%Later.pressed.connect(back)
	%Page.pressed.connect(func() -> void: OS.shell_open(Updater.RELEASES))


## Im Hintergrund suchen, ohne das Fenster zu zeigen
func search() -> bool:
	if _busy or _found:
		return _found
	_busy = true
	_found = await _updater.check()
	_busy = false
	return _found


## Gefundene Version, leer = keine
func version() -> String:
	return _updater.version() if _found else ""


func open() -> void:
	show()
	_show_state(I18n.t(TEXT_SEARCHING), "")
	%Later.grab_focus()
	while _busy:
		await get_tree().process_frame
	await search()
	if visible:
		_show_result()


## Esc, „Später“, „Zurück“ bzw. „Abbrechen“
func back() -> void:
	if _busy:
		_updater.cancelled = true   # `_start` schließt ab; beim Tausch der Dateien wirkt es nicht mehr
		return
	hide()
	closed.emit()


func _show_result() -> void:
	if not _updater.error.is_empty():
		_show_error()
	elif not _found:
		_show_state(I18n.t(TEXT_CURRENT) % GameVersion.text(), "")
	else:
		var text := ""
		for entry: Dictionary in _updater.changes():
			text += "[color=#ffcc73]%s[/color]\n" % entry.version
			for item: String in entry["items"]:
				text += "• %s\n" % item.replace("[", "[lb]")
		_show_state(I18n.t(TEXT_FROM_TO) % [GameVersion.text(), _updater.version()], text)
		%Status.text = I18n.t(TEXT_NEW_DATA if _updater.needs_new_data() else TEXT_SIZE) % _mega(_updater.download_size())
		%Status.show()
		%Now.show()
		%Later.text = I18n.t(TEXT_LATER)
		%Now.grab_focus()


func _show_state(heading: String, text: String) -> void:
	%Heading.text = heading
	%Changes.text = text
	%Changes.visible = not text.is_empty()
	%Changes.scroll_to_line(0)
	%Status.hide()
	%Progress.hide()
	%Now.hide()
	%Page.hide()
	%Later.disabled = false
	%Later.text = I18n.t(TEXT_BACK)


func _show_error() -> void:
	_show_state(_updater.error, "")
	%Status.text = I18n.t(TEXT_BY_HAND) % Updater.RELEASES.trim_prefix("https://")
	%Status.show()
	%Page.show()
	%Later.grab_focus()


func _start() -> void:
	_busy = true
	%Now.hide()
	%Later.text = I18n.t(TEXT_CANCEL)
	%Later.grab_focus()
	%Progress.value = 0
	%Progress.show()
	var ready_to_install := await _updater.prepare()
	if ready_to_install:
		%Later.disabled = true
		if await _updater.install():
			_updater.restart()
			return
	_busy = false
	if _updater.error.is_empty():
		_show_result()   # abgebrochen: wieder das Angebot
	else:
		_show_error()


func _process(_delta: float) -> void:
	if not visible or not _busy or not %Progress.visible:
		return
	match _updater.phase:
		Updater.Phase.COMPARING:
			%Status.text = I18n.t(TEXT_COMPARING)
		Updater.Phase.DOWNLOADING:
			%Status.text = I18n.t(TEXT_LOADING) % [_mega(_updater.done_bytes), _mega(_updater.total_bytes)]
			%Progress.value = 100.0 * _updater.done_bytes / maxi(_updater.total_bytes, 1)
		Updater.Phase.BUILDING:
			%Status.text = I18n.t(TEXT_BUILDING)
			%Progress.value = 100
		Updater.Phase.INSTALLING:
			%Status.text = I18n.t(TEXT_INSTALLING)


static func _mega(bytes: int) -> float:
	return bytes / 1048576.0
