extends Node
## Prüfung der Gebäude (G7.1–G7.5): Kvirasim, Schritt in die Front von Laden, Tempel, Heiler,
## Herberge und Taverne (nur von der Eingangsseite, Öffnungszeiten), Animation statt 3D-Ansicht,
## Icons in den Sockeln, „Verlassen“; Marktstände (leeres Zelt außerhalb der Marktzeit, Stand nach
## Wochentag); Kaufen, Verkaufen und Feilschen im Laden; im Tempel Spielbeginn, Entlassen und
## Aufnehmen über die Fenster, Wunder mit Tagebuch und Zeit, Hausverbot; in der Herberge Zimmer
## mieten und schlafen (Traum der ersten Nacht, Weckzeit 8 Uhr); beim Heiler Wunden versorgen; im Bordell
## ein Stündchen, eine Nacht ohne Geld und Hausverbot; in der Schmiede ein Schwert reparieren lassen,
## abholen, Feierabend; im Lagerhaus ein- und auslagern. Bilder nach screens/building_*.png. Braucht
## echtes Rendering. Exitcode 0 = ok.
##
##     Godot --path godot res://tests/CheckBuildings.tscn

const NEEDS_RENDERING := true
const SCREENS := "res://../screens/"
const SUCCESS_ROLLS: Array[int] = [1, 1, 1]

## Stadt-Optionen der 3D-Ansicht mit einer Gruppe (`LocationMenu`: Vereinen und Wechseln grau)
const TOWN_ICONS: Array[int] = [12, 45, 68, 39, 11, 65, 40]

var _errors := 0
var _world: ExplorationMode
var _building: BuildingScreen
var _hud: Hud
var _player: Player
var _map: MapLoader


func _ready() -> void:
	if not FileAccess.file_exists("res://assets/nlt/bob/GSHOP_F/bob.json"):
		print("Keine Gebäudebilder exportiert (tools/gebaeude_godot.py) - Prüfung übersprungen.")
		get_tree().quit(0)
		return
	GameState.new_game()
	GameState.fill_demo_group()   # seit G18.4 füllt das HUD die Gruppe nicht mehr selbst
	World.clock.reset()
	_world = load("res://locations/ExplorationMode.tscn").instantiate()
	_world.configure({"map": "KVIRASIM", "field": Vector2i(12, 12), "facing": 2})
	add_child(_world)
	_building = _world.get_node("BuildingScreen")
	_hud = _world.get_node("Hud")
	_player = _world.get_node("Screen/View3D/Player")
	_map = _world.get_node("Screen/View3D/Map")
	await _frames(5)
	_expect(_hud.icons() == TOWN_ICONS, "3D-Ansicht: Stadt-Optionen in den Sockeln")
	_set_hour(14)
	TavernService.door_wait = false   # kein Warten an der Tür in den Prüfungen
	AcePlayer.enabled = false
	await _check_entering()
	await _check_market()
	await _check_shop()
	await _check_temple()
	await _check_inn()
	await _check_healer()
	await _check_brothel()
	await _check_smith()
	await _check_depot()
	await _check_inn_interrupt()
	_world.queue_free()
	await _frames(2)
	GameState.new_game()
	print("Fehler: %d" % _errors)
	get_tree().quit(1 if _errors > 0 else 0)


func _check_entering() -> void:
	print("Betreten")
	await _enter(Vector2i(12, 13), 0)
	_expect(not _building.visible, "Laden von hinten (Süden) betreten geht nicht")
	await _enter(Vector2i(12, 13), 2)
	_expect(_building.visible and _building.type == BuildingEntrance.Type.SHOP
			and _building.bob_name() == "GSHOP_F" and _hud.icons() == [21, 22, 24, 25, 8]
			and InputManager.is_active(InputManager.Context.BUILDING), "Laden von vorn: GSHOP_F, Icons, kein Gehen")
	await _shot("building_shop.png")
	_hud.icon_pressed.emit(BuildingScreen.ICON_EXIT)
	await _frames(2)
	_expect(not _building.visible and _hud.icons() == TOWN_ICONS
			and InputManager.is_active(InputManager.Context.EXPLORATION), "Verlassen: 3D-Ansicht, wieder die Stadt-Optionen")
	for entry: Array in [[Vector2i(5, 13), 0, "HSHOP_M"], [Vector2i(16, 8), 1, "TEMPLE"],
			[Vector2i(20, 11), 2, "HEALERES"], [Vector2i(14, 16), 2, "INN_F"]]:
		await _enter(entry[0], entry[1])
		_expect(_building.visible and _building.bob_name() == entry[2] and _hud.icons().has(8),
				"%s auf %s (%s)" % [entry[2], entry[0], _building.bob_name()])
		await _shot("building_%s.png" % String(entry[2]).to_lower())
		_building.leave()
	# Taverne „Liebliche Au“ (10,9), Eingang im Osten: um 14 Uhr zu (Qualität 5: ab 16 Uhr)
	_enter_async(Vector2i(10, 9), 3)
	_expect(await _close_message() and not _building.visible, "Taverne um 14 Uhr: Schild an der Tür")
	await _frames(3)
	_set_hour(20)
	var money := GameState.active().money_heller
	_enter_async(Vector2i(10, 9), 3)
	_expect(await _answer(0) and await _close_message(), "Taverne um 20 Uhr offen: an die Theke")
	_expect(await _answer(0), "erste Bestellung: Bier")
	while await _close_message():
		pass
	var visit: TavernRules.Visit = _building._service.visit if _building._service is TavernService else null
	_expect(_building.visible and _building.type == BuildingEntrance.Type.TAVERN and visit != null and visit.bill > 0
			and visit.seat == TavernRules.Seat.COUNTER and _hud.icons().has(TavernService.ICON_SEAT),
			"in der Taverne: Bier auf der Zeche (%d H)" % (visit.bill if visit != null else 0))
	await _shot("building_tavern.png")
	_hud.icon_pressed.emit(BuildingScreen.ICON_EXIT)
	_expect(await _close_message(), "Gehen: Zeche bezahlt")
	await _frames(3)
	_expect(not _building.visible and GameState.active().money_heller < money, "draußen, Geld weniger")
	for hero in GameState.active().members:
		GameState.rules.conditions.sober_up(hero)
	# Läden haben nach 19 Uhr zu
	_enter_async(Vector2i(12, 13), 2)
	_expect(await _close_message() and not _building.visible, "Laden um 20 Uhr geschlossen (SHOP 0)")
	await _frames(3)


func _check_market() -> void:
	print("Marktstände")
	var stall := _map.entrance_at(Vector2i(12, 7))
	_expect(stall != null and stall.is_market_stall() and stall.stall_kind == ShopData.Kind.WEAPONS and stall.market_weekday == BuildingEntrance.Weekday.FEUERTAG,
			"Stand 1 (Waffen) auf (12,7), Markttag Feuertag")
	# Spielbeginn 15. Rahja ist Wochentag 0: kein Markt, leeres Zelt
	_expect(_model_at(Vector2i(12, 7)).begins_with("TENT2"), "kein Markttag: leeres Zelt (%s)" % _model_at(Vector2i(12, 7)))
	_expect(_cutout_at(Vector2i(12, 7)), "leeres Zelt mit durchsichtigen Stellen (Cutout)")
	await _enter(Vector2i(12, 7), 0)
	_expect(not _building.visible, "leeres Zelt lässt sich nicht betreten")
	# 16. Rahja (Feuertag), 10 Uhr
	World.clock.advance(Clock.DAY_SECONDS - World.clock.now() % Clock.DAY_SECONDS + 10 * 3600)
	await _frames(2)
	_expect(World.clock.weekday == 1 and _model_at(Vector2i(12, 7)).begins_with("TENT_"),
			"Markttag: Zelt steht (%s)" % _model_at(Vector2i(12, 7)))
	await _enter(Vector2i(12, 7), 0)
	var shop := _building.data as ShopData
	_expect(_building.visible and shop != null and shop.index == 24 and shop.kind == ShopData.Kind.WEAPONS
			and shop.assortment_threshold == 3 and _building.bob_name().begins_with("WSHOP"),
			"Waffenstand: Satz 24, Tagesschwelle 3, %s" % _building.bob_name())
	await _shot("building_market.png")
	_building.leave()


func _check_shop() -> void:
	print("Kaufen und Verkaufen")
	await _enter(Vector2i(12, 13), 2)
	var shop := _building.data as ShopData
	var party := GameState.active()
	var money := party.money_heller
	var provisions := Database.item(45)
	var count_before := _group_count(45)
	_hud.icon_pressed.emit(BuildingScreen.ICON_BUY)
	await _frames(3)
	var screen: ShopScreen = _building.get_node("%ShopScreen")
	_expect(screen.visible and screen.deal is ShopBuyDeal and _hud.icons().has(ShopDeal.ICON_CONCLUDE),
			"Kaufen: Warenliste, Icons Feilschen/Fertig")
	# Waffen und Rüstungen umranden die Portraits blau bzw. rot, anderes nicht (PT19)
	var weapon := Database.item(11)
	screen._mark_heroes(weapon)
	var marked := 0
	var colors_ok := true
	for portrait: TextureRect in _hud._portrait_nodes():
		var mark := portrait.get_node_or_null(^"Mark") as Panel
		var hero: Hero = _hud._portraits.get(portrait)
		if mark != null and mark.visible:
			marked += 1
			var color := (mark.get_theme_stylebox("panel") as StyleBoxFlat).border_color
			colors_ok = colors_ok and color == (CharacterScreen.ALLOWED_COLOR if hero.can_use_item(weapon)
					else CharacterScreen.FORBIDDEN_COLOR)
	await _shot("building_buy_marks.png")
	screen._mark_heroes(provisions)
	var none_for_food := _hud._portrait_nodes().all(func(p: TextureRect) -> bool:
		return p.get_node_or_null(^"Mark") == null or not p.get_node(^"Mark").visible)
	_expect(weapon is Weapon and marked == party.members.size() + (1 if GameState.guest != null else 0)
			and colors_ok and none_for_food, "Laden: Portraits je Held blau/rot bei Waffen (%d), keine bei Proviant" % marked)
	screen._mark_heroes(null)
	var index := screen.deal.goods.find(provisions)
	# Kaufen modern (Vorgabe, Nutzerwunsch 21.12.2026): Liste nach Gruppen statt Raster, ohne Seiten-Icons; Anzahl je
	# Ware, Zeilen- und Gesamtpreis, Beschreibung der Ware unter der Maus
	var list := screen.list()
	_expect(screen.modern() and list != null and list.visible and not screen.get_node("%Grid").visible
		and not _hud.icons().has(ShopDeal.ICON_NEXT), "Kaufen modern: Liste statt Raster, ohne Seiten-Icons")
	await screen.change_amount(index, 1)
	await screen.change_amount(index, 3)
	await screen.change_amount(index, -1)
	await screen.change_amount(index, 1)
	var unit := GameState.rules.trade.buy_price(provisions, shop)
	list._on_row_hover(index, true)
	await _frames(2)
	var groups := list._entries.get_children().filter(func(node: Node) -> bool: return node is MarginContainer) \
		.map(func(indent: Node) -> String: return (indent.get_child(0) as Label).text)
	var total_text: String = list._total.text
	_expect(screen._cart.get(45, 0) == 4 and total_text.ends_with(GameState.rules.trade.money_text(unit * 4))
		and (list._rows[index].count as Label).text == "4" and groups.size() >= 2,
		"Liste: 4 Proviant im Korb, Gesamt %s, Gruppen %s" % [total_text, groups])
	await _shot("building_buy.png")
	# Dieselbe Ware im Raster wie im Original (DSA2): der Korb bleibt
	Settings.shop_style = Settings.ShopStyle.DSA2
	screen._use_list(false)
	screen._refresh()
	await _frames(2)
	_expect(screen.get_node("%Grid").visible and not list.visible and screen._cart.get(45, 0) == 4,
		"Kaufen DSA2: Raster mit demselben Korb")
	await _shot("building_buy_dsa2.png")
	Settings.shop_style = Settings.ShopStyle.MODERN
	screen._use_list(true)
	screen._refresh()
	var price := GameState.rules.trade.buy_price(provisions, shop) * 4
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	var dice_titles: Array[String] = []
	_watch_dice(dice_titles, "building_haggle_dice.png")
	_answer_sequence([0, -1])      # Wer soll feilschen? Dann die Meldung
	await screen._conclude()
	GameState.rules.dice.forced.clear()
	var paid := money - party.money_heller
	_expect(index >= 0 and _group_count(45) == count_before + 4 and paid > 0 and paid <= price
			and not screen.visible and _building.visible, "4 Proviant gekauft, %d von %d Heller (Rabatt)" % [paid, price])
	_expect(dice_titles.size() == 1 and "Feilschen" in dice_titles[0],
			"Feilschprobe mit Würfelfenster vor der Meldung: %s" % [dice_titles])
	# Waffenladen modern: Gruppen nach Kampftalent, Werte TP und AT/PA, Beschreibung; Bild building_buy_weapons.png
	var armoury := ShopData.new()
	armoury.kind = ShopData.Kind.WEAPONS
	armoury.markup_percent = 100
	await screen.open(ShopBuyDeal.new(armoury))
	await _frames(3)
	var sword_index := screen.deal.goods.find(Database.item(1))
	if sword_index >= 0:
		screen.list()._on_row_hover(sword_index, true)
		await screen.change_amount(sword_index, 1)
	await _frames(2)
	_expect(sword_index >= 0 and screen.list()._rows[sword_index].sum.text != "",
		"Waffenladen modern: Schwert im Korb")
	await _shot("building_buy_weapons.png")
	screen.close()
	await _frames(2)
	# Verkaufen: erster Held, ein Gegenstand, den der Krämer ankauft
	var seller := party.members[0]
	var slot := ""
	for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
		var item := seller.item_at(slot_name)
		if item != null and GameState.rules.trade.buys(item, shop) and not item.stackable:
			slot = slot_name
			break
	_expect(not slot.is_empty(), "%s hat etwas, das der Krämer ankauft" % seller.character_name)
	if slot.is_empty():
		return
	var sold := seller.item_at(slot)
	money = party.money_heller
	_hud.icon_pressed.emit(BuildingScreen.ICON_SELL)
	await _answer(0)      # Wer möchte etwas verkaufen?
	await _frames(3)
	_expect(screen.visible and screen.deal is ShopSellDeal and _hud.icons().has(ShopDeal.ICON_OTHER_HERO),
			"Verkaufen: Gepäck des Helden, Icon Anderer Held")
	# Wechsel per Klick aufs Portrait und mit den Pfeiltasten, der Korb bleibt (PT20)
	var sell_deal := screen.deal as ShopSellDeal
	_hud.portrait_clicked.emit(party.members[1])
	await _frames(2)
	var clicked_ok: bool = sell_deal.seller == party.members[1] \
		and screen.list()._summary.text.begins_with(party.members[1].character_name) \
		and screen.list()._rows.size() == sell_deal.goods.size()
	var arrow := InputEventAction.new()
	arrow.action = &"ui_left"
	arrow.pressed = true
	screen._unhandled_key_input(arrow)
	await _frames(2)
	_expect(clicked_ok and sell_deal.seller == party.members[0] and not sell_deal.goods.is_empty(),
			"Verkaufen: Portraitklick wechselt zu %s, Pfeil links zurück" % party.members[1].character_name)
	# Verkaufen in der Liste: höchstens so viele, wie der Held hat; Erlös unten rechts
	var sell_index := -1
	for i in sell_deal.goods.size():
		if sell_deal.goods[i].slot == slot:
			sell_index = i
	await screen.change_amount(sell_index, 5)
	screen.list()._on_row_hover(sell_index, true)
	await _frames(2)
	_expect(screen._cart.get("%s/%s" % [seller.character_name, slot], 0) == 1
		and screen.list()._total.text.ends_with(GameState.rules.trade.money_text(sell_deal.price(sell_index))),
		"Verkaufen modern: ein Stück im Korb (nicht fünf), Erlös %s" % screen.list()._total.text)
	await _shot("building_sell.png")
	GameState.rules.dice.forced.assign([18, 18, 18])
	_answer_sequence([0, -1])
	await screen._conclude()
	GameState.rules.dice.forced.clear()
	_expect(party.money_heller > money and seller.item_at(slot) == null,
			"%s verkauft für %d Heller" % [sold.item_name, party.money_heller - money])
	# G7.7 Ladenschluss: Wer um 19 Uhr noch im Laden ist, wird nach der nächsten Handlung hinausgeschoben (SHOP 55)
	_set_hour(19)
	_hud.icon_pressed.emit(BuildingScreen.ICON_BUY)
	await _frames(3)
	_hud.icon_pressed.emit(ShopDeal.ICON_DONE)
	_expect(await _close_message() and not _building.visible, "Ladenschluss: SHOP 55, hinausgeschoben")
	await _frames(3)
	await _check_special_shop(shop)
	_set_hour(14)
	await _enter(Vector2i(12, 13), 2)
	# Patzer beim Feilschen: der Händler wirft die Gruppe hinaus, heute bleibt der Laden zu
	_hud.icon_pressed.emit(BuildingScreen.ICON_BUY)
	await _frames(2)
	screen._cart[45] = 1
	GameState.rules.dice.forced.assign([20, 20, 1])
	_answer_sequence([0, -1])
	await screen._conclude()
	GameState.rules.dice.forced.clear()
	_expect(not _building.visible and GameState.rules.trade.is_banned(shop), "Patzer: hinausgeworfen, Laden gesperrt")
	_enter_async(Vector2i(12, 13), 2)
	_expect(await _close_message() and not _building.visible, "gesperrter Laden: SHOP 52")
	await _frames(3)


func _check_temple() -> void:
	print("Tempel")
	var world := GameState.world
	var party := GameState.active()
	await _enter(Vector2i(16, 8), 1)
	_expect(_building.visible and _building.type == BuildingEntrance.Type.TEMPLE
			and _hud.icons() == [21, 0, 1, 40, 64, 2, 7, 6, 8] and world.game_started and not world.diary.is_empty(),
			"Peraine-Tempel: Menü, Spielbeginn im Tagebuch")
	var hero := party.members[0]
	var count := party.members.size()
	_hud.icon_pressed.emit(TempleService.ICON_DISMISS)
	_answer_sequence([0, -1])      # den ersten entlassen, dann abbrechen
	await _frames(150)
	_expect(not party.members.has(hero) and GameState.pool_heroes(1).has(hero) and _portraits() == count - 1,
			"%s entlassen: wartet im Tempel, ein Portrait weniger" % hero.character_name)
	await _shot("building_temple_dismissed.png")
	_hud.icon_pressed.emit(TempleService.ICON_ADMIT)
	_expect(await _answer(0), "Aufnehmen: Auswahl der Wartenden")
	await _frames(3)
	_expect(party.members.has(hero) and GameState.hero_pool.is_empty() and _portraits() == count,
			"wieder aufgenommen (Gruppe voll, keine weitere Frage)")
	var entries := world.diary.size()
	var before := World.clock.now()
	GameState.rules.dice.forced.assign([100])
	_hud.icon_pressed.emit(TempleService.ICON_PRAY)
	_expect(await _close_message(), "Wunder erbitten: der Geweihte antwortet")
	await _frames(3)
	GameState.rules.dice.forced.clear()
	_expect(world.diary.size() == entries + 1 and World.clock.now() - before == TempleService.PRAYER_SECONDS,
			"Tagebucheintrag, eine Viertelstunde")
	# Hausverbot aus dem Gespräch mit dem Geweihten (ban_from_temple, KVIR01/LOW04)
	var temple_service := _building.service
	EventEngine.effect(null, {"stat": "engine", "name": "ban_from_temple"})
	_expect(world.banned_temples.has(_building.data.index) and temple_service.wants_leave, "ban_from_temple: Hausverbot und hinaus")
	world.banned_temples.clear()
	_building.leave()
	await _frames(2)
	world.banned_temples[1] = true
	_enter_async(Vector2i(16, 8), 1)
	_expect(await _close_message() and not _building.visible, "Hausverbot: „Ihr schon wieder?“")
	world.banned_temples.erase(1)
	await _frames(3)


func _check_inn() -> void:
	print("Herberge")
	var world := GameState.world
	_set_hour(20)
	await _enter(Vector2i(14, 16), 2)
	_expect(_building.visible and _building.type == BuildingEntrance.Type.INN and _hud.icons() == InnService.ICONS_NO_ROOM,
			"Einkehr ohne Zimmer: Unterhalten, Essen, Zimmer, Verlassen")
	var money := GameState.active().money_heller
	_hud.icon_pressed.emit(InnService.ICON_ROOM)
	_expect(await _answer(1) and await _number(1) and await _close_message(), "Einzelzimmer für einen Tag")
	await _frames(3)
	_expect(GameState.rules.inn.booked_here(_building.data as InnData) and GameState.active().money_heller < money
			and _hud.icons() == InnService.ICONS_WITH_ROOM, "gebucht und bezahlt: Talent, Magie, Schlafen im Menü")
	# Wirtsgespräch, Antwort „Essen“: Engine-Funktion inn_meal ruft dieselbe Routine wie das Icon
	money = GameState.active().money_heller
	EventEngine.effect(null, {"stat": "engine", "name": "inn_meal"})
	_expect(BuildingScreen.current == _building and await _yes(true) and await _close_message()
			and GameState.active().money_heller < money, "Wirtsgespräch „Essen“ (inn_meal): Frage, Mahlzeit, bezahlt")
	await _shot("building_inn_room.png")
	_hud.icon_pressed.emit(InnService.ICON_SLEEP)
	_expect(await _yes(true), "Wirklich schlafen?")
	var messages := 0
	while await _close_message():
		messages += 1
	_expect(World.clock.hour() == InnService.WAKE_HOUR and world.is_set(InnService.DREAM_SEEN_2)
			and world.diary.back().text == NltTexts.text("ADEPT", InnService.DREAM_DIARY) and messages > 10,
			"geschlafen bis 8 Uhr, Traum der ersten Nacht (%d Fenster), Tagebuch" % messages)
	_building.leave()
	await _frames(2)
	_expect(GameState.active().building == 0, "draußen: Party.building = 0")
	# Medien-Knoten „Animation“ mit .BOB (FK3 Zwergenhaus): Gebäudebild über der 3D-Ansicht bis zum Ende des Ereignisses
	var runner := EventRunner.new(EditorFile.from_json({"format": "nlt.events", "events": [{"id": "test.1", "nodes": {
		"start": {"type": "start", "next": {"out": "media_1"}},
		"media_1": {"type": "media", "kind": "animation", "file": "GETOFF_3.BOB", "index": 0, "next": {"out": "wait_1"}},
		"wait_1": {"type": "wait", "seconds": 0.3, "next": {}}}}]}, EditorFile.Kind.EVENTS), "test.1")
	# die Prüfung baut die Erkundung selbst; der Knoten findet den Gebäudebildschirm über den SceneRouter
	var router_mode := SceneRouter.current_mode
	var router_current := SceneRouter.current
	SceneRouter.current_mode = &"exploration"
	SceneRouter.current = _world
	runner.run()
	await _frames(3)
	var shown := _building.visible and (_building.get_node("%Bob") as BobPlayer).bob_name == "GETOFF_3"
	await get_tree().create_timer(0.6).timeout
	_expect(shown and not _building.visible, "Animation GETOFF_3.BOB: Gebäudebild während des Ereignisses, danach weg")
	SceneRouter.current_mode = router_mode
	SceneRouter.current = router_current


## Schlafen per Taste unterbrechen (INN 73): zuletzt geprüft, weil die Nacht Tage und damit Hunger kostet
func _check_inn_interrupt() -> void:
	print("Schlafen unterbrechen")
	await _enter(Vector2i(14, 16), 2)
	# Zimmer neu mieten, dann unterbrechen: ein Tastendruck vor Mitternacht, INN 73 mit Ja – schläft nicht bis 8 Uhr
	_set_hour(20)
	_hud.icon_pressed.emit(InnService.ICON_ROOM)
	_expect(await _answer(1) and await _number(1) and await _close_message(), "Zimmer neu gemietet")
	await _frames(5)
	_hud.icon_pressed.emit(InnService.ICON_SLEEP)
	_expect(await _yes(true), "Wirklich schlafen? (wird unterbrochen)")
	await _frames(4)
	var key := InputEventKey.new()
	key.keycode = KEY_F15
	key.physical_keycode = KEY_F15
	key.pressed = true
	Input.parse_input_event(key)
	_expect(await _yes(true), "Tastendruck: Schlafen wirklich unterbrechen?")
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(20)
	_expect(World.clock.hour() >= 20 and World.clock.hour() != InnService.WAKE_HOUR, "unterbrochen: noch Abend, nicht bis 8 Uhr geschlafen")
	_building.leave()
	await _frames(2)


func _check_healer() -> void:
	print("Heiler")
	var party := GameState.active()
	var hero := party.members[0]
	_set_hour(10)
	await _enter(Vector2i(20, 11), 2)
	var healer := _building.data as HealerData
	_expect(_building.visible and _building.type == BuildingEntrance.Type.HEALER and not _building._service.late
			and _hud.icons() == ([21, 30, 31, 32, 59, 8] if healer.cures_petrification else [21, 30, 31, 32, 8]),
			"Heilerin um 10 Uhr: kein Nachtzuschlag, Menü")
	hero.life = maxi(1, hero.life - 5)
	var money := party.money_heller
	var before := World.clock.now()
	_hud.icon_pressed.emit(HealerService.ICON_WOUNDS)
	_expect(await _answer(0) and await _yes(true) and await _close_message(), "Wunden: Held, Preis, geheilt")
	await _frames(3)
	_expect(hero.missing_life() == 0 and party.money_heller < money and World.clock.now() - before == 5 * 60,
			"LE voll, bezahlt, 5 Minuten")
	_hud.icon_pressed.emit(HealerService.ICON_DISEASE)
	_expect(await _answer(1) and await _close_message(), "Krankheit: gesund, nichts zu tun")
	await _shot("building_healer.png")
	_building.leave()
	await _frames(2)


func _check_brothel() -> void:
	print("Bordell")
	var party := GameState.active()
	var brothel := Database.building("brothel", 2) as BrothelData
	for hero in party.members:
		hero.hunger = 60
	var money := party.money_heller
	_building.enter(BuildingEntrance.Type.BROTHEL, brothel)
	_expect(await _answer(0), "Preis an der Tür: angenommen")
	await _frames(3)
	_expect(_building.visible and _building.bob_name() == "BROTHEL" and _hud.icons() == [60, 17, 8], "im Bordell")
	await _shot("building_brothel.png")
	_hud.icon_pressed.emit(BrothelService.ICON_AMUSE)
	_expect(await _close_message() and await _close_message(), "ein Stündchen, bezahlt")
	await _frames(3)
	_expect(not _building.visible and party.money_heller == money - GameState.rules.brothel.price(brothel, party, false)
			and party.members.all(func(hero: Hero) -> bool: return hero.hunger < 10),
			"draußen: satt (danach eine Stunde Hunger), Geld weniger")
	party.money_heller = 0
	_building.enter(BuildingEntrance.Type.BROTHEL, brothel)
	_expect(await _answer(0), "noch einmal hinein, ohne Geld")
	await _frames(3)
	_hud.icon_pressed.emit(BrothelService.ICON_NIGHT)
	while await _close_message():
		pass
	await _frames(3)
	_expect(not _building.visible and GameState.rules.brothel.is_banned(brothel) and World.clock.hour() == 8,
			"Nacht bis 8 Uhr, nicht bezahlt: Hausverbot")
	_building.enter(BuildingEntrance.Type.BROTHEL, brothel)
	_expect(await _close_message() and not _building.visible, "Hausverbot: an der Tür abgewiesen")
	while await _close_message():
		pass
	GameState.world.banned_brothels.clear()
	party.money_heller = money


func _check_smith() -> void:
	print("Schmiede")
	var party := GameState.active()
	var smith := Database.building("smith", 2) as SmithData
	var hero := party.members[0]
	var slot := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == null:
			slot = slot_name
			break
	var sword := Database.item(1).duplicate() as Weapon
	sword.broken = true
	hero.set_slot(slot, sword)
	_set_hour(10)
	await _building.enter(BuildingEntrance.Type.SMITH, smith)
	_expect(_building.visible and _building.bob_name() == "SMITH_F" and _hud.icons() == [21, 18, 8],
			"Schmiedin um 10 Uhr: Unterhalten, Reparatur, Verlassen")
	_hud.icon_pressed.emit(SmithService.ICON_REPAIR)
	await _frames(3)
	var screen: ShopScreen = _building.get_node("%ShopScreen")
	_expect(screen.visible and screen.deal is RepairDeal and screen.deal.goods.has(slot)
			and _hud.icons().has(ShopDeal.ICON_CONCLUDE), "Reparaturbildschirm: das zerbrochene Schwert")
	await screen.change_amount(screen.deal.goods.find(slot), 1)
	_expect(screen._cart.get(slot, 0) == 1 and screen.list().visible, "Reparatur modern: das Schwert gewählt")
	await _shot("building_smith_repair.png")
	var money := party.money_heller
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_answer_sequence([0, -1, -1])   # wer feilscht, Rabatt, „ich mache mich an die Arbeit“
	await screen._conclude()
	GameState.rules.dice.forced.clear()
	await _frames(3)
	_expect(hero.item_at(slot) == null and GameState.rules.smith.has_work(smith) and party.money_heller < money
			and not screen.visible and _building.visible, "Schwert beim Schmied, bezahlt (%d H)" % (money - party.money_heller))
	_hud.icon_pressed.emit(SmithService.ICON_REPAIR)
	_expect(await _close_message(), "gleich wieder gefragt: „kommt später wieder“")
	await _frames(3)
	_set_hour(17)
	_hud.icon_pressed.emit(SmithService.ICON_REPAIR)
	_expect(await _close_message(), "um 17 Uhr: „Hier bitte schön“")
	await _frames(3)
	_expect(not GameState.rules.smith.has_work(smith) and _group_count(1) > 0, "ein heiles Schwert zurück")
	_set_hour(20)
	@warning_ignore("integer_division")
	World.clock.advance(Clock.HOUR_SECONDS / 2)
	_hud.icon_pressed.emit(SmithService.ICON_REPAIR)
	while await _close_message():
		pass
	await _frames(3)
	_expect(not _building.visible, "nach 20 Uhr: Feierabend, hinausgeschoben")
	# Hausverbot aus dem Gespräch (ban_from_smithy, TJOL10/11/17): Liste der Schmiede und hinaus
	_set_hour(10)
	await _building.enter(BuildingEntrance.Type.SMITH, smith)
	var service := _building.service
	EventEngine.effect(null, {"stat": "engine", "name": "ban_from_smithy"})
	_expect(GameState.rules.smith.is_banned(smith) and service.wants_leave, "ban_from_smithy: Hausverbot und hinaus")
	_building.leave()
	GameState.world.banned_smiths.clear()


func _check_depot() -> void:
	print("Lagerhaus")
	var party := GameState.active()
	var hero := party.members[0]
	var slot := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) != null and not hero.item_at(slot_name).stackable:
			slot = slot_name
			break
	var item_index := hero.item_at(slot).item_index
	var before := _group_count(item_index)
	_set_hour(19)
	_building.enter(BuildingEntrance.Type.DEPOT, null, 2)
	_expect(await _close_message() and not _building.visible, "nach 18 Uhr: Schild an der Tür")
	await _frames(3)
	_set_hour(10)
	# frisches Unglück im Lagerhaus 3: die Meldung steht mit dem Bild DEPOT3 (abgebrannt), danach ist es weg
	GameState.rules.depot.stock(3).event_at = World.clock.now() - 31 * 86400
	GameState.rules.dice.forced.assign([1])
	_building.enter(BuildingEntrance.Type.DEPOT, null, 3)
	for i in 30:
		await get_tree().process_frame
	_expect(_building.visible and _building.get_node("%Bob").bob_name == "DEPOT3", "Lagerhaus abgebrannt: Bild DEPOT3 zur Meldung")
	_expect(await _close_message() and not _building.visible, "danach ist das Bild weg")
	GameState.rules.dice.forced.clear()
	await _frames(3)
	_set_hour(10)
	await _building.enter(BuildingEntrance.Type.DEPOT, null, 2)
	_expect(_building.visible and _building.bob_name() == "DEPOT1" and _hud.icons() == [21, 48, 49, 8],
			"Lagerhaus: Unterhalten, Einlagern, Abholen, Verlassen")
	var money := party.money_heller
	_hud.icon_pressed.emit(DepotService.ICON_DEPOSIT)
	_expect(await _answer(0), "Wer lagert ein?")
	await _frames(3)
	var screen: ShopScreen = _building.get_node("%ShopScreen")
	_expect(screen.visible and screen.deal is DepositDeal and _hud.icons().has(ShopDeal.ICON_OTHER_HERO),
			"Einlagern: Gepäck des Helden, anderer Held")
	var deposit_index := -1
	for i in screen.deal.goods.size():
		if screen.deal.goods[i].slot == slot:
			deposit_index = i
	await screen.change_amount(deposit_index, 1)
	_expect(screen._cart.get("%s/%s" % [hero.character_name, slot], 0) == 1
		and screen.list()._total.text.begins_with("Lagerkosten"), "Einlagern modern: %s" % screen.list()._total.text)
	await _shot("building_depot.png")
	_answer_sequence([-1])
	await screen._conclude()
	await _frames(3)
	var stock := GameState.rules.depot.stock(2)
	_expect(stock.item_ids == [item_index] and party.money_heller == money - 100 and _group_count(item_index) == before - 1
			and _group_count(GameState.rules.depot.slip(2)) == 1, "eingelagert: 1 Dukat, Depotschein")
	_hud.icon_pressed.emit(DepotService.ICON_WITHDRAW)
	await _frames(3)
	_expect(screen.visible and screen.deal is WithdrawDeal and screen.deal.goods == [0], "Abholen: der Posten")
	await screen.change_amount(0, 1)
	await _shot("building_withdraw.png")
	_expect(screen._cart.get(0, 0) == 1, "Abholen modern: der Posten gewählt")
	await screen._conclude()
	await _frames(3)
	_expect(stock.is_empty() and _group_count(item_index) == before and _group_count(GameState.rules.depot.slip(2)) == 0,
			"abgeholt, Schein zurück")
	_building.leave()
	await _frames(2)


## Wartet (höchstens 2 s) auf eine Ja/Nein-Frage und beantwortet sie
func _yes(yes: bool) -> bool:
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupQuestion and child.visible:
				child.answered.emit(yes)
				await get_tree().process_frame
				return true
	return false


## Wartet (höchstens 2 s) auf eine Zahleneingabe und beantwortet sie
func _number(value: int) -> bool:
	for i in 120:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupNumber and child.visible:
				child.answered.emit(value)
				await get_tree().process_frame
				return true
	return false


func _portraits() -> int:
	return _hud.get_node("Portraits").get_children().filter(
		func(portrait: TextureRect) -> bool: return portrait.texture != null).size()


func _group_count(item_index: int) -> int:
	var total := 0
	for hero in GameState.active().members:
		for slot_name in Hero.ENGINE_BODY_SLOTS + Hero.BACKPACK_SLOTS:
			var item := hero.item_at(slot_name)
			if item != null and item.item_index == item_index:
				total += hero.count_at(slot_name)
	return total


func _model_at(field: Vector2i) -> String:
	for node in _map.get_children():
		if node is MeshInstance3D and node.get_meta("field", Vector2i(-1, -1)) == field \
				and not String(node.name).begins_with("boden"):
			return String(node.name)
	return ""


func _cutout_at(field: Vector2i) -> bool:
	for node in _map.get_children():
		if node is MeshInstance3D and node.get_meta("field", Vector2i(-1, -1)) == field \
				and not String(node.name).begins_with("boden"):
			# seit P12 je Fläche: der Zeltboden ist undurchsichtig, die Plane nicht
			var mesh := node as MeshInstance3D
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_surface_override_material(surface) as BaseMaterial3D
				if material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					return true
			return false
	return false


func _set_hour(hour: int) -> void:
	var now := World.clock.now() % Clock.DAY_SECONDS
	var target := hour * 3600
	World.clock.advance(target - now if target > now else Clock.DAY_SECONDS - now + target)


func _enter(field: Vector2i, facing: int) -> void:
	_player.facing = facing
	await _world._door_ahead(field)
	await _frames(3)


func _enter_async(field: Vector2i, facing: int) -> void:
	_player.facing = facing
	_world._door_ahead(field)


## G7.7 Sonderladen (Lowangen, LW20): höchstens `basket_limit` Rucksackplätze je Besuch; mehr nicht (SHOP 60), danach
## ist der Besuch vorbei
func _check_special_shop(model: ShopData) -> void:
	var special := ShopData.new()
	special.kind = model.kind
	special.assortment_threshold = model.assortment_threshold
	special.markup_percent = 100
	special.special = true
	special.basket_limit = 2
	var deal := ShopBuyDeal.new(special)
	var single: Array[int] = []
	for i in deal.goods.size():
		if not (deal.goods[i] as Item).stackable and single.size() < 3:
			single.append(i)
	_expect(single.size() == 3, "Sonderladen: drei Waren ohne Stapel")
	if single.size() < 3:
		return
	var cart := {deal.key(single[0]): 1, deal.key(single[1]): 1}
	_answer_sequence([-1])
	_expect(await deal.amount_to_add(single[2], cart) == 0, "Sonderladen: Höchstzahl erreicht, SHOP 60")
	GameState.active().money_heller += 100000
	GameState.rules.dice.forced.assign(SUCCESS_ROLLS)
	_answer_sequence([0, -1])
	var result := await deal.conclude(cart)
	GameState.rules.dice.forced.clear()
	_expect(result == ShopDeal.Result.THROWN_OUT and special.visit_slots == 2, "Sonderladen: nach dem Kauf ist der Besuch vorbei")


func _answer_sequence(answers: Array) -> void:
	for answer: int in answers:
		await _answer(answer)


func _close_message() -> bool:
	return await _answer(-1)


## Merkt sich die Titel aller Würfelfenster, die `Ui` öffnet, bis keins mehr kommt; Bild vom ersten
func _watch_dice(titles: Array[String], shot_file: String) -> void:
	for i in 240:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is DiceWindow and not child.is_queued_for_deletion() and not child.has_meta("seen"):
				child.set_meta("seen", true)
				titles.append(String(child.get_node("%Title").text))
				if titles.size() == 1:
					await _frames(40)
					await _shot(shot_file)


## Wartet (höchstens 4 s; Würfelfenster davor brauchen Zeit) auf eine Meldung bzw. Auswahl von `Ui` und
## beantwortet sie mit `index` (−1 = schließen); liefert, ob eine kam
func _answer(index: int) -> bool:
	for i in 240:
		await get_tree().process_frame
		for child in Ui.get_children():
			if child is PopupList and child.waiting:
				child.chosen.emit(index)
				await get_tree().process_frame
				return true
	return false


func _shot(file: String) -> void:
	await _frames(20)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(SCREENS + file)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	get_viewport().get_texture().get_image().save_png(path)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _expect(ok: bool, caption: String) -> void:
	print(("ok     " if ok else "FEHLER ") + caption)
	if not ok:
		_errors += 1
