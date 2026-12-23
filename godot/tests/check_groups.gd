extends Node
## Gruppen teilen, vereinen und wechseln (G5.6, `GroupChoices`): Teilen mit Kasse und Gast, Mindestbesetzung,
## Auswahlliste, Wechsel auf eine Gruppe in einer anderen Karte und zurück, Vereinen am selben Ort, automatischer
## Wechsel, Hunger der inaktiven Gruppe nach ihrer eigenen Lage, Spielstand; Stadtgarde (G5.8, `CityGuard`): Flucht in
## allen Ausgängen, Kerker mit Freilassung um 8 Uhr, kein Hunger in Haft. Über die Hauptszene. Exitcode 0 = ok.
##
##     Godot --headless --path godot res://tests/CheckGroups.tscn

var _errors := 0
var _last_notes := []


## Ereignisfenster ohne Fenster: Antworten der Reihe nach (sonst die erste), merkt sich die Texte
class ScriptedEventUi extends EventUi:
	var answers: Array = []
	var texts: PackedStringArray = []

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		texts.append(text)
		if options.is_empty():
			return -1
		return clampi(answers.pop_front() if not answers.is_empty() else 0, 0, options.size() - 1)


## Antwortet der Reihe nach mit `answers` (dann −1), bestätigt mit `yes`, merkt sich die Texte
class ScriptedUi:
	var answers: Array[int] = []
	var yes := true
	var texts: PackedStringArray = []
	var options: Array = []

	func choose(title: String, shown: Array, _disabled: Array = [], _tooltips: Dictionary = {}) -> int:
		texts.append(title)
		options = shown
		return answers.pop_front() if not answers.is_empty() else -1

	func message(text: String) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return yes


func _ready() -> void:
	if not ResourceLoader.exists(MapLoader.layout_path("BINGE3")):
		print("Keine Kartenszenen - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	add_child(load("res://main/Main.tscn").instantiate())
	await _frames(10)
	GameState.fill_demo_group()
	SceneRouter.change_mode(&"exploration", {"map": "KVIRASIM", "field": Vector2i(-1, -1), "facing": 0})
	await _frames(5)
	await _check_split()
	await _check_switch()
	_check_needs()
	_check_save()
	await _check_merge()
	await _check_automatic()
	await _check_events()
	await _check_camp()
	await _check_guard()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_split() -> void:
	var ui := ScriptedUi.new()
	var party := GameState.active()
	var money := party.money_heller
	var first: Hero = party.members[0]
	var second: Hero = party.members[1]
	ui.answers.assign([0, 0, -1])
	_expect(await GroupChoices.split(ui), "Teilen: zwei Helden gewählt, dann abgebrochen")
	var used := GameState.used_groups()
	var other := GameState.groups[used[-1]]
	_expect(used.size() == 2 and other.members == [first, second] and party.members.size() == 4
			and GameState.active() == party,
		"neue Gruppe mit %s und %s, die alte bleibt aktiv" % [first.character_name, second.character_name])
	_expect(other.map == party.map and other.field == party.field and other.facing == party.facing
			and GroupChoices.same_place(party, other), "die neue Gruppe steht am selben Ort")
	_expect(other.money_heller + party.money_heller == money and other.money_heller > 0,
		"Kasse geteilt: %d + %d = %d" % [other.money_heller, party.money_heller, money])
	_expect(ui.texts.has(NltTexts.text("GLOBLTXT", GroupChoices.TEXT_WHO_SPLITS)), "Frage „Wer soll in die neue Gruppe?“")
	# Der letzte verfügbare Held kann nicht gehen
	var single := GameState.groups[used[-1]]
	single.members[1].unconscious = true
	GameState.switch_group(used[-1])
	ui.answers.assign([0, 0, -1])
	_expect(not await GroupChoices.split(ui) and single.members.size() == 2,
		"der letzte verfügbare Held bleibt (der andere ist bewusstlos)")
	single.members[1].unconscious = false
	GameState.switch_group(used[0])
	_expect(GroupChoices.label(used[-1], 1) == "Gruppe 1: %s und %s." % [first.character_name, second.character_name],
		"Auswahltext %s" % GroupChoices.label(used[-1], 1))


func _check_switch() -> void:
	var ui := ScriptedUi.new()
	var home := GameState.active()
	var home_field := home.field
	var other_index: int = GameState.used_groups()[-1]
	var other := GameState.groups[other_index]
	other.map = "BINGE3"
	other.field = Vector2i(6, 12)
	other.facing = 0
	ui.answers.assign([0])
	var target := await GroupChoices.switch(ui)
	_expect(target == other_index and ui.options.size() == 2, "Auswahl: die andere Gruppe zuerst, die aktive zuletzt")
	_store()
	GroupChoices.enter(target)
	await _frames(5)
	_expect(_map().map == "BINGE3" and _player().field == Vector2i(6, 12) and GameState.active() == other,
		"Wechsel auf die Gruppe in der Binge: Karte %s, Feld %s" % [_map().map, _player().field])
	# Zurück: die erste Gruppe steht noch in Kvirasim
	ui.answers.assign([0])
	target = await GroupChoices.switch(ui)
	_store()
	GroupChoices.enter(target)
	await _frames(5)
	_expect(_map().map == "KVIRASIM" and _player().field == home_field and GameState.active() == home,
		"zurück nach Kvirasim auf %s" % home_field)
	# Niemand handlungsfähig bzw. Gefangene, Warten abgelehnt
	for hero in other.members:
		hero.unconscious = true
	ui.answers.assign([0, -1])
	_expect(await GroupChoices.switch(ui) == -1 and ui.texts.has(NltTexts.text("GLOBLTXT", GroupChoices.TEXT_NOBODY_ABLE)),
		"Gruppe ohne handlungsfähigen Helden: Meldung")
	for hero in other.members:
		hero.unconscious = false
	other.members[0].jail_days = 2
	ui.yes = false
	ui.answers.assign([0, -1])
	_expect(await GroupChoices.switch(ui) == -1 and ui.texts.has(NltTexts.text("GLOBLTXT", GroupChoices.TEXT_JAIL)),
		"Gruppe mit Gefangenem: Frage nach dem Warten, abgelehnt")
	other.members[0].jail_days = 0


## Die inaktive Gruppe in der Herberge hungert nicht, die aktive schon
func _check_needs() -> void:
	var other := GameState.groups[GameState.used_groups()[-1]]
	other.building = BuildingEntrance.Type.INN
	var waiting: Hero = other.members[0]
	var walking: Hero = GameState.active().members[0]
	waiting.hunger = 10
	walking.hunger = 10
	World.clock.advance(3600)
	_expect(waiting.hunger == 10 and walking.hunger > 10,
		"Hunger: inaktive Gruppe in der Herberge %d, aktive %d" % [waiting.hunger, walking.hunger])
	other.building = 0


func _check_save() -> void:
	var data := SaveSerializer.capture()
	var other_index: int = GameState.used_groups()[-1]
	SaveSerializer.apply(data)
	var other := GameState.groups[other_index]
	_expect(GameState.used_groups().size() == 2 and other.map == "BINGE3" and other.field == Vector2i(6, 12)
			and other.members.all(func(hero: Hero) -> bool: return hero.group == other_index + 1),
		"Spielstand: beide Gruppen mit Ort und Mitgliedern")
	SaveSerializer.enter_world()


func _check_merge() -> void:
	await _frames(5)
	var ui := ScriptedUi.new()
	var party := GameState.active()
	var other := GameState.groups[GameState.used_groups()[-1]]
	var money := party.money_heller + other.money_heller
	_expect(not await GroupChoices.merge(ui) and ui.texts.has(NltTexts.text("GLOBLTXT", GroupChoices.TEXT_NO_MERGE)),
		"Vereinen: keine Gruppe am Ort")
	other.copy_place(party)
	_expect(await GroupChoices.merge(ui) and GameState.used_groups().size() == 1 and party.members.size() == 6
			and party.money_heller == money, "vereint: sechs Helden, Kasse %d" % party.money_heller)


## Kann die aktive Gruppe nichts mehr tun, muss umgeschaltet werden
func _check_automatic() -> void:
	var party := GameState.active()
	GameState.split_off([party.members[0]])
	for hero in party.members:
		hero.unconscious = true
	_expect(GroupChoices.must_switch(), "aktive Gruppe bewusstlos: Wechsel nötig")
	var ui := ScriptedUi.new()
	ui.answers.assign([-1, 1, 0])
	var target := await GroupChoices.switch(ui, true)
	_expect(target == GameState.used_groups()[-1] and ui.texts.size() == 3,
		"automatisch: Abbruch und die eigene Gruppe gehen nicht")
	GameState.groups[target].members[0].unconscious = true
	_expect(not GroupChoices.must_switch(), "alle bewusstlos: kein Wechsel (Spielende)")


## Gruppen-Bausteine der Ereignisse (`EventGroups`) an echten Ereignissen
func _check_events() -> void:
	_reset_groups()
	# B4-6 Erzrutsche: der Neugierigste rutscht als eigene Gruppe in den Nebenraum (14,13)
	await _enter("BINGE4", Vector2i(14, 12))
	await _run("dungeon_binge4", "binge4.B4-6", [0])
	var used := GameState.used_groups()
	var slid := GameState.groups[used[-1]] if used.size() == 2 else null
	_expect(slid != null and slid.members.size() == 1 and slid.map == "BINGE4" and slid.field == Vector2i(14, 13)
			and GameState.active().field == Vector2i(14, 12), "Erzrutsche: ein Held als eigene Gruppe auf (14,13)")
	# B3-5 Fallblock: andere Gruppen auf (18,11–13) landen auf (18,10)
	_reset_groups()
	await _enter("BINGE3", Vector2i(18, 11))
	var other := GameState.groups[GameState.split_off([GameState.active().members[0]])]
	other.field = Vector2i(18, 13)
	await _run("dungeon_binge3", "binge3.B3-5", [])
	_expect(other.field == Vector2i(18, 10), "Fallblock (Knoten „Gruppen versetzen“): die andere Gruppe auf (18,10)")
	_expect(EventGroups.query(null, "group_on_field", [18, 10]) and not EventGroups.query(null, "no_group_on", ["18,9-11"])
			and EventGroups.query(null, "no_group_on", ["17,9-13"]), "Abfragen group_on_field und no_group_on")
	# Hakenhalter (FN1-5/FN1-6): hält in der anderen Gruppe auf (15,2)
	var holder: Hero = other.members[0]
	holder.event_states[EventGroups.HOOK_HOLDER] = 1
	other.field = Vector2i(15, 2)
	_expect(EventGroups.query(null, "hook_holder_on", [15, 2]) and EventGroups.query(null, "hook_holder_other_group", [])
			and not EventGroups.query(null, "hook_holder_in_moving_group", []), "Hakenhalter in der anderen Gruppe auf (15,2)")
	var runner := _runner("dungeon_binge3", "binge3.B3-5")
	_expect(runner.text_of({"text": "{hook_holder}, {hook_holder:seine}"}) == "%s, %s" % [holder.character_name,
		"ihre" if holder.gender == Hero.Gender.FEMALE else "seine"], "Platzhalter {hook_holder}")
	EventGroups.effect(runner, "hook_holder", ["none"])
	_expect(EventGroups.hook_holder() == null, "Hakenhalter losgelassen")
	# Unfähige bleiben zurück (B6-2), solange danach noch jemand handeln kann
	_reset_groups()
	var down: Hero = GameState.active().members[1]
	down.unconscious = true
	_expect(EventGroups.query(runner, "unfit_heroes", ["==", "1"]) and runner.text_of({"text": "{unfit_hero}"}) == down.character_name,
		"ein nicht verfügbarer Held, {unfit_hero}")
	var nodes := EventGroups.new()
	_expect(nodes._split_group(runner, "", {"who": "unfit", "keep_able": true}) == "out" and GameState.used_groups().size() == 2
		and down.group != GameState.active_group + 1, "Knoten „Gruppe teilen“: er bleibt als eigene Gruppe zurück")
	down.unconscious = false
	# Jeder einzeln mit Einschränkung: die Bewusstlosen gehen, der einzige Handlungsfähige bleibt
	_reset_groups()
	var last: Hero = GameState.active().members[0]
	for hero in GameState.active().members.slice(1):
		hero.unconscious = true
	_expect(nodes._split_group(runner, "", {"who": "each", "keep_able": true}) == "out"
		and GameState.used_groups().size() == 6 and GameState.active().members == [last],
		"jeder einzeln: fünf Bewusstlose gehen, der Handlungsfähige bleibt")
	# Ein Held allein: nicht geteilt; mit Ziel steht die neue Gruppe dort
	_reset_groups()
	for hero in GameState.active().members.slice(1):
		hero.unconscious = true
	_expect(nodes._split_group(runner, "", {"who": "unfit", "move": true, "location": "BINGE4", "x": 5, "y": 6, "dir": 2}) == "out"
		and GameState.groups[GameState.used_groups()[-1]].map == "BINGE4"
		and GameState.groups[GameState.used_groups()[-1]].field == Vector2i(5, 6), "mit Ziel: die neue Gruppe in BINGE4 (5,6)")
	_expect(nodes._split_group(runner, "", {"who": "unfit"}) == "not_split", "niemand mehr abzuspalten: „nicht geteilt“")
	_reset_groups()
	# FN1-3 Fallen-Treppe: jeder Held eine eigene Gruppe, alle auf Feldern der Liste
	_reset_groups()
	await _enter("FINAL1", Vector2i(30, 19))
	await _run("dungeon_namenloser1", "final1.FN1-3-30-20", [])
	await _frames(5)
	var list := [Vector2i(6, 1), Vector2i(18, 3), Vector2i(13, 2), Vector2i(29, 7), Vector2i(6, 7), Vector2i(9, 8),
		Vector2i(13, 8), Vector2i(6, 17), Vector2i(7, 19), Vector2i(17, 17)]
	_expect(GameState.used_groups().size() == 6 and GameState.used_groups().all(func(i: int) -> bool:
			return GameState.groups[i].field in list) and _player().field == GameState.active().field,
		"Fallen-Treppe: sechs Gruppen auf Feldern der Liste")
	# B3-12 Kobold, Unhöflichkeit 1: zwei Hälften auf (18,13) und (11,6)
	_reset_groups()
	await _enter("BINGE3", Vector2i(14, 2))
	runner = _runner("dungeon_binge3", "binge3.B3-5")
	runner.temp["tmp_unhoeflich"] = 1
	EventGroups.effect(runner, "kobold_scatter", ["tmp_unhoeflich"])
	await _frames(5)
	used = GameState.used_groups()
	_expect(used.size() == 2 and GameState.active().field == Vector2i(18, 13) and GameState.active().members.size() == 3
			and GameState.groups[used[-1]].field == Vector2i(11, 6), "Kobold: zwei Hälften auf (18,13) und (11,6)")
	# B5-4 Wasserrad: eine Teilgruppe im vollen Becken (BINGE6B) steht danach auf demselben Feld im leeren (BINGE6A)
	_reset_groups()
	await _enter("BINGE5", Vector2i(10, 4))
	var diver := GameState.split_off(GameState.active().members.slice(3))
	GameState.groups[diver].map = "BINGE6B"
	GameState.groups[diver].field = Vector2i(4, 9)
	EventGroups.effect(runner, "relocate_map_groups", ["BINGE6B", "BINGE6A"])
	_expect(GameState.groups[diver].map == "BINGE6A" and GameState.groups[diver].field == Vector2i(4, 9)
			and GameState.active().map == "BINGE5", "Wasserrad: Teilgruppe von BINGE6B nach BINGE6A, gleiches Feld")
	# Grube B4-10: ohne Seil misslungen liegt der Springer als eigene Gruppe in der Grube, gelungen landet er drüben
	_reset_groups()
	await _enter("BINGE4", Vector2i(10, 14))
	var jumper: Hero = GameState.active().members[2]
	EventGroups.effect(runner, "pit_fall", [], jumper)
	_expect(EventGroups.query(runner, "group_on_field", [11, 14]) and runner.text_of({"text": "{pit_hero}"}) == jumper.character_name,
		"Grube: der Springer liegt als eigene Gruppe in (11,14), {pit_hero}")
	_reset_groups()
	EventGroups.effect(runner, "pit_cross", ["hero"], jumper)
	EventGroups.effect(runner, "pit_cross", ["party"])
	await _frames(3)
	_expect(GameState.groups[jumper.group - 1].field == Vector2i(12, 14) and _player().field == Vector2i(12, 14),
		"Grube: Springer allein drüben auf (12,14), angeseilt folgt die Gruppe")
	_expect(not EventGroups.query(runner, "available_heroes_without_npc_at_least", [6])
		and EventGroups.query(runner, "available_heroes_without_npc_at_least", [5]), "verfügbare Helden ohne NPC (5 von 6)")
	_reset_groups()
	await _enter("BINGE3", Vector2i(18, 13))
	used = [GameState.active_group, GameState.split_off(GameState.active().members.slice(3))]
	# Vereinen nach dem Ereignis (B4-10 Grube): die Gruppe auf dem Ereignisfeld kommt dazu
	GameState.groups[used[-1]].field = Vector2i(19, 13)
	EventGroups.new()._join_groups(runner, "", {"field": true, "x": 19, "y": 13})
	_expect(GameState.used_groups().size() == 1 and GameState.active().members.size() == 6, "vereint mit der Gruppe vom Ereignisfeld")


## Lager in der Stadt aus den Stadt-Optionen (G5.7): Lagerbildschirm, Spielstand im Lager, abbrechen → dasselbe Feld
func _check_camp() -> void:
	_reset_groups()
	await _enter("KVIRASIM", Vector2i(-1, -1))
	var field := _player().field
	(SceneRouter.current.get_node("LocationMenu") as LocationMenu)._camp()
	await _frames(5)
	var camp := SceneRouter.current as CampMode
	_expect(camp != null and camp.kind == CampMode.Kind.TOWN and GameState.active().building == CampMode.TOWN_CAMP_BUILDING,
		"Lager aufgeschlagen: Stadtlager, Gebäudecode 9")
	SaveSerializer.apply(SaveSerializer.capture())
	SaveSerializer.enter_world()
	await _frames(5)
	camp = SceneRouter.current as CampMode
	_expect(camp != null and camp.kind == CampMode.Kind.TOWN, "nach dem Laden wieder im Stadtlager")
	camp.leave_camp()
	await _frames(5)
	_expect(SceneRouter.current is ExplorationMode and _player().field == field and GameState.active().building == 0,
		"Lager abgebrochen: wieder auf %s" % field)


## Alle Helden wieder in die aktive Gruppe
## Stadtgarde in Lowangen (alle Aufrufer von Kerker und Flucht liegen dort): Flucht, Kerker, Freilassung
func _check_guard() -> void:
	_reset_groups()
	for map_name in ["LOWANGEN", "KVIRASIM", "TIEFHUS", "TJOLMAR"]:
		await _enter(map_name, Vector2i(-1, -1))
		print("       %s: Zelle %s begehbar %s, vor dem Kerker %s" % [map_name, CityGuard.CELL,
			_map().walkable(CityGuard.CELL.x, CityGuard.CELL.y), _map().walkable(CityGuard.RELEASE_FIELD.x,
			CityGuard.RELEASE_FIELD.y)])
	await _enter("LOWANGEN", CityGuard.RELEASE_FIELD)
	var start := GameState.active().field
	var dice := GameState.rules.dice
	_auto_close(true)
	# Modus 1: alle entkommen, jeder allein an einem eigenen Versteck bis 8 Schritte weit
	var outcome: int = await CityGuard.escape(1)
	var used := GameState.used_groups()
	var hidden := used.all(func(i: int) -> bool:
		var field := GameState.groups[i].field
		return GameState.groups[i].members.size() == 1 and _map().walkable(field.x, field.y) \
			and absi(field.x - start.x) + absi(field.y - start.y) <= CityGuard.HIDE_STEPS)
	_expect(used.size() == 6 and hidden and outcome == 2 and _player().field == GameState.active().field,
		"Flucht Modus 1: sechs Einzelgruppen, versteckt um %s (%s)" % [start, used.map(func(i: int) -> Vector2i:
			return GameState.groups[i].field)])
	_reset_groups()
	_player().place(start, 0)
	# Modus 2: W5 = 3 → der zweite und dritte Held entkommen, die übrigen vier sitzen 2 Tage
	var first := GameState.active().members[0]
	var second := GameState.active().members[1]
	var third := GameState.active().members[2]
	var one_too_few := Settings.rules.guard_escape_one_too_few
	Settings.rules.guard_escape_one_too_few = true   # A110 DSA2
	dice.forced.assign([1, 3])
	outcome = await CityGuard.escape(2)
	dice.forced.clear()
	var jailed := GameState.active().members
	_expect(GameState.used_groups().size() == 3 and jailed.size() == 4 and first in jailed and not second in jailed
		and jailed.all(func(hero: Hero) -> bool: return hero.jail_days == 2) and GameState.active().field == CityGuard.CELL
		and outcome == 1, "Flucht Modus 2: zwei entkommen, vier im Kerker auf (13,28)")
	var jail_group := GameState.active_group
	# Das Original spaltet vom letzten an ab: der dritte bekommt die erste freie Gruppe
	_expect(CityGuard.after_event() == third.group - 1, "danach übernimmt die erste freie Gruppe")
	# Kein Hunger in Haft
	var hunger := first.hunger
	World.clock.advance(3 * Clock.HOUR_SECONDS)
	_expect(first.hunger == hunger, "im Kerker kein Hunger")
	# Zwei Mitternächte: frei, vor dem Kerker, Blick nach Osten
	var released := []
	var on_message := func(text: String) -> void: released.append(text)
	EventBus.message.connect(on_message)
	GameState.switch_group(second.group - 1)
	World.clock.advance(2 * Clock.DAY_SECONDS)
	EventBus.message.disconnect(on_message)
	var group := GameState.groups[jail_group]
	_expect(first.jail_days == 0 and group.field == CityGuard.RELEASE_FIELD and group.facing == CityGuard.RELEASE_FACING
		and released.has(CityGuard.released_text()), "nach zwei Tagen frei vor dem Kerker, GL411")
	GameState.switch_group(jail_group)
	_reset_groups()
	_player().place(start, 0)
	# A110 modern: W5 = 3 → drei entkommen (zweiter bis vierter Held), drei sitzen
	Settings.rules.guard_escape_one_too_few = false
	dice.forced.assign([1, 3])
	await CityGuard.escape(2)
	dice.forced.clear()
	_expect(GameState.used_groups().size() == 4 and GameState.active().members.size() == 3,
		"Flucht Modus 2, A110 modern: drei entkommen, drei im Kerker")
	Settings.rules.guard_escape_one_too_few = one_too_few
	for hero: Hero in GameState.active().members:
		hero.jail_days = 0
	GameState.world.jail_switch_pending = false
	_reset_groups()
	_player().place(start, 0)
	# Modus 0, alle gefasst (W10 = 9): der Aufrufer entscheidet; Kerker 1 Tag, niemand frei → bis 8 Uhr warten
	dice.forced.assign([9])
	outcome = await CityGuard.escape(0)
	dice.forced.clear()
	# Im Ereignis merkt der Lauf den Ausgang (`guard_escape`), die Engine-Abfrage liest ihn dort (G18.4)
	var runner := EventRunner.new(null, "")
	runner.values["guard_escape"] = outcome
	_expect(outcome == 0 and EventEngine.query(runner, {"kind": "engine", "name": "escape_caught"})
		and not EventEngine.query(null, {"kind": "engine", "name": "escape_caught"}),
		"Flucht Modus 0, W10 = 9: alle gefasst, escape_caught")
	var day := World.clock.elapsed_days
	for hero in GameState.active().members:
		hero.set_slot(Hero.BACKPACK_SLOTS[15], Database.item(45))
	var ones: Array[int] = []
	ones.resize(GameState.active().members.size() * Hero.BACKPACK_SLOTS.size())
	ones.fill(1)
	dice.forced.assign(ones)
	await CityGuard.jail(1)
	dice.forced.clear()
	var taken := GameState.active().members.all(func(hero: Hero) -> bool: return hero.item_at(Hero.BACKPACK_SLOTS[15]) == null)
	_expect(taken, "Kerker: Proviant konfisziert (W100 ≤ 20)")
	_expect(CityGuard.after_event() == GameState.active_group and World.clock.elapsed_days == day + 1
		and World.clock.time_seconds == JailSystem.RELEASE_HOUR * Clock.HOUR_SECONDS and GameState.active().field == CityGuard.RELEASE_FIELD
		and _player().field == CityGuard.RELEASE_FIELD, "alle in Haft: Warten bis 8 Uhr, dann frei")
	_auto_close(false)


## Meldungen von `Ui` (Flucht, Kerker) selbst schließen, solange `on`
var _closing := false


func _auto_close(on: bool) -> void:
	_closing = on
	while _closing:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupList and child.waiting:
				child.chosen.emit(-1)


func _reset_groups() -> void:
	for i in GameState.used_groups():
		if i != GameState.active_group:
			for hero in GameState.groups[i].members.duplicate():
				GameState.add_hero(hero, GameState.active_group)
	for hero in GameState.all_heroes():
		hero.unconscious = false
		hero.event_states.erase(EventGroups.HOOK_HOLDER)


func _enter(map_name: String, field: Vector2i) -> void:
	SceneRouter.change_mode(&"exploration", {"map": map_name, "field": field, "facing": 0})
	await _frames(5)


func _runner(file: String, event_id: String) -> EventRunner:
	var heroes := GameState.active_heroes()
	var runner := EventRunner.new(load("res://data/dsa/events/%s.devt" % file), event_id, heroes[0])
	runner.ui = ScriptedEventUi.new()
	return runner


func _run(file: String, event_id: String, answers: Array) -> void:
	var runner := _runner(file, event_id)
	(runner.ui as ScriptedEventUi).answers = answers
	await runner.run()
	_last_notes = [runner.get("notes"), (runner.ui as ScriptedEventUi).texts]


func _store() -> void:
	SceneRouter.current.store_state()


func _map() -> MapLoader:
	return SceneRouter.current.get_node("Screen/View3D/Map")


func _player() -> Player:
	return SceneRouter.current.get_node("Screen/View3D/Player")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print("%-6s %s" % ["ok" if ok else "FEHLER", caption])
	if not ok:
		_errors += 1
