extends Node
## Prüfung „Gegenstände während des Kampfes einsammeln“ (A125, `FightLoot`): geworfene Waffe landet neben dem Ziel, aufheben (3 BP),
## Weggeworfenes liegt auf dem Feld, Tote durchsuchen (5 BP) im Inventar, Absagen, Spielstand, Beute nach dem Sieg, Schalter aus.
## Bilder nach screens/pickup_*.png (echtes Rendering)
##   Godot_console --path godot res://tests/CheckFightPickup.tscn

const SCREENS := "res://../screens/"
const NEEDS_RENDERING := true
const AXE := 33
const KNIFE := 98
const SPEAR := 216
const STAR := 17
const SHIELD := 26

var errors := 0


## Beantwortet nur die Ja/Nein-Frage; das Inventar öffnet sich wie beim Spieler
class Answers extends Dialogs:
	var answer := true
	var asked: PackedStringArray = []

	func confirm(text: String) -> bool:
		asked.append(text)
		return answer


func _ready() -> void:
	Settings.persist = false
	GameState.rules.dice.set_seed(11)
	seed(4)
	await _check_all()
	await _check_switch_off()
	print("Fehler: %d" % errors)
	get_tree().quit(int(errors > 0))


func _open(fight: Dictionary = {}) -> FightScreen:
	if fight.is_empty():
		GameState.new_game()
		GameState.fill_demo_group()
	var screen: FightScreen = load("res://combat/FightScreen.tscn").instantiate()
	screen.configure({"fight": load(Database.fight_scene_path(5)), "fight_param": 2, "loot": [1, 10, 10, 33]})
	screen.enemies_act = false
	screen.notices_wait = false
	screen.notice_ms = 30
	add_child(screen)
	while screen.mode != FightScreen.Mode.MENU:
		await get_tree().process_frame
	return screen


func _close(screen: FightScreen) -> void:
	remove_child(screen)
	screen.queue_free()
	await get_tree().process_frame


func _notice_text(screen: FightScreen) -> String:
	return (screen.get_node("%Notice/Text") as Label).text


func _check_all() -> void:
	var screen := await _open()
	var loot := screen.loot
	var slot := screen.active_slot
	var hero := slot.hero
	var expected := screen.battlefield.loot + screen.extra_loot
	var given := loot.left_over()
	expected.sort()
	given.sort()
	_expect(not expected.is_empty() and given == expected, "alle Beute ist auf die Gegner verteilt (%s)" % [given])
	_expect(not loot.anything_there(), "am Anfang liegt nichts herum")

	# geworfene Waffen landen neben dem Ziel
	var enemies: Array = screen.battlefield.get_node("%Enemies").get_children()
	var target := enemies[0] as FightEnemy
	for item: int in [AXE, KNIFE, SPEAR, STAR, SHIELD]:
		loot.land(slot, Database.item(item), target.cell)
	var fields: Array[Vector2i] = []
	for entry: Array in screen.thrown_items:
		var field := FightLoot.field_of(entry)
		var away := (field - target.cell).abs()
		_expect(maxi(away.x, away.y) in [1, 2] and screen._figure_at(field) == null and field not in fields, "landet frei neben dem Ziel: %s" % field)
		fields.append(field)
	await _picture_of("pickup_items")

	# aufheben: zu weit, Gegner darauf, BP, dann in die Hand
	var entry: Array = screen.thrown_items[0]
	var at := FightLoot.field_of(entry)
	var count := screen.thrown_items.size()
	screen.bp_left = 10
	slot.cell = at + Vector2i(0, -6)
	await loot.pick(at)
	_expect(screen.thrown_items.size() == count and "zu weit weg" in _notice_text(screen), "zu weit weg")
	slot.cell = at + Vector2i(1, 0)
	var other := enemies[1] as FightEnemy
	var home := other.cell
	other.cell = at
	await loot.pick(at)
	_expect(screen.thrown_items.size() == count and "steht darauf" in _notice_text(screen), "unter einem Gegner")
	other.cell = home
	screen.bp_left = 2
	await loot.pick(at)
	_expect(screen.thrown_items.size() == count and "2 BP" in _notice_text(screen), "zu wenig BP")
	screen.bp_left = 10
	hero.attributes["KK"] = 40
	for slot_name: String in Hero.BACKPACK_SLOTS:
		hero.set_slot(slot_name, null)
	hero.set_slot(FightHeroSlot.RIGHT_HAND, null)
	hero.set_slot(FightHeroSlot.LEFT_HAND, null)
	var usable: bool = hero.can_use_item(entry[1])
	await loot.pick(at)
	var got: bool = hero.item_at(FightHeroSlot.RIGHT_HAND) == entry[1] or entry[1] in hero.backpack.values()
	_expect(screen.thrown_items.size() == count - 1 and screen.bp_left == 7 and got, "aufgehoben für 3 BP")
	_expect((hero.item_at(FightHeroSlot.RIGHT_HAND) == entry[1]) == usable, "in die freie Hand")
	await loot.pick(Vector2i(-3, -3))
	_expect("nichts" in _notice_text(screen), "leeres Feld")

	# weggeworfen im Inventar
	screen._open_inventory()
	screen._inventory.open_for_fight(hero, 10)
	var place := hero.slot_of((entry[1] as Item).item_index)
	screen._inventory._discard({"slot": place, "hero": hero})
	await screen._inventory.close(true)
	_expect(screen.thrown_items.back()[0] == null and FightLoot.field_of(screen.thrown_items.back()) == slot.cell, "Weggeworfenes liegt zu Füßen")

	# Tote durchsuchen
	var bearer: FightEnemy = loot.carried.keys().filter(func(enemy: FightEnemy) -> bool: return enemy.visible)[0]
	_expect(loot.corpses().is_empty(), "Lebende durchsucht man nicht")
	bearer.take_damage(9999)
	await get_tree().create_timer(1.5).timeout
	_expect(loot.corpses() == ([bearer] as Array[FightEnemy]), "ein Toter mit Beute")
	for step in FightFigure.STEPS:
		if screen._figure_at(bearer.cell + step) == null:
			slot.cell = bearer.cell + step
			break
	screen.mode = FightScreen.Mode.PICK_UP
	loot.hover(bearer.cell)
	_expect(loot._cursor.active and loot._cursor.grabbing, "greifende Hand über dem Toten")
	await _picture_of("pickup_corpse")
	screen.mode = FightScreen.Mode.BUSY
	_expect(not loot._cursor.active, "Mauszeiger wieder normal")
	var answers := Answers.new()
	var old_dialogs: Variant = Ui.dialogs
	Ui.dialogs = answers
	screen.bp_left = 9
	answers.answer = false
	await loot.pick(bearer.cell)
	_expect(screen.bp_left == 9 and answers.asked.size() == 1, "abgelehnt kostet nichts")
	print("Frage: ", answers.asked[0])
	answers.answer = true
	Ui.dialogs = old_dialogs
	var before: int = loot.carried[bearer].size()
	loot.pick(bearer.cell)
	await get_tree().process_frame
	await get_tree().process_frame
	await _picture_of("pickup_question")
	Ui.dismiss_popups()
	await get_tree().create_timer(0.3).timeout
	# das Inventar selbst, ohne die Frage
	var stacks: Array[ItemStack] = []
	for index: int in loot.carried[bearer]:
		stacks.append(ItemStack.of(Database.item(index), 1))
	var result: Array = []
	var run := func() -> void: result.append(await screen.search_corpse(slot, stacks))
	run.call()
	await get_tree().process_frame
	var inventory := screen._inventory
	_expect(inventory.visible and inventory.in_fight and inventory._loot.visible and not inventory._loot.get_node("%TakeAll").visible, "Beuteansicht im Kampf")
	await _picture_of("pickup_inventory")
	await inventory._loot_give([hero] as Array[Hero])
	await inventory.close()
	await get_tree().process_frame
	_expect(result.size() == 1 and result[0].is_empty(), "alles eingesteckt (%d Stück)" % before)

	# Spielstand
	var saved := loot.save_state()
	var carried := loot.carried.duplicate(true)
	saved = JSON.parse_string(JSON.stringify(saved))
	loot.carried.clear()
	loot.restore(saved)
	_expect(loot.carried == carried, "Spielstand: Beute je Gegner")
	screen.mode = FightScreen.Mode.MENU
	var data: Dictionary = JSON.parse_string(JSON.stringify(FightSave.capture(screen)))
	var lying := screen.thrown_items.duplicate(true)
	_expect(not data.is_empty() and data.thrown.size() == lying.size(), "Spielstand: liegende Gegenstände")
	screen.thrown_items.clear()
	FightSave.apply(screen, data)
	_expect(screen.thrown_items.map(func(e: Array) -> Array: return [(e[1] as Item).item_index, FightLoot.field_of(e), e[0] == null])
		== lying.map(func(e: Array) -> Array: return [(e[1] as Item).item_index, FightLoot.field_of(e), e[0] == null]), "Spielstand: dieselben Felder")

	# Sieg: geworfene Waffen zurück, Weggeworfenes bleibt liegen
	screen._return_thrown_items()
	_expect(screen.thrown_items.is_empty() and loot._items.get_child_count() == 0, "nach dem Sieg liegt nichts mehr")
	await _close(screen)


func _check_switch_off() -> void:
	Settings.rules.no_fight_pickup = true
	var screen := await _open()
	_expect(screen.loot.carried.is_empty() and screen.loot.left_over() == screen.battlefield.loot + screen.extra_loot, "Schalter aus: Beute erst am Ende")
	screen.loot.land(screen.active_slot, Database.item(AXE), Vector2i(10, 10))
	_expect(screen.loot._items.get_child_count() == 0 and screen.thrown_items.size() == 1, "Schalter aus: nichts auf dem Boden")
	await _close(screen)
	Settings.rules.no_fight_pickup = false


func _picture_of(picture: String) -> void:
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENS + picture + ".png"))


func _expect(ok: bool, what: String) -> void:
	print("%s %s" % ["ok    " if ok else "FEHLER", what])
	if not ok:
		errors += 1
