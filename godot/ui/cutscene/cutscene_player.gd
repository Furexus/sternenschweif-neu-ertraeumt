class_name CutscenePlayer
extends Control
## Spielt eine Zwischensequenz der DSA-Ereignisse ab (`docs/regeln/ZWISCHENSEQUENZEN.md`): Ankunft in Kvirasim
## (`kvirasim_elsurion`, `kvirasim_alatzer`), Lynchmob in Gashok (`gashok_lynch_mob`), Traum der ersten Herbergsnacht
## (`first_inn_dream`) und die Schwarzmagier (`black_mages`). Ablauf und Bilder kommen aus `tools/zwischensequenzen_godot.py`
## (`assets/nlt/cutscenes/cutscenes.json`), die BOB-Bilder aus `tools/gebaeude_godot.py`.
##
## Das Bild des Originals (320 × 200) steht bildschirmhoch in der Mitte; darüber liegt der Rahmen (FRAME.AIF bzw.
## ADFRAME.AIF), darunter laufen die Untertitel mit der Sprache der CD-Fassung. Ein Linksklick (oder Leertaste/Eingabe)
## springt zur nächsten Szene bzw. Zeile, Esc oder Rechtsklick bricht die ganze Sequenz ab.
##
##     var player := CutscenePlayer.new()
##     add_child(player)
##     await player.play("gashok_lynch_mob", 1)

signal finished
## Ein neuer Untertitel (auch leer, wenn eine Zeile nur gesprochen wird); für Prüfungen
signal subtitle_changed(text: String)

const DIR := "res://assets/nlt/cutscenes/"
const DATA := DIR + "cutscenes.json"
const BOB_DIR := "res://assets/nlt/bob/"
const STAGE := Vector2(320, 200)
const SCREEN := Vector2(640, 360)
## Bei Bedarf geladen statt vorgeladen (G18.11 c): ohne `nlt.pck` darf das Laden der Skripte nichts Erzeugtes anfassen
static var THEME: Theme:
	get:
		return load("res://ui/themes/popup_theme.tres")
## Länge eines Takts der ACE-Bilder (Standzeit `delay` je Bild). Vermutung: BIOS-Zeitgeber 18,2 Hz; damit passen die
## Bildmarken des Traums ungefähr zur Länge der Sprachproben.
const ACE_TICK := 1.0 / 18.2
## Standzeit einer Zeile ohne Sprache: mindestens so lange, sonst je Zeichen (Kvirasim ohne CD: 200 Takte)
const LINE_MIN_SECONDS := 2.8
const LINE_SECONDS_PER_CHAR := 0.06
## Ein- und Ausblenden der ganzen Sequenz
const FADE_SECONDS := 0.4
## Traum: Abstand zwischen dem Ende des letzten Satzes einer Szene und dem nächsten Bild (PT36)
const VOICE_GAP_SECONDS := 0.5

## Prüfszenen beschleunigen die Wiedergabe (ein Vielfaches der Abspielgeschwindigkeit)
static var speed := 1.0
static var _data: Dictionary = {}

var _stage := Control.new()
var _content := Control.new()
## Fenster im Rahmen: der Inhalt ragt nicht über den Rahmen hinaus (Nutzerbefund 21.11.2026, Gashok)
var _window := Control.new()
var _frame := TextureRect.new()
var _subtitle := Label.new()
var _sequence: Dictionary = {}
var _voice: AudioStreamPlayer = null
## Musik der laufenden Szene (für `_advance_music`)
var _music: MusicTrack = null
var _skip_shot := false
var _skip_all := false


## Gibt es die Sequenz `sequence` (Export vorhanden)?
static func exists(sequence: String) -> bool:
	return _load_data().get("sequences", {}).has(sequence)


static func _load_data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


func _init() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = SCREEN
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	# Das Original-Bild bildschirmhoch (Faktor 1,8), waagerecht in der Mitte
	var scale_factor := Settings.animation_scale(minf(SCREEN.x / STAGE.x, SCREEN.y / STAGE.y))
	_stage.size = STAGE
	_stage.scale = Vector2.ONE * scale_factor
	_stage.position = ((SCREEN - STAGE * scale_factor) / 2.0).round()
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	add_child(_stage)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.clip_contents = true
	_window.size = STAGE
	_stage.add_child(_window)
	_window.add_child(_content)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_frame)
	_subtitle.theme = THEME
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.add_theme_color_override(&"font_shadow_color", Color.BLACK)
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle)


## Die Sequenz `sequence` in der Variante `variant` abspielen (Gashok: 0 ohne, 1 mit Dokument; Schwarzmagier: 0 Forderung,
## 1 herausgegeben, 2 verweigert); kehrt am Ende zurück. false, wenn es sie nicht gibt.
func play(sequence: String, variant := 0) -> bool:
	_sequence = _load_data().get("sequences", {}).get(sequence, {})
	var variants: Array = _sequence.get("variants", [])
	if variants.is_empty():
		push_warning("CutscenePlayer: %s fehlt (python tools/zwischensequenzen_godot.py)" % sequence)
		return false
	var shots: Array = variants[clampi(variant, 0, variants.size() - 1)]
	_setup_layout()
	var music: MusicTrack = MusicTrack.by_id(int(_sequence.music)) if _sequence.get("music") != null else null
	_music = music
	if music != null:
		Music.push(music)
	grab_focus()
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE_SECONDS / speed)
	for shot: Dictionary in shots:
		if _skip_all:
			break
		_skip_shot = false
		if shot.has("ace"):
			await _play_ace(shot)
		else:
			await _play_bob(shot)
	_stop_voice()
	if not _skip_all:
		tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS / speed)
		await tween.finished
	if music != null:
		Music.pop()
	finished.emit()
	return true


## Ein Standbild für Prüfungen: Szene `shot` der Variante `variant` mit Bild `frame` und dem Untertitel `line` (nur BOB-
## bzw. Gashok-Szenen; -1 = keiner)
func still(sequence: String, variant: int, shot: int, frame: int, line := -1) -> bool:
	_sequence = _load_data().get("sequences", {}).get(sequence, {})
	var variants: Array = _sequence.get("variants", [])
	if variants.is_empty():
		return false
	var shots: Array = variants[clampi(variant, 0, variants.size() - 1)]
	var data: Dictionary = shots[clampi(shot, 0, shots.size() - 1)]
	_setup_layout()
	if data.has("ace"):
		var layers := _build_ace(data)
		_show_ace_frame(layers, frame)
		if line >= 0 and data.get("line") != null:
			_show_text(data.line)
	else:
		var lines: Array = data.lines
		var bob := _build_bob(data, lines[clampi(maxi(line, 0), 0, lines.size() - 1)])
		bob.set(&"_time", frame * 0.1)
		if line >= 0:
			_show_text(lines[clampi(line, 0, lines.size() - 1)])
	return true


## Ein Traumsatz für Prüfungen: Nummer `n` (Bildmarke + 4 · Szenenzähler, Sprungtabelle)
func dream_sentence(n: int) -> String:
	var sentence: Variant = _sequence.get("sentences", {}).get(str(n))
	return _line_text(sentence) if sentence is Dictionary else ""


func _setup_layout() -> void:
	var frame_name: Variant = _sequence.get("frame")
	_frame.texture = load(DIR + str(frame_name) + ".png") if frame_name != null else null
	var window := frame_window(_frame.texture)
	_window.position = window.position
	_window.size = window.size
	_content.position = -window.position
	var rect: Array = _sequence.get("subtitle_rect", [20, 174, 280, 24])
	_subtitle.position = _stage.position + Vector2(rect[0], rect[1]) * _stage.scale
	_subtitle.size = Vector2(rect[2], rect[3]) * _stage.scale
	_subtitle.text = ""


## Die durchsichtige Innenfläche des Rahmens (von der Mitte aus gefüllt), ohne Rahmen die ganze Bühne
static func frame_window(texture: Texture2D) -> Rect2:
	if texture == null:
		return Rect2(Vector2.ZERO, STAGE)
	var image := texture.get_image()
	if image == null or image.is_empty():
		return Rect2(Vector2.ZERO, STAGE)
	if image.is_compressed():
		image.decompress()
	var width := image.get_width()
	var height := image.get_height()
	var start := Vector2i(width >> 1, height >> 1)
	if image.get_pixelv(start).a >= 0.5:
		return Rect2(Vector2.ZERO, STAGE)
	var seen := PackedByteArray()
	seen.resize(width * height)
	var low := start
	var high := start
	var todo: Array[Vector2i] = [start]
	seen[start.y * width + start.x] = 1
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		low = low.min(at)
		high = high.max(at)
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := at + step
			if next.x < 0 or next.y < 0 or next.x >= width or next.y >= height or seen[next.y * width + next.x] == 1:
				continue
			seen[next.y * width + next.x] = 1
			if image.get_pixelv(next).a < 0.5:
				todo.append(next)
	return Rect2(Vector2(low), Vector2(high - low + Vector2i.ONE))


func _gui_input(event: InputEvent) -> void:
	var skip: int = Ui.skip_of(event)
	if skip == Ui.Skip.NONE:
		return
	if skip == Ui.Skip.CANCEL:
		_skip_all = true
	if skip == Ui.Skip.HINT:
		Ui.show_skip_hint(self)
	else:
		_skip_shot = true
	accept_event()


# --- ACE-Szenen (Gashok, Traum) ---------------------------------------------------------------------------------------

## Hintergrund und je Gruppe eine Bildfläche; liefert {"groups": [{"rect", "frames", "loop", "data"}], "ace": Daten}
func _build_ace(shot: Dictionary) -> Dictionary:
	_clear_content()
	var ace_name := str(shot.ace)
	var ace: Dictionary = _data.aces.get(ace_name, {})
	var dir := DIR + ace_name + "/"
	var background := TextureRect.new()
	background.texture = load(dir + "bg.png")
	background.position = Vector2(shot.background_at[0], shot.background_at[1])
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(background)
	var groups: Array = []
	var positions: Array = shot.groups
	for gi in mini(positions.size(), (ace.groups as Array).size()):
		var group: Dictionary = ace.groups[gi]
		var frames: Array[Texture2D] = []
		for i in (group.frames as Array).size():
			frames.append(load(dir + "g%d_%03d.png" % [gi, i]))
		var rect := TextureRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.add_child(rect)
		groups.append({"rect": rect, "frames": frames, "data": group, "at": Vector2(positions[gi][0], positions[gi][1])})
	return {"groups": groups, "ace": ace}


func _show_ace_frame(layers: Dictionary, index: int) -> void:
	for group: Dictionary in layers.groups:
		var count: int = (group.frames as Array).size()
		var i := index % count
		group.rect.texture = group.frames[i]
		group.rect.position = group.at + Vector2(group.data.frames[i].dx, group.data.frames[i].dy)
		group.rect.size = group.rect.texture.get_size()


func _play_ace(shot: Dictionary) -> void:
	var layers := _build_ace(shot)
	if shot.get("clear_before", false):
		_subtitle.text = ""
	if shot.get("line") != null:
		_say(shot.line)
	if shot.get("sound") != null:
		Audio.play_fx(int(shot.sound))
	var delay: int = int(shot.delay) if shot.get("delay") != null else int(layers.ace.get("delay", 4))
	var frame_seconds := maxf(1, delay) * ACE_TICK
	var main: Dictionary = layers.groups[0]
	var count: int = (main.frames as Array).size()
	var looping: bool = main.data.loop
	var passes := maxi(1, int(shot.get("repeat", 0))) if looping else 1
	var end_sum := int(shot.get("end_marker_sum", 0))
	var counter := int(shot.get("counter", -1))
	var sentences: Dictionary = _sequence.get("sentences", {})
	var last_sentence := 0
	# Traum: der letzte Satz, den diese Szene sprechen kann; ist er gesprochen, wechselt das Bild kurz nach dem Ende der
	# Sprachprobe statt nach allen Durchläufen (Nutzerwunsch 19.12.2026, Playtest PT36)
	var final_sentence := 0
	if counter >= 0 and not sentences.is_empty():
		for frame: Dictionary in main.data.frames:
			var n := int(frame.marker) + 4 * counter
			if int(frame.marker) != 0 and n > 1 and sentences.has(str(n)):
				final_sentence = maxi(final_sentence, n)
	for pass_number in range(1, passes + 1):
		for i in count:
			if _skip_shot or _skip_all:
				# übersprungen: die restlichen Bilder dieses und der folgenden Durchläufe in der Musik nachholen
				if not _skip_all:
					_advance_music(((count - i) + (passes - pass_number) * count) * frame_seconds / speed)
				break
			_show_ace_frame(layers, i)
			var marker: int = int(main.data.frames[i].marker)
			if marker != 0 and end_sum > 0 and marker + pass_number >= end_sum:
				# Schluss, wenn Bildmarke + Durchlauf 24 erreicht (Vermutung zur Bedeutung)
				passes = 0
				break
			if marker != 0 and counter >= 0 and not sentences.is_empty():
				# Traum: Marken 1/2 nur im ersten Durchlauf, ab 3 erst ab dem
				# zweiten; die Nummer n = Marke + 4 · A zählt nur, wenn sie größer ist als die vorige
				var n := marker + 4 * counter
				if ((marker <= 2 and pass_number == 1) or (marker >= 3 and pass_number >= 2)) and n > last_sentence:
					last_sentence = n
					await _dream_marker(n, sentences)
			await _wait(frame_seconds)
			if final_sentence > 0 and last_sentence >= final_sentence and _voice != null and not _voice.playing \
					and not Settings.muted:
				await _wait(VOICE_GAP_SECONDS)
				passes = 0
				break
		if passes == 0 or _skip_shot or _skip_all:
			break
	# Gashok: die nächste Szene erst, wenn der Rufer ausgesprochen hat
	if shot.get("line") != null:
		await _wait_voice()


func _dream_marker(n: int, sentences: Dictionary) -> void:
	if n == 1:
		# n = 1 liefert −1, das Original spielt dann ein Geräusch (Traum: 0x84)
		_subtitle.text = ""
		if _sequence.get("clear_sound") != null:
			Audio.play_fx(int(_sequence.clear_sound))
		return
	if not sentences.has(str(n)):
		return
	await _wait_voice()
	_say(sentences[str(n)])


# --- BOB-Szenen (Kvirasim, Schwarzmagier) -----------------------------------------------------------------------------

func _build_bob(shot: Dictionary, line: Dictionary) -> BobPlayer:
	_clear_content()
	var bob := BobPlayer.new()
	bob.position = Vector2(shot.at[0], shot.at[1])
	_content.add_child(bob)
	bob.play(str(line.get("bob", shot.bob)), int(shot.get("script", 0)))
	return bob


func _play_bob(shot: Dictionary) -> void:
	var bob: BobPlayer = null
	for line: Dictionary in shot.lines:
		if _skip_all:
			break
		_skip_shot = false
		var file := str(line.get("bob", shot.bob))
		if bob == null or bob.bob_name != file:
			bob = _build_bob(shot, line)
		_say(line)
		if _voice != null and not Settings.muted:
			await _wait_voice()
		else:
			await _wait(maxf(LINE_MIN_SECONDS, _subtitle.text.length() * LINE_SECONDS_PER_CHAR))
	_subtitle.text = ""


# --- Text, Sprache, Warten --------------------------------------------------------------------------------------------

## Untertitel zeigen und die Sprachprobe starten (`speech_female`: Stimme einer Frau, wenn der erste Held eine ist)
func _say(line: Dictionary) -> void:
	_subtitle.text = _line_text(line)
	subtitle_changed.emit(_subtitle.text)
	_stop_voice()
	if not line.has("speech"):
		return
	var index := int(line.speech)
	if line.has("speech_female") and GameState.active().has_members() \
			and GameState.active().members[0].uses_female_forms():
		index = int(line.speech_female)
	_voice = Audio.play_speech(index, line.get("cd", false))


func _show_text(line: Dictionary) -> void:
	_subtitle.text = _line_text(line)


static func _line_text(line: Dictionary) -> String:
	var ref: Variant = line.get("text")
	if ref == null:
		return ""
	return NltTexts.text(str(ref[0]), int(ref[1])).replace("\r", " ").strip_edges()


func _wait_voice() -> void:
	while _voice != null and _voice.playing and not Settings.muted and not _skip_shot and not _skip_all:
		await get_tree().process_frame
	# Übersprungen: die Musik springt um den Rest der Sprachprobe weiter, damit sie wieder zum Bild passt
	if _skip_shot and not _skip_all and _voice != null and _voice.playing and _voice.stream != null:
		_advance_music(_voice.stream.get_length() - _voice.get_playback_position())


func _stop_voice() -> void:
	if _voice != null and _voice.playing:
		_voice.stop()
	_voice = null


func _wait(seconds: float) -> void:
	var left := seconds / speed
	while left > 0.0 and not _skip_shot and not _skip_all:
		await get_tree().process_frame
		left -= get_process_delta_time()
	if _skip_shot and not _skip_all:
		_advance_music(left)


## Übersprungene Zeit in der Musik nachholen (Erweiterung des Ports: das Original lässt die Musik weiterlaufen, sie passt
## danach nicht mehr zum Bild). Nur die Musik der Szene selbst; ein Abbruch der ganzen Szene (Esc) braucht es nicht.
func _advance_music(seconds: float) -> void:
	if seconds > 0.0 and _music != null and Music.current == _music:
		Music.skip_ahead(seconds)


func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()
		_content.remove_child(child)
