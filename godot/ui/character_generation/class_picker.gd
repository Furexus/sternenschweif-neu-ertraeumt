class_name ClassPicker
extends PanelContainer
## Klassenwahl der Charaktererschaffung (G13.1): die Ganzkörperbilder (DUALPICS) der Klassen, die die gewürfelten Werte
## erlauben, nebeneinander; reicht der Platz nicht, scrollt die Leiste waagerecht (Bildlaufleiste und Mausrad). Ein
## Klick wählt, Rechtsklick oder Esc bricht ab. Gelbe Umrandung unter der Maus, rote um die gerade gewählte Klasse.

signal chosen(hero_class: int)
signal cancelled
## „Voraussetzungen“ in der Kopfzeile (Nutzerwunsch 19.12.2026, `ClassRequirements`)
signal requirements_requested

const YELLOW := Color(0.949, 0.851, 0.149)
const RED := Color(0.85, 0.1, 0.05)
const WHEEL_STEP := 40

var _frames: Dictionary[int, ReferenceRect] = {}


func _ready() -> void:
	ModalShield.guard(self)
	%Close.pressed.connect(cancelled.emit)
	%Requirements.pressed.connect(requirements_requested.emit)
	%Scroll.gui_input.connect(_on_scroll_input)


## Klassen zeigen; `current` (die gewählte, 0 = keine) bekommt den roten Rahmen
func show_classes(classes: Array[Hero.HeroClass], gender: Hero.Gender, current: int) -> void:
	for child in %Pictures.get_children():
		child.queue_free()
	_frames.clear()
	for hero_class in classes:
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
		var caption := Label.new()
		caption.text = Database.hero_class(hero_class).display_name(gender)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
					chosen.emit(hero_class)
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					cancelled.emit())
		%Pictures.add_child(box)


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
