class_name EventTextNodes
extends RefCounted
## Text- und Eingabeknoten des Ereignisläufers: `text` (Fenster mit Titel und Bild), `mc` (Antworten),
## `diary`, `input_number`, `input_text`, `dialog` (Gespräch führen, `DialogRunner`). Folgt auf einen Text direkt ein Auswahlknoten, stehen Text
## und Antworten wie im Original in einem Fenster.

func handlers() -> Dictionary:
	return {"text": _text, "mc": _mc, "diary": _diary, "input_number": _input_number, "input_text": _input_text,
		"dialog": _dialog}


## Gespräch führen (Gesprächs-ID aus den .dtlk/.tlk-Dateien); danach geht das Ereignis weiter. Prüfläufe geben
## ihre Eingaben weiter.
func _dialog(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var dialog_id: String = node.get("dialog", "")
	var editor_file := DialogRunner.find_file(dialog_id)
	if editor_file == null:
		runner.note("Gespräch %s fehlt" % dialog_id)
		return "out"
	var dialog := DialogRunner.new(editor_file, dialog_id, runner.trigger_hero)
	if runner.ui.get_script() != EventUi:
		dialog.ui = runner.ui
	var result := await dialog.run()
	if result == EventRunner.GAME_OVER:
		runner.finish(result)
		return ""
	return "out"


func _text(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var title := runner.text_of(node, "title_ref", "title", "title_args")
	var text := runner.text_of(node)
	var voice: Dictionary = node.get("voice", {})   # Sprachprobe der CD-Fassung zum Text
	if not voice.is_empty():
		Audio.play_speech(int(voice.get("index", 0)), voice.get("file", "") == "SPEECHCD")
	if not node.has("image") and not runner.pending_image.is_empty():
		node = node.merged(runner.pending_image)
	runner.pending_image = {}
	var next_id: String = node.get("next", {}).get("out", "")
	var choice := runner.flow.node(next_id) if not next_id.is_empty() else {}
	if choice.get("type") == "mc":
		var port := await _ask(runner, choice, title, text, node)
		return EventRunner.GOTO + runner.next_of(choice, port)
	await runner.ui.show_text(title, text, node, [], false)
	return "out"


func _mc(runner: EventRunner, _id: String, node: Dictionary) -> String:
	return await _ask(runner, node, "", "", {})


## Antworten zeigen (nicht erfüllbare verborgen oder grau); liefert die Kennung der Antwort bzw.
## „cancelled“
func _ask(runner: EventRunner, choice: Dictionary, title: String, text: String, image: Dictionary) -> String:
	var shown: Array = []
	var ids: Array = []
	for option: Dictionary in choice.get("options", []):
		var available := EventConditions.test(runner, option.get("requires"))
		if not available and option.get("unavailable", "hide") == "hide":
			continue
		shown.append({"text": NltTexts.plain(runner.text_of(option)), "disabled": not available,
			"tooltip": option.get("unavailable_hint", "") if not available else ""})
		ids.append(option.id)
	var cancelable: bool = choice.get("cancelable", false)
	var index: int = await runner.ui.show_text(title, text, image, shown, cancelable)
	return ids[index] if index >= 0 and index < ids.size() else "cancelled"


## Tagebuch (G6.7): eintragen (Datum und Ort aus Spielzeit und Lage der Gruppe) mit der Kennung `entry_id` – leer =
## „<Ereignis>.<Knoten>“ – oder mit `action: remove` alle Einträge dieser Kennung löschen
func _diary(runner: EventRunner, id: String, node: Dictionary) -> String:
	var entry_id := str(node.get("entry_id", "")).strip_edges()
	if node.get("action", "add") == "remove":
		GameState.world.remove_diary(entry_id)
		return "out"
	if entry_id.is_empty() and runner.flow != null:
		entry_id = "%s.%s" % [runner.flow.id, id]
	GameState.world.add_diary(NltTexts.plain(runner.text_of(node)), entry_id)
	return "out"


func _input_number(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var minimum := EventFormula.evaluate(runner, node.get("min", 0))
	var maximum := maxi(EventFormula.evaluate(runner, node.get("max", 0)), minimum)
	var value: int = await runner.ui.ask_number(NltTexts.plain(runner.text_of(node)), minimum, maximum)
	if value == Ui.CANCELLED:
		return "cancelled"
	runner.set_counter(node.get("counter", "tmp_input"), value)
	return "out"


func _input_text(runner: EventRunner, _id: String, node: Dictionary) -> String:
	var question := NltTexts.plain(runner.text_of(node))
	var answers: Array = node.get("answers", []).map(func(answer: String) -> String: return answer.to_upper())
	var prefix: bool = node.get("match", "exact") == "prefix"
	for attempt in maxi(int(node.get("attempts", 1)), 1):
		var given: Variant = await runner.ui.ask_text(question, int(node.get("max_length", 20)))
		if given == null:
			return "cancelled"
		var entered := str(given).strip_edges().to_upper()
		for answer: String in answers:
			if entered == answer or (prefix and not answer.is_empty() and entered.begins_with(answer)):
				return "correct"
	return "wrong"
