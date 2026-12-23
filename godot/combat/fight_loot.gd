class_name FightLoot
extends RefCounted
## A125 (Nutzerwunsch 22.12.2026): Gegenstände während des Kampfes einsammeln. Geworfene Waffen landen neben dem Ziel, weggeworfene
## Gegenstände zu Füßen des Helden; wer auf dem Feld oder direkt daneben steht, hebt sie für `PICK_UP_BP` auf. Die Beute des Kampfes
## tragen die Gegner bei sich (`carried`): Einen Toten durchsuchen kostet immer `SEARCH_BP`, auch wenn der Held nichts nimmt. Was
## bis zum Sieg niemand holt, kommt wie immer – geworfene Waffen zu ihren Werfern (`FightScreen._return_thrown_items`), die Beute
## ins Beutemenü.

const PICK_UP_BP := 3
const SEARCH_BP := 5
const ITEMS := preload("res://assets/eigen/fight/ground/items.png")
const ITEM_SIZE := Vector2i(20, 14)
## Mitte der Raute im Bild
const ITEM_FOOT := Vector2(10, 8)
## Bilder in `items.png`; alles andere ist eine kleine Kiste
enum Picture { KNIFE, AXE, GOLDEN_AXE, SPEAR, STAR, CRATE }
const PICTURES := {
	98: Picture.KNIFE, 218: Picture.KNIFE, 4: Picture.KNIFE, 14: Picture.KNIFE,
	16: Picture.AXE, 33: Picture.AXE, 258: Picture.GOLDEN_AXE,
	5: Picture.SPEAR, 216: Picture.SPEAR, 17: Picture.STAR,
}

const TEXT_PICK_UP := "Gegenstand aufheben~(3/5 BP)"
const TEXT_NOTHING_THERE := "Hier liegt nichts zum Aufheben."
const TEXT_NOTHING_ANYWHERE := "Auf dem Schlachtfeld liegt nichts zum Aufheben."
const TEXT_TOO_FAR := "%s steht zu weit weg. Man muss auf dem Feld oder direkt daneben stehen."
const TEXT_ENEMY_ON_TOP := "%s steht darauf. Da kommt jetzt niemand heran."
const TEXT_TOO_FEW_BP := "Dafür reicht es nicht mehr: %s hat noch %d BP und braucht %d."
const TEXT_NO_ROOM := "%s kann nichts mehr tragen."
const TEXT_PICKED_UP := "%s hebt auf: %s."
const TEXT_SEARCH := "Möchtest du Gegenstände von diesem toten Gegner entwenden (immer %d BP, egal ob du etwas aufsammelst)?"
const TEXT_NOTHING_ON_CORPSE := "%s hat nichts bei sich."

var screen: FightScreen
## Was die Gegner bei sich tragen: FightEnemy → Array[int] (Gegenstandsnummern)
var carried := {}
var _items: Node2D
var _outlines: Array[ItemOutline] = []
var _cursor: GrabCursor


func _init(owner: FightScreen) -> void:
	screen = owner


static func is_active() -> bool:
	return not Settings.rules.no_fight_pickup


## Kampfbeginn: die Beute auf die Gegner verteilen, reihum in zufälliger Folge (auf wen, ist egal: am Ende liegt alles im Beutemenü)
func setup() -> void:
	carried.clear()
	if not is_active():
		return
	var bearers: Array[FightEnemy] = []
	for node in screen.battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if enemy != null and not enemy.has_status(&"comrade") and not enemy.has_status(&"summoned"):
			bearers.append(enemy)
	bearers.shuffle()
	var loot := screen.battlefield.loot + screen.extra_loot
	if bearers.is_empty():
		return
	for i in loot.size():
		var enemy := bearers[i % bearers.size()]
		if not carried.has(enemy):
			carried[enemy] = [] as Array[int]
		carried[enemy].append(loot[i])


## Beute, die beim Sieg noch zu verteilen ist
func left_over() -> Array[int]:
	if carried.is_empty() and not _searched:
		return screen.battlefield.loot + screen.extra_loot
	var left: Array[int] = []
	for enemy: FightEnemy in carried:
		left.append_array(carried[enemy])
	return left


## Hat schon jemand einen Toten durchsucht? (Dann ist eine leere Liste wirklich leer.)
var _searched := false


# --- Gegenstände auf dem Boden ---

## Feld, auf dem eine auf `target` geworfene Waffe liegen bleibt: ein freies, trockenes Nachbarfeld ohne Mauer dazwischen,
## ist keins frei, ein Feld weiter
func landing_field(target: Vector2i) -> Vector2i:
	var walkable := screen.battlefield.walkable_fields()
	var board := screen.battlefield.board_fields()
	var standing := {}
	for figure in screen.battlefield.figures_on_board():
		for field in figure.occupied_fields():
			standing[field] = true
	var possible: Array[Vector2i] = []
	for reach in [1, 2]:
		var free: Array[Vector2i] = []
		for dx in range(-reach, reach + 1):
			for dy in range(-reach, reach + 1):
				var field := target + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) != reach or not field in walkable or not field in board \
						or screen.battlefield.is_deep_water(field) or not screen.battlefield.line_of_sight(target, field):
					continue
				if reach == 1 and dx != 0 and dy != 0 and not (target + Vector2i(dx, 0) in walkable or target + Vector2i(0, dy) in walkable):
					continue   # über Eck hinter einer Mauer
				possible.append(field)
				if not standing.has(field) and entry_at(field).is_empty():
					free.append(field)
		if not free.is_empty():
			return free.pick_random()
	return possible.pick_random() if not possible.is_empty() else target


## Eintrag aus `FightScreen.thrown_items` auf `field` (der oberste), leer = keiner
func entry_at(field: Vector2i) -> Array:
	for i in range(screen.thrown_items.size() - 1, -1, -1):
		if field_of(screen.thrown_items[i]) == field:
			return screen.thrown_items[i]
	return []


## Einträge: [Werfer oder null (weggeworfen), Gegenstand, Feld, Anzahl]; ältere Spielstände kennen kein Feld
static func field_of(entry: Array) -> Vector2i:
	return entry[2] if entry.size() > 2 else Vector2i(-1, -1)


static func count_of(entry: Array) -> int:
	return entry[3] if entry.size() > 3 else 1


## Eine geworfene Waffe landet neben `target_field`
func land(slot: FightHeroSlot, item: Item, target_field: Vector2i) -> void:
	screen.thrown_items.append([slot, item, landing_field(target_field), 1] if is_active() else [slot, item])
	refresh()


## Im Kampf weggeworfen: liegt zu Füßen des Helden und bleibt nach dem Kampf zurück
func drop(slot: FightHeroSlot, item: Item, count: int) -> void:
	if not is_active() or item == null or slot == null:
		return
	screen.thrown_items.append([null, item, slot.cell, maxi(count, 1)])
	refresh()


## Die liegenden Gegenstände neu zeichnen
func refresh() -> void:
	if screen.battlefield == null:
		return
	if _items == null or not is_instance_valid(_items):
		_items = Node2D.new()
		_items.name = "GroundItems"
		_items.y_sort_enabled = true
		var entities := screen.battlefield.get_node("%Enemies").get_parent()
		entities.add_child(_items)
		entities.move_child(_items, screen.battlefield.get_node("%Enemies").get_index())
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()
	for entry: Array in screen.thrown_items:
		var field := field_of(entry)
		if field.x < 0:
			continue
		var sprite := Sprite2D.new()
		var picture: int = PICTURES.get((entry[1] as Item).item_index, Picture.CRATE)
		var part := AtlasTexture.new()
		part.atlas = ITEMS
		part.region = Rect2(Vector2(picture * ITEM_SIZE.x, 0), ITEM_SIZE)
		sprite.texture = part
		sprite.centered = false
		sprite.offset = -ITEM_FOOT
		sprite.position = FightFigure.cell_to_board(field)
		_items.add_child(sprite)
		var outline := ItemOutline.around(sprite)
		outline.fields = [field]


# --- Aufheben ---

## Tote, die etwas bei sich haben
func corpses() -> Array[FightEnemy]:
	var found: Array[FightEnemy] = []
	for enemy: FightEnemy in carried:
		if _is_corpse(enemy) and not carried[enemy].is_empty():
			found.append(enemy)
	return found


static func _is_corpse(enemy: FightEnemy) -> bool:
	return enemy != null and enemy.visible and not enemy.fled and not enemy.is_alive() and not FightDonkey.is_donkey(enemy)


func corpse_at(field: Vector2i) -> FightEnemy:
	var empty: FightEnemy = null
	for node in screen.battlefield.get_node("%Enemies").get_children():
		var enemy := node as FightEnemy
		if _is_corpse(enemy) and field in enemy.occupied_fields():
			if not carried.get(enemy, []).is_empty():
				return enemy
			empty = enemy
	return empty


## Liegt irgendwo etwas?
func anything_there() -> bool:
	return screen.thrown_items.any(func(entry: Array) -> bool: return field_of(entry).x >= 0) or not corpses().is_empty()


## „Gegenstand aufheben“ beginnt bzw. endet (`FightScreen.mode`): Mauszeiger mit der greifenden Hand, Umrandung der Toten
func show_choice(on: bool) -> void:
	for outline in _outlines:
		if is_instance_valid(outline):
			outline.queue_free()
	_outlines.clear()
	if on:
		if _cursor == null:
			_cursor = GrabCursor.new()
			screen.add_child(_cursor)
		for enemy in corpses():
			var outline := ItemOutline.around(enemy)
			outline.fields = enemy.occupied_fields()
			_outlines.append(outline)
	if _cursor != null:
		_cursor.active = on
	if not on:
		hover(Vector2i(-1, -1))


## Maus über `field`: Umrandung weiß, die Hand greift zu
func hover(field: Vector2i) -> void:
	var over := false
	var outlines := _outlines.duplicate()
	if _items != null and is_instance_valid(_items):
		for sprite in _items.get_children():
			outlines.append(sprite.get_node("Outline"))
	for outline: ItemOutline in outlines:
		if is_instance_valid(outline):
			outline.highlighted = field in outline.fields
			over = over or outline.highlighted
	if _cursor != null:
		_cursor.grabbing = over


## Klick auf `field`. Liefert, ob etwas geschehen ist.
func pick(field: Vector2i) -> bool:
	var slot := screen.active_slot
	var entry := entry_at(field)
	var corpse := corpse_at(field)
	if entry.is_empty() and corpse == null:
		return _refuse(I18n.t(TEXT_NOTHING_THERE))
	var fields: Array[Vector2i] = [field]
	if entry.is_empty():
		fields = corpse.occupied_fields()
		if carried.get(corpse, []).is_empty():
			return _refuse(I18n.t(TEXT_NOTHING_ON_CORPSE) % corpse.display_name())
	for figure in screen.battlefield.figures_on_board():
		if figure != slot and not figure.fights_for_heroes() and figure.occupied_fields().any(func(at: Vector2i) -> bool: return at in fields):
			return _refuse(I18n.t(TEXT_ENEMY_ON_TOP) % figure.display_name())
	if not fields.any(func(at: Vector2i) -> bool: return at == slot.cell or at - slot.cell in FightFigure.STEPS):
		return _refuse(I18n.t(TEXT_TOO_FAR) % slot.display_name())
	var cost := SEARCH_BP if entry.is_empty() else PICK_UP_BP
	if screen.bp_left < cost:
		return _refuse(I18n.t(TEXT_TOO_FEW_BP) % [slot.display_name(), screen.bp_left, cost])
	if entry.is_empty():
		return await _search(slot, corpse, field)
	return await _pick_up(slot, entry, field)


func _refuse(text: String) -> bool:
	screen._notice(text)
	return false


## In die freie rechte Hand (nur Waffen, die der Held führen darf), sonst in den Rucksack
func _pick_up(slot: FightHeroSlot, entry: Array, field: Vector2i) -> bool:
	var hero := slot.hero
	var item: Item = entry[1]
	var count := count_of(entry)
	if not GameState.rules.carrying.can_take_more(hero):
		return _refuse(I18n.t(TEXT_NO_ROOM) % slot.display_name())
	var to_hand := item is Weapon and hero.item_at(FightHeroSlot.RIGHT_HAND) == null \
		and GameState.rules.items.body_slot_error(hero, item, FightHeroSlot.RIGHT_HAND, hero.item_at(FightHeroSlot.LEFT_HAND)).is_empty()
	if to_hand:
		hero.set_slot(FightHeroSlot.RIGHT_HAND, item, count)
	elif not hero.add_to_backpack(item, count):
		return _refuse(I18n.t(TEXT_NO_ROOM) % slot.display_name())
	screen.bp_left -= PICK_UP_BP
	screen.thrown_items.erase(entry)
	if field != slot.cell:
		await slot.face_towards(field, screen.turn_frame_duration)
	refresh()
	slot.update_figure()
	screen._notice(I18n.t(TEXT_PICKED_UP) % [slot.display_name(), item.item_name])
	await screen.notice_read()
	return true


## Einen Toten durchsuchen: Beuteansicht des Inventars, nur für diesen Helden
func _search(slot: FightHeroSlot, corpse: FightEnemy, field: Vector2i) -> bool:
	if not await Ui.confirm(I18n.t(TEXT_SEARCH) % SEARCH_BP):
		return false
	_searched = true
	screen.bp_left -= SEARCH_BP
	if field != slot.cell:
		await slot.face_towards(field, screen.turn_frame_duration)
	var stacks: Array[ItemStack] = []
	for index: int in carried[corpse]:
		var item := Database.item(index)
		if item == null:
			continue
		var same := stacks.filter(func(stack: ItemStack) -> bool: return stack.item == item)
		if same.is_empty():
			stacks.append(ItemStack.of(item, 1))
		else:
			(same[0] as ItemStack).count += 1
	var left := await screen.search_corpse(slot, stacks)
	var rest: Array[int] = []
	for stack in left:
		for i in stack.count:
			rest.append(stack.item.item_index)
	carried[corpse] = rest
	slot.update_figure()
	return true


# --- Spielstand ---

func save_state() -> Dictionary:
	var enemies := screen.battlefield.get_node("%Enemies").get_children()
	var bearers := []
	for enemy: FightEnemy in carried:
		bearers.append([enemies.find(enemy), carried[enemy].duplicate()])
	return {"active": is_active(), "searched": _searched, "carried": bearers}


func restore(data: Dictionary) -> void:
	if data.get("active", false):
		var enemies := screen.battlefield.get_node("%Enemies").get_children()
		carried.clear()
		_searched = data.get("searched", false)
		for bearer: Array in data.get("carried", []):
			var index := int(bearer[0])
			if index >= 0 and index < enemies.size():
				var items: Array[int] = []
				items.assign(bearer[1].map(func(item: Variant) -> int: return int(item)))
				carried[enemies[index]] = items
	refresh()
