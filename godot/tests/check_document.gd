extends Node
## Dokumente als ganzes Bild (`Ui.document`, Magistratsdokument und Sumpfrantzen-Schriftrolle): Bild nach
## screens/document_*.png, ein Tastendruck schließt es (echtes Rendering).
##
##     Godot --path godot res://tests/CheckDocument.tscn

## Läuft im Testläufer mit echtem Rendering (wartet auf gezeichnete Bilder)
const NEEDS_RENDERING := true

var _errors := 0


func _ready() -> void:
	for index in [319, 333]:
		var item := Database.item(index)
		_expect(item.document_image != null, "%s trägt sein Bild" % item.item_name)
		var done := [false]
		var shown := func() -> void:
			await Ui.document(item.document_image)
			done[0] = true
		shown.call()
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
				ProjectSettings.globalize_path("res://../screens/document_%d.png" % index))
		_expect(Ui.open_windows == 1 and not done[0], "Dokument %d steht" % index)
		var key := InputEventKey.new()
		key.keycode = KEY_SPACE
		key.pressed = true
		Ui.get_child(Ui.get_child_count() - 1).gui_input.emit(key)
		for i in 5:
			await get_tree().process_frame
		_expect(done[0] and Ui.open_windows == 0, "ein Tastendruck schließt es")
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _expect(ok: bool, text: String) -> void:
	print("%s %s" % ["ok    " if ok else "FEHLER", text])
	if not ok:
		_errors += 1
