class_name KeyBindings
extends RefCounted
## Tastenbelegung (PT57, nicht im Original): die Tasten der Befehle in `COMMANDS` (Aktionen der Input Map), bis zu
## `SLOTS` je Befehl. `Settings` führt sie als eigenen Abschnitt `[keys]` der `settings.cfg` (je Aktion eine Liste wie
## `["Escape", "F7", "Ctrl+D"]`, physische Tasten mit Godots englischen Namen); das Exemplar in `Settings` (`live`)
## überträgt jede Änderung sofort in die Input Map. Voreinstellung ist die Input Map in `project.godot`.
##
## Fest bleiben die Mausbedienung und die Tasten in Fenstern und Menüs (`ui_*`, Bild↑ usw.).

## Die Befehle in der Reihenfolge der Liste: [Aktion, Anzeigename]
const COMMANDS: Array = [
	[&"move_forward", "Vorwärts gehen"],  # TR
	[&"move_back", "Rückwärts gehen"],  # TR
	[&"turn_left", "Nach links drehen"],  # TR
	[&"turn_right", "Nach rechts drehen"],  # TR
	[&"automap", "Automap"],  # TR
	[&"character_screen", "Charakterbildschirm"],  # TR
	[&"diary", "Tagebuch"],  # TR
	[&"swap_heroes", "Helden umsetzen"],  # TR
	[&"date_time", "Datum und Uhrzeit"],  # TR
	[&"game_menu", "Spielmenü"],  # TR
	[&"quick_save", "Schnellspeichern"],  # TR
	[&"quick_load", "Schnellladen"],  # TR
	[&"pause", "Pause"],  # TR
	[&"credits", "Credits"],  # TR
	[&"quit_game", "Spiel beenden"],  # TR
	[&"debug_console", "Debug-Konsole"],  # TR
	[&"gif_capture", "GIF aufnehmen (Debug-Modus)"],  # TR
]
## Tasten je Befehl in der Liste der Optionen
const SLOTS := 3
const MODIFIERS := {"Ctrl": "ctrl_pressed", "Shift": "shift_pressed", "Alt": "alt_pressed"}
## Anzeige der Sondertasten (Godots Name → Text in der Liste)
const KEY_NAMES := {"Escape": "Esc", "Up": "Pfeil hoch", "Down": "Pfeil runter", "Left": "Pfeil links",  # TR
	"Right": "Pfeil rechts", "Space": "Leertaste", "Enter": "Eingabe", "Backspace": "Rücktaste",  # TR
	"Delete": "Entf", "Insert": "Einfg", "Home": "Pos1", "End": "Ende", "PageUp": "Bild hoch",  # TR
	"PageDown": "Bild runter", "Tab": "Tab", "Kp Enter": "Eingabe (Ziffernblock)"}  # TR
const MODIFIER_NAMES := {"Ctrl": "Strg", "Shift": "Umschalt", "Alt": "Alt"}  # TR

## Überträgt Änderungen sofort in die Input Map (das Exemplar in `Settings`)
var live := false
var _values: Dictionary = {}


func _init(apply_live := false) -> void:
	live = apply_live
	for action in actions():
		_values[action] = default_keys(action)


static func actions() -> PackedStringArray:
	var result := PackedStringArray()
	for command: Array in COMMANDS:
		result.append(String(command[0]))
	return result


## Anzeigename eines Befehls (übersetzt)
static func command_name(action: String) -> String:
	for command: Array in COMMANDS:
		if String(command[0]) == action:
			return I18n.t(command[1])
	return action


## Voreinstellung aus `project.godot`
static func default_keys(action: String) -> PackedStringArray:
	var result := PackedStringArray()
	var entry: Variant = ProjectSettings.get_setting("input/" + action)
	if entry is Dictionary:
		for event: InputEvent in entry.get("events", []):
			if event is InputEventKey:
				result.append(text_of(event))
	return result


## Tastenbelegung einer älteren Version: W, A, S und D (Voreinstellung seit 0.9.2.2) zu den Bewegungen dazunehmen, wo noch ein Platz und die
## Taste noch frei ist
func add_letters() -> void:
	for action in ["move_forward", "move_back", "turn_left", "turn_right"]:
		var letter := default_keys(action)[-1]
		if keys(action).size() < SLOTS and not _values.values().any(func(list: PackedStringArray) -> bool: return letter in list):
			set(action, keys(action) + PackedStringArray([letter]))


func _get(property: StringName) -> Variant:
	return _values.get(String(property))


func _set(property: StringName, value: Variant) -> bool:
	var action := String(property)
	if not _values.has(action):
		return false
	_values[action] = PackedStringArray(value)
	if live:
		_apply(action)
	return true


func keys(action: String) -> PackedStringArray:
	return _values.get(action, PackedStringArray())


## Taste `text` für `action` auf Platz `slot` (leer = löschen); dieselbe Taste verschwindet bei allen anderen Befehlen.
## Liefert den Befehl, der sie vorher hatte ("" = keiner)
func assign(action: String, slot: int, text: String) -> String:
	var previous := ""
	if not text.is_empty():
		for other: String in _values:
			var list: PackedStringArray = _values[other]
			var index := list.find(text)
			if index >= 0 and not (other == action and index == slot):
				if other != action:
					previous = other
				list.remove_at(index)
				set(other, list)
	var own := keys(action)
	if slot < own.size():
		if text.is_empty():
			own.remove_at(slot)
		else:
			own[slot] = text
	elif not text.is_empty():
		own.append(text)
	set(action, own)
	return previous


func _apply(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_erase_events(action)
	for text in keys(action):
		var event := event_of(text)
		if event != null:
			InputMap.action_add_event(action, event)


## Alle Befehle in die Input Map
func apply_all() -> void:
	for action in actions():
		_apply(action)


## „Ctrl+D“, „F7“, „Escape“: Umschalttasten und physische Taste mit Godots englischen Namen
static func text_of(event: InputEventKey) -> String:
	var parts := PackedStringArray()
	for modifier: String in MODIFIERS:
		if event.get(MODIFIERS[modifier]):
			parts.append(modifier)
	var code := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	parts.append(OS.get_keycode_string(code))
	return "+".join(parts)


static func event_of(text: String) -> InputEventKey:
	var parts := text.split("+")
	var code := OS.find_keycode_from_string(parts[parts.size() - 1])
	if code == KEY_NONE:
		return null
	var event := InputEventKey.new()
	event.physical_keycode = code
	for i in parts.size() - 1:
		if MODIFIERS.has(parts[i]):
			event.set(MODIFIERS[parts[i]], true)
	return event


## Text in der Liste: Umschalttasten deutsch, die Taste so beschriftet, wie sie auf der Tastatur des Spielers steht
static func display_text(text: String) -> String:
	var parts := text.split("+")
	var key := parts[parts.size() - 1]
	var shown := ""
	if KEY_NAMES.has(key):
		shown = I18n.t(KEY_NAMES[key])
	elif key.begins_with("Kp "):
		shown = I18n.t("Ziffernblock %s") % key.trim_prefix("Kp ")
	else:
		var code := OS.find_keycode_from_string(key)
		var label := DisplayServer.keyboard_get_keycode_from_physical(code) if code != KEY_NONE else KEY_NONE
		if label > 32 and label < KEY_SPECIAL:
			shown = String.chr(label).to_upper()   # druckbare Taste: das Zeichen auf der Tastatur (deutsch „^“, „Z“ …)
		else:
			shown = OS.get_keycode_string(label) if label != KEY_NONE else key
	var result := PackedStringArray()
	for i in parts.size() - 1:
		result.append(I18n.t(MODIFIER_NAMES.get(parts[i], parts[i])))
	result.append(shown)
	return "+".join(result)


## Ist `keycode` nur eine Umschalttaste (die allein keinen Befehl belegt)?
static func is_modifier(keycode: Key) -> bool:
	return keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK]
