extends Node
## Screenshot-Lauf fuer den Charakterbildschirm: laedt die Weltszene,
## oeffnet den Charakterbildschirm fuer den ersten Helden der aktiven
## Gruppe und legt ein PNG in screens/ ab. Braucht echtes Rendering
## (also OHNE --headless starten):
##
##     Godot --path godot res://tests/CheckCharacterScreen.tscn

## Braucht echtes Rendering (Screenshots); der Testläufer startet sie nicht headless
const NEEDS_RENDERING := true

const OUTPUT := "res://../screens/character_screen.png"


func _ready() -> void:
	GameState.fill_demo_group()   # seit G18.4 füllen HUD und Kampf die Gruppe nicht mehr selbst
	var world: Node = load("res://locations/ExplorationMode.tscn").instantiate()
	add_child(world)
	for i in 10:
		await get_tree().process_frame
	var character_screen: CharacterScreen = world.get_node("CharacterScreen")
	var hero: Hero = GameState.active().members[0]
	# Stapelanzeige: ein- und zweistellige Stueckzahl unten rechts im Slot (Pfeile, Item 10)
	hero.set_slot("InventorySlot_14", Database.item(10), 7)
	hero.set_slot("InventorySlot_15", Database.item(10), 23)
	# Zustaende: krank und vergiftet stehen rot in der Statuszeile, das Portrait ist angeschlagen,
	# das Rechtsklick-Menue hat die Eintraege „Krankheit“ und „Gift“
	GameState.rules.conditions.make_ill(hero, Hero.Disease.NUMBSKULL)
	GameState.rules.conditions.poison(hero, Hero.Poison.ARAX)
	character_screen.open_for(hero)
	var entry_ids := character_screen.menu_entries({}).map(func(entry: Dictionary) -> int: return entry.id)
	var status_errors: bool = not character_screen._status_labels[&"diseased"].visible \
		or not character_screen._status_labels[&"poisoned"].visible \
		or not CharacterScreen.MENU_DISEASE in entry_ids or not CharacterScreen.MENU_POISON in entry_ids \
		or character_screen._portrait_rect.texture != hero.portrait_texture(true)
	print("Zustand-Check: %s" % ("ok" if not status_errors else "FEHLER"))
	var stack_errors: bool = character_screen._count_labels["InventorySlot_15"].text != "23" \
		or character_screen._count_labels["InventorySlot_14"].text != "7"
	print("Stapel-Check: %s" % ("ok" if not stack_errors else "FEHLER"))
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()

	# Funktionscheck: "Zurueck" (id 4) im Kontextmenue muss den Bildschirm
	# schliessen, die anderen Eintraege duerfen das nicht.
	character_screen._on_context_menu_id_pressed(0)
	var menu_errors := character_screen.visible != true
	character_screen._on_context_menu_id_pressed(4)
	menu_errors = menu_errors or character_screen.visible != false
	print("Kontextmenue-Check: %s" % ("ok" if not menu_errors else "FEHLER"))

	# Funktionscheck: die Pfeile neben dem Portrait blaettern durch die
	# Gruppe, in der Reihenfolge von GameState.active().members.
	character_screen.open_for(hero)
	character_screen._switch_hero(1)
	var second := GameState.active().members[1]
	var arrow_errors := character_screen._hero != second
	character_screen._switch_hero(-1)
	arrow_errors = arrow_errors or character_screen._hero != hero
	print("Pfeil-Wechsel-Check: %s" % ("ok" if not arrow_errors else "FEHLER"))
	# mit NPC-Gast: er gehört zur Runde (zurück vom ersten Helden landet beim Gast, vor vom Gast beim ersten)
	if ResourceLoader.exists(GameContent.active().npc_dir + "HELEN.tres"):
		var npc := GameState.join_npc(4)
		character_screen._switch_hero(-1)
		var npc_errors := character_screen._hero != npc
		character_screen._switch_hero(1)
		npc_errors = npc_errors or character_screen._hero != hero
		var bars := character_screen.get_node("%EnergyBars") as EnergyBars
		bars.show_hero(hero)
		var astral := bars.get_node("AstralBar") as Control
		npc_errors = npc_errors or not astral.visible or (hero.max_astral == 0 and astral.modulate.a != 0.0)
		GameState.leave_npc()
		print("Pfeil-Wechsel mit NPC, AE-Platz bleibt: %s" % ("ok" if not npc_errors else "FEHLER"))
		arrow_errors = arrow_errors or npc_errors

	# Funktionscheck: Gegenstand verschieben (Ziehen/Klick-Klick teilen sich
	# denselben Code, siehe character_screen.gd) - Rucksackslot 0 auf einen
	# leeren Rucksackslot legen, tauscht korrekt und schreibt direkt in
	# Hero.backpack; danach zurücktauschen, damit der Screenshot unten die
	# unveränderte Ausgangslage zeigt.
	var source_slot := {"kind": "backpack", "slot": "InventorySlot_0"}
	var target_slot := {"kind": "backpack", "slot": "InventorySlot_5"}
	var moved_item: Item = hero.backpack.get(source_slot.slot)
	var move_errors := moved_item == null or hero.backpack.get(target_slot.slot) != null
	if not move_errors:
		character_screen._carry_pick_up(source_slot)
		character_screen._carry_place(target_slot)
		move_errors = hero.backpack.get(source_slot.slot) != null \
			or hero.backpack.get(target_slot.slot) != moved_item
		character_screen._carry_pick_up(target_slot)
		character_screen._carry_place(source_slot)
		move_errors = move_errors \
			or hero.backpack.get(source_slot.slot) != moved_item \
			or hero.backpack.get(target_slot.slot) != null
	print("Verschieben-Check: %s" % ("ok" if not move_errors else "FEHLER"))

	# Funktionscheck: Abbrechen (Rechtsklick waehrend des Tragens) laesst
	# den Gegenstand am Ursprungsplatz.
	var body_slot := {"kind": "body", "slot": "03_HandRSlot"}
	var body_item: Item = hero.body.get(body_slot.slot)
	var cancel_errors := body_item == null
	if not cancel_errors:
		character_screen._carry_pick_up(body_slot)
		character_screen._carry_cancel()
		cancel_errors = hero.body.get(body_slot.slot) != body_item
	print("Abbrechen-Check: %s" % ("ok" if not cancel_errors else "FEHLER"))
	# Tragen über den gelben Pfeilen: Zeiger bleibt der Gegenstand (keine Hand), der kleine Pfeil blinkt darüber
	var cursor_errors := body_item == null
	if not cursor_errors:
		var arrow: TextureButton = character_screen.get_node("%ArrowRight")
		var hand_before := arrow.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND
		character_screen._carry_pick_up(body_slot)
		var plain_while_carrying := arrow.mouse_default_cursor_shape == Control.CURSOR_ARROW
		character_screen._on_arrow_hover(1)
		var blinking: bool = character_screen._arrow_shown and not character_screen._arrow_blink.is_stopped()
		character_screen._blink_carry_arrow()
		var toggled: bool = not character_screen._arrow_shown
		character_screen._on_arrow_hover(-1)
		character_screen._carry_cancel()
		cursor_errors = not (hand_before and plain_while_carrying and blinking and toggled
			and arrow.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND)
	print("Zeiger-über-Pfeil-Check: %s" % ("ok" if not cursor_errors else "FEHLER"))

	var path := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_error := image.save_png(path)
	print("CharacterScreen-Screenshot: %s (%s, %dx%d)"
		% [path, "ok" if save_error == OK else "FEHLER %d" % save_error,
		   image.get_width(), image.get_height()])
	var inventory_errors := await _check_inventory(character_screen)
	inventory_errors = await _check_status_gap(character_screen) or inventory_errors
	inventory_errors = await _check_hover(character_screen) or inventory_errors
	inventory_errors = await _check_advancement(character_screen) or inventory_errors
	inventory_errors = await _check_pages(character_screen) or inventory_errors
	inventory_errors = await _check_equip_animation(character_screen) or inventory_errors
	inventory_errors = await _check_number_input() or inventory_errors
	inventory_errors = await _check_switch_keys(character_screen) or inventory_errors
	inventory_errors = await _check_slot_marks(character_screen) or inventory_errors
	inventory_errors = await _check_split(character_screen) or inventory_errors
	inventory_errors = await _check_long_question() or inventory_errors
	inventory_errors = await _check_loot(character_screen) or inventory_errors
	inventory_errors = await _check_life_astral_slider(character_screen) or inventory_errors
	inventory_errors = await _check_keyring(character_screen) or inventory_errors
	var all_ok := save_error == OK and not menu_errors and not arrow_errors \
		and not move_errors and not cancel_errors and not stack_errors and not status_errors \
		and not inventory_errors and not cursor_errors
	get_tree().quit(0 if all_ok else 1)


## Inventar (Wunsch vom 15.10.2026): Uebergabe an den naechsten Helden mit dem Gegenstand in der
## Hand, Slot-Regel mit Meldung, Stapel zusammenlegen, Anschauen. Liefert true bei einem Fehler.
func _check_inventory(screen: CharacterScreen) -> bool:
	var errors := false
	var giver: Hero = GameState.active().members[0]
	var taker: Hero = GameState.active().members[1]
	screen.open_for(giver)
	var dagger := Database.item(14)
	giver.set_slot("InventorySlot_10", dagger)
	taker.set_slot("InventorySlot_10", null)
	var giver_load := giver.carried_weight()
	var taker_load := taker.carried_weight()
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_10"})
	screen._switch_hero(1)
	await screen._carry_place({"kind": "backpack", "slot": "InventorySlot_10"})
	var handed := taker.item_at("InventorySlot_10") == dagger and giver.item_at("InventorySlot_10") == null \
		and giver.carried_weight() == giver_load - dagger.weight_ounces \
		and taker.carried_weight() == taker_load + dagger.weight_ounces
	print("Uebergabe-Check: %s" % ("ok" if handed else "FEHLER"))
	errors = errors or not handed

	# ein Dolch passt nicht auf den Kopf: Meldung GLOBL 244, alles bleibt, wie es war
	var head_before := taker.item_at("00_HeadSlot")
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_10"})
	screen._carry_place({"kind": "body", "slot": "00_HeadSlot"})
	await get_tree().process_frame
	var refused := taker.item_at("00_HeadSlot") == head_before and taker.item_at("InventorySlot_10") == dagger \
		and screen._carry_item == null and screen._question_open
	_close_popups()
	await get_tree().process_frame
	print("Slot-Regel-Check: %s" % ("ok" if refused else "FEHLER"))
	errors = errors or not refused

	# Stapel zusammenlegen: 7 + 23 Pfeile -> 30 auf dem Ziel
	screen._show_hero(giver)
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_14"})
	await screen._carry_place({"kind": "backpack", "slot": "InventorySlot_15"})
	var merged := giver.count_at("InventorySlot_15") == 30 and giver.item_at("InventorySlot_14") == null
	print("Zusammenlegen-Check: %s" % ("ok" if merged else "FEHLER"))
	errors = errors or not merged

	# Rechtsklick: das Menue erscheint ueberall im Bildschirm (nicht nur ueber dem Hintergrund)
	screen._show_hero(giver)
	var missed: Array[Vector2] = []
	for y in range(20, 360, 40):
		for x in range(20, 640, 60):
			await _click(Vector2(x, y), MOUSE_BUTTON_RIGHT)
			if not screen.menu_open or _menu_popup() == null:
				missed.append(Vector2(x, y))
			screen.close_context_menu()
			await get_tree().process_frame
	print("Rechtsklick-Check: %s" % ("ok" if missed.is_empty() else "FEHLER, kein Menue bei %s" % [missed]))
	errors = errors or not missed.is_empty()
	# Das Menü beginnt wie ein Kontextmenü mit der linken oberen Ecke an der Maus
	await _click(Vector2(200, 100), MOUSE_BUTTON_RIGHT)
	await _frames(3)
	var menu := _menu_popup()
	var at_mouse := menu != null and menu.position.distance_to(Vector2(200, 100)) <= 1.0
	print("Menue-an-der-Maus-Check: %s" % ("ok" if at_mouse else "FEHLER (%s)" % [str(menu.position) if menu != null else "kein Menue"]))
	errors = errors or not at_mouse
	# Linksklick daneben schließt das Menü und tut sonst nichts (Playtest 21.12.2026)
	await _click(Vector2(330, 300), MOUSE_BUTTON_LEFT)
	await _frames(3)
	var click_away := not screen.menu_open and _menu_popup() == null and screen.visible
	print("Linksklick-daneben-Check: %s" % ("ok" if click_away else "FEHLER"))
	errors = errors or not click_away
	screen.close_context_menu()
	await _frames(2)
	# „Ggst. anschauen“ auf einem Gegenstand, „Zurück zum Spiel“ statt „Zurück“ (Playtest 21.12.2026)
	giver.set_slot("InventorySlot_13", Database.item(4))   # Messer
	var item_menu := screen.menu_entries({"kind": "backpack", "slot": "InventorySlot_13"})
	var plain_menu := screen.menu_entries({})
	screen._context_slot = {"kind": "backpack", "slot": "InventorySlot_13"}
	screen._on_context_menu_id_pressed(CharacterScreen.MENU_LOOK)
	await _frames(2)
	var looked := ""
	for child in Ui.get_children():
		if child is PopupList and child.visible:
			looked = (child as PopupList).title_text()
			(child as PopupList).chosen.emit(-1)
	await _frames(2)
	var look_ok: bool = item_menu[0].id == CharacterScreen.MENU_LOOK and item_menu[0].text == "Ggst. anschauen" \
		and not plain_menu.any(func(entry: Dictionary) -> bool: return entry.id == CharacterScreen.MENU_LOOK) \
		and plain_menu[-1].text == "Zurück zum Spiel" and Database.item(4).item_name in looked
	print("  | ", looked.replace("\n", " / "))
	print("Anschauen-im-Menü-Check: %s" % ("ok" if look_ok else "FEHLER"))
	errors = errors or not look_ok
	# Neu geöffnet steht immer die Seite Eigenschaften (Playtest 21.12.2026)
	screen.show_page(&"skills")
	screen.close(true)
	await _frames(1)
	screen.open_for(giver)
	await _frames(2)
	var page_ok := screen._page_name == &"attributes" and not (screen.get_node("%SkillsPage") as Control).visible
	print("Seite-Eigenschaften-beim-Öffnen-Check: %s" % ("ok" if page_ok else "FEHLER"))
	errors = errors or not page_ok

	# „Ggst. benutzen“ auf einem nicht benutzbaren Gegenstand: USE 1 im Hinweisfenster, danach geht
	# der Rechtsklick weiter
	giver.set_slot("InventorySlot_13", Database.item(4))   # Messer
	screen._context_slot = {"kind": "backpack", "slot": "InventorySlot_13"}
	screen._on_context_menu_id_pressed(CharacterScreen.MENU_USE)
	await _frames(2)
	var message := ""
	for child in Ui.get_children():
		if child is PopupList:
			message = (child as PopupList).title_text()
	print("  | ", message)
	await _click(Vector2(320, 180), MOUSE_BUTTON_LEFT)   # Hinweis per Klick schliessen
	await _frames(2)
	await _click(Vector2(500, 200), MOUSE_BUTTON_RIGHT)
	var usable_ok := message == "Ein Messer kann nicht benutzt werden." and screen.menu_open
	# Rechtsklick-Menü im Stil aller Menüs (PopupList mit 9-Patch), Bild nach screens/character_screen_menu.png
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/character_screen_menu.png"))
	print("Benutzen-Check: %s" % ("ok" if usable_ok else "FEHLER"))
	errors = errors or not usable_ok
	# „Zurück zum Spiel“ bei offenem Rechtsklick-Menü: das Menü geht mit; Bild nach screens/character_screen_menu_closed.png
	(screen.get_node("%BackButton") as Button).pressed.emit()
	await _frames(3)
	var menu_gone := not screen.visible and not screen.menu_open \
		and not Ui.get_children().any(func(node: Node) -> bool: return node is PopupList and node.visible)
	await _shot("res://../screens/character_screen_menu_closed.png")
	print("Menü-mit-Zurück-Check: %s" % ("ok" if menu_gone else "FEHLER"))
	errors = errors or not menu_gone

	var text := GameState.rules.items.examine(giver, Database.item(1))
	print("Anschauen: ", text.replace("\n", " / "))
	var examined := text.contains(Database.item(1).item_name) and text.contains("80")
	print("Anschauen-Check: %s" % ("ok" if examined else "FEHLER"))
	return errors or not examined


## Bedienfelder (Mockup vom 11.11.2026): Umrandung und Tooltip über AT, gewählter Gegenstand mit Gegenstand in der
## Hand, Klick auf den Durst-Balken; Bilder nach screens/character_screen_hover.png und _carry.png. true bei Fehler.
func _check_hover(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active().members[0]
	screen.open_for(hero)
	await _frames(3)
	var at: Control = screen.get_node("%ATBox")
	screen._update_hover(at.get_global_rect().get_center())
	await get_tree().create_timer(0.8).timeout
	var tip: HoverTooltip = screen.get_node("%Tooltip")
	var frame: HoverFrame = screen.get_node("%HoverFrame")
	var hover_ok := frame.visible and tip.visible and tip._label.text.contains(str(hero.ready_attack()))
	print("  | ", tip._label.text.replace("\n", " / "))
	await _shot("res://../screens/character_screen_hover.png")
	print("Umrandung-Tooltip-Check: %s" % ("ok" if hover_ok else "FEHLER"))
	# Gegenstand in der Hand, Maus über einem anderen: „Messer (Schwert in Hand)“
	var source := ""
	var other := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) != null:
			if source.is_empty():
				source = slot_name
			elif other.is_empty() and hero.item_at(slot_name) != hero.item_at(source):
				other = slot_name
	var carry_ok := not other.is_empty()
	if carry_ok:
		screen._carry_pick_up({"kind": "backpack", "slot": source})
		var panel: Control = screen._panel_for("backpack", other)
		screen._update_hover(panel.get_global_rect().get_center())
		await _frames(3)
		var text: String = screen._item_name.get_text()
		print("  | ", text)
		carry_ok = text.begins_with(hero.item_at(other).item_name) and text.contains("in Hand)") and frame.visible
		await _shot("res://../screens/character_screen_carry.png")
		screen._carry_cancel()
	print("Gegenstand-in-Hand-Check: %s" % ("ok" if carry_ok else "FEHLER"))
	# Klick auf den Durst-Balken: Stufentext im Hinweisfenster
	hero.thirst = 55
	screen._click_target("thirst")
	await _frames(2)
	var shown := ""
	for child in Ui.get_children():
		if child is PopupList:
			shown = (child as PopupList).title_text()
	_close_popups()
	await _frames(2)
	hero.thirst = 0
	var thirst_ok := not shown.is_empty() and shown == screen._need_text(screen.thirst_texts, 55)
	print("Durst-Klick-Check: %s (%s)" % ["ok" if thirst_ok else "FEHLER", shown])
	screen._clear_hover()
	var bars_ok := await _check_need_bars(screen, hero)
	var load_ok := await _check_load_limit(screen)
	return not (hover_ok and carry_ok and thirst_ok and bars_ok and load_ok)


## PT62: ein Held an seiner Höchstlast nimmt im Inventar nichts von einem anderen Helden (GLOBLTXT 257), sonst geht es
func _check_load_limit(screen: CharacterScreen) -> bool:
	var members := GameState.active_heroes()
	var giver: Hero = members[0]
	var taker: Hero = members[1]
	var source := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if giver.item_at(slot_name) != null:
			source = slot_name
			break
	var free := ""
	for slot_name in Hero.BACKPACK_SLOTS:
		if taker.item_at(slot_name) == null:
			free = slot_name
			break
	if source.is_empty() or free.is_empty():
		print("Last-Check: FEHLER (keine Plätze)")
		return false
	var item := giver.item_at(source)
	var saved_kk: int = taker.attributes["KK"]
	taker.attributes["KK"] = 0   # Höchstlast 0: schon erreicht
	screen._show_hero(giver)
	screen._carry_pick_up({"kind": "backpack", "slot": source})
	screen._show_hero(taker)
	screen._carry_place({"kind": "backpack", "slot": free})
	await _frames(3)
	var shown := ""
	for child in Ui.get_children():
		if child is PopupList:
			shown = (child as PopupList).title_text()
	_close_popups()
	await _frames(2)
	var blocked := giver.item_at(source) == item and taker.item_at(free) == null and shown.contains(taker.character_name)
	taker.attributes["KK"] = saved_kk
	screen._show_hero(giver)
	screen._carry_pick_up({"kind": "backpack", "slot": source})
	screen._show_hero(taker)
	screen._carry_place({"kind": "backpack", "slot": free})
	await _frames(3)
	var moved := taker.item_at(free) == item
	if moved:   # zurück
		giver.set_slot(source, item, taker.count_at(free))
		taker.set_slot(free, null)
	screen._show_hero(giver)
	print("Last-Check: %s (gesperrt %s „%s“, sonst übergeben %s)" % ["ok" if blocked and moved else "FEHLER", blocked, shown, moved])
	return blocked and moved


## PT60/PT61: Balken mit dunklem Grund über die ganze Höhe und hellem Stand; Wasserschlauch auf dem Durstbalken trinkt,
## Proviant auf dem Hungerbalken isst, Proviant auf dem Durstbalken tut nichts. Bild character_screen_needs.png
func _check_need_bars(screen: CharacterScreen, hero: Hero) -> bool:
	hero.thirst = 60
	hero.hunger = 70
	screen._refresh()
	await _frames(2)
	var fill: ColorRect = screen.get_node("%ThirstFill")
	var level: ColorRect = screen.get_node("%ThirstLevel")
	var look_ok := fill.size.y > level.size.y * 2.0 and level.size.y > 0
	await _shot("res://../screens/character_screen_needs.png")
	var water: Item = load("res://assets/nlt/items/030 - Wasserschlauch.tres")
	var food: Item = load("res://assets/nlt/items/045 - Proviantpaket.tres")
	var results: Array[bool] = []
	for case in [[food, "%ThirstBar", false], [water, "%ThirstBar", true], [food, "%HungerBar", true]]:
		var item: Item = (case[0] as Item).duplicate()
		var slot := ""
		for slot_name in Hero.BACKPACK_SLOTS:
			if hero.item_at(slot_name) == null:
				slot = slot_name
				break
		hero.set_slot(slot, item, 1)
		var before := [hero.thirst, hero.hunger]
		screen._refresh()
		screen._carry_pick_up({"kind": "backpack", "slot": slot})
		screen._drop_on_zone((screen.get_node(case[1]) as Control).get_global_rect().get_center())
		await _frames(2)
		_close_popups()
		await _frames(2)
		var changed: bool = [hero.thirst, hero.hunger] != before
		results.append(changed == case[2])
		if screen._carry_item != null:
			screen._carry_cancel()
		if hero.item_at(slot) == item:
			hero.set_slot(slot, null)
	hero.thirst = 0
	hero.hunger = 0
	screen._refresh()
	print("Balken-Check: %s (Aussehen %s, Ziehen %s)" % ["ok" if look_ok and results.all(func(r: bool) -> bool: return r)
		else "FEHLER", look_ok, results])
	return look_ok and results.all(func(r: bool) -> bool: return r)


## Stufenaufstieg im Inventar: AP-Gewinn steigt sofort auf (Meldung CMASK 75), Plus/Minus und blinkende Pfeile,
## Schließen fragt nach (Nein bleibt offen), nach der Computerverteilung keine Zeichen mehr. Bild nach
## screens/character_screen_advancement.png. true bei Fehler.
func _check_advancement(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active().members[0]
	GameState.game_mode = GameState.GameMode.ADVANCED
	hero.level = 1
	hero.adventure_points = 0
	hero.adventure_points = 120
	await _frames(3)
	var message := ""
	for child in Ui.get_children():
		if child is PopupList:
			message = (child as PopupList).title_text()
	_close_popups()
	await _frames(2)
	screen.open_for(hero)
	await _frames(3)
	var marks := 0
	for abbr in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES + ["LE", "AE"]:
		marks += 1 if screen._mark_shown(abbr) else 0
	var arrows: Control = screen.get_node("%LevelUpArrows")
	var shown_ok := hero.level == 2 and message.contains(hero.character_name.capitalize()) and marks >= 8 \
		and arrows.visible and screen._mark_shown("LE") and not screen._mark_shown("AE")
	print("  | ", message.replace("\n", " / "), " – Zeichen: ", marks)
	await _shot("res://../screens/character_screen_advancement.png")
	print("Stufenaufstieg-Anzeige-Check: %s" % ("ok" if shown_ok else "FEHLER"))
	# Schließen mit offenen Schritten: Rückfrage, „Nein“ lässt den Bildschirm offen
	screen.close()
	await _frames(2)
	var question := ""
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			question = (child.get_node("%Question") as RichTextLabel).get_parsed_text() if child.has_node("%Question") else "?"
			(child.get_node("%No") as Button).pressed.emit()
	await _frames(3)
	print("  | ", question.replace("\n", " / "))
	var close_ok := screen.visible and not question.is_empty()
	print("Schließen-Warnung-Check: %s" % ("ok" if close_ok else "FEHLER"))
	# Knopf „Computer verteilt“ (PT41): sichtbar bei offenem Aufstieg, fragt nach und verteilt alles
	var auto: Button = screen.get_node("%AutoButton")
	var auto_shown := auto.visible
	auto.pressed.emit()
	await _frames(2)
	for child in Ui.get_children():
		if child is PopupToggles and not child.is_queued_for_deletion():
			await _shot("res://../screens/character_screen_auto.png")
			(child as PopupToggles).answered.emit(true)
	await _frames(3)
	hero.skill_increases = 0
	hero.spell_increases = 0
	screen._refresh()
	print("Computer-verteilt-Knopf-Check: %s" % ("ok" if auto_shown and not auto.visible else "FEHLER"))
	close_ok = close_ok and auto_shown and not auto.visible
	marks = 0
	for abbr in Character.ATTRIBUTES + Hero.NEGATIVE_ATTRIBUTES + ["LE", "AE"]:
		marks += 1 if screen._mark_shown(abbr) else 0
	var done_ok := marks == 0 and not arrows.visible
	screen.close()
	await _frames(2)
	done_ok = done_ok and not screen.visible
	print("Stufenaufstieg-fertig-Check: %s" % ("ok" if done_ok else "FEHLER"))
	return not (shown_ok and close_ok and done_ok)


## Talent- und Zauberseite: Kampf als eigener Reiter, die übrigen Talente auf dem zweiten, Zauber mit Reitern,
## Plus-Zeichen bei Versuchen, Tooltip, „Übrig“ nach einem gesteigerten Kampftalent und Verteilen mit dem Plus. Bilder
## nach screens/character_screen_skills.png, _combat.png, _combat_open.png und _spells.png.
func _check_pages(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active().members[0]
	hero.skill_increases = 5
	hero.level_skill_counters.clear()
	screen.open_for(hero)
	screen.show_page(&"skills")
	await _frames(4)
	var page: SkillListPage = screen.get_node("%SkillsPage")
	var count_rows := func() -> int:
		return page.targets().filter(func(t: Dictionary) -> bool: return t.key.begins_with("skill:")).size()
	var combat_rows: int = count_rows.call()
	var plus := page.can_increase("Schwerter")
	var tip := screen._tooltip_for("skill:Schwerter")
	print("  | Talente: Kampf %d Zeilen, %d Seite(n); %s" % [combat_rows, page.page_count(), tip.replace("\n", " / ")])
	await _shot("res://../screens/character_screen_combat.png")
	page.show_page(1)
	await _frames(2)
	var rows: int = count_rows.call()
	await _shot("res://../screens/character_screen_skills.png")
	var skills_ok := page.visible and combat_rows == 9 and rows == 43 and page.page_count() == 2 and plus \
		and tip.contains("Schwerter") and not (screen.get_node("%BodyViewContainer") as Control).visible
	print("Talentseite-Check: %s" % ("ok" if skills_ok else "FEHLER"))
	skills_ok = await _check_hidden_slots(screen, page) and skills_ok
	# „Übrig“: ein gelungener Punkt in Schwertern wird offen (rot), das Plus neben PA legt ihn auf die Parade (grün)
	page.show_page(0)
	await _frames(2)
	var attack: int = hero.attack_values.get("Schwerter", 0)
	var parry: int = hero.parry_values.get("Schwerter", 0)
	hero.skills["Schwerter"] = hero.skills.get("Schwerter", 0) + 1
	hero.attack_values["Schwerter"] = attack + 1
	GameState.rules.creation.open_weapon_point(hero, Hero.WeaponType.SWORDS)
	screen._refresh()
	await _frames(2)
	var open_label: Label = null
	var to_parry: TextureButton = null
	for target in page.targets():
		if target.key == "skill:Schwerter":
			open_label = (target.control as Node).get_node("Open")
			to_parry = (target.control as Node).get_node("ToParry")
	var open_ok := open_label != null and open_label.text == "1" \
		and open_label.get_theme_color(&"font_color") == WeaponPoints.RED and to_parry.modulate.a == 1.0 \
		and screen._open_steps_text(hero).contains("AT/PA")
	await _shot("res://../screens/character_screen_combat_open.png")
	# Schließen mit übrigen Punkten fragt nach; Bild nach screens/character_screen_close_open.png
	var close_answers := []
	var closing := func() -> void: close_answers.append(await screen._confirm_close())
	closing.call()
	await _frames(3)
	var close_text := ""
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			close_text = (child.get_node("%Question") as RichTextLabel).get_parsed_text()
			await _shot("res://../screens/character_screen_close_open.png")
			(child as PopupQuestion).answered.emit(false)
	await _frames(2)
	open_ok = open_ok and close_text.contains("1 AT/PA-Punkte") and close_answers == [false]
	to_parry.pressed.emit()
	await _frames(2)
	var point_ok: bool = open_ok and hero.attack_values["Schwerter"] == attack and hero.parry_values["Schwerter"] == parry + 1 \
		and hero.open_weapon_total() == 0 and open_label.text == "0" \
		and open_label.get_theme_color(&"font_color") == WeaponPoints.GREEN and to_parry.modulate.a == 0.0
	# Das Minus nimmt den Punkt wieder weg, danach lässt er sich auf die Attacke legen; ältere Punkte bleiben
	var rules := GameState.rules.advancement
	var from_parry: TextureButton = to_parry.get_parent().get_node("FromParry")
	var from_attack: TextureButton = to_parry.get_parent().get_node("FromAttack")
	point_ok = point_ok and from_parry.modulate.a == 1.0 and from_attack.modulate.a == 0.0
	await _shot("res://../screens/character_screen_combat_minus.png")
	from_parry.pressed.emit()
	await _frames(2)
	point_ok = point_ok and hero.parry_values["Schwerter"] == parry and hero.open_weapon_total() == 1 and from_parry.modulate.a == 0.0
	(to_parry.get_parent().get_node("ToAttack") as TextureButton).pressed.emit()
	await _frames(2)
	point_ok = point_ok and hero.attack_values["Schwerter"] == attack + 1 and from_attack.modulate.a == 1.0 \
		and not rules.can_take_weapon_point(hero, Hero.WeaponType.SWORDS, false) \
		and not rules.can_take_weapon_point(hero, Hero.WeaponType.AXES, true)
	print("AT/PA-Übrig-Check: %s" % ("ok" if point_ok else "FEHLER"))
	# Erinnerung nur für den gezeigten Helden
	var other: Hero = GameState.active_heroes()[1]
	hero.open_attribute_raises += 1
	screen._show_hero(other)
	var quiet: bool = await screen._confirm_close()
	point_ok = point_ok and quiet
	print("Erinnerung-nur-Gezeigter-Check: %s" % ("ok" if quiet else "FEHLER"))
	hero.open_attribute_raises -= 1
	screen._show_hero(hero)
	screen.show_page(&"skills")
	hero.skill_increases = 0
	# Zauber: ein Zauberkundiger der Gruppe
	var caster: Hero = null
	for member in GameState.active_heroes():
		if member.is_spellcaster():
			caster = member
	var spells_ok := caster != null
	if spells_ok:
		screen._show_hero(caster)
		screen.show_page(&"spells")
		await _frames(4)
		var spells: SkillListPage = screen.get_node("%SpellsPage")
		print("  | Zauber: %d Seite(n)" % spells.page_count())
		await _shot("res://../screens/character_screen_spells.png")
		spells_ok = spells.visible and spells.page_count() >= 1 and screen._tooltip_for("spell:Fulminictus").contains("Fulminictus")
		# Mit offenem Aufstieg (Plus-Zeichen, Knopf „Computer verteilt“ in der rechten Spalte): Bild
		# screens/character_screen_spells_level.png; die Liste bleibt im Hintergrund
		var caster_level := caster.level
		caster.level = maxi(2, caster_level)
		caster.spell_increases = 5
		caster.skill_increases = 5
		screen._refresh()
		await _frames(3)
		await _shot("res://../screens/character_screen_spells_level.png")
		var auto: Button = screen.get_node("%AutoButton")
		var journal: Control = screen.get_node("%Journal")
		var paper := spells.get_global_rect()
		var attempts_label: Label = spells.get_node("%Attempts")
		var inside := attempts_label.visible and attempts_label.get_global_rect().end.x <= paper.end.x
		for target in spells.targets():
			var rect: Rect2 = (target.control as Control).get_global_rect()
			if (target.control as Control).is_visible_in_tree() and rect.end.x > paper.end.x + 1:
				inside = false
		var auto_ok := auto.visible and auto.get_parent() == screen.get_node("%SpellsButton").get_parent() \
			and journal.get_global_rect().end.y <= auto.get_global_rect().position.y
		print("  | Zauber mit Aufstieg: Liste im Bereich %s, Knopf unter dem Tagebuch %s" % [inside, auto_ok])
		spells_ok = spells_ok and inside and auto_ok
		screen.show_page(&"skills")
		await _frames(3)
		await _shot("res://../screens/character_screen_skills_level.png")
		screen.show_page(&"spells")
		caster.spell_increases = 0
		caster.skill_increases = 0
		caster.level = caster_level
		screen._refresh()
	print("Zauberseite-Check: %s" % ("ok" if spells_ok else "FEHLER"))
	# Umwandeln (Magier, Profi-Modus): nach dem Aufstieg 3 Talent- in Zauberversuche, dann ist das Kontingent kleiner
	var transfer_ok := caster != null
	if transfer_ok:
		GameState.game_mode = GameState.GameMode.ADVANCED
		caster.open_transfer = 0
		caster.level = 1
		caster.adventure_points = 0
		caster.adventure_points = 100
		await _frames(3)
		_close_popups()
		await _frames(2)
		screen._show_hero(caster)
		screen.show_page(&"skills")
		await _frames(4)
		var skills_page: SkillListPage = screen.get_node("%SkillsPage")
		var allowed := caster.open_transfer
		var skills_before := caster.skill_increases
		var spells_before := caster.spell_increases
		var shown := skills_page.can_transfer() and skills_page.transfer_button().visible
		var asking := func() -> void: await screen._transfer_increases(true)
		asking.call()
		await _frames(3)
		for child in Ui.get_children():
			if child is PopupNumber:
				await _shot("res://../screens/character_screen_transfer.png")
				(child as PopupNumber).answered.emit(3)
		await _frames(3)
		print("  | Umwandeln: erlaubt %d, Talent %d → %d, Zauber %d → %d" % [allowed, skills_before,
				caster.skill_increases, spells_before, caster.spell_increases])
		transfer_ok = shown and allowed > 0 and caster.skill_increases == skills_before - 3 \
				and caster.spell_increases == spells_before + 3 and caster.open_transfer == allowed - 3
		GameState.rules.advancement.complete_automatically(caster)
		caster.skill_increases = 0
		caster.spell_increases = 0
		screen._refresh()
		transfer_ok = transfer_ok and not skills_page.transfer_button().visible
	print("Umwandeln-Check: %s" % ("ok" if transfer_ok else "FEHLER"))
	spells_ok = spells_ok and transfer_ok
	screen.show_page(&"attributes")
	return not (skills_ok and point_ok and spells_ok)


## Zeile der Zustände: ohne Zustand folgt „Größe“ im Zeilenabstand auf „Schutzgott“, mit Zustand steht sie dazwischen
func _check_status_gap(screen: CharacterScreen) -> bool:
	var hero := screen._hero
	var petrified := hero.petrified
	var diseases := hero.diseases
	var poisons := hero.poisons
	hero.diseases = hero.diseases.duplicate()
	hero.poisons = hero.poisons.duplicate()
	hero.diseases.clear()
	hero.poisons.clear()
	screen.visible = true
	var gaps: Array[float] = []
	for state: bool in [false, true]:
		hero.petrified = state
		screen._refresh()
		await _frames(3)
		gaps.append((screen.get_node("%StatHeight") as Control).global_position.y - (screen.get_node("%DeityRow") as Control).global_position.y)
		await _shot("res://../screens/character_screen_status_%d.png" % int(state))
	var line := (screen.get_node("%StatWeight") as Control).global_position.y - (screen.get_node("%StatHeight") as Control).global_position.y
	hero.petrified = petrified
	hero.diseases = diseases
	hero.poisons = poisons
	screen._refresh()
	screen.visible = false
	var ok := is_equal_approx(gaps[0], line) and gaps[1] >= gaps[0] + 8.0
	print("Zustandszeile-Check: %s (Abstände %s, Zeile %s)" % ["ok" if ok else "FEHLER", gaps, line])
	return not ok


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(path))


## F99: Klicks auf die Reiter der Talentseite nehmen nichts vom verborgenen Körper darunter auf (linke und rechte Taste)
func _check_hidden_slots(screen: CharacterScreen, page: SkillListPage) -> bool:
	var hero := screen._hero
	page.show_page(0)
	await _frames(2)
	var points: Array[Vector2] = []
	for slot: String in screen._body_icons:
		var area := screen._panel_for("body", slot).get_global_rect()
		for target in page.targets():
			var shared := area.intersection((target.control as Control).get_global_rect())
			if target.key.begins_with("page:") and shared.has_area():
				if hero.item_at(slot) == null:
					hero.set_slot(slot, Database.item(22), 1)
				points.append(shared.get_center())
				print("  | Reiter %s liegt über %s" % [target.key, slot])
	var ok := not points.is_empty()
	for point in points:
		for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			await _click(point, button)
			ok = ok and screen._carry_item == null and screen._slot_at_point(point).is_empty()
			screen.close_context_menu()
			await _frames(2)
	print("Verborgene-Plätze-Check: %s" % ("ok" if ok and page._page == 1 else "FEHLER"))
	return ok and page._page == 1


func _click(point: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = get_viewport().get_final_transform() * point
		event.global_position = event.position
		Input.parse_input_event(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## PT58: Inventar mit Beuteplätzen – Eintrag auf einen Helden ziehen, Höchstlast (GLOBLTXT 257, bleibt in der Hand, dann
## zurück in die Beute), Gegenstand eines Helden in die Beute, „Held trägt, was geht“, Schließen mit Rest fragt (Nein
## bleibt offen, Ja schließt, `loot_left`). Bild nach screens/character_screen_loot.png. true bei Fehler.
func _check_loot(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active_heroes()[0]
	screen.close(true)
	await _frames(2)
	for slot_name in ["InventorySlot_13", "InventorySlot_14", "InventorySlot_15"]:
		hero.set_slot(slot_name, null)
	var dagger := Database.item(14)
	var food := Database.item(45)
	var stacks: Array[ItemStack] = [ItemStack.of(dagger, 2), ItemStack.of(food, 5)]
	screen.open_for_loot(hero, stacks, GameState.active_heroes())
	await _frames(5)
	await _shot("res://../screens/character_screen_loot.png")
	var loot: LootPanel = screen._loot
	var shown_ok := loot.visible and loot.extended and loot.entries.size() == 3 and food.stackable
	# Eintrag 0 (Dolch) aufnehmen und auf einen freien Rucksackplatz legen
	screen._loot_click(_mouse_press(loot._slots[0].get_global_rect().get_center(), true))
	screen._carry_place({"kind": "backpack", "slot": "InventorySlot_13"})
	await _frames(2)
	var placed_ok := hero.item_at("InventorySlot_13") == dagger and loot.entries.size() == 2 and screen._carry_item == null
	# Höchstlast erreicht: der zweite Dolch bleibt in der Hand, Abbrechen legt ihn zurück
	var saved_kk: int = hero.attributes["KK"]
	hero.attributes["KK"] = 0
	screen._loot_click(_mouse_press(loot._slots[0].get_global_rect().get_center(), true))
	screen._carry_place({"kind": "backpack", "slot": "InventorySlot_14"})
	await _frames(3)
	var message := ""
	for child in Ui.get_children():
		if child is PopupList:
			message = (child as PopupList).title_text()
	_close_popups()
	await _frames(2)
	var blocked_ok := hero.item_at("InventorySlot_14") == null and screen._carry_item != null \
		and screen._carry_item.item_index == 14 and message.contains(hero.character_name)
	screen._carry_cancel()
	blocked_ok = blocked_ok and loot.entries.size() == 2
	hero.attributes["KK"] = saved_kk
	# Gegenstand des Helden in die Beute
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_13"})
	screen._loot_click(_mouse_press(loot._paper.get_global_rect().get_center(), true))
	var back_ok := hero.item_at("InventorySlot_13") == null and loot.entries.size() == 3
	# Held trägt, was geht: alles passt in die drei freien Plätze bzw. auf Stapel
	await screen._loot_give([hero])
	_close_popups()
	var give_ok := loot.entries.is_empty() and hero.has_item(14)
	# Schließen mit Rest: erst Nein, dann Ja
	var rest: Array[ItemStack] = [ItemStack.of(dagger, 1)]
	screen.open_for_loot(hero, rest)
	await _frames(2)
	screen.close()
	await _frames(3)
	var question := _question_popup()
	var asked := question != null
	if asked:
		question.answered.emit(false)
	await _frames(3)
	var stays := screen.visible
	screen.close()
	await _frames(3)
	question = _question_popup()
	if question != null:
		question.answered.emit(true)
	await _frames(3)
	var left := screen.loot_left()
	var close_ok := asked and stays and not screen.visible and left.size() == 1 and left[0].item == dagger
	for slot_name in ["InventorySlot_13", "InventorySlot_14", "InventorySlot_15"]:
		hero.set_slot(slot_name, null)
	print("Beute-Check: %s (Anzeige %s, Ablegen %s, Höchstlast %s „%s“, zurück %s, Held nimmt %s, Schließen %s)" % [
		"ok" if shown_ok and placed_ok and blocked_ok and back_ok and give_ok and close_ok else "FEHLER", shown_ok,
		placed_ok, blocked_ok, message, back_ok, give_ok, close_ok])
	return not (shown_ok and placed_ok and blocked_ok and back_ok and give_ok and close_ok)


## PT49: Zauberkundige verteilen den LE/AE-Gewinn mit dem Schieberegler (LE links, AE rechts); Bild nach
## screens/character_screen_life_astral.png. true bei Fehler.
func _check_life_astral_slider(screen: CharacterScreen) -> bool:
	var caster: Hero = null
	for hero in GameState.active_heroes():
		if hero.is_spellcaster():
			caster = hero
	if caster == null:
		print("LE/AE-Regler-Check: FEHLER (kein Zauberkundiger)")
		return true
	screen.close(true)
	await _frames(2)
	screen.open_for(caster)
	caster.open_life_astral = 1
	var life_before := caster.max_life
	var astral_before := caster.max_astral
	var run := func() -> void: await screen._gain_life_astral()
	run.call()
	await _frames(3)
	var question := _question_popup()
	if question != null:
		question.answered.emit(true)
	await _frames(4)
	var split: PopupSplit = null
	for child in Ui.get_children():
		if child is PopupSplit and child.visible:
			split = child
	var total := 0
	var labels_ok := false
	var found := split != null
	if found:
		total = split._total
		labels_ok = (split.get_node("%LeftName") as Label).text == "LE" and (split.get_node("%RightName") as Label).text == "AE" \
			and int(split.get_node("%Left").text) == floori(total / 2.0)
		await _shot("res://../screens/character_screen_life_astral.png")
		split._set_taken(total - 1)   # 1 Punkt LE, der Rest AE
		split._confirm()
	await _frames(4)
	for i in 4:
		_close_popups()
		var more := _question_popup()
		if more != null:
			more.answered.emit(false)
		await _frames(3)
	var gained := Vector2i(caster.max_life - life_before, caster.max_astral - astral_before)
	var ok := found and labels_ok and gained == Vector2i(1, total - 1)
	print("LE/AE-Regler-Check: %s (Regler %s, Beschriftung %s, %d Punkte, gewonnen %s)" % ["ok" if ok else "FEHLER",
		found, labels_ok, total, gained])
	return not ok


func _mouse_press(point: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	return event


func _question_popup() -> PopupQuestion:
	for child in Ui.get_children():
		if child is PopupQuestion and not child.is_queued_for_deletion():
			return child
	return null


func _close_popups() -> void:
	for child in Ui.get_children():
		if child is PopupList:
			print("  | ", (child as PopupList).title_text())
			(child as PopupList).chosen.emit(-1)


## Das offene Rechtsklick-Menü (eine PopupList unter `Ui`)
func _menu_popup() -> PopupList:
	for child in Ui.get_children():
		if child is PopupList and child.visible:
			return child
	return null


## Anlege-Animation: Auswahl je Platz, Gegenstand und Geschlecht, alle Dateien vorhanden; ein Helm
## auf dem Kopf öffnet das Fenster (Bild nach screens/character_screen_equip.png), ein Klick bricht ab; abgeschaltet
## keine Animation. Liefert true bei einem Fehler.
func _check_equip_animation(screen: CharacterScreen) -> bool:
	var errors := false
	var cases := [[43, "00_HeadSlot", false, "M_HELMET"], [43, "00_HeadSlot", true, "F_HELMET"],
		[171, "00_HeadSlot", false, "M_FRONTL"], [265, "00_HeadSlot", true, "F_FRONTL"], [51, "13_FootSlot", true, "F_BOOTS"],
		[1, "14_BellySlot", true, "BELT"], [1, "14_BellySlot", false, "BELT"], [1, "10_WristLSlot", false, "M_BANGLE"],
		[1, "12_FingerLSlot", true, "F_RING"], [1, "06_ThighSlot", false, "M_LEGPAD"], [49, "06_ThighSlot", false, ""],
		[1, "03_HandRSlot", false, ""], [1, "09_TorsoSlot", true, ""], [1, "05_LegsSlot", false, ""]]
	for case: Array in cases:
		var got := EquipAnimation.animation_for(case[0], case[1], case[2])
		if got != case[3]:
			print("  Anlege-Animation %s: %s statt %s" % [case.slice(0, 3), got, case[3]])
			errors = true
	for slot: String in EquipAnimation.SLOT_ANIMATIONS:
		for female in [false, true]:
			for item_index in [1, 171]:
				var animation := EquipAnimation.animation_for(item_index, slot, female)
				if not FileAccess.file_exists(AcePlayer.DIR % animation + animation + ".json"):
					print("  Anlege-Animation fehlt: %s" % animation)
					errors = true
	print("Anlege-Animation Auswahl: %s" % ("ok" if not errors else "FEHLER"))

	var hero: Hero = GameState.active().members[0]
	screen.open_for(hero)
	var head := {"kind": "body", "slot": "00_HeadSlot"}
	var before := hero.item_at(head.slot)
	hero.set_slot(head.slot, null)
	hero.set_slot("InventorySlot_11", Database.item(78))   # Lederhelm (Eisenhelm darf die Streunerin nicht)
	EquipAnimation.instant = false
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_11"})
	screen._carry_place(head)
	for i in 40:
		await get_tree().process_frame
	var shown := screen.equip_animation.is_active()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../screens/character_screen_equip.png"))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(20, 300)
	Input.parse_input_event(click)
	for i in 3:
		await get_tree().process_frame
	var aborted := not screen.equip_animation.is_active() and hero.item_at(head.slot) == Database.item(78) 		and hero.item_at("InventorySlot_11") == null and screen._carry_item == null
	# abgeschaltet: kein Fenster
	var saved := Settings.equip_animations
	Settings.equip_animations = false
	screen._carry_pick_up(head)
	screen._carry_place({"kind": "backpack", "slot": "InventorySlot_11"})
	screen._carry_pick_up({"kind": "backpack", "slot": "InventorySlot_11"})
	screen._carry_place(head)
	var off := not screen.equip_animation.is_active()
	Settings.equip_animations = saved
	EquipAnimation.instant = true
	hero.set_slot(head.slot, before)
	hero.set_slot("InventorySlot_11", null)
	print("Anlege-Animation Fenster, Abbruch per Klick, Schalter: %s" % ("ok" if shown and aborted and off else
		"FEHLER (gezeigt %s, abgebrochen %s, aus %s)" % [shown, aborted, off]))
	return errors or not (shown and aborted and off)


## Zahleneingabe (PT12): Vorgabe markiert, Tippen über der Obergrenze bleibt bei ihr, Enter liefert die Zahl
func _check_number_input() -> bool:
	Ui.next_number_preset = 15
	var result := [Ui.CANCELLED]
	var asking := func() -> void: result[0] = await Ui.number("Wie viele?", 1, 20)
	asking.call()
	await _frames(3)
	var popup: PopupNumber = null
	for child in Ui.get_children():
		if child is PopupNumber:
			popup = child
	var field: LineEdit = popup.get_node("%Input") if popup != null else null
	var preset_ok := field != null and field.text == "15" and field.has_selection()
	if field != null:
		field.text = "99"
		field.text_changed.emit("99")
	var capped_ok := field != null and field.text == "20"
	if field != null:
		field.text_submitted.emit(field.text)
	await _frames(2)
	var errors: bool = not (preset_ok and capped_ok and result[0] == 20 and Ui.next_number_preset == Ui.CANCELLED)
	print("Zahleneingabe-Check: %s (Vorgabe %s, gekappt %s, Ergebnis %d)" % ["ok" if not errors else "FEHLER",
		preset_ok, capped_ok, result[0]])
	return errors


## Heldenwechsel per Tastatur (PT21): Pfeil rechts/links, Ziffer 2 = zweites Portrait, Ziffer 7 ohne Helden: nichts
func _check_switch_keys(screen: CharacterScreen) -> bool:
	var members := GameState.active_heroes()
	var was_visible := screen.visible
	screen.open_for(members[0])
	await _frames(2)
	var press := func(keycode: Key) -> void:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.pressed = true
		get_viewport().push_input(ev)
	press.call(KEY_RIGHT)
	await _frames(2)
	var right_ok := screen._hero == members[1 % members.size()]
	press.call(KEY_LEFT)
	await _frames(2)
	var left_ok := screen._hero == members[0]
	press.call(KEY_2)
	await _frames(2)
	var digit_ok := screen._hero == members[1 % members.size()]
	press.call(KEY_7)
	await _frames(2)
	var missing_ok := members.size() >= 7 or screen._hero == members[1 % members.size()]
	var errors: bool = not (right_ok and left_ok and digit_ok and missing_ok)
	print("Heldenwechsel-Tasten-Check: %s (rechts %s, links %s, Ziffer %s, ohne Helden %s)" % ["ok" if not errors
		else "FEHLER", right_ok, left_ok, digit_ok, missing_ok])
	if not was_visible:
		screen.close(true)
	return errors


## Gegenstand in der Hand: passende Körperplätze blau (darf anlegen) bzw. rot (darf nicht), sonst keine Marke (PT18)
func _check_slot_marks(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active_heroes()[0]
	var was_visible := screen.visible
	screen.open_for(hero)
	await _frames(2)
	# eine Waffe, die der Held benutzen darf, und eine, die er nicht darf (sofern es eine gibt)
	var allowed: Item = null
	var forbidden: Item = null
	for index in range(0, 120):
		var item := Database.item(index)
		if item is Weapon:
			if hero.can_use_item(item) and allowed == null:
				allowed = item
			elif not hero.can_use_item(item) and forbidden == null:
				forbidden = item
	var errors := false
	var marks := func(item: Item) -> Array:
		screen.carry_new_item(item)
		var colors := []
		for slot_name: String in Hero.BODY_SLOTS:
			var box := screen._panel_for("body", slot_name).get_theme_stylebox("panel") as StyleBoxFlat
			if box == screen._allowed_style or box == screen._forbidden_style:
				colors.append([slot_name, box == screen._allowed_style])
		screen._carry_cancel()
		return colors
	var allowed_marks: Array = marks.call(allowed)
	if DisplayServer.get_name() != "headless" and forbidden != null:
		screen.carry_new_item(forbidden)
		await _frames(3)
		get_viewport().get_texture().get_image().save_png(
				ProjectSettings.globalize_path("res://../screens/character_screen_slot_marks.png"))
		screen._carry_cancel()
	var hands_ok := allowed_marks.size() == 2 and allowed_marks.all(func(m: Array) -> bool:
		return m[0] in Hero.HANDS and m[1])
	var forbidden_ok := true
	if forbidden != null:
		var forbidden_marks: Array = marks.call(forbidden)
		forbidden_ok = forbidden_marks.size() == 2 and forbidden_marks.all(func(m: Array) -> bool: return not m[1])
	var food_ok := (marks.call(Database.item(30)) as Array).is_empty()   # Wasserschlauch
	var cleared_ok := screen._slot_mark_panels.is_empty()
	errors = not (hands_ok and forbidden_ok and food_ok and cleared_ok)
	print("Platzmarken-Check: %s (erlaubt %s, verboten %s %s, Essen ohne %s, danach leer %s)" % [
		"ok" if not errors else "FEHLER", hands_ok, forbidden_ok, forbidden != null, food_ok, cleared_ok])
	if not was_visible:
		screen.close(true)
	return errors


## Stapel teilen: Eintrag im Rechtsklick-Menü; Shift+Klick mit Stapel an der Maus legt nur einen Teil ab (PT22)
func _check_split(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active_heroes()[0]
	var was_visible := screen.visible
	screen.open_for(hero)
	await _frames(2)
	var stack_slot := ""
	var empty_slot := ""
	for slot_name: String in Hero.BACKPACK_SLOTS:
		if stack_slot.is_empty() and hero.count_at(slot_name) > 1:
			stack_slot = slot_name
		elif empty_slot.is_empty() and hero.item_at(slot_name) == null:
			empty_slot = slot_name
	if stack_slot.is_empty() or empty_slot.is_empty():
		print("Stapel-Check: FEHLER (kein Stapel bzw. kein freies Feld)")
		return true
	var item := hero.item_at(stack_slot)
	var total := hero.count_at(stack_slot)
	var menu_ok := screen.menu_entries({"kind": "backpack", "slot": stack_slot}).any(
			func(entry: Dictionary) -> bool: return entry.id == CharacterScreen.MENU_SPLIT)
	screen._carry_pick_up({"kind": "backpack", "slot": stack_slot})
	screen._place_part({"kind": "backpack", "slot": empty_slot})
	await _frames(3)
	var popup: Node = null
	for child in Ui.get_children():
		if child.has_signal(&"answered") and str(child.name).begins_with("PopupSplit"):
			popup = child
	var asked := popup != null
	if asked:
		popup.answered.emit(1)
	await _frames(3)
	var placed_ok := hero.item_at(empty_slot) == item and hero.count_at(empty_slot) == 1
	var rest_ok := screen._carry_item == item and screen._carry_count == total - 1 \
			and hero.count_at(stack_slot) == total - 1
	screen._carry_cancel()
	var back_ok := hero.count_at(stack_slot) == total - 1
	# aufräumen: wieder zusammenlegen
	hero.set_slot(stack_slot, item, total)
	hero.set_slot(empty_slot, null, 0)
	var errors: bool = not (menu_ok and asked and placed_ok and rest_ok and back_ok)
	print("Stapel-Check: %s (Menü %s, Frage %s, abgelegt %s, Rest an der Maus %s, zurück %s)" % [
		"ok" if not errors else "FEHLER", menu_ok, asked, placed_ok, rest_ok, back_ok])
	if not was_visible:
		screen.close(true)
	return errors


## Sehr lange Ja/Nein-Fragen bleiben im Bildschirm und scrollen (PT28)
func _check_long_question() -> bool:
	var text := ""
	for i in 30:
		text += "Zeile %d einer sehr langen Frage zu den Steigerungsversuchen. " % (i + 1)
	var done := [false, false]
	var ask := func() -> void:
		done[1] = await Ui.confirm(text)
		done[0] = true
	ask.call()
	await _frames(4)
	var popup: PopupQuestion = null
	for child in Ui.get_children():
		if child is PopupQuestion:
			popup = child
	var fits := popup != null and popup.size.y <= Ui.QUESTION_MAX_HEIGHT + 1 and popup.position.y >= 0
	var scrolls := popup != null and (popup.get_node("%Question") as RichTextLabel).scroll_active
	if popup != null and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
				ProjectSettings.globalize_path("res://../screens/long_question.png"))
	if popup != null:
		popup.answered.emit(true)
	await _frames(2)
	var errors: bool = not (fits and scrolls and done[0] and done[1])
	print("Lange-Frage-Check: %s (passt %s, scrollt %s, Antwort %s)" % ["ok" if not errors else "FEHLER", fits,
		scrolls, done[1]])
	return errors


## Schlüsselbund im Inventar (Nutzerwunsch 21.12.2026): Schlüssel auf den Bund ziehen (Bund blau umrandet), Rechtsklick
## „Dem Schlüsselbund hinzufügen“, Fenster (quadratisch, Bild nach screens/character_screen_keyring.png), Schlüssel aus dem
## Fenster nehmen und ablegen, Abbrechen hängt ihn zurück, Klick daneben schließt, Hinweis beim Anschauen. true bei Fehler.
func _check_keyring(screen: CharacterScreen) -> bool:
	var hero: Hero = GameState.active_heroes()[0]
	screen.open_for(hero)
	await _frames(2)
	var free: Array[String] = []
	for slot_name: String in Hero.BACKPACK_SLOTS:
		if hero.item_at(slot_name) == null:
			free.append(slot_name)
	if free.size() < 4:
		print("Schlüsselbund-Check: FEHLER (zu wenig freie Plätze)")
		return true
	var ring_slot := free[0]
	hero.set_slot(ring_slot, Database.item(ItemCollectionsDSA2.KEYRING), 1)
	hero.set_slot(free[1], Database.item(187), 1)
	hero.set_slot(free[2], Database.item(194), 1)
	var ring_panel := screen._panel_for("backpack", ring_slot)
	screen._carry_pick_up({"kind": "backpack", "slot": free[1]})
	var blue := ring_panel.get_theme_stylebox("panel") == screen._allowed_style
	await screen._carry_place({"kind": "backpack", "slot": ring_slot})
	var dropped := hero.item_at(ring_slot).attached == [187] and hero.item_at(free[1]) == null and screen._carry_item == null
	var menu_add := screen.menu_entries({"kind": "backpack", "slot": free[2]}).any(
			func(entry: Dictionary) -> bool: return entry.id == CharacterScreen.MENU_KEY_ATTACH)
	await screen._attach_from_slot(free[2])
	var added := hero.item_at(ring_slot).attached == [187, 194] and hero.item_at(free[2]) == null
	var menu_take := screen.menu_entries({"kind": "backpack", "slot": ring_slot}).any(
			func(entry: Dictionary) -> bool: return entry.id == CharacterScreen.MENU_KEY_TAKE and not entry.disabled)
	await screen._open_keyring({"kind": "backpack", "slot": ring_slot})
	await _frames(3)
	var window := screen._keyring_window
	var opened := window.is_open() and window.keys().size() == 2 and window._grid.columns == 2
	await _shot("res://../screens/character_screen_keyring.png")
	# Schlüssel aus dem Fenster nehmen und ablegen
	screen._keyring_input(_mouse_press(window._slots[0].get_global_rect().get_center(), true))
	var taken := screen._carry_item != null and screen._carry_item.item_index == 187 \
			and hero.item_at(ring_slot).attached == [194]
	await screen._carry_place({"kind": "backpack", "slot": free[3]})
	var placed := hero.item_at(free[3]) != null and hero.item_at(free[3]).item_index == 187
	await _frames(2)
	# Abbrechen hängt den Schlüssel zurück
	screen._keyring_input(_mouse_press(window._slots[0].get_global_rect().get_center(), true))
	screen._carry_cancel()
	var returned := hero.item_at(ring_slot).attached == [194] and screen._carry_item == null
	await screen._open_keyring({"kind": "backpack", "slot": ring_slot})
	await _frames(2)
	screen._keyring_input(_mouse_press(Vector2(2, 2), true))
	var closed := not window.is_open()
	var hint := screen._examine_text(hero, hero.item_at(ring_slot), 1, ring_slot).contains(I18n.t(CharacterScreen.TEXT_KEYRING_HINT))
	for slot_name in [ring_slot, free[3]]:
		hero.set_slot(slot_name, null, 0)
	var errors: bool = not (blue and dropped and menu_add and added and menu_take and opened and taken and placed
		and returned and closed and hint)
	print("Schlüsselbund-Check: %s (blau %s, abgelegt %s, Menü %s/%s, hinzugefügt %s, Fenster %s, genommen %s, abgelegt %s, "
		% ["ok" if not errors else "FEHLER", blue, dropped, menu_add, menu_take, added, opened, taken, placed]
		+ "zurück %s, geschlossen %s, Hinweis %s)" % [returned, closed, hint])
	return errors
