extends Node
## Prüfung des Ereignisläufers (G6.2): Formeln, Bedingungen, Platzhalter, ein gebautes Ereignis mit
## allen Kernknoten (Text mit Antworten, Zufall je Held, der Reihe nach, Zähler, für jeden Helden,
## Auswirkungen, Gegenstände, Sprung, Ende), das Straßenereignis S16 (Taschendieb) und ein Lauf durch
## alle DSA-Ereignisse mit vorgegebenen Antworten (jedes endet, keine unaufgelösten Platzhalter in den
## gezeigten Texten). Fenster und Eingaben ersetzt `ScriptedUi`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckEventRunner.tscn

var _errors := 0


## Antwortet ohne Fenster: Antworten der Reihe nach aus `answers` (sonst die erste), merkt sich alle
## gezeigten Texte
class ScriptedUi extends EventUi:
	var answers: Array = []
	## Nach so vielen Fenstern Abbruch (Menüs, die sich bis zum Abbruch wiederholen)
	var patience := 1 << 30
	var texts: PackedStringArray = []
	var titles: PackedStringArray = []
	var images: Array = []
	## Wie viele Antworten jede Frage hatte
	var option_counts: Array[int] = []

	## Wie oft die Heldenansicht offen war; Ergebnis von „Godot-Szene“
	var hero_screens := 0
	var scene_result: Variant = null

	func hero_screen(_hero: Hero) -> void:
		hero_screens += 1

	func run_scene(_scene: PackedScene) -> Variant:
		return scene_result

	func show_text(title: String, text: String, image: Dictionary, options: Array, _cancelable: bool) -> int:
		titles.append(title)
		if not options.is_empty():
			option_counts.append(options.size())
		texts.append(text)
		images.append(EventImage.path(image))
		if options.is_empty():
			return -1
		var answer: int = answers.pop_front() if not answers.is_empty() else 0
		if texts.size() > patience:
			return -1
		return clampi(answer, -1, options.size() - 1)

	func ask_number(_text: String, minimum: int, maximum: int) -> int:
		return clampi(answers.pop_front() if not answers.is_empty() else minimum, minimum, maximum)

	func ask_text(_text: String, _max_length: int) -> Variant:
		return answers.pop_front() if not answers.is_empty() else ""

	func choose_heroes(_title: String, candidates: Array[Hero], _maximum: int) -> Array[Hero]:
		var chosen: Array[Hero] = []
		if not candidates.is_empty():
			chosen.append(candidates[0])
		return chosen

	func wait(_seconds: float) -> bool:
		return false

	## Hinweisfenster (`message`, z. B. der Flug auf dem Hexenbesen)
	var messages: PackedStringArray = []

	func message(text: String, _timeout := 0.0) -> void:
		messages.append(text)

	## Gezeigte Proben: [Titel, Augen, gelungen, verdeckt, Ecke]
	var checks: Array = []
	## Ausgang des nächsten Kampfs („“ = keine Kampfszene)
	var fight_port := ""
	var fights: Array[int] = []

	func show_check(title: String, _sides: int, values: Array[int], success: bool, hidden: bool, corner: String) -> void:
		checks.append([title, values, success, hidden, corner])

	## Mehrere Helden zugleich: wie einzeln gemerkt, dazu wie oft gemeinsam gezeigt
	var grouped := 0
	var failed_lines := PackedStringArray()

	func show_checks(entries: Array, _sides: int, hidden: bool, corner: String) -> void:
		grouped += 1
		for entry: Dictionary in entries:
			checks.append([entry.title, entry.values, entry.success, hidden, corner])

	func show_failed(lines: PackedStringArray, _corner: String) -> void:
		failed_lines.append_array(lines)

	## Gegnerzahl des letzten Kampfs (0 = alle)
	var enemy_limit := 0
	## Zusatzangaben des letzten Kampfs (Initiative `fight_param`, `can_flee`)
	var fight_extra := {}

	func fight(fight_number: int, limit := 0, extra := {}) -> String:
		fights.append(fight_number)
		enemy_limit = limit
		fight_extra = extra
		return fight_port


## Fenster der Truhen und Türen ohne Klick: erste Wahl bzw. größte Zahl, merkt sich die Texte
class ScriptedDialogs extends Dialogs:
	var texts: PackedStringArray = []
	var choices: Array = []

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func choose(title: String, options: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		return choices.pop_front() if not choices.is_empty() else (0 if not options.is_empty() else -1)

	func number(_question: String, _minimum: int, maximum: int) -> int:
		return maximum


func _ready() -> void:
	GameState.new_game()
	GameState.fill_demo_group()
	if not GameState.active().has_members():
		print("Keine Helden exportiert (tools/chr.py) - Pruefung uebersprungen.")
		get_tree().quit(0)
		return
	_check_formulas()
	_check_conditions()
	_check_placeholders()
	await _check_built_event()
	await _check_street_event()
	_check_catalog()
	Ui.dialogs = ScriptedDialogs.new()
	await _check_chest()
	await _check_stash()
	await _check_voices()
	await _check_companions()
	await _check_places_and_states()
	await _check_dice_and_fights()
	await _check_new_nodes()
	await _check_nodes_2()
	await _check_forced_start()
	await _check_item_destroy()
	await _check_full_backpack()
	await _check_eolan()
	await _check_swamp_witch()
	await _check_dungeon_fixes()
	await _check_jewellery_and_pits()
	await _check_original_flow()
	await _check_talent_events()
	await _check_idea_events()
	await _check_spell_events()
	await _check_travel_fixes()
	await _check_misc_fixes()
	await _check_broom_flight()
	await _check_gerlanje()
	await _check_new_finds()
	await _check_all_events()
	await _check_bengram()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## G18.4: Auswirkung `item_destroy` (bis dahin ohne Handler), Lagerwert `camp_guard_awake` im Lauf statt statisch
## Heldenansicht, in der der Spieler Platz schafft: leert beim Öffnen den ersten Rucksackplatz des Helden
class FreeingUi extends ScriptedUi:
	func hero_screen(hero: Hero) -> void:
		hero_screens += 1
		hero.set_slot(Hero.BACKPACK_SLOTS[0], null)


## Gegenstand aus einem Ereignis bei vollem Gepäck (A42, Forum B-35): DSA2 verfällt er stumm, ein questrelevanter bleibt
## aber am Ort liegen; modern zeigt ein Fenster den Rest: „Jetzt nehmen“, „Etwas wegwerfen“, „Gepäck ordnen“, „Liegen
## lassen“. Liegengelassenes bietet `LeftItems.offer_here` an derselben Stelle wieder an
func _check_full_backpack() -> void:
	print("Volles Gepäck (A42, B-35)")
	var heroes := GameState.active_heroes()
	var key := Database.item(306)
	var other_key := Database.item(273)
	var filler := Database.item(14)
	if key == null or other_key == null or filler == null:
		print("       Gegenstände nicht exportiert - übersprungen")
		return
	var world := GameState.world
	var saved_left := world.left_items.duplicate(true)
	world.left_items.clear()
	_expect(LeftItems.is_quest_item(key) and LeftItems.is_quest_item(other_key) and not LeftItems.is_quest_item(filler),
		"B-35: Eisenschlüssel und Gußeisenschlüssel sind questrelevant, der Dolch nicht")
	# Rucksäcke merken und mit Dolchen füllen (nicht stapelbar)
	var saved := {}
	for hero in heroes:
		saved[hero] = [hero.backpack.duplicate(), hero.backpack_counts.duplicate()]
	var fill := func() -> void:
		for hero in heroes:
			for slot: String in Hero.BACKPACK_SLOTS:
				hero.set_slot(slot, filler)
	fill.call()
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "receive_item_1"}},
		"receive_item_1": {"type": "receive_item", "item": 306, "count": 1, "next": {}}}}]}
	var lying := func(index: int) -> int:
		var total := 0
		for entry: Dictionary in world.left_items.get(LeftItems.place_key(), []):
			if int(entry.item) == index:
				total += int(entry.count)
		return total
	var saved_switch := Settings.rules.event_items_lost_when_full
	Settings.rules.event_items_lost_when_full = true
	var runner := _runner(data)
	await runner.run()
	var ui: ScriptedUi = runner.ui
	_expect(EventConditions.count_items(heroes, {"item": 306}) == 0 and ui.texts.size() == 1
		and ui.texts[0].contains(key.item_name) and lying.call(306) == 1,
		"DSA2: kein Fenster, aber der questrelevante Schlüssel bleibt am Ort liegen (mit Hinweis)")
	world.left_items.clear()
	Settings.rules.event_items_lost_when_full = false
	runner = _runner(data)
	ui = runner.ui
	ui.answers = [3]
	await runner.run()
	_expect(EventConditions.count_items(heroes, {"item": 306}) == 0 and ui.texts.size() == 2
		and ui.texts[0].contains(key.item_name) and lying.call(306) == 1,
		"Modern: Fenster mit dem Rest, „Liegen lassen“ legt den Schlüssel hier ab")
	# wieder anbieten: noch voll -> Fenster, „Etwas wegwerfen“ (erster Held, erster Platz: ein Dolch), dann passt er
	ui = ScriptedUi.new()
	ui.answers = [0, 1, 0]
	var daggers := EventConditions.count_items(heroes, {"item": 14})
	await LeftItems.offer_here(ui)
	_expect(EventConditions.count_items(heroes, {"item": 306}) == 1 and lying.call(306) == 0
		and ui.texts[0].contains("Hier liegt noch") and EventConditions.count_items(heroes, {"item": 14}) == daggers - 1,
		"B-35: beim Wiederkommen „aufnehmen?“, Dolch weggeworfen, Schlüssel genommen (%s; Dolche %d -> %d)" % [
			" | ".join(ui.texts), daggers, EventConditions.count_items(heroes, {"item": 14})])
	_drop_item(306)
	# einen questrelevanten Gegenstand wegwerfen: er bleibt ebenfalls hier liegen
	fill.call()
	heroes[0].set_slot(Hero.BACKPACK_SLOTS[0], other_key)
	runner = _runner(data)
	ui = runner.ui
	ui.answers = [1, 0]
	await runner.run()
	_expect(EventConditions.count_items(heroes, {"item": 306}) == 1 and EventConditions.count_items(heroes, {"item": 273}) == 0
		and lying.call(273) == 1, "B-35: weggeworfener Gußeisenschlüssel bleibt am Ort, der neue Schlüssel passt")
	_drop_item(306)
	world.left_items.clear()
	# Liegenlassen eines gewöhnlichen Gegenstands: verloren wie bisher
	fill.call()
	var dagger_data := data.duplicate(true)
	dagger_data.events[0].nodes.receive_item_1.item = 14
	runner = _runner(dagger_data)
	ui = runner.ui
	ui.answers = [3]
	await runner.run()
	_expect(world.left_items.is_empty() and ui.texts.size() == 1, "B-35: ein Dolch bleibt nicht liegen")
	runner = _runner(data)
	ui = FreeingUi.new()
	runner.ui = ui
	ui.answers = [0, 2, 0]
	await runner.run()
	_expect(EventConditions.count_items(heroes, {"item": 306}) == 1 and ui.hero_screens == 1,
		"Modern: „Jetzt nehmen“ scheitert, „Gepäck ordnen“ schafft Platz, danach passt der Schlüssel")
	_drop_item(306)
	# immer dieselbe Antwort (Prüfläufe): kein Endlosfenster
	fill.call()
	runner = _runner(data)
	ui = runner.ui
	await runner.run()
	_expect(ui.texts.size() <= 4, "Modern: feste Antwort „Jetzt nehmen“ endet nach dem Fehlschlag (%d Fenster)" % ui.texts.size())
	Settings.rules.event_items_lost_when_full = saved_switch
	world.left_items = saved_left
	for hero: Hero in saved:
		for slot: String in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, null)
		for slot: String in saved[hero][0]:
			hero.set_slot(slot, saved[hero][0][slot], saved[hero][1].get(slot, 1))


func _check_item_destroy() -> void:
	print("Gegenstände verlieren, Werte im Lauf")
	var hero := GameState.active().members[0]
	# LE-Verlust mit Untergrenze `limit` (BZ2-19: −50, höchstens bis auf 10; gefunden vom Pfadläufer G15.12)
	var life_before := hero.life
	hero.life = 30
	var limit_data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "effect_1"}},
		"effect_1": {"type": "effect", "target": "party", "stat": "le", "amount": "-50", "limit": 10, "next": {}}}}]}
	await _runner(limit_data).run()
	_expect(hero.life == 10 and not hero.dead, "LE −50 mit Untergrenze 10: der Held behält 10 LE")
	hero.life = life_before
	# Gegenstand erhalten wie im Original: auf den vorhandenen Stapel bis 99, der Rest in einen neuen Platz
	# (vorher legte der Ereignisknoten alles als einen Stapel ab, z. B. 193 Pfeile; gefunden vom Pfadläufer G15.12)
	var arrow := Database.item(10)
	var free_slot := ""
	for slot: String in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot) == null:
			free_slot = slot
			break
	if arrow != null and arrow.stackable and not free_slot.is_empty():
		var arrows_before := EventConditions.count_items([hero], {"item": 10})
		hero.set_slot(free_slot, arrow, 90)
		var receive_data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
			"start": {"type": "start", "next": {"out": "receive_item_1"}},
			"select_hero_1": {"type": "select_hero", "mode": "first", "next": {"out": "receive_item_1"}},
			"receive_item_1": {"type": "receive_item", "item": 10, "count": 20, "next": {}}}}]}
		await _runner(receive_data).run()
		var stacks: Array = Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool:
			return hero.item_at(slot) == arrow).map(func(slot: String) -> int: return hero.count_at(slot))
		_expect(EventConditions.count_items([hero], {"item": 10}) == arrows_before + 110 and stacks.all(
			func(n: int) -> bool: return n <= 99), "Gegenstand erhalten: Stapel höchstens 99 (%s)" % [stacks])
		for slot: String in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot) == arrow and slot != free_slot:
				hero.backpack.erase(slot)
				hero.backpack_counts.erase(slot)
		hero.backpack.erase(free_slot)
		hero.backpack_counts.erase(free_slot)
	var dagger := Database.item(14)
	hero.set_slot(Hero.HANDS[1], dagger, 1)
	var personal := Database.item(255)
	hero.set_slot(Hero.HANDS[0], personal, 1)
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "select_hero_1"}},
		"select_hero_1": {"type": "select_hero", "mode": "first", "next": {"out": "effect_1"}},
		"effect_1": {"type": "effect", "target": "ref", "ref": "select_hero_1", "stat": "item_destroy", "slot": "left_hand",
			"next": {"out": "effect_2"}},
		"effect_2": {"type": "effect", "target": "ref", "ref": "select_hero_1", "stat": "item_destroy", "slot": "right_hand",
			"keep_items": [255], "next": {}}}}]}
	var runner := _runner(data)
	await runner.run()
	_expect(hero.item_at(Hero.HANDS[1]) == null and hero.item_at(Hero.HANDS[0]) == personal,
		"item_destroy: linke Hand weg, Ausnahme (Item 255) bleibt")
	var filled := Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool: return hero.item_at(slot) != null).size()
	data.events[0].nodes.effect_1.slot = "random_backpack"
	data.events[0].nodes.effect_1.next = {}
	runner = _runner(data)
	await runner.run()
	var after := Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool: return hero.item_at(slot) != null).size()
	_expect(filled == 0 or after == filled - 1, "item_destroy: ein zufälliger Rucksackplatz (%d → %d)" % [filled, after])
	GameState.rules.dice.forced.assign([21])
	data.events[0].nodes.effect_1.slot = "backpack"
	data.events[0].nodes.effect_1.chance = 20
	runner = _runner(data)
	await runner.run()
	GameState.rules.dice.forced.clear()
	_expect(Hero.BACKPACK_SLOTS.filter(func(slot: String) -> bool: return hero.item_at(slot) != null).size() == after,
		"item_destroy mit 20 %: W100 = 21 → nichts verloren")
	runner = _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {"start": {"type": "start"}}}]})
	runner.extra_values["camp_guard_awake"] = true
	_expect(EventEngine.query(runner, {"kind": "engine", "name": "camp_guard_awake"})
		and not EventEngine.query(_runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {"start": {"type": "start"}}}]}),
			{"kind": "engine", "name": "camp_guard_awake"}), "camp_guard_awake kommt aus dem Lauf")
	GameState.new_game()
	GameState.fill_demo_group()
	_expect(not GameState.world.jail_switch_pending and not GameState.active().last_step_backward,
		"neues Spiel: kein Kerker-Umschalten, kein Rückwärtsschritt übrig")


func _runner(data: Dictionary, flow_id := "test.1") -> EventRunner:
	var runner := EventRunner.new(EditorFile.from_json(data, EditorFile.Kind.EVENTS), flow_id)
	runner.ui = ScriptedUi.new()
	return runner


## A97 (Z-02): Eine Hexe erkennt Gerlanje (G7) mit einem verdeckten Hexenblick: 1 AE, 15 AP, Merker, Tagebuch; mit A97 DSA2
## oder ohne Hexe nur der Laden
func _check_gerlanje() -> void:
	const GASHOK := "res://data/dsa/events/stadt_gashok.devt"
	var heroes := GameState.active_heroes()
	var witch: Hero = heroes[0]
	var saved_class := witch.hero_class
	var saved_switch := Settings.rules.no_extra_probes
	var spell := Database.spell_by_number(58)
	var saved_value := witch.spell_value(spell.spell_name)
	var run := func(answers: Array) -> EventRunner:
		var runner := EventRunner.new(load(GASHOK), "gashok.G7")
		var ui := ScriptedUi.new()
		ui.answers = answers
		runner.ui = ui
		await runner.run()
		return runner
	witch.hero_class = Hero.HeroClass.WITCH
	witch.spells[spell.spell_name] = 5
	var saved_max := witch.max_astral
	witch.max_astral = maxi(witch.max_astral, 20)
	witch.astral_energy = witch.max_astral
	GameState.world.set_flag(&"gashok_gerlanje_sister", 0)
	Settings.rules.no_extra_probes = true
	var runner: EventRunner = await run.call([])
	_expect(GameState.world.flag(&"gashok_gerlanje_sister") == 0 and (runner.ui as ScriptedUi).texts.is_empty(),
		"G7 mit A97 DSA2: nur der Laden")
	Settings.rules.no_extra_probes = false
	var astral := witch.astral_energy
	var ap := witch.adventure_points
	var diary := GameState.world.diary.size()
	runner = await run.call([0])
	var texts := "\n".join((runner.ui as ScriptedUi).texts)
	_expect(GameState.world.flag(&"gashok_gerlanje_sister") == 1 and witch.astral_energy == astral - 1
		and witch.adventure_points == ap + 15 and texts.contains("Tochter Satuarias") and texts.contains("westlich von Arsingen")
		and GameState.world.diary.size() == diary + 1, "G7: Hexenblick (1 AE, 15 AP), Hexenzirkel mit Tagebuch")
	runner = await run.call([])
	_expect(witch.astral_energy == astral - 1 and "\n".join((runner.ui as ScriptedUi).texts).contains("wissend"),
		"G7 später: Gerlanje erkennt Euch wieder, kein AE")
	GameState.world.set_flag(&"gashok_gerlanje_sister", 0)
	witch.hero_class = Hero.HeroClass.WARRIOR
	runner = await run.call([])
	_expect(GameState.world.flag(&"gashok_gerlanje_sister") == 0, "G7 ohne Hexe: nur der Laden")
	witch.hero_class = saved_class
	witch.spells[spell.spell_name] = saved_value
	witch.max_astral = saved_max
	witch.astral_energy = mini(witch.astral_energy, saved_max)
	Settings.rules.no_extra_probes = saved_switch


## Flug auf dem Hexenbesen (A94, `auto_success`): die Hexe mit Besen besteht ohne Würfeln (eigener Ausgang „auto“, Fenster
## mit ihrem Namen), beim besten Helden geht sie vor; nicht mit Schalter an, ohne Besen, mit zerbrochenem Besen oder als
## anderer Heldentyp. Bei „alle würfeln“ (wie W1) würfeln nur die übrigen, und das Opfer ist nie die Hexe (`exclude_auto`).
func _check_broom_flight() -> void:
	print("Flug auf dem Hexenbesen (A94)")
	var broom_item := Database.item(140)
	var heroes := GameState.active_heroes()
	if broom_item == null or heroes.size() < 2:
		print("       Hexenbesen nicht exportiert - übersprungen")
		return
	var witch: Hero = heroes[0]
	var saved_class := witch.hero_class
	var slot: String = Hero.BACKPACK_SLOTS[0]
	var saved_item: Item = witch.item_at(slot)
	var saved_count := int(witch.backpack_counts.get(slot, 1))
	var saved_switch := Settings.rules.no_broom_flight
	var broom := broom_item.duplicate() as Item
	witch.set_slot(slot, broom)
	witch.hero_class = Hero.HeroClass.WITCH
	Settings.rules.no_broom_flight = false
	var auto := {"classes": [Hero.HeroClass.WITCH], "items": [140], "rule": "no_broom_flight"}
	var single := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "hidden_check_1"}},
		"hidden_check_1": {"type": "hidden_check", "check": {"kind": "skill", "id": 10, "modifier": 99},
			"performer": "best", "auto_success": auto, "auto_success_text": "{hero:hidden_check_1} fliegt.",
			"next": {"auto": "text_1", "success": "text_2", "fail": "text_3"}},
		"text_1": {"type": "text", "text": "AUTO", "next": {}},
		"text_2": {"type": "text", "text": "OK", "next": {}},
		"text_3": {"type": "text", "text": "FAIL", "next": {}}}}]}
	var run := func() -> ScriptedUi:
		var single_runner := _runner(single)
		await single_runner.run()
		return single_runner.ui
	var ui: ScriptedUi = await run.call()
	_expect(ui.texts == PackedStringArray(["AUTO"]) and ui.messages == PackedStringArray(["%s fliegt." % witch.character_name])
		and ui.checks.is_empty(), "modern: die Hexe mit Besen geht als beste vor, fliegt ohne Würfeln (Fenster, Ausgang auto)")
	Settings.rules.no_broom_flight = true
	ui = await run.call()
	_expect(ui.texts == PackedStringArray(["FAIL"]) and ui.messages.is_empty(), "Schalter an (wie DSA2): sie würfelt wie alle")
	Settings.rules.no_broom_flight = false
	(broom as Weapon).broken = true
	ui = await run.call()
	_expect(ui.texts == PackedStringArray(["FAIL"]) and ui.messages.is_empty(), "zerbrochener Besen trägt nicht")
	(broom as Weapon).broken = false
	witch.hero_class = Hero.HeroClass.WARRIOR
	ui = await run.call()
	_expect(ui.texts == PackedStringArray(["FAIL"]), "ein Krieger mit Besen fliegt nicht")
	witch.hero_class = Hero.HeroClass.WITCH
	# Unverbundener Ausgang auto gilt als „geschafft“; Spieler wählt den Helden (Probe mit Heldenwahl)
	var nodes: Dictionary = single.events[0].nodes
	(nodes.hidden_check_1.next as Dictionary).erase("auto")
	ui = await run.call()
	_expect(ui.texts == PackedStringArray(["OK"]), "ohne Ausgang auto weiter bei geschafft")
	nodes.hidden_check_1.type = "check"
	nodes.hidden_check_1.mode = "single"
	ui = await run.call()
	_expect(ui.texts == PackedStringArray(["OK"]) and ui.messages.size() == 1, "Probe mit Heldenwahl: die gewählte Hexe fliegt")
	# Wie W1: alle würfeln, Erfolg = mindestens einer misslingt; das Opfer (schlechtester) ist nie die Hexe
	var water := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "hidden_check_1"}},
		"hidden_check_1": {"type": "hidden_check", "check": {"kind": "skill", "id": 14, "modifier": 99},
			"performer": "all", "success_rule": "count", "count": {"what": "fail", "op": ">=", "value": "1"},
			"auto_success": auto, "next": {"success": "select_hero_1"}},
		"select_hero_1": {"type": "select_hero", "mode": "worst", "by": {"kind": "attribute", "id": "courage"},
			"exclude_auto": "hidden_check_1", "next": {"out": "text_1"}},
		"text_1": {"type": "text", "text": "{hero:select_hero_1}", "next": {}}}}]}
	var runner := _runner(water)
	await runner.run()
	ui = runner.ui
	_expect(ui.messages == PackedStringArray(["%s gelingt das ohne Probe." % witch.character_name])
		and (runner.check_results.hidden_check_1.failed as Array).size() == heroes.size() - 1 and ui.texts.size() == 1
		and runner.heroes.get("select_hero_1") != null and runner.heroes.get("select_hero_1") != witch,
		"alle würfeln: nur die übrigen würfeln, Standardtext, das Opfer ist nicht die Hexe")
	witch.hero_class = saved_class
	witch.set_slot(slot, saved_item, saved_count)
	Settings.rules.no_broom_flight = saved_switch


## Meister Eolan nach dem Verrat (A37, G15.4): die Flucht nach „Ihr lügt!“ merkt sich die Ordensburg (außer DSA2), die
## Rückkehr endet „wie gemeint“ im Spielende, modern mit Kampf 158, Keller mit Fesseln-Probe oder Abgabe
## Sumpfhexe (A75, G21.1 Forum B-22): Warnung beim Auftrag, tote Sumpfrantze (Kampfende), friedliche Übergabe, Verrat
func _check_swamp_witch() -> void:
	const STATE := &"suempfe_witch_quest_state"
	var saved := Settings.rules.swamp_witch_always_betrays
	var run := func(answers: Array, port := "") -> ScriptedUi:
		var runner := DialogRunner.new(DialogRunner.find_file("suempfe.SWAMP_1"), "suempfe.SWAMP_1")
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = port
		runner.ui = ui
		await runner.run()
		return ui
	var reset := func() -> void:
		GameState.new_game()
		GameState.fill_demo_group()
		GameState.world.set_flag(&"lowangen_order_castle_quest_state", 2)
	var give_ball := func() -> void:
		GameState.active_heroes()[0].add_to_backpack(Database.item(337))
	# DSA2: keine Warnung, mit der Kugel Verrat (Kampf 169)
	Settings.rules.swamp_witch_always_betrays = true
	reset.call()
	var commission: ScriptedUi = await run.call([0, 0])
	give_ball.call()
	var betrayal: ScriptedUi = await run.call([], "won")
	_expect(not "
".join(commission.texts).contains("meine Tiere") and GameState.world.flag(&"suempfe_witch_warned_rantzen") == 0
		and betrayal.fights == [169] and GameState.world.flag(STATE) == -1, "A75 DSA2: keine Warnung, Verrat mit Kampf 169")
	# modern: Warnung; friedliche Übergabe mit Heilung und 150 AP je Held
	Settings.rules.swamp_witch_always_betrays = false
	reset.call()
	commission = await run.call([0, 0])
	_expect("
".join(commission.texts).contains("Die Sumpfrantzen sind meine Tiere")
		and GameState.world.flag(&"suempfe_witch_warned_rantzen") == 1 and GameState.world.flag(STATE) == 1, "A75 modern: Warnung beim Auftrag")
	give_ball.call()
	var heroes := GameState.active_heroes()
	var ap := heroes[1].adventure_points
	heroes[1].life = 1
	GameState.rules.conditions.make_ill(heroes[1], Hero.Disease.WOUND_FEVER)
	var peace: ScriptedUi = await run.call([0])
	var text := "
".join(peace.texts)
	_expect(peace.fights.is_empty() and heroes[1].adventure_points == ap + 150 and heroes[1].life == heroes[1].max_life
		and heroes[1].active_disease() == 0 and _count_item(337) == 0 and GameState.world.flag(STATE) == -1
		and GameState.world.flag(&"suempfe_witch_left") == 1 and text.contains("Rantzenfeld") and text.contains("Knüppeldamm"),
		"A75 modern ①: Kugel übergeben, Hinweise, geheilt, +150 AP, Hexe fort")
	# modern, aber eine Sumpfrantze getötet: Verrat
	reset.call()
	await run.call([0, 0])
	var rat := FightEnemy.new()
	var kind := Enemy.new()
	kind.monster_id = CombatDSA2.SWAMP_RAT
	rat.enemy = kind
	var killed: Array[FightEnemy] = [rat]
	GameState.rules.combat.note_killed(killed)
	rat.free()
	give_ball.call()
	betrayal = await run.call([], "won")
	_expect(GameState.world.flag(&"suempfe_rantzen_killed") == 1 and betrayal.fights == [169],
		"A75 modern: nach einer getöteten Sumpfrantze Verrat (Kampf 169)")
	Settings.rules.swamp_witch_always_betrays = saved
	GameState.new_game()
	GameState.fill_demo_group()


func _check_eolan() -> void:
	const STATE := &"lowangen_order_castle_quest_state"
	var saved := Settings.rules.eolan_betrayal
	var dice := GameState.rules.dice
	var run := func(dialog: String, answers: Array, forced: Array = [], port := "") -> Array:
		var runner := DialogRunner.new(DialogRunner.find_file(dialog), dialog)
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = port
		runner.ui = ui
		dice.forced.assign(forced)
		var result := await runner.run()
		dice.forced.clear()
		return [result, ui]
	var reset := func() -> void:
		GameState.new_game()
		GameState.fill_demo_group()
		GameState.active().money_heller = 5000
		GameState.world.set_flag(STATE, 2)
	# Verrat: Agdan ist tot (③), etwas ausdenken (②), zur Ruine fliehen (①)
	for step: int in [RuleOptions.EolanBetrayal.ORIGINAL, RuleOptions.EolanBetrayal.MODERN]:
		Settings.rules.eolan_betrayal = step
		reset.call()
		await run.call("lowangen.LOW48_2", [2, 1, 0])
		_expect(GameState.world.flag(STATE) == (2 if step == RuleOptions.EolanBetrayal.ORIGINAL else 4),
			"A37 %s: Flucht nach der Lüge → Ordensburg-Zustand %d" % [RuleOptions.CHOICES[&"eolan_betrayal"][step][0],
			GameState.world.flag(STATE)])
	# „DSA2 wie gemeint“: Spielende
	Settings.rules.eolan_betrayal = RuleOptions.EolanBetrayal.GAME_OVER
	reset.call()
	var outcome: Array = await run.call("lowangen.LOW48_5", [])
	_expect(outcome[0] == EventRunner.GAME_OVER, "A37 wie gemeint: Rückkehr nach dem Verrat → Spielende")
	Settings.rules.eolan_betrayal = RuleOptions.EolanBetrayal.MODERN
	# ① Kampf 158, gewonnen
	reset.call()
	outcome = await run.call("lowangen.LOW48_5", [0], [], "won")
	var ui: ScriptedUi = outcome[1]
	_expect(ui.fights == [158] and "\n".join(ui.texts).contains("Ihr stürmt über den Innenhof")
		and GameState.active().money_heller == 5000, "A37 modern ①: Kampf 158 gewonnen → Flucht, nichts verloren")
	# ③ gleich abgeben
	reset.call()
	var hero := GameState.active_heroes()[0]
	hero.set_slot("InventorySlot_0", Database.item(4))
	outcome = await run.call("lowangen.LOW48_5", [2])
	_expect(GameState.active().money_heller == 0 and hero.item_at("InventorySlot_0") == null
		and hero.item_at(Hero.RIGHT_HAND_SLOT) == null and _only_clothing(), "A37 modern ③: Geld und Ausrüstung weg, Kleidung bleibt")
	# ② ergeben, ein Held schafft Fesseln (alle Würfe 1)
	reset.call()
	var ones: Array[int] = []
	ones.resize(60)
	ones.fill(1)
	outcome = await run.call("lowangen.LOW48_5", [1], ones)
	ui = outcome[1]
	var text := "\n".join(ui.texts)
	_expect(text.contains("Endlich gelingt es " + GameState.active_heroes()[0].character_name) and text.contains("zugemauerte Öffnung")
		and text.count("Endlich gelingt es") == 1 and GameState.active().money_heller == 5000,
		"A37 modern ②: Fesseln gelingt dem ersten Helden → alter Gang, nichts verloren")
	# ② ergeben, alle scheitern (alle Würfe 20) → Eolans Angebot, annehmen
	reset.call()
	var twenties: Array[int] = []
	twenties.resize(60)
	twenties.fill(20)
	outcome = await run.call("lowangen.LOW48_5", [1, 0], twenties)
	ui = outcome[1]
	text = "\n".join(ui.texts)
	_expect(text.contains("Die Stricke sitzen zu fest") and not text.contains("Endlich gelingt es")
		and GameState.active().money_heller == 0 and _only_clothing(), "A37 modern ②: alle scheitern → Angebot, Geld und Ausrüstung weg")
	Settings.rules.eolan_betrayal = saved
	GameState.new_game()
	GameState.fill_demo_group()


## G15.4 Dungeons: Alarm der Blutzinnen (A40), Stolperdraht, Schalterfeld im Phextempel (A41), Steinschlag nur einmal,
## Eisenschlüssel nur einmal
## Sonstiges (G15.4): Über Eis wirkt wie Schneeschuhe (D4), vereiste Stellen (A48), Efferds Schutz zu Wasser (R2)
## Fundorte aus A97 (22.12.2026): Armreif rot (323, Zwerg am Seil), Armreif grün (324, Burgruine), Rezepte fürs CH-Elixier (405,
## Susann Heder) und Miasthmaticum (244, Korima). Gelungene Proben bringen sie, misslungene nicht; mit „DSA2“ gibt es sie nie
func _check_new_finds() -> void:
	const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
	const POINTS := "res://data/dsa/events/reise_punkte.devt"
	const OWN := "res://data/dsa/events/reise_eigene.devt"
	var world := GameState.world
	var saved := Settings.rules.no_extra_probes
	var has := func(item_index: int) -> bool:
		return GameState.active_heroes().any(func(hero: Hero) -> bool: return hero.has_item(item_index))
	# Datei, Ereignis, Merker davor, erwarteter Gegenstand, Textstück
	for case: Array in [[OWN, "eigen.Zwerg", {&"reise_dwarf_on_rope_met": 0}, 323, "Oheim"],
			[POINTS, "punkt.P103", {&"punkt_p103_escape_cellar_found": 0}, 324, "Fluchtkeller"],
			[SECTIONS, "reise.A39", {}, 405, "Großmutter"],
			[SECTIONS, "reise.A135", {WorldState.section_state_name(135): 50}, 244, "Miasthmaticum"]]:
		var results := []
		for setup: Array in [[false, 1], [false, 20], [true, 1]]:
			Settings.rules.no_extra_probes = setup[0]
			for hero in GameState.active_heroes():
				hero.life = hero.max_life
				for slot: String in Hero.BACKPACK_SLOTS:
					hero.set_slot(slot, null)
			for flag: StringName in case[2]:
				world.set_flag(flag, case[2][flag])
			var rolls: Array[int] = []
			rolls.resize(60)
			rolls.fill(setup[1])
			GameState.rules.dice.forced.assign(rolls)
			var runner := EventRunner.new(load(case[0]), case[1])
			var ui := ScriptedUi.new()
			ui.patience = 40
			if setup[1] == 20 and case[1] == "eigen.Zwerg":
				ui.answers = [0, 3]   # abgerutscht, dann weiterziehen (wieder versuchen ist erlaubt)
			runner.ui = ui
			await runner.run()
			GameState.rules.dice.forced.clear()
			results.append(has.call(case[3]) and case[4] in "\n".join(ui.texts))
			if results.size() == 1 and "{" in "\n".join(ui.texts):
				_expect(false, "%s: Platzhalter offen" % case[1])
		_expect(results == [true, false, false], "%s: Gegenstand %d nur bei gelungener Probe und A97 modern (%s)" % [case[1], case[3], results])
	Settings.rules.no_extra_probes = saved
	for hero in GameState.active_heroes():
		hero.life = hero.max_life


func _check_misc_fixes() -> void:
	const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
	const FINAL := "res://data/dsa/events/dungeon_namenloser1.devt"
	const COMMON := "res://data/dsa/events/gemeinsam.devt"
	const TOWN := "res://data/dsa/events/stadt_gemein.devt"
	var world := GameState.world
	var heroes := GameState.active_heroes()
	var saved_ice := Settings.rules.no_ice_surfaces
	var run := func(file: String, id: String, answers: Array = []) -> EventRunner:
		var runner := EventRunner.new(load(file), id)
		var ui := ScriptedUi.new()
		ui.answers = answers
		runner.ui = ui
		await runner.run()
		return runner
	var texts := func(runner: EventRunner) -> String:
		return "\n".join((runner.ui as ScriptedUi).texts)
	var ice_walk := func(on: bool) -> void:
		for hero in heroes:
			for effect in hero.timed_effects.duplicate():
				if effect.kind == TimedEffect.Kind.ICE_WALK:
					hero.timed_effects.erase(effect)
			hero.spell_states.erase(TimedEffect.Kind.ICE_WALK)
			if on:
				GameState.rules.conditions.add_effect(hero, TimedEffect.Kind.ICE_WALK, "", 1, 3600, [])
	var month := World.clock.month
	for m in range(1, 13):
		World.clock.month = m
		if GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER:
			break
	# Kohlebecken verschieben (A49): GE-Probe misslingt → modern 2 LE, DSA2 nichts
	var saved_pinch := Settings.rules.basin_pinch_harmless
	var pinch: Array[int] = []
	for harmless: bool in [true, false]:
		Settings.rules.basin_pinch_harmless = harmless
		for hero in heroes:
			hero.life = mini(20, hero.max_life)
		var before := heroes.map(func(hero: Hero) -> int: return hero.life)
		GameState.rules.dice.forced.assign([20, 20, 20, 20, 20, 20, 20, 20])
		await run.call("res://data/dsa/events/dungeon_binge2.devt", "binge2.B2-8", [0, 0])
		GameState.rules.dice.forced.clear()
		var lost := 0
		for i in heroes.size():
			lost += int(before[i]) - heroes[i].life
		pinch.append(lost)
	Settings.rules.basin_pinch_harmless = saved_pinch
	_expect(pinch == [0, 2], "B2-8 Finger eingeklemmt: DSA2 kein Schaden, modern 2 LE (%s)" % [pinch])
	# Schneewehen A181 im Winter: ohne Schneeschuhe Umkehr, mit Über Eis weiter (D4)
	# (A97 DSA2, ohne die Orientierungsprobe); A97 modern (T-27): gelungene Orientierung führt auch ohne Schneeschuhe
	# hindurch, misslungen verirrt sich die Gruppe und kehrt danach um
	var saved_extra := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = true
	var turned := []
	for on: bool in [false, true]:
		ice_walk.call(on)
		var runner: EventRunner = await run.call(SECTIONS, "reise.A181")
		turned.append(Array(runner.notes).any(func(line: String) -> bool: return "Umkehr" in line))
	_expect(turned == [true, false], "A181 Schneewehen: Umkehr ohne Schneeschuhe, mit Über Eis weiter (%s)" % [turned])
	Settings.rules.no_extra_probes = false
	ice_walk.call(false)
	var found := []
	for roll: int in [1, 20]:
		GameState.rules.dice.forced.assign([roll, roll, roll, 100, 100, 100, 100, 100, 100, 100, 100])
		var runner: EventRunner = await run.call(SECTIONS, "reise.A181")
		GameState.rules.dice.forced.clear()
		found.append(not Array(runner.notes).any(func(line: String) -> bool: return "Umkehr" in line))
	_expect(found == [true, false], "A181 modern: Orientierung gelungen weiter, misslungen Umkehr (%s)" % [found])
	Settings.rules.no_extra_probes = saved_extra
	# Eisbrunnen (A48): modern Eisboden und Akrobatik, mit Über Eis sicher, im Original ohne Eis
	world.set_flag(&"final1_ice_well_state", 0)
	var lives: Array[int] = []
	for hero in heroes:
		lives.append(hero.life)
	var seen: Array[bool] = []
	for case: Array in [[false, false], [false, true], [true, false]]:
		Settings.rules.no_ice_surfaces = case[0]
		ice_walk.call(case[1])
		var runner: EventRunner = await run.call(FINAL, "final1.FN1-11", [0])
		var shown: String = texts.call(runner)
		seen.append("spiegelglatten" in shown)
		seen.append("knirscht" in shown)
	_expect(seen == [true, false, true, true, false, false], "FN1-11: Eisboden nur mit A48 modern, mit Über Eis sicher (%s)" % [seen])
	for i in heroes.size():
		heroes[i].life = lives[i]
		heroes[i].unconscious = false
	# Lawinenstrecke A147 (A48): Weg frei → im Winter vereist; im Original Byte 8 := 0
	Settings.rules.no_ice_surfaces = false
	ice_walk.call(false)
	world.set_flag(WorldState.section_state_name(145), 0)
	world.set_flag(&"reise_lawine_147_cleared", 1)
	world.set_flag(WorldState.section_state_name(147), 1)
	world.set_flag(&"reise_a147_avalanche_passed", 1)
	var slope: EventRunner = await run.call(SECTIONS, "reise.A147")
	_expect("gläsernen Panzer" in texts.call(slope), "A147: freier Weg im Winter vereist (A48)")
	for i in heroes.size():
		heroes[i].life = lives[i]
		heroes[i].unconscious = false
	world.set_flag(&"reise_lawine_147_cleared", 0)
	world.set_flag(&"reise_a147_avalanche_passed", 0)
	# Über Eis lässt nach: Stimmungstext, dann die Meldung
	ice_walk.call(false)
	world.set_flag(MagicDSA2.ICE_WALK_FADING, 1)
	var fading: EventRunner = await run.call(COMMON, "gemein.UeberEis-Ende", [1])
	_expect("kalte" in texts.call(fading).to_lower() or "kälte" in texts.call(fading).to_lower(), "Über Eis lässt nach: Stimmungstext")
	_expect("lässt langsam nach" in texts.call(fading) and world.flag(MagicDSA2.ICE_WALK_FADING) == 0, "Über Eis lässt nach: Meldung, Merker zurück")
	World.clock.month = month
	Settings.rules.no_ice_surfaces = saved_ice
	# Efferd „Schutz zu Wasser“ (R2): Wasserfeld W1 ohne Schwimmprobe
	World.timers.start_timer(TempleDSA2.WATER_PROTECTION, Clock.ticks(3600))
	GameState.rules.dice.forced.assign([20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20])
	var water: EventRunner = await run.call(TOWN, "stadt.W1")
	GameState.rules.dice.forced.clear()
	World.timers.start_timer(TempleDSA2.WATER_PROTECTION, 0)
	_expect((water.ui as ScriptedUi).texts.is_empty(), "W1 unter Efferds Schutz: niemand geht unter")
	for i in heroes.size():
		heroes[i].life = lives[i]
		heroes[i].unconscious = false


## Reise (G15.4): Originalfehler der Abschnitts- und Punktereignisse (ABWEICHUNGEN_DSA2.md F63–F70, A47)
## A97, Talentpaket vom 22.12.2026: Schriftrolle und Opferstock (T-33, T-36), Orklager, Orkboten, Ork und Kind (T-35), Tiere
## beruhigen (T-39), eigenes Boot (T-41), Gefahrensinn in Gashok und beim Steinschlag (T-43)
## Die Ideen vom 22.12.2026 (docs/analyse/9_IDEEN_TALENTE.md, A97)
func _check_idea_events() -> void:
	const OWN := "reise_eigene"
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var world := GameState.world
	var party := GameState.active()
	var heroes := GameState.active_heroes()
	var dice := GameState.rules.dice
	var heal := func() -> void:
		for hero in heroes:
			hero.life = hero.max_life
			hero.event_states.clear()
	var life := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	var points := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.adventure_points, 0)
	var run := func(file: String, id: String, answers: Array, rest: int, from := "") -> ScriptedUi:
		var window := ScriptedUi.new()
		window.answers = answers
		window.fight_port = "won"
		var forced: Array[int] = []
		for i in 400:
			forced.append(rest)
		dice.forced.assign(forced)
		if not from.is_empty():
			EventConditions.travel_override = {"from": from, "phases": ["middle", "half", "quarter", "end"]}
		if file.begins_with("@"):
			var talk := DialogRunner.new(DialogRunner.find_file(id), id)
			talk.ui = window
			await talk.run()
		else:
			var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), id)
			runner.ui = window
			await runner.run()
		EventConditions.travel_override = {}
		dice.forced.clear()
		return window
	var shows := func(ui: ScriptedUi, part: String) -> bool: return "\n".join(ui.texts).contains(I18n.t(part))
	heal.call()
	# AS-1 Wegstein und Stollen
	world.set_flag(&"reise_dwarf_tunnel_stone_read", 0)
	world.set_flag(&"reise_a110_event_state", 50)
	var before: int = life.call()
	var gained: int = points.call()
	var ui: ScriptedUi = await run.call("reise_abschnitte", "reise.A110", [0, 0], 1, "104")
	_expect(world.flag(&"reise_dwarf_tunnel_stone_read") == 2 and life.call() == before and points.call() == gained + 30,
		"A110: Stein gelesen, Stempel umgangen, 30 AP (%d, %d)" % [world.flag(&"reise_dwarf_tunnel_stone_read"), points.call() - gained])
	_expect(shows.call(ui, "schiebt Ihr Euch seitwärts an Garboschs Sparsamkeit vorbei"), "A110: Text am zwölften Stempel")
	# AS-2 Stele und Häuptling
	for value: int in [20, 1]:
		world.set_flag(&"suempfe_dragon_stele_seen", 0)
		gained = points.call()
		ui = await run.call("dungeon_suempfe", "suempfe.SU-Stele", [], value)
		_expect(shows.call(ui, "In dieser Gegend hat einmal einer gehaust"), "Stele: der Drache ist auch ohne Probe zu erkennen")
		_expect(world.is_set(&"suempfe_dragon_stele_read") == (value == 1) and points.call() == gained + (30 if value == 1 else 0),
			"Stele mit %d: Merker und AP (%d)" % [value, points.call() - gained])
	ui = await run.call("dungeon_suempfe", "suempfe.SU-Stele", [], 1)
	_expect(ui.texts.is_empty(), "Stele: einmalig")
	# AS-4 Grenzstein: geheim, gleicher Text, Schatz oder Schlange
	var questions: Array[String] = []
	var open := Settings.hidden_checks_open
	Settings.hidden_checks_open = true
	for value: int in [1, 20]:
		heal.call()
		world.set_flag(&"reise_boundary_stone_seen", 0)
		party.money_heller = 1000
		before = life.call()
		ui = await run.call(OWN, "eigen.Grenzstein", [0], value, "11")
		_expect(ui.checks.is_empty() and ui.grouped == 0, "Grenzstein: kein Würfelfenster, auch bei offenen Proben")
		questions.append(ui.texts[1] if ui.texts.size() > 1 else "")
		if value == 1:
			_expect(party.money_heller == 1300 and life.call() == before, "Grenzstein: 3W6 Dukaten (%d)" % party.money_heller)
		else:
			_expect(party.money_heller == 1000 and life.call() < before
				and heroes.any(func(hero: Hero) -> bool: return hero.active_poison() == EventStatus.POISONS["lotus_poison"]), "Grenzstein: Schlangenbiss, vergiftet")
	_expect(questions[0] == questions[1] and not questions[0].is_empty(), "Grenzstein: derselbe Text, gelungen wie misslungen")
	_expect(not dice.secret, "Grenzstein: danach wieder offene Würfe")
	Settings.hidden_checks_open = open
	for hero in heroes:
		hero.poisons.clear()
	# LE-3 Steg
	heal.call()
	world.set_flag(&"reise_plank_bridge_crossed", 0)
	before = life.call()
	await run.call(OWN, "eigen.Steg", [], 20, "115")
	_expect(life.call() < before, "Steg: alle brechen ein")
	heal.call()
	world.set_flag(&"reise_plank_bridge_crossed", 0)
	ui = await run.call(OWN, "eigen.Steg", [], 1, "115")
	_expect(life.call() == before and ui.texts.size() == heroes.size() + 2, "Steg: alle lesen die Tafel (%d Fenster)" % ui.texts.size())
	# GK-4 Der Tote am Weg
	for value: int in [1, 20]:
		heal.call()
		world.set_flag(&"reise_dead_traveller_seen", 0)
		world.set_flag(&"reise_dead_traveller_buried", 0)
		var favor: int = world.god_favour[5]
		await run.call(OWN, "eigen.Toter", [0], value, "56")
		_expect((world.god_favour[5] > favor) == (value == 1), "Toter mit %d: Boron" % value)
		_expect(heroes.all(func(hero: Hero) -> bool: return (hero.event_states.get(&"restless", 0) > 0) == (value == 20)),
			"Toter mit %d: unruhige Nacht" % value)
	# FZ-2 Kutsche
	for value: int in [1, 20]:
		heal.call()
		world.set_flag(&"reise_mail_coach_seen", 0)
		world.set_flag(&"reise_coach_ride", 0)
		party.money_heller = 1000
		before = life.call()
		await run.call(OWN, "eigen.Kutsche", [1, 0], value, "21")
		_expect(world.is_set(&"reise_coach_ride") == (value == 1) and party.money_heller == (1500 if value == 1 else 1000)
			and (life.call() == before) == (value == 1), "Kutsche mit %d (%d H)" % [value, party.money_heller])
	world.set_flag(&"reise_coach_ride", 0)
	# FZ-4 Karren
	world.set_flag(&"reise_a93_event_state", 0)
	world.set_flag(&"reise_a93_trader_seen", 0)
	gained = points.call()
	await run.call(OWN, "eigen.Karren", [1], 1, "93")
	_expect(points.call() == gained + 10 * heroes.size(), "Karren: herausgehoben, 10 AP je Held")
	# FZ-5 Hundeschlitten: nur im Winter
	var clock := World.clock
	var month := clock.month
	var in_season := func(winter: bool) -> void:
		for candidate in range(1, 13):
			clock.month = candidate
			if (GameState.rules.calendar.season(clock) == CalendarRules.Season.WINTER) == winter:
				return
	in_season.call(false)
	ui = await run.call(OWN, "eigen.Hundeschlitten", [0], 1, "180")
	_expect(ui.texts.is_empty(), "Hundeschlitten: nicht außerhalb des Winters")
	in_season.call(true)
	party.money_heller = 1000
	await run.call(OWN, "eigen.Hundeschlitten", [0], 1, "180")
	_expect(World.timers.is_running(&"dog_sled") and party.money_heller == 500 and TravelController.rides(), "Hundeschlitten: gemietet")
	world.set_flag(&"reise_a181_event_state", 1)
	ui = await run.call("reise_abschnitte", "reise.A181", [], 20, "181")
	_expect(shows.call(ui, "der Grund, aus dem es Hunde gibt"), "A181: mit dem Schlitten durch die Schneewehe")
	World.timers.start_timer(&"dog_sled", 0)
	await run.call(OWN, "eigen.Hundeschlitten", [0], 20, "180")
	_expect(world.is_set(&"reise_dog_sled_wrecked") and party.money_heller == 0, "Hundeschlitten: umgekippt")
	clock.month = month
	# MK-1 Fahle Stille
	world.set_flag(&"reise_a248_event_state", 50)
	world.set_flag(&"reise_pale_silence_understood", 0)
	gained = points.call()
	var casters := heroes.filter(func(hero: Hero) -> bool: return hero.is_spellcaster() and hero.max_astral >= 10)
	for hero: Hero in casters:
		hero.astral_energy = 1
	ui = await run.call("reise_abschnitte", "reise.A248", [], 1, "188")
	_expect(not casters.is_empty() and casters.all(func(hero: Hero) -> bool: return hero.astral_energy >= 2 and hero.astral_energy <= 7),
		"A248: Zauberkundige gewinnen 1W6 AE")
	_expect(shows.call(ui, "ein Kribbeln in den Fingerspitzen"), "A248: Text zur Astralkraft")
	_expect(world.is_set(&"reise_pale_silence_understood") and points.call() == gained + 10 * heroes.size(), "A248: verstanden, 10 AP je Held")
	# GK-1, GK-2 Tempel des Namenlosen
	heal.call()
	for syllable: String in ["ar", "or", "ka", "nd"]:
		world.set_flag(StringName("final3_syllable_%s_read" % syllable), 1)
	world.set_flag(&"final3_syllable_order_tried", 0)
	for flag_name: StringName in [&"final3_sign_of_the_twelve_tried"]:
		world.set_flag(flag_name, 0)
	ui = await run.call("dungeon_namenloser3", "final3.FN3-Zwoelf", [], 1)
	_expect(heroes.all(func(hero: Hero) -> bool: return hero.timed_effects.any(func(effect: TimedEffect) -> bool:
		return effect.kind == TimedEffect.Kind.MAGIC_RESISTANCE)), "Zeichen der Zwölf: MR für alle")
	for hero in heroes:
		hero.timed_effects.clear()
	# LE-2 Gästeblatt
	world.set_flag(&"lowangen_guest_form_signed", 0)
	party.money_heller = 1000
	heal.call()
	await run.call("stadt_lowangen", "lowangen.LW-Gaesteblatt", [0, 0], 20)
	_expect(heroes.any(func(hero: Hero) -> bool: return hero.event_states.get(&"restless", 0) > 0), "Gästeblatt: Küchendienst")
	heal.call()
	world.set_flag(&"lowangen_guest_form_signed", 0)
	gained = points.call()
	await run.call("stadt_lowangen", "lowangen.LW-Gaesteblatt", [], 1)
	_expect(points.call() == gained + 5 * heroes.size() and party.money_heller == 1000, "Gästeblatt: alle lesen, je 5 AP")
	# MK-2 Fachgespräch
	for value: int in [1, 20]:
		world.set_flag(&"lowangen_academy_half_price", 0)
		world.set_flag(&"lowangen_academy_talk_mastered", 0)
		World.timers.start_timer(&"lowangen_academy_talk", 0)
		ui = await run.call("@", "lowangen.LOW49", [2], value)
		_expect(world.is_set(&"lowangen_academy_half_price") == (value == 1) and world.is_set(&"lowangen_academy_talk_mastered") == (value == 1),
			"Fachgespräch mit %d: %d Fenster" % [value, ui.texts.size()])
		_expect(shows.call(ui, "Ihr habt das Buch vermutlich gesehen") == (value == 20), "Fachgespräch mit %d: Schlusswort" % value)
	_expect(World.timers.is_running(&"lowangen_academy_talk"), "Fachgespräch: eine Woche Pause")
	# Original-Schalter: nichts davon
	Settings.rules.no_extra_probes = true
	for id: String in ["Grenzstein", "Steg", "Toter", "Kutsche", "Karren", "Hundeschlitten"]:
		for flag_name: StringName in [&"reise_boundary_stone_seen", &"reise_plank_bridge_crossed", &"reise_dead_traveller_seen",
				&"reise_mail_coach_seen", &"reise_a93_trader_seen", &"reise_dog_sled_wrecked"]:
			world.set_flag(flag_name, 0)
		for from: String in ["11", "115", "56", "21", "93", "180"]:
			ui = await run.call(OWN, "eigen." + id, [], 1, from)
			_expect(ui.texts.is_empty(), "%s: mit no_extra_probes nichts" % id)
	Settings.rules.no_extra_probes = saved


## Ereignisse der schwachen Zauber (docs/analyse/10_IDEEN_ZAUBER.md, Nutzerentscheidung 22.12.2026, A97): mit 1 gelingt, mit 20
## misslingt jeder Wurf
func _check_spell_events() -> void:
	const OWN := "reise_eigene"
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var world := GameState.world
	var party := GameState.active()
	var heroes := GameState.active_heroes()
	var dice := GameState.rules.dice
	var caster: Hero = heroes[1]
	var old := [caster.hero_class, caster.spells.duplicate(), caster.max_astral]
	var knows := func(number: int, astral := 60) -> void:
		for hero in heroes:
			hero.life = hero.max_life
			hero.astral_energy = 0
			hero.event_states.clear()
			hero.poisons.clear()
		caster.hero_class = Hero.HeroClass.WITCH
		caster.spells = {}
		caster.max_astral = 80
		caster.astral_energy = astral if number > 0 else 0
		if number > 0:
			caster.spells[Database.spell_by_number(number).spell_name] = 10
	var points := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.adventure_points, 0)
	var life := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	var run := func(file: String, id: String, answers: Array, forced: Array, from := "") -> ScriptedUi:
		var window := ScriptedUi.new()
		window.answers = answers
		window.fight_port = "won"
		var rolls: Array[int] = []
		rolls.assign(forced)
		for i in 400:
			rolls.append(forced[-1])
		dice.forced.assign(rolls)
		if not from.is_empty():
			EventConditions.travel_override = {"from": from, "phases": ["middle", "half", "quarter", "end"]}
		var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), id)
		runner.ui = window
		await runner.run()
		EventConditions.travel_override = {}
		dice.forced.clear()
		return window
	var shows := func(ui: ScriptedUi, part: String) -> bool: return "\n".join(ui.texts).contains(I18n.t(part))
	var has := func(index: int) -> bool: return heroes.any(func(hero: Hero) -> bool: return hero.has_item(index))
	var ui: ScriptedUi
	# IL-1 Wirtshaus: einkehren, Zauber
	world.set_flag(&"reise_last_way_inn_seen", 0)
	party.money_heller = 5000
	knows.call(4)
	ui = await run.call(OWN, "eigen.Wirtshaus", [0], [1])
	_expect(shows.call(ui, "weil es Euch ins Ohr regnet") and party.money_heller == 4800, "Wirtshaus: Morgen im Gras (%d H)" % party.money_heller)
	ui = await run.call(OWN, "eigen.Wirtshaus", [0], [1])
	_expect(ui.texts.is_empty(), "Wirtshaus: einmalig")
	world.set_flag(&"reise_last_way_inn_seen", 0)
	var gained: int = points.call()
	ui = await run.call(OWN, "eigen.Wirtshaus", [2], [1])
	_expect(shows.call(ui, "ein Stein, und auf dem Stein") and party.money_heller == 5000 and points.call() == gained + 25 and caster.astral_energy == 55,
		"Wirtshaus: Kobold, 2W6 Dukaten, 25 AP, 5 AE (%d H, %d AE)" % [party.money_heller, caster.astral_energy])
	# IL-2 Troll: angreifen (keine AP, der Schüler bleibt unerwähnt), Zauber, Magiekunde
	world.set_flag(&"reise_bridge_troll_done", 0)
	knows.call(4)
	gained = points.call()
	var fighting: int = life.call()
	ui = await run.call(OWN, "eigen.Bruecke", [1, 0], [20])
	_expect(shows.call(ui, "zehn Minuten lang gegen Luft gekämpft") and not shows.call(ui, "Schüler der Akademie") and points.call() == gained
		and life.call() == fighting, "Troll angegriffen: Luft, keine AP, kein Schüler")
	world.set_flag(&"reise_bridge_troll_done", 0)
	ui = await run.call(OWN, "eigen.Bruecke", [3], [1])
	_expect(shows.call(ui, "zerplatzt wie eine Seifenblase") and points.call() == gained + 20, "Troll: Illusionen zerstören, 20 AP")
	world.set_flag(&"reise_bridge_troll_done", 0)
	knows.call(0)
	gained = points.call()
	ui = await run.call(OWN, "eigen.Bruecke", [3], [1])
	_expect(shows.call(ui, "werfen keinen Schatten") and shows.call(ui, "Schüler der Akademie") and points.call() == gained + 10,
		"Troll: mit Magiekunde durchschaut, 10 AP (%d)" % (points.call() - gained))
	# OA-2 Ringe
	knows.call(42)
	world.set_flag(&"reise_ring_trader_done", 0)
	party.money_heller = 3000
	ui = await run.call(OWN, "eigen.Ringe", [2, 0], [1])
	_expect(shows.call(ui, "Für Ugo, damit er es diesmal begreift") and has.call(410) and party.money_heller == 1500, "Ringe: der richtige mit Odem Arcanum")
	for hero in heroes:
		while hero.has_item(410):
			hero.remove_one(hero.slot_of(410))
	world.set_flag(&"reise_ring_trader_done", 0)
	ui = await run.call(OWN, "eigen.Ringe", [0], [99])
	_expect(not has.call(410) and party.money_heller == 0, "Ringe: Niete auf gut Glück")
	# DE-1 redender Ring
	knows.call(2)
	world.set_flag(&"reise_talking_ring_done", 0)
	gained = points.call()
	ui = await run.call(OWN, "eigen.Redering", [1 if not has.call(45) else 2], [1])
	_expect(shows.call(ui, "rollt sich um den Meilenstein") and party.money_heller == 1000 and points.call() == gained + 40 and caster.astral_energy == 40,
		"Redering: 10 Dukaten, 40 AP, 20 AE (%d H, %d AE)" % [party.money_heller, caster.astral_energy])
	# MR-1 Menhir: erst Magiekunde, dann Raub, dann eine Woche still
	knows.call(13, 10)
	world.set_flag(&"reise_menhir_recognized", 0)
	world.set_flag(&"reise_menhir_ap", 0)
	World.timers.start_timer(&"reise_menhir_silent", 0)
	ui = await run.call(OWN, "eigen.Menhir", [0], [20])
	_expect(shows.call(ui, "Es ist ein Stein.") and caster.astral_energy == 10, "Menhir: ohne Magiekunde nur ein Stein")
	ui = await run.call(OWN, "eigen.Menhir", [0], [1])
	_expect(world.is_set(&"reise_menhir_recognized") and caster.astral_energy == 9 and World.timers.is_running(&"reise_menhir_silent"),
		"Menhir: angezapft (%d AE)" % caster.astral_energy)
	ui = await run.call(OWN, "eigen.Menhir", [0], [1])
	_expect(shows.call(ui, "Ein Schaf lehnt sich an ihn"), "Menhir: eine Woche still")
	# NE-1 Alma und Jost
	var clear_jost := func() -> void:
		for flag_name: StringName in [&"reise_dead_traveller_seen", &"reise_dead_traveller_buried", &"reise_dead_traveller_known",
				&"reise_dead_traveller_questioned", &"reise_dead_traveller_place", &"tiefhusen_alma_brother_asked", &"tiefhusen_alma_told"]:
			world.set_flag(flag_name, 0)
		for hero in heroes:
			while hero.has_item(411):
				hero.remove_one(hero.slot_of(411))
	clear_jost.call()
	knows.call(59)
	ui = await run.call(OWN, "eigen.Toter", [2, 0], [1], "56")
	_expect(shows.call(ui, "Es war eine Wurst") and has.call(411) and shows.call(ui, "hier kommt Jost"), "Jost: mit Nekropathia befragt, bestattet, Brief")
	party.money_heller = 0
	gained = points.call()
	var tsa: int = world.god_favour[8]
	ui = await run.call("stadt_tiefhusen", "tiefhusen.Alma", [1], [1])
	_expect(shows.call(ui, "Kau, Jost, habe ich gesagt, kau") and world.god_favour[8] > tsa and points.call() == gained + 20 * heroes.size() and not has.call(411),
		"Alma: die Wurst")
	clear_jost.call()
	knows.call(0)
	await run.call(OWN, "eigen.Toter", [1], [1], "26")
	ui = await run.call(OWN, "eigen.Toter", [1], [1], "62")
	_expect(ui.texts.is_empty(), "Jost: wer weitergezogen ist, trifft ihn nicht wieder")
	ui = await run.call("stadt_tiefhusen", "tiefhusen.Alma", [], [1])
	_expect(shows.call(ui, "Südlich von Lowangen") and shows.call(ui, "Ihr seid an ihm vorübergegangen") and world.is_set(&"tiefhusen_alma_brother_asked"), "Alma: Auftrag")
	ui = await run.call(OWN, "eigen.Toter", [0], [1], "42")
	_expect(ui.texts.is_empty(), "Jost: nicht auf einem anderen Abschnitt")
	ui = await run.call(OWN, "eigen.Toter", [0], [1], "62")
	_expect(shows.call(ui, "Ihr habt Jost gefunden") and has.call(411), "Jost: nach Almas Beschreibung erkannt")
	ui = await run.call("stadt_tiefhusen", "tiefhusen.Alma", [0], [1])
	_expect(shows.call(ui, "vor Gänsen versteckt") and party.money_heller == 500, "Alma: wie ein Held")
	clear_jost.call()
	await run.call(OWN, "eigen.Toter", [0], [1], "56")
	ui = await run.call("stadt_tiefhusen", "tiefhusen.Alma", [], [1])
	_expect(shows.call(ui, "Dann hat ihn wenigstens jemand zugedeckt"), "Alma: unerkannt bestattet")
	# EG-5 Spieldose: mit misslungenem Zauber geht der Mechanikus
	var seconds := World.clock.time_seconds
	World.clock.time_seconds = 12 * Clock.HOUR_SECONDS
	for value: int in [1, 20]:
		knows.call(65)
		world.set_flag(&"lowangen_music_box_done", 0)
		party.money_heller = 0
		ui = await run.call("stadt_lowangen", "lowangen.Spieldose", [0, 0], [value])
		_expect(shows.call(ui, "wie die Kinder" if value == 1 else "zieht mit hängenden Schultern davon") and party.money_heller == (500 if value == 1 else 0),
			"Spieldose mit %d (%d H)" % [value, party.money_heller])
		_expect(heroes.all(func(hero: Hero) -> bool: return (hero.restful_nights > 0) == (value == 1)), "Spieldose mit %d: ruhige Nacht" % value)
		for hero in heroes:
			hero.restful_nights = 0
	World.clock.time_seconds = seconds
	# GV-1 Zöllner
	knows.call(10)
	World.timers.start_timer(&"lowangen_bridge_free_pass", 0)
	World.timers.start_timer(&"lowangen_bridge_lie_caught", 0)
	party.money_heller = 0
	ui = await run.call("stadt_lowangen", "lowangen.LW23", [3], [1])
	_expect(party.money_heller == 10 and World.timers.is_running(&"lowangen_bridge_free_pass"), "Zöllner: ein Silberstück und freier Weg")
	World.timers.start_timer(&"lowangen_bridge_free_pass", 0)
	# CL-2 versiegelte Tür: der Mob kommt durch das Fenster, alles wie sonst
	knows.call(79)
	world.set_flag(&"game_arrested_by_patrol", 1)
	world.set_flag(&"gashok_inn_door_sealed_ap", 0)
	gained = points.call()
	ui = await run.call("stadt_gashok", "gashok.G17", [0, 1], [1])
	_expect(shows.call(ui, "ruft eine Stimme, ehrlich empört") and points.call() == gained + 20 and not world.is_set(&"game_arrested_by_patrol"),
		"Zimmertür: 20 AP, der Mob kommt trotzdem")
	# CH-1 Elfen, DU-1 Dunkelheit
	knows.call(80)
	world.set_flag(&"reise_a250_event_state", 1)
	fighting = life.call()
	ui = await run.call("reise_abschnitte", "reise.A250", [0], [1], "59")
	_expect(shows.call(ui, "Das war mein Fuß!") and life.call() == fighting, "A250: kein Pfeil trifft")
	knows.call(45)
	world.set_flag(&"punkt_p83_elves_attacked", 0)
	world.set_flag(&"punkt_p83_elves_impressed", 0)
	ui = await run.call("reise_punkte", "punkt.P83", [0], [1])
	_expect(shows.call(ui, "Zurück bleibt Buche") and world.is_set(&"punkt_p83_elves_impressed") and life.call() == fighting, "P83: im Wald verschwunden")
	ui = await run.call("reise_punkte", "punkt.P83", [], [1])
	_expect(ui.texts.is_empty(), "P83: danach freier Weg")
	world.set_flag(&"punkt_p83_elves_impressed", 0)
	# SU-7 Tee
	knows.call(58)
	world.set_flag(&"suempfe_witch_tea", 0)
	ui = await run.call("dungeon_suempfe", "suempfe.SU-7", [], [1])
	_expect(shows.call(ui, "Euch habe ich nichts") and world.is_set(&"suempfe_witch_tea"), "Hexenhaus: Tee")
	# BR-2 Spinnennest: niemand stirbt
	knows.call(78)
	world.set_flag(&"blut2_spider_nest_destroyed", 0)
	ui = await run.call("dungeon_blutzinnen2", "blut2.BZ2-19", [2], [1])
	_expect(world.is_set(&"blut2_spider_nest_destroyed") and heroes.all(func(hero: Hero) -> bool: return hero.life >= 1 and not hero.poisons.is_empty()),
		"Spinnennest: verbrannt, alle vergiftet, niemand tot")
	world.set_flag(&"blut2_spider_nest_destroyed", 0)
	# EG-1 Steinplatte, EG-3 Rätsel
	knows.call(68)
	for flag_name: StringName in [&"binge7_stone_plate_lifted", &"binge7_stone_plate_strength_ap"]:
		world.set_flag(flag_name, 0)
	world.set_flag(&"binge7_stone_plate_found", 1)
	var strength := heroes.map(func(hero: Hero) -> int: return hero.attributes["KK"])
	for hero in heroes:
		hero.attributes["KK"] = 15
	ui = await run.call("dungeon_binge7", "binge7.B7-3", [0, 0], [1])
	_expect(shows.call(ui, "Diesmal ist es persönlich") and world.is_set(&"binge7_stone_plate_lifted") == true, "Steinplatte: im zweiten Anlauf")
	for i in heroes.size():
		heroes[i].attributes["KK"] = strength[i]
	# A97 aus: keines der neuen Reiseereignisse
	Settings.rules.no_extra_probes = true
	for id: String in ["Wirtshaus", "Bruecke", "Ringe", "Redering", "Menhir"]:
		for flag_name: StringName in [&"reise_last_way_inn_seen", &"reise_bridge_troll_done", &"reise_ring_trader_done", &"reise_talking_ring_done"]:
			world.set_flag(flag_name, 0)
		ui = await run.call(OWN, "eigen." + id, [], [1])
		_expect(ui.texts.is_empty(), "%s: mit no_extra_probes nichts" % id)
	clear_jost.call()
	for hero in heroes:
		hero.life = hero.max_life
		hero.poisons.clear()
	caster.hero_class = old[0]
	caster.spells = old[1]
	caster.max_astral = old[2]
	Settings.rules.no_extra_probes = saved


func _check_talent_events() -> void:
	const SECTIONS := "reise_abschnitte"
	var world := GameState.world
	var rules := Settings.rules
	var saved := rules.no_extra_probes
	rules.no_extra_probes = false
	var heroes := GameState.active_heroes()
	for hero in heroes:
		hero.life = hero.max_life
	var life := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	# `rolls`: diese Würfe zuerst, dann nur noch `rest`
	var run := func(file: String, id: String, answers: Array, rolls: Array, rest: int, from := "") -> ScriptedUi:
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = "won"
		var forced: Array[int] = []
		forced.assign(rolls)
		for i in 60:
			forced.append(rest)
		GameState.rules.dice.forced.assign(forced)
		if not from.is_empty():
			EventConditions.travel_override = {"from": from, "phases": ["middle", "half"]}
		var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), id)
		runner.ui = ui
		await runner.run()
		EventConditions.travel_override = {}
		GameState.rules.dice.forced.clear()
		return ui
	var shows := func(ui: ScriptedUi, part: String) -> bool: return "\n".join(ui.texts).contains(I18n.t(part))
	# Schriftrolle und Opferstock
	world.set_flag(&"phextempel_scroll_taken", 0)
	await run.call("dungeon_phextempel", "phextempel.PT5", [0], [], 1)
	_expect(world.is_set(&"phextempel_scroll_deciphered"), "PT5: die Worte der Schriftrolle gelesen")
	GameState.active().money_heller = 100000
	world.set_flag(&"phextempel_donation_sum_ducats", 0)
	await run.call("dungeon_phextempel", "phextempel.PT21", [0, 10], [], 1)
	_expect(world.flag(&"phextempel_donation_sum_ducats") == 30, "PT21: 10 Dukaten zählen mit Worten und Götter/Kulte 30 (%d)"
		% world.flag(&"phextempel_donation_sum_ducats"))
	_expect(GameState.active().money_heller == 99000, "PT21: bezahlt sind 10 Dukaten")
	# Orklager: belauscht und geschlichen; misslungen Kampf mit den Wachen
	var camp: ScriptedUi = await run.call(SECTIONS, "reise.A246", [1], [], 1, "182")
	_expect(world.is_set(&"reise_orc_camp_overheard") and camp.fights.is_empty(), "A246: belauscht, unbemerkt vorbei")
	camp = await run.call(SECTIONS, "reise.A246", [1], [], 20, "182")
	_expect(camp.fights == [81], "A246: bemerkt, Kampf mit den Wachen (%s)" % [camp.fights])
	# Boten des Häuptlings: Begegnung und Ausgang je Zweig
	for branch: int in [1, 50, 100]:
		var lie: ScriptedUi = await run.call("reise_eigene", "eigen.Orkboten", [0], [branch], 1)
		_expect(lie.texts.size() == 3, "Orkboten %d: Einleitung, Frage, geglaubt (%d)" % [branch, lie.texts.size()])
		var lost: ScriptedUi = await run.call("reise_eigene", "eigen.Orkboten", [0], [branch], 20)
		_expect(lost.texts.size() == 2, "Orkboten %d: nicht verstanden (%d)" % [branch, lost.texts.size()])
	_expect(world.is_set(&"reise_orc_messengers_believed"), "Orkboten: AP einmal vergeben")
	# Eine Orkpatrouille: 15 % Boten (kein Kampf), sonst Kampf mit Kriegskunst; angreifen = die Helden zuerst
	world.set_flag(&"reise_next_orc_patrol_evaded", 0)
	world.set_flag(&"reise_a103_event_state", 1)
	var patrol: ScriptedUi = await run.call(SECTIONS, "reise.A103", [0], [15, 1], 1, "100")
	_expect(patrol.fights.is_empty() and patrol.texts.size() == 3, "A103 mit 15: als Boten vorbei (%s)" % [patrol.fights])
	world.set_flag(&"reise_a103_event_state", 1)
	patrol = await run.call(SECTIONS, "reise.A103", [0], [16], 1, "100")
	_expect(patrol.fights.size() == 1 and patrol.fight_extra.get("tactics", false), "A103 mit 16: Kampf mit Kriegskunst")
	world.set_flag(&"reise_a103_event_state", 1)
	patrol = await run.call(SECTIONS, "reise.A103", [1], [15, 1], 1, "100")
	_expect(patrol.fights.size() == 1 and int(patrol.fight_extra.get("fight_param", 0)) == 2, "A103: Überraschung genutzt")
	# Ork und Kind
	GameState.active().map = "TIEFHUS"
	await run.call("stadt_strasse", "strasse.S17", [0], [], 1)
	_expect(world.is_set(&"tiefhusen_orc_officer_understood"), "S17: verstanden und beigestanden")
	# Tiere
	world.set_flag(&"reise_a143_event_state", 2)
	var before: int = life.call()
	await run.call(SECTIONS, "reise.A143", [3], [], 1)
	_expect(life.call() == before and world.flag(&"reise_a143_event_state") == 0, "A143: Luchse beruhigt, niemand verletzt")
	world.set_flag(&"reise_bear_cub_killed", 0)
	world.set_flag(&"reise_bear_cub_healed", 0)
	world.set_flag(&"reise_a66_event_state", 1)
	await run.call(SECTIONS, "reise.A66", [2], [], 1)
	_expect(life.call() == before and world.flag(&"reise_a66_event_state") == 0, "A66: Bärin besänftigt")
	world.set_flag(&"reise_a66_event_state", 1)
	await run.call(SECTIONS, "reise.A66", [2], [20, 20, 20], 5)
	_expect(life.call() < before, "A66: misslungen, die Bärin greift an")
	for hero in heroes:
		hero.life = hero.max_life
	for outcome: int in [1, 2]:
		world.set_flag(&"camp_raid_outcome", 0)
		await run.call("reise_lager", "lager.Ueberfall-Hunde", [1], [], 1 if outcome == 1 else 20)
		_expect(world.flag(&"camp_raid_outcome") == outcome, "Hunde: Ausgang %d" % outcome)
	world.set_flag(&"camp_raid_outcome", 0)
	# Eigenes Boot
	world.set_flag(&"reise_a242_own_boat", 0)
	GameState.active().money_heller = 100000
	var ferry: ScriptedUi = await run.call(SECTIONS, "reise.A242", [0, 3, 1], [], 20, "185")
	_expect(not world.is_set(&"reise_a242_own_boat") and shows.call(ferry, "Finger weg von meinem Boot"), "A242: misslungen, Fährmann lehnt ab")
	GameState.active().money_heller = 100000
	await run.call(SECTIONS, "reise.A242", [0, 3], [], 1, "185")
	_expect(world.is_set(&"reise_a242_own_boat") and GameState.active().money_heller == 100000 - 10 * GameState.active().members.size(),
		"A242: Boot für den Wartepreis (%d)" % GameState.active().money_heller)
	var money := GameState.active().money_heller
	ferry = await run.call(SECTIONS, "reise.A242", [0], [], 1, "185")
	_expect(GameState.active().money_heller == money and ferry.texts[0].contains(I18n.t("Der Platz am Svelltufer liegt verlassen da")),
		"A242: das eigene Boot liegt da, kein Fährmann (%s)" % ferry.texts[0].left(60))
	# Gefahrensinn
	world.set_flag(&"gashok_bolt_received", 0)
	before = life.call()
	await run.call("stadt_gashok", "gashok.G1", [], [], 1)
	_expect(life.call() == before and world.is_set(&"gashok_bolt_received"), "G1: gespürt, der Bolzen verfehlt")
	world.set_flag(&"gashok_bolt_received", 0)
	await run.call("stadt_gashok", "gashok.G1", [], [], 20)
	_expect(life.call() == before - 15, "G1: nicht gespürt, 15 LE")
	world.set_flag(&"reise_a99_rockfall_trap_passed", 0)
	world.set_flag(&"reise_scouting_ahead_in_valleys", 0)
	var rocks: ScriptedUi = await run.call(SECTIONS, "reise.A99", [0], [], 1, "98")
	_expect(rocks.fights.is_empty() and rocks.texts.size() == 2, "A99: gespürt, umgekehrt (%d Fenster)" % rocks.texts.size())
	# Original-Schalter: nichts davon
	rules.no_extra_probes = true
	world.set_flag(&"gashok_bolt_received", 0)
	for hero in heroes:
		hero.life = hero.max_life
	await run.call("stadt_gashok", "gashok.G1", [], [], 1)
	_expect(life.call() < before + 15, "G1 im Original: der Bolzen trifft immer")
	ferry = await run.call(SECTIONS, "reise.A242", [1], [], 1, "185")
	# Fähre (F153, F154): Warten nur, wenn das Boot vor 18 Uhr voll ist, mit der Zahl der Stunden; sonst Nachtlager bis 8 Uhr
	var clock := World.clock
	for case: Array in [[10, [0, 1], 14, "4"], [15, [0, 1, 0], 8, ""], [20, [0, 1, 0], 8, ""], [15, [0, 1, 1], 15, ""]]:
		GameState.active().money_heller = 100000
		clock.advance(((case[0] * 3600 - clock.time_seconds) + Clock.DAY_SECONDS) % Clock.DAY_SECONDS)
		world.set_flag(&"reise_a242_own_boat", 0)
		ferry = await run.call(SECTIONS, "reise.A242", case[1], [], 4, "185")
		_expect(clock.hour() == case[2], "A242 ab %d Uhr: %d statt %d Uhr" % [case[0], clock.hour(), case[2]])
		if case[3] != "":
			_expect(shows.call(ferry, "%s Stunden" % case[3]), "A242: Wartezeit im Text (%s)" % [ferry.texts])
	# Verschütteter Weg (F153): ab 19 Uhr Lager bis 8 Uhr
	world.set_flag(&"reise_a99_rockfall_trap_passed", 1)
	clock.advance(((18 * 3600 - clock.time_seconds) + Clock.DAY_SECONDS) % Clock.DAY_SECONDS)
	rocks = await run.call(SECTIONS, "reise.A99", [1, 0, 1], [], 20, "98")
	_expect(clock.hour() == 8, "A99: nach dem Nachtlager ist es 8 Uhr (%d, %s)" % [clock.hour(), rocks.texts])
	rules.no_extra_probes = saved
	GameState.new_game()
	GameState.fill_demo_group()


func _check_travel_fixes() -> void:
	const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
	const POINTS := "res://data/dsa/events/reise_punkte.devt"
	var world := GameState.world
	var saved_winter := Settings.rules.winter_ambush_every_pass
	var run := func(file: String, id: String, answers: Array = [], port := "", from := "") -> ScriptedUi:
		EventConditions.travel_override = {"from": from, "phases": ["middle", "half"]} if not from.is_empty() else {}
		var runner := EventRunner.new(load(file), id)
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = port
		runner.ui = ui
		await runner.run()
		EventConditions.travel_override = {}
		return ui
	# Baron von Meresfeld: „Nein.“ → E36 „Genug jetzt. Antraben!“ (F70)
	var baron: ScriptedUi = await run.call(SECTIONS, "reise.A37", [1, 1, 0, 2])
	_expect("\n".join(baron.texts).contains("Genug jetzt"), "A37: E36 als Antwort auf „Nein.“")
	# Kräuterstellen: Erschwernis aus dem eigenen Zähler (F63)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SECTIONS))
	var own := true
	for n: int in [63, 84, 127, 140, 165, 201]:
		for event: Dictionary in data.events:
			if event.id == "reise.A%d" % n:
				for node: Dictionary in event.nodes.values():
					if node.type == "hidden_check" and node.check.get("modifier_expr", "") != "reise_a%d_event_state*3+5" % n:
						own = false
	_expect(own, "Kräuterfunde A63, A84, A127, A140, A165, A201: Erschwernis aus dem eigenen Abschnitt (F63)")
	# Überfall im Winter (A47): DSA2 bleibt der Zähler auf 2, modern läuft er weiter; A187 wie im Original immer Kampf 74
	# (der Code vergleicht mit Kreuzung 141 von A186, F65)
	var month := World.clock.month
	for m in range(1, 13):
		World.clock.month = m
		if GameState.rules.calendar.season(World.clock) == CalendarRules.Season.WINTER:
			break
	var state := WorldState.section_state_name(186)
	var after: Array[int] = []
	var fights: Array = []
	for original: bool in [true, false]:
		Settings.rules.winter_ambush_every_pass = original
		world.set_flag(state, 2)
		var ui: ScriptedUi = await run.call(SECTIONS, "reise.A186", [], "won", "141")
		after.append(world.flag(state))
		fights.append(ui.fights)
	var ui187: ScriptedUi = await run.call(SECTIONS, "reise.A187", [], "won", "63")
	world.set_flag(WorldState.section_state_name(187), 2)
	ui187 = await run.call(SECTIONS, "reise.A187", [], "won", "63")
	_expect(after == [2, 3] and fights == [[73], [73]] and ui187.fights == [74],
		"A186 Winterüberfall: DSA2 Zähler bleibt 2, modern 3; A187 aus Richtung 63 Kampf 74 (%s %s %s)" % [after, fights, ui187.fights])
	World.clock.month = month
	Settings.rules.winter_ambush_every_pass = saved_winter
	# Orks mit Kurzbögen: wie im Original aus jeder Richtung Kampf 89 (der Code vergleicht mit Kreuzung 159, F65)
	world.set_flag(&"reise_scouting_ahead_in_valleys", 1)
	var from_190: ScriptedUi = await run.call(SECTIONS, "reise.A250", [], "lost", "190")
	var from_59: ScriptedUi = await run.call(SECTIONS, "reise.A250", [], "lost", "59")
	world.set_flag(&"reise_scouting_ahead_in_valleys", 0)
	_expect(from_190.fights == [89] and from_59.fights == [89], "A250: aus 190 und 59 Kampf 89 (%s %s)" % [from_190.fights, from_59.fights])
	# Borkenbär ① (F68): immer mindestens 4 LE (A120 DSA2: der erzählte Kampf; die echten prüft CheckBears)
	Settings.rules.animal_fights_as_text = true
	var heroes := GameState.active_heroes()
	var lives: Array[int] = []
	for hero in heroes:
		lives.append(hero.life)
	var lowest := 1000
	for i in 25:
		for hero in heroes:
			hero.life = mini(10, hero.max_life)
		await run.call(SECTIONS, "reise.A198", [0])
		for hero in heroes:
			lowest = mini(lowest, hero.life)
	for i in heroes.size():
		heroes[i].life = lives[i]
		heroes[i].unconscious = false
	Settings.rules.animal_fights_as_text = false
	_expect(lowest >= 4, "A198 Bär ①: mindestens 4 LE bleiben (niedrigste %d)" % lowest)
	# Artherion verbrennt sich (F66): Deregorn bleibt unberührt, später der Aschehaufen
	for flag: StringName in [&"game_artherion_met", &"punkt_p87_artherion_burned_or_gifted", &"gashok_deregorn_state"]:
		world.set_flag(flag, 0)
	world.set_flag(&"game_artherion_hint_2", 1)
	await run.call(POINTS, "punkt.P87", [0])
	var later: ScriptedUi = await run.call(POINTS, "punkt.P87")
	_expect(world.flag(&"gashok_deregorn_state") == 0 and world.flag(&"punkt_p87_artherion_burned_or_gifted") == 2
		and "\n".join(later.texts).contains("Aschehaufen"), "P87: verbrannt → Deregorn lebt, später der Aschehaufen")
	for flag: StringName in [&"game_artherion_hint_2", &"game_artherion_met", &"punkt_p87_artherion_burned_or_gifted"]:
		world.set_flag(flag, 0)
	await _check_rondra(run)
	await _check_hints(run)
	await _check_ingramosch_hints(run)


## Rondra-Geweihte (G21.1): A73 erfahrene Gruppe nur Dank (B-18), A72 Warnung, ehrloser Kampf, Rückforderung (B-17)
func _check_rondra(run: Callable) -> void:
	const SECTIONS := "res://data/dsa/events/reise_abschnitte.devt"
	const POINTS := "res://data/dsa/events/reise_punkte.devt"
	var world := GameState.world
	var saved := [Settings.rules.rondra_loan_unconditional, Settings.rules.rondra_fight_beginners_only]
	var heroes := GameState.active_heroes()
	var points: Array[int] = []
	for hero in heroes:
		points.append(hero.adventure_points)
	var meet := func(ap: int) -> ScriptedUi:
		for hero in heroes:
			hero.adventure_points = ap
		world.set_flag(&"reise_a0_rondra_priestess_met", 0)
		world.set_flag(&"reise_rondra_blessing_active", 0)
		EventConditions.travel_override = {"from": "1", "phases": ["start"]}
		var runner := EventRunner.new(load(SECTIONS), "reise.A0")
		var ui := ScriptedUi.new()
		ui.answers = [0, 0]
		ui.fight_port = "won"
		runner.ui = ui
		await runner.run()
		EventConditions.travel_override = {}
		return ui
	# B-18: erfahrene Gruppe (500 AP) – DSA2 keine Begegnung, modern Kampf und Dank ohne Leihgabe
	Settings.rules.rondra_fight_beginners_only = true
	var old_group: ScriptedUi = await meet.call(500)
	Settings.rules.rondra_fight_beginners_only = false
	var thanked: ScriptedUi = await meet.call(500)
	_expect(old_group.fights.is_empty() and thanked.fights == [131] and world.flag(&"reise_rondra_blessing_active") == 0
		and heroes[0].adventure_points == 500 and "
".join(thanked.texts).contains("Rondra sei mit Euch"),
		"A73: erfahrene Gruppe DSA2 ohne Begegnung, modern Kampf 131 und Dank ohne Leihgabe (%s %s)" % [old_group.fights, thanked.fights])
	# B-17: Warnung und Zustand der Leihgabe, ehrlos im Kampf, Rückforderung bei der zweiten Begegnung
	Settings.rules.rondra_loan_unconditional = false
	var warned: ScriptedUi = await meet.call(0)
	_expect(world.flag(&"reise_rondra_blessing_active") == 1 and heroes[0].adventure_points == 300
		and heroes.all(func(hero: Hero) -> bool: return hero.event_states.get(&"rondra_loan", 0) == 1)
		and "
".join(warned.texts).contains("Streicht kein Gift"), "A72: Warnung, Leihgabe und Zustand rondra_loan")
	var slot := FightHeroSlot.new()
	slot.hero = heroes[0]
	GameState.rules.combat.note_dishonour(slot)
	slot.free()
	_expect(heroes[0].event_states.get(&"dishonourable", 0) == 1 and heroes[1].event_states.get(&"dishonourable", 0) == 0,
		"A72: ehrloser Kampf markiert nur den Helden")
	var holder := heroes[0]
	var free_slot := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if holder.item_at(slot_name) == null:
			free_slot = slot_name
			break
	holder.set_slot(free_slot, Database.item(279))
	world.set_flag(&"reise_a0_rondra_priestess_met", 1)
	await run.call(POINTS, "punkt.G-Rondra")
	holder.set_slot(free_slot, null)
	_expect(heroes[0].adventure_points == 0 and heroes[1].adventure_points == 300
		and not heroes[0].event_states.has(&"dishonourable") and not heroes[0].event_states.has(&"rondra_loan"),
		"A72: zweite Begegnung nimmt dem ehrlosen Helden 300 AP, die anderen behalten sie (%d %d)"
		% [heroes[0].adventure_points, heroes[1].adventure_points])
	world.set_flag(&"reise_a0_rondra_priestess_met", 0)
	world.set_flag(&"reise_rondra_blessing_active", 0)
	for i in heroes.size():
		heroes[i].adventure_points = points[i]
	Settings.rules.rondra_loan_unconditional = saved[0]
	Settings.rules.rondra_fight_beginners_only = saved[1]


## Hinweise und Schalter vom 12.12.2026: A77 Warnung vor dem Orklager (B-03), Übermacht der Schwarzmagier (B-47),
## A80 Amulettteile im Tempel des Namenlosen (C-22b)
## Forum D-01: Hinweis beim Fund des Steins (BZ2-5) und Ingramoschs Tür ohne Stein (TJ1, Variante B)
func _check_ingramosch_hints(run: Callable) -> void:
	var world := GameState.world
	_drop_item(279)
	world.set_flag(&"game_salamander_stone_with_black_mages", 1)
	var diary_before := world.diary.size()
	var found: ScriptedUi = await run.call("res://data/dsa/events/dungeon_blutzinnen2.devt", "blut2.BZ2-5", [0, 0])
	_expect("\n".join(found.texts).contains("Ein Zwergenprinz reist nicht") and world.diary.size() == diary_before + 1
		and world.flag(&"game_salamander_stone_with_black_mages") == 2, "D-01: Hinweis und Tagebuch beim Fund des Steins")
	_drop_item(279)
	world.set_flag(&"game_salamander_stone_with_black_mages", 0)
	const TJOLMAR := "res://data/dsa/events/stadt_tjolmar.devt"
	world.set_flag(&"tjolmar_vault_entered", 0)
	world.set_flag(&"tjolmar_dwarf_without_stone_met", 0)
	diary_before = world.diary.size()
	var first: ScriptedUi = await run.call(TJOLMAR, "tjolmar.TJ1", [0, 1])
	var first_text := "\n".join(first.texts)
	_expect(first_text.contains("Ingramosch ist nicht zu sprechen") and first_text.contains("kommt wieder")
		and world.diary.size() == diary_before + 1 and world.flag(&"tjolmar_vault_entered") == 0,
		"D-01: ohne Stein öffnet der Zwerg und weist die Helden ab, Tagebuch")
	var again: ScriptedUi = await run.call(TJOLMAR, "tjolmar.TJ1", [1])
	_expect("\n".join(again.texts).contains("Ihr schon wieder") and world.diary.size() == diary_before + 1,
		"D-01: beim nächsten Besuch nur ein kurzer Satz")
	world.set_flag(&"tjolmar_dwarf_without_stone_met", 0)


## Alle Stücke des Gegenstands `item_index` aus dem Gepäck und von den Körpern der Helden nehmen
func _drop_item(item_index: int) -> void:
	for hero in GameState.all_heroes():
		for slot_name in Hero.BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				hero.set_slot(slot_name, null)


func _check_hints(run: Callable) -> void:
	const POINTS := "res://data/dsa/events/reise_punkte.devt"
	const FINAL2 := "res://data/dsa/events/dungeon_namenloser2.devt"
	var world := GameState.world
	var saved := [Settings.rules.orc_camp_no_warning, Settings.rules.amulet_pieces_decay]
	var heroes := GameState.active_heroes()
	var holder := heroes[0]
	var free_slot := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if holder.item_at(slot_name) == null:
			free_slot = slot_name
			break
	var torch := Database.item(65)
	holder.set_slot(free_slot, torch)
	# A77: weitergehen → Warnung mit Liste → umdrehen; nichts geht verloren
	Settings.rules.orc_camp_no_warning = false
	var warned: ScriptedUi = await run.call(POINTS, "punkt.P7", [1, 0])
	var warning := "\n".join(warned.texts)
	_expect(warning.contains("Verlieren würdet Ihr") and warning.contains(holder.character_name)
		and warning.contains(torch.item_name) and holder.item_at(free_slot) == torch,
		"A77 modern: Warnung nennt, was die Orks nähmen; umdrehen behält alles")
	Settings.rules.orc_camp_no_warning = true
	var unwarned: ScriptedUi = await run.call(POINTS, "punkt.P7", [1, 2])
	_expect(not "\n".join(unwarned.texts).contains("Verlieren würdet Ihr") and holder.item_at(free_slot) == torch,
		"A77 DSA2: keine Warnung")
	holder.set_slot(free_slot, null)
	# B-47: Hinweis auf die Übermacht vor der Wahl (Stein herausgeben)
	holder.set_slot(free_slot, Database.item(279))
	for flag: StringName in [&"game_left_through_order_castle_tunnel", &"game_salamander_stone_lost"]:
		world.set_flag(flag, 1)
	world.set_flag(&"game_salamander_stone_with_black_mages", 0)
	var diary_before := world.diary.size()
	var mages: ScriptedUi = await run.call(POINTS, "punkt.P100", [0])
	_expect("\n".join(mages.texts).contains("es sind viele") and world.diary.size() > diary_before
		and holder.item_at(free_slot) == null, "B-47: Hinweis und Tagebuch vor der Wahl, Stein herausgegeben")
	for flag: StringName in [&"game_left_through_order_castle_tunnel", &"game_salamander_stone_lost",
			&"game_salamander_stone_with_black_mages"]:
		world.set_flag(flag, 0)
	holder.set_slot(free_slot, null)
	# A80: Zähler bei 49 → 50 mit Warnung (DSA2); modern bleibt er stehen
	world.set_flag(&"final2_sun_lock_open", 0)
	Settings.rules.amulet_pieces_decay = true
	world.set_flag(&"final2_step_toggle", 0)
	world.set_flag(&"final2_amulet_part_269_timer", 49)
	var decay: ScriptedUi = await run.call(FINAL2, "final2.FN2-3-Zeit")
	_expect(world.flag(&"final2_amulet_part_269_timer") == 50 and "\n".join(decay.texts).contains("spürbar kälter"),
		"A80 DSA2: Zähler läuft, bei 50 die Warnung")
	Settings.rules.amulet_pieces_decay = false
	world.set_flag(&"final2_step_toggle", 0)
	await run.call(FINAL2, "final2.FN2-3-Zeit")
	_expect(world.flag(&"final2_amulet_part_269_timer") == 50, "A80 modern: der Zähler bleibt stehen")
	world.set_flag(&"final2_amulet_part_269_timer", 0)
	world.set_flag(&"final2_step_toggle", 0)
	Settings.rules.orc_camp_no_warning = saved[0]
	Settings.rules.amulet_pieces_decay = saved[1]


## Ingerimms Schmiede (Forum B-27, C-17) und der Eisbrunnen mit Hacken (Forum C-23)
func _check_ingerimm(heroes: Array[Hero]) -> void:
	const BINGE7 := "res://data/dsa/events/dungeon_binge7.devt"
	const FINAL1 := "res://data/dsa/events/dungeon_namenloser1.devt"
	const PICK := 93
	var world := GameState.world
	var saved_deaths := Settings.rules.instant_deaths
	var saved_ice := Settings.rules.no_ice_surfaces
	var favour: int = world.god_favour[11]
	var lives: Array[int] = []
	for hero in heroes:
		lives.append(hero.life)
	var restore := func() -> void:
		for i in heroes.size():
			heroes[i].life = lives[i]
			heroes[i].dead = false
			heroes[i].unconscious = false
	var middle := func() -> ScriptedUi:
		var runner := EventRunner.new(load(BINGE7), "binge7.B7-4")
		runner.temp["tmp_field_x"] = 13
		var ui := ScriptedUi.new()
		runner.ui = ui
		await runner.run()
		return ui
	# Frevel: die Mittelplatte tötet auch mit A91 modern
	Settings.rules.instant_deaths = false
	world.set_flag(&"binge7_sacrilege", 1)
	await middle.call()
	_expect(heroes.all(func(hero: Hero) -> bool: return hero.life <= 0), "B7-4 Frevel, A91 modern: alle tot (B-27)")
	restore.call()
	world.set_flag(&"binge7_sacrilege", 0)
	# Zorn (Ingerimm unter −2000): modern Schaden, mindestens 1 LE; im Original alle tot
	world.god_favour[11] = -2500
	var wrath: ScriptedUi = await middle.call()
	_expect("\n".join(wrath.texts).contains("Ingerimm zürnt") and heroes.all(func(hero: Hero) -> bool: return hero.life >= 1)
		and range(heroes.size()).any(func(i: int) -> bool: return heroes[i].life < lives[i]), "B7-4 Zorn, A91 modern: Schaden, alle leben (C-17)")
	restore.call()
	Settings.rules.instant_deaths = true
	await middle.call()
	_expect(heroes.all(func(hero: Hero) -> bool: return hero.life <= 0), "B7-4 Zorn, Original: alle tot")
	restore.call()
	world.god_favour[11] = favour
	# Warnung vor dem Plündern nur mit A91 modern; Nein lässt den Schatz liegen
	world.set_flag(&"binge7_treasure_plundered", 0)
	for original: bool in [true, false]:
		Settings.rules.instant_deaths = original
		var runner := EventRunner.new(load(BINGE7), "binge7.B7-8")
		var ui := ScriptedUi.new()
		ui.answers = [0, 1] if not original else [0, -1]
		runner.ui = ui
		await runner.run()
		_expect("\n".join(ui.texts).contains("Ingerimms Hort") != original and not world.is_set(&"binge7_sacrilege"),
			"B7-8 %s: Warnung vor dem Plündern %s" % ["Original" if original else "A91 modern", "fehlt" if original else "da, Nein"])
	# Eisbrunnen: ohne Hacke für jeden eine Meldung; mit Hacken und gelungener KK-Probe aller ist der Block offen
	Settings.rules.no_ice_surfaces = true
	world.set_flag(&"final1_ice_well_state", 0)
	var hack := func(answers: Array) -> ScriptedUi:
		var runner := EventRunner.new(load(FINAL1), "final1.FN1-11")
		var ui := ScriptedUi.new()
		ui.answers = answers
		runner.ui = ui
		await runner.run()
		return ui
	var without: ScriptedUi = await hack.call([2])
	_expect("\n".join(without.texts).contains("bräuchte eine Hacke") and world.flag(&"final1_ice_well_state") == 0,
		"FN1-11: ohne Hacke für jeden nur eine Meldung (C-23)")
	for hero in heroes:
		hero.add_to_backpack(Database.item(PICK))
	var dice := GameState.rules.dice
	var fails: Array[int] = []
	for hero in heroes:
		fails.append(20)
	dice.forced.assign(fails)
	var cold: ScriptedUi = await hack.call([2])
	dice.forced.clear()
	_expect("\n".join(cold.texts).contains("durchgefroren") and world.flag(&"final1_ice_well_state") == 0
		and range(heroes.size()).all(func(i: int) -> bool: return heroes[i].life == lives[i] - 1), "FN1-11: Hacken misslungen → je 1 LE")
	restore.call()
	var ones: Array[int] = []
	for hero in heroes:
		ones.append(1)
	dice.forced.assign(ones)
	var broken: ScriptedUi = await hack.call([2, 1, 1])
	dice.forced.clear()
	_expect("\n".join(broken.texts).contains("zerspringt") and world.flag(&"final1_ice_well_state") == 3,
		"FN1-11: Hacken gelungen → Block offen, die Kriegerin erwacht (%d)" % world.flag(&"final1_ice_well_state"))
	for hero in heroes:
		var slot := hero.slot_of(PICK)
		while not slot.is_empty():
			hero.set_slot(slot, null)
			slot = hero.slot_of(PICK)
	for hero in heroes:
		hero.diseases.erase(Hero.Disease.FROSTBITE)
	world.set_flag(&"final1_ice_well_state", 0)
	restore.call()
	Settings.rules.instant_deaths = saved_deaths
	Settings.rules.no_ice_surfaces = saved_ice


## Grubenfallen BZ2-9 (scharf bei Alarm, A40) und der magische Schmuck 406–409 (A97)
func _check_jewellery_and_pits() -> void:
	var world := GameState.world
	var rules := Settings.rules
	var saved := rules.no_extra_probes
	rules.no_extra_probes = false
	var heroes := GameState.active_heroes()
	var run := func(file: String, id: String, answers: Array, forced: int) -> ScriptedUi:
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = "won"
		var rolls: Array[int] = []
		rolls.resize(60)
		rolls.fill(forced)
		GameState.rules.dice.forced.assign(rolls)
		var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), id)
		runner.ui = ui
		await runner.run()
		GameState.rules.dice.forced.clear()
		return ui
	var count := func(index: int) -> int: return EventConditions.count_items(heroes, {"item": index})
	var life := func() -> int: return heroes.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	for hero in heroes:
		hero.life = hero.max_life
	# Gruben: ohne Alarm nur der Hinweis, mit Alarm der Sturz (einmal), danach die offene Grube
	var pit_text := NltTexts.text("BLUT2", 24).left(30)
	for cell: Vector2i in [Vector2i(13, 24), Vector2i(3, 18), Vector2i(3, 12)]:
		var flag := StringName("blut2_pit_%d_%d_open" % [cell.x, cell.y])
		GameState.active().field = cell
		world.set_flag(flag, 0)
		world.set_flag(&"blut2_alarm", 0)
		var before: int = life.call()
		var ui: ScriptedUi = await run.call("dungeon_blutzinnen2", "blut2.BZ2-9", [], 1)
		_expect(ui.texts.size() == 1 and life.call() == before and not world.is_set(flag), "Grube %s ohne Alarm: nur der Hinweis" % cell)
		world.set_flag(&"blut2_alarm", 1)
		ui = await run.call("dungeon_blutzinnen2", "blut2.BZ2-9", [], 2)
		_expect(ui.texts.size() == 1 and ui.texts[0].contains(pit_text) and life.call() == before - 2 * heroes.size() and world.is_set(flag),
			"Grube %s bei Alarm: Sturz, je 2 LE (%d)" % [cell, before - life.call()])
		before = life.call()
		ui = await run.call("dungeon_blutzinnen2", "blut2.BZ2-9", [], 2)
		_expect(ui.texts.size() == 1 and life.call() == before, "Grube %s offen: kein Sturz mehr" % cell)
	world.set_flag(&"blut2_alarm", 0)
	# Zwergengräber: erkannt → Gebet → Hammerkette; misslungen → keine Antwort „beten“
	for flag: StringName in [&"binge4_dwarf_graves_examined", &"binge4_dwarf_graves_recognised", &"binge4_dwarf_graves_prayed",
			&"finster_banned_dwarves_angry", &"binge4_dwarf_ghost_called"]:
		world.set_flag(flag, 0)
	await run.call("dungeon_binge4", "binge4.B4-11", [-1], 20)
	_expect(world.is_set(&"binge4_dwarf_graves_examined") and not world.is_set(&"binge4_dwarf_graves_recognised"), "Gräber: Geschichte misslungen")
	world.set_flag(&"binge4_dwarf_graves_examined", 0)
	var prayed: ScriptedUi = await run.call("dungeon_binge4", "binge4.B4-11", [9], 1)
	_expect(world.is_set(&"binge4_dwarf_graves_prayed") and count.call(409) == 1 and count.call(135) == 0,
		"Gräber: erkannt, gebetet, Hammerkette (%s)" % " / ".join(prayed.texts).left(400))
	await run.call("dungeon_binge4", "binge4.B4-11", [1], 1)
	_expect(count.call(409) == 1, "Gräber: Kette nur einmal")
	world.set_flag(&"tiefhusen_lucky_penny_found", 0)
	GameState.active().map = "TIEFHUS"
	await run.call("stadt_strasse", "strasse.S16", [0], 1)
	_expect(count.call(407) == 1 and world.is_set(&"tiefhusen_lucky_penny_found"), "Taschendieb: Glückspfennig")
	await run.call("stadt_strasse", "strasse.S16", [0], 1)
	_expect(count.call(407) == 1, "Taschendieb: Glückspfennig nur einmal")
	world.set_flag(&"reise_crystal_cave_found", 0)
	await run.call("reise_eigene", "eigen.Kristallhoehle", [0, 1], 1)
	_expect(count.call(408) == 1, "Kristallhöhle: gewarnt und aufgelauert → Splitter der Tiefe")
	world.set_flag(&"aumond_festival_attended", 0)
	var festival: ScriptedUi = await run.call("reise_punkte", "punkt.P21", [1], 1)
	_expect(count.call(406) == 1, "Aumond: getanzt → Reigenkette (%d Fenster)" % festival.texts.size())
	# Volles Gepäck: Text, Merker bleibt leer
	for hero in heroes:
		for slot in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, Database.item(4).duplicate())
	world.set_flag(&"binge4_dwarf_graves_prayed", 0)
	var full: ScriptedUi = await run.call("dungeon_binge4", "binge4.B4-11", [9], 1)
	_expect(not world.is_set(&"binge4_dwarf_graves_prayed") and "\n".join(full.texts).contains(I18n.t("Doch Euer Gepäck ist so voll, dass dafür kein Platz mehr bleibt. Schweren Herzens lasst Ihr das Stück zurück.")),
		"volles Gepäck: Hinweis, das Gebet bleibt möglich")
	rules.no_extra_probes = saved
	GameState.new_game()
	GameState.fill_demo_group()


## Abgleich mit dem Original (F117–F134): Vision am Altar, Zisterne, Gartengeräte, Krüge, Hafen nach der Herberge,
## Gräber mit Kampf, Fallgitter, knapp verfehlte Proben, wer in der ersten Runde beginnt
func _check_original_flow() -> void:
	var world := GameState.world
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = true
	var heroes := GameState.active_heroes()
	var run := func(file: String, id: String, answers: Array, forced := 0) -> ScriptedUi:
		var ui := ScriptedUi.new()
		ui.answers = answers
		ui.fight_port = "won"
		if forced > 0:
			var rolls: Array[int] = []
			rolls.resize(60)
			rolls.fill(forced)
			GameState.rules.dice.forced.assign(rolls)
		var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), id)
		runner.ui = ui
		await runner.run()
		GameState.rules.dice.forced.clear()
		return ui
	var count := func(index: int) -> int: return EventConditions.count_items(heroes, {"item": index})
	# Gartengeräte: durchsuchen, beim nächsten Mal die Probe, danach nur noch der Text
	world.set_flag(&"final2_garden_tools_key_found", 0)
	await run.call("dungeon_namenloser2", "final2.FN2-5-30-3", [0], 1)
	_expect(world.flag(&"final2_garden_tools_key_found") == 1 and count.call(194) == 0, "Gartengeräte: erst durchsucht, noch kein Schlüssel")
	await run.call("dungeon_namenloser2", "final2.FN2-5-30-3", [], 20)
	_expect(world.flag(&"final2_garden_tools_key_found") == 1, "Gartengeräte: Probe misslungen, neuer Versuch möglich")
	await run.call("dungeon_namenloser2", "final2.FN2-5-30-3", [], 1)
	await run.call("dungeon_namenloser2", "final2.FN2-5-30-3", [], 1)
	_expect(world.flag(&"final2_garden_tools_key_found") == 2 and count.call(194) == 1, "Gartengeräte: Schlüssel einmal")
	# Krüge: der Fund bleibt gemerkt, auch wenn man ihn erst liegen lässt
	world.set_flag(&"final2_jugs_herb_found", 0)
	await run.call("dungeon_namenloser2", "final2.FN2-5-9-7", [], 1)
	await run.call("dungeon_namenloser2", "final2.FN2-5-9-7", [1], 1)
	_expect(world.flag(&"final2_jugs_herb_found") == 2 and count.call(267) == 0, "Krüge: Kraut gesehen, liegen gelassen")
	var jugs: ScriptedUi = await run.call("dungeon_namenloser2", "final2.FN2-5-9-7", [0], 20)
	_expect(world.flag(&"final2_jugs_herb_found") == 3 and count.call(267) == 1 and jugs.checks.is_empty(), "Krüge: ohne neue Probe genommen")
	# Zisterne: mit dem Gitter ist auch „jemand ist nass“ zurückgesetzt; bei mehreren übernimmt der zweite Held
	world.set_flag(&"binge7_cistern_grate_removed", 1)
	world.set_flag(&"binge7_someone_wet", 1)
	var cistern: ScriptedUi = await run.call("dungeon_binge7", "binge7.B7-10", [0], 1)
	_expect(not world.is_set(&"binge7_cistern_grate_removed") and not world.is_set(&"binge7_someone_wet") and cistern.checks.size() == 1,
		"Zisterne: zurückgeschoben, niemand mehr nass (%s)" % " / ".join(cistern.texts))
	# Wasserrad schon gedreht: gleich der Text, keine Frage
	world.set_flag(&"binge5_water_wheel_turned", 1)
	var wheel: ScriptedUi = await run.call("dungeon_binge5", "binge5.B5-4", [])
	_expect(wheel.texts.size() == 1, "Wasserrad: schon gedreht (%d Texte)" % wheel.texts.size())
	world.set_flag(&"binge5_water_wheel_turned", 0)
	# Leeres Grab: danach der Kampf
	for hero in heroes:
		hero.life = hero.max_life
	var grave: ScriptedUi = await run.call("dungeon_binge4", "binge4.B4-11-leer", [0], 1)
	_expect(grave.fights.is_empty() or grave.fights == [EventCatalog.RANDOM_FIGHT], "leeres Grab: %s" % [grave.fights])
	_expect(grave.fights == [EventCatalog.RANDOM_FIGHT], "leeres Grab: ein untoter Zwerg (%s)" % " / ".join(grave.texts).left(300))
	# Hafen: nach der Herberge weiter zur Wahl, nach „zurück“ nicht mehr; in Hilvalla immer
	for entry: Array in [["punkt.P28", 4, 0, 3], ["punkt.P28", 4, 0xFF, 2], ["punkt.P31", 4, 0, 3], ["punkt.P31", 4, 0xFF, 2],
			["punkt.P30", 4, 0xFF, 3]]:
		world.set_flag(&"game_travel_location_state", entry[1])
		world.set_flag(&"game_on_board", entry[2])
		var port: ScriptedUi = await run.call("reise_punkte", entry[0], [-1])
		_expect(port.option_counts.size() >= 1 and port.option_counts[0] == entry[3],
			"%s, Hafen %d: %d Möglichkeiten erwartet (%s)" % [entry[0], entry[2], entry[3], port.option_counts])
	world.set_flag(&"game_travel_location_state", 0)
	world.set_flag(&"game_on_board", 0)
	# Eine Probe mit genau 0 übrigen Punkten gilt an den so gekennzeichneten Stellen
	_expect(EventHeroes.succeeded({"at_zero": true}, 0) and not EventHeroes.succeeded({}, 0)
		and not EventHeroes.succeeded({"at_zero": true}, -1), "knapp verfehlt: 0 zählt nur mit `at_zero`")
	# Fallgitter: ist es unten, hebt es eine einzige Gruppe selbst (sonst wäre sie gefangen); eingehängte Haken allein reichen nicht
	for entry: Array in [[2, 0], [1, 1], [0, 0]]:
		world.set_flag(&"final1_hooks_state", entry[0])
		await run.call("dungeon_namenloser1", "final1.FN1-6", [0])
		_expect(world.flag(&"final1_hooks_state") == entry[1], "Fallgitter: Zustand %d, danach %d" % [entry[0],
			world.flag(&"final1_hooks_state")])
	world.set_flag(&"final1_hooks_state", 0)
	# Wer in der ersten Runde beginnt
	world.set_flag(&"final1_troll_defeated", 0)
	var troll: ScriptedUi = await run.call("dungeon_namenloser1", "final1.FN1-4", [])
	_expect(troll.fights == [170] and int(troll.fight_extra.get("fight_param", 0)) == 1, "Troll auf der Truhe: die Gegner beginnen")
	Settings.rules.no_extra_probes = saved
	GameState.new_game()
	GameState.fill_demo_group()


func _check_dungeon_fixes() -> void:
	var saved_alarm := Settings.rules.blutzinnen_alarm_inert
	var saved_switch := Settings.rules.phextempel_switch_inert
	var world := GameState.world
	var run := func(file: String, id: String, answers: Array = []) -> ScriptedUi:
		var runner := EventRunner.new(load(file), id)
		var ui := ScriptedUi.new()
		ui.answers = answers
		runner.ui = ui
		await runner.run()
		return ui
	# Salamanderstein B7-9 (F60, Forum B-26): Die Wahl gilt erst, wenn der Stein genommen ist; Tausch ohne Schwert gibt
	# den Stein trotzdem; Abbruch der Beuteauswahl lässt alles beim Alten
	const BINGE7 := "res://data/dsa/events/dungeon_binge7.devt"
	const STONE := 279
	for flag: StringName in [&"binge7_salamander_stone_taken", &"binge7_stone_traded_for_sword", &"binge7_golem_dead",
			&"binge7_sacrilege"]:
		world.set_flag(flag, 0)
	# ohne Kartenszene: der Vorrat statt des Behälters (Stash) der Ebene 7
	world.stocks[&"spoil_59"] = {"items": [{"item": STONE, "count": 1}], "taken": false}
	var heroes := GameState.active_heroes()
	var stones := EventConditions.count_items(heroes, {"item": STONE})
	var swords := EventConditions.count_items(heroes, {"item": 235})
	await run.call(BINGE7, "binge7.B7-9", [0, 0, -1])
	_expect(not world.is_set(&"binge7_salamander_stone_taken") and not world.is_set(&"binge7_stone_traded_for_sword")
		and EventConditions.count_items(heroes, {"item": STONE}) == stones, "B7-9: Beute abgebrochen → nichts geschieht")
	await run.call(BINGE7, "binge7.B7-9", [0, 0, 0])
	_expect(world.is_set(&"binge7_salamander_stone_taken") and world.is_set(&"binge7_stone_traded_for_sword")
		and not world.is_set(&"binge7_sacrilege") and EventConditions.count_items(heroes, {"item": STONE}) == stones + 1
		and EventConditions.count_items(heroes, {"item": 235}) == maxi(0, swords - 1),
		"B7-9: getauscht (auch ohne Schwert) → Stein genommen, kein Frevel")
	for hero in heroes:
		var slot := hero.slot_of(STONE)
		if not slot.is_empty():
			hero.set_slot(slot, null)
	for flag: StringName in [&"binge7_salamander_stone_taken", &"binge7_stone_traded_for_sword"]:
		world.set_flag(flag, 0)
	world.stocks.erase(&"spoil_59")
	await _check_ingerimm(heroes)
	const BLUT1 := "res://data/dsa/events/dungeon_blutzinnen1.devt"
	# Alarm: DSA2 wirkungslos, modern ab 100
	for inert: bool in [true, false]:
		Settings.rules.blutzinnen_alarm_inert = inert
		world.set_flag(&"blut1_full_alarm", 0)
		world.set_flag(&"blut1_alarm_counter", 100)
		var ui: ScriptedUi = await run.call(BLUT1, "blut1.BZ1-Alarm")
		_expect(world.is_set(&"blut1_full_alarm") != inert and ("\n".join(ui.texts).contains("Vollalarm") != inert),
			"A40 %s: Lärmzähler 100 → %s" % ["DSA2" if inert else "modern", "kein Alarm" if inert else "Vollalarm"])
	# modern: 24 Stunden ohne Lärm beenden den Alarm, Lärm verlängert ihn
	world.set_flag(&"blut1_alarm_counter", 5)
	await run.call(BLUT1, "blut1.BZ1-Alarm")
	World.clock.advance(23 * 3600)
	await run.call(BLUT1, "blut1.BZ1-Alarm")
	var still := world.is_set(&"blut1_full_alarm")
	World.clock.advance(2 * 3600)
	var ui2: ScriptedUi = await run.call(BLUT1, "blut1.BZ1-Alarm")
	_expect(still and not world.is_set(&"blut1_full_alarm") and "\n".join(ui2.texts).contains("ruhiger"),
		"A40 modern: Lärm verlängert, 24 Stunden Ruhe beenden den Alarm")
	# Stolperdraht übersehen (Sinnesschärfe misslingt) → Zähler 100
	world.set_flag(&"blut1_tripwire_found", 0)
	world.set_flag(&"blut1_alarm_counter", 0)
	var twenties: Array[int] = []
	twenties.resize(12)
	twenties.fill(20)
	GameState.rules.dice.forced.assign(twenties)
	await run.call(BLUT1, "blut1.BZ1-22")
	GameState.rules.dice.forced.clear()
	_expect(world.flag(&"blut1_alarm_counter") == 100, "A40 modern: übersehener Stolperdraht → Alarm")
	# Schalterfeld (1,20): entschärft die Fallgrube (2,20)
	for inert: bool in [true, false]:
		Settings.rules.phextempel_switch_inert = inert
		world.set_flag(&"phextempel_pit_triggered", 0)
		await run.call("res://data/dsa/events/dungeon_phextempel.devt", "phextempel.PT27")
		_expect(world.is_set(&"phextempel_pit_triggered") != inert, "A41 %s: Schalterfeld %s die Fallgrube" % [
			"DSA2" if inert else "modern", "lässt" if inert else "entschärft"])
	# Steinschlag nur einmal (Satz A, Ebene 1): nach dem Auslösen ist der Merker gesetzt, ein zweites Mal kein Text
	world.set_flag(&"blut1_rockfall_a_triggered", 1)
	var ui3: ScriptedUi = await run.call(BLUT1, "blut1.BZ1-19-A")
	_expect(ui3.texts.is_empty(), "Steinschlag: ausgelöst, danach nicht mehr (F50)")
	# Eisenschlüssel: Banner und Orkveteran, nur einmal
	var key_count := func() -> int:
		var n := 0
		for hero in GameState.active_heroes():
			for slot_name in Hero.BACKPACK_SLOTS:
				var item := hero.item_at(slot_name)
				if item != null and item.item_index == 306:
					n += 1
		return n
	world.set_flag(&"blut3_war_banner_torn", 0)
	world.set_flag(&"blut3_iron_key_found", 0)
	await run.call("res://data/dsa/events/dungeon_blutzinnen3.devt", "blut3.BZ3-5", [0])
	var after_banner: int = key_count.call()
	var veteran := EventRunner.new(load("res://data/dsa/events/dungeon_blutzinnen3.devt"), "blut3.BZ3-W-25-7")
	var vui := ScriptedUi.new()
	vui.fight_port = "won"
	veteran.ui = vui
	world.set_flag(&"blut3_guard_post_25_7_defeated", 0)
	await veteran.run()
	_expect(after_banner == 1 and key_count.call() == 1, "Eisenschlüssel: unter dem Banner, beim Orkveteranen dann nicht mehr (%d, %d)"
		% [after_banner, key_count.call()])
	Settings.rules.blutzinnen_alarm_inert = saved_alarm
	Settings.rules.phextempel_switch_inert = saved_switch
	GameState.new_game()
	GameState.fill_demo_group()


## Tragen die Helden nur noch Kleidung (`EventEngineItems.is_clothing`)?
func _only_clothing() -> bool:
	for hero in GameState.active_heroes():
		for slot_name in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot_name) != null:
				return false
		for slot_name in Hero.BODY_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and not EventEngineItems.is_clothing(slot_name, item):
				return false
	return true


func _check_formulas() -> void:
	print("Formeln")
	var runner := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {"start": {"type": "start"}}}]})
	runner.temp["tmp_x"] = 7
	var dice := GameState.rules.dice
	_expect(EventFormula.evaluate(runner, "2*3+1") == 7 and EventFormula.evaluate(runner, 4) == 4, "Rechnen, Zahlen")
	dice.forced.assign([5])
	_expect(EventFormula.evaluate(runner, "1W6+2") == 7, "Würfel 1W6+2")
	dice.forced.assign([2, 3])
	_expect(EventFormula.evaluate(runner, "2W6") == 5, "Würfel 2W6")
	dice.forced.clear()
	_expect(EventFormula.apply(runner, "=5", 20) == 5 and EventFormula.apply(runner, "+tmp_x", 1) == 8
		and EventFormula.apply(runner, "-3", 10) == 7, "Auswirkung: =, +Zähler, -")
	GameState.active().money_heller = 250
	_expect(EventFormula.evaluate(runner, "money/10") == 25 and EventFormula.evaluate(runner, "max(party_size, 9)") == 9,
		"Gruppengeld, Gruppengröße, max")
	var hero := GameState.active().members[0]
	_expect(EventFormula.evaluate(runner, "le*2", hero) == hero.life * 2, "Heldenwert des Zielhelden")


func _check_conditions() -> void:
	print("Bedingungen")
	var runner := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {"start": {"type": "start"}}}]})
	var world := GameState.world
	world.set_flag(&"tmp_check_flag", 0)
	runner.temp["tmp_count"] = 3
	var flag_unset := {"kind": "flag", "flag": "game_test_flag", "value": false}
	var count := {"kind": "counter", "counter": "tmp_count", "op": ">=", "value": 3}
	var size := {"kind": "party_size", "op": ">", "value": 0}
	_expect(EventConditions.test(runner, {"combine": "and", "conditions": [flag_unset, count, size]}), "und: Merker, Zähler, Gruppe")
	_expect(not EventConditions.test(runner, {"combine": "and", "conditions": [count, {"kind": "money", "op": "<", "value": 0}]})
		and EventConditions.test(runner, {"combine": "or", "conditions": [{"kind": "money", "op": "<", "value": 0}, count]}),
		"und/oder")
	World.clock.time_seconds = 23 * 3600
	_expect(EventConditions.condition_holds(runner, {"kind": "clock", "from": "22:00", "to": "06:00"})
		and not EventConditions.condition_holds(runner, {"kind": "clock", "from": "07:00", "to": "19:00"})
		and EventConditions.time_of_day(23) == "night", "Uhrzeit über Mitternacht, Tageszeit")
	World.clock.time_seconds = 12 * 3600
	var hero := GameState.active().members[0]
	var held := hero.body.values().filter(func(item: Item) -> bool: return item != null)
	if not held.is_empty():
		var query := {"op": "any", "terms": [{"item": (held[0] as Item).item_index, "count": 1}]}
		_expect(EventConditions.condition_holds(runner, {"kind": "item", "query": query, "value": true})
			and not EventConditions.condition_holds(runner, {"kind": "item", "query": {"op": "any", "terms": [{"item": 9999}]}, "value": true}),
			"Gegenstand in der Gruppe")
	GameState.active().map = "KVIRASIM"
	_expect(EventConditions.condition_holds(runner, {"kind": "location", "values": ["KVIRASIM"]}), "Ort")


func _check_placeholders() -> void:
	print("Platzhalter")
	var runner := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {"start": {"type": "start"}}}]})
	var members := GameState.active().members
	var female: Hero = null
	for hero in members:
		if hero.gender == Hero.Gender.FEMALE:
			female = hero
	runner.heroes["select_hero_1"] = female
	runner.hero_lists["random_1.hit"] = [members[0], members[1], members[2]]
	runner.counts["receive_item_1"] = 3
	var placeholders := EventPlaceholders.new(runner)
	var resolve := placeholders.resolve
	if female != null:
		_expect(NltTexts.expand("{hero:select_hero_1:Er} gibt {hero:select_hero_1:seinen} Beutel.", resolve)
			== "Sie gibt ihren Beutel.", "Pronomen einer Heldin, groß am Satzanfang")
	_expect(NltTexts.expand("{heroes:random_1.hit}", resolve) == "%s, %s und %s" % [members[0].character_name,
		members[1].character_name, members[2].character_name], "Aufzählung")
	_expect(NltTexts.expand("{count:receive_item_1} Fackel{plural:receive_item_1:|n}", resolve) == "3 Fackeln", "Anzahl und Mehrzahl")
	GameState.active().money_heller = 1234
	_expect(NltTexts.expand("{money}", resolve) == GameState.rules.trade.money_text(1234), "Gruppengeld")
	_expect(NltTexts.expand("{hero:unbekannt}", resolve) == "{hero:unbekannt}" and not runner.notes.is_empty(),
		"Unbekanntes bleibt stehen, mit Notiz")


## Ein Ereignis mit allen Kernknoten
func _check_built_event() -> void:
	print("Gebautes Ereignis")
	var party := GameState.active()
	party.money_heller = 1000
	var flag := "game_test_flag"
	var data := {"format": "nlt.events", "events": [
		{"id": "test.1", "title": "Test", "nodes": {
			"start": {"type": "start", "repeat": "always", "next": {"out": "text_1"}},
			"text_1": {"type": "text", "text": "Frage an {hero:select_hero_1}?", "next": {"out": "mc_1"}},
			"mc_1": {"type": "mc", "options": [
				{"id": "o1", "text": "Ja", "requires": null},
				{"id": "o2", "text": "Nie", "requires": {"combine": "and", "conditions": [{"kind": "money", "op": "<", "value": 0}]}, "unavailable": "hide"},
				{"id": "o3", "text": "Nein", "requires": null}], "next": {"o1": "set_flag_1", "o3": "end_2"}},
			"set_flag_1": {"type": "set_flag", "flag": flag, "value": true, "next": {"out": "random_1"}},
			"random_1": {"type": "random", "mode": "each_hero", "percent": 100, "branches": [], "next": {"hit": "counter_1", "all_hit": "sequence_1"}},
			"counter_1": {"type": "counter", "counter": "tmp_hits", "op": "add", "value": 1, "next": {}},
			"sequence_1": {"type": "sequence", "branches": [{"id": "s1"}, {"id": "s2"}], "after_last": "repeat_last", "next": {"s1": "effect_1", "s2": "effect_1"}},
			"effect_1": {"type": "effect", "target": "party", "ref": null, "stat": "money", "amount": "-100*tmp_hits", "next": {"out": "each_hero_1"}},
			"each_hero_1": {"type": "each_hero", "sex": "any", "classes": [], "exclude_ref": null, "next": {"each": "counter_2", "after": "receive_item_1"}},
			"counter_2": {"type": "counter", "counter": "tmp_each", "op": "add", "value": 1, "next": {}},
			"receive_item_1": {"type": "receive_item", "item": 14, "count": 1, "next": {"out": "remove_item_1"}},
			"remove_item_1": {"type": "remove_item", "source": "query", "query": {"op": "any", "terms": [{"item": 14, "count": 1}]}, "count": 1, "next": {"out": "jump_1"}},
			"jump_1": {"type": "jump", "event": "test.2", "next": {}},
			"end_2": {"type": "end", "result": "done", "next": {}}}},
		{"id": "test.2", "title": "Test 2", "nodes": {
			"start": {"type": "start", "repeat": "always", "next": {"out": "text_2"}},
			"text_2": {"type": "text", "text": "{calc:tmp_each} Helden, {count:receive_item_1} Dolch", "next": {"out": "end_1"}},
			"end_1": {"type": "end", "result": "game_over", "next": {}}}}]}
	var runner := _runner(data)
	runner.heroes["select_hero_1"] = party.members[0]
	var ui: ScriptedUi = runner.ui
	ui.answers = [0]
	var daggers := _count_item(14)
	var result := await runner.run()
	var members := runner.available_heroes().size()
	_expect(result == EventRunner.GAME_OVER, "Sprung ins zweite Ereignis, Ende „game_over“ (%s)" % result)
	_expect(ui.texts.size() == 2 and ui.texts[0] == "Frage an %s?" % party.members[0].character_name,
		"Text und Antworten in einem Fenster, Platzhalter")
	_expect(GameState.world.is_set(StringName(flag)), "Merker gesetzt")
	_expect(runner.temp.get("tmp_hits", 0) == members and runner.temp.get("tmp_each", 0) == members,
		"Zufall je Held und für jeden Helden: Unterabläufe kehren zurück (%d)" % members)
	_expect(party.money_heller == 1000 - 100 * members, "Geld nach Formel mit Zähler")
	_expect(_count_item(14) == daggers and ui.texts[1] == "%d Helden, 1 Dolch" % members, "Gegenstand erhalten und wieder abgegeben")
	_expect(GameState.world.sequence_counts.get(&"test.1/sequence_1", 0) == 1, "„Der Reihe nach“ zählt mit")
	GameState.world.set_flag(StringName(flag), 0)
	# Antwort „Nein“: die verborgene Antwort zählt nicht mit
	runner = _runner(data)
	(runner.ui as ScriptedUi).answers = [1]
	_expect(await runner.run() == EventRunner.DONE and not GameState.world.is_set(StringName(flag)), "Antwort 2 von 2 sichtbaren")


func _check_street_event() -> void:
	print("Straßenereignis S16 (Taschendieb)")
	if not FileAccess.file_exists("res://assets/nlt/texts/STREET.json"):
		print("       Texte nicht exportiert - übersprungen")
		return
	var daggers := _count_item(14)
	GameState.active().map = "TIEFHUS"
	var runner := EventRunner.new(load("res://data/dsa/events/stadt_strasse.devt"), "strasse.S16")
	var ui := ScriptedUi.new()
	runner.ui = ui
	var result := await runner.run()
	var hero: Hero = runner.heroes.get("select_hero_1")
	_expect(result == EventRunner.DONE and hero != null, "läuft durch, Held bestimmt")
	_expect(not ui.texts.is_empty() and hero != null and hero.character_name in ui.texts[0] and not "{" in ui.texts[0],
		"Text mit dem Namen des Helden, alle Platzhalter aufgelöst")
	_expect(ui.images[0] == "res://assets/nlt/events/F_STREET.NVF/018.png", "Bild F_STREET.NVF #18")
	_expect(_count_item(14) == daggers + 1, "der Dolch ist in der Gruppe")


## Zuletzt, denn S18 teilt am Ende die Gruppe. S18: misslingt der Mut, treffen die Prügel die zwei schlechtesten GE-Würfe (nicht die zwei niedrigsten Werte), nie „Bengram“
func _check_bengram() -> void:
	print("Straßenereignis S18 (Bengram)")
	var heroes := GameState.active_heroes()
	var dwarf := heroes[0]
	var saved := [dwarf.hero_class, dwarf.gender]
	dwarf.hero_class = Hero.HeroClass.DWARF
	dwarf.gender = Hero.Gender.MALE
	var runner := EventRunner.new(load("res://data/dsa/events/stadt_strasse.devt"), "strasse.S18")
	var results := {"rolled": heroes.slice(1), "results": range(heroes.size() - 1).map(func(i: int) -> int: return i * 3 - 4), "auto": []}
	results.results.reverse()
	runner.check_results["hidden_check_3"] = results
	var decoded: Dictionary = EventRunner._decode(EventRunner._encode(results))
	_expect(decoded.rolled == results.rolled and decoded.results == results.results, "Würfe überstehen Speichern und Laden")
	var by := {"kind": "check", "id": "hidden_check_3"}
	_expect(EventHeroes.score(runner, heroes[-1], by) == -4 and EventHeroNodes._extreme(runner, heroes.slice(1), by, false) == heroes[-1],
		"der schlechteste Wurf zählt")
	GameState.active().map = "TJOLMAR"
	for hero in heroes:
		hero.life = 30
	runner = EventRunner.new(load("res://data/dsa/events/stadt_strasse.devt"), "strasse.S18")
	runner.ui = ScriptedUi.new()
	for hero in heroes:
		GameState.rules.dice.forced.append(20)
	await runner.run()
	GameState.rules.dice.forced.clear()
	var check: Dictionary = runner.check_results.get("hidden_check_3", {})
	var victims := [runner.heroes.get("select_hero_3"), runner.heroes.get("select_hero_4")]
	var order: Array = check.get("results", []).duplicate()
	order.sort()
	_expect(order.size() == heroes.size() - 1 and not dwarf in victims and not null in victims, "zwei Geschlagene, nicht der Zwerg")
	if order.size() > 1 and not null in victims:
		var hit := victims.map(func(hero: Hero) -> int: return check.results[check.rolled.find(hero)])
		_expect(hit == order.slice(0, 2), "die zwei schlechtesten Würfe %s von %s" % [hit, order])
	dwarf.hero_class = saved[0]
	dwarf.gender = saved[1]


## Truhe 33 (Binge 2, Feldobjekt `Chest` aus `tools/truhen_godot.py`): verschlossen, Schlosstyp 6 (Gewalt ab
## KK 17); aufbrechen, alles nehmen, danach leer
func _check_chest() -> void:
	print("Truhen")
	if not ResourceLoader.exists(MapLoader.layout_path("BINGE2")):
		print("       Keine Kartenszene BINGE2 - übersprungen")
		return
	var layout := (load(MapLoader.layout_path("BINGE2")) as PackedScene).instantiate()
	var chest := layout.get_node_or_null("Fields/Chest_1_3") as Chest
	if chest == null:
		print("       Keine Truhe in BINGE2 (tools/truhen_godot.py) - übersprungen")
		layout.free()
		return
	_expect(chest.chest_number == 33 and chest.locked and chest.lock_type == 6 and not chest.contents.is_empty(),
		"Truhe 33 auf (1,3): verschlossen, Schlosstyp 6, %d Plätze Inhalt" % chest.contents.size())
	var party := GameState.active()
	var hero := DoorLock.first_marching(party.members)
	var kk: int = hero.attributes["KK"]
	hero.attributes["KK"] = 18
	var dialogs: ScriptedDialogs = Ui.dialogs
	dialogs.choices = [0]
	var first_item := chest.contents[0].item.item_index
	var before := _count_item(first_item)
	await ChestLock.open(chest, party.members)
	_expect(not chest.locked and chest.contents.is_empty() and _count_item(first_item) > before,
		"Truhe 33: mit Gewalt (KK 18 ≥ 17) offen, Inhalt genommen")
	dialogs.texts.clear()
	await ChestLock.open(chest, party.members)
	_expect(dialogs.texts.size() == 1 and dialogs.texts[0] == NltTexts.text("CHEST", ChestLock.TEXT_EMPTY),
		"zweites Mal: „Diese Truhe ist leer.“")
	hero.attributes["KK"] = kk
	var fresh := (load(MapLoader.layout_path("BINGE2")) as PackedScene).instantiate()
	var fresh_chest := fresh.get_node("Fields/Chest_1_3") as Chest
	_expect(not fresh_chest.contents.is_empty(), "die Kartenszene selbst bleibt voll (der Rest gehört zum Spielstand)")
	var saved := SaveCodec.encode_object(chest, Chest.PERSISTENT)
	SaveCodec.decode_into(fresh_chest, JSON.parse_string(JSON.stringify(saved)), Chest.PERSISTENT)
	_expect(not fresh_chest.locked and fresh_chest.contents.is_empty() and fresh_chest.attempts == chest.attempts,
		"Spielstand: offen, leer, %d Versuche" % fresh_chest.attempts)
	var partial := ItemStack.of(Database.item(first_item), 3)
	chest.contents = [partial]
	SaveCodec.decode_into(fresh_chest, JSON.parse_string(JSON.stringify(SaveCodec.encode_object(chest, Chest.PERSISTENT))),
		Chest.PERSISTENT)
	_expect(fresh_chest.contents.size() == 1 and fresh_chest.contents[0].item.item_index == first_item
		and fresh_chest.contents[0].count == 3, "Spielstand: Rest 3 × Gegenstand %d" % first_item)
	fresh.free()
	layout.free()


## Behälter (Feldobjekt `Stash`, Vorrat spoil_36 in BINGE2 auf (3,12)): „Alles nehmen“ leert ihn, der Rest steht im
## Objekt, die Kartenszene bleibt voll
func _check_stash() -> void:
	print("Behälter")
	var layout := (load(MapLoader.layout_path("BINGE2")) as PackedScene).instantiate()
	var stash := layout.get_node_or_null("Fields/Stash_spoil_36") as Stash
	_expect(stash != null and stash.cell == Vector2i(3, 12) and stash.contents.size() == 4 and stash.trigger_only,
		"Vorrat spoil_36 auf (3,12): 4 Plätze, nur per Ereignis")
	if stash == null:
		layout.free()
		return
	var ui := ScriptedUi.new()
	ui.answers = [stash.contents.size()]
	var result := await EventPlaceNodes.take_stash(stash, ui, GameState.active_heroes())
	_expect(result == "out" and stash.contents.is_empty() and stash.taken, "Alles nehmen: leer, genommen")
	_expect(await EventPlaceNodes.take_stash(stash, ui, GameState.active_heroes()) == "empty", "danach: „empty“")
	# Forum B-35: passt nur ein Teil, bleibt der Rest im Behälter (vorher behielt er alles, die Helden bekamen den Teil dazu)
	var torch := Database.item(22)
	var filler := Database.item(14)
	if torch != null and filler != null:
		var heroes := GameState.active_heroes().filter(func(hero: Hero) -> bool: return hero.is_available())
		var saved := {}
		for hero: Hero in heroes:
			saved[hero] = [hero.backpack.duplicate(), hero.backpack_counts.duplicate()]
			for slot: String in Hero.BACKPACK_SLOTS:
				hero.set_slot(slot, filler)
		heroes[0].set_slot(Hero.BACKPACK_SLOTS[0], null)
		var typed: Array[Hero] = []
		typed.assign(heroes)
		var before := EventConditions.count_items(heroes, {"item": 22})
		stash.contents = [ItemStack.of(torch, 3)]
		stash.taken = false
		ui = ScriptedUi.new()
		ui.answers = [1]
		await EventPlaceNodes.take_stash(stash, ui, typed)
		var got := EventConditions.count_items(heroes, {"item": 22}) - before
		_expect(got >= 1 and got + (stash.contents[0].count if not stash.contents.is_empty() else 0) == 3,
			"Behälter: genommen %d, im Behälter bleibt der Rest" % got)
		for hero: Hero in saved:
			for slot: String in Hero.BACKPACK_SLOTS:
				hero.set_slot(slot, null)
			for slot: String in saved[hero][0]:
				hero.set_slot(slot, saved[hero][0][slot], saved[hero][1].get(slot, 1))
	# F94: Ablage für einen Behälter auf einer anderen Karte (Gefangennahme in den Blutzinnen) kommt beim Laden dorthin,
	# mit dem Zustand des Stücks (zerbrochene Waffe bleibt zerbrochen)
	var sword: Item = null
	for index in range(1, 40):
		if Database.item(index) is Weapon:
			sword = Database.item(index)
			break
	if sword != null:
		var broken := sword.duplicate(true) as Weapon
		broken.broken = true
		GameState.world.stocks.erase(&"spoil_test_f94")
		EventItems.put("stock", "spoil_test_f94", null, broken, 1)
		EventItems.put("stock", "spoil_test_f94", null, Database.item(22), 2)
		var other := Stash.new()
		other.stock = "spoil_test_f94"
		other.take_pending()
		var weapon := other.contents[0].item as Weapon if other.contents.size() == 2 else null
		_expect(weapon != null and weapon.broken and other.contents[1].count == 2
			and not GameState.world.stocks.has(&"spoil_test_f94"),
			"F94: Ablage einer anderen Karte im Behälter, zerbrochene Waffe bleibt zerbrochen, Vorrat geleert")
		other.free()
	layout.free()


## G6.3: Ortswechsel, Kartenänderung, Bild vor Text, Beute, Sonderzustände, Pelz, Wasser
## Sprachproben der CD-Fassung: ein Medienknoten und ein Text mit `voice` sprechen über `Audio.play_speech`
func _check_voices() -> void:
	print("Sprachproben")
	if not FileAccess.file_exists("res://assets/nlt/speech/index.json"):
		return
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "media_1"}},
		"media_1": {"type": "media", "kind": "speech", "file": "SPEECH", "index": 15, "next": {"out": "text_1"}},
		"text_1": {"type": "text", "text": "Stimme", "voice": {"file": "SPEECHCD", "index": 29}, "next": {}}}}]}
	var runner := _runner(data)
	var first_voice: String = ""
	await runner.run()
	first_voice = Audio._voice.stream.resource_path if Audio._voice.stream != null else ""
	_expect(first_voice.ends_with("phexfi02.wav"), "Text mit voice: SPEECHCD 29 = PHEXFI02 (%s)" % first_voice)


## NPC-Begleiter: `join` holt ihn aus den Originaldaten als Gast, `leave` und `hero_leave` schicken ihn fort
func _check_companions() -> void:
	print("NPC-Begleiter")
	if not FileAccess.file_exists(GameContent.active().npc_dir + "THURAZZ.tres"):
		return
	var diary := GameState.world.diary.size()
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "party_1"}},
		"party_1": {"type": "party", "action": "join", "npc": "thurazz", "next": {}}}}]}
	await _runner(data).run()
	var guest := GameState.guest
	_expect(guest != null and guest.npc_id == 1 and guest.character_name == "Thurazz" and EventHeroes.companion("thurazz") == guest
		and GameState.active_heroes().has(guest) and GameState.world.diary.size() == diary + 1,
		"join thurazz: Gast mit NPC-ID 1, als Begleiter gefunden, Tagebucheintrag")
	var leave := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "party_1"}},
		"party_1": {"type": "party", "action": "leave", "npc": "ingramosch", "next": {"out": "party_2"}},
		"party_2": {"type": "party", "action": "leave", "npc": "thurazz", "next": {}}}}]}
	await _runner(leave).run()
	_expect(GameState.guest == null and EventHeroes.companion("thurazz") == null, "leave: nur der genannte NPC geht")


func _check_places_and_states() -> void:
	print("Orte, Medien, Beute, Zustände")
	var party := GameState.active()
	var hero := party.members[0]
	party.map = "BINGE2"
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "map_change_1"}},
		"map_change_1": {"type": "map_change", "location": "", "x": 9, "y": 5, "change": "tile", "value": "0x2", "next": {"out": "map_change_2"}},
		"map_change_2": {"type": "map_change", "location": "BINGE3", "x": 1, "y": 1, "change": "blocked", "value": "", "next": {"out": "media_1"}},
		"media_1": {"type": "media", "kind": "image", "file": "F_STREET.NVF", "index": 3, "next": {"out": "text_1"}},
		"text_1": {"type": "text", "text": "Bild?", "next": {"out": "loot_1"}},
		"loot_1": {"type": "loot", "stock": "test_stock", "persistent": true, "items": [{"item": 14, "count": 1}], "next": {"out": "effect_1", "empty": "effect_1"}},
		"effect_1": {"type": "effect", "target": "ref", "ref": "select_hero_1", "stat": "status_add", "status": "sooty", "next": {"out": "effect_2"}},
		"effect_2": {"type": "effect", "target": "ref", "ref": "select_hero_1", "stat": "engine", "name": "fur_set", "args": ["2"], "next": {"out": "travel_to_1"}},
		"travel_to_1": {"type": "travel_to", "who": "party", "location": "BINGE3", "x": 1, "y": 14, "dir": 3, "special": "", "next": {}}}}]}
	var runner := _runner(data)
	runner.heroes["select_hero_1"] = hero
	var daggers := _count_item(14)
	await runner.run()
	var ui: ScriptedUi = runner.ui
	_expect(GameState.location("BINGE2").tiles.get(Vector2i(9, 5)) == 2 and GameState.location("BINGE3").walkable.get(Vector2i(1, 1)) == false,
		"Kartenänderung: Kachel 0x2 und gesperrtes Feld im Ortszustand")
	_expect(ui.images.size() >= 1 and ui.images[0] == "res://assets/nlt/events/F_STREET.NVF/003.png", "Bildknoten: Bild im folgenden Textfenster")
	_expect(_count_item(14) == daggers + 1 and EventEngine.query(runner, {"name": "stock_empty", "args": ["test_stock"]})
		and EventEngine.query(runner, {"name": "stock_taken_any", "args": ["test_stock"]}), "Beute genommen, Vorrat leer")
	_expect(EventStatus.has(runner, hero, "sooty") and EventEngine.query(runner, {"name": "fur_state", "args": ["select_hero_1", "2"]})
		and EventEngine.query(runner, {"name": "fur_kind_is", "args": ["select_hero_1", "burning"]}), "rußig, Pelz Stufe 2 (brennend)")
	_expect(party.map == "BINGE3" and party.field == Vector2i(1, 14) and party.facing == 3, "Ortswechsel nach BINGE3 (1,14), Blick West")
	var ff := hero.attribute("FF")
	await EventEngine.effect(runner, {"name": "fur_progress", "target": "ref", "ref": "select_hero_1"})
	_expect(hero.event_states[&"fur"] == 3 and hero.attribute("FF") == ff - 1, "Pelz: eine Stunde, FF −1, Stufe 3")
	await EventEngine.effect(runner, {"name": "fur_heal", "target": "ref", "ref": "select_hero_1"})
	EventStatus.add(runner, hero, "fur")
	_expect(not EventStatus.has(runner, hero, "fur"), "geheilter Pelz ist immun")
	EventStatus.remove(runner, hero, "sooty")
	_expect(not EventStatus.has(runner, hero, "sooty"), "rußig entfernt")
	hero.event_states.clear()
	# Ein zweites Mal: Vorrat ist leer
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	await runner.run()
	_expect(_count_item(14) == daggers + 1, "dauerhafter Vorrat bleibt leer")
	hero.event_states.clear()
	# Gegenstand hergeben (der erste im Gepäck passt), danach verlässt ein Held die Gruppe
	var first_slot := ""
	for slot: String in hero.body.keys() + hero.backpack.keys():
		if hero.item_at(slot) != null:
			first_slot = slot
			break
	var given := hero.item_at(first_slot)
	var count_before := _count_item(given.item_index)
	var leaver := party.members[-1]
	var give := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "hand_over_item_1"}},
		"hand_over_item_1": {"type": "item_handover", "accept": {"op": "any", "terms": [{"item": given.item_index, "count": 1}]},
			"consume": true, "hero_ref": "select_hero_1", "next": {"accepted": "party_1"}},
		"party_1": {"type": "party", "action": "hero_leave", "ref": "select_hero_2", "take_money": false, "next": {}}}}]}
	runner = _runner(give)
	runner.heroes["select_hero_1"] = hero
	runner.heroes["select_hero_2"] = leaver
	await runner.run()
	_expect(runner.items.get("hand_over_item_1") == given and _count_item(given.item_index) == count_before - 1,
		"Gegenstand hergegeben und verbraucht (%s)" % given.item_name)
	_expect(not leaver in party.members, "%s verlässt die Gruppe" % leaver.character_name)
	GameState.add_hero(leaver, 0)


## Proben mit Würfelfenster (offen, verdeckt, Option „verdeckt offen“), Kampf mit Ausgängen
func _check_dice_and_fights() -> void:
	print("Proben und Kämpfe")
	var dice := GameState.rules.dice
	dice.start_recording()
	dice.forced.assign([4, 17])
	dice.roll(20)
	dice.roll(20)
	_expect(dice.stop_recording() == [4, 17] and dice.stop_recording() == [4, 17], "Würfe mitschreiben")
	var hero := GameState.active().members[0]
	var check := {"kind": "attribute", "id": "courage", "modifier": 0}
	var data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "hidden_check_1"}},
		"hidden_check_1": {"type": "hidden_check", "check": check, "performer": "ref", "ref": "select_hero_1",
			"success_rule": "any", "dice_position": "bottom_right", "next": {"success": "combat_1", "fail": "combat_1"}},
		"combat_1": {"type": "combat", "enemies": 77, "can_flee": true, "next": {"won": "end_won", "fled": "end_fled", "lost": "end_lost"}},
		"end_won": {"type": "end", "result": "done"},
		"end_fled": {"type": "end", "result": "abort"},
		"end_lost": {"type": "end", "result": "game_over"}}}]}
	var hidden_open := Settings.hidden_checks_open
	Settings.hidden_checks_open = false
	var runner := _runner(data)
	runner.heroes["select_hero_1"] = hero
	var ui: ScriptedUi = runner.ui
	ui.fight_port = "fled"
	dice.forced.assign([1])
	var result := await runner.run()
	_expect(ui.checks.size() == 1 and ui.checks[0][3] == true and ui.checks[0][1].is_empty()
		and ui.checks[0][4] == "bottom_right", "verdeckte Probe: nur Hinweis in der gewählten Ecke")
	_expect(ui.fights == [77] and result == EventRunner.ABORT, "Kampf 77, Flucht führt über „fled“")
	# Unbemerkt (Visibili): ohne eigenen Ausgang wie „nicht gewonnen“ (`fled`)
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	(runner.ui as ScriptedUi).fight_port = "unseen"
	dice.forced.assign([1])
	_expect(await runner.run() == EventRunner.ABORT, "Kampf unbemerkt ohne Ausgang „unseen“ nimmt „fled“")
	var solo := Party.new()
	solo.members.assign([hero])
	var was_invisible: int = hero.spell_states.get(TimedEffect.Kind.INVISIBLE, 0)
	hero.spell_states[TimedEffect.Kind.INVISIBLE] = 1
	var pair := Party.new()
	pair.members.assign([hero, GameState.active().members[1]])
	_expect(SceneRouter.unseen(solo) and not SceneRouter.unseen(pair), "Visibili: nur ein einzelner Held bleibt unbemerkt")
	hero.spell_states[TimedEffect.Kind.INVISIBLE] = was_invisible
	if was_invisible == 0:
		hero.spell_states.erase(TimedEffect.Kind.INVISIBLE)
	Settings.hidden_checks_open = true
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	ui = runner.ui
	ui.fight_port = "lost"
	dice.forced.assign([1])
	result = await runner.run()
	var shown: Array = ui.checks[0] if not ui.checks.is_empty() else []
	_expect(not shown.is_empty() and shown[1] == [1] and shown[2] == true
		and shown[0] == "%s: Mut %d" % [hero.character_name, hero.attribute("MU")],
		"Option „verdeckt offen“: Würfelfenster mit Augen, Titel „Held: Mut Wert“")
	_expect(result == EventRunner.GAME_OVER, "Niederlage führt über „lost“")
	Settings.hidden_checks_open = hidden_open
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	_expect(await runner.run() == EventRunner.DONE and Array(runner.notes).any(func(line: String) -> bool:
		return "ohne Kampfszene" in line), "ohne Kampfszene gilt der Kampf als gewonnen, mit Notiz")
	data.events[0].nodes.combat_1["enemy_count"] = "1W3+2"
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	ui = runner.ui
	ui.fight_port = "won"
	dice.forced.assign([1, 2])
	await runner.run()
	dice.forced.clear()
	_expect(ui.enemy_limit == 4, "Gegnerzahl 1W3+2 mit W3 = 2: die ersten 4 Gegner (%d)" % ui.enemy_limit)
	data.events[0].nodes.combat_1["fight_param"] = 2
	data.events[0].nodes.combat_1["can_flee"] = false
	runner = _runner(data)
	runner.heroes["select_hero_1"] = hero
	ui = runner.ui
	ui.fight_port = "won"
	await runner.run()
	_expect(ui.fight_extra.get("fight_param") == 2 and ui.fight_extra.get("can_flee") == false,
		"Kampf: Initiative (fight_param 2 = Helden zuerst) und „keine Flucht“ gehen an den Kampf (%s)" % ui.fight_extra)
	# Alle Helden würfeln: offen gezeigt zugleich (ein gemeinsamer Aufruf), als Hinweis nur die Durchgefallenen
	var all_check := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "hidden_check_1"}},
		"hidden_check_1": {"type": "hidden_check", "check": {"kind": "attribute", "id": "courage", "modifier": 0},
			"performer": "all", "success_rule": "any", "next": {}}}}]}
	var heroes := runner.available_heroes()
	var forced: Array[int] = []
	for i in heroes.size():
		forced.append(1 if i > 0 else 20)
	Settings.hidden_checks_open = true
	runner = _runner(all_check)
	ui = runner.ui
	dice.forced.assign(forced)
	await runner.run()
	_expect(ui.grouped == 1 and ui.checks.size() == heroes.size(), "alle Helden: Würfelfenster zugleich (%d Proben, %d Aufruf)"
		% [ui.checks.size(), ui.grouped])
	all_check.events[0].nodes.hidden_check_1["display"] = "failed_notice"
	runner = _runner(all_check)
	ui = runner.ui
	dice.forced.assign(forced)
	await runner.run()
	dice.forced.clear()
	Settings.hidden_checks_open = hidden_open
	_expect(ui.checks.is_empty() and Array(ui.failed_lines) == [EventHeroNodes.TEXT_FAILED_CHECK % [heroes[0].character_name, "Mut"]],
		"Anzeige „nur Hinweis“: keine Würfelfenster, nur „%s hat die Mut-Probe nicht bestanden.“" % heroes[0].character_name)


## Testkarte gilt als Kvirasim; Startbedingungen überspringen (Debug-Konsole `event force`)
## Bausteine, die frühere Engine-Funktionen ersetzen (G6.3, `docs/regeln/ENGINE_FUNKTIONEN.md`)
func _check_new_nodes() -> void:
	print("Bausteine statt Engine-Funktionen")
	var snapshot := _snapshot()
	var party := GameState.active()
	var runner := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {}}}}]})
	var holds := func(condition: Dictionary) -> bool: return EventConditions.condition_holds(runner, condition)
	var first: Hero = party.members[0]
	var second: Hero = party.members[1]
	runner.heroes["a"] = first
	runner.heroes["b"] = second
	var strength: int = first.attribute("KK") + second.attribute("KK")
	var sum := {"kind": "stat", "stat": {"kind": "attribute", "id": "strength"}, "who": "refs", "refs": ["a", "b"], "op": ">=",
		"value": strength}
	_expect(holds.call(sum) and not holds.call(sum.merged({"value": strength + 1}, true)), "Summe KK zweier Helden = %d" % strength)
	GameState.rules.dice.forced.assign([5])
	_expect(holds.call(sum.merged({"value": "%d-1W5" % (strength + 5)}, true)), "Vergleich mit Würfel: KK beider ≥ (KK + 5) − W5 (W5 = 5)")
	runner.temp["tmp_field_x"] = 10
	runner.temp["tmp_field_y"] = 3
	_expect(holds.call({"kind": "field", "fields": "10,0; 10,3"}) and not holds.call({"kind": "field", "fields": "12,3"}),
		"auslösendes Feld (10,3)")
	await _run_node(runner, {"type": "timer", "timer": "test_patrol", "minutes": "120"})
	_expect(holds.call({"kind": "timer", "timer": "test_patrol", "value": true}), "Zeitgeber gesetzt, läuft")
	World.clock.advance(2 * Clock.HOUR_SECONDS)
	_expect(holds.call({"kind": "timer", "timer": "test_patrol", "value": false}), "nach 2 Stunden abgelaufen")
	# Gegenstände: Waffen nur im Rucksack, Proviant als Formel, gegebener Gegenstand und sein Wert
	for hero in party.members:
		for slot in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, null)
	first.set_slot(Hero.BACKPACK_SLOTS[0], Database.item(1))
	first.set_slot(Hero.BACKPACK_SLOTS[1], Database.item(2))
	second.set_slot(Hero.BACKPACK_SLOTS[0], Database.item(45), 5)
	var weapons := func(count: int) -> Dictionary:
		return {"kind": "item", "query": {"op": "any", "terms": [{"type": "weapon", "where": "backpack", "count": count}]}, "value": true}
	_expect(holds.call(weapons.call(2)) and not holds.call(weapons.call(3)), "zwei Waffen im Rucksack")
	_expect(holds.call({"kind": "item", "query": {"op": "any", "terms": [{"item": 45, "count": "party_size-1"}]}, "value": true}),
		"Anzahl als Formel (Proviant ≥ Heldenzahl − 1)")
	runner.items["give_1"] = Database.item(1)
	_expect(holds.call({"kind": "given_item", "ref": "give_1", "item": 1, "value": true})
		and holds.call({"kind": "given_item", "ref": "give_1", "op": ">", "price": 0, "value": true}), "gegebener Gegenstand: Schwert, Wert > 0")
	# Zähler mit Heldenwerten, AE wie Zauberkosten
	await _run_node(runner, {"type": "counter", "counter": "tmp_test", "op": "set", "value": "le+5", "hero_ref": "a"})
	_expect(runner.counter("tmp_test") == first.life + 5, "Zähler mit Heldenwerten (le + 5)")
	# Orklager: alles Nichtmagische außer Beine und Füße (Filter), Gefängniskleidung angelegt
	var keep := first.item_at("13_FootSlot")
	await _run_node(runner, {"type": "remove_item", "source": "filter", "filter": {"magic": "nonmagic",
		"keep_slots": ["05_LegsSlot", "13_FootSlot"], "keep_slots_female": ["09_TorsoSlot"]}, "to": "destroy", "count": "all"})
	_expect(first.item_at(Hero.BACKPACK_SLOTS[0]) == null and second.item_at(Hero.BACKPACK_SLOTS[0]) == null
		and first.item_at("13_FootSlot") == keep, "Filter: Nichtmagisches weg, Füße bleiben")
	await _run_node(runner, {"type": "receive_item", "item": 49, "count": 1, "slot": "05_LegsSlot"})
	var dressed := party.members.all(func(hero: Hero) -> bool:
		return not hero.is_available() or (hero.item_at("05_LegsSlot") != null and hero.item_at("05_LegsSlot").item_index == 49))
	_expect(dressed, "jeder legt die Hose an")
	# Bolzenfalle PT7 als Knotenkette: je Treffer W6 + 6 (W6 = 1: 7 und 7; das Original summierte auf, F34)
	_restore(snapshot)
	var living := GameState.active_heroes().filter(func(hero: Hero) -> bool: return hero.is_available()).size()
	var ones: Array[int] = []
	ones.resize(living * 2)
	ones.fill(1)
	GameState.rules.dice.forced.assign(ones)
	GameState.world.set_flag(&"phextempel_bolt_trap_armed", 1)
	var life_before: int = first.life
	var trap := EventRunner.new(load("res://data/dsa/events/dungeon_phextempel.devt"), "phextempel.PT7")
	trap.ui = ScriptedUi.new()
	await trap.run()
	GameState.rules.dice.forced.clear()
	_expect(life_before - first.life == mini(7 + 7, life_before) and (trap.ui as ScriptedUi).texts.size() == 1,
		"Bolzenfalle PT7: erster Held 7 + 7 LE, nicht schwer (kein PT30)")
	_restore(snapshot)
	# Einzelkämpfer: Kampfknoten mit „nur dieser Held“
	var solo := ScriptedUi.new()
	runner.ui = solo
	await _run_node(runner, {"type": "combat", "enemies": "77", "can_flee": true, "solo_ref": "b"})
	_expect(solo.solo == second, "Kampf nur mit dem Helden aus dem Knoten")


## Bausteine vom 03.11.2026 (G6.3, `docs/regeln/ENGINE_FUNKTIONEN.md`): Sprung mit Rückkehr, Item-Abfrage nach Eigenschaft,
## Bruchzähler, Heldenansicht mit Rückfrage, Regelvariante, Formeln mit Knotenwerten und Gegenständen, Item identifizieren,
## Ärger eines Gesprächs, Godot-Szene, Spende mit erster Waffe, Abschied eines Begleiters, Aufdeckspiel
func _check_nodes_2() -> void:
	print("Bausteine 03.11.2026")
	var snapshot := _snapshot()
	var party := GameState.active()
	var first: Hero = party.members[0]
	# Sprung mit Rückkehr: B läuft wie ein Unterprogramm und endet „erledigt“, danach geht A weiter
	var caller := _runner({"format": "nlt.events", "events": [
		{"id": "test.1", "nodes": {"start": {"type": "start", "next": {"out": "jump_1"}},
			"jump_1": {"type": "jump", "event": "test.2", "return": true, "next": {"out": "counter_1"}},
			"counter_1": {"type": "counter", "counter": "tmp_after", "op": "set", "value": "tmp_inner + 1", "next": {}}}},
		{"id": "test.2", "nodes": {"start": {"type": "start", "next": {"out": "counter_1"}},
			"counter_1": {"type": "counter", "counter": "tmp_inner", "op": "set", "value": 5, "next": {"out": "end_1"}},
			"end_1": {"type": "end", "result": "done", "next": {}}}}]})
	var result := await caller.run()
	_expect(result == EventRunner.DONE and caller.counter("tmp_after") == 6 and caller.flow.id == "test.1",
		"Sprung mit Rückkehr: Unterprogramm setzt tmp_inner, danach weiter im Aufrufer (tmp_after = 6)")
	var runner := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {}}}}]})
	var holds := func(condition: Dictionary) -> bool: return EventConditions.condition_holds(runner, condition)
	# Item-Abfrage nach Eigenschaft: irgendein magischer Gegenstand – auch beim ersten Helden (Orklager P7/P9 berichtigt)
	for hero in party.members:
		for slot in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, null)
	var magic_index := -1
	for index in range(1, 360):
		var candidate := Database.item(index)
		if candidate != null and candidate.magic and not candidate.stackable:
			magic_index = index
			break
	var magic_term := {"kind": "item", "query": {"op": "any", "terms": [{"magic": true, "count": 1}]}, "value": true}
	var others_magic := party.members.slice(1).any(func(hero: Hero) -> bool: return hero.body.values().any(
		func(item: Item) -> bool: return item != null and item.magic))
	first.set_slot(Hero.BACKPACK_SLOTS[0], Database.item(magic_index))
	_expect(magic_index > 0 and holds.call(magic_term), "Item-Abfrage „irgendein magischer Gegenstand“ findet ihn beim ersten Helden"
		+ (" (andere tragen auch Magisches)" if others_magic else ""))
	var has_sword := party.members.any(func(hero: Hero) -> bool: return hero.is_available() and hero.body.values().any(
		func(item: Item) -> bool: return item != null and EventConditions.item_class(item.item_index).get("subtype") == "swords"))
	_expect(holds.call({"kind": "item", "query": {"op": "any", "terms": [{"type": "weapon", "subtype": "swords", "count": 1}]},
		"value": true}) == has_sword, "Item-Abfrage nach Typ und Untertyp (Schwerter) über item_classes.json")
	# Bruchzähler: +2 auf alle Waffen des ersten Helden, nicht über 20, unzerbrechliche bleiben
	first.set_slot(Hero.BACKPACK_SLOTS[1], Database.item(1))
	runner.heroes["a"] = first
	var before := (first.item_at(Hero.BACKPACK_SLOTS[1]) as Weapon).break_counter
	await _run_node(runner, {"type": "effect", "target": "ref", "ref": "a", "stat": "weapon_break", "amount": "+2", "slots": "all"})
	var after := (first.item_at(Hero.BACKPACK_SLOTS[1]) as Weapon).break_counter
	_expect(after == mini(before + 2, 20), "Bruchzähler +2 auch im Rucksack (%d → %d)" % [before, after])
	await _run_node(runner, {"type": "effect", "target": "ref", "ref": "a", "stat": "weapon_break", "amount": "+2", "slots": "body"})
	_expect((first.item_at(Hero.BACKPACK_SLOTS[1]) as Weapon).break_counter == after, "„nur getragene Waffen“ lässt den Rucksack aus")
	# Heldenansicht mit Rückfrage: „Nein“ öffnet sie noch einmal
	var ui := runner.ui as ScriptedUi
	ui.answers = [1, 0]
	await _run_node(runner, {"type": "hero_screen", "confirm": true})
	_expect(ui.hero_screens == 2, "Heldenansicht: nach „Nein“ ein zweites Mal, dann weiter")
	# Regelvariante A28 (Voreinstellung aus = modern)
	_expect(holds.call({"kind": "rule_option", "option": "horseflies_hero_screen", "value": Settings.rules.horseflies_hero_screen})
		and not holds.call({"kind": "rule_option", "option": "gibt_es_nicht", "value": true}), "Bedingung Regelvariante")
	# Formeln: Ergebnis einer Probe als Knotenwert, Gegenstände zählen, Spielzeit, Rest und Bits
	await _run_node(runner, {"type": "hidden_check", "check": {"kind": "attribute", "id": "courage", "modifier": 0},
		"performer": "ref", "ref": "a"})
	_expect(runner.values.has("hidden_check_x") and EventFormula.evaluate(runner, "hidden_check_x") == int(runner.values["hidden_check_x"]),
		"Formel: Kennung eines Probenknotens = Ergebnis der Probe")
	@warning_ignore("integer_division")
	var minutes := World.clock.now() / 60
	_expect(EventFormula.evaluate(runner, "items(1)") == _count_item(1) and EventFormula.evaluate(runner, "(7 + 6) % 4") == 1
		and EventFormula.evaluate(runner, "(5 + 12) & 8") == 0 and EventFormula.evaluate(runner, "now_minutes") == minutes,
		"Formeln items(), %, &, now_minutes")
	GameState.world.set_flag(&"town_step_counter", 15)
	var before_w5 := EventFormula.evaluate(runner, "town_step_counter & 7")
	GameState.world.set_flag(&"town_step_counter", 16)
	_expect(before_w5 == 7 and EventFormula.evaluate(runner, "town_step_counter & 7") == 0,
		"W5: nur jeder achte Feldwechsel (town_step_counter & 7 = 0)")
	GameState.world.set_flag(&"town_step_counter", 0)
	# Item identifizieren: Gegenstand aus Knoten, Magisches gilt danach als erkannt
	runner.items["give_1"] = first.item_at(Hero.BACKPACK_SLOTS[0])
	runner.heroes["give_1"] = first
	await _run_node(runner, {"type": "identify_item", "mode": "ref", "ref": "give_1"})
	_expect(first.item_at(Hero.BACKPACK_SLOTS[0]).magic_known and not runner.identify_result.is_empty(),
		"Item identifizieren: magisch erkannt, Befund im Platzhalter")
	# Ärger eines Gesprächs zurücksetzen
	GameState.world.dialog_anger[&"lowangen.LOW53"] = 4
	await _run_node(runner, {"type": "effect", "target": "party", "stat": "dialog_anger", "dialog": "lowangen.LOW53", "amount": "=0"})
	_expect(not GameState.world.dialog_anger.has(&"lowangen.LOW53"), "Ärger eines Gesprächs: =0 setzt zurück")
	# Godot-Szene: das gemeldete Ergebnis landet im Zähler
	ui.scene_result = 1
	await _run_node(runner, {"type": "godot_scene", "scene": "res://locations/minigames/MemoryGame.tscn", "counter": "tmp_solved"})
	_expect(runner.counter("tmp_solved") == 1, "Godot-Szene: Ergebnis im Zähler")
	# Spende beim Magistrat: jeder behält seine erste Waffe
	await _run_node(runner, {"type": "remove_item", "source": "filter", "filter": {"kinds": ["weapon"], "keep_first_weapon": true},
		"to": "destroy", "count": "all"})
	_expect(GameState.active_heroes().all(func(hero: Hero) -> bool:
		var own: Array[Hero] = [hero]
		var ammunition := EventConditions.count_items(own, {"item": 10}) + EventConditions.count_items(own, {"item": 13})
		return EventConditions.count_items(own, {"type": "weapon"}) - ammunition <= 1) and int(runner.values.get("remove_item_x", -1)) > 0,
		"Waffenspende: jeder Held behält höchstens eine Waffe (dazu die Munition), Wert in Heller als Knotenwert (%s)"
			% runner.values.get("remove_item_x"))
	# Waffenabnahme der Garde (mit 30 %): erste Rucksackwaffe der Gruppe immer, weitere mit W100 ≤ 30
	for hero in party.members:
		for slot in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, null)
	for i in 3:
		first.set_slot(Hero.BACKPACK_SLOTS[i], Database.item(1).duplicate())
	GameState.rules.dice.forced.assign([90, 90, 10])
	await _run_node(runner, {"type": "remove_item", "source": "filter", "filter": {"kinds": ["weapon"], "slots": "backpack",
		"keep_personal": true, "chance_after_first": 30}, "to": "destroy", "count": "all", "all_heroes": true})
	GameState.rules.dice.forced.clear()
	_expect(first.item_at(Hero.BACKPACK_SLOTS[0]) == null and first.item_at(Hero.BACKPACK_SLOTS[1]) != null
		and first.item_at(Hero.BACKPACK_SLOTS[2]) == null, "Waffenabnahme 30 %: erste immer (W100 90), zweite bleibt (90), dritte geht (10)")
	_restore(snapshot)
	# Geiseln der Ordensburg: vorübergehend weg (Heldenpool Platz 99, Name bleibt), dann zurück
	var hostage: Hero = party.members[1]
	var size := party.members.size()
	runner.heroes["h"] = hostage
	await _run_node(runner, {"type": "party", "action": "hero_away", "ref": "h", "key": "hostage_1"})
	var named := EventPlaceholders.new(runner).resolve("away", "hostage_1")
	_expect(not party.members.has(hostage) and GameState.pool_heroes(GameState.AWAY_PLACE).has(hostage)
		and named == hostage.character_name, "Held geht vorübergehend: im Heldenpool an Platz 99, {away:hostage_1} = %s" % named)
	await _run_node(runner, {"type": "party", "action": "hero_return", "key": ""})
	_expect(party.members.has(hostage) and party.members.size() == size and GameState.hero_pool.is_empty()
		and GameState.world.away_heroes.is_empty(), "Held kehrt zurück: wieder in der Gruppe, Kennung frei")
	_restore(snapshot)
	# Abschied eines Begleiters (gemeinsames Ereignis): Thurazz geht bei `game_npc_farewell_pending` = 0x63
	if FileAccess.file_exists(GameContent.active().npc_dir + "THURAZZ.tres"):
		await _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
			"start": {"type": "start", "next": {"out": "party_1"}},
			"party_1": {"type": "party", "action": "join", "npc": "thurazz", "next": {}}}}]}).run()
		GameState.world.set_flag(&"game_npc_farewell_pending", 0x63)
		var farewell := EventRunner.new(load("res://data/dsa/events/gemeinsam.devt"), "gemein.NPC-Abschied")
		farewell.ui = ScriptedUi.new()
		var diary := GameState.world.diary.size()
		await farewell.run()
		_expect(GameState.guest == null and GameState.world.diary.size() == diary + 1 and (farewell.ui as ScriptedUi).texts.size() == 1,
			"Abschied: Thurazz verlässt die Gruppe, ein Text, ein Tagebucheintrag")
		# nur ein Gast-Platz: kommt ein neuer NPC, verabschiedet sich der bisherige zuerst (Grund 0x63)
		await _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
			"start": {"type": "start", "next": {"out": "party_1"}},
			"party_1": {"type": "party", "action": "join", "npc": "thurazz", "next": {}}}}]}).run()
		var swap := _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
			"start": {"type": "start", "next": {"out": "party_1"}},
			"party_1": {"type": "party", "action": "join", "npc": "helen", "next": {}}}}]})
		diary = GameState.world.diary.size()
		await swap.run()
		var said := (swap.ui as ScriptedUi).texts
		_expect(GameState.guest != null and GameState.guest.npc_id == 4 and GameState.world.diary.size() == diary + 2
			and said.size() == 1 and not GameState.world.flags.has(EventHeroes.FAREWELL_FLAG),
			"neuer NPC: Thurazz verabschiedet sich (Text, Tagebuch), dann Helen auf dem Gast-Platz")
		_restore(snapshot)
		await _check_dismiss_companions(snapshot)
	# Aufdeckspiel: drei offene Karten mit Motiv 2 lösen es, eine vierte dreht die älteste um
	var game: MemoryGame = load("res://locations/minigames/MemoryGame.tscn").instantiate()
	add_child(game)
	var solved := [null]
	game.finished.connect(func(value: int) -> void: solved[0] = value)
	var winners: Array[int] = []
	for i in game.cards.size():
		if game.cards[i] == MemoryGame.WINNER:
			winners.append(i)
	var other := game.cards.find(3)
	game.reveal(other)
	for i in winners:
		game.reveal(i)
	await get_tree().create_timer(MemoryGame.SOLVED_SECONDS + 0.2).timeout
	_expect(winners.size() == 3 and game.open.size() == 3 and not other in game.open and solved[0] == 1,
		"Aufdeckspiel: vierte Karte dreht die älteste um, drei mal Motiv 2 = gelöst")
	game.queue_free()
	# Zeit- und Merkerauslöser (EventClockSystem): drei Stunden = drei Stundentakte, BA-3 je Held, 36 Fünf-Minuten-Takte;
	# der Merker `phextempel_poltergeist_state` = 3 startet PT16-Bann. Die Prüfläufe schalten die Auslöser sonst ab.
	var clock_system: EventClockSystem = World.get_node("EventClock")
	EventClockSystem.enabled = true
	clock_system.take_queue()
	World.clock.advance(3 * Clock.HOUR_SECONDS)
	var queued: Array = clock_system.take_queue()
	var count_of := func(event_id: String) -> int: return queued.filter(func(q: Array) -> bool: return q[1] == event_id).size()
	# Gruppenmerkmal („vom Poltergeist eingesperrt“): Knoten party/mark und Bedingung party_mark
	var mark_data := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "mark_1"}},
		"mark_1": {"type": "party", "action": "mark", "key": "poltergeist", "value": true, "next": {"out": "if_1"}},
		"if_1": {"type": "if", "combine": "and", "conditions": [{"kind": "party_mark", "mark": "poltergeist", "value": true}],
			"next": {"true": "end_1"}},
		"end_1": {"type": "end", "result": "abort"}}}]}
	var marked: bool = await _runner(mark_data).run() == EventRunner.ABORT and GameState.active().marks.get(&"poltergeist", false)
	GameState.active().marks.erase(&"poltergeist")
	_expect(marked, "Gruppenmerkmal setzen und abfragen")
	GameState.world.set_flag(&"phextempel_poltergeist_state", 3)
	var flagged: Array = clock_system.take_queue()
	GameState.world.set_flag(&"phextempel_poltergeist_state", 0)
	clock_system.take_queue()
	# F152: „nur draußen“ wartet im Spielstand mit; ältere Stände ohne Liste holen es aus dem Merker, fremde Reste gehen
	GameState.world.set_flag(&"lowangen_gavron_pursuit_stage", 1)
	var waiting: Array = JSON.parse_string(JSON.stringify(clock_system.waiting_data()))
	clock_system.take_queue()
	clock_system.restore_waiting(waiting)
	var restored: Array = clock_system.take_queue()
	clock_system.restore_waiting(null)
	var from_flag: Array = clock_system.take_queue()
	GameState.world.set_flag(&"lowangen_gavron_pursuit_stage", 0)
	clock_system.restore_waiting(waiting)
	clock_system.restore_waiting([])
	var pursuit := func(q: Array) -> bool: return q[1] == "lowangen.LW24-Verfolgung" and q[3]
	_expect(waiting.size() == 1 and restored.size() == 1 and pursuit.call(restored[0]) and from_flag.size() == 1
		and pursuit.call(from_flag[0]) and clock_system.take_queue().is_empty(),
		"Gavrons Verfolgung wartet über Speichern und Laden (%s, %s)" % [waiting, from_flag.size()])
	EventClockSystem.enabled = false
	_expect(count_of.call("gemein.Stundentakt") == 3 and count_of.call("binge.BA-3") == 3 * GameState.active_heroes().size()
		and count_of.call("binge5.B5-7") == 36 and flagged.any(func(q: Array) -> bool: return q[1] == "phextempel.PT16-Bann"),
		"Zeitauslöser: 3 Stundentakte, BA-3 je Held, 36 × B5-7, Merkerauslöser PT16-Bann (%d, %d, %d)"
		% [count_of.call("gemein.Stundentakt"), count_of.call("binge.BA-3"), count_of.call("binge5.B5-7")])


## Einen einzelnen Knoten im Lauf `runner` ausführen
func _run_node(runner: EventRunner, node: Dictionary) -> void:
	var id := str(node.type) + "_x"
	runner.flow.nodes[id] = node
	await runner.run_branch(id)


func _check_forced_start() -> void:
	print("Startbedingungen")
	GameState.active().map = MapLoader.TEST_MAP
	var file: EditorFile = load("res://data/dsa/events/stadt_strasse.devt")
	var runner := EventRunner.new(file, "strasse.S5")
	var ui := ScriptedUi.new()
	runner.ui = ui
	await runner.run()
	_expect(not ui.texts.is_empty(), "S5 (Käsetoast) läuft auf der Testkarte wie in Kvirasim")
	runner = EventRunner.new(file, "strasse.S1")
	ui = ScriptedUi.new()
	runner.ui = ui
	await runner.run()
	_expect(ui.texts.is_empty() and Array(runner.notes).any(func(line: String) -> bool: return "GASHOK" in line),
		"S1 (nur Gashok) endet mit Notiz zur Ortsbedingung")
	runner = EventRunner.new(file, "strasse.S1")
	ui = ScriptedUi.new()
	runner.ui = ui
	runner.force_start = true
	await runner.run()
	_expect(ui.texts.size() == 1, "force: S1 läuft trotzdem")
	# JSON-Zahlen sind ganze Zahlen (Heldentyp 6 = Zwerg passt), S18 in Tjolmar zeigt seine Texte
	var parsed: Dictionary = EditorFileLoader.whole_numbers(JSON.parse_string('{"classes": [6], "x": 1.5}'))
	_expect(6 in parsed.classes and parsed.x == 1.5, "JSON: ganze Zahlen werden int, Kommazahlen bleiben")
	GameState.active().map = "TJOLMAR"
	runner = EventRunner.new(file, "strasse.S18", GameState.active().members[0])
	ui = ScriptedUi.new()
	runner.ui = ui
	await runner.run()
	_expect(ui.texts.size() >= 2, "S18 (Zwerg in der Gruppe) läuft in Tjolmar")
	var nobody := {"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "select_hero_1"}},
		"select_hero_1": {"type": "select_hero", "mode": "first", "sex": "any", "classes": [99], "next": {"out": "text_1"}},
		"text_1": {"type": "text", "text": "Da", "next": {}}}}]}
	runner = _runner(nobody)
	await runner.run()
	_expect((runner.ui as ScriptedUi).texts.is_empty() and Array(runner.notes).any(func(line: String) -> bool:
		return "„none“ ist offen" in line), "kein passender Held: Ende mit Notiz zum offenen Ausgang")
	runner = _runner(nobody)
	runner.force_start = true
	await runner.run()
	_expect((runner.ui as ScriptedUi).texts.size() == 1, "force: Heldenwahl erzwungen")


## Ereignisliste der Debug-Konsole (`event`)
func _check_catalog() -> void:
	print("Ereignisliste")
	var counts := {}
	for entry in EventCatalog.entries():
		counts[entry.area] = counts.get(entry.area, 0) + 1
	var areas := EventCatalog.AREA_NAMES.keys().filter(func(area: int) -> bool: return area != EventCatalog.Area.ALL)
	_expect(areas.all(func(area: int) -> bool: return counts.get(area, 0) > 0), "jeder Bereich hat Ereignisse %s" % counts)
	var s16 := EventCatalog.by_id("S16")
	_expect(s16 != null and s16.id == "strasse.S16" and s16.area == EventCatalog.Area.CITY_RANDOM
		and EventCatalog.by_id("strasse.s16") != null, "S16 über die kurze und die volle Kennung, Bereich Straße")
	var kvirasim := EventCatalog.find(EventCatalog.Area.ALL, "", "KVIRASIM")
	var ids := kvirasim.map(func(entry: EventCatalog.Entry) -> String: return entry.id)
	_expect("strasse.S5" in ids and "kvirasim.K1" in ids and not "strasse.S1" in ids and not "gashok.G1" in ids,
		"Kvirasim: Straße S5 und K1, nicht S1 (nur Gashok) und G1 (%d Ereignisse)" % ids.size())
	_expect(EventCatalog.by_id("S1").places_text() == "Gashok" and EventCatalog.by_id("W4").places_text() == "alle Städte",
		"Startorte aus der Ortsbedingung bzw. der Datei")
	var with_fights := EventCatalog.entries().filter(func(entry: EventCatalog.Entry) -> bool: return not entry.fights.is_empty())
	var with_checks := EventCatalog.entries().filter(func(entry: EventCatalog.Entry) -> bool: return entry.hidden_checks > 0)
	_expect(with_fights.size() > 100 and with_checks.size() > 100 and EventCatalog.by_id("S10").checks_text() == ""
		and EventCatalog.by_id("S10").fights.is_empty(), "Proben und Kämpfe je Ereignis (%d mit Kampf, %d mit Probe)"
			% [with_fights.size(), with_checks.size()])
	var scenes := EventCatalog.fight_scene_names()
	if not scenes.is_empty():
		_expect(scenes.has(0) and with_fights.all(func(entry: EventCatalog.Entry) -> bool:
			return not "(keine Szene)" in entry.fights_text(scenes)),
			"jeder Kampf hat eine Kampfszene (%d Szenen)" % scenes.size())
	_expect(EventCatalog.find(EventCatalog.Area.TRAVEL_RANDOM).size() == 5
		and not EventCatalog.find(EventCatalog.Area.ALL, "Taschendieb").is_empty(), "Zufallsbegegnungen der Reise, Suche")


## Jedes DSA-Ereignis mit vorgegebenen Antworten: endet, gezeigte Texte ohne offene Platzhalter
func _check_all_events() -> void:
	print("Alle DSA-Ereignisse")
	var ended := 0
	var total := 0
	var open_placeholders := PackedStringArray()
	var notes := {}
	var slow := {}
	var loops := PackedStringArray()
	var started := Time.get_ticks_msec()
	GameState.new_game()
	GameState.fill_demo_group()
	var snapshot := _snapshot()
	for entry in EventCatalog.entries():
		_restore(snapshot)
		var runner := EventRunner.new(load(entry.path), entry.id, GameState.active().members[0])
		var ui := ScriptedUi.new()
		ui.patience = 40
		runner.ui = ui
		var event_start := Time.get_ticks_msec()
		print_verbose("Ereignis ", entry.id)
		var result := await runner.run()
		slow[entry.id] = Time.get_ticks_msec() - event_start
		if Array(runner.notes).any(func(line: String) -> bool: return "Abbruch nach" in line):
			loops.append(entry.id)
		total += 1
		if slow[entry.id] > 5000:
			print("       langsam: %s %d ms" % [entry.id, slow[entry.id]])
		if total % 100 == 0:
			@warning_ignore("integer_division")
			print("       … %d Ereignisse (%d s)" % [total, (Time.get_ticks_msec() - started) / 1000])
		if result in [EventRunner.DONE, EventRunner.ABORT, EventRunner.GAME_OVER, EventRunner.GAME_WON]:
			ended += 1
		for text in ui.texts + ui.titles:
			var found := RegEx.create_from_string("\\{(?!(rot|gelb|/rot)\\})[a-z_]+[^}]*\\}").search(text)
			if found != null and open_placeholders.size() < 12:
				open_placeholders.append("%s %s" % [entry.id, found.get_string()])
		for line in runner.notes:
			var kind := line.get_slice(": ", 1).get_slice(" kommt", 0).get_slice(" (", 0)
			notes[kind] = notes.get(kind, 0) + 1
	@warning_ignore("integer_division")
	_expect(total >= 872 and ended == total, "%d von %d Ereignissen enden (%d s)" % [ended, total,
		(Time.get_ticks_msec() - started) / 1000])
	_expect(open_placeholders.is_empty(), "keine offenen Platzhalter in gezeigten Texten%s" % (
		"" if open_placeholders.is_empty() else ": " + ", ".join(open_placeholders)))
	print("       Schleifen bis zum Abbruch: %s" % ", ".join(loops))
	var ids := slow.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return slow[a] > slow[b])
	print("       langsamste: %s" % ", ".join(ids.slice(0, 8).map(func(id: String) -> String: return "%s %d ms" % [id, slow[id]])))
	print("       Notizen (noch ohne Handler, häufigste):")
	var kinds := notes.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return notes[a] > notes[b])
	for kind: String in kinds.slice(0, 15):
		print("         %5d  %s" % [notes[kind], kind])


## Gruppe und Werte der Helden merken (Eigenschaften flach kopiert; schneller als die Helden für jedes
## Ereignis neu zu laden, `GameState.load_hero` kopiert auch Portraits und Kampffiguren)
## Forum G-10/G-11: Entlassen im Lager bzw. Tempel (`EventHeroes.dismiss_companion`) läuft über den Abschied mit Grund
## 0x63 – Text und Tagebuch, Praiodan fragt nach und saugt beim Gehen den Helden mit der meisten LE bis auf 6 LE aus;
## Korimas Sold um 8 Uhr: 10 Heller, ohne Geld geht sie
func _check_dismiss_companions(snapshot: Dictionary) -> void:
	var join := func(npc: String) -> void:
		await _runner({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
			"start": {"type": "start", "next": {"out": "party_1"}},
			"party_1": {"type": "party", "action": "join", "npc": npc, "next": {}}}}]}).run()
	var world := GameState.world
	await join.call("thurazz")
	var ui := ScriptedUi.new()
	var diary := world.diary.size()
	var gone: bool = await EventHeroes.dismiss_companion(ui)
	_expect(gone and GameState.guest == null and ui.texts.size() == 1 and world.diary.size() == diary + 1
		and not world.flags.has(EventHeroes.FAREWELL_FLAG), "Lager/Tempel: Thurazz verabschiedet sich mit Text und Tagebuch")
	_restore(snapshot)
	if FileAccess.file_exists(GameContent.active().npc_dir + "PRAIODAN.tres"):
		await join.call("orc_cave_warrior")
		var heroes := GameState.active().members.filter(func(hero: Hero) -> bool: return hero != null)
		var life := {}
		for hero: Hero in heroes:
			life[hero] = hero.life
		ui = ScriptedUi.new()
		ui.answers = [1]
		gone = await EventHeroes.dismiss_companion(ui)
		_expect(not gone and GameState.guest != null and life.keys().all(func(hero: Hero) -> bool: return hero.life == life[hero]),
			"Praiodan: verneinte Rückfrage, er bleibt, niemand verliert LE")
		var strongest: Hero = heroes[0]
		for hero: Hero in heroes:
			if hero.life > strongest.life:
				strongest = hero
		ui = ScriptedUi.new()
		ui.answers = [0]
		diary = world.diary.size()
		gone = await EventHeroes.dismiss_companion(ui)
		_expect(gone and GameState.guest == null and strongest.life == mini(life[strongest], 6) and world.diary.size() == diary + 1,
			"Praiodan: bejaht, er geht und saugt %s bis auf 6 LE aus (LE %d), Tagebuch" % [strongest.character_name, strongest.life])
		for hero: Hero in heroes:
			hero.life = life[hero]
		_restore(snapshot)
	if FileAccess.file_exists(GameContent.active().npc_dir + "KORIMA.tres"):
		await join.call("mercenary")
		var party := GameState.active()
		party.money_heller = 25
		var pay := EventRunner.new(load("res://data/dsa/events/gemeinsam.devt"), "gemein.8-Uhr-Sold")
		pay.ui = ScriptedUi.new()
		await pay.run()
		_expect(party.money_heller == 15 and GameState.guest != null and (pay.ui as ScriptedUi).texts.size() == 1,
			"Korima: Sold um 8 Uhr, 10 Heller, sie bleibt")
		party.money_heller = 5
		pay = EventRunner.new(load("res://data/dsa/events/gemeinsam.devt"), "gemein.8-Uhr-Sold")
		pay.ui = ScriptedUi.new()
		await pay.run()
		_expect(party.money_heller == 5 and GameState.guest == null, "Korima: kein Sold, sie verlässt die Gruppe")
		world.flags.erase(EventHeroes.FAREWELL_FLAG)
		_restore(snapshot)


func _snapshot() -> Dictionary:
	var party := GameState.active()
	var heroes := {}
	for hero in party.members:
		var values := {}
		for property in hero.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_STORAGE:
				var value: Variant = hero.get(property.name)
				values[property.name] = value.duplicate() if value is Array or value is Dictionary else value
		heroes[hero] = values
	return {"members": party.members.duplicate(), "money": party.money_heller, "map": party.map, "heroes": heroes}


func _restore(snapshot: Dictionary) -> void:
	var party := GameState.active()
	party.members.assign(snapshot.members)
	party.money_heller = snapshot.money
	party.map = snapshot.map
	for hero: Hero in snapshot.heroes:
		var values: Dictionary = snapshot.heroes[hero]
		for key: String in values:
			var value: Variant = values[key]
			hero.set(key, value.duplicate() if value is Array or value is Dictionary else value)
	GameState.world.clear()
	World.clock.reset()


func _count_item(item_index: int) -> int:
	return EventConditions.count_items(GameState.active().members, {"item": item_index})


func _expect(condition: bool, text: String) -> void:
	print(("ok     " if condition else "FEHLER ") + text)
	if not condition:
		_errors += 1
