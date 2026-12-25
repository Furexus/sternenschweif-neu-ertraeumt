class_name DialogRunner
extends EventRunner
## Gesprächsablauf (G6.6) für die Gesprächsdateien des Editors (`.dtlk`/`.tlk`, Knoten in
## `tools/ereignis_editor/README.md`). Regeln wie im Original (`docs/formate/TLK_SKRIPTE.md` 2):
##
## - **Ärger und Geduld**: Jede Frage erhöht den Ärger der Person um 1. Ausnahmen: das
##   Stichwort „Gesprächsende“ (senkt ihn um 1), in einer Herberge Unterkunft und Essen, in einer Taverne
##   Essen (Gebäude der Gruppe). Hat der Ärger die Geduld (`tolerance`) erreicht, beantwortet die Person die
##   nächste Frage nicht mehr, sondern verabschiedet sich (Text des Stichworts GETOFF). Ist er schon beim
##   Ansprechen so hoch, redet sie gar nicht (Ausgang „refuse“; bei Geduld 0 der Abschied). Der Ärger bleibt über
##   Besuche gemerkt, für die zehn zuletzt geführten Gespräche (`WorldState.dialog_anger`).
## - **Stichwörter** (Fragemenü): die Grundthemen 0–6 immer, die Themen 7–41 nur, wenn das Gespräch sie hat,
##   alle weiteren, sobald die Gruppe sie kennt (`WorldState.known_topics`), nach Nummer sortiert, zuletzt
##   „Gesprächsende“. Die Frage der Helden ist zufällig aus der Frageliste des Themas (gelb), die Antwort folgt
##   dem Ausgang des Stichworts im Graphen; ohne Ausgang „dazu weiß ich nichts“ (Ausgang `unknown` bzw. IGNORANCE).
## - Dialogbäume (Gespräch mit Begrüßung, aber ohne Stichwörter) laufen ab dem Begrüßungsausgang; die Antworten der Helden stehen im
##   Fenster zur Wahl.
## - Springt das Gespräch in ein Ereignis (Knoten `jump`, z. B. Jandor → TH8, Tavernengäste in Gashok → G13), schließt
##   das Fenster und das Ereignis läuft danach weiter (mit denselben Zählern).
## - Wirtsroutinen (Engine `inn_lodging`, `inn_meal`, `tavern_meal`, `tavern_refresh`) laufen in der Gebäudeansicht: das
##   Fenster tritt so lange zur Seite, danach geht das Gespräch weiter (F140) – außer der Besuch im Haus ist vorbei.
## - **Neues Stichwort** bei erschöpfter Geduld: der Ärger sinkt um 1, die Gruppe darf noch einmal fragen (F148).
##
##     var result := await DialogRunner.start_dialog("kvirasim.KVIR01")

## Grundthemen (immer im Menü) und Themen, die nur das eigene Skript anbietet (TOPICS.TOP-Nummern)
const BASE_TOPICS_LAST := 6
const SCRIPT_TOPICS_LAST := 41
const GETOFF := &"getoff"
const INTRO := &"intro"
## So viele Gespräche merkt sich das Spiel ihren Ärger (10er-Tabelle im Block XDIA)
const ANGER_MEMORY := 10
## Engine-Funktionen, die die Routine eines Gebäude-Icons aufrufen (das Gesprächsfenster tritt zur Seite)
const HOST_ROUTINES: PackedStringArray = ["inn_lodging", "inn_meal", "tavern_meal", "tavern_refresh"]
## Stichwörter, die in einer Herberge bzw. Taverne keinen Ärger bringen (Unterkunft 4, Essen 5)
const FREE_TOPICS := {BuildingEntrance.Type.INN: [&"lodge", &"food"], BuildingEntrance.Type.TAVERN: [&"food"]}
## A60 (G20.3, Forum C-09, Nutzerentscheidung 02.12.2026): in Lowangen weiß modern jeder zweite Gesprächspartner ohne
## eigene Antwort zum Stichwort „Gavron“, wo er abends zu finden ist (`_gavron_rumour`)
const GAVRON_TOPIC := &"gavron"
const GAVRON_TOWN := "LOWANGEN"
const TEXT_GAVRON_RUMOUR := "»Gavron? Der treibt sich abends gern im Orkentod herum, sagt man. Aber von mir habt Ihr das nicht!«"
## Ordner der Gespräche: `GameContent.dialog_dirs` (G18.9)

## A84 modern (Forum D-15): im Tempel das Stichwort „Gunst von <Gott>“ für den Gott des Tempels (`GodFavourText`)
const GOD_FAVOUR_TOPIC := &"god_favour"

## Gott des Tempels, in dem das Gespräch stattfindet (0 = kein Tempel; setzt `BuildingTalk.talk_in`)
var temple_god := 0
## Rolle des Gesprächspartners für die eigenen Stichwörter (`OwnTopics`), setzt `BuildingTalk`; leer = nach dem Ort
var role: StringName = &""
## Ärger und Geduld der Person
var anger := 0
var tolerance := 0
## Das gerade gefragte Stichwort (allgemeine Antworten „true“/„false“ ohne eigenes Thema)
var topic: StringName = &""
## Das Fenster (null in Prüfläufen ohne Fenster)
var talk: DialogTalk
## Die gestellten Fragen in Reihenfolge (Prüfung, Debug)
var asked: Array[StringName] = []
## Wie das Gespräch endete: „farewell“ (Gesprächsende), „angry“ (Geduld erschöpft), „refused“, „aborted“
## (Menü/Esc), „ended“ (Knoten `end`), „tree“ (Dialogbaum durchgelaufen)
var ending := ""

var _answer_options := {}
var _closed := false
## Themen, deren Status das Regelwerk zu Gesprächsbeginn bestimmt (`Ruleset.dialog`), und was die Gruppe
## vor dem Gespräch kannte – im Gespräch Gelerntes zählt bis zu seinem Ende
var _topic_status := {}
var _known_before := {}
## Abschnitt des Gesprächs, in dem der Ablauf gerade steckt (Speichern im Kampf eines Gesprächs, 29.11.2026):
## greeting (Begrüßung vor dem Themenmenü), topic (Antwort auf ein Stichwort), tree (Dialogbaum), refuse, farewell
var _phase := ""
## Gesprächspartner, wie er gerade gezeigt wird (Name und Portrait-Angabe; wechselt mit Knoten `speaker`)
var _partner_shown := ""
var _begun := false
var _portrait_value: Variant = null


func _init(editor_file: EditorFile, flow_id: String, hero: Hero = null) -> void:
	super(editor_file, flow_id, hero)
	_handlers.merge({
		"dialog_start": _out_node, "topics": _out_node,
		"common_answer": _common_answer, "speaker": _speaker,
		"answers": _answers, "answer_toggle": _answer_toggle,
	})
	_handlers["learn_topic"] = _learn_in_talk.bind(_handlers["learn_topic"])


## Ein Gespräch nach seiner Kennung starten (z. B. „kvirasim.KVIR01“), mit Fenster
static func start_dialog(dialog_id: String, hero: Hero = null) -> String:
	var editor_file := find_file(dialog_id)
	if editor_file == null:
		push_error("DialogRunner: Gespräch %s gibt es nicht" % dialog_id)
		return ABORT
	return await DialogRunner.new(editor_file, dialog_id, hero).run()


## Die Gesprächsdatei, die das Gespräch `dialog_id` enthält (in der Reihenfolge der `dialog_dirs`)
static func find_file(dialog_id: String) -> EditorFile:
	var loaded := EventCatalog.files()
	for dir in GameContent.active().dialog_dirs:
		for path: String in loaded:
			if path.begins_with(dir) and (loaded[path] as EditorFile).flow(dialog_id) != null:
				return loaded[path]
	return null


func run() -> String:
	if flow == null:
		return ABORT
	var start_node := flow.start()
	tolerance = int(start_node.get("tolerance", 0)) if start_node.get("tolerance") != null else 0
	extra_values["tolerance"] = tolerance
	anger = GameState.world.dialog_anger.get(_key(), 0)
	if GameState.rules.dialog != null:
		_topic_status = GameState.rules.dialog.topics_at_start(GameState.active().map)
	_known_before = GameState.world.known_topics.duplicate()
	extra_values["dialog_anger"] = anger
	_begin()
	if talk == null and not _is_test_ui():
		talk = await Ui.open_dialog_talk()
		ui = DialogUi.new(talk)
	if talk != null and not talk.diary_requested.is_connected(_on_diary_requested):
		talk.diary_requested.connect(_on_diary_requested)
	_partner_shown = _partner_name(start_node)
	_portrait_value = start_node.get("portrait")
	if talk != null:
		talk.set_partner(_partner_shown, _portrait(_portrait_value))
	var next: Dictionary = start_node.get("next", {})
	if driver != null:
		driver.call("dialog_mode", self)   # Pfadläufer (G15.12): reden oder ablehnen
	# Dialogbäume (binäre TLK) kennen keine Geduld
	if next.has("greeting") and not next.has("topics"):
		await _tree(next)
	elif anger >= tolerance:
		await _refuse(next)
	else:
		# Auch ein Skript ohne eigene Themen (nur Abschied, z. B. FINS02) bietet die Grundthemen an
		await _talk(next)
	return await _end_dialog()


## Schluss jedes Gesprächs (auch nach dem Fortsetzen): Ärger merken, Sprung in ein Ereignis, aufräumen
func _end_dialog() -> String:
	if stale():   # lief vor dem Laden
		return ABORT
	_remember_anger()
	# Sprung in ein Ereignis: das Gespräch ist vorbei, das Ereignis läuft im Ereignisfenster
	if not _jump_target.is_empty():
		_close()
		while not _jump_target.is_empty():
			var target: Array = _jump_target
			_jump_target = []
			file = target[0]
			flow = target[1]
			await run_branch(EditorFlow.START)
	for cleanup in on_finish:
		await cleanup.call()
	on_finish.clear()
	_close()
	if _begun:
		_begun = false
		_leave()
	return report_result()


## Ein Gespräch läuft wie ein Ereignis (29.11.2026): Sperre der Erkundung, Speicherpunkte (`EventRunner._active`)
func _begin() -> void:
	if _begun:
		return
	_begun = true
	_enter()


## Speicherpunkt an einer Stelle ohne Knoten (`pending`: Themenmenü, eingebaute Texte, letzter Klick); Laden macht dort
## weiter (`resume_dialog`)
func _dialog_save_point(pending: String) -> void:
	var data := continuation("")
	if not data.is_empty():
		data.dialog["pending"] = pending
		store_save_point(data)


# --- Speichern im Kampf eines Gesprächs (29.11.2026) ----------------------------------------------------------------

## Wie `EventRunner.continuation`, dazu der Zustand des Gesprächs: Ärger, Geduld, Stichwort, gefragte Themen, Ende,
## Antwortauswahl, Themenstatus zu Gesprächsbeginn, Partner und Abschnitt
func continuation(node_id: String) -> Dictionary:
	var data := super(node_id)
	if data.is_empty():
		return data
	data["dialog"] = {"phase": _phase, "anger": anger, "tolerance": tolerance, "topic": String(topic),
		"asked": asked.map(func(entry: StringName) -> String: return String(entry)), "ending": ending,
		"answer_options": _answer_options.duplicate(), "topic_status": _encode(_topic_status),
		"known_before": _encode(_known_before), "partner": _partner_shown, "portrait": _portrait_value,
		"temple_god": temple_god, "role": String(role)}
	return data


## Nach dem geladenen Kampf: Gesprächsfenster wieder öffnen, den Zweig hinter dem Kampf und die Rahmen zu Ende laufen
## lassen, dann im gespeicherten Abschnitt weiter (Themenmenü, Dialogbaum, Abschied) und wie `run` schließen
func resume_dialog(data: Dictionary, port: String) -> String:
	var state: Dictionary = data.get("dialog", {})
	_phase = str(state.get("phase", ""))
	anger = int(state.get("anger", 0))
	tolerance = int(state.get("tolerance", 0))
	temple_god = int(state.get("temple_god", 0))
	role = StringName(str(state.get("role", "")))
	topic = StringName(str(state.get("topic", "")))
	asked.assign(state.get("asked", []).map(func(entry: Variant) -> StringName: return StringName(str(entry))))
	ending = str(state.get("ending", ""))
	_answer_options = state.get("answer_options", {})
	# Themenstatus: Schlüssel sind Themennummern (im Spielstand Text)
	_topic_status = {}
	var status: Dictionary = state.get("topic_status", {})
	for key: Variant in status:
		_topic_status[int(str(key))] = status[key]
	# Themen, die die Gruppe zu Gesprächsbeginn kannte: Schlüssel sind StringName (im Spielstand Text)
	_known_before = {}
	var known: Dictionary = state.get("known_before", {})
	for key: Variant in known:
		_known_before[StringName(str(key))] = known[key]
	_partner_shown = str(state.get("partner", ""))
	_portrait_value = state.get("portrait")
	extra_values["tolerance"] = tolerance
	extra_values["dialog_anger"] = anger
	_begin()
	if talk == null and not _is_test_ui():
		talk = await Ui.open_dialog_talk()
		ui = DialogUi.new(talk)
	if talk != null:
		if not talk.diary_requested.is_connected(_on_diary_requested):
			talk.diary_requested.connect(_on_diary_requested)
		talk.set_partner(_partner_shown, _portrait(_portrait_value))
	var node_id := str(data.get("node", ""))
	var next: Dictionary = flow.start().get("next", {})
	var hub := flow.node(next.get("topics", ""))
	# Gespeichert an einer Stelle ohne Knoten (Themenmenü, eingebauter Text, letzter Klick)
	if node_id.is_empty():
		match str(state.get("pending", "")):
			"topics":
				await _topic_loop(next, hub)
			"intro":
				await ui.show_text("", NltTexts.common_answer(&"true", INTRO), {}, [], false)
				await _topic_loop(next, hub)
			"ignorance", "gavron_rumour", "favour", "own_topic":
				var said := I18n.t(TEXT_GAVRON_RUMOUR) if state.pending == "gavron_rumour" else NltTexts.common_answer(&"ignorance")
				if state.pending == "favour":
					said = GodFavourText.describe(temple_god)
				elif state.pending == "own_topic":
					said = OwnTopics.answer(topic, flow.id, role, _partner_shown)
				await ui.show_text("", said, {}, [], false)
				if not await _after_ask():
					await _topic_loop(next, hub)
			"refuse_text":
				await ui.show_text("", NltTexts.common_answer(&"refuse"), {}, [], false)
				await _wait_click()
			"farewell_text":
				await ui.show_text("", NltTexts.common_answer(&"true", GETOFF), {}, [], false)
				await _wait_click()
			"click":
				await _wait_click()
		return await _end_dialog()
	# Ausgang "" = den Knoten selbst neu anlaufen lassen (Speichern in einem Fenster des Gesprächs)
	await run_branch(node_id if port.is_empty() else next_of(flow.node(node_id), port))
	await resume_frames(_decode(data.get("frames", [])))
	match _phase:
		"greeting":
			await _topic_loop(next, hub)
		"topic":
			if not await _after_ask():
				await _topic_loop(next, hub)
		"tree":
			ending = "aborted" if _aborted() else "tree"
			if not _aborted() and not _closed:
				await _wait_click()
		"refuse", "farewell":
			await _wait_click()
	return await _end_dialog()


## Hat die Person geredet (nicht gleich abgewiesen)? Danach vergeht im Gebäude Zeit.
func talked() -> bool:
	return ending != "refused" and not ending.is_empty()


## Prüfläufe setzen eine eigene EventUi ein (kein Fenster)
func _is_test_ui() -> bool:
	return ui.get_script() != EventUi


## Redet nicht: Ärger hat die Geduld erreicht (bei Geduld 0 der Abschied)
func _refuse(next: Dictionary) -> void:
	ending = "refused"
	_phase = "refuse"
	if tolerance == 0:
		await _say_farewell(next)
	elif next.has("refuse"):
		await run_branch(next.refuse)
	else:
		_dialog_save_point("refuse_text")
		await ui.show_text("", NltTexts.common_answer(&"refuse"), {}, [], false)
	await _wait_click()


## Gespräch mit Stichwörtern
func _talk(next: Dictionary) -> void:
	var hub := flow.node(next.get("topics", ""))
	_phase = "greeting"
	if next.has("greeting"):
		await run_branch(next.greeting)
	else:
		_dialog_save_point("intro")
		await ui.show_text("", NltTexts.common_answer(&"true", INTRO), {}, [], false)
	await _topic_loop(next, hub)


## Themenmenü bis zum Ende des Gesprächs
func _topic_loop(next: Dictionary, hub: Dictionary) -> void:
	while not stopped() and not _closed:
		_phase = "topics"
		_dialog_save_point("topics")
		var chosen: Variant = await _choose_topic(hub)
		if chosen is StringName and chosen == DialogTalk.ABORT or _aborted():
			ending = "aborted"
			return
		_clear()
		if anger >= tolerance:
			# Die Geduld ist erschöpft: statt einer Antwort der Abschied
			ending = "angry"
			await _say_farewell(next)
			if _something_said():
				await _wait_click()
			return
		if chosen == GETOFF:
			anger = maxi(anger - 1, 0)
			ending = "farewell"
			await _say_farewell(next)
			if _something_said():
				await _wait_click()
			return
		_phase = "topic"
		await _ask(hub, chosen)
		if await _after_ask():
			return


## Nach der Antwort auf ein Stichwort: Ist das Gespräch vorbei (Fenster zu, Ende, Sprung)?
func _after_ask() -> bool:
	if _closed:
		return true
	if stopped():
		ending = "ended"
		if _jump_target.is_empty():
			await _wait_click()
		return true
	return false


## Buchsymbol bzw. Gesprächs-Optionen: die letzte Antwort mit Gesprächspartner und Stichwort ins Tagebuch
func _on_diary_requested(_question: String, answer: String) -> void:
	EventBus.dialog_noted.emit(talk.partner_name(), topic_name(topic) if topic != &"" else "", answer)


## Ein Stichwort fragen: Frage (gelb), Ärger, Antwort über den Ausgang des Stichworts
func _ask(hub: Dictionary, chosen: StringName) -> void:
	topic = chosen
	asked.append(chosen)
	if chosen == GOD_FAVOUR_TOPIC:
		# A84 modern: keine Frage aus den Originaltexten, kein Ärger
		if talk != null:
			talk.show_question(I18n.t("Wie steht %s zu uns?") % GameState.god_name(temple_god))
		_dialog_save_point("favour")
		await ui.show_text("", GodFavourText.describe(temple_god), {}, [], false)
		return
	if talk != null:
		talk.show_question(OwnTopics.question(chosen) if OwnTopics.has(chosen) else NltTexts.common_answer(&"question", chosen))
	var place := GameState.active()
	if not chosen in FREE_TOPICS.get(place.building, []):
		anger += 1
	extra_values["dialog_anger"] = anger
	var target := ""
	for entry: Dictionary in hub.get("entries", []):
		if StringName(entry.get("topic", "")) == chosen:
			target = hub.get("next", {}).get(entry.id, "")
			break
	if target.is_empty() and OwnTopics.has(chosen):
		_dialog_save_point("own_topic")
		await ui.show_text("", OwnTopics.answer(chosen, flow.id, role, _partner_shown), {}, [], false)
		return
	if target.is_empty() and await _gavron_rumour(chosen):
		return
	if target.is_empty():
		target = hub.get("next", {}).get("unknown", "")
	if target.is_empty():
		_dialog_save_point("ignorance")
		await ui.show_text("", NltTexts.common_answer(&"ignorance"), {}, [], false)
	else:
		await run_branch(target)


## A60 modern: Stichwort „Gavron“ ohne eigene Antwort des Partners in Lowangen – mit 50 % (W2 = 1) der Hinweis auf den
## Orkentod; liefert, ob er kam
func _gavron_rumour(chosen: StringName) -> bool:
	if chosen != GAVRON_TOPIC or Settings.rules.gavron_no_rumour \
			or MapLoader.place_of(GameState.active().map) != GAVRON_TOWN or GameState.rules.dice.about(I18n.t("Gerücht über Gavron"), 1).roll(2) != 1:
		return false
	_dialog_save_point("gavron_rumour")
	await ui.show_text("", I18n.t(TEXT_GAVRON_RUMOUR), {}, [], false)
	return true


## Dialogbaum: ab der Begrüßung, die Antworten wählt der Spieler im Fenster
func _tree(next: Dictionary) -> void:
	_phase = "tree"
	var first: String = next.get("greeting", "")
	if not first.is_empty():
		await run_branch(first)
	ending = "aborted" if _aborted() else "tree"
	if not _aborted() and not _closed:
		await _wait_click()


## Abschied: Ausgang „farewell“ bzw. Text des Stichworts GETOFF
func _say_farewell(next: Dictionary) -> void:
	_phase = "farewell"
	if next.has("farewell"):
		await run_branch(next.farewell)
	else:
		_dialog_save_point("farewell_text")
		await ui.show_text("", NltTexts.common_answer(&"true", GETOFF), {}, [], false)


## Steht das Thema zur Wahl? Themen, die das Regelwerk zu Gesprächsbeginn bestimmt (DSA2: 7–20 und 42–71), nach
## diesem Status oder wenn sie in diesem Gespräch gelernt wurden; alle anderen, wenn die Gruppe sie kennt
func topic_known(id: StringName) -> bool:
	var nr := NltTexts.topic_number(id)
	if blocked(nr):
		return false
	if GameState.rules.dialog != null and GameState.rules.dialog.recomputed(nr):
		return _topic_status.get(nr, false) == true or (GameState.world.known_topics.has(id) and not _known_before.has(id))
	return GameState.world.known_topics.has(id)


## Hier verboten (Regel der Themenliste des Orts mit `blocked`, `DialogTopicRule`): fehlt im Menü
func blocked(number: int) -> bool:
	return _topic_status.get(number, true) == false


## Fragemenü (siehe Klassenbeschreibung) als [{id, text}]
func menu_entries(hub: Dictionary) -> Array:
	var in_script := {}
	for entry: Dictionary in hub.get("entries", []):
		var visible: bool = entry.get("visible", "always") == "always" \
			or topic_known(StringName(entry.get("topic", "")))
		if visible and EventConditions.test(self, entry.get("requires")):
			in_script[StringName(entry.topic)] = true
	var numbers := {}
	for id: StringName in in_script:
		numbers[id] = NltTexts.topic_number(id)
	for nr in BASE_TOPICS_LAST + 1:
		numbers[NltTexts.topic_id(nr)] = nr
	var candidates := GameState.world.known_topics.duplicate()
	for nr: int in _topic_status:
		if _topic_status[nr] == true:
			candidates[NltTexts.topic_id(nr)] = true
	for id: StringName in candidates:
		var nr := NltTexts.topic_number(id)
		if nr > SCRIPT_TOPICS_LAST and nr < NltTexts.topic_number(GETOFF) and topic_known(id):
			numbers[id] = nr
	var ids := numbers.keys().filter(func(id: StringName) -> bool: return int(numbers[id]) >= 0 and not blocked(int(numbers[id])))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return numbers[a] < numbers[b])
	ids.append_array(OwnTopics.offered(flow.id))
	if favour_topic_offered():
		ids.append(GOD_FAVOUR_TOPIC)
	ids.append(GETOFF)
	return ids.map(func(id: StringName) -> Dictionary: return {"id": id, "text": topic_name(id)})


## A84 modern: Gibt es im Themenmenü „Gunst von <Gott>“?
func favour_topic_offered() -> bool:
	return temple_god > 0 and not Settings.rules.god_favour_hidden


## Anzeigename eines Stichworts (auch „Gunst von <Gott>“)
func topic_name(id: StringName) -> String:
	if id == GOD_FAVOUR_TOPIC:
		return I18n.t("Gunst von %s") % GameState.god_name(temple_god)
	return OwnTopics.topic_name(id) if OwnTopics.has(id) else NltTexts.topic_name(id)


func _choose_topic(hub: Dictionary) -> Variant:
	var entries := menu_entries(hub)
	if driver != null:
		return driver.call("choose_topic", self, hub, entries)
	if talk != null and ui is DialogUi:
		talk.set_topics(entries)
		return await talk.choose_topic()
	# Prüflauf: die Wahl kommt aus der EventUi (Index in den Einträgen, −1 = Abbruch)
	var index: int = await ui.show_text("", "", {}, entries.map(func(e: Dictionary) -> Dictionary:
		return {"text": e.text}), true)
	return entries[index].id if index >= 0 and index < entries.size() else DialogTalk.ABORT


## Wirtsroutinen laufen in der Gebäudeansicht, das Fenster ist so lange weg; ist der Besuch danach vorbei (Taverne: die
## Gruppe flog hinaus oder ist gegangen), endet auch das Gespräch
func _handle(node_id: String, node: Dictionary) -> String:
	if node.get("type") != "effect" or node.get("stat") != "engine" or not str(node.get("name", "")) in HOST_ROUTINES:
		return await super._handle(node_id, node)
	var shown := talk != null and is_instance_valid(talk) and talk.visible
	if shown:
		talk.visible = false
	var port: String = await super._handle(node_id, node)
	if shown and is_instance_valid(talk) and not stale():
		if _visit_over():
			_close()
			ending = "ended"
		else:
			talk.visible = true
	return port


## Ist der Besuch in der Taverne vorbei?
func _visit_over() -> bool:
	var service: Variant = BuildingScreen.current.service if BuildingScreen.current != null else null
	return service is TavernService and (service as TavernService).visit.over


## Steht im Fenster etwas, das ein Klick bestätigen soll? Manche Personen verabschieden sich nicht (F147)
func _something_said() -> bool:
	return talk == null or not is_instance_valid(talk) or not talk.question_text().is_empty() \
			or not talk.answer_text().is_empty()


## Neues Stichwort gelernt: War die Geduld eben erschöpft, sinkt der Ärger um 1 (F148)
func _learn_in_talk(runner: EventRunner, id: String, node: Dictionary, learn: Callable) -> String:
	var fresh: bool = node.get("value", true) and not topic_known(StringName(node.get("topic", "")))
	var port: String = learn.call(runner, id, node)
	if fresh and tolerance > 0 and anger >= tolerance:
		anger -= 1
		extra_values["dialog_anger"] = anger
	return port


func counter(counter_name: String) -> int:
	if counter_name == "dialog_anger":
		return anger
	return super.counter(counter_name)


func set_counter(counter_name: String, value: int) -> void:
	if counter_name == "dialog_anger":
		anger = value
		extra_values["dialog_anger"] = anger
		return
	super.set_counter(counter_name, value)


func _out_node(_runner: EventRunner, _id: String, _node: Dictionary) -> String:
	return "out"


## Allgemeine Antwort (Liste des Themas bzw. Sonderliste)
func _common_answer(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	var about := StringName(node.get("topic", "")) if not str(node.get("topic", "")).is_empty() else topic
	await ui.show_text("", NltTexts.common_answer(StringName(node.get("list", "true")), about), {}, [], false)
	return "out"


## Sprecher wechseln (Name und Portrait)
func _speaker(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	var new_name := _partner_name(node)
	if not new_name.is_empty():
		_partner_shown = new_name
	if node.get("portrait") != null:
		_portrait_value = node.get("portrait")
	if talk != null:
		var shown_name := _partner_name(node)
		talk.set_partner(shown_name if not shown_name.is_empty() else talk.partner_name(),
			_portrait(node.get("portrait")) if node.get("portrait") != null else talk.portrait())
	return "out"


## Antworten zur Wahl (Adventure-Gespräche): freigeschaltete bzw. gesperrte Antworten, einmalige
func _answers(_runner: EventRunner, id: String, node: Dictionary) -> String:
	var shown: Array = []
	var ids: Array = []
	for option: Dictionary in node.get("options", []):
		var key := "%s/%s" % [id, option.id]
		if _answer_options.get(key, true) == false:
			continue
		var available := EventConditions.test(self, option.get("requires"))
		if not available and option.get("unavailable", "hide") == "hide":
			continue
		shown.append({"text": text_of(option), "disabled": not available})
		ids.append(option.id)
	var index: int = await ui.show_text("", "", {}, shown, true)
	if index < 0 or index >= ids.size():
		finish(ABORT)
		return ""
	for option: Dictionary in node.get("options", []):
		if option.id == ids[index] and option.get("once", false):
			_answer_options["%s/%s" % [id, option.id]] = false
	return ids[index]


func _answer_toggle(_runner: EventRunner, _id: String, node: Dictionary) -> String:
	for key: String in _answer_options.keys() + [str(node.get("option", ""))]:
		if key.ends_with("/" + str(node.get("option", ""))) or key == str(node.get("option", "")):
			_answer_options[key] = bool(node.get("value", true))
	return "out"


## Name der Person: Verweis auf den Originaltext (Dialogbäume `name_ref`), bei Gesprächsskripten des Originals
## (`dsa.tlk`) die NAME-Zeile der eingerichteten Sprache (der wörtliche `name` ist der deutsche aus dem
## Erzeuger, LOKALISIERUNG.md 5c), sonst der eigene Text
func _partner_name(node: Dictionary) -> String:
	var refs: Variant = node.get("name_ref")
	if refs is Array and not (refs as Array).is_empty():
		return NltTexts.plain(NltTexts.resolve(refs))
	var dsa: Variant = node.get("dsa")
	if dsa is Dictionary and dsa.has("tlk"):
		var original := NltTexts.partner_name(str(dsa.tlk))
		if not original.is_empty():
			return NltTexts.plain(original)
	return str(node.get("name", ""))


## Portrait: DSA {file: "HEADS.NVF", index} aus den Ereignisbildern oder ein Pfad
func _portrait(value: Variant) -> Texture2D:
	if value is Dictionary:
		var path := "res://assets/nlt/events/%s/%03d.png" % [value.get("file", "HEADS.NVF"), int(value.get("index", 0))]
		return load(path) if ResourceLoader.exists(path) else null
	if value is String and ResourceLoader.exists(value):
		return load(value)
	return null


func _key() -> StringName:
	return StringName(flow.id)


## Ärger merken: vorhandener Eintrag an seinem Platz, ein neuer vorne; mehr als zehn vergisst das Spiel
func _remember_anger() -> void:
	var table := GameState.world.dialog_anger
	var key := _key()
	if table.has(key):
		table[key] = anger
		return
	var kept: Dictionary[StringName, int] = {key: anger}
	for other: StringName in table:
		if kept.size() >= ANGER_MEMORY:
			break
		kept[other] = table[other]
	table.clear()
	table.merge(kept)


func _clear() -> void:
	if talk != null and is_instance_valid(talk):
		talk.clear_text()


func _aborted() -> bool:
	return ui is DialogUi and (ui as DialogUi).aborted


func _wait_click() -> void:
	if talk != null and is_instance_valid(talk) and talk.visible and not _closed:
		_dialog_save_point("click")
		await talk.wait_click()


## Fenster schließen (einmal)
func _close() -> void:
	if _closed:
		return
	_closed = true
	if talk != null and is_instance_valid(talk):
		Ui.close_dialog_talk(talk)
