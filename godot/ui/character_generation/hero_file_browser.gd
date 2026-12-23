class_name HeroFileBrowser
extends PanelContainer
## Heldendateien sichern und laden (G13.1, `HeroFile`): eine Liste wie bei den Spielständen, nur im festen Ordner
## `characters` (kein Ordnerwechsel). Zuerst die eigenen Dateien, dann die vorgefertigten Helden (schreibgeschützt).
## Beim Sichern steht der Name des Helden als Dateiname vor; der Name eines vorgefertigten Helden ist nicht erlaubt.
## Halbfertige Helden lassen sich sichern und laden (sie tragen ihren Zwischenstand mit, `Hero.creation`).
##
## `finished` liefert beim Laden den Pfad der gewählten Datei, beim Sichern den Dateinamen; "" bei Abbruch.

signal finished(path: String)

const TEXT_PREMADE := "Die Dateien der vorgefertigten Helden lassen sich nicht überschreiben. Bitte wählt einen eigenen Namen."
const TEXT_OVERWRITE := "Die Datei „%s“ gibt es schon. Überschreiben?"
const TEXT_DELETE := "Die Datei „%s“ wirklich löschen?"
const TEXT_NO_NAME := "Bitte gebt einen Dateinamen ein."
const TEXT_OK := "Verstanden"
const TEXT_MARK_INCOMPLETE := " (unvollständig)"
const TEXT_MARK_PREMADE := " (vorgefertigt)"

var saving := false
var _entries: Array[Dictionary] = []
var _busy := false


func _ready() -> void:
	%List.item_selected.connect(_on_selected)
	%List.item_activated.connect(func(_index: int) -> void: _confirm())
	%Confirm.pressed.connect(_confirm)
	%Delete.pressed.connect(_delete)
	%Cancel.pressed.connect(func() -> void: finished.emit(""))
	%FileName.text_submitted.connect(func(_text: String) -> void: _confirm())


## Öffnen zum Sichern (`file_name` = Vorschlag) bzw. Laden
func open(save_mode: bool, file_name := "") -> void:
	saving = save_mode
	%Title.text = I18n.t("Held sichern") if saving else I18n.t("Held laden")
	%Confirm.text = I18n.t("Sichern") if saving else I18n.t("Laden")
	%NameRow.visible = saving
	%FileName.text = file_name
	_fill()
	show()
	if saving:
		%FileName.grab_focus()


func _fill() -> void:
	var list: ItemList = %List
	list.clear()
	_entries = HeroFile.list()
	for entry in _entries:
		var text := "%s – %s" % [entry.name if not str(entry.name).is_empty() else "(ohne Namen)",
			_class_name(int(entry["class"]))]
		if entry.broken:
			text = entry.file + " (unlesbar)"
		elif entry.premade:
			text += I18n.t(TEXT_MARK_PREMADE)
		elif not entry.complete:
			text += I18n.t(TEXT_MARK_INCOMPLETE)
		var index := list.add_item(text)
		list.set_item_tooltip(index, entry.file)
		list.set_item_disabled(index, entry.broken or saving and entry.premade)
	%Delete.disabled = true


static func _class_name(hero_class: int) -> String:
	var data := Database.hero_class(hero_class as Hero.HeroClass) if hero_class > 0 else null
	return data.display_name(Hero.Gender.MALE) if data != null else I18n.t("ohne Klasse")


func _selected() -> Dictionary:
	var picked: PackedInt32Array = %List.get_selected_items()
	return _entries[picked[0]] if not picked.is_empty() and picked[0] < _entries.size() else {}


func _on_selected(_index: int) -> void:
	var entry := _selected()
	%Delete.disabled = entry.is_empty() or entry.premade
	if saving and not entry.is_empty() and not entry.premade:
		%FileName.text = str(entry.file).get_basename()


func _confirm() -> void:
	if _busy:
		return
	if not saving:
		var entry := _selected()
		if not entry.is_empty() and not entry.broken:
			finished.emit(entry.path)
		return
	var file_name := HeroFile.file_name_for(%FileName.text)
	if file_name.is_empty():
		await _notice(I18n.t(TEXT_NO_NAME))
		return
	if HeroFile.is_premade_name(file_name):
		await _notice(I18n.t(TEXT_PREMADE))
		return
	if FileAccess.file_exists(HeroFile.directory().path_join(file_name)):
		_busy = true
		var yes := await Ui.confirm(I18n.t(TEXT_OVERWRITE) % file_name)
		_busy = false
		if not yes:
			return
	finished.emit(file_name)


func _delete() -> void:
	var entry := _selected()
	if _busy or entry.is_empty() or entry.premade:
		return
	_busy = true
	var yes := await Ui.confirm(I18n.t(TEXT_DELETE) % entry.file)
	_busy = false
	if yes:
		HeroFile.delete(entry.file)
		_fill()


func _notice(text: String) -> void:
	_busy = true
	await Ui.choose(text, [I18n.t(TEXT_OK)])
	_busy = false


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and not _busy and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		finished.emit("")
