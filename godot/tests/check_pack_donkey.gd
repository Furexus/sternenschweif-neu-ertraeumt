extends Node
## Prüfung des Packesels (A127, `PackDonkey`, `DonkeyTrade`, `FightDonkey`, `OwnTopics`): Plätze, Last, Wichtiges bleibt bei den
## Helden, Spielstand, Gruppen teilen und vereinen, Kauf und Rückgabe nur beim Krämer auf dem Markt, Fach im Inventar, Symbol in der
## grauen Leiste, Pflege (Wunden heilen, Balsam, Hexenspeichel, Heiltrank), Verhalten im Kampf, Tod mit und ohne Sieg, Stichwort „Esel“, Schalter. Bilder screens/donkey_*.png (echtes Rendering)
##   Godot_console --path godot res://tests/CheckPackDonkey.tscn [-- --rules | --panel | --fight | --moods]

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

	func number(_question: String, _minimum: int, _maximum: int) -> int:
		return 8


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(5)
	seed(7)
	Ui.dialogs = _answers
	var args := OS.get_cmdline_user_args()
	var all := not ("--rules" in args or "--panel" in args or "--fight" in args or "--moods" in args)
	_fresh()
	if all or "--rules" in args:
		_check_load()
		_check_save()
		_check_groups()
		await _check_trade()
		_check_topics()
		await _check_care()
	if all or "--panel" in args:
		await _check_panel()
	if all or "--fight" in args:
		await _check_fight()
	if all or "--moods" in args:
		await _check_moods()
		await _check_panic()
		await _check_escape()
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


func _opaque(image: Image, at: Vector2) -> bool:
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(Vector2i(at)) and image.get_pixelv(Vector2i(at)).a > 0.0


func _check_panel() -> void:
	print("Inventar und graue Leiste")
	var donkey := _fresh()
	var main: Node = load("res://main/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	var hud := main.find_child("Hud", true, false) as Hud
	_expect(hud != null and (hud.get_node("%PackDonkey") as Control).visible, "Esel in der grauen Leiste")
	donkey.life = 12
	await get_tree().process_frame
	await get_tree().process_frame
	var bar: LifeBar = hud.get_node("%DonkeyLife")
	_expect(bar.visible and is_equal_approx(bar.value / bar.max_value, 12.0 / PackDonkey.MAX_LIFE) and bar.size.y == (hud.get_node("%PackDonkey") as Control).size.y,
			"LE-Balken so hoch wie das Symbol: %s, %s" % [bar.size, bar.value / bar.max_value])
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
	# Die Schriftrolle ist oben links weggebrannt: Portrait, Lebensbalken und Heldenpfeil bleiben frei und anklickbar
	for free: String in ["%Portrait", "%EnergyBars", "%ArrowRight"]:
		var rect := (screen.get_node(free) as Control).get_global_rect()
		var covered := 0
		for y in range(int(rect.position.y), int(rect.end.y)):
			for x in range(int(rect.position.x), int(rect.end.x)):
				covered += int(panel.covers(Vector2(x, y)))
		_expect(covered == 0, "%s liegt frei (%d Pixel verdeckt, %s)" % [free, covered, rect])
	# Das ausgerollte Ende der oberen Rolle verdeckt, was vom Schwert links neben der Schriftrolle übrig bliebe
	var sword := screen.get_node("Layout/Sword") as TextureRect
	var blade := sword.texture.get_image()
	var end := panel.get_node("%RollEnd") as Control
	var cover := (end.get_node("Image") as TextureRect).texture.get_image()
	var left := 0
	for y in blade.get_height():
		for x in int(panel.global_position.x - sword.global_position.x):
			left += int(blade.get_pixel(x, y).a > 0.0 and not _opaque(cover, sword.global_position + Vector2(x, y) - end.global_position))
	_expect(left == 0, "Schwert links neben der Schriftrolle verdeckt (%d Pixel frei)" % left)
	var board := (panel.get_node("%LootTab") as TextureButton).texture_normal
	panel.set_extended(false, false)
	_expect((panel.get_node("%LootTab") as TextureButton).texture_normal == board, "Brettchen ein- und ausgeklappt gleich")
	await _picture("panel_closed")
	panel.set_extended(true, false)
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


## Wunden heilen, Balsam, Hexenspeichel, Heiltrank
func _check_care() -> void:
	print("Pflege")
	var donkey := _fresh()
	var healer := GameState.active_heroes()[0]
	healer.skills[HealingSkills.WOUNDS] = 15
	donkey.life = 10
	GameState.rules.dice.forced = [1, 1, 1, 1, 1, 1, 3] as Array[int]
	await DonkeyCare.heal_wounds(healer, donkey)
	GameState.rules.dice.forced.clear()
	_expect(donkey.life > 20 and donkey.treated_until > World.clock.now(), "Wunden geheilt: %s" % _answers.said[-1])
	var life := donkey.life
	await DonkeyCare.heal_wounds(healer, donkey)
	_expect(donkey.life == life and _answers.said[-1] == DonkeyCare.TEXT_TOO_SOON, "erst morgen wieder")
	var slot: String = Hero.BACKPACK_SLOTS[0]
	healer.set_slot(slot, Database.item(145), 1)
	donkey.life = 10
	var text := DonkeyCare.give_potion(healer, slot, donkey)
	var left := healer.item_at(slot)
	_expect(donkey.life == 20 and (left == null or left.item_index != 145), "Heiltrank: %d LE – %s" % [donkey.life, text])
	donkey.life = PackDonkey.MAX_LIFE
	healer.set_slot(slot, Database.item(145), 1)
	DonkeyCare.give_potion(healer, slot, donkey)
	_expect(healer.item_at(slot).item_index == 145, "gesund: der Trank bleibt")
	for hero in GameState.active_heroes():
		if hero.is_spellcaster():
			healer = hero
	for number in DonkeyCare.SPELLS:
		donkey.life = 10
		healer.max_astral = 40
		healer.astral_energy = 40
		var spell := Database.spell_by_number(number)
		healer.spells[spell.spell_name] = 18
		var stand_in := DonkeyCare.patient(donkey)
		GameState.rules.dice.forced = [1, 1, 1] as Array[int]
		await GameState.rules.magic.cast(healer, spell, stand_in, _answers)
		GameState.rules.dice.forced.clear()
		DonkeyCare.take_over(stand_in)
		_expect(donkey.life == 18, "%s: %d LE – %s" % [spell.spell_name, donkey.life, _answers.said[-1]])


## Verhalten des Esels und Absichten der Gegner
func _check_moods() -> void:
	print("Esel im Kampf: Tempo, Durchgehen, Besänftigen, Aggro")
	var donkey := _fresh()
	_expect(FightDonkey.movement() == FightDonkey.MOVEMENT, "unbeladen %d BP" % FightDonkey.movement())
	while donkey.add(Database.item(SWORD), 1) > 0:
		pass
	_expect(FightDonkey.movement() < FightDonkey.MOVEMENT and FightDonkey.movement() >= FightDonkey.MOVEMENT - FightDonkey.LOAD_COST,
			"beladen %d BP" % FightDonkey.movement())
	donkey.entries.clear()
	donkey.add(Database.item(SWORD), 2)
	var screen := await _open(77)
	var dice := GameState.rules.dice
	var figure := FightDonkey.find(screen)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect((screen.get_node("%DonkeyRow") as Control).visible, "eigene LE-Anzeige im Kampf")
	await _picture("life")
	var foe: FightEnemy = screen.battlefield.get_node("%Enemies").get_children().filter(func(enemy: FightEnemy) -> bool:
		return enemy != figure and enemy.visible)[0]
	_expect(not figure in screen.ai._candidates(foe, FightAI.Filter.HERO_SIDE), "Gegner beachten ihn nicht")
	var hits := 0
	for i in 300:
		FightDonkey.tempt(screen.ai, foe)
		hits += int(foe.has_status(FightDonkey.HUNTS))
		foe.remove_status(FightDonkey.HUNTS)
	_expect(hits < 30, "weit weg: %d von 300" % hits)
	var reach := FightPathfinder.new(screen.battlefield.walkable_fields(), figure.occupied_fields(), foe.cell)
	for step in FightFigure.STEPS:
		if reach.distance_to(figure.cell + step) > 0:
			foe.cell = figure.cell + step
	hits = 0
	for i in 300:
		FightDonkey.tempt(screen.ai, foe)
		hits += int(foe.has_status(FightDonkey.HUNTS))
		foe.remove_status(FightDonkey.HUNTS)
	_expect(hits > 80 and hits < 160, "direkt daneben: %d von 300" % hits)
	foe.add_status(FightDonkey.HUNTS)
	_expect(screen.ai._candidates(foe, FightAI.Filter.HERO_SIDE) == ([figure] as Array[FightFigure]), "wer ihn jagt, greift nur ihn an")
	var saved := FightSave.capture(screen)
	_expect(JSON.stringify(saved).contains("hunts_donkey"), "steht im gespeicherten Kampf")
	var hero := screen._hero_slots()[0]
	var watched := FightDonkey.watch(screen, hero)
	FightDonkey.distract(watched)
	_expect(foe.has_status(FightDonkey.HUNTS), "ein Fehlschlag lenkt ihn nicht ab")
	foe.life -= 1
	FightDonkey.distract(watched)
	_expect(not foe.has_status(FightDonkey.HUNTS), "ein Treffer schon")
	dice.forced = [FightDonkey.BOLTS] as Array[int]
	FightDonkey.hurt(figure)
	_expect(figure.has_status(FightDonkey.STARTLED), "verletzt: er geht durch")
	FightDonkey.soothe(screen, figure)
	FightDonkey.hurt(figure)
	_expect(not figure.has_status(FightDonkey.STARTLED) and figure.has_status(FightDonkey.SOOTHED), "besänftigt: er bleibt")
	figure.remove_status(FightDonkey.SOOTHED)
	figure.add_status(FightDonkey.STARTLED)
	foe.cell = screen.battlefield.walkable_fields()[-1]
	for i in 30:
		if figure.fled or not figure.visible:
			break
		figure.bp = figure.round_bp()
		await screen.ai.take_turn(figure)
	_expect(figure.fled and figure.is_alive(), "er läuft vom Brett")
	dice.forced = [FightDonkeyFlight.LOST + 1] as Array[int]
	_answers.said.clear()
	await FightDonkey.finish(screen, FightScreen.Result.VICTORY)
	_expect(GameState.active().donkey == donkey and _answers.said.size() == 1, "danach findet Ihr ihn wieder: %s" % "".join(_answers.said))
	donkey.add(Database.item(ARROW), 3)
	dice.forced = [FightDonkeyFlight.LOST] as Array[int]
	_answers.said.clear()
	await FightDonkey.finish(screen, FightScreen.Result.VICTORY)
	_expect(GameState.active().donkey == null and "".join(_answers.said).contains(Database.item(ARROW).item_name), "oder nie mehr: %s" % "".join(_answers.said))
	GameState.active().donkey = donkey
	var missing := 0
	for outcome: String in ["found", "lost"]:
		for where: String in FightDonkeyFlight.TERRAINS.values() + ["town"]:
			for weather: String in ["clear", "clouds", "rain", "snow"]:
				missing += int(FightDonkeyFlight.text(outcome, where, weather).is_empty())
		missing += int(FightDonkeyFlight.text(outcome, FightDonkeyFlight.DUNGEON, FightDonkeyFlight.ANY_WEATHER).is_empty())
	_expect(missing == 0, "Texte für jede Landschaft und jedes Wetter")
	screen.queue_free()
	await get_tree().process_frame
	print("Wasser")
	var land: Array[Vector2i] = []
	for x in 7:
		for y in 7:
			land.append(Vector2i(x, y))
	var pond: Array[Vector2i] = []
	for y in 6:
		pond.append(Vector2i(3, y))
	var wet := func(detour: int) -> bool:
		var finder := FightPathfinder.new(land, [] as Array[Vector2i], Vector2i(2, 0), pond, detour)
		return finder.path_to(Vector2i(4, 0)).any(func(field: Vector2i) -> bool: return field in pond)
	_expect(wet.call(FightAI.SWIM_DETOUR) and wet.call(FightAI.SWIM_DETOUR_NEAR) and not wet.call(FightAI.SWIM_DETOUR_WEAK),
			"12 Felder Umweg: schwimmen, außer mit wenig LE")
	var dry := FightPathfinder.new(land, [] as Array[Vector2i], Vector2i(2, 4), pond, FightAI.SWIM_DETOUR).path_to(Vector2i(4, 4))
	_expect(dry.size() == 6 and not dry.any(func(field: Vector2i) -> bool: return field in pond), "4 Felder Umweg: außen herum (%d Schritte)" % dry.size())


## Panik (A131)
func _check_panic() -> void:
	print("Panik")
	_fresh()
	var screen := await _open(77)
	var slot: FightHeroSlot = screen._hero_slots().filter(func(each: FightHeroSlot) -> bool: return each.is_controllable())[0]
	slot.hero.life = 5
	slot.hero.skills[FightPanic.SELF_CONTROL] = -20
	Settings.rules.no_panic = true
	await FightPanic.check(screen, slot)
	_expect(slot.is_controllable() and slot.panic_life == -1, "DSA2: keine Probe")
	Settings.rules.no_panic = false
	GameState.rules.dice.forced = [20, 20, 20] as Array[int]
	await FightPanic.check(screen, slot)
	_expect(slot.has_status(&"fleeing") and slot.has_status(FightPanic.PANICKED) and not slot.is_controllable(), "Probe misslungen: er flieht")
	slot.auto_fight = true
	slot.auto_fight = false
	_expect(not slot.is_controllable(), "auch nach dem Computerkampf nicht steuerbar")
	await _picture("panic")
	slot.hero.life = slot.hero.max_life
	await FightPanic.check(screen, slot)
	_expect(slot.is_controllable() and not slot.has_status(FightPanic.PANICKED), "geheilt: er fasst Mut")
	slot.hero.life = 5
	GameState.rules.dice.forced = [1, 1, 1] as Array[int]
	await FightPanic.check(screen, slot)
	var again := slot.panic_life
	GameState.rules.dice.forced = [20, 20, 20] as Array[int]
	await FightPanic.check(screen, slot)
	_expect(slot.is_controllable() and again == 5, "bestanden: bei gleicher LE keine zweite Probe")
	GameState.rules.dice.forced.clear()
	screen.queue_free()
	await get_tree().process_frame


## Computerkampf: Transversalis als letzte Rettung; Balsam auf den Esel; Tiere bleiben am Ufer
func _check_escape() -> void:
	print("Transversalis, Balsam im Kampf")
	for may_flee: bool in [true, false]:
		_fresh()
		var screen := await _open(77)
		screen.can_flee = may_flee
		var slot: FightHeroSlot = screen._hero_slots().filter(func(each: FightHeroSlot) -> bool: return each.hero.is_spellcaster())[0]
		var spell := Database.spell_by_number(CombatMagicDSA2.TRANSVERSALIS)
		slot.hero.spells[spell.spell_name] = 15
		slot.hero.max_astral = 40
		slot.hero.astral_energy = 40
		slot.auto_magic = true
		slot.auto_fight = true
		slot.bp = 8
		_expect(not await screen.ai._escape_by_magic(slot), "gesund: kein Transversalis")
		slot.hero.life = 5
		var foes: Array[Vector2i] = []
		for enemy in screen._enemies_on_board():
			if not enemy.fights_for_heroes():
				foes.append(enemy.cell)
		slot.auto_magic = false
		_expect(not await screen.ai._escape_by_magic(slot), "ohne erlaubte Zauber auch nicht")
		slot.auto_magic = true
		if not may_flee:   # die Gegner rücken heran
			for enemy in screen._enemies_on_board():
				if not enemy.fights_for_heroes():
					var free := screen.battlefield.walkable_fields().filter(func(field: Vector2i) -> bool: return screen._figure_at(field) == null)
					free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return FightAI._distance(a, slot.cell) < FightAI._distance(b, slot.cell))
					enemy.cell = free[0]
			foes.clear()
			for enemy in screen._enemies_on_board():
				if not enemy.fights_for_heroes():
					foes.append(enemy.cell)
		var gap := FightDonkey._nearest(slot.cell, foes)
		GameState.rules.dice.forced = [1, 1, 1] as Array[int]
		var cast := await screen.ai._escape_by_magic(slot)
		GameState.rules.dice.forced.clear()
		if may_flee:
			_expect(cast and slot.fled and slot.is_alive(), "vom Brett verschwunden (%s, AE %d, %s)" % [cast, slot.hero.astral_energy, screen.get_node("%Log").get_parsed_text().right(200)])
		else:
			_expect(cast and not slot.fled and FightDonkey._nearest(slot.cell, foes) > gap, "keine Flucht möglich: %d statt %d Felder Abstand" % [FightDonkey._nearest(slot.cell, foes), gap])
			var figure := FightDonkey.find(screen)
			var balsam: Spell = screen.magic.spells[33]
			_expect(screen.magic.check_target(slot, balsam, figure, figure.cell) != FightScreen.FIGHT_INVALID_TARGET, "Balsam geht auch auf den Esel")
			var beast: FightEnemy = null
			for enemy in screen._enemies_on_board():
				if not enemy.fights_for_heroes():
					beast = enemy
			_expect(FightTerrain.crosses_water(beast) and not FightTerrain.crosses_water(figure), "Menschen gehen ins Wasser, Tiere nicht")
		screen.queue_free()
		await get_tree().process_frame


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
