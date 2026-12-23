extends Node
## ACE-Animationen der Spielabläufe (`AcePlayer`, Götteranimation GOD/GODDESS): Bilder laden, einmal
## abspielen, letztes Bild; Bild der Mitte nach screens/ace_god.png (echtes Rendering).
##
##     Godot --path godot res://tests/CheckAcePlayer.tscn

## Läuft im Testläufer mit echtem Rendering (wartet auf gezeichnete Bilder)
const NEEDS_RENDERING := true

var _errors := 0


func _ready() -> void:
	for animation in ["GOD", "GODDESS"]:
		var player := AcePlayer.new()
		var holder := ColorRect.new()
		holder.color = Color(0.2, 0.2, 0.3)
		holder.size = Vector2(160, 160)
		holder.add_child(player)
		add_child(holder)
		var done := [false]
		var shot := false
		player.finished.connect(func() -> void: done[0] = true)
		player.play(animation, 60.0)
		for i in 400:
			await get_tree().process_frame
			if player._index >= 20 and animation == "GOD" and not shot:
				shot = true
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(
						ProjectSettings.globalize_path("res://../screens/ace_god.png"))
			if done[0]:
				break
		_expect(done[0] and player._frames.size() > 50, "%s: %d Bilder abgespielt" % [animation, player._frames.size()])
		holder.queue_free()
		await get_tree().process_frame
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _expect(ok: bool, text: String) -> void:
	if text.is_empty():
		return
	print("%s %s" % ["ok    " if ok else "FEHLER", text])
	if not ok:
		_errors += 1
