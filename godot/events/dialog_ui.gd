class_name DialogUi
extends EventUi
## Fenster eines Gesprächs (`DialogRunner`, G6.6): Texte ohne Antworten sind die Antwort der Person und stehen
## im Gesprächsfenster (`DialogTalk`) unter der Frage; Texte mit Antworten (Dialogbäume) zeigen die Antworten der
## Helden dort zur Wahl. Alle übrigen Fenster (Zahlen, Heldenwahl, Proben) kommen wie im Ereignis darüber; für
## Kampf, Heldenansicht und eigene Szenen tritt das Gesprächsfenster zur Seite.

var talk: DialogTalk
## Das Gespräch wurde in einer Auswahl abgebrochen (Menü „Gespräch abbrechen“ oder Esc)
var aborted := false


func _init(window: DialogTalk) -> void:
	talk = window


func show_text(_title: String, text: String, _image: Dictionary, options: Array, cancelable: bool) -> int:
	if talk == null or not is_instance_valid(talk) or not talk.visible:
		return await super.show_text(_title, text, _image, options, cancelable)
	talk.add_answer(text)
	if options.is_empty():
		return -1
	var chosen: Variant = await talk.choose_option(options)
	if chosen is StringName and chosen == DialogTalk.ABORT:
		aborted = true
		return -1
	# Dialogbaum: der nächste Zustand beginnt mit leerem Text
	talk.clear_text()
	return int(chosen)


func fight(fight_number: int, enemy_limit := 0, extra := {}) -> String:
	var shown := _hide()
	var result := await super.fight(fight_number, enemy_limit, extra)
	_show(shown)
	return result


func hero_screen(hero: Hero) -> void:
	var shown := _hide()
	await super.hero_screen(hero)
	_show(shown)


func run_scene(scene: PackedScene) -> Variant:
	var shown := _hide()
	var result: Variant = await super.run_scene(scene)
	_show(shown)
	return result


## Gesprächsfenster ausblenden (Kampf, Heldenansicht, eigene Szene); true = es war zu sehen
func _hide() -> bool:
	var shown := talk != null and is_instance_valid(talk) and talk.visible
	if shown:
		talk.visible = false
	return shown


func _show(shown: bool) -> void:
	if shown and is_instance_valid(talk):
		talk.visible = true
