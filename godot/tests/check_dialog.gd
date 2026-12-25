extends Node
## Gespräche prüfen (G6.6, `DialogRunner`, `DialogTalk`): echtes Fenster, gesteuert wie vom Spieler (Knöpfe,
## Rechtsklick, Linksklick, Esc) mit Jadwina Grünsten (KVIR06, Geduld 5):
## Name und Portrait, Begrüßung, Stichwortliste nach der Regel des Originals, Frage gelb und Antwort weiß,
## Tagebuch-Symbol mit grünem Ring, Menü per Rechtsklick (Weiterreden, Gespräch abbrechen), Ärger je Frage bis zum
## Abschied, beim nächsten Ansprechen redet sie nicht; „Gesprächsende“ senkt den Ärger; Herberge: Essen ohne Ärger;
## ein Dialogbaum mit Antworten im Fenster. Unterhalten in Gebäuden (`BuildingTalk`): jedes Haus findet sein
## Gespräch, Marktstände und Lagerhäuser, Tischgäste mit Abklingzählern, die drei Sitzplätze der Taverne. Bilder nach screens/dialog_*.png (echtes Rendering, kein --headless).
##
##     Godot --path godot res://tests/CheckDialog.tscn

const OUTPUT := "res://../screens/dialog_%s.png"
const DIALOG := "kvirasim.KVIR06"
const TREE := "lowangen.LOW48_0"

var _errors := 0


func _ready() -> void:
	if NltTexts.text("KVIR06.TLK", 0).is_empty() or DialogRunner.find_file(DIALOG) == null:
		print("Keine Gesprächstexte bzw. -dateien (tools/texte_godot.py) – Prüfung übersprungen.")
		get_tree().quit(0)
		return
	GameState.fill_demo_group()
	GameState.active().building = 0
	GameState.world.known_topics.clear()
	# Thema 43 Salamanderstein steht zu Gesprächsbeginn zur Wahl, wenn `kvirasim_intro_flag_1` gesetzt ist (`DialogTopicsDSA2`)
	GameState.world.set_flag(&"kvirasim_intro_flag_1", 1)
	_check_topics_at_start()
	await _check_talk()
	await _check_refused()
	await _check_farewell()
	await _check_abort()
	await _check_inn()
	await _check_tree()
	_check_building_numbers()
	_check_table_guests()
	await _check_tavern()
	await _check_jump()
	await _check_continuing()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Themen zu Gesprächsbeginn (`DialogTopicsDSA2`): je Stadt eigene Themen und „Ort bekannt“-Merker
func _check_topics_at_start() -> void:
	print("Themen zu Gesprächsbeginn")
	var rules: DialogRules = GameState.rules.dialog
	var world := GameState.world
	world.set_flag(&"game_kvirasim_hint", 0)
	var kvirasim := rules.topics_at_start("KVIRASIM")
	_expect(kvirasim.has(7) and kvirasim.has(14) and not kvirasim.has(12) and world.flag(&"game_kvirasim_hint") == 1,
		"Kvirasim: Themen 7 und 14, Merker Kvirasim bekannt (%s)" % [kvirasim.keys()])
	world.set_flag(&"kvirasim_intro_topics_1", 1)
	var tiefhusen := rules.topics_at_start("TIEFHUS")
	var dungeon := rules.topics_at_start("BINGE2")
	_expect(not tiefhusen.has(42) and dungeon.has(42) and rules.recomputed(42) and not rules.recomputed(72),
		"Thema 42 im Dungeon, nicht in Tiefhusen; 7–20/42–71 werden neu bestimmt")
	world.set_flag(&"kvirasim_intro_topics_1", 0)
	# Dorf (Liste aus GameContent.village_topics): Hillhaus bietet Thema 14 immer und setzt den Hinweis; die Vorgabe
	# (Reise ohne Dorf) nur mit dem Hinweis
	var party := GameState.active()
	var saved_map := party.map
	var saved_travel := party.travel
	party.map = TravelMode.MAP_NAME
	party.travel = TravelPosition.new()
	party.travel.stop_at(WorldMap.shared().places().filter(func(place: TravelPlace) -> bool:
		return place.display_name == "Hillhaus")[0].junctions[0])
	world.set_flag(&"game_salamander_stones_hint", 0)
	var village := rules.topics_at_start(party.map)
	_expect(DialogTopicsDSA2.village_here() == "Hillhaus" and village.get(14, false) == true
		and world.flag(&"game_salamander_stones_hint") == 1, "Dorf Hillhaus: eigene Liste, Thema 14, Hinweis gesetzt")
	party.travel.stop_at(1)
	world.set_flag(&"game_salamander_stones_hint", 0)
	_expect(not rules.topics_at_start(party.map).has(14), "Reise ohne Dorf: Vorgabe, ohne Hinweis kein Thema 14")
	party.map = saved_map
	party.travel = saved_travel
	# Eigene Liste, die die Vorgabe nur ergänzt: Thema 60 dazu, Grundthema 3 (Wetter) verboten
	var extra := DialogTopicList.new()
	extra.replaces_default = false
	for entry in [[60, false], [3, true]]:
		var rule := DialogTopicRule.new()
		rule.topic = entry[0]
		rule.blocked = entry[1]
		extra.rules.append(rule)
	var info := MapLoader.info("KVIRASIM")
	var own: Variant = info.topics
	info.topics = extra
	world.set_flag(&"game_salamander_stones_hint", 1)
	var added := rules.topics_at_start("KVIRASIM")
	info.topics = own
	_expect(added.get(60) == true and added.get(3) == false and added.get(14) == true,
		"Liste ohne „ersetzt die Vorgabe“: Vorgabe (14) und eigene Regeln (60 dazu, 3 verboten)")


## Ein Gespräch bis zum Abschied, weil die Geduld erschöpft ist
func _check_talk() -> void:
	print("Gespräch mit Jadwina Grünsten")
	GameState.world.dialog_anger.erase(StringName(DIALOG))
	var runner := DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	var done := _start(runner)
	await _frames(10)
	var talk := _talk()
	if talk == null:
		_expect(false, "Gesprächsfenster offen")
		return
	_expect(talk.partner_name() == "Jadwina Grünsten" and talk.portrait() != null, "Name und Portrait (HEADS.NVF 140)")
	_expect(talk.answer_text() == NltTexts.plain(NltTexts.text("KVIR06.TLK", 0)) and talk.question_text().is_empty(),
		"Begrüßung (Ausgang greeting) ohne Frage")
	var topics := _topic_ids(talk)
	_expect(topics == [&"elves", &"dwarves", &"orcs", &"weather", &"lodge", &"food", &"travel", &"kvirasim", &"trading",
		&"rondra", &"phex", &"salamanderstein", &"donkey", &"getoff"],
		"Stichwörter: Grundthemen, Themen des Skripts, bekannte, eigene (A127), Gesprächsende (%s)" % [topics])
	await _shot("start")

	_press_topic(talk, &"food")
	await _frames(3)
	var question := talk.question_text()
	_expect(NltTexts.common_answers(&"question", &"food").map(NltTexts.plain).has(question),
		"Frage der Helden zum Essen aus der Frageliste (%s)" % question)
	_expect(talk.answer_text() == NltTexts.plain(NltTexts.text("KVIR06.TLK", 2)) and runner.anger == 1,
		"Antwort zum Essen (erster Eintrag), Ärger 1")
	var label: Label = talk.get_node("%Question")
	_expect(label.get_theme_color("font_color") == DialogTalk.COLOR_QUESTION
		and (talk.get_node("%Answer") as Label).get_theme_color("font_color") == DialogTalk.COLOR_ANSWER
		and (talk.get_node("%PartnerName") as Label).get_theme_color("font_color") == DialogTalk.COLOR_NAME,
		"Farben: Frage gelb, Antwort weiß, Name rot")
	await _shot("answer")

	# Tagebuch-Symbol: grüner Ring, letzte Frage und Antwort gemeldet
	var noted := []
	talk.diary_requested.connect(func(q: String, a: String) -> void: noted.append([q, a]))
	(talk.get_node("%Book") as TextureButton).button_pressed = true
	await _frames(2)
	_expect(noted.size() == 1 and noted[0][1] == talk.answer_text(), "Tagebuch-Symbol meldet Frage und Antwort")
	await _shot("book")

	# Rechtsklick: Menü mit drei Einträgen, „Weiterreden“ lässt alles, wie es ist
	_mouse(MOUSE_BUTTON_RIGHT, Vector2(300, 250))
	await _frames(4)
	var options := _menu_options()
	_expect(options == [NltTexts.text("XDIALOG", 1), NltTexts.text("XDIALOG", 2), NltTexts.text("XDIALOG", 3)],
		"Rechtsklick: Gesprächs-Optionen mit Tagebuch, Abbrechen, Weiterreden (%s)" % [options])
	await _shot("menu")
	_press_menu(NltTexts.text("XDIALOG", 3))
	await _frames(3)
	_expect(_menu_options().is_empty() and is_instance_valid(talk) and talk.visible, "Weiterreden: Gespräch geht weiter")

	# Food erneut: zweiter Eintrag („mehr weiß ich nicht“), Elfen ohne Eintrag: dazu weiß sie nichts
	_press_topic(talk, &"food")
	await _frames(3)
	_expect(NltTexts.common_answers(&"not_more").map(NltTexts.plain).has(talk.answer_text()) and runner.anger == 2,
		"Essen zum zweiten: „mehr weiß ich nicht“, Ärger 2")
	_press_topic(talk, &"elves")
	await _frames(3)
	_expect(NltTexts.common_answers(&"ignorance").map(NltTexts.plain).has(talk.answer_text()), "Elfen: weiß nichts")
	_press_topic(talk, &"rondra")
	await _frames(3)
	_press_topic(talk, &"phex")
	await _frames(3)
	_expect(runner.anger == 5 and talk.visible, "nach fünf Fragen Ärger 5 = Geduld, Antwort steht noch")
	# Die nächste Frage beantwortet sie nicht mehr: Abschied, ein Klick beendet das Gespräch
	_press_topic(talk, &"trading")
	await _frames(3)
	_expect(talk.answer_text() == NltTexts.plain(NltTexts.text("KVIR06.TLK", 1)) and talk.question_text().is_empty(),
		"Geduld erschöpft: Abschied (Ausgang farewell) statt Antwort")
	await _shot("angry")
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 250))
	await _frames(3)
	_expect(done[0] and runner.ending == "angry" and GameState.world.dialog_anger.get(StringName(DIALOG)) == 5
		and _talk() == null, "Klick beendet das Gespräch, Ärger 5 gemerkt, Fenster zu")


## Beim nächsten Ansprechen redet sie nicht (Ärger ≥ Geduld)
func _check_refused() -> void:
	print("Ärger erreicht die Geduld")
	var runner := DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	var done := _start(runner)
	await _frames(8)
	var talk := _talk()
	_expect(talk != null and NltTexts.common_answers(&"refuse").map(NltTexts.plain).has(talk.answer_text())
		and _topic_ids(talk).is_empty(), "redet nicht: Abweisung, keine Stichwörter")
	await _shot("refused")
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 250))
	await _frames(3)
	_expect(done[0] and runner.ending == "refused", "Klick schließt")


## „Gesprächsende“ senkt den Ärger um 1
func _check_farewell() -> void:
	print("Gesprächsende")
	GameState.world.dialog_anger[StringName(DIALOG)] = 2
	var runner := DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	var done := _start(runner)
	await _frames(8)
	var talk := _talk()
	_press_topic(talk, DialogRunner.GETOFF)
	await _frames(3)
	_expect(talk.answer_text() == NltTexts.plain(NltTexts.text("KVIR06.TLK", 1)), "Gesprächsende: Abschied")
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 250))
	await _frames(3)
	_expect(done[0] and runner.ending == "farewell" and GameState.world.dialog_anger.get(StringName(DIALOG)) == 1,
		"Ärger 2 → 1")


## Menü „Gespräch abbrechen“ und Esc
func _check_abort() -> void:
	print("Abbrechen")
	var runner := DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	var done := _start(runner)
	await _frames(8)
	_mouse(MOUSE_BUTTON_RIGHT, Vector2(300, 250))
	await _frames(4)
	_expect(_menu_options().size() == 3, "Menü mit Tagebuch-Eintrag nach der Begrüßung")
	_press_menu(NltTexts.text("XDIALOG", 2))
	await _frames(4)
	_expect(done[0] and runner.ending == "aborted" and _talk() == null, "Gespräch abbrechen: Fenster zu")
	runner = DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	done = _start(runner)
	await _frames(8)
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _frames(4)
	_expect(done[0] and runner.ending == "aborted", "Esc bricht ab")


## In einer Herberge kostet die Frage nach Essen keinen Ärger
func _check_inn() -> void:
	print("Herberge")
	GameState.world.dialog_anger.erase(StringName(DIALOG))
	GameState.active().building = BuildingEntrance.Type.INN
	var runner := DialogRunner.new(DialogRunner.find_file(DIALOG), DIALOG)
	var done := _start(runner)
	await _frames(8)
	var talk := _talk()
	_press_topic(talk, &"food")
	await _frames(3)
	_press_topic(talk, &"weather")
	await _frames(3)
	_expect(runner.anger == 1, "Herberge: Essen ohne Ärger, Wetter +1")
	_press_topic(talk, DialogRunner.GETOFF)
	await _frames(3)
	_mouse(MOUSE_BUTTON_LEFT, Vector2(300, 250))
	await _frames(3)
	GameState.active().building = 0
	_expect(done[0], "Herberge: Gespräch beendet")


## Dialogbaum: Antworten der Helden im Fenster
func _check_tree() -> void:
	print("Dialogbaum")
	var editor_file := DialogRunner.find_file(TREE)
	if editor_file == null:
		print("(Dialogbaum %s fehlt – übersprungen)" % TREE)
		return
	var runner := DialogRunner.new(editor_file, TREE)
	var done := _start(runner)
	await _frames(10)
	var talk := _talk()
	var options: VBoxContainer = talk.get_node("%Options") if talk != null else null
	_expect(options != null and options.visible and options.get_child_count() > 0 and _topic_ids(talk).is_empty(),
		"Dialogbaum: Antworten im Fenster, keine Stichwörter")
	await _shot("tree")
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _frames(4)
	_expect(done[0], "Dialogbaum: Esc beendet")


## Jedes Haus mit Gesprächsnummer hat sein Gespräch; Stichproben nach ORTE_UND_EREIGNISSE.md
func _check_building_numbers() -> void:
	print("Gespräche der Gebäude")
	var kinds := {"temple": BuildingEntrance.Type.TEMPLE, "inn": BuildingEntrance.Type.INN,
		"smith": BuildingEntrance.Type.SMITH, "healer": BuildingEntrance.Type.HEALER, "shop": BuildingEntrance.Type.SHOP,
		"tavern": BuildingEntrance.Type.TAVERN}
	var missing: Array[String] = []
	var found := 0
	for kind: String in kinds:
		for index in range(1, 40):
			var data := Database.building(kind, index)
			if data == null:
				continue
			var number := BuildingTalk.dialog_number(kinds[kind], data)
			if number < 0:
				continue
			found += 1
			if BuildingTalk.dialog_id(number).is_empty():
				missing.append("%s %d → 0x%x" % [kind, index, number])
	_expect(found > 80 and missing.is_empty(), "%d Häuser mit Gespräch, ohne Gespräch: %s" % [found, missing])
	var id := func(kind: String, index: int, type: BuildingEntrance.Type) -> String:
		return BuildingTalk.dialog_id(BuildingTalk.dialog_number(type, Database.building(kind, index)))
	_expect(id.call("inn", 1, BuildingEntrance.Type.INN) == "kvirasim.KVIR02"
		and id.call("temple", 2, BuildingEntrance.Type.TEMPLE) == "gashok.GASH01"
		and id.call("inn", 10, BuildingEntrance.Type.INN) == "lowangen.LOW15"
		and id.call("tavern", 16, BuildingEntrance.Type.TAVERN) == "lowangen.LOW25",
		"Herberge 1 = KVIR02, Tempel 2 = GASH01, Herberge 10 = LOW15, Wirt der Taverne 16 = LOW25")
	var stall := ShopData.new()
	stall.index = TradeDSA2.MARKET_SHOP
	stall.kind = ShopData.Kind.HERBS
	stall.owner_gender = BuildingData.OwnerGender.FEMALE
	_expect(BuildingTalk.dialog_id(BuildingTalk.dialog_number(BuildingEntrance.Type.SHOP, stall)) == "markt.MARKETHF"
		and BuildingTalk.dialog_id(BuildingTalk.dialog_number(BuildingEntrance.Type.DEPOT, null, 2)) == "tiefhusen.TIEF27",
		"Marktstand Kräuterhändlerin = MARKETHF, Lagerhaus 2 = TIEF27")


## Gäste am besetzten Tisch: fest bzw. zufällig, Abklingzähler W5 + 5, stündlich herunter
func _check_table_guests() -> void:
	print("Tischgäste")
	var world := GameState.world
	var dice := GameState.rules.dice
	world.talk_cooldowns.clear()
	var lowangen := []
	for i in 8:
		lowangen.append(BuildingTalk.table_guest(10, world, dice))
	var seven := lowangen.slice(0, 7)
	seven.sort()
	_expect(seven == range(0x8C, 0x93) and lowangen[7] == -1, "Lowangen: sieben verschiedene Gäste, dann keiner (%s)" % [lowangen])
	_expect(world.talk_cooldowns.values().all(func(h: int) -> bool: return h >= 6 and h <= 10), "Abklingzähler 6–10 Stunden")
	for hour in 10:
		TalkSystem.count_down(world)
	_expect(world.talk_cooldowns.is_empty() and BuildingTalk.table_guest(4, world, dice) in [0xA0, 0xA1, 0xA2],
		"nach 10 Stunden wieder frei; Gashok: TAVGAS")
	_expect(BuildingTalk.table_guest(2, world, dice) == 0x93 and BuildingTalk.table_guest(2, world, dice) == -1,
		"Kvirasim (Taverne 2): Inrada, danach erst nach dem Abklingen")
	world.set_flag(BuildingTalk.DRUNKARD_FLAG, 1)
	var after_drunkard := BuildingTalk.table_guest(20, world, dice)
	world.set_flag(BuildingTalk.DRUNKARD_FLAG, 0)
	_expect(after_drunkard == -1 and BuildingTalk.table_guest(20, world, dice) == 0x94,
		"Tiefhusen: Jandor nur, solange der Säufer nicht dran war")
	world.talk_cooldowns.clear()


## Unterhalten in der Taverne nach dem Sitzplatz (Taverne 10 in Lowangen)
func _check_tavern() -> void:
	print("Taverne")
	var data := Database.building("tavern", 10) as TavernData
	var service := TavernService.new(data)
	service.visit = TavernRules.Visit.new(data)
	service.visit.seat = TavernRules.Seat.FREE_TABLE
	var clock: Clock = World.clock
	var done := [false]
	var run := func() -> void:
		await BuildingTalk.talk_in_tavern(service)
		done[0] = true
	run.call()
	await _frames(6)
	await _shot("table_empty")
	_mouse(MOUSE_BUTTON_LEFT, Vector2(320, 180))
	await _frames(4)
	_expect(done[0], "freier Tisch: „Außer Euch sitzt niemand am Tisch!“")

	service.visit.seat = TavernRules.Seat.OCCUPIED_TABLE
	service.visit.rounds_paid = 4
	var before := clock.now()
	done[0] = false
	run.call()
	await _frames(6)
	# Nach einem weggeklickten Hinweis nimmt der nächste erst nach `PopupList.CLICK_GRACE_MS` Klicks an
	await get_tree().create_timer(PopupList.CLICK_GRACE_MS / 1000.0 + 0.05).timeout
	_mouse(MOUSE_BUTTON_LEFT, Vector2(320, 180))
	await _frames(4)
	_expect(done[0] and clock.now() - before == 600, "vier Runden: die Gäste lallen nur (10 Minuten)")

	service.visit.rounds_paid = 0
	before = clock.now()
	done[0] = false
	run.call()
	await _frames(10)
	var talk := _talk()
	_expect(talk != null and talk.partner_name() in ["Albin Laikakis", "Mora Elbersen", "Goswin Meeltheuer",
		"Thisdan Gerrich", "Die Rote Livia", "Agdulf Merenbroth", "Rahjada"], "besetzter Tisch: ein Lowanger Gast (TAVLOW)")
	await _shot("table_guest")
	if talk != null:
		_press_topic(talk, DialogRunner.GETOFF)
		await _frames(3)
		_mouse(MOUSE_BUTTON_LEFT, Vector2(320, 180))
		await _frames(4)
	_expect(done[0] and clock.now() - before == Clock.HOUR_SECONDS, "nach dem Gespräch am Tisch eine Stunde")

	service.visit.seat = TavernRules.Seat.COUNTER
	before = clock.now()
	done[0] = false
	run.call()
	await _frames(10)
	talk = _talk()
	_expect(talk != null and talk.partner_name() == NltTexts.plain(_start_name("lowangen.LOW19")),
		"Theke: der Wirt (Taverne 10 = LOW19)")
	if talk != null:
		_press_topic(talk, DialogRunner.GETOFF)
		await _frames(3)
		_mouse(MOUSE_BUTTON_LEFT, Vector2(320, 180))
		await _frames(4)
	_expect(done[0] and clock.now() - before == 30 * 60, "nach dem Wirtsgespräch 30 Minuten")
	GameState.world.talk_cooldowns.clear()


## Wie das Original nach einer Antwort weitermacht (F139–F148)
func _check_continuing() -> void:
	print("Weiterreden, Ende ohne Abschied, neues Stichwort")
	var world := GameState.world
	# Essen beim Wirt (LOW15): das Fenster ist danach wieder da, das Gespräch geht weiter
	var runner := await _begin("lowangen.LOW15")
	_press_topic(_talk(), &"food")
	await _frames(6)
	_expect(_talk() != null and _talk().visible and runner.ending.is_empty(), "Essen beim Wirt: das Gespräch geht weiter")
	# Neues Stichwort bei erschöpfter Geduld: Ärger −1, ein bekanntes ändert nichts
	var learn: Callable = runner._handlers["learn_topic"]
	var new_topic := NltTexts.topic_id(0x2E)
	world.known_topics.erase(new_topic)
	runner.anger = runner.tolerance
	learn.call(runner, "", {"topic": String(new_topic)})
	var after_new := runner.anger
	runner.anger = runner.tolerance
	learn.call(runner, "", {"topic": String(new_topic)})
	_expect(after_new == runner.tolerance - 1 and runner.anger == runner.tolerance, "neues Stichwort: Ärger −1 (%d)" % after_new)
	world.known_topics.erase(new_topic)
	await _abort_talk()
	# Korima verabschiedet sich nicht: „Gesprächsende“ schließt das Fenster ohne weiteren Klick
	runner = await _begin("reise.FST135")
	_press_topic(_talk(), DialogRunner.GETOFF)
	await _frames(4)
	_expect(_talk() == null and runner.ending == "farewell", "Korima: Ende ohne Abschied")
	# Bordell in Tjolmar: statt des Abschieds das Angebot einer Nacht; „Nein“ beendet das Gespräch
	runner = await _begin("tjolmar.TJOL09")
	_press_topic(_talk(), DialogRunner.GETOFF)
	await _frames(4)
	var options: VBoxContainer = _talk().get_node("%Options") if _talk() != null else null
	_expect(options != null and options.visible and options.get_child_count() == 2, "Bordell: Abschied mit Angebot (Ja/Nein)")
	if _talk() != null:
		_talk()._pick(1, "option")
	await _frames(4)
	_expect(_talk() == null and runner.ending == "farewell", "Bordell: „Nein“ beendet das Gespräch")
	# Hinweise der Wirte in Lowangen: LOW10 Ailian, LOW13 und LOW14 Ansvell
	_expect(_sets_flag("lowangen.LOW10", "lowangen_ailian_known") and not _sets_flag("lowangen.LOW10", "game_ansvell_hint")
		and _sets_flag("lowangen.LOW13", "game_ansvell_hint") and _sets_flag("lowangen.LOW14", "game_ansvell_hint"),
		"Wirte: LOW10 nennt Ailian, LOW13 und LOW14 Ansvell")
	# Dragan, Pagon Droler, Unterkunft 24: danach keine Lust mehr
	for id: String in ["lowangen.LOW62", "lowangen.LOW63", "lowangen.LOW65"]:
		_expect(DialogRunner.find_file(id).flow(id).nodes.values().any(func(node: Dictionary) -> bool:
			return str(node.get("counter", "")) == "dialog_anger" and str(node.get("value", "")) == "tolerance+6"),
			"%s endet mit Ärger" % id)


func _sets_flag(dialog_id: String, flag: String) -> bool:
	return DialogRunner.find_file(dialog_id).flow(dialog_id).nodes.values().any(func(node: Dictionary) -> bool:
		return node.get("type", "") != "if" and JSON.stringify(node).contains("\"%s\"" % flag))


func _begin(dialog_id: String) -> DialogRunner:
	GameState.world.dialog_anger.erase(StringName(dialog_id))
	var runner := DialogRunner.new(DialogRunner.find_file(dialog_id), dialog_id)
	_start(runner)
	await _frames(8)
	return runner


func _abort_talk() -> void:
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	Input.parse_input_event(escape)
	await _frames(4)


## Ein Gespräch springt in ein Ereignis: Jandor (TIEF12B) → der Säufer von Tiefhusen (TH8) im Ereignisfenster
func _check_jump() -> void:
	print("Sprung in ein Ereignis")
	GameState.world.set_flag(&"game_first_inn_dream_seen", 1)   # Thema 45 Sternenschweif (`game_first_inn_dream_seen`)
	GameState.world.set_flag(BuildingTalk.DRUNKARD_FLAG, 0)
	var dialog_id := "tiefhusen.TIEF12B"
	GameState.world.dialog_anger.erase(StringName(dialog_id))
	var runner := DialogRunner.new(DialogRunner.find_file(dialog_id), dialog_id)
	var done := _start(runner)
	await _frames(8)
	_press_topic(_talk(), &"sternenschweif")
	await _frames(8)
	var window := _event_window()
	_expect(_talk() == null and window != null, "Sternenschweif: Gespräch zu, das Ereignis TH8 im Ereignisfenster")
	await _shot("jump")
	# „Nix da, erst reden …“ (zweite Antwort) bzw. Klicks bis zum Ende
	for step in 20:
		if done[0]:
			break
		window = _event_window()
		var options: Array = window.find_children("*", "PopupOption", true, false) if window != null else []
		if options.size() >= 2:
			(options[1] as PopupOption).pressed.emit()
		else:
			_mouse(MOUSE_BUTTON_LEFT, Vector2(320, 180))
		await _frames(6)
	_expect(done[0] and GameState.world.flag(BuildingTalk.DRUNKARD_FLAG) == 1
		and GameState.world.dialog_anger.get(StringName(dialog_id)) >= 4,
		"TH8 abgelehnt: Säufer-Merker 1 (morgen wieder), Jandor redet nicht mehr (Ärger = Geduld + 6)")
	GameState.world.set_flag(BuildingTalk.DRUNKARD_FLAG, 0)


func _event_window() -> EventWindow:
	for child in Ui.get_children():
		if child is EventWindow and not child.is_queued_for_deletion():
			return child
	return null


func _start_name(dialog_id: String) -> String:
	var flow := DialogRunner.find_file(dialog_id).flow(dialog_id)
	return str(flow.start().get("name", ""))


## Läuft das Gespräch im Hintergrund; done[0] wird true, sobald es endet
func _start(runner: DialogRunner) -> Array:
	var done := [false]
	var run := func() -> void:
		await runner.run()
		done[0] = true
	run.call()
	return done


func _talk() -> DialogTalk:
	for child in Ui.get_children():
		if child is DialogTalk and not child.is_queued_for_deletion():
			return child
	return null


func _topic_ids(talk: DialogTalk) -> Array:
	return talk.get_node("%Topics").get_children().filter(func(b: Node) -> bool: return not b.is_queued_for_deletion()) \
		.map(func(b: Button) -> StringName: return StringName(b.name.trim_prefix("Topic_")))


func _press_topic(talk: DialogTalk, id: StringName) -> void:
	var button := talk.get_node_or_null("%Topics/Topic_" + str(id)) as Button
	if button == null:
		_expect(false, "Stichwort %s im Menü" % id)
		return
	button.pressed.emit()


func _menu_options() -> Array:
	var found := []
	for option in _menu_buttons():
		found.append(option.text)
	return found


func _menu_buttons() -> Array[PopupOption]:
	var found: Array[PopupOption] = []
	for popup in Ui.get_children():
		if popup is PopupList and not popup.is_queued_for_deletion():
			for option in popup.find_children("*", "PopupOption", true, false):
				if not option.disabled and option.text != NltTexts.text("XDIALOG", 0):
					found.append(option)
	return found


func _press_menu(text: String) -> void:
	for option in _menu_buttons():
		if option.text == text:
			option.pressed.emit()
			return
	_expect(false, "Menüpunkt %s" % text)


func _mouse(button: MouseButton, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	var up := event.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)


func _shot(name_part: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(OUTPUT % name_part))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _expect(ok: bool, what: String) -> void:
	print(("ok     " if ok else "FEHLER ") + what)
	if not ok:
		_errors += 1
