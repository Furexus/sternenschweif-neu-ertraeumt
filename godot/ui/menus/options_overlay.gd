class_name OptionsOverlay
extends CanvasLayer
## Der Optionsbildschirm für sich, über einem Bildschirm ohne Spielmenü (Charaktererschaffung, Nutzerwunsch
## 19.12.2026): Musik OPTIONS wie im Spielmenü, Esc oder „Zurück“ speichert und schließt.
##
##     await OptionsOverlay.run()

signal finished

const OPTIONS := "res://ui/menus/OptionsMenu.tscn"
## Musik 23 (OPTIONS) wie im Spielmenü
const OPTIONS_MUSIC := 23

var _options: OptionsMenu
## Fenster unter diesem (in `_ready` gezählt, bevor `Ui.run_scene` es selbst mitzählt)
var _below := 0


static func run() -> void:
	var overlay := OptionsOverlay.new()
	overlay.layer = 99
	await Ui.run_scene(overlay)


func _ready() -> void:
	_below = Ui.open_windows
	_options = load(OPTIONS).instantiate()
	add_child(_options)
	_options.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_options.visible = true
	_options.closed.connect(_close)
	Music.push(MusicTrack.by_id(OPTIONS_MUSIC))
	_options.open()


func _close() -> void:
	Music.pop()
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	# nur, wenn kein Fenster über den Optionen offen ist (Rückfrage „Standard“)
	if event.is_action_pressed(&"ui_cancel") and Ui.open_windows <= _below + 1:
		get_viewport().set_input_as_handled()
		_options.back()
