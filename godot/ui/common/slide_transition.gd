class_name SlideTransition
extends RefCounted
## Wiederverwendbarer Seitenwechsel für Menüs und Fenster: die alte Seite gleitet zur Seite hinaus und
## blendet aus, die neue gleitet von der anderen Seite herein. Für zwei Controls an derselben Stelle (z. B.
## Panels in einem CenterContainer); danach ist `from` versteckt und wieder an seinem Platz. Bis zum Ende darf kein
## weiterer Wechsel derselben Seiten beginnen; der Aufrufer sperrt so lange (`GameMenu._slide`).
##
##     await SlideTransition.swap(main_panel, options_panel)            # vorwärts: neue Seite von rechts
##     await SlideTransition.swap(options_panel, main_panel, SlideTransition.BACK)

const FORWARD := 1
const BACK := -1
## Dauer in Sekunden und Weg in Pixeln (640×360-Raster)
const DURATION := 0.22
const DISTANCE := 40.0


static func swap(from: Control, to: Control, direction := FORWARD, duration := DURATION,
		distance := DISTANCE) -> void:
	to.show()
	# Container ordnen die neue Seite erst im nächsten Bild ein
	await to.get_tree().process_frame
	var from_position := from.position
	var to_position := to.position
	var offset := Vector2(distance * direction, 0.0)
	to.position = to_position + offset
	to.modulate.a = 0.0
	var tween := to.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(to, "position", to_position, duration)
	tween.tween_property(to, "modulate:a", 1.0, duration)
	tween.tween_property(from, "position", from_position - offset, duration)
	tween.tween_property(from, "modulate:a", 0.0, duration)
	await tween.finished
	from.hide()
	from.position = from_position
	from.modulate.a = 1.0
