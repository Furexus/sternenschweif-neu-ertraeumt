class_name ClassPicker
extends PanelContainer
## Klassenwahl der Charaktererschaffung (G13.1): die Ganzkörperbilder (DUALPICS) der Klassen, die die gewürfelten Werte
## erlauben, nebeneinander; reicht der Platz nicht, scrollt die Leiste waagerecht (Bildlaufleiste und Mausrad). Ein
## Danach folgen abgedunkelt alle übrigen Klassen, die am besten passende zuerst, mit den Werten, die noch fehlen; ein Klick
## darauf erklärt, was zu tun ist (`locked_chosen`, Nutzerwunsch 26.12.2026). Ein
## Klick wählt, Rechtsklick oder Esc bricht ab. Gelbe Umrandung unter der Maus, rote um die gerade gewählte Klasse.

signal chosen(hero_class: int)
signal cancelled
## Klick auf eine noch nicht erlaubte Klasse
signal locked_chosen(hero_class: int)
## „Klasse frei wählen“ (nur, wenn keine erlaubt ist)
signal free_requested
## „Voraussetzungen“ in der Kopfzeile (Nutzerwunsch 19.12.2026, `ClassRequirements`)
signal requirements_requested

const YELLOW := Color(0.949, 0.851, 0.149)
const RED := Color(0.85, 0.1, 0.05)
const DIM := Color(0.85, 0.75, 0.6)
const TEXT_MISSING := "Es fehlt noch:"
const WHEEL_STEP := 40
const LOCKED := Color(0.38, 0.36, 0.36)

var _frames: Dictionary[int, ReferenceRect] = {}


func _ready() -> void:
	ModalShield.guard(self)
	%Close.pressed.connect(cancelled.emit)
	%Free.pressed.connect(free_requested.emit)
	%Requirements.pressed.connect(requirements_requested.emit)
	%Scroll.gui_input.connect(_on_scroll_input)


## Klassen zeigen; `current` (die gewählte, 0 = keine) bekommt den roten Rahmen. `locked`: die übrigen, {Klasse: fehlende Werte}
func show_classes(classes: Array[Hero.HeroClass], gender: Hero.Gender, current: int, locked: Dictionary[int, String] = {}) -> void:
	%Free.visible = classes.is_empty()
	%Scroll.scroll_horizontal = 0
	for child in %Pictures.get_children():
		child.queue_free()
	_frames.clear()
	for hero_class: int in Array(classes) + locked.keys():
		var missing: String = locked.get(hero_class, "")
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var picture := TextureRect.new()
		picture.texture = PortraitCatalog.class_picture(hero_class)
		picture.custom_minimum_size = Vector2(128, 184)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(picture)
		if not missing.is_empty():
			picture.self_modulate = LOCKED
			picture.add_child(_missing_label(missing))
		var caption := Label.new()
		caption.text = Database.hero_class(hero_class).display_name(gender)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not missing.is_empty():
			caption.add_theme_color_override(&"font_color", DIM)
		box.add_child(caption)
		var frame := ReferenceRect.new()
		frame.editor_only = false
		frame.border_width = 1
		frame.border_color = RED
		frame.visible = hero_class == current
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		picture.add_child(frame)
		_frames[hero_class] = frame
		box.mouse_entered.connect(func() -> void:
			if hero_class != current:
				frame.border_color = YELLOW
				frame.visible = true)
		box.mouse_exited.connect(func() -> void:
			frame.border_color = RED
			frame.visible = hero_class == current)
		box.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed:
				if event.button_index == MOUSE_BUTTON_LEFT:
					if missing.is_empty():
						chosen.emit(hero_class)
					else:
						locked_chosen.emit(hero_class)
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					cancelled.emit())
		%Pictures.add_child(box)


## Fehlende Werte unten auf dem abgedunkelten Bild
static func _missing_label(text: String) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = I18n.t(TEXT_MISSING) + "\n" + text
	label.add_theme_color_override(&"font_color", YELLOW)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 4)
	label.add_theme_constant_override(&"line_spacing", -2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_bottom = -4
	return label


## Mausrad blättert waagerecht
func _on_scroll_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var scroll: ScrollContainer = %Scroll
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll.scroll_horizontal += WHEEL_STEP
			scroll.accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll.scroll_horizontal -= WHEEL_STEP
			scroll.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()
