class_name BotUi
extends EventUi
## Fenster des Bots (G18.12, CODE_DURCHSICHT §7 Stufe 4/5): beantwortet Ereignisse, Gespräche und Rückfragen ohne
## Bildschirm. Antworten kommen aus `answers` (der Reihe nach, vom Drehbuch gesetzt), sonst nach `strategy`: `first`
## (erste wählbare Antwort, Ja, kleinste Zahl) oder `random` (Zufall aus `rng`, fester Seed). Jeder Text landet im
## Protokoll (`lines`). Kämpfe laufen per Computer (`FightScreen.auto_play`).
##
## Der Bot setzt eine Instanz als `Ui.event_ui_override` und als `Ui.dialogs` ein.

var answers: Array = []
var strategy := "first"
var rng := RandomNumberGenerator.new()
## Protokollzeilen, zuletzt geschriebene zuletzt
var lines: PackedStringArray = []
## Kämpfe dieses Laufs: [Nummer, Ergebnis]
var fights: Array = []
## Ereignisse, die ein Fenster gezeigt haben (Auswahl der Abschnitte in `tools/bot.py`)
var touched := {}


## Zeilen auch sofort ausgeben (Fehlersuche: wo ein Lauf hängt)
var echo := false
## Gleiche Fenster hintereinander, ab denen der Bot ohne Vorgabe abbricht
const REPEAT_LIMIT := 2
var _last_window := ""
var _repeats := 0
## Wie oft ein Menü ohne Vorgabe beantwortet wurde, seit der letzten vorgegebenen Antwort (ein Menü, das sich mit
## Zwischentext wiederholt: „Wollt Ihr“ – Erzklumpen – „Wollt Ihr“ …); je Ort und Drehbuchschritt, damit die gleiche
## Frage auf mehreren Feldern (Geröll) nicht mitzählt
var _menu_counts := {}
## Wie oft derselbe Fenstertext in diesem Drehbuchschritt kam; ab `LOOP_LIMIT` hilft nur noch die letzte Antwort
var _window_counts := {}
const LOOP_LIMIT := 12
## Der Bot geht gerade nur vorbei (Weg zu einem anderen Ziel): ein Menü ohne vorgegebene Antwort bricht er ab, wenn es
## das zulässt (Magistrat, Brett, Erzhaufen am Weg)
var passing_by := false
var cancelable_now := false
## Stehende Antworten (Drehbuchschritt `immer`, bis Kapitelende): Fenstertext enthält den Schlüssel → die Antwort mit
## diesem Wortlaut, nur wenn das Fenster kommt (Brückenzoll zahlen, an der Opferschale vorbei)
var standing := {}
## Wie ein vorsichtiger Spieler, in jedem Kapitel: nicht nach dem Schuh graben (Schlange, Lotusgift), keine Spendenrunde
const HABITS := {"an dieser Stelle graben": "weiterziehen", "für Ihren Beistand danken": "Nein"}
## Drehbuchschritt `netz`: im nächsten Kampf der Kampfart 3 (Sumpfrantze) wirft der Held am Zug das Netz auf den ersten
## Gegner, danach Computerkampf bzw. Sofortsieg wie sonst
var net_pending := false
## Der Netzwächter wartet auf den ersten Heldenzug: der Bot übernimmt den Kampf dann nicht selbst (`_take_over`), sonst
## kämpfte er eine andere Begegnung per Computer statt sie per Testhilfe zu gewinnen
var net_watching := false


## Ein neuer Drehbuchschritt beginnt
func new_step() -> void:
	LocationEvents.whole_map_event = false
	_menu_counts.clear()
	_window_counts.clear()


func _note(kind: String, text: String) -> void:
	lines.append("%s: %s" % [kind, NltTexts.plain(text).replace("\n", " ").left(400)])
	if echo:
		print("    · " + lines[-1])
	for runner: EventRunner in EventRunner._active:
		if runner.flow != null:
			touched["ereignis:" + runner.flow.id] = true


func _pick(count: int, enabled: Callable = func(_i: int) -> bool: return true) -> int:
	if count <= 0:
		return -1
	# benannte Antworten warten auf ihr Fenster (`show_text`)
	if not answers.is_empty() and not answers[0] is String:
		return clampi(int(answers.pop_front()), -1, count - 1)
	var allowed: Array = range(count).filter(enabled)
	if allowed.is_empty():
		return -1
	return allowed[0] if strategy == "first" else allowed[rng.randi_range(0, allowed.size() - 1)]


# --- Ereignisse ----------------------------------------------------------------------------------------------------

func show_text(title: String, text: String, image: Dictionary, options: Array, cancelable: bool) -> int:
	return _keep_answers(_show_text.bind(title, text, image, options, cancelable))


## Ein Straßenereignis (Auslöser „ganze Karte“) kommt dem Drehbuch nur in die Quere: Es verbraucht keine der Antworten,
## die auf das eigentliche Ziel warten
func _keep_answers(ask: Callable) -> Variant:
	if not LocationEvents.whole_map_event or answers.is_empty():
		return ask.call()
	var kept := answers.duplicate()
	answers.clear()
	var result: Variant = ask.call()
	answers.assign(kept)
	return result


func _show_text(title: String, text: String, _image: Dictionary, options: Array, cancelable: bool) -> int:
	_note("Fenster", (title + " – " if not title.is_empty() else "") + text)
	# Ein Menü, das sich wiederholt, bis man abbricht (Relief, Rattenloch …): beim dritten Mal ohne Vorgabe wie ein Spieler
	# abbrechen statt ewig dieselbe Antwort zu geben
	cancelable_now = cancelable
	var key := title + "|" + text + "|" + str(options)   # Beutefenster: gleicher Text, weniger Gegenstände
	_repeats = _repeats + 1 if key == _last_window else 0
	_last_window = key
	var habit := _standing(title + " " + text, options)
	if habit >= 0:
		_note("Antwort", "%s (immer)" % str(options[habit].get("text", "") if options[habit] is Dictionary else options[habit]))
		return habit
	if passing_by and answers.is_empty() and cancelable and options.size() > 1:
		_note("Abbruch", "im Vorbeigehen")
		return -1
	if not answers.is_empty():
		_menu_counts.clear()
	elif options.size() > 1:
		var party := GameState.active()
		key += "|%s %s" % [party.map, party.field]
		_menu_counts[key] = _menu_counts.get(key, 0) + 1
	# Dasselbe Menü immer wieder, obwohl benannte Antworten auf ein anderes Fenster warten (Opferstelle: „Will noch einer …“)
	var place := "%s|%s %s" % [text, GameState.active().map, GameState.active().field]
	_window_counts[place] = _window_counts.get(place, 0) + 1
	if options.size() > 1 and _window_counts[place] > LOOP_LIMIT:
		_note("Abbruch", "Schleife, letzte Antwort")
		_window_counts.erase(place)
		return -1 if cancelable else options.size() - 1
	if answers.is_empty() and cancelable and options.size() > 1 \
			and (_repeats >= REPEAT_LIMIT or _menu_counts[key] > REPEAT_LIMIT):
		_note("Abbruch", "Fenster wiederholt sich")
		_repeats = 0
		_menu_counts.erase(key)
		return -1
	# ohne Abbruch (Ja/Nein, etwa das nächste Opfer im Tempel): die letzte Antwort, meist „Nein“
	if answers.is_empty() and not cancelable and options.size() > 1 and _menu_counts[key] > REPEAT_LIMIT:
		_note("Abbruch", "Fenster wiederholt sich, letzte Antwort")
		_menu_counts.erase(key)
		return options.size() - 1
	var choice := _named(options, title.is_empty() and text.is_empty()) if not answers.is_empty() \
			and answers[0] is String else _pick(options.size(), func(i: int) -> bool:
		return not (options[i] is Dictionary and options[i].get("disabled", false)))
	if choice >= 0:
		var option: Variant = options[choice]
		_note("Antwort", str(option.get("text", "") if option is Dictionary else option))
	return choice


## Stehende Antwort für dieses Fenster (Index) oder −1
func _standing(window: String, options: Array) -> int:
	var plain := NltTexts.plain(window)
	for key: String in standing:
		# der Schlüssel darf auch in einer Antwort stehen
		if not plain.containsn(key) and not options.any(func(option: Variant) -> bool:
				return NltTexts.plain(str(option.get("text", "") if option is Dictionary else option)).containsn(key)):
			continue
		for i in options.size():
			var option: Variant = options[i]
			if NltTexts.plain(str(option.get("text", "") if option is Dictionary else option)).containsn(str(standing[key])):
				return i
	return -1


## Antwort nach Namen (Drehbuch: `"artherion"` wählt das Gesprächsthema, sonst ein Stück des Wortlauts der Antwort). Passt keine
## Antwort dieses Fensters, wartet der Name auf das nächste (Begrüßung vor dem Fragemenü); im Fragemenü (`menu`) endet
## das Gespräch dann (−1)
func _named(options: Array, menu: bool) -> int:
	var wanted := String(answers[0])
	var topic := NltTexts.topic_name(StringName(wanted.to_lower()))
	var texts := options.map(func(option: Variant) -> String:
		return str(option.get("text", "") if option is Dictionary else option))
	for i in texts.size():
		if texts[i] == wanted or (not topic.is_empty() and texts[i] == topic) \
				or (topic.is_empty() and NltTexts.plain(texts[i]).containsn(wanted)):
			answers.pop_front()
			return i
	# Name eines Themas als Stück einer Antwort außerhalb des Fragemenüs (Jandora: „Wir suchen einen Geheimausgang“)
	if not topic.is_empty() and not menu:
		for i in texts.size():
			if NltTexts.plain(texts[i]).containsn(wanted):
				answers.pop_front()
				return i
	# Auswahl in einem Ereignis (kein Gespräch): der Name gehört einem späteren Fenster (Schlangen am Weg vor Artherion)
	if menu and not (not EventRunner._active.is_empty() and EventRunner._active.back() is DialogRunner):
		_note("Abbruch" if cancelable_now else "Antwort", "%s wartet auf ein anderes Fenster (zur Wahl: %s)" % [wanted,
			", ".join(texts)])
		return -1 if cancelable_now else 0
	if menu:
		answers.pop_front()
		_note("Fehlt", "Antwort %s (zur Wahl: %s)" % [wanted, ", ".join(texts)])
		return -1
	if passing_by and cancelable_now and options.size() > 1:
		_note("Abbruch", "im Vorbeigehen (%s wartet)" % wanted)
		return -1
	return 0 if not options.is_empty() else -1


func ask_number(text: String, minimum: int, maximum: int) -> int:
	return _keep_answers(_ask_number.bind(text, minimum, maximum))


func _ask_number(text: String, minimum: int, maximum: int) -> int:
	_note("Zahl", text)
	if not answers.is_empty() and not answers[0] is String:
		return clampi(int(answers.pop_front()), minimum, maximum)
	# Lager in Stadt und Dungeon: bis 8 Uhr schlafen
	if strategy == "first" and text.begins_with(NltTexts.text("CAMP", CampMode.TEXT_SLEEP_HOURS).get_slice("(", 0)):
		return maximum
	# Beute „Wie viele … mitnehmen?“ (SPOIL 2): ohne Vorgabe alles, wie bisher die ganze Zeile
	if strategy == "first" and text.begins_with(NltTexts.text("SPOIL", EventPlaceNodes.TEXT_HOW_MANY).get_slice("%", 0)):
		return maximum
	return minimum if strategy == "first" else rng.randi_range(minimum, maximum)


## Texteingabe: stehende Antwort (`immer`, Stück des Fenstertexts → Eingabe), sonst die nächste Antwort
func ask_text(text: String, _max_length: int) -> Variant:
	_note("Texteingabe", text)
	var plain := NltTexts.plain(text)
	for key: String in standing:
		if plain.containsn(key):
			return str(standing[key])
	return str(answers.pop_front()) if not answers.is_empty() else ""


func choose_heroes(title: String, candidates: Array[Hero], maximum: int) -> Array[Hero]:
	_note("Heldenwahl", title)
	var chosen: Array[Hero] = []
	for hero in candidates:
		if chosen.size() < maximum:
			chosen.append(hero)
	return chosen


func show_check(title: String, _sides: int, values: Array[int], success: bool, _hidden: bool, _corner: String) -> void:
	_note("Probe", "%s %s %s" % [title, values, "gelungen" if success else "misslungen"])


func show_checks(entries: Array, _sides: int, _hidden: bool, _corner: String) -> void:
	_note("Proben", str(entries.size()))


func show_failed(failed: PackedStringArray, _corner: String) -> void:
	_note("misslungen", ", ".join(failed))


func fight(fight_number: int, enemy_limit := 0, extra := {}) -> String:
	var options: Dictionary = extra.duplicate()
	options["auto"] = true
	_note("Kampf", str(fight_number))
	var win := FightScreen.auto_win
	if net_pending:
		options["auto"] = false
		FightScreen.auto_win = false
		net_watching = true
		_watch_for_net(win)
	var result := await super(fight_number, enemy_limit, options)
	FightScreen.auto_win = win
	fights.append([fight_number, result])
	_note("Kampfende", result)
	return result


## Netz-Schritt: auf den ersten Zug eines Helden warten; in Kampfart 3 das Netz werfen, dann wie sonst weiter
func _watch_for_net(win: bool) -> void:
	await _watch_for_net_turn(win)
	net_watching = false


func _watch_for_net_turn(win: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var screen: FightScreen = null
	for frame in 3600:
		await tree.process_frame
		screen = SceneRouter.current as FightScreen
		if screen != null and (screen.mode == FightScreen.Mode.FINISHED
				or screen._menu.visible and screen.active_slot != null):
			break
	if screen == null or screen.mode == FightScreen.Mode.FINISHED:
		return
	if screen.fight_kind == FightScene.Kind.FIRST_ENEMY_IDLE:
		await _throw_net(screen)
	if screen.mode == FightScreen.Mode.FINISHED:
		return
	if win:
		screen.debug_win()
	else:
		screen.auto_play = true
		screen._auto_play()


## Das Netz (aus irgendeinem Rucksack der Gruppe) in die linke Hand des Helden am Zug und auf den ersten Gegner werfen
func _throw_net(screen: FightScreen) -> void:
	var hero := screen.active_slot.hero
	var carrier: Hero = null
	var from := ""
	for other in GameState.active_heroes():
		for slot: String in Hero.BACKPACK_SLOTS:
			if carrier == null and other.item_at(slot) != null and other.item_at(slot).item_index == FightScreen.NET:
				carrier = other
				from = slot
	var target := screen._first_enemy()
	if carrier == null or target == null or not target.is_alive():
		_note("Netz", "kein Netz bzw. kein Ziel")
		return
	var held := hero.item_at(FightHeroSlot.LEFT_HAND)
	if held != null:
		hero.add_to_backpack(held, hero.count_at(FightHeroSlot.LEFT_HAND))
	hero.set_slot(FightHeroSlot.LEFT_HAND, carrier.remove_one(from), 1)
	await screen._use_item()
	if screen.mode != FightScreen.Mode.ITEM_TARGET:
		_note("Netz", "kein Zielmodus")
		return
	_note("Netz", "%s wirft auf %s" % [hero.character_name, target.display_name()])
	await screen._click_item_target(target.cell)
	net_pending = false


func hero_screen(_hero: Hero) -> void:
	_note("Heldenansicht", "übersprungen")


func run_scene(scene: PackedScene) -> Variant:
	var node := scene.instantiate()
	if node is MemoryGame:
		return await _play_memory(node)
	node.free()
	_note("Szene", "übersprungen")
	return null


## Das Aufdeckspiel wie ein Spieler: jede Karte einmal aufdecken und sich die Gewinnkarten merken, dann andere Karten
## aufdecken, bis keine Gewinnkarte mehr offen liegt, und zuletzt die drei Gewinnkarten nacheinander
func _play_memory(game: MemoryGame) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(game)
	var result := [-1]
	game.finished.connect(func(value: int) -> void: result[0] = value)
	var winners: Array[int] = []
	for i in game.cards.size():
		game.reveal(i)
		if game.cards[i] == MemoryGame.WINNER:
			winners.append(i)
	for i in game.cards.size():
		if not game.open.any(func(index: int) -> bool: return index in winners):
			break
		if i not in winners and i not in game.open:
			game.reveal(i)
	for i in winners:
		game.reveal(i)
	while result[0] < 0:
		await tree.process_frame
	game.queue_free()
	_note("Szene", "Aufdeckspiel %s" % ("gelöst" if result[0] == 1 else "aufgegeben"))
	return result[0]


func wait(_seconds: float) -> bool:
	return true


# --- Rückfragen der Regeln (Dialogs) -------------------------------------------------------------------------------

func message(text: String, _timeout := 0.0) -> void:
	_note("Hinweis", text)


func confirm(text: String) -> bool:
	_note("Frage", text)
	# stehende Antwort „Ja“/„Nein“ (Ausgang des Sumpfs am Weg: {"immer": {"Sumpf wirklich verlassen": "Nein"}})
	var habit := _standing(text, ["Ja", "Nein"])
	if habit >= 0:
		_note("Antwort", "%s (immer)" % ["Ja", "Nein"][habit])
		return habit == 0
	if not answers.is_empty() and not answers[0] is String:   # Antworten nach Namen warten auf ihr Fenster
		return bool(answers.pop_front())
	return true if strategy == "first" else rng.randi_range(0, 1) == 1


func choose(title: String, options: Array, disabled: Array = [], _tooltips: Dictionary = {}) -> int:
	_note("Auswahl", title)
	# eine benannte Antwort, die zu einer Option passt (z. B. „An einen besetzten Tisch“); sonst wartet sie auf ihr Fenster
	if not answers.is_empty() and answers[0] is String:
		for i in options.size():
			if i not in disabled and NltTexts.plain(str(options[i])).containsn(String(answers[0])):
				_note("Antwort", str(options[i]))
				answers.pop_front()
				return i
	return _pick(options.size(), func(i: int) -> bool: return i not in disabled)


func number(question: String, minimum: int, maximum: int) -> int:
	return ask_number(question, minimum, maximum)


func document(_image: Texture2D) -> void:
	_note("Dokument", "gezeigt")
