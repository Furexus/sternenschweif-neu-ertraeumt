extends Node
## Prüfung der Sackgassen-Schalter (G20.3, A54–A67, docs/FORUM_ABGLEICH.md): jede entschärfte Stelle einmal wie im
## Original (Schalter an) und einmal modern (aus), dazu der Sammelschalter. Fenster und Eingaben ersetzt
## `RunnerCheck.ScriptedUi`, Meldungen `RunnerCheck.ScriptedDialogs`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckDeadEnds.tscn

const RunnerCheck := preload("res://tests/check_event_runner.gd")
const EVENTS := "res://data/dsa/events/"

var _errors := 0


func _ready() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members():
		print("Keine Helden exportiert (tools/chr.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	Ui.dialogs = RunnerCheck.ScriptedDialogs.new()
	_check_master_switch()
	await _check_phex_hint()
	await _check_tiefhusen_warning()
	await _check_dragan_jandora()
	await _check_falkert()
	await _check_hostages()
	await _check_fake_stone()
	await _check_gavron_rumour()
	await _check_gavron_pauses()
	await _check_ailian()
	await _check_valpor()
	await _check_lynch_mob()
	await _check_leather()
	_check_kobold()
	await _check_lizards()
	await _check_tower_warning()
	_check_notebook()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Neues Spiel mit der Demogruppe, Geld und Schalter `option` (true = Original)
func _reset(option: StringName, original: bool) -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.active().money_heller = 5000
	Settings.rules.set(option, original)


## Ereignis `id` aus `file` laufen lassen; liefert [Ergebnis, ScriptedUi]
func _event(file: String, id: String, answers: Array = [], port := "", forced: Array = []) -> Array:
	var runner := EventRunner.new(load(EVENTS + file), id)
	var ui := RunnerCheck.ScriptedUi.new()
	ui.answers = answers
	ui.fight_port = port
	ui.patience = 40
	runner.ui = ui
	GameState.rules.dice.forced.assign(forced)
	var result: Variant = await runner.run()
	GameState.rules.dice.forced.clear()
	return [result, ui]


## Ab Knoten `node` eines Gesprächs (bzw. mit `file` eines Ereignisses); liefert [Ergebnis, ScriptedUi]
func _branch(id: String, node: String, answers: Array = [], forced: Array = [], file := "") -> Array:
	var runner: EventRunner = EventRunner.new(load(file), id) if not file.is_empty() \
		else DialogRunner.new(DialogRunner.find_file(id), id)
	var ui := RunnerCheck.ScriptedUi.new()
	ui.answers = answers
	ui.patience = 40
	runner.ui = ui
	GameState.rules.dice.forced.assign(forced)
	var result: Variant = await runner.run_branch(node)
	GameState.rules.dice.forced.clear()
	return [result, ui]


func _shown(ui: RunnerCheck.ScriptedUi, part: String) -> bool:
	return "\n".join(ui.texts).contains(part)


func _check_master_switch() -> void:
	print("Sammelschalter")
	var rules := Settings.rules
	rules.set_dead_ends(true)
	_expect(rules.dead_ends_original() and RuleOptions.DEAD_END_OPTIONS.all(func(o: StringName) -> bool: return rules.get(o)),
		"Sammelschalter an: alle 15 Stellen wie im Original")
	rules.set_dead_ends(false)
	_expect(not rules.dead_ends_original()
		and RuleOptions.DEAD_END_OPTIONS.all(func(o: StringName) -> bool: return not rules.get(o)),
		"Sammelschalter aus: alle 15 Stellen modern")
	_expect(RuleOptions.DEAD_END_OPTIONS.size() == 15, "15 Einzelschalter")


## A54: Hinweis an der Opferschale, solange höchstens 50 D geopfert sind
func _check_phex_hint() -> void:
	print("A54 Opferschale im Phex-Tempel")
	for original: bool in [true, false]:
		_reset(&"phex_offering_no_hint", original)
		var out: Array = await _event("dungeon_phextempel.devt", "phextempel.PT21", [1])
		_expect(_shown(out[1], "In den Rand der Schale") != original,
			"A54 %s: Hinweis %s" % [_side(original), "fehlt" if original else "erscheint"])


## A55: Herberge nach dem Angriff auf Hensger – modern erst eine Warnung
func _check_tiefhusen_warning() -> void:
	print("A55 Tiefhusen")
	for original: bool in [true, false]:
		_reset(&"tiefhusen_execution_no_warning", original)
		GameState.world.set_flag(&"tiefhusen_hensger_hostile")
		var out: Array = await _event("stadt_tiefhusen.devt", "tiefhusen.TH12")
		var warned := _shown(out[1], "baut sich der Wirt")
		_expect(warned != original and (GameState.world.flag(&"tiefhusen_inn_warned") != 0) != original
			and (out[0] == EventRunner.GAME_OVER) == original,
			"A55 %s: %s" % [_side(original), "gleich gerichtet" if original else "Warnung, hinausgeworfen"])
		if not original:
			out = await _event("stadt_tiefhusen.devt", "tiefhusen.TH12")
			_expect(not _shown(out[1], "baut sich der Wirt") and out[0] == EventRunner.GAME_OVER,
				"A55 modern: beim zweiten Mal wie im Original")


## A56: nach dem ersten Auftrag verrät Dragan den Weg über Jandora ohne eigene Auskunft
func _check_dragan_jandora() -> void:
	print("A56 Dragan und Jandora")
	for original: bool in [true, false]:
		_reset(&"dragan_jandora_costs_answer", original)
		GameState.world.set_flag(&"lowangen_dragan_quests_done", 1)
		await _event("stadt_lowangen.devt", "lowangen.LW18")
		var free := GameState.world.flag(&"lowangen_dragan_jandora_free") != 0
		_expect(free != original and (GameState.world.flag(&"lowangen_dragan_tip_jandora") == 1) != original,
			"A56 %s: Jandora-Auskunft %s" % [_side(original), "nicht geschenkt" if original else "geschenkt"])


## A57: Falkert löscht Dragans Auskunft nur im Original (das Gespräch mit Falkert, Laden 3)
func _check_falkert() -> void:
	print("A57 Falkert")
	var file: EditorFile = DialogRunner.find_file("lowangen.LOW67")
	for original: bool in [true, false]:
		_reset(&"falkert_clears_dragan", original)
		GameState.world.set_flag(&"lowangen_dragan_tip_falkert")
		var runner := DialogRunner.new(file, "lowangen.LOW67")
		var ui := RunnerCheck.ScriptedUi.new()
		ui.patience = 40
		runner.ui = ui
		var start := _node_with(file, "lowangen.LOW67", "counter", &"lowangen_special_shop")
		_expect(not start.is_empty(), "A57: Knoten des Ladens 3 gefunden")
		if start.is_empty():
			return
		await runner.run_branch(start)
		_expect(GameState.world.flag(&"lowangen_special_shop") == 3
			and (GameState.world.flag(&"lowangen_dragan_tip_falkert") == 0) == original,
			"A57 %s: Dragans Auskunft über Falkert %s" % [_side(original), "gelöscht" if original else "bleibt"])


## Erster Knoten des Typs `type`, der `name` (Merker/Zähler) setzt
func _node_with(file: EditorFile, flow_id: String, type: String, field: StringName) -> String:
	var nodes: Dictionary = file.flow(flow_id).nodes
	for key: String in nodes:
		var node: Dictionary = nodes[key]
		if node.get("type") == type and StringName(node.get("counter", node.get("flag", "")) as String) == field:
			return key
	return ""


## A58: zu zweit eine Geisel, allein ein Pfand
func _check_hostages() -> void:
	print("A58 Geiseln in der Ordensburg")
	for original: bool in [true, false]:
		for size: int in [2, 1]:
			_reset(&"eolan_two_hostages", original)
			GameState.active().members.resize(size)
			GameState.world.set_flag(&"lowangen_order_castle_quest_state", 1)
			# Zweig der Geiselforderung (Zustand 16 des Gesprächs), ① annehmen
			var out: Array = await _branch("lowangen.LOW48_1", "if_2", [0, 0, 0])
			var offer := "nur zu zweit" if size == 2 else "Allein, so so"
			var kind := GameState.world.flag(&"lowangen_hostage_kind")
			_expect(_shown(out[1], offer) != original and (original or kind == (1 if size == 2 else 2)),
				"A58 %s, %d Held(en): %s (Art %d)" % [_side(original), size,
				"kein Angebot" if original else "eigenes Angebot", kind])


## A59: der falsche Salamanderstein ist modern mit Magiekunde zu erkennen
func _check_fake_stone() -> void:
	print("A59 Falscher Salamanderstein")
	var stone := Database.item(252)
	for original: bool in [true, false]:
		_reset(&"fake_stone_undetectable", original)
		GameState.active_heroes()[0].add_to_backpack(stone)
		GameState.world.set_flag(&"lowangen_stone_lost_to_gavron")
		GameState.world.set_flag(&"kvirasim_elsurion_quest_state", 254)
		# Zweig nach der Beute (der Stein ist schon in der Gruppe), verdeckte Probe gelingt mit lauter Einsen
		var out: Array = await _branch("lowangen.LW16", "if_4", [], [1, 1, 1, 1, 1, 1], "res://data/dsa/events/stadt_lowangen.devt")
		_expect(_shown(out[1], "seltsam leblos") != original,
			"A59 %s: Stein %s" % [_side(original), "nicht erkannt" if original else "als leblos erkannt"])


## A60: modern verrät in Lowangen jeder zweite Gesprächspartner, wo Gavron abends trinkt
func _check_gavron_rumour() -> void:
	print("A60 Gerücht über Gavron")
	for original: bool in [true, false]:
		_reset(&"gavron_no_rumour", original)
		GameState.active().map = "LOWANGEN"
		var runner := DialogRunner.new(DialogRunner.find_file("lowangen.LOW67"), "lowangen.LOW67")
		var ui := RunnerCheck.ScriptedUi.new()
		runner.ui = ui
		GameState.rules.dice.forced.assign([1])
		var told: bool = await runner._gavron_rumour(DialogRunner.GAVRON_TOPIC)
		GameState.rules.dice.forced.assign([2])
		var missed: bool = await runner._gavron_rumour(DialogRunner.GAVRON_TOPIC)
		GameState.rules.dice.forced.clear()
		_expect(told != original and not missed and _shown(ui, "Orkentod") != original,
			"A60 %s: %s" % [_side(original), "kein Gerücht" if original else "Gerücht bei 1 auf W2, nicht bei 2"])
	GameState.active().map = "GASHOK"
	var elsewhere := DialogRunner.new(DialogRunner.find_file("lowangen.LOW67"), "lowangen.LOW67")
	elsewhere.ui = RunnerCheck.ScriptedUi.new()
	GameState.rules.dice.forced.assign([1])
	_expect(not await elsewhere._gavron_rumour(DialogRunner.GAVRON_TOPIC), "A60 modern: außerhalb Lowangens kein Gerücht")
	GameState.rules.dice.forced.clear()


## A61: modern ist Gavron am nächsten Abend wieder in der Taverne
func _check_gavron_pauses() -> void:
	print("A61 Gavrons Pause")
	for original: bool in [true, false]:
		_reset(&"gavron_pauses", original)
		GameState.world.set_flag(&"lowangen_gavron_pursuit_stage", 0xFF)
		await _event("gemeinsam.devt", "gemein.Tageswechsel")
		var stage := GameState.world.flag(&"lowangen_gavron_pursuit_stage")
		_expect(stage == (0xFE if original else 0), "A61 %s: nach Mitternacht Stufe %d" % [_side(original), stage])


## A62: nach dem ersten Besuch bei Ailian modern der Einbruch, gewonnen mit Beute; F78: der gewonnene Einbruch aus
## Fall 5 führt auch im Original zur Beute
func _check_ailian() -> void:
	print("A62 Ailians Tür, F78")
	_reset(&"ailian_single_visit", true)
	GameState.world.set_flag(&"lowangen_ailian_state", 5)
	var won: Array = await _event("stadt_lowangen.devt", "lowangen.LW15", [0], "won")
	_expect(won[1].fights == [164] and GameState.world.flag(&"lowangen_ailian_state") == 0xFF
		and GameState.world.flag(&"lowangen_gavron_pursuit_stage") == 0xFC, "F78: Einbruch (Fall 5) gewonnen → Beute, Zustand 255")
	for original: bool in [true, false]:
		_reset(&"ailian_single_visit", original)
		GameState.world.set_flag(&"lowangen_ailian_state", 2)
		var out: Array = await _event("stadt_lowangen.devt", "lowangen.LW15", [0], "won")
		var ui: RunnerCheck.ScriptedUi = out[1]
		var state := GameState.world.flag(&"lowangen_ailian_state")
		_expect((ui.fights == [164]) != original and (state == 0xFF) != original,
			"A62 %s: %s (Zustand %d)" % [_side(original), "kein Einbruch" if original else "Einbruch, Beute", state])


## A63: modern öffnet Valpor auch nach dem vierten Besuch
func _check_valpor() -> void:
	print("A63 Valpor")
	for original: bool in [true, false]:
		_reset(&"valpor_four_visits", original)
		GameState.world.set_flag(&"gashok_valpor_visits", 5)
		var out: Array = await _event("stadt_gashok.devt", "gashok.G11", [1])
		var ui: RunnerCheck.ScriptedUi = out[1]
		var opened: bool = ui.images.any(func(path: Variant) -> bool: return str(path).contains("HEADS"))
		# modern nennt Valpor die Namen, danach ist der Zähler erledigt (255); im Original bleibt er bei 5
		_expect(opened != original and (GameState.world.flag(&"gashok_valpor_visits") == 5) == original,
			"A63 %s: fünfter Besuch %s" % [_side(original), "abgewiesen" if original else "eingelassen"])


## A64: Lynchmob ohne Dokument – modern Prügel, Geld weg, Hausverbot; das Dokument hebt es auf
func _check_lynch_mob() -> void:
	print("A64 Lynchmob in Gashok")
	for original: bool in [true, false]:
		_reset(&"gashok_lynch_execution", original)
		GameState.world.set_flag(&"game_murder_pursuit_days", 1)
		# A97 (T-11): modern fragt der Mob zuerst – „abwarten?“ (zweite Antwort) führt zum Ablauf ohne Rede
		var out: Array = await _event("stadt_gashok.devt", "gashok.G17", [1])
		var banned := GameState.world.flag(&"gashok_lynch_banned") != 0
		_expect((out[0] == EventRunner.GAME_OVER) == original and banned != original
			and (original or GameState.active().money_heller == 0),
			"A64 %s: %s" % [_side(original), "Spielende" if original else "Prügel, Geld weg, Hausverbot"])
	# Hausverbot in Gashoks Herbergen und Läden
	var screen := BuildingScreen.new()
	GameState.active().map = "GASHOK"
	_expect(await screen._lynch_banned(BuildingEntrance.Type.INN), "A64: Herberge in Gashok verweigert den Einlass")
	_expect(not await screen._lynch_banned(BuildingEntrance.Type.TEMPLE), "A64: Tempel bleibt offen")
	GameState.active_heroes()[0].add_to_backpack(Database.item(297))
	_expect(not await screen._lynch_banned(BuildingEntrance.Type.SHOP)
		and GameState.world.flag(&"gashok_lynch_banned") == 0, "A64: Dokument vorgezeigt hebt das Hausverbot auf")
	screen.free()


## A65: verlorenes Lederzeug – modern öffnet sich die Treppe, sobald die Gruppe nichts mehr davon trägt
func _check_leather() -> void:
	print("A65 Lederzeug")
	for original: bool in [true, false]:
		_reset(&"leather_lost_locks_stairs", original)
		GameState.world.set_flag(&"binge7_stairs_15_2_locked")
		var out: Array = await _event("dungeon_binge7.devt", "binge7.B7-1")
		var locked := GameState.world.flag(&"binge7_stairs_15_2_locked") != 0
		_expect(locked == original and _shown(out[1], "dumpfes Knirschen") != original,
			"A65 %s: Treppe %s" % [_side(original), "bleibt zu" if original else "öffnet sich"])


## A66: der Kobold schickt modern niemanden in die geschlossene Kammer (9,4) der Ebene 2
func _check_kobold() -> void:
	print("A66 Kobold")
	for original: bool in [true, false]:
		_reset(&"kobold_closed_chamber", original)
		GameState.active().map = "BINGE3"
		EventGroups._kobold_scatter(2)
		var maps := GameState.groups.filter(func(p: Party) -> bool: return p.has_members()) \
			.map(func(p: Party) -> String: return "%s %s" % [p.map, p.field])
		var closed := maps.has("BINGE2 (9, 4)")
		_expect(closed == original, "A66 %s: %s" % [_side(original), ", ".join(maps)])


## A67: die Echsen verzeihen modern eine Beleidigung, wenn das Untier tot ist
func _check_lizards() -> void:
	print("A67 Echsendorf")
	for original: bool in [true, false]:
		_reset(&"lizards_never_forgive", original)
		for flag: StringName in [&"suempfe_lizard_village_visited", &"suempfe_lizards_insulted", &"suempfe_monster_killed"]:
			GameState.world.set_flag(flag)
		var out: Array = await _event("dungeon_suempfe.devt", "suempfe.SU-5")
		var ui: RunnerCheck.ScriptedUi = out[1]
		_expect(ui.texts.is_empty() == original, "A67 %s: %s (%d Fenster)" % [_side(original),
			"kein Gespräch" if original else "Gespräch", ui.texts.size()])


## C-12 (ohne Schalter): Warnung vor dem Turm, „Nein“ betritt ihn nicht
func _check_tower_warning() -> void:
	print("C-12 Turm des Schwarzmagiers")
	_reset(&"kobold_closed_chamber", false)
	GameState.world.set_flag(&"suempfe_witch_quest_state", 1)
	var out: Array = await _event("dungeon_suempfe.devt", "suempfe.SU-8", [1], "won")
	var ui: RunnerCheck.ScriptedUi = out[1]
	_expect(_shown(ui, "ungutes Gefühl") and ui.fights.is_empty(), "C-12: Warnung, „Nein“ → kein Kampf")
	out = await _event("dungeon_suempfe.devt", "suempfe.SU-8", [0], "won")
	ui = out[1]
	_expect(_shown(ui, "ungutes Gefühl") and not ui.fights.is_empty(), "C-12: „Ja“ → Kampf im Turm %s" % [ui.fights])


## C-12: das Notizbuch (eigener Gegenstand 402) mit den Hinweisen liegt in Truhe 7 der Sümpfe
func _check_notebook() -> void:
	print("C-12 Notizbuch")
	var book := Database.item(402)
	_expect(book != null and book.document_pages.size() == 4 and book.usable, "C-12: Notizbuch 402 mit vier Seiten")
	var scene: PackedScene = load("res://locations/maps/NATURE.tscn")
	var chest := scene.instantiate().get_node_or_null("Fields/Chest_43_28")
	_expect(chest != null and chest.contents.any(func(s: ItemStack) -> bool: return s.item == book),
		"C-12: Notizbuch in Truhe 7 (43,28)")
	if chest != null:
		chest.get_parent().get_parent().free()


func _side(original: bool) -> String:
	return "Original" if original else "modern"


func _expect(condition: bool, text: String) -> void:
	print(("  ok   " if condition else "  FEHLER ") + text)
	if not condition:
		_errors += 1
