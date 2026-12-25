class_name EventScene
extends ColorRect
## Szene eines Ereignisses mit großem Bild (Medien-Knoten „Animation“ mit `scene`): Die BOB-Animation steht bildfüllend auf
## Schwarz, die Texte und Antworten des Ereignisses erscheinen darunter statt in Fenstern – wie im Original beim Treffen mit
## den Phexgeweihten (PT10, PHEXFIN.BOB). Sie bleibt offen, bis das Ereignis endet oder ein Kampf beginnt.
##
## Ein Text mit Sprachprobe bleibt stehen, bis sie verklungen ist, einer ohne so lange wie in den Ereignisfenstern
## (`Settings.text_duration`). Linksklick oder Enter blättert weiter, Esc oder Rechtsklick springt zur nächsten Auswahl.
##
##     var scene := EventScene.new()
##     Ui.add_child(scene)
##     scene.open("PHEXFIN")
##     var answer: int = await scene.show_text("Was tut Ihr?", [{"text": "Gehen"}], false)

signal _done(index: int)

const SCREEN := Vector2(640, 360)
## Höhe des Streifens für Texte und Antworten unter dem Bild
const TEXT_HEIGHT := 70.0
## Mit erweiterter Bildfläche ist das Bild so groß wie die 3D-Ansicht (Pixel 1:1), der Streifen entsprechend höher
const EXTENDED_AREA := Vector2(460, 258)
const MARGIN := 24
## Ocker wie im Original
const TEXT_COLOR := Color(0.89, 0.64, 0.28)
const FADE_SECONDS := 0.4
## Heller als so viel (0–1) gehört eine Zeile zum Bild; PHEXFIN hat oben und unten schwarze Balken
const BLACK := 0.05

var bob := BobPlayer.new()
var _label := Label.new()
var _options := VBoxContainer.new()
var _waiting := false
var _choosing := false
var _cancelable := false
## Nach Esc: Texte überspringen bis zur nächsten Auswahl
var _skipping := false


func _ready() -> void:
	ModalShield.guard(self)
	color = Color.BLACK
	size = SCREEN
	theme = load("res://ui/themes/popup_theme.tres")
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL


## Das Bild zeigen und einblenden; false, wenn es die Animation nicht gibt
func open(bob_file: String) -> bool:
	var picture := Control.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.clip_contents = true
	add_child(picture)
	picture.add_child(bob)
	if not BobPlayer.extension(bob_file).is_empty():
		picture.size = EXTENDED_AREA
		if not bob.show_in(EXTENDED_AREA, bob_file, 1.0):
			return false
	else:
		if not bob.play(bob_file):
			return false
		var content := _content_rows(bob_file)
		var room := SCREEN.y - TEXT_HEIGHT
		bob.scale = Vector2.ONE * Settings.animation_scale(floorf(minf(SCREEN.x / bob.size.x, room / content.y)))
		picture.size = Vector2(bob.size.x, content.y) * bob.scale
		bob.position = Vector2(0, -content.x * bob.scale.y)
	var top := maxf(picture.size.y, SCREEN.y - TEXT_HEIGHT) if picture.size != EXTENDED_AREA else EXTENDED_AREA.y
	picture.position = ((Vector2(SCREEN.x, top) - picture.size) / 2).round()
	_build_text(top)
	grab_focus()
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, ^"modulate:a", 1.0, FADE_SECONDS)
	await tween.finished
	return true


## Text und Antworten mittig im Streifen unter dem Bild
func _build_text(top: float) -> void:
	var strip := MarginContainer.new()
	strip.position = Vector2(0, top)
	strip.size = Vector2(SCREEN.x, SCREEN.y - top)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override(&"margin_left", MARGIN)
	strip.add_theme_constant_override(&"margin_right", MARGIN)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override(&"font_color", TEXT_COLOR)
	_options.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_options.add_theme_constant_override(&"separation", 2)
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_label)
	column.add_child(_options)
	strip.add_child(column)
	add_child(strip)


## Text zeigen und warten; mit `options` ([{"text", "disabled", "tooltip"}]) danach die Antworten. Liefert den Index der
## Antwort, −1 ohne Antworten bzw. bei Abbruch. `spoken`: Zu diesem Text läuft gerade eine Sprachprobe.
func show_text(text: String, options: Array, cancelable := false, spoken := false) -> int:
	_label.text = text.replace("\r", " ").strip_edges()
	_label.visible = not text.is_empty()
	_clear_options()
	if not text.is_empty() and not _skipping:
		await _wait_text(spoken)
	if options.is_empty():
		return -1
	# Die Antworten brauchen den ganzen Streifen
	_label.hide()
	_skipping = false
	_choosing = true
	_cancelable = cancelable
	for i in options.size():
		var option: PopupOption = EventWindow.OPTION.instantiate()
		option.own_text = options[i].text
		option.disabled = options[i].get("disabled", false)
		option.tooltip_text = options[i].get("tooltip", "")
		option.pressed.connect(func() -> void: _done.emit(i))
		_options.add_child(option)
	var index: int = await _done
	_choosing = false
	_clear_options()
	return index


func _clear_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()


func _wait_text(spoken: bool) -> void:
	_waiting = true
	# Zeilen gibt es erst nach dem Umbruch
	await get_tree().process_frame
	var by_voice := spoken and Audio.is_speaking() and not Settings.muted
	var left := Settings.text_duration(_label.get_line_count())
	if left <= 0.0:
		left = INF
	while _waiting and (Audio.is_speaking() if by_voice else left > 0.0):
		await get_tree().process_frame
		left -= get_process_delta_time()
	_waiting = false
	if spoken:
		Audio.stop_speech()


func _gui_input(event: InputEvent) -> void:
	var skip: int = Ui.skip_of(event)
	if skip == Ui.Skip.NONE:
		return
	accept_event()
	if _choosing:
		if skip == Ui.Skip.CANCEL and _cancelable:
			_done.emit(-1)
	elif skip == Ui.Skip.HINT:
		Ui.show_skip_hint(self)
	else:
		_skipping = _skipping or skip == Ui.Skip.CANCEL
		_waiting = false


## Erste Zeile und Höhe des Bilds ohne die schwarzen Balken oben und unten
static func _content_rows(bob_file: String) -> Vector2:
	var image: Image = (load(BobPlayer.DIR % bob_file + "base.png") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	var first := -1
	var last := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).get_luminance() > BLACK:
				first = y if first < 0 else first
				last = y
				break
	return Vector2(maxi(first, 0), last - maxi(first, 0) + 1)
