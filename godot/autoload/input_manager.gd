extends Node
## Autoload `InputManager`: wer gerade die Tastatur hat (Kontext) und was eine Taste dort bedeutet.
## Vorbild: der InputManager aus Plumpudding (Kontext-Enum, Signale je Aktion mit Kontext).
## Anders als dort ein Stapel: Konsole, Fenster und Charakterbildschirm legen sich ueber den Modus
## darunter und geben ihn beim Schliessen zurueck (`push_context`/`pop_context`).
##
## Die Tasten stehen in der Input Map (Projekteinstellungen): `automap` (M, F6, Strg+M), `game_menu`
## (Esc, F7, Strg+D), `quick_save` (F5), `quick_load` (F9), `debug_console` (^, die Taste links neben
## der 1, als physische Taste) und die allgemeinen Kürzel des Originals (`Hotkeys`). Wer auf eine
## Aktion reagiert, hoert auf `action_pressed(action, context)` und prueft den Kontext. Spieltasten
## (`automap`) meldet er nur, wenn kein Eingabefeld sie verbraucht hat (`_unhandled_input`) - Tippen
## in der Konsole loest also nichts aus. Die Konsolentaste (`GLOBAL_ACTIONS`) gilt immer, auch beim Tippen (`_input`).
##
##     InputManager.action_pressed.connect(func(action, context): ...)
##     InputManager.push_context(InputManager.Context.AUTOMAP)
##     if InputManager.is_active(InputManager.Context.EXPLORATION): ...

## EXPLORATION: 3D-Ansicht, Pfeiltasten bewegen. AUTOMAP: Kartenuebersicht. CHARACTER_SCREEN:
## Inventar. FIGHT: Kampfbildschirm. POPUP: ein Fenster von `Ui` wartet auf Antwort. CONSOLE:
## Debug-Konsole offen (Tastatur gehoert dem Eingabefeld). BUILDING: in einem Gebaeude (keine
## Bewegung, das Menue liegt in den Icon-Sockeln). TRAVEL: Überlandreise (Weltkarte, Reiseleiste). CAMP: Lager.
enum Context { EXPLORATION, AUTOMAP, CHARACTER_SCREEN, FIGHT, POPUP, CONSOLE, BUILDING, TRAVEL, CAMP }

## Spieltasten: nur, wenn kein Eingabefeld sie verbraucht hat
const ACTIONS: Array[StringName] = [&"automap", &"game_menu", &"quick_save", &"quick_load", &"diary",
	&"character_screen", &"swap_heroes", &"date_time", &"credits", &"pause", &"quit_game"]
## Tasten, die vor jeder GUI gelten (die Konsole schliesst sich auch beim Tippen)
const GLOBAL_ACTIONS: Array[StringName] = [&"debug_console", &"gif_capture"]
## Zeichen „^“, das die tote Taste dem naechsten Tastendruck voranstellt (`_input`)
const DEAD_CIRCUMFLEX := 94
## Zeichen, die Windows aus ^ + Buchstabe zusammensetzt (^ i → î), und ihr Grundbuchstabe
const CIRCUMFLEX_LETTERS := {"â": "a", "ê": "e", "î": "i", "ô": "o", "û": "u", "Â": "A", "Ê": "E",
	"Î": "I", "Ô": "O", "Û": "U", "ĉ": "c", "ĝ": "g", "ĥ": "h", "ĵ": "j", "ŝ": "s", "ŵ": "w",
	"ŷ": "y", "ẑ": "z", "Ĉ": "C", "Ĝ": "G", "Ĥ": "H", "Ĵ": "J", "Ŝ": "S", "Ŵ": "W", "Ŷ": "Y",
	"Ẑ": "Z"}
## Umschalttasten aendern die tote Taste nicht (^ dann Shift+i ergibt Î)
const MODIFIER_KEYS := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]

## Eine Aktion wurde gedrueckt (nicht von einem Eingabefeld verbraucht); `context` ist der Kontext
## in diesem Moment
signal action_pressed(action: StringName, context: Context)
signal context_changed(old_context: Context, new_context: Context)

## Unterster Eintrag = Spielmodus, darueber Konsole, Fenster, Bildschirme
var _stack: Array[Context] = [Context.EXPLORATION]
## Laufende Ereignisse (`EventRunner.run`, 29.11.2026): Solange eines läuft, gelten Erkundung, Reise und Lager nicht als
## aktiv – keine Bewegung, kein Spielmenü, kein Schnellspeichern –, auch zwischen zwei Fenstern des Ereignisses (Warten,
## Animation, Kampf). Was das Ereignis selbst öffnet (Kampf, Gebäude, Fenster), legt seinen eigenen Kontext darüber.
var event_lock := 0
## Spielmenü (F7/Esc) über offenen Fenstern (29.11.2026): Fenster von `Ui`, die vor dem Menü offen waren (Ereignis, Liste,
## Gespräch …), nehmen solange keine Eingabe an – sonst schaltete ein Klick ins Menü auch das Ereignisfenster weiter. Was das
## Menü selbst öffnet (Rückfrage, Meldung), steht nicht darin und bleibt bedienbar. Leer = kein Menü offen
var _under_menu: Array[int] = []
const EVENT_LOCKED: Array[Context] = [Context.EXPLORATION, Context.TRAVEL, Context.CAMP]
## Physische Tasten, die gerade gedrueckt sind, und doppelte Druecke toter Tasten (`_input`)
var _held := {}
var _duplicates := {}
## Die tote Taste ^ wurde gedrueckt und wirkt auf den naechsten Buchstaben (`_input`)
var _dead_key_armed := false
## Maustasten, die gedrueckt wurden, waehrend ein Fenster offen war (`pointer_blocked`)
var _popup_buttons := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# erst nach allen Autoloads laden: `Hotkeys` haengt ueber die Spielmodi an `World` und `GameState`
	_add_hotkeys.call_deferred()


func _add_hotkeys() -> void:
	var hotkeys: Node = load("res://ui/common/hotkeys.gd").new()
	hotkeys.name = "Hotkeys"
	add_child(hotkeys)


## Eine im Fenster gedrueckte Maustaste, deren Loslassen nie hier ankam (z. B. ueber einem anderen
## Fenster losgelassen), darf die Maus nicht dauerhaft sperren: physisch los = frei
func _process(_delta: float) -> void:
	for button: int in _popup_buttons.keys():
		if not Input.is_mouse_button_pressed(button):
			_popup_buttons.erase(button)


## Der Kontext, der die Tastatur gerade hat
func context() -> Context:
	return _stack.back()


func is_active(wanted: Context) -> bool:
	if event_lock > 0 and wanted in EVENT_LOCKED:
		return false
	return context() == wanted


## Läuft gerade ein Ereignis (`event_lock`)?
func event_running() -> bool:
	return event_lock > 0


## Ist `wanted` irgendwo im Stapel (z. B. Kampf unter einem offenen Fenster)?
func is_open(wanted: Context) -> bool:
	return wanted in _stack


## Darf das, was hinter einem Fenster liegt, gerade Mausereignisse auswerten? Nein, solange ein
## Fenster offen ist, und auch nicht beim Loslassen einer Taste, die noch im Fenster gedrueckt
## wurde: Waehlt ein Klick in einer Liste etwas aus und schliesst sie, kaeme das Loslassen sonst
## beim Bildschirm darunter an (z. B. als „Gegenstand ablegen“).
func pointer_blocked() -> bool:
	return is_open(Context.POPUP) or not _popup_buttons.is_empty()


## Bedienflächen, die ohne eigenes Fenster über den Bildschirmen liegen (Debug-Konsole): Was darunter liegt, reagiert dort nicht
const COVERS := &"covers_screen"


## Darf ein Bildschirm, der die Maus in `_input` selbst auswertet, an diesem Punkt reagieren?
func pointer_free(point: Vector2) -> bool:
	return not pointer_blocked() and not covered(point)


## Liegt an diesem Punkt eine Fläche der Gruppe `COVERS` über den Bildschirmen?
func covered(point: Vector2) -> bool:
	return get_tree().get_nodes_in_group(COVERS).any(func(node: Node) -> bool:
		return node is Control and node.is_visible_in_tree() and (node as Control).get_global_rect().has_point(point))


## Liegt dieses Fenster von `Ui` unter dem offenen Spielmenü?
func under_menu(window: Node) -> bool:
	return window.get_instance_id() in _under_menu


## Das Spielmenü öffnet sich über diesen Fenstern (leer beim Schließen). Die Fenster selbst merken, nicht ihre Anzahl: eine
## Liste, die sich gerade schließt (Stadt-Optionen), zählte sonst mit, und die Rückfrage des Menüs galt als verdeckt
func set_under_menu(windows: Array[Node]) -> void:
	_under_menu.assign(windows.map(func(window: Node) -> int: return window.get_instance_id()))


## Alles über dem Grundkontext entfernen (Laden eines Spielstands, `Ui.close_windows`)
func clear_layers() -> void:
	set_under_menu([])
	_change(func() -> void: _stack.resize(1))


## Grundkontext setzen (Moduswechsel: Erkundung, Kampf); was darueber lag, bleibt liegen
func set_base_context(base: Context) -> void:
	_change(func() -> void: _stack[0] = base)


## `layer` legt sich ueber den aktuellen Kontext
func push_context(layer: Context) -> void:
	_change(func() -> void: _stack.append(layer))


## Den obersten Eintrag `layer` entfernen (auch wenn inzwischen etwas darueber liegt)
func pop_context(layer: Context) -> void:
	for i in range(_stack.size() - 1, 0, -1):
		if _stack[i] == layer:
			_change(func() -> void: _stack.remove_at(i))
			return


func _change(edit: Callable) -> void:
	var old := context()
	edit.call()
	if context() != old:
		context_changed.emit(old, context())


## Gedrueckt/losgelassen merken, bevor ein Eingabefeld das Ereignis verbraucht. Tote Tasten (^ im
## deutschen Layout): Windows loest „^^“ bzw. „^d“ in zwei Tastendruecke ohne Loslassen dazwischen
## auf. Nur der erste zaehlt, sonst schliesst ^ das Inventar und oeffnet es sofort wieder.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_track_popup_click(event)
		return
	if not event is InputEventKey or event.echo:
		return
	var key := event as InputEventKey
	if not key.pressed:
		_held.erase(key.physical_keycode)
		return
	# Rest der toten Taste ^ (deutsches Layout) beim naechsten Tastendruck: Laesst sich der
	# Buchstabe nicht mit ^ verbinden, kommt er doppelt, zuerst mit dem Zeichen „^“ - das wird
	# verschluckt, sonst stuende „^help“ in der Konsole. Laesst er sich verbinden (^ i → î), kommt
	# ein einziger Druck mit dem zusammengesetzten Zeichen - dort gilt der Grundbuchstabe, damit
	# „item“ nicht als „îtem“ ankommt.
	if key.unicode == DEAD_CIRCUMFLEX and key.physical_keycode != KEY_QUOTELEFT:
		get_viewport().set_input_as_handled()
		return
	if key.physical_keycode == KEY_QUOTELEFT:
		_dead_key_armed = key.unicode == 0
	elif _dead_key_armed and key.keycode not in MODIFIER_KEYS:
		_dead_key_armed = false
		var character := String.chr(key.unicode)
		if CIRCUMFLEX_LETTERS.has(character):
			key.unicode = CIRCUMFLEX_LETTERS[character].unicode_at(0)
	_duplicates.clear()
	if _held.has(key.physical_keycode):
		_duplicates[key] = true
		return
	_held[key.physical_keycode] = true
	for action in GLOBAL_ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			action_pressed.emit(action, context())
			return


## Laeuft nach den `_input` der Szenen (Autoloads stehen weiter vorn im Baum): beim Loslassen haben
## die Bildschirme `pointer_blocked` also schon gefragt, bevor die Taste hier freigegeben wird
func _track_popup_click(event: InputEventMouseButton) -> void:
	if event.pressed and is_open(Context.POPUP):
		_popup_buttons[event.button_index] = true
	elif not event.pressed:
		_popup_buttons.erase(event.button_index)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or _duplicates.has(event):
		return
	for action in ACTIONS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			action_pressed.emit(action, context())
			return
