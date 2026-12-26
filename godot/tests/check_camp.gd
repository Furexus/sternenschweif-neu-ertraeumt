extends Node
## Prüfung des Lagers (G10.7, `GameState.rules.camp`, `CampMode`): Vorfallchance mit und ohne Wache,
## Travia-Schutz, Lagergefechte je Landschaft, Schlafstunden, Erschöpfung, Vorräte mit Efferd und Firun,
## Kräuter, Essen beim Lagerbeginn; ein Lagerablauf mit vorgegebenen Antworten (Wache einteilen, schlafen,
## danach geht die Reise weiter; erschöpft bleibt die Gruppe im Lager), sichtbarer Ablauf der Zeit und eine von
## einem Kampf unterbrochene Nacht; das Wecken durch die Wache (CAMP 45–48, vorgegeben mit `campnight`), schlafende
## Helden als Nachzügler im Lagergefecht und das Lagerprotokoll (nach user://test_logs/camp.log). Ohne `--headless` zusätzlich ein Bild des
## Lagers nach `screens/camp.png`. Exitcode 0 = in Ordnung.
##
##     Godot --headless --path godot res://tests/CheckCamp.tscn

const HEROES := "res://assets/nlt/characters/pre-made/heroes/"
const PROVISIONS := 45
const TEST_LOG := "user://test_logs/camp.log"

var _errors := 0


## Antwortet der Reihe nach mit `answers` (dann −1), bestätigt alles, merkt sich die Texte
class ScriptedUi extends Dialogs:
	var answers: Array[int] = []
	var texts: PackedStringArray = []
	## Gesperrte Einträge und Tooltips der letzten Auswahl
	var last_disabled: Array = []
	var last_tooltips := {}

	func choose(title: String, _options: Array, disabled: Array = [], tooltips: Dictionary = {}) -> int:
		texts.append(title)
		last_disabled = disabled
		last_tooltips = tooltips
		return answers.pop_front() if not answers.is_empty() else -1

	func message(text: String, _timeout := 0.0) -> void:
		texts.append(text)

	func confirm(text: String) -> bool:
		texts.append(text)
		return true

	func number(text: String, minimum: int, _maximum: int) -> int:
		texts.append(text)
		return answers.pop_front() if not answers.is_empty() else minimum


## Fenster der Lager-Ereignisse: Antworten der Reihe nach (sonst die erste), Texte merken
class ScriptedEventUi extends EventUi:
	var answers: Array[int] = []
	var texts: PackedStringArray = []

	func show_text(_title: String, text: String, _image: Dictionary, options: Array, _cancelable: bool) -> int:
		texts.append(text)
		if options.is_empty():
			return -1
		return clampi(answers.pop_front() if not answers.is_empty() else 0, 0, options.size() - 1)


func _ready() -> void:
	var rules := GameState.rules.camp
	var dice := GameState.rules.dice
	CampMode.night_ms_per_hour = 0
	CampLog.restart(TEST_LOG)
	GameState.world.clear()
	GameState.world.weather_index = 0
	GameState.world.weather_level = 0
	print("Regeln")
	dice.forced.assign([25, 26, 15, 16])
	_expect("Vorfall ohne Wache bei 25/26, mit Wache bei 15/16", [rules.incident(false), rules.incident(false),
		rules.incident(true), rules.incident(true)], [true, false, true, false])
	World.timers.start_timer(TempleDSA2.NIGHT_PROTECTION, Clock.ticks(Clock.DAY_SECONDS))
	dice.forced.assign([1])
	_expect("Travia-Schutz: kein Vorfall", rules.incident(false), false)
	dice.forced.clear()
	GameState.world.timers.clear()
	await _check_camp_music(rules, dice)
	dice.forced.assign([1, 5, 3])
	_expect("Lagergefechte Steppe W5 = 1, Wald 5, Gebirge 3, Wasser", [rules.camp_battle(TravelRoute.Landscape.STEPPE),
		rules.camp_battle(TravelRoute.Landscape.FOREST), rules.camp_battle(TravelRoute.Landscape.MOUNTAINS),
		rules.camp_battle(TravelRoute.Landscape.WATER_BOAT)], [7, 14, 33, -1])
	_expect("Schlafstunden ab 22 und ab 3 Uhr", [rules.sleep_hours(22), rules.sleep_hours(3)], [10, 5])
	dice.forced.assign([1, 6, 8, 5])
	_expect("Gegnerzahl n − W(n)·k: Kampf 7 (6, 6/7) W6 = 1 und 6, Kampf 6 (8, 4/5) W8 = 8, Kampf 39 (5, 5/6) W5 = 5",
		[rules.camp_battle_enemies(7), rules.camp_battle_enemies(7), rules.camp_battle_enemies(6),
		rules.camp_battle_enemies(39), rules.camp_battle_enemies(99)], [6, 1, 2, 1, 0])
	dice.forced.clear()
	_expect("Kräutersuche höchstens bis 8 Uhr − 5 Stunden (1–6): 20, 14, 3, 1 Uhr",
		[rules.herb_max_hours(20), rules.herb_max_hours(14), rules.herb_max_hours(3), rules.herb_max_hours(1)], [6, 6, 1, 2])
	var heroes := _group()
	_expect("gesunde Gruppe nicht erschöpft", rules.exhausted(heroes), false)
	heroes[0].unconscious = true
	heroes[1].unconscious = true
	_expect("zwei von drei bewusstlos: erschöpft", rules.exhausted(heroes), true)
	print("Vorräte und Kräuter")
	heroes = _group()
	for hero in heroes:
		hero.hunger = 80
		hero.thirst = 80
	World.timers.start_timer(TempleDSA2.WATER_FINDING, Clock.ticks(Clock.DAY_SECONDS))
	World.timers.start_timer(TempleDSA2.HUNTING_LUCK, Clock.ticks(Clock.DAY_SECONDS))
	var provisions := _count(heroes, PROVISIONS)
	var hunter_provisions := _count([heroes[0]], PROVISIONS)
	var text := rules.search_supplies(heroes[0], heroes, 2, TravelRoute.Landscape.FOREST, 0)
	_expect("Efferd und Firun: Durst und Hunger 0, Proviant dazu, Meldung", [heroes[1].thirst, heroes[1].hunger,
		_count(heroes, PROVISIONS) > provisions, text.begins_with(NltTexts.format(NltTexts.text("CAMP", 16), [heroes[0].character_name])),
		heroes[0].camp_supplies_searched], [0, 0, true, true, true])
	_expect("Proviant der Jagd beim Jäger", [_count([heroes[0]], PROVISIONS) > hunter_provisions,
		_count(heroes, PROVISIONS) - provisions == _count([heroes[0]], PROVISIONS) - hunter_provisions, rules.last_handover.get("passed")],
		[true, true, false])
	# Voller Jäger: der Fund geht der Reihe nach an die Gefährten, mit Meldung (PT39)
	var items_rules: ItemsDSA2 = GameState.rules.items
	heroes[0].backpack.clear()
	heroes[0].backpack_counts.clear()
	var stone := Database.item(0)
	while items_rules.give(heroes[0], stone, 1) > 0:
		pass
	var handed: Dictionary = items_rules.give_finder(heroes[0], heroes, Database.item(PROVISIONS), 3)
	_expect("voller Finder: Fund an die Gefährten", [handed.given, handed.passed], [3, true])
	handed = items_rules.give_finder(heroes[1], heroes, Database.item(PROVISIONS), 2)
	_expect("Finder mit Platz behält den Fund", [handed.given, handed.passed], [2, false])
	heroes = _group()
	GameState.world.timers.clear()
	var ones: Array[int] = []
	ones.resize(100)
	ones.fill(1)
	dice.forced.assign(ones)
	var found := rules.search_herbs(heroes[1], 4, 1, TravelRoute.Landscape.FOREST)
	dice.forced.clear()
	_expect("Kräuter: mit lauter Einsen alle zwölf je einmal", [found.size(), found.values().all(func(n: int) -> bool: return n == 1),
		heroes[1].camp_herbs_searched], [12, true, true])
	heroes = _group()
	heroes[0].hunger = 80
	heroes[1].thirst = 80
	var messages: Array[String] = []
	rules.arrival_meal(heroes, messages)
	_expect("Essen beim Lagerbeginn", [heroes[0].hunger < 80, heroes[1].thirst < 80, messages],
		[true, true, [NltTexts.text("CAMP", 109)]])
	await _check_camp_mode()
	await _check_exhausted_morning()
	await _check_time_passing()
	await _check_pending_night()
	await _check_guard_asleep()
	await _check_wake_up()
	await _check_sleeping_heroes()
	await _check_flight()
	await _check_enemy_limit()
	await _check_visitors()
	_check_camp_zones()
	await _check_town_camp()
	await _check_dungeon_camp()
	if DisplayServer.get_name() != "headless":
		await _save_image()
	GameState.world.clear()
	CampMode.night_ms_per_hour = CampMode.NIGHT_MS_PER_HOUR
	CampLog.restart(CampLog.default_path())
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


## Lagerregeln der Kartenszenen (G5.7, `CampZone`, tools/lager_godot.py): Dieb in der Stadt, Kampftabelle im Dungeon,
## Auswahl und Gegnerzahl wie im Original
func _check_camp_zones() -> void:
	print("Lagerregeln der Karten")
	var town := MapLoader.camp_zone_in("KVIRASIM", Vector2i(5, 5))
	var blut2 := MapLoader.camp_zone_in("BLUT2", Vector2i(5, 5))
	if town == null or blut2 == null:
		_fail("Lagerregeln fehlen (tools/lager_godot.py)")
		return
	_expect("Kvirasim: Dieb, 25/15 %", [town.incident, town.chance, town.guarded_chance], [CampZone.Incident.THIEF, 25, 15])
	_expect("Blutzinnen 2: fünf Einträge, zweite Gruppe halbiert", [blut2.incident, blut2.fights.size(),
		blut2.fights[0].groups[0].halved, blut2.fights[0].groups[1].halved], [CampZone.Incident.FIGHT, 5, false, true])
	var dice := GameState.rules.dice
	var binge3 := MapLoader.camp_zone_in("BINGE3", Vector2i(5, 5))
	dice.forced.assign([30])
	_expect("Binge 3, W100 30: Höhlenspinnen und Orks (ab Runde 8)", binge3.pick_groups(dice).map(
		func(g: CampEnemyGroup) -> Array: return [g.monster, g.max_count, g.appear_round]), [[39, 6, 0], [27, 4, 8]])
	var phex := MapLoader.camp_zone_in("PHEXTEMP", Vector2i(5, 5))
	dice.forced.assign([95, 1, 3, 7])
	_expect("Phex-Tempel, W100 95: allgemein W4 1 – Skelette, mit W10 3 weitere, mit W10 7 keine dritte",
		phex.pick_groups(dice).map(func(g: CampEnemyGroup) -> int: return g.monster), [33, 116])
	var binge4 := MapLoader.camp_zone_in("BINGE4", Vector2i(5, 5))
	dice.forced.assign([41])
	_expect("Binge 4, W100 41: kein Kampf", binge4.pick_groups(dice).size(), 0)
	var rules := GameState.rules.camp
	var orcs := blut2.fights[0].groups[0]
	var two_rolls := Settings.rules.camp_dungeon_count_two_rolls
	Settings.rules.camp_dungeon_count_two_rolls = true
	dice.forced.assign([1, 11, 10])
	_expect("Gegnerzahl (A112 Original): erste Gruppe 7 · 10 / (W11 + 9), zweimal gewürfelt; halbierte 3 · 10 / (W10 + 10) / 2",
		[rules.dungeon_fight_count(orcs, true), rules.dungeon_fight_count(blut2.fights[0].groups[1], false)], [3, 0])
	Settings.rules.camp_dungeon_count_two_rolls = false
	dice.forced.assign([1, 11])
	_expect("Gegnerzahl (A112 modern): erste Gruppe mit einem W11, 7 · 10 / (1 + 9)",
		rules.dungeon_fight_count(orcs, true), 7)
	Settings.rules.camp_dungeon_count_two_rolls = two_rolls
	dice.forced.clear()
	for zone in [town, blut2, binge3, phex, binge4]:
		zone.free()


## Lager in der Stadt (Modus 1): Menü, nachts ein Dieb, danach wieder in der Erkundung
func _check_town_camp() -> void:
	print("Lager in der Stadt")
	GameState.fill_demo_group()
	var party := GameState.active()
	party.map = "KVIRASIM"
	party.field = Vector2i(5, 5)
	party.building = CampMode.TOWN_CAMP_BUILDING
	var ui := ScriptedUi.new()
	ui.answers.assign([11])
	Ui.dialogs = ui
	CampMode.night_ms_per_hour = 0
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"kind": CampMode.Kind.TOWN, "new": true})
	add_child(mode)
	for i in 3:
		await get_tree().process_frame
	_expect("Stadtlager: Icons Wachen, Talent, Magie, Schlafen, Lager abbrechen", (mode.get_node("Hud") as Hud).icons(),
		[9, 25, 11, 17, 8])
	var hero: Hero = GameState.active_heroes()[0]
	var slots: Array[String] = []
	slots.assign(Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS)
	var slot := ""
	for slot_name in slots:
		if hero.item_at(slot_name) != null and not hero.item_at(slot_name).personal:
			slot = slot_name
			break
	var item := hero.item_at(slot)
	var count := hero.count_at(slot)
	var clock: Clock = World.clock
	clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var saved_raids := Settings.rules.town_camp_thief_only
	Settings.rules.town_camp_thief_only = true   # wie im Original: der Vorfall ist der Dieb (A50)
	GameState.rules.dice.forced.assign([1, 1, 1, slots.find(slot) + 1])
	await mode.sleep()
	GameState.rules.dice.forced.clear()
	Settings.rules.town_camp_thief_only = saved_raids
	_expect("Dieb: %s fehlt bei %s, Meldung, danach in der Erkundung" % [item.item_name, hero.character_name],
		[hero.item_at(slot) != item or hero.count_at(slot) < count, Array(ui.texts).any(func(t: String) -> bool:
			return t.contains(hero.character_name) and (t.contains("beraubt") or t.contains("Dieb"))), party.building,
			clock.hour()], [true, true, 0, 8])
	Ui.dialogs = Dialogs.new()
	mode.queue_free()
	await get_tree().process_frame
	await _check_town_hours()
	await _check_town_raid()
	await _check_nightmare()


## F165–F168: Stundenfrage im Stadtlager, Erholung nach den gewählten Stunden, keine nach dem Dieb, Praiodan in Schicht 2
func _check_town_hours() -> void:
	print("Schlafstunden im Stadtlager")
	var dice := GameState.rules.dice
	var saved_raids := Settings.rules.town_camp_thief_only
	Settings.rules.town_camp_thief_only = true
	var clock: Clock = World.clock
	var question := NltTexts.format(NltTexts.text("CAMP", CampMode.TEXT_SLEEP_HOURS), [3, 11])
	var gains := []
	GameState.fill_demo_group()
	var members := GameState.active().members.duplicate()   # danach wieder die alte Gruppe
	for case: Array in [[11, false], [5, false], [Ui.CANCELLED, false], [11, true]]:
		var party := GameState.active()
		party.members.assign(_group())
		party.map = "KVIRASIM"
		party.field = Vector2i(5, 5)
		party.building = CampMode.TOWN_CAMP_BUILDING
		var heroes := GameState.active_heroes()
		var ui := ScriptedUi.new()
		ui.answers.assign([case[0]])
		Ui.dialogs = ui
		var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
		mode.configure({"kind": CampMode.Kind.TOWN, "new": true})
		add_child(mode)
		await _frames(3)
		clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
		for hero in heroes:
			hero.max_life = 60
			hero.life = 20
			hero.hunger = 0
			hero.thirst = 0
		dice.forced.assign([1, 1] if case[1] else [100])   # Vorfall in Schicht 1 (Dieb) bzw. keiner
		await mode.sleep()
		dice.forced.clear()
		var gained := 0
		for hero in heroes:
			gained += hero.life - 20
		gains.append(gained)
		_expect("Stadtlager, Antwort %d, Dieb %s: Frage, Uhrzeit" % case,
			[ui.texts.has(question), clock.hour()], [true, 21 if case[0] == Ui.CANCELLED else (21 + int(case[0])) % 24])
		mode.queue_free()
		await _frames(2)
	print("  | LE der Gruppe: elf Stunden +%d, fünf +%d, abgebrochen +%d, Dieb +%d" % gains)
	_expect("Erholung: mehr Stunden, mehr LE; nach Abbruch und Dieb keine", [gains[0] > gains[1], gains[1] > 0, gains[2], gains[3]],
		[true, true, 0, 0])
	Settings.rules.town_camp_thief_only = saved_raids
	Ui.dialogs = Dialogs.new()
	# Praiodan
	var group := _group()
	for i in group.size():
		group[i].max_life = 40
		group[i].life = [20, 18][mini(i, 1)]
	var guest: Hero = group[0].duplicate()
	guest.npc_id = MagicDSA2.PRAIODAN
	guest.max_life = 30
	guest.life = 25
	var heroes_and_guest := group.duplicate()
	heroes_and_guest.append(guest)
	var before: int = group.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	GameState.rules.camp.vampire_feeds(guest, heroes_and_guest)
	var after: int = group.reduce(func(sum: int, hero: Hero) -> int: return sum + hero.life, 0)
	_expect("Praiodan: 5 LE geholt, reihum vom Stärksten", [guest.life, before - after, group[0].life <= 18], [30, 5, true])
	guest.max_life = 500
	GameState.rules.camp.vampire_feeds(guest, heroes_and_guest)
	_expect("Praiodan: lässt jedem 6 LE", group.all(func(hero: Hero) -> bool: return hero.life == 6), true)
	guest.npc_id = 1
	for hero in group:
		hero.life = 20
	GameState.rules.camp.vampire_feeds(guest, heroes_and_guest)
	_expect("andere Gäste nicht", group.all(func(hero: Hero) -> bool: return hero.life == 20), true)
	GameState.active().members.assign(members)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## Überfall auf das Stadtlager (G16.1, A50 modern): sieben Ereignisse der Phase `town_raid` mit Kampfangabe; ein Vorfall
## wird mit W100 ≤ 34 zum Überfall (Einleitung, dann der Kampf – ohne Hauptszene keiner, die Nacht geht weiter); der
## Kampfplan setzt die Gegner auf die Plätze von Kampf 157
## A97 (S-03, S-04): Musizieren im Lager (Bonus, Vorfallchance, einmal je Nacht), Wache nach dem Marsch müder
func _check_camp_music(rules: CampRules, dice: Dice) -> void:
	GameState.fill_demo_group()
	var hero: Hero = GameState.active_heroes()[0]
	hero.add_to_backpack(Database.item(95))
	Ui.dialogs = ScriptedUi.new()
	var world := GameState.world
	var results := []
	for rolls: Array in [[20, 20, 20], [1, 1, 1]]:
		world.set_flag(SkillUse.CAMP_MUSIC_FLAG, 0)
		dice.forced.assign(rolls)
		await SkillUse._camp_music(hero)
		dice.forced.assign([18, 19])
		results.append([world.flag(SkillUse.CAMP_MUSIC_FLAG), SkillUse.camp_music_bonus(), rules.incident(false), rules.incident(false)])
	_expect("Musik im Lager: misslungen ohne Wirkung; besonders gut +1 LE, Vorfall nur bis 18", results,
		[[1, 0, true, true], [3, 1, true, false]])
	dice.forced.clear()
	await SkillUse._camp_music(hero)
	_expect("Musik nur einmal je Nacht", world.flag(SkillUse.CAMP_MUSIC_FLAG), 3)
	world.set_flag(SkillUse.CAMP_MUSIC_FLAG, 0)
	_expect("Wache: Marschtag +2, Eilmarsch +4", [CampDSA2.MARCH_HANDICAPS[CampRules.March.DAY],
		CampDSA2.MARCH_HANDICAPS[CampRules.March.FORCED]], [2, 4])
	Ui.dialogs = Dialogs.new()


func _check_town_raid() -> void:
	print("Überfall im Stadtlager (G16.1)")
	var raids := CampMode.camp_events("town_raid")
	_expect("sieben Überfälle mit Kampfangabe auf Brett 157", [raids.size(), raids.all(func(entry: Array) -> bool:
		return int((entry[1] as EditorFlow).start().get("camp_battle", {}).get("board", 0)) == 157)], [7, true])
	var plan := TownFight.plan(157, [{"monster": 89, "count": 4}, {"monster": 47, "count": 1}])
	_expect("Kampfplan: 4 Bettler und ein Magier auf den Plätzen von Kampf 157, ohne Beute, sieben Heldenplätze",
		[plan.enemies.map(func(enemy: Dictionary) -> int: return int(enemy.monster)), plan.loot, plan.money, plan.heroes.size()],
		[[89, 89, 89, 89, 47], [], 0, 7])
	_expect("Kampfplan: höchstens so viele Gegner wie Plätze", TownFight.plan(157, [{"monster": 71, "count": 99}]).enemies.size(),
		FightSceneBuilder.manifest().fights.filter(func(fight: Dictionary) -> bool: return int(fight.nr) == 157)[0].enemies.size())
	var packed := TownFight.scene(157, [{"monster": 104, "count": 3}], [103], 40)
	var fight_scene: FightScene = packed.instantiate() if packed != null else null
	_expect("Kampfszene der Stadtwache: drei Büttel auf dem Brett, Hellebarde und 40 Heller als Beute",
		[fight_scene.get_node("%Enemies").get_child_count(), fight_scene.loot, fight_scene.money] if fight_scene != null else [],
		[3, [103], 40])
	if fight_scene != null:
		fight_scene.free()
	# Gegner nach der Stufe der Gruppe, weniger Helden – weniger Gegner; Beute und Geld (Söldner)
	var soldiers: EditorFlow = raids.filter(func(entry: Array) -> bool:
		return (entry[1] as EditorFlow).id.ends_with("Soeldner"))[0][1]
	var spec: Dictionary = soldiers.start().camp_battle
	GameState.fill_demo_group()
	var six := GameState.active_heroes()
	var levels := six.map(func(hero: Hero) -> int: return hero.level)
	var kinds := []
	for level: int in [1, 5, 10]:
		for hero in six:
			hero.level = level
		kinds.append(GameState.rules.camp.town_raid_fight(spec, six).groups.map(
			func(group: Dictionary) -> int: return int(group.monster)))
	_expect("Söldner nach Stufe: Krieger Stufe 1, dann 5 und 1, dann 5 und 10", kinds, [[40], [109, 40], [109, 44]])
	for hero in six:
		hero.level = 1
	GameState.rules.dice.forced.assign([3, 1, 1, 1, 1, 150])
	var full: Dictionary = GameState.rules.camp.town_raid_fight(spec, six)
	GameState.rules.dice.forced.assign([3, 1, 1, 1, 1, 150])
	var two: Dictionary = GameState.rules.camp.town_raid_fight(spec, six.slice(0, 2))
	GameState.rules.dice.forced.clear()
	for i in six.size():
		six[i].level = levels[i]
	_expect("3 Söldner anteilig nach Heldenzahl (%d bzw. 2 Helden); Beute (Schwert, Säbel, Wein, Schnaps) und Geld" % six.size(),
		[full.groups[0].count, two.groups[0].count, full.loot, full.money],
		[roundi(3 * minf(six.size(), 6) / 6.0), 1, [1, 3, 91, 92], 150])
	var party := GameState.active()
	party.map = "KVIRASIM"
	party.field = Vector2i(5, 5)
	party.building = CampMode.TOWN_CAMP_BUILDING
	var ui := ScriptedUi.new()
	ui.answers.assign([11])
	Ui.dialogs = ui
	var event_ui := ScriptedEventUi.new()
	Ui.event_ui_override = event_ui
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"kind": CampMode.Kind.TOWN, "new": true})
	add_child(mode)
	for i in 3:
		await get_tree().process_frame
	var clock: Clock = World.clock
	clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var saved := Settings.rules.town_camp_thief_only
	Settings.rules.town_camp_thief_only = false
	# Vorfall (W100 = 1), Schicht 1, Überfall (W100 = 1 ≤ 34), der erste Überfall (Bettler)
	GameState.rules.dice.forced.assign([1, 1, 1, 1])
	await mode.sleep()
	GameState.rules.dice.forced.clear()
	Settings.rules.town_camp_thief_only = saved
	_expect("Überfall: die Einleitung der Bettler, danach geht die Nacht weiter bis 8 Uhr",
		[Array(event_ui.texts).any(func(t: String) -> bool: return t.contains("Bettler")), clock.hour(), party.building],
		[true, 8, 0])
	Ui.event_ui_override = null
	Ui.dialogs = Dialogs.new()
	mode.queue_free()
	await get_tree().process_frame


## Der Nachtalp im Lager in der Wildnis (A121): Ereignis mit Kampfangabe, Brett je Landschaft, Ablauf mit `campnight
## nightmare`, zwei Wochen Ruhe, kein Verlust bei der Flucht
func _check_nightmare() -> void:
	print("Nachtalp im Lager (A121)")
	var events := CampMode.camp_events("nightmare")
	_expect("ein Ereignis der Phase nightmare", events.size(), 1)
	var spec: Dictionary = (events[0][1] as EditorFlow).start().camp_battle
	for landscape: String in TravelRoute.LANDSCAPE_IDS.slice(0, 6):
		var packed := TownFight.scene(int(spec.boards[landscape]), [{"monster": 215, "count": 1}])
		var fight_scene: FightScene = packed.instantiate() if packed != null else null
		_expect("Kampfszene %s: ein Nachtalp" % landscape, fight_scene != null and
			fight_scene.get_node("%Enemies").get_child_count() == 1 and
			(fight_scene.get_node("%Enemies").get_child(0) as FightEnemy).enemy.monster_id == 215, true)
		if fight_scene != null:
			fight_scene.free()
	var camp := GameState.rules.camp
	GameState.rules.dice.forced.assign([12, 13])
	_expect("W100 ≤ 12", [camp.nightmare(), camp.nightmare()], [true, false])
	Settings.rules.no_new_monsters = true
	_expect("mit dem Schalter nie", camp.nightmare(), false)
	Settings.rules.no_new_monsters = false
	GameState.fill_demo_group()
	GameState.active().building = 0
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var event_ui := ScriptedEventUi.new()
	Ui.event_ui_override = event_ui
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"kind": CampMode.Kind.WILD, "new": true})
	add_child(mode)
	for i in 3:
		await get_tree().process_frame
	World.clock.advance(posmod(21 * Clock.HOUR_SECONDS - World.clock.time_seconds, Clock.DAY_SECONDS))
	CampMode.debug_command("nightmare")
	await mode.sleep()
	CampMode.debug_command("random")
	_expect("die Einleitung, zwei Wochen Ruhe, die Nacht geht weiter", [Array(event_ui.texts).any(func(t: String) -> bool:
		return t.contains("Nachtalp")), World.timers.is_running(CampDSA2.NIGHTMARE_TIMER), camp.nightmare(), World.clock.hour()],
		[true, true, false, 8])
	var money := GameState.active().money_heller
	GameState.world.camp_pending_night = {"nightmare": true}
	await mode.after_fight(FightScreen.Result.FLED)
	_expect("Flucht vor dem Nachtalp: kein Verlust", [GameState.active().money_heller,
		ui.texts.has(I18n.t(CampMode.TEXT_FLED_NIGHTMARE))], [money, true])
	GameState.world.camp_pending_night = {}
	World.timers.start_timer(CampDSA2.NIGHTMARE_TIMER, 0)
	Ui.event_ui_override = null
	Ui.dialogs = Dialogs.new()
	mode.queue_free()
	await get_tree().process_frame


## Lager im Dungeon (Modus 2): Lagerkampf nach der Tabelle von Binge 3 als dynamischer Kampf 171 (Gruppen im
## Lagerprotokoll; ohne Erkundung kein Brett), die Nacht ist vorbei, die Gruppe steht wieder im Dungeon
func _check_dungeon_camp() -> void:
	print("Lager im Dungeon")
	var party := GameState.active()
	party.map = "BINGE3"
	party.field = Vector2i(5, 5)
	party.building = CampMode.DUNGEON_CAMP_BUILDING
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"kind": CampMode.Kind.DUNGEON})
	add_child(mode)
	await get_tree().process_frame
	var clock: Clock = World.clock
	clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	GameState.rules.dice.forced.assign([1, 1, 30, 1, 1])
	await mode.sleep()
	GameState.rules.dice.forced.clear()
	for i in 5:
		await get_tree().process_frame
	var log_text := FileAccess.get_file_as_string(CampLog.path)
	_expect("Dungeonlager: Lagerkampf 171 (Höhlenspinnen), Nacht vorbei, wieder im Dungeon", [log_text.contains("Lagerkampf (Kampf 171)")
		and log_text.contains("Monster 39"), party.building, clock.hour() < 8 or clock.hour() >= 21], [true, 0, true])
	mode.queue_free()
	await get_tree().process_frame
	await _check_sealed_camp(party, ui)
	Ui.dialogs = Dialogs.new()


## A97 (CL-1): Claudibus versiegelt das Dungeon-Lager; der Lagerkampf bleibt aus, nach der Nacht ist das Siegel fort
func _check_sealed_camp(party: Party, ui: ScriptedUi) -> void:
	var saved := Settings.rules.no_extra_probes
	Settings.rules.no_extra_probes = false
	var magic := GameState.rules.magic
	var spell := Database.spell_by_number(79)
	var caster: Hero = party.members[0]
	var old_class := caster.hero_class
	caster.hero_class = Hero.HeroClass.MAGE
	var old_max := caster.max_astral
	caster.max_astral = 30
	var old_value := caster.spell_value(spell.spell_name)
	var old_astral := caster.astral_energy
	caster.spells[spell.spell_name] = 10
	caster.astral_energy = 30
	var results := []
	for building: int in [0, CampMode.DUNGEON_CAMP_BUILDING]:
		party.building = building
		GameState.rules.dice.forced.assign([20, 20, 20] if building != 0 else [1, 1, 1])
		results.append(await magic.cast(caster, spell, caster, ui))
		results.append([GameState.world.camp_sealed, caster.astral_energy])
	GameState.rules.dice.forced.assign([1, 1, 1])
	results.append(await magic.cast(caster, spell, caster, ui))
	results.append([GameState.world.camp_sealed, caster.astral_energy])
	_expect("Claudibus: ohne Lager abgebrochen, misslungen 3 AE, gelungen 7 AE und versiegelt", [results[1], results[3], results[5]],
		[[false, 30], [false, 27], [true, 20]])
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"kind": CampMode.Kind.DUNGEON})
	add_child(mode)
	await get_tree().process_frame
	var clock: Clock = World.clock
	clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	ui.texts.clear()
	ui.answers.assign([11])
	mode.guards.fill(null)
	GameState.rules.dice.forced.assign([1, 1, 30, 1, 1])
	await mode.sleep()
	GameState.rules.dice.forced.clear()
	_expect("Versiegeltes Lager: Vorfall bleibt draußen, um 8 Uhr wach, Siegel fort", [ui.texts.has(I18n.t(CampMode.TEXT_SEAL_HOLDS)),
		clock.hour(), party.building, GameState.world.camp_sealed], [true, 8, 0, false])
	caster.spells[spell.spell_name] = old_value
	caster.astral_energy = old_astral
	caster.hero_class = old_class
	caster.max_astral = old_max
	Settings.rules.no_extra_probes = saved
	mode.queue_free()
	await get_tree().process_frame


## Ein Lager um 21 Uhr: erste Wache einteilen, schlafen (kein Vorfall); um 8 Uhr geht die Reise von selbst weiter
##, mit neuer Abendfrage
func _check_camp_mode() -> void:
	print("Lagerablauf")
	GameState.fill_demo_group()
	var clock: Clock = World.clock
	clock.advance(posmod(21 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	CampMode.plan.clear()
	InputManager.set_base_context(InputManager.Context.CAMP)
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	mode.configure({"new": true})
	add_child(mode)
	for i in 3:
		await get_tree().process_frame
	var hud: Hud = mode.get_node("Hud")
	_expect("Icons nachts: Handlungen, Talent, Magie, Disk, Gruppe, Schlafen, alte Einstellungen (ohne Weiterreisen)",
		hud.icons(), [69, 25, 11, 40, 51, 17, 71])
	await mode._on_icon(69)
	_expect("Icon Handlungen: Wachen, Vorräte, Kräuter, Plan löschen, Zurück", hud.icons(), [9, 16, 20, 70, 8])
	# Wachen: Abbruch in Schicht 1 beendet die Einteilung, Schicht 2 wird nicht mehr gefragt
	ui.answers.assign([-1, 0])
	await mode._on_icon(9)
	_expect("Abbruch in Schicht 1: keine Wache, keine weitere Frage", [mode.guards, ui.answers.size()], [[null, null, null], 1])
	# Wachen: Schicht 1 Held 1, Abbruch in Schicht 2; danach wieder das Lagermenü
	ui.answers.assign([0, -1])
	await mode._on_icon(9)
	var guard: Hero = GameState.active_heroes()[0]
	_expect("nach den Wachen wieder das Lagermenü", hud.icons()[0], 69)
	ui.answers.assign([4])
	await mode.menu()
	_expect("Liste „Lager-Optionen“ wie die Icons, Gruppe: Gruppen-Optionen", ui.texts.has(NltTexts.text("CAMP", 36)), true)
	# Gruppen-Optionen: aufteilen (der erste Held geht), dann vereinen (Punkt 3 von Teilen, Nächste, Vereinen, Zurück)
	var count := GameState.active().members.size()
	ui.answers.assign([0, 0, -1, -1])
	await mode.group_choices()
	var split := GameState.used_groups()
	_expect("Lager: aufgeteilt, die neue Gruppe lagert am selben Ort", [split.size(), GameState.active().members.size(),
		GameState.groups[split[-1]].building, GroupChoices.groups_here().size()], [2, count - 1, CampMode.CAMP_BUILDING, 1])
	ui.answers.assign([2, -1])
	await mode.group_choices()
	_expect("Lager: vereint", [GameState.used_groups().size(), GameState.active().members.size()], [1, count])
	# Magie anwenden: Nicht-Zauberkundige gesperrt mit Grund (Playtest 21.12.2026)
	ui.answers.assign([-1])
	await mode.spell_action()
	var lagered := GameState.active_heroes()
	var not_casters: Array = []
	for i in lagered.size():
		if not lagered[i].is_spellcaster():
			not_casters.append(i)
	_expect("Lager, Magie: Nicht-Zauberkundige gesperrt mit Grund", [ui.last_disabled,
		str(ui.last_tooltips.get(not_casters[0] if not not_casters.is_empty() else -1, "")).ends_with("ist der Magie nicht mächtig.")],
		[not_casters, true])
	GameState.active().travel = TravelPosition.new()
	GameState.active().travel.evening_asked = true
	GameState.rules.dice.forced.assign([100, 1, 1, 1])
	await mode._on_icon(17)
	GameState.rules.dice.forced.clear()
	InputManager.set_base_context(InputManager.Context.EXPLORATION)
	_expect("Lager: Wache eingeteilt, geschlafen bis 8 Uhr, danach von selbst weitergereist, Abendfrage neu",
		[CampMode.plan.get("guards", [])[0] if CampMode.plan.has("guards") else "", clock.hour(),
		GameState.active().building, guard.guard_shifts, GameState.world.camp_pending_night,
		GameState.active().travel.evening_asked], [guard.character_name, 8, 0, 0, {}, false])
	GameState.active().travel = null
	_expect("Rückfrage beim Schlafen gezeigt", ui.texts.has(NltTexts.text("CAMP", 27).replace("@", " ")), true)
	mode.queue_free()
	Ui.dialogs = Dialogs.new()
	await get_tree().process_frame


## Erschöpft am Morgen: CAMP 112, die Gruppe bleibt im Lager
func _check_exhausted_morning() -> void:
	print("Erschöpft nach dem Schlafen")
	GameState.fill_demo_group()
	var heroes := GameState.active_heroes()
	for hero in heroes.slice(1):
		hero.unconscious = true
	var clock: Clock = World.clock
	clock.advance(posmod(22 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var mode := CampMode.new()
	mode._bob = BobPlayer.new()
	mode._view = Control.new()
	GameState.active().building = CampMode.CAMP_BUILDING
	World.timers.start_timer(TempleDSA2.NIGHT_PROTECTION, Clock.ticks(Clock.DAY_SECONDS))
	await mode.sleep()
	GameState.world.timers.clear()
	_expect("erschöpft: CAMP 112, im Lager geblieben", [ui.texts[-1], GameState.active().building],
		[NltTexts.text("CAMP", 112), CampMode.CAMP_BUILDING])
	mode._bob.free()
	mode._view.free()
	mode.free()
	Ui.dialogs = Dialogs.new()
	GameState.active().building = 0
	for hero in heroes:
		hero.unconscious = false


## Die Zeit läuft beim Schlafen sichtbar ab: über mehrere Bilder, genau bis zum Ziel
func _check_time_passing() -> void:
	print("Sichtbarer Ablauf der Nacht")
	CampMode.night_ms_per_hour = 50
	Ui.dialogs = ScriptedUi.new()
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	add_child(mode)
	await get_tree().process_frame
	var clock: Clock = World.clock
	var target := clock.now() + 2 * Clock.HOUR_SECONDS
	var frames := Engine.get_process_frames()
	await mode._pass_to(target)
	_expect("zwei Stunden über mehrere Bilder, endet genau am Ziel", [Engine.get_process_frames() - frames > 2,
		clock.now()], [true, target])
	# Tempo aus den Optionen: dieselben Stunden dreimal so schnell
	CampMode.night_ms_per_hour = 300
	var taken: Array[int] = []
	for speed: float in [1.0, 3.0]:
		Settings.sleep_speed = speed
		var from := Time.get_ticks_msec()
		await mode._pass_to(clock.now() + 3 * Clock.HOUR_SECONDS)
		taken.append(Time.get_ticks_msec() - from)
	_expect("Tempo beim Schlafen: Faktor 3 (%d ms statt %d ms)" % [taken[1], taken[0]], taken[1] < taken[0] * 0.6, true)
	CampMode.night_ms_per_hour = 0
	Ui.dialogs = Dialogs.new()
	mode.queue_free()
	GameState.active().building = 0
	await get_tree().process_frame


## Die Wache schläft ein: CAMP 44, der Vorfall der Schicht bleibt (jetzt ohne Wache: etwas schnüffelt
## am Gepäck, CAMP 113), danach wird bis 8 Uhr durchgeschlafen und regeneriert
func _check_guard_asleep() -> void:
	print("Wache schläft ein")
	GameState.fill_demo_group()
	var heroes := GameState.active_heroes()
	for hero in heroes:
		hero.life = maxi(1, hero.max_life - 10)
	var clock: Clock = World.clock
	clock.advance(posmod(22 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var mode := CampMode.new()
	mode.guards = [heroes[0], null, null]
	heroes[0].guard_shifts = 1
	var lives := heroes.map(func(hero: Hero) -> int: return hero.life)
	# Vorfall (W100 = 1), in Schicht 1 (W3 = 1), Wache besteht die KK-Probe nicht (W20 = 20), kein Kampf (W100 = 100)
	GameState.rules.dice.set_seed(4)   # die Regeneration der anderen nicht dem Zufall überlassen
	GameState.rules.dice.forced.assign([1, 1, 20, 100])
	mode._bob = BobPlayer.new()
	mode._view = Control.new()
	await mode.sleep()
	GameState.rules.dice.forced.clear()
	var guard_asleep := NltTexts.format(NltTexts.text("CAMP", 44), [heroes[0].character_name])
	var sniffing := Array(ui.texts).any(func(text: String) -> bool: return text.begins_with(NltTexts.text("CAMP", 113).split("%")[0]))
	var healed := heroes.slice(1).any(func(hero: Hero) -> bool: return hero.life > lives[heroes.find(hero)])
	_expect("Wache eingeschlafen: CAMP 44, Vorfall ohne Wache (CAMP 113), 8 Uhr, die anderen regenerieren",
		[ui.texts.has(guard_asleep), sniffing, clock.hour(), healed, GameState.world.camp_pending_night],
		[true, true, 8, true, {}])
	mode._bob.free()
	mode._view.free()
	mode.free()
	Ui.dialogs = Dialogs.new()


## Wecken: mit W100 ≥ 71; mit `campnight wake` weckt die Wache alle (CAMP 45/46, 47 der zuletzt
## Geweckte, 48 die Wache), danach „nichts Gefährliches“ (CAMP 49); alles steht im Lagerprotokoll
func _check_wake_up() -> void:
	print("Wecken")
	GameState.fill_demo_group()
	var heroes := GameState.active_heroes()
	GameState.rules.dice.forced.assign([70, 71])
	var few: bool = Settings.rules.camp_guard_wakes_few
	Settings.rules.camp_guard_wakes_few = true
	_expect("geweckt bei W100 = 70 / 71", [GameState.rules.camp.wakes_up(heroes[1]), GameState.rules.camp.wakes_up(heroes[1])],
		[false, true])
	# A70 modern: die Wache weckt jeden marschfähigen Helden, ohne Wurf
	Settings.rules.camp_guard_wakes_few = false
	GameState.rules.dice.forced.assign([1])
	_expect("A70 modern: geweckt ohne Wurf", GameState.rules.camp.wakes_up(heroes[1]), true)
	GameState.rules.dice.forced.clear()
	Settings.rules.camp_guard_wakes_few = true
	var clock: Clock = World.clock
	clock.advance(posmod(22 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var mode := CampMode.new()
	mode._bob = BobPlayer.new()
	mode._view = Control.new()
	mode.guards = [heroes[0], null, null]
	heroes[0].guard_shifts = 1
	_expect("campnight wake", CampMode.debug_command("wake"), "Lagernächte: " + CampMode.DEBUG_NIGHTS["wake"])
	CampLog.begin("Prüfung Wecken")
	await mode.sleep()
	CampMode.debug_command("random")
	var others: Array = heroes.slice(1).map(func(hero: Hero) -> String: return hero.character_name)
	var wakes := NltTexts.format(NltTexts.text("CAMP", 45), [heroes[0].character_name]) + NltTexts.text("CAMP", 46).join(others)
	_expect("CAMP 45/46, 47, 48, dann CAMP 49", [ui.texts.has(wakes),
		ui.texts.has(NltTexts.format(NltTexts.text("CAMP", 47), [others[-1]])),
		ui.texts.has(NltTexts.format(NltTexts.text("CAMP", 48), [heroes[0].character_name])),
		Array(ui.texts).any(func(text: String) -> bool: return text.begins_with(NltTexts.text("CAMP", 49).left(20)))],
		[true, true, true, true])
	var log_text := FileAccess.get_file_as_string(TEST_LOG)
	_expect("Protokoll: Zustand vor dem Schlafen und beim Verlassen, Entscheidungen mit Chance und Wurf",
		["--- Vor dem Schlafen ---" in log_text, "--- Beim Verlassen ---" in log_text, "geweckt (campnight wake)" in log_text,
		"Chance 69 %" in log_text, "Würfe: W100 = " in log_text, CampLog.is_active()], [true, true, true, true, true, false])
	mode._bob.free()
	mode._view.free()
	mode.free()
	Ui.dialogs = Dialogs.new()
	GameState.active().building = 0
	Settings.rules.camp_guard_wakes_few = few


## Schlafende Helden im Lagergefecht: erst in Runde 2 auf dem Brett, dann noch schlafend
func _check_sleeping_heroes() -> void:
	var path := SceneRouter.fight_scene(13)
	if path.is_empty():
		print("Kampf 13 fehlt (tools/kampf_godot.py), Nachzügler ungeprüft")
		return
	GameState.fill_demo_group()
	var sleeper: Hero = GameState.active_heroes()[1]
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(path), "enemy_limit": 4, "sleeping_heroes": [sleeper]})
	add_child(screen)
	await get_tree().process_frame
	var slot: FightHeroSlot = screen._hero_slots().filter(func(s: FightHeroSlot) -> bool: return s.hero == sleeper)[0]
	var before := [slot.visible, slot.appear_round, slot.has_status(&"asleep")]
	screen._start_round(2)
	_expect("Schlafender Held: Runde 1 nicht auf dem Brett, Runde 2 da und noch schlafend",
		[before, slot.visible, slot.appear_round, slot.has_status(&"asleep")], [[false, 1, true], true, 0, true])
	screen.queue_free()
	await get_tree().process_frame
	# Ohne Wache schlafen alle: Das Lagergefecht ist damit nicht verloren (vorher sofort Niederlage, gefunden vom Bot)
	var everyone: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	everyone.configure({"fight": load(path), "enemy_limit": 4, "sleeping_heroes": GameState.active_heroes()})
	add_child(everyone)
	await get_tree().process_frame
	_expect("Alle schlafen: der Kampf ist nicht zu Ende", [everyone.mode == FightScreen.Mode.FINISHED,
		everyone._check_end()], [false, false])
	everyone.queue_free()
	await get_tree().process_frame


## Nach einem Lagergefecht: Die Nacht geht beim Wiedereintritt bis zum Aufwachen weiter
func _check_pending_night() -> void:
	print("Unterbrochene Nacht")
	var clock: Clock = World.clock
	var wake := clock.now() + 3 * Clock.HOUR_SECONDS
	GameState.world.camp_pending_night = {"wake": wake, "entered": 3}
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	add_child(mode)
	for i in 5:
		await get_tree().process_frame
	_expect("Nacht zu Ende geschlafen, Reise geht weiter", [clock.now(), GameState.world.camp_pending_night,
		GameState.active().building], [wake, {}, 0])
	mode.queue_free()
	Ui.dialogs = Dialogs.new()
	GameState.active().building = 0
	await get_tree().process_frame


## Nach dem Lagergefecht: geflohen (CAMP 114, 115, 117; Proviant weg, ein Kraut weg, 1 % des Gelds, eine
## Stunde), verloren (Spielende, kein Menü)
func _check_flight() -> void:
	print("Flucht und Niederlage im Lager")
	var party := GameState.active()
	party.members.assign(_group())
	party.members[2].add_to_backpack(Database.item(61), 2)
	party.money_heller = 1000
	var clock: Clock = World.clock
	var wake := clock.now() + 5 * Clock.HOUR_SECONDS
	GameState.world.camp_pending_night = {"wake": wake, "entered": 3, "fight": 7}
	SceneRouter.last_fight_result = FightScreen.Result.FLED
	var ui := ScriptedUi.new()
	Ui.dialogs = ui
	GameState.rules.dice.forced.assign([61, 60, 60, 60])   # ein Wirselkraut, danach nichts Vorhandenes
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	add_child(mode)
	for i in 5:
		await get_tree().process_frame
	GameState.rules.dice.forced.clear()
	var heroes: Array[Hero] = []
	heroes.assign(party.members)
	_expect("Flucht: CAMP 114, 115, 117; Proviant weg, ein Wirselkraut weg, 990 Heller; Nacht zu Ende",
		[Array(ui.texts.slice(0, 3)), _count(heroes, PROVISIONS), _count(heroes, 61), party.money_heller,
		clock.now() == wake, GameState.world.camp_pending_night],
		[[NltTexts.text("CAMP", 114), NltTexts.text("CAMP", 115), NltTexts.text("CAMP", 117)], 0, 1, 990, true, {}])
	mode.queue_free()
	await get_tree().process_frame
	GameState.world.camp_pending_night = {"wake": clock.now() + Clock.HOUR_SECONDS, "entered": 3, "fight": 7}
	SceneRouter.last_fight_result = FightScreen.Result.DEFEAT
	ui = ScriptedUi.new()
	Ui.dialogs = ui
	mode = load("res://camp/CampMode.tscn").instantiate()
	add_child(mode)
	var reasons := []
	var record := func(reason: int) -> void: reasons.append(reason)
	EventBus.game_over.connect(record)
	for i in 5:
		await get_tree().process_frame
	EventBus.game_over.disconnect(record)
	# G13.2: kein Hinweistext mehr, das Spielende meldet `EventBus.game_over` (Bild DEATH, `GameOver`)
	_expect("Niederlage: Reisezustand 1, Spielende gemeldet, kein Menü", [TravelPlaces.is_game_over(), Array(ui.texts), reasons],
		[true, [], [1]])
	mode.queue_free()
	Ui.dialogs = Dialogs.new()
	GameState.world.clear()
	GameState.fill_demo_group()
	GameState.active().building = 0
	await get_tree().process_frame


## Nächtliche Besucher (`reise_lager.devt`): Auswahl nach Lagerabschnitt, Uhrzeit und Wache; der Streuner
## isst mit, beschreibt die Wege und stiehlt am Morgen ein Viertel des Gelds (höchstens 20 D)
func _check_visitors() -> void:
	print("Nächtliche Besucher")
	GameState.world.clear()
	GameState.fill_demo_group()
	var party := GameState.active()
	party.members[0].add_to_backpack(Database.item(PROVISIONS), 2)
	party.money_heller = 4000
	party.travel = TravelPosition.new()
	party.travel.section = 140
	var clock: Clock = World.clock
	clock.advance(posmod(23 * Clock.HOUR_SECONDS - clock.time_seconds, Clock.DAY_SECONDS))
	var mode := CampMode.new()
	_expect("Lagerabschnitt 140 nachts: der Streuner; Abschnitt 10: keiner; mit Wache und W100 = 70: keiner",
		[(mode._visitor(false)[1] as EditorFlow).id, _visitor_at(mode, 10), _visitor_forced(mode, 70)],
		["lager.Streuner", "", ""])
	var ui := ScriptedEventUi.new()
	ui.answers.assign([0, 0])   # Platz anbieten, Essen suchen
	Ui.event_ui_override = ui
	var food := _count(GameState.active_heroes(), PROVISIONS)
	await mode._night_event(null)
	var world_map := WorldMap.shared()
	_expect("Streuner: Merker, Proviant gegessen, Ausgang −3, Abschnitte 140 und 135 bekannt, Richtung 6 an 35",
		[GameState.world.flag(&"reise_camp_vagabond_visited"), _count(GameState.active_heroes(), PROVISIONS),
		GameState.world.flag(&"camp_visitor_outcome"), world_map.is_known(world_map.route(140)),
		world_map.is_known(world_map.route(135)), world_map.known_directions(35) & (1 << 6) != 0],
		[1, food - 1, -3, true, true, true])
	_expect("ein zweites Mal kommt er nicht", mode._visitor(false), [])
	for entry: Array in CampMode.camp_events("morning"):
		await mode._run_event(entry[0], (entry[1] as EditorFlow).id)
	_expect("am Morgen: ein Viertel gestohlen (10 D), CAMP 98, Ausgang 0", [party.money_heller,
		ui.texts.has(NltTexts.format(NltTexts.text("CAMP", 98), [10])), GameState.world.flag(&"camp_visitor_outcome")],
		[3000, true, 0])
	# Gaukler (Abschnitt 70) ohne Essen: Karte für 1 Dukaten, „Ja“ zieht ihn ab (E5)
	for hero in GameState.active_heroes():
		for slot in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot) is Food:
				while hero.item_at(slot) != null:
					hero.remove_one(slot)
	party.travel.section = 70
	party.money_heller = 4000
	ui.answers.assign([0, 0, 0])   # Platz anbieten, Essen suchen (nichts da), Karte für 1 Dukaten: ja
	await mode._night_event(null)
	_expect("Gaukler: Karte für 1 Dukaten kostet 1 Dukaten (E5)",
		[GameState.world.flag(&"reise_camp_minstrel_visited"), party.money_heller], [1, 3900])
	Ui.event_ui_override = null
	mode.free()
	GameState.world.clear()
	party.travel = null


func _visitor_at(mode: CampMode, section: int) -> String:
	var before := GameState.active().travel.section
	GameState.active().travel.section = section
	var found := mode._visitor(false)
	GameState.active().travel.section = before
	return (found[1] as EditorFlow).id if not found.is_empty() else ""


func _visitor_forced(mode: CampMode, roll: int) -> String:
	GameState.rules.dice.forced.assign([roll])
	var found := mode._visitor(true)
	GameState.rules.dice.forced.clear()
	return (found[1] as EditorFlow).id if not found.is_empty() else ""


## Gegnerzahl im Kampfbildschirm: nur die ersten `enemy_limit` Gegner (Kampf 13, 17 Goblins → 4)
func _check_enemy_limit() -> void:
	var path := SceneRouter.fight_scene(13)
	if path.is_empty():
		print("Kampf 13 fehlt (tools/kampf_godot.py), Gegnerzahl ungeprüft")
		return
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(path), "enemy_limit": 4})
	add_child(screen)
	await get_tree().process_frame
	var names: Array = screen.battlefield.get_node("%Enemies").get_children().map(func(node: Node) -> String:
		return String(node.name).left(2))
	_expect("Kampf 13 mit Gegnerzahl 4: die ersten vier Goblins", names, ["01", "02", "03", "04"])
	screen.queue_free()
	await get_tree().process_frame


func _save_image() -> void:
	Ui.dialogs = ScriptedUi.new()
	var mode: CampMode = load("res://camp/CampMode.tscn").instantiate()
	add_child(mode)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../screens/camp.png")
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		_fail("Bild nicht gespeichert")
	else:
		print("Bild: %s" % path)
	# Meldungen mit Farbmarken des Originals: „verliert“ mit gelber Zahl (GLOBLTXT 388), dazu rot (GLOBLTXT 407)
	var hero: Hero = GameState.active_heroes()[0]
	Ui.message("%s
%s" % [NltTexts.format(NltTexts.text("GLOBLTXT", 388), [hero.character_name, 1, "Punkt"]),
		NltTexts.format(NltTexts.text("GLOBLTXT", 407), ["rot"])])
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/camp_message.png"))
	for child in Ui.get_children():
		if child is PopupList:
			_expect("Meldung ohne sichtbare Farbmarken", "{" in (child as PopupList).title_text(), false)
			(child as PopupList).chosen.emit(-1)
	mode.queue_free()
	Ui.dialogs = Dialogs.new()
	GameState.active().building = 0
	await get_tree().process_frame


func _group() -> Array[Hero]:
	var heroes: Array[Hero] = []
	for file in ["TJALF", "DURIN", "YAZINDA"]:
		var hero := GameState.load_hero(HEROES + file + ".tres")
		hero.backpack.clear()
		hero.backpack_counts.clear()
		hero.add_to_backpack(Database.item(PROVISIONS), 2)
		var skin := Database.item(TravelDSA2.WATERSKIN).duplicate() as Food
		skin.fill = Food.Fill.FULL
		hero.add_to_backpack(skin)
		heroes.append(hero)
	return heroes


func _count(heroes: Array[Hero], item_index: int) -> int:
	var total := 0
	for hero in heroes:
		for slot: String in hero.backpack:
			if hero.item_at(slot) != null and hero.item_at(slot).item_index == item_index:
				total += hero.count_at(slot)
	return total


func _fail(text: String) -> void:
	_errors += 1
	push_error(text)
	print("FEHLER: ", text)


func _expect(what: String, actual: Variant, wanted: Variant) -> void:
	if actual != wanted:
		_fail("%s: %s statt %s" % [what, actual, wanted])
	else:
		print("ok     %s = %s" % [what, actual])
