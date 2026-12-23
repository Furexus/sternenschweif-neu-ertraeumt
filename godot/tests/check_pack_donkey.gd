extends Node
## Prüfung des Packesels (A127, `PackDonkey`, `DonkeyTrade`, `FightDonkey`, `OwnTopics`): Plätze, Last, Wichtiges bleibt bei den
## Helden, Spielstand, Gruppen teilen und vereinen, Kauf und Rückgabe nur beim Krämer auf dem Markt, Fach im Inventar, Symbol in der
## grauen Leiste, Verhalten im Kampf, Tod mit und ohne Sieg, Stichwort „Esel“, Schalter. Bilder screens/donkey_*.png (echtes Rendering)
##   Godot_console --path godot res://tests/CheckPackDonkey.tscn [-- --rules | --panel | --fight]

const SCREENS := "res://../screens/"
const NEEDS_RENDERING := true
const SWORD := 1
const ARROW := 10

var errors := 0
var _answers := Answers.new()


## Schreibt Meldungen mit, beantwortet Fragen
class Answers extends Dialogs:
	var answer := true
	var said: PackedStringArray = []

	func message(text: String, _timeout := 0.0) -> void:
		said.append(text)

	func confirm(text: String) -> bool:
		said.append(text)
		return answer


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(5)
	seed(7)
	Ui.dialogs = _answers
	var args := OS.get_cmdline_user_args()
	var all := not ("--rules" in args or "--panel" in args or "--fight" in args)
	_fresh()
	if all or "--rules" in args:
		_check_load()
		_check_save()
		_check_groups()
		await _check_trade()
		_check_topics()
	if all or "--panel" in args:
		await _check_panel()
	if all or "--fight" in args:
		await _check_fight()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _expect(ok: bool, text: String) -> void:
	print("  %s %s" % ["ok    " if ok else "FEHLER", text])
	errors += int(not ok)


func _picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + "donkey_%s.png" % title))


func _fresh() -> PackDonkey:
	GameState.new_game()
	GameState.fill_demo_group()
	GameState.active().donkey = PackDonkey.new()
	return GameState.active().donkey


func _check_load() -> void:
	print("Beladen")
	var donkey := _fresh()
	var arrow := Database.item(ARROW)
	var sword := Database.item(SWORD)
	_expect(donkey.add(arrow, 30) == 30 and donkey.add(arrow, 20) == 20 and donkey.entries.size() == 1 and donkey.entries[0].count == 50, "Stapel wachsen")
	_expect(donkey.load_ounces() == 50 * arrow.weight_ounces, "Last der Pfeile: %d Unzen" % donkey.load_ounces())
	var swords := 0
	while donkey.add(sword, 1) > 0:
		swords += 1
	_expect(donkey.load_ounces() <= PackDonkey.MAX_LOAD and (donkey.entries.size() == PackDonkey.SLOTS or donkey.load_ounces() + sword.weight_ounces > PackDonkey.MAX_LOAD),
			"voll mit %d Waffen: %d Plätze, %d Unzen, „%s“" % [swords, donkey.entries.size(), donkey.load_ounces(), donkey.refusal(sword)])
	donkey.entries.clear()
	var light := range(1, 350).map(func(i: int) -> Item: return Database.item(i)).filter(func(item: Item) -> bool:
		return item != null and not item.stackable and item.weight_ounces > 0 and item.weight_ounces < 60 and not LeftItems.is_quest_item(item))
	for i in 40:
		donkey.add(light[i % light.size()], 1)
	_expect(donkey.entries.size() == PackDonkey.SLOTS and donkey.refusal(light[0]) == PackDonkey.TEXT_NO_SLOT, "höchstens 32 Plätze")
	var quest: Item = null
	for i in range(1, 353):
		if quest == null and i != ItemsDSA2.BURNING_TORCH and LeftItems.is_quest_item(Database.item(i)):
			quest = Database.item(i)
	donkey.entries.clear()
	_expect(quest != null and donkey.add(quest, 1) == 0, "Wichtiges bleibt bei den Helden: %s" % donkey.refusal(quest))
	_expect(donkey.add(Database.item(ItemsDSA2.BURNING_TORCH), 1) == 0, "keine brennende Fackel: %s" % donkey.refusal(Database.item(ItemsDSA2.BURNING_TORCH)))
	donkey.life = 10
	PackDonkey.rest_all()
	_expect(donkey.life == 14, "erholt sich täglich")
	# Beute, die kein Held mehr tragen kann, kommt auf den Esel
	for hero in GameState.active_heroes():
		for slot in Hero.BACKPACK_SLOTS:
			hero.set_slot(slot, sword, 1)
	_expect(GameState.rules.combat.give_loot(GameState.active_heroes(), sword, 3) == 0 and donkey.entries.size() == 3, "überzählige Beute kommt auf den Esel")
	Settings.rules.no_pack_donkey = true
	_expect(PackDonkey.of() == null and GameState.rules.combat.give_loot(GameState.active_heroes(), sword, 1) == 1, "DSA2: kein Esel")
	Settings.rules.no_pack_donkey = false


func _check_save() -> void:
	print("Spielstand")
	var donkey := _fresh()
	donkey.life = 21
	donkey.add(Database.item(ARROW), 17)
	donkey.add(Database.item(SWORD), 1)
	var text := JSON.stringify(SaveSerializer.capture_world("test"))
	GameState.new_game()
	_expect(GameState.active().donkey == null, "neues Spiel ohne Esel")
	SaveSerializer.apply(JSON.parse_string(text))
	var loaded := GameState.active().donkey
	_expect(loaded != null and loaded.life == 21 and loaded.entries.size() == 2 and loaded.entries[0].count == 17
			and loaded.entries[1].item.item_index == SWORD, "LE und Last sind wieder da")


func _check_groups() -> void:
	print("Gruppen")
	var donkey := _fresh()
	var heroes := GameState.active().members.duplicate()
	var other := GameState.split_off([heroes[0], heroes[1]] as Array[Hero])
	_expect(GameState.active().donkey == donkey and GameState.groups[other].donkey == null, "beim Teilen bleibt er bei der alten Gruppe")
	for hero: Hero in GameState.active().members.duplicate():
		GameState.move_hero(hero, other)
	_expect(GameState.groups[other].donkey == donkey and GameState.active().donkey == null, "beim Vereinen geht er mit")


func _stall(kind: ShopData.Kind) -> ShopData:
	return GameState.rules.trade.market_stall(1, 0, kind)


func _check_trade() -> void:
	print("Kauf")
	_fresh()
	var party := GameState.active()
	party.donkey = null
	party.money_heller = PackDonkey.PRICE - 1
	_expect(DonkeyTrade.offered(_stall(ShopData.Kind.GENERAL)) and not DonkeyTrade.offered(_stall(ShopData.Kind.WEAPONS))
			and not DonkeyTrade.offered(_stall(ShopData.Kind.HERBS)), "nur am Stand des Krämers")
	_expect(not range(1, 60).any(func(i: int) -> bool: return DonkeyTrade.offered(Database.building("shop", i) as ShopData)), "in keinem Laden")
	await DonkeyTrade.run()
	_expect(party.donkey == null and party.money_heller == PackDonkey.PRICE - 1, "zu wenig Geld: %s" % _answers.said[-1])
	party.money_heller = 5000
	await DonkeyTrade.run()
	_expect(party.donkey != null and party.money_heller == 5000 - PackDonkey.PRICE, "gekauft: %s" % _answers.said[-1])
	party.donkey.add(Database.item(SWORD), 1)
	await DonkeyTrade.run()
	_expect(party.donkey != null, "beladen nimmt der Händler ihn nicht zurück")
	party.donkey.entries.clear()
	await DonkeyTrade.run()
	_expect(party.donkey == null, "zurückgegeben: %s" % _answers.said[-1])
	Settings.rules.no_pack_donkey = true
	_expect(not DonkeyTrade.offered(_stall(ShopData.Kind.GENERAL)), "DSA2: nicht zu kaufen")
	Settings.rules.no_pack_donkey = false


func _check_topics() -> void:
	print("Stichwort „Esel“")
	GameState.active().donkey = null
	var with_menu := 0
	var without := 0
	var heard := {}
	var loaded := EventCatalog.files()
	for path: String in loaded:
		if not path.ends_with(".dtlk"):
			continue
		for flow: EditorFlow in (loaded[path] as EditorFile).flows.values():
			var hub_id := str(flow.start().get("next", {}).get("topics", ""))
			if hub_id.is_empty():
				continue
			var runner := DialogRunner.new(loaded[path], flow.id)
			var offers := runner.menu_entries(flow.node(hub_id)).any(func(entry: Dictionary) -> bool: return entry.id == &"donkey" and entry.text == "Esel")
			with_menu += int(offers)
			without += int(not offers)
			if offers:
				heard[OwnTopics.answer(&"donkey", flow.id, &"", "")] = true
	_expect(with_menu > 130 and without <= 4, "%d Gespräche mit, %d ohne das Thema, %d Antworten" % [with_menu, without, heard.size()])
	for type: BuildingEntrance.Type in [BuildingEntrance.Type.TEMPLE, BuildingEntrance.Type.INN, BuildingEntrance.Type.SMITH, BuildingEntrance.Type.HEALER,
			BuildingEntrance.Type.DEPOT, BuildingEntrance.Type.BROTHEL, BuildingEntrance.Type.SHOP]:
		var role := BuildingTalk.role_of(type, null)
		_expect(OwnTopics._all()[&"donkey"].answers.has(String(role)), "%s: %s" % [role, OwnTopics.answer(&"donkey", "x.Y", role, "")])
	var seller := OwnTopics.answer(&"donkey", "markt.MARKETGM", BuildingTalk.role_of(BuildingEntrance.Type.SHOP, _stall(ShopData.Kind.GENERAL)), "")
	_expect("Stand" in seller or "Karren" in seller, "der Krämer am Markt: %s" % seller)
	Settings.rules.no_pack_donkey = true
	_expect(OwnTopics.offered("kvirasim.KVIR01").is_empty(), "DSA2: kein Stichwort")
	Settings.rules.no_pack_donkey = false


func _check_panel() -> void:
	print("Inventar und graue Leiste")
	var donkey := _fresh()
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	var hud := main.find_child("Hud", true, false) as Hud
	_expect(hud != null and (hud.get_node("%PackDonkey") as Control).visible, "Esel in der grauen Leiste")
	await _picture("hud")
	donkey.add(Database.item(ARROW), 30)
	donkey.add(Database.item(SWORD), 1)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	hud._on_donkey_input(click)
	await get_tree().create_timer(0.4).timeout
	var screen := hud._character_screen
	var panel: LootPanel = screen.get_node("%LootPanel")
	_expect(screen.visible and panel.visible and panel.donkey == donkey and panel.extended, "Klick öffnet das Fach")
	await _picture("panel")
	var hero := GameState.active_heroes()[0]
	var slot := ""
	for each in Hero.BACKPACK_SLOTS:
		var candidate := hero.item_at(each)
		if slot.is_empty() and candidate != null and donkey.refusal(candidate).is_empty():
			slot = each
	var item := hero.item_at(slot)
	var before := donkey.load_ounces()
	screen._carry_pick_up({"kind": "backpack", "slot": slot})
	await screen._carry_to_loot()
	_expect(hero.item_at(slot) == null and donkey.load_ounces() > before, "%s vom Helden auf den Esel" % item.item_name)
	await screen._loot_give([hero] as Array[Hero])
	_expect(donkey.entries.size() < 3, "der Held nimmt dem Esel wieder etwas ab (%d Einträge bleiben)" % donkey.entries.size())
	await screen.close()
	_expect(not screen.visible and GameState.active().donkey == donkey, "schließt ohne Rückfrage")
	main.queue_free()
	await get_tree().process_frame


func _open(number: int, restore := {}) -> FightScreen:
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	var options := {"fight": load(Database.fight_scene_path(number)), "number": number}
	if not restore.is_empty():
		options = {"fight": FightSave.scene_for(restore), "restore": restore}
	screen.configure(options)
	screen.enemies_act = false
	screen.notices_wait = false
	screen.notice_ms = 30
	add_child(screen)
	for i in 400:
		if screen.mode == FightScreen.Mode.MENU:
			break
		await get_tree().process_frame
	return screen


func _check_fight() -> void:
	print("Im Kampf")
	for kill: bool in [false, true]:
		var donkey := _fresh()
		donkey.life = 30
		donkey.add(Database.item(SWORD), 2)
		var screen := await _open(77)
		var figure := FightDonkey.find(screen)
		_expect(figure != null and figure.life == 30 and figure.fights_for_heroes(), "steht mit 30 LE auf dem Brett")
		if figure == null:
			screen.queue_free()
			continue
		var foes: Array = screen.battlefield.get_node("%Enemies").get_children().filter(func(enemy: FightEnemy) -> bool: return enemy != figure)
		var gap := func() -> int:
			return foes.map(func(enemy: FightEnemy) -> int: return absi(enemy.cell.x - figure.cell.x) + absi(enemy.cell.y - figure.cell.y)).min()
		_expect(gap.call() >= 3, "Abstand zum nächsten Gegner: %d Felder" % gap.call())
		await get_tree().create_timer(0.3).timeout
		if not kill:
			await _picture("fight")
			var foe := foes[0] as FightEnemy
			var reach := FightPathfinder.new(screen.battlefield.walkable_fields(), figure.occupied_fields(), foe.cell)
			for step in FightFigure.STEPS:
				if reach.distance_to(figure.cell + step) > 0:
					foe.cell = figure.cell + step
			_expect(gap.call() == 1, "ein Gegner steht neben ihm")
			figure.bp = 7
			await screen.ai.take_turn(figure)
			_expect(gap.call() > 1, "er weicht aus: jetzt %d Felder" % gap.call())
			_expect(not screen.provokes(screen.active_slot, figure), "er wird nicht wild, wenn ein Held ihn trifft")
			await figure.take_damage(8)
			var saved := FightSave.capture(screen)
			var again := await _open(77, saved)
			var twin := FightDonkey.find(again)
			_expect(twin != null and twin.life == figure.life and twin.cell == figure.cell and twin.fights_for_heroes() and twin.has_status(&"comrade"),
					"gespeicherter Kampf: derselbe Esel an derselben Stelle")
			again.queue_free()
			await get_tree().process_frame
			screen._finish(FightScreen.Result.FLED)
			await get_tree().create_timer(1.0).timeout
			_expect(donkey.life == figure.life and GameState.active().donkey == donkey, "nach der Flucht dabei, %d LE" % donkey.life)
		else:
			await figure.take_damage(500)
			_expect(not screen._check_end(), "sein Tod beendet den Kampf nicht")
			await get_tree().create_timer(0.8).timeout
			await _picture("dead")
			var goods := await FightDonkey.finish(screen, FightScreen.Result.VICTORY)
			_expect(goods.size() == 1 and GameState.active().donkey == null, "tot: die Last ist zu verteilen – %s" % _answers.said[-1])
		screen.queue_free()
		await get_tree().process_frame
	_fresh()
	Settings.rules.no_pack_donkey = true
	var plain := await _open(77)
	_expect(FightDonkey.find(plain) == null, "DSA2: kein Esel auf dem Brett")
	Settings.rules.no_pack_donkey = false
	plain.queue_free()
