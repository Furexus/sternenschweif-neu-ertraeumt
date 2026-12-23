@tool
class_name DiceWindow
extends Control
## Würfelfenster (docs/formate/WUERFELFENSTER.md): Titel oben ("Attacke", "Parade" …), darunter
## einer bis neun 3D-Würfel; Ergebnistexte ("geschafft!", "+4", "9 Schaden!") erscheinen groß in
## der Fenstermitte über den Würfeln. Hintergrund blau für eine Handlung der Helden, rot für eine
## der Gegner.
##
## `roll()` bekommt die schon gewürfelten Werte: Die Würfel drehen sich `roll_duration_ms` lang
## schnell (Geräusch über Audio), dann zeigen sie die Werte und liegen `result_pause_ms` still,
## bevor `roll()` zurückkehrt und der Ergebnistext kommen kann. Mehrere Würfel stehen wie die Augen
## eines Würfels (2: links unten, rechts oben; … 9: drei mal drei); je Anzahl lassen sich Größe,
## Abstand, Verschiebung, Schrift und sogar jede Einzellage in `count_layouts` einstellen. Die
## Einstellungen gelten für alle Fenster, wenn sie in DiceWindow.tscn gesetzt werden; die Gruppe
## „Vorschau“ zeigt Würfel und Text im Editor zum Abstimmen.
##
## Ein Linksklick ins Fenster kürzt die laufende Anzeige ab (Würfeln, Ergebnistext; `skip_requested`): Der Kampf hängt
## beide Fenster und seine Wartezeiten an ein gemeinsames Signal (`skip_signal`).
## Im Kampf (`formula_title`) zeigt die Titelzeile den Wurf („3W6“); Name und Handlung stehen dann auf dem Brett über
## dem Fenster (`opened`, `who`, `title()`).

## Das Fenster wurde geöffnet (`open`): Titel, Name der würfelnden Figur und Seite stehen fest
signal opened
## Linksklick ins Fenster: die laufende Anzeige abkürzen
signal skip_requested

## Lage der Würfel im 3 × 3-Raster (Spalte, Zeile; Zeile 0 oben) je Anzahl, wie die Augen eines Würfels
const LAYOUTS := {
	1: [Vector2(1, 1)],
	2: [Vector2(0, 2), Vector2(2, 0)],
	3: [Vector2(0, 2), Vector2(1, 1), Vector2(2, 0)],
	4: [Vector2(0, 2), Vector2(0, 0), Vector2(2, 2), Vector2(2, 0)],
	5: [Vector2(0, 2), Vector2(0, 0), Vector2(1, 1), Vector2(2, 0), Vector2(2, 2)],
	6: [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(2, 0), Vector2(2, 1), Vector2(2, 2)],
	7: [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 1), Vector2(2, 0), Vector2(2, 1), Vector2(2, 2)],
	8: [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 0.5), Vector2(1, 1.5), Vector2(2, 0),
			Vector2(2, 1), Vector2(2, 2)],
	9: [Vector2(0, 0), Vector2(0, 1), Vector2(0, 2), Vector2(1, 0), Vector2(1, 1), Vector2(1, 2), Vector2(2, 0),
			Vector2(2, 1), Vector2(2, 2)],
}
## Darstellung eines Ergebnistexts: normal, kritischer Erfolg (gold mit Chrom-Glanz), Patzer (rot), geschafft
## (leicht grün) und nicht geschafft (leicht rot), die beiden letzten auf Wunsch leicht blinkend
enum Style { NORMAL, CRITICAL, FUMBLE, SUCCESS, FAILURE }

## Weltmaß einer Rasterzelle (Würfel mit Umkreisradius 1 und etwas Luft)
const CELL := 2.3
## Höhe der Titelzeile
const TITLE_ROW := 11

@export_group("Fenster")
## Titelzeile zeigt den Wurf („W20“, „3W6“) statt des Titels (Kampf: der Titel steht auf dem Brett darüber)
@export var formula_title := false
## Ein einzelner Würfel füllt so viele Rasterzellen (1 = das ganze Fenster); größere Fenster zeigen ihn damit kleiner
@export var single_extent := 1.0
## Kantenlänge bei einem Würfel bzw. ab zwei Würfeln (Pixel)
@export var single_size := 100:
	set(value):
		single_size = value
		_update_preview()
@export var multi_size := 156:
	set(value):
		multi_size = value
		_update_preview()
@export var hero_color := Color(0.12, 0.2, 0.55)
@export var enemy_color := Color(0.55, 0.1, 0.1)

@export_group("Würfel")
@export var die_color := Color(0.93, 0.89, 0.8):
	set(value):
		die_color = value
		_update_preview()
@export var number_color := Color(0.08, 0.06, 0.05):
	set(value):
		number_color = value
		_update_preview()
@export var number_font: Font = preload("res://assets/eigen/fonts/Comfortaa.ttf"):
	set(value):
		number_font = value
		_update_preview()
## Kantenglättung (Mehrfachabtastung, weiche Schrift) statt Nearest-Neighbour
@export var smooth_dice := true:
	set(value):
		smooth_dice = value
		_update_preview()
## W6 mit Augen (schwarze Punkte) statt Zahlen
@export var d6_pips := true:
	set(value):
		d6_pips = value
		_update_preview()
## Augenradius und Abstand der äußeren Augen von der Mitte (im Verhältnis zur halben Kantenlänge)
@export_range(0.05, 0.5, 0.01) var pip_size := 0.22:
	set(value):
		pip_size = value
		_update_preview()
@export_range(0.2, 0.9, 0.01) var pip_spread := 0.55:
	set(value):
		pip_spread = value
		_update_preview()
## Größe des W6 im Verhältnis zum W20 (ein Würfel mit gleichem Umkreis wirkt viel kleiner)
@export var d6_size := 1.15:
	set(value):
		d6_size = value
		_update_preview()
## Einstellungen je Würfelanzahl, Index = Anzahl − 1 (Schrift, Größe, Abstand, Verschiebung,
## Einzellagen). Fehlende Einträge legt das Fenster mit Vorgaben an.
@export var count_layouts: Array[DiceCountLayout] = []:
	set(value):
		for layout in count_layouts:
			if layout != null and layout.changed.is_connected(_update_preview):
				layout.changed.disconnect(_update_preview)
		count_layouts = value
		for layout in count_layouts:
			if layout != null:
				layout.changed.connect(_update_preview)
		_update_preview()

@export_group("Wurf")
## So lange drehen sich die Würfel, bevor das Ergebnis erscheint
@export var roll_duration_ms := 700
## Umdrehungen je Sekunde beim Drehen
@export var spin_speed := 3.0
## So lange dauert das Einschwenken auf das Ergebnis (0 = sofort)
@export var settle_ms := 120
## So lange liegt der Würfel nach dem Einschwenken still, bevor der Ergebnistext kommt
@export var result_pause_ms := 300
## Neigung (nach hinten) und Drehung (seitlich) des Würfels beim Ergebnis, damit er räumlich wirkt
@export var result_tilt_degrees := 15.0:
	set(value):
		result_tilt_degrees = value
		_update_preview()
@export var result_turn_degrees := 15.0:
	set(value):
		result_turn_degrees = value
		_update_preview()
## Vergrößerung, wenn das Ergebnis erscheint (1 = keine)
@export var result_zoom := 1.15:
	set(value):
		result_zoom = value
		_update_preview()
## Würfelgeräusch im Klangkatalog (Datei und Lautstärke dort) und Mindestabstand zweier Würfelklänge in
## Sekunden: gleichzeitige Würfe klingen einmal
const ROLL_SOUND := "fight_dice_throw"
const ROLL_SOUND_GAP := 0.15
## Würfelgeräusch beim Rollen (Ereignisse schalten es nach `Settings.check_dice_sound` ab)
var roll_sound := true
## Zufällige Tonhöhenabweichung des Würfelgeräuschs (0,08 = ±8 %)
@export_range(0.0, 0.5) var roll_pitch_variation := 0.08

@export_group("Bewegungsunschärfe")
@export var motion_blur := true
## Zahl der Nachbilder
@export_range(1, 12) var motion_blur_frames := 4
## Deckkraft des ersten Nachbilds
@export_range(0.0, 1.0) var motion_blur_strength := 0.35

@export_group("Ergebnistext")
@export var text_font: Font = preload("res://assets/eigen/fonts/Comfortaa.ttf"):
	set(value):
		text_font = value
		_apply_text_style()
@export var text_size := 16:
	set(value):
		text_size = value
		_apply_text_style()
@export var text_color := Color.WHITE:
	set(value):
		text_color = value
		_apply_text_style()
@export var text_outline_size := 6:
	set(value):
		text_outline_size = value
		_apply_text_style()
@export var text_outline_color := Color.BLACK:
	set(value):
		text_outline_color = value
		_apply_text_style()
## Verschiebung gegenüber der Fenstermitte (Pixel)
@export var text_offset := Vector2.ZERO:
	set(value):
		text_offset = value
		_apply_text_style()
## Kantenglättung statt Nearest-Neighbour (ohne: Schrift ohne Antialiasing)
@export var smooth_text := true:
	set(value):
		smooth_text = value
		_apply_text_style()
## Kritische Erfolge: Farbe und Chrom-Glanz (ein heller Streifen wandert schräg über den Text)
@export var critical_color := Color(1.0, 0.82, 0.3)
@export var critical_shine := true
## Dauer eines Glanzdurchgangs und Zahl der Durchgänge
@export var shine_ms := 600
@export var shine_sweeps := 2
@export var shine_material: ShaderMaterial = preload("res://combat/dice/chrome_shine_material.tres")
## Patzer: Farbe
@export var fumble_color := Color(1.0, 0.35, 0.3)
## Probe geschafft bzw. nicht geschafft: Farbe
@export var success_color := Color(0.65, 1.0, 0.6)
@export var failure_color := Color(1.0, 0.62, 0.58)
## Geschafft/nicht geschafft blinken leicht: an/aus, Dauer eines Blinkens und wie weit die Schrift dabei verblasst
@export var result_blink := true
@export var blink_ms := 420
@export_range(0.0, 1.0, 0.05) var blink_min_alpha := 0.55
## Einfederung: Start groß und durchsichtig, kurz unter Normalgröße, dann Normalgröße
@export var text_pop_ms := 220
@export var text_start_scale := 1.5
@export var text_undershoot_scale := 0.85

@export_group("Vorschau (nur Editor)")
@export var preview := false:
	set(value):
		preview = value
		_update_preview()
@export_enum("W6:6", "W20:20") var preview_sides := 20:
	set(value):
		preview_sides = value
		_update_preview()
@export_range(1, 9) var preview_count := 1:
	set(value):
		preview_count = value
		_update_preview()
## Augenzahl, die alle Vorschauwürfel zeigen
@export_range(1, 20) var preview_value := 20:
	set(value):
		preview_value = value
		_update_preview()
@export var preview_heroes := true:
	set(value):
		preview_heroes = value
		_update_preview()
## Ergebnistext der Vorschau, z. B. „geschafft!“, „+4“, „9 Schaden!“ (leer = keiner)
@export var preview_text := "geschafft!":
	set(value):
		preview_text = value
		_update_preview()
## Stil des Vorschautexts (Kritisch zeigt den Glanz in der Mitte des Durchgangs)
@export var preview_style := Style.NORMAL:
	set(value):
		preview_style = value
		_update_preview()

## Wer würfelt (Name der Figur, leer = ungenannt; `open`)
var who := ""
## Ist die Seite der Helden am Zug (`open`)?
var heroes_act := true
## Signal, das die laufende Anzeige abkürzt (Vorgabe: der eigene Klick `skip_requested`)
var skip_signal := Signal()
## Ganzer Titel (`open`), angezeigt eingepasst (`_fit_title`)
var _title := ""
## Wurf der Titelzeile bei `formula_title`
var _formula := ""
var _dice: Array[Die3D] = []
var _base_size := 2.4
## Das laufende Blinken des Ergebnistexts
var _blink: Tween


func _ready() -> void:
	# Jedes Fenster färbt seinen eigenen Hintergrund
	%Background.add_theme_stylebox_override("panel", %Background.get_theme_stylebox("panel").duplicate())
	# Jedes Fenster hat seinen eigenen Glanz-Zustand
	if shine_material != null:
		shine_material = shine_material.duplicate()
	_ensure_layouts()
	_apply_text_style()
	_update_preview()
	if skip_signal.is_null():
		skip_signal = skip_requested


## Fenster zeigen: Titel, Farbe der handelnden Seite, wer würfelt (`who_name`); Ergebnis und Würfel leeren
func open(title_text: String, heroes_side: bool, who_name := "") -> void:
	heroes_act = heroes_side
	who = who_name
	_set_side(heroes_side)
	_title = title_text
	_formula = ""
	%Callout.text = ""
	_clear()
	_resize(1)
	show()
	opened.emit()


## Titel der Handlung („Attacke“, „Schaden“ …), wie er `open` übergeben wurde
func title() -> String:
	return _title


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		skip_requested.emit()


## Würfelt sichtbar: `values.size()` Würfel mit `sides` Seiten zeigen am Ende `values`
func roll(sides: int, values: Array[int]) -> void:
	%Callout.text = ""
	_formula = ("W%d" % sides) if values.size() == 1 else ("%dW%d" % [values.size(), sides])
	_place_dice(sides, values.size())
	for die in _dice:
		if motion_blur:
			die.set_motion_blur(motion_blur_frames, motion_blur_strength, die_color)
		die.start_spin(spin_speed * randf_range(0.85, 1.15))
	# Rollen mehrere Fenster zugleich (Attacke und Parade), klingt nur ein Wurf
	if roll_sound:
		Audio.play_sound(ROLL_SOUND, 1.0 + randf_range(-roll_pitch_variation, roll_pitch_variation), ROLL_SOUND_GAP)
	# Ein Klick springt gleich zum liegenden Ergebnis (ohne Einschwenken und Pause)
	var skipped := await SkipWait.seconds(self, roll_duration_ms / 1000.0, skip_signal)
	var tween: Tween = null if skipped else create_tween().set_parallel()
	for i in _dice.size():
		var die := _dice[i]
		die.stop_spin()
		var target := Quaternion(die.result_basis(values[i], result_tilt_degrees, result_turn_degrees))
		if settle_ms <= 0 or tween == null:
			die.basis = Basis(target)
		else:
			var start := die.basis.get_rotation_quaternion()
			tween.tween_method(func(t: float) -> void: die.basis = Basis(start.slerp(target, t)),
					0.0, 1.0, settle_ms / 1000.0)
	if tween == null:
		%Camera.size = _base_size / result_zoom
		return
	tween.tween_property(%Camera, "size", _base_size / result_zoom, maxf(settle_ms, 1) / 1000.0)
	if await SkipWait.tween(tween, skip_signal):
		return
	await SkipWait.seconds(self, result_pause_ms / 1000.0, skip_signal)


## Ergebnistext groß in der Fenstermitte zeigen, mit kurzer Federanimation; kritische Erfolge
## gold mit Chrom-Glanz, Patzer rot
func show_result(text: String, style := Style.NORMAL) -> void:
	var label: Label = %Callout
	if _blink != null:
		_blink.kill()
		_blink = null
	label.text = text
	_apply_style(style)
	label.pivot_offset = label.size / 2
	label.scale = Vector2.ONE * text_start_scale
	label.modulate.a = 0.0
	var tween := create_tween()
	var t := text_pop_ms / 1000.0
	tween.tween_property(label, "scale", Vector2.ONE * text_undershoot_scale, t * 0.6) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 1.0, t * 0.4)
	tween.tween_property(label, "scale", Vector2.ONE, t * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if style == Style.CRITICAL and critical_shine and shine_material != null:
		for i in shine_sweeps:
			tween.tween_method(_set_shine, 0.0, 1.0, shine_ms / 1000.0)
		tween.tween_callback(_set_shine.bind(-1.0))
	# Ein Klick zeigt den Text sofort in voller Größe (der Glanz entfällt)
	await SkipWait.tween(tween, skip_signal)
	# leichtes Blinken, solange das Fenster steht (läuft weiter, show_result kehrt gleich zurück)
	if style in [Style.SUCCESS, Style.FAILURE] and result_blink and blink_ms > 0 and is_inside_tree():
		_blink = create_tween().set_loops()
		_blink.tween_property(label, "modulate:a", blink_min_alpha, blink_ms / 2000.0).set_trans(Tween.TRANS_SINE)
		_blink.tween_property(label, "modulate:a", 1.0, blink_ms / 2000.0).set_trans(Tween.TRANS_SINE)


## Text der Probenergebnisse („geschafft!“/„nicht geschafft!“) mit seinem Stil
static func check_style(success: bool) -> Style:
	return Style.SUCCESS if success else Style.FAILURE


func _apply_style(style: Style) -> void:
	var label: Label = %Callout
	var color := text_color
	if style == Style.CRITICAL:
		color = critical_color
	elif style == Style.FUMBLE:
		color = fumble_color
	elif style == Style.SUCCESS:
		color = success_color
	elif style == Style.FAILURE:
		color = failure_color
	label.add_theme_color_override("font_color", color)
	label.material = shine_material if style == Style.CRITICAL and critical_shine else null
	_set_shine(-1.0)


func _set_shine(progress: float) -> void:
	if shine_material != null:
		shine_material.set_shader_parameter("progress", progress)
		shine_material.set_shader_parameter("extent", %Callout.size)


func _set_side(heroes: bool) -> void:
	(%Background.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = hero_color if heroes else enemy_color


## Fehlende Einstellungen je Anzahl mit Vorgaben anlegen
func _ensure_layouts() -> void:
	if count_layouts.size() >= 9:
		return
	const DEFAULTS := [[16, 11, 1.0], [14, 10, 1.15], [13, 9, 1.05], [14, 10, 1.15], [13, 9, 1.05],
			[11, 7, 1.0], [11, 7, 1.0], [11, 7, 1.0], [11, 7, 1.0]]
	var layouts := count_layouts.duplicate()
	for i in range(layouts.size(), 9):
		layouts.append(DiceCountLayout.create(DEFAULTS[i][0], DEFAULTS[i][1], DEFAULTS[i][2]))
	count_layouts = layouts


func _layout(count: int) -> DiceCountLayout:
	_ensure_layouts()
	return count_layouts[count - 1] if count_layouts[count - 1] != null else DiceCountLayout.new()


## Titel einpassen: „Name: Talent N“ zu breit → den Namen mit „…“ kürzen, das Talent bleibt ganz; reicht auch das
## nicht oder hat der Titel keinen Namen, kürzt das Label selbst am Ende
func _fit_title() -> void:
	var label: Label = %Title
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var width := size.x - 2.0
	var fits := func(candidate: String) -> bool: return font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size).x <= width
	var full := _formula if formula_title else _title
	var text := full
	var colon := full.find(": ")
	if colon > 0 and not fits.call(text):
		var person := full.left(colon)
		var rest := full.substr(colon)
		while person.length() > 1 and not fits.call(person + "…" + rest):
			person = person.left(-1).strip_edges()
		text = person + "…" + rest
	label.text = text


## Fenstergröße für `count` Würfel; liefert die Größe des Würfelbereichs
func _resize(count: int) -> Vector2:
	var edge := single_size if count <= 1 else multi_size
	custom_minimum_size = Vector2(edge, edge)
	size = custom_minimum_size
	_fit_title()
	return Vector2(edge - 2, edge - TITLE_ROW - 1)


## Würfel anlegen und nach LAYOUTS bzw. den eigenen Lagen anordnen; Kamera passend zur Fenstergröße
func _place_dice(sides: int, count: int) -> void:
	_clear()
	count = clampi(count, 1, 9)
	var layout := _layout(count)
	var view := _resize(count)
	var extent := CELL * single_extent if count == 1 else 3 * CELL
	_base_size = maxf(extent, extent * view.y / view.x)
	%Camera.size = _base_size
	%Viewport.msaa_3d = Viewport.MSAA_4X if smooth_dice else Viewport.MSAA_DISABLED
	%View.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth_dice else CanvasItem.TEXTURE_FILTER_NEAREST
	var cells: Array = Array(layout.positions) if layout.positions.size() == count else LAYOUTS[count]
	for cell in cells:
		var die := Die3D.new()
		die.body_color = die_color
		die.number_color = number_color
		die.font = _font(number_font, smooth_dice)
		die.font_size = layout.d20_font_size if sides == 20 else layout.d6_font_size
		die.pixel_size = _base_size / view.y
		die.smooth = smooth_dice
		die.pips = d6_pips
		die.pip_size = pip_size
		die.pip_spread = pip_spread
		die.build(sides, layout.die_scale * (d6_size if sides == 6 else 1.0))
		var grid: Vector2 = (cell - Vector2.ONE) * layout.spacing if count > 1 else Vector2.ZERO
		grid += layout.offset
		die.position = Vector3(grid.x * CELL, -grid.y * CELL, 0)
		%Dice.add_child(die)
		_dice.append(die)


## Schrift mit bzw. ohne Kantenglättung
func _font(font: Font, smooth: bool) -> Font:
	if font is FontFile and not smooth:
		var hard: FontFile = font.duplicate()
		hard.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		return hard
	return font


func _apply_text_style() -> void:
	if not is_node_ready():
		return
	var label: Label = %Callout
	label.add_theme_font_override("font", _font(text_font, smooth_text))
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_constant_override("outline_size", text_outline_size)
	label.add_theme_color_override("font_outline_color", text_outline_color)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth_text else CanvasItem.TEXTURE_FILTER_NEAREST
	label.offset_left = text_offset.x
	label.offset_right = text_offset.x
	label.offset_top = text_offset.y
	label.offset_bottom = text_offset.y
	label.pivot_offset = label.size / 2


func _clear() -> void:
	for die in _dice:
		die.queue_free()
	_dice.clear()
	if is_node_ready():
		%Camera.size = _base_size


## Editor: Würfel in Ergebnislage und den Vorschautext zeigen, damit sich alles abstimmen lässt
func _update_preview() -> void:
	if not Engine.is_editor_hint() or not is_node_ready():
		return
	_clear()
	%Callout.text = ""
	if not preview:
		_resize(1)
		return
	_set_side(preview_heroes)
	_place_dice(preview_sides, preview_count)
	var value := clampi(preview_value, 1, preview_sides)
	for die in _dice:
		die.basis = die.result_basis(value, result_tilt_degrees, result_turn_degrees)
	%Camera.size = _base_size / result_zoom
	%Callout.text = preview_text
	%Callout.scale = Vector2.ONE
	%Callout.modulate.a = 1.0
	_apply_style(preview_style)
	if preview_style == Style.CRITICAL:
		_set_shine(0.5)
