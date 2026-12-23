extends CanvasLayer
## Autoload `DebugConsole`: Debug-Fenster, das ^ (Aktion `debug_console`, `InputManager`) oeffnet und
## wieder schliesst, auch waehrend man tippt; Escape schliesst es ebenfalls.
##
## Szenen melden eigene Befehle an und wieder ab:
##     DebugConsole.register("roll", _debug_roll, "roll 4W6+6 – Würfelwurf zeigen")
##     DebugConsole.unregister("roll")
## Ein Befehl bekommt den Rest der Eingabezeile und gibt einen Ausgabetext zurück; wer ein Fenster
## oeffnet, laeuft weiter (await) und gibt "" zurueck. Eingebaut: help, clear, debug_mode und die
## Spielbefehle aus `DebugCommands` (item, fight, hunger, thirst, status, set, gods, map, event, gif).
## Im Debug-Modus nimmt F11 (Aktion `gif_capture`) ein GIF des Spielbilds auf (`GifRecorder`).
##
## Debug-Befehle wirken nur im Debug-Modus. Ob er beim Start an ist, steht im Inspector der Szene
## `ui/common/DebugConsole.tscn` (Wurzelknoten, `debug_mode_default`); fuer eine
## Spielversion ausschalten - dann schaltet `debug_mode` ihn von Hand ein.
##
## Die Ausgabe wächst mit dem Text bis zur Höhe des Bildschirms; darüber hinaus scrollt sie (die neueste
## Zeile bleibt sichtbar).

## Debug-Modus beim Start an (Entwicklung). Fuer die Auslieferung aus: dann gehen nur help,
## clear und debug_mode, bis jemand `debug_mode` eingibt.
@export var debug_mode_default := true

## Diese Befehle gehen immer, alle anderen nur im Debug-Modus
const ALWAYS_AVAILABLE := ["help", "clear", "debug_mode"]

## Name → [Callable(args: String) -> String, Hilfetext]
var _commands := {}
var debug_mode := false
var _gif := GifRecorder.new()


func _ready() -> void:
	layer = 100
	# Schrift des Spiels erst beim Start (ohne `nlt.pck` die Standardschrift, G18.11 c)
	if NltPack.available():
		%Panel.theme = load("res://ui/themes/popup_theme.tres")
	debug_mode = debug_mode_default
	%Panel.hide()
	%Input.text_submitted.connect(_on_submitted)
	register("help", _help, "help – alle Befehle")
	register("clear", _clear, "clear – Ausgabe leeren")
	register("debug_mode", _debug_mode, "debug_mode [on|off] – Debug-Befehle ein- bzw. ausschalten")
	InputManager.action_pressed.connect(_on_action)
	var game_commands := DebugCommands.new()
	game_commands.name = "Commands"
	game_commands.console = self
	add_child(game_commands)
	game_commands.register_all()
	_gif.name = "GifRecorder"
	_gif.report.connect(func(text: String) -> void:
		print_line(text)
		print(text))
	add_child(_gif)


func register(command: String, callback: Callable, help: String) -> void:
	_commands[command] = [callback, help]


func unregister(command: String) -> void:
	_commands.erase(command)


func print_line(text: String) -> void:
	%Output.text += text + "\n"
	_fit_output.call_deferred()


## Die Ausgabe so hoch wie ihr Text, höchstens bis zum unteren Bildschirmrand; dann ans Ende scrollen
func _fit_output() -> void:
	var lines: VBoxContainer = $Panel/Lines
	var room: float = get_viewport().get_visible_rect().size.y - %Input.get_combined_minimum_size().y \
		- (%Panel.get_theme_stylebox("panel") as StyleBox).get_minimum_size().y - lines.get_theme_constant("separation")
	%Scroll.custom_minimum_size.y = minf(%Output.get_combined_minimum_size().y, maxf(room, 0.0))
	await get_tree().process_frame
	%Scroll.scroll_vertical = int(%Scroll.get_v_scroll_bar().max_value)


## Konsole ausblenden (auch fuer Befehle, die ein Fenster oeffnen)
func hide_panel() -> void:
	if %Panel.visible:
		%Panel.hide()
		InputManager.pop_context(InputManager.Context.CONSOLE)


func show_panel() -> void:
	if not %Panel.visible:
		%Panel.show()
		InputManager.push_context(InputManager.Context.CONSOLE)
	%Input.grab_focus.call_deferred()


## Taste `debug_console` (Input Map, ^ links neben der 1) oeffnet die Konsole aus jedem Spielkontext
## ausser einem offenen Fenster und schliesst sie wieder. Waehrend sie offen ist, verbraucht das
## Eingabefeld alle anderen Tasten (ein „m“ ist dann nur ein Buchstabe).
func _on_action(action: StringName, context: InputManager.Context) -> void:
	if action == &"gif_capture" and debug_mode:
		_gif.record(Settings.gif_fps, Settings.gif_frames)
	if action != &"debug_console":
		return
	if %Panel.visible:
		hide_panel()
	elif context != InputManager.Context.POPUP:
		show_panel()


func _input(event: InputEvent) -> void:
	# Escape schließt auch, während das Eingabefeld den Fokus hat
	if %Panel.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide_panel()
		get_viewport().set_input_as_handled()


## Eine Befehlszeile ausfuehren (auch fuer Pruefszenen)
func run(line: String) -> void:
	line = line.strip_edges()
	if line.is_empty():
		return
	print_line("> " + line)
	var parts := line.split(" ", false, 1)
	var command := parts[0].to_lower()
	if not _commands.has(command):
		print_line("Unbekannter Befehl '%s' (help zeigt alle)." % command)
		return
	if not debug_mode and command not in ALWAYS_AVAILABLE:
		print_line("Nur im Debug-Modus (debug_mode).")
		return
	# Befehle mit Fenster sind Koroutinen: sie liefern beim ersten await nichts zurueck
	var output = _commands[command][0].call(parts[1] if parts.size() > 1 else "")
	if output is String and not output.is_empty():
		print_line(output)


func _on_submitted(line: String) -> void:
	%Input.clear()
	run(line)


func _clear(_args: String) -> String:
	%Output.text = ""
	_fit_output.call_deferred()
	return ""


func _help(_args: String) -> String:
	var lines: Array[String] = []
	for command in _commands:
		if debug_mode or command in ALWAYS_AVAILABLE:
			lines.append(_commands[command][1])
	return "\n".join(lines)


func _debug_mode(args: String) -> String:
	match args.strip_edges():
		"on":
			debug_mode = true
		"off":
			debug_mode = false
		_:
			debug_mode = not debug_mode
	return "Debug-Modus %s." % ("an" if debug_mode else "aus")
