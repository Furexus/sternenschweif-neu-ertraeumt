extends Node
## Zwischensequenzen der DSA-Ereignisse (`CutscenePlayer`, `docs/regeln/ZWISCHENSEQUENZEN.md`): Daten vorhanden, Abfolge
## der Untertitel jeder Sequenz und Variante (beschleunigt abgespielt), Abbruch per Esc; je Sequenz ein Bild nach
## screens/cutscene_<Sequenz>.png (echtes Rendering).
##
##     Godot --path godot res://tests/CheckCutscenes.tscn

## Läuft im Testläufer mit echtem Rendering (Bilder)
const NEEDS_RENDERING := true
## [Sequenz, Variante, Szene, Bild, Zeile] der Bilder
const STILLS := [
	["kvirasim_elsurion", 0, 0, 10, 0], ["kvirasim_alatzer", 0, 0, 10, 2], ["gashok_lynch_mob", 1, 7, 3, 0],
	["first_inn_dream", 0, 5, 3, -1], ["black_mages", 0, 0, 10, 1],
]

var _errors := 0


func _ready() -> void:
	CutscenePlayer.speed = 400.0
	for sequence in ["kvirasim_elsurion", "kvirasim_alatzer", "gashok_lynch_mob", "first_inn_dream", "black_mages"]:
		_expect(CutscenePlayer.exists(sequence), "Sequenz %s vorhanden" % sequence)
	await _check_lines("kvirasim_elsurion", 0, _texts("SEQUENCE", range(0, 9)))
	await _check_lines("kvirasim_alatzer", 0, _texts("SEQUENCE", range(10, 18)))
	await _check_lines("gashok_lynch_mob", 0, _texts("SEQUENCE", [20, 23, 24, 25, 26, 27]))
	await _check_lines("gashok_lynch_mob", 1, _texts("SEQUENCE", [20, 23, 24, 25, 26, 28, 29]))
	await _check_lines("first_inn_dream", 0, _texts("ADEPT", range(18)))
	await _check_lines("black_mages", 0, _texts("SEQUENCE", [30, 31, 32]))
	await _check_lines("black_mages", 1, _texts("SEQUENCE", [36]))
	await _check_lines("black_mages", 2, _texts("SEQUENCE", [37]))
	await _check_abort()
	CutscenePlayer.speed = 1.0
	for still: Array in STILLS:
		await _still(still)
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


static func _texts(file: String, numbers: Array) -> Array[String]:
	var out: Array[String] = []
	for n: int in numbers:
		out.append(NltTexts.text(file, n).replace("\r", " ").strip_edges())
	return out


## Die Sequenz beschleunigt abspielen und die gezeigten Untertitel (ohne leere) mit `expected` vergleichen
func _check_lines(sequence: String, variant: int, expected: Array[String]) -> void:
	var player := CutscenePlayer.new()
	add_child(player)
	var shown: Array[String] = []
	player.subtitle_changed.connect(func(text: String) -> void:
		if not text.is_empty():
			shown.append(text))
	var done := [false]
	player.finished.connect(func() -> void: done[0] = true)
	player.play(sequence, variant)
	for i in 6000:
		if done[0]:
			break
		await get_tree().process_frame
	_expect(done[0], "%s/%d läuft durch" % [sequence, variant])
	_expect(shown == expected, "%s/%d: %d Untertitel in der Reihenfolge des Originals" % [sequence, variant, expected.size()])
	if shown != expected:
		for i in maxi(shown.size(), expected.size()):
			print("    %d: %s | %s" % [i, shown[i].left(40) if i < shown.size() else "-", expected[i].left(40) if i < expected.size() else "-"])
	player.queue_free()
	await get_tree().process_frame


func _check_abort() -> void:
	var player := CutscenePlayer.new()
	add_child(player)
	var done := [false]
	player.finished.connect(func() -> void: done[0] = true)
	CutscenePlayer.speed = 1.0
	player.play("first_inn_dream")
	await get_tree().process_frame
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	# Eine andere Taste spult nicht vor, sondern zeigt den Hinweis oben links (PT17)
	var other := InputEventKey.new()
	other.keycode = KEY_SPACE
	other.pressed = true
	player._gui_input(other)
	var hint := player.get_node_or_null(^"SkipHint") as Label
	_expect(not player._skip_shot and hint != null and hint.modulate.a == 1.0, "Leertaste: Hinweis statt Vorspulen")
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	_expect(Ui.skip_of(enter) == Ui.Skip.NEXT and Ui.skip_of(escape) == Ui.Skip.CANCEL, "Enter spult vor, Esc bricht ab")
	player._gui_input(escape)
	for i in 30:
		if done[0]:
			break
		await get_tree().process_frame
	_expect(done[0], "Esc bricht die Sequenz ab")
	player.queue_free()
	CutscenePlayer.speed = 400.0


func _still(still: Array) -> void:
	var player := CutscenePlayer.new()
	add_child(player)
	_expect(player.still(still[0], still[1], still[2], still[3], still[4]), "Standbild %s" % still[0])
	if still[0] == "first_inn_dream":
		player._subtitle.text = player.dream_sentence(13)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
			ProjectSettings.globalize_path("res://../screens/cutscene_%s.png" % still[0]))
	player.queue_free()
	await get_tree().process_frame


func _expect(ok: bool, text: String) -> void:
	print("%s %s" % ["ok    " if ok else "FEHLER", text])
	if not ok:
		_errors += 1
