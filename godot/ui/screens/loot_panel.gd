class_name LootPanel
extends Control
## Beuteplätze im Inventar (PT58): fahren rechts neben dem Rucksack aus und wieder ein (Pfeil am Rand). Die Einträge
## haben die Bedeutung eines Inventarplatzes: ein stapelbarer Gegenstand mit Anzahl, ein nicht stapelbarer je Stück ein
## eigener Eintrag mit seinen Anwendungen (`ItemRules.initial_count`). Das Ziehen und Ablegen steuert der
## Charakterbildschirm (`CharacterScreen.open_for_loot`); hier stehen Anzeige, Einträge und die beiden Knöpfe.

signal take_all_pressed
## Aus- oder eingefahren (`extended`)
signal extended_changed
signal take_hero_pressed
## „Auf den Packesel“ (A127)
signal take_donkey_pressed

## Leere Plätze, die immer zu sehen sind (zum Zurücklegen)
const MIN_SLOTS := 12
const SLIDE_SECONDS := 0.18
const STACK_FONT := "res://assets/nlt/ui/fonts/font_nvf.fnt"
## Holzbrettchen (tools/holzpfeile_grafik.py): Die Spitze zeigt immer nach außen, ein- und ausgefahren dasselbe Bild
const LOOT_BOARD := preload("res://assets/eigen/ui/character_screen/loot_board.png")
const LOOT_BOARD_HOVER := preload("res://assets/eigen/ui/character_screen/loot_board_hover.png")
const DONKEY_BOARD := preload("res://assets/eigen/ui/character_screen/donkey_board.png")
const DONKEY_BOARD_HOVER := preload("res://assets/eigen/ui/character_screen/donkey_board_hover.png")
## Lage des Brettchens: eingefahren an der Kante des Rucksacks, ausgefahren auf der Schiene der Schriftrolle
const TAB_CLOSED := 4.0
const TAB_OPEN := 146.0
## Zerknittertes Ende der oberen Rolle: rollt sich ausgefahren nach links auf den Rucksack und verdeckt dort die Parierstange
## des Schwerts
const ROLL_END_WIDTH := 27.0
const ROLL_END_SECONDS := 0.1

var entries: Array[ItemStack] = []
var extended := false
## Zeigt das Fach des Packesels statt einer Beute (`show_donkey`), sonst null
var donkey: PackDonkey

@onready var _slide: Control = %Slide
@onready var _paper: ScrollPaper = %Paper
@onready var _grid: GridContainer = %LootGrid
@onready var _tab: TextureButton = %LootTab
@onready var _roll_end: Control = %RollEnd
var _slots: Array[Panel] = []
var _tween: Tween


func _ready() -> void:
	visible = false
	_tab.pressed.connect(func() -> void: set_extended(not extended))
	%TakeAll.pressed.connect(take_all_pressed.emit)
	%TakeHero.pressed.connect(take_hero_pressed.emit)
	%TakeDonkey.pressed.connect(take_donkey_pressed.emit)
	set_extended(false, false)


## Beute zeigen und ausfahren; `one_hero`: nur für den gezeigten Helden (ohne „Alles nehmen“ für die Gruppe)
func show_entries(new_entries: Array[ItemStack], one_hero := false) -> void:
	donkey = null
	entries = new_entries
	%TakeAll.visible = not one_hero
	%TakeDonkey.visible = not one_hero and PackDonkey.of() != null
	%TakeHero.tooltip_text = I18n.t("Der gezeigte Held nimmt so viel von der Beute, wie Platz und Höchstlast erlauben.")
	%Title.text = I18n.t("Beute")
	_grid.add_theme_constant_override("v_separation", 3)
	visible = true
	refresh()
	set_extended(true, false)


## Das Fach des Packesels (A127): eingefahren neben dem Rucksack, zeigt immer alle seine Plätze
func show_donkey(new_donkey: PackDonkey) -> void:
	if visible and donkey == new_donkey:
		refresh()
		return
	donkey = new_donkey
	entries = donkey.entries
	%TakeAll.visible = false
	%TakeDonkey.visible = false
	%TakeHero.tooltip_text = I18n.t("Der gezeigte Held nimmt dem Esel so viel ab, wie Platz und Höchstlast erlauben.")
	_grid.add_theme_constant_override("v_separation", 2)
	visible = true
	refresh()
	set_extended(false, false)


func set_extended(on: bool, animate := true) -> void:
	extended = on
	extended_changed.emit()
	_tab.texture_normal = LOOT_BOARD if donkey == null else DONKEY_BOARD
	_tab.texture_hover = LOOT_BOARD_HOVER if donkey == null else DONKEY_BOARD_HOVER
	_tab.size = _tab.texture_normal.get_size()
	var tab_x := TAB_OPEN if on else TAB_CLOSED
	if donkey != null:
		_tab.tooltip_text = I18n.t("Packesel einklappen") if on else I18n.t("Packesel ausklappen (Lebensenergie %d/%d)") % [donkey.life, PackDonkey.MAX_LIFE]
	else:
		_tab.tooltip_text = I18n.t("Beute einfahren") if on else I18n.t("Beute ausfahren")
	var target := 0.0 if on else -_slide.size.x   # mit der Schiene ganz hinter den Rucksack
	if _tween != null:
		_tween.kill()
	if animate and is_inside_tree():
		_tween = create_tween()
		if not on:   # erst das Ende einrollen, dann einfahren
			_tween.tween_method(_unroll_end, _roll_end.size.x, 0.0, ROLL_END_SECONDS)
		_tween.tween_property(_slide, "position:x", target, SLIDE_SECONDS)
		_tween.parallel().tween_property(_tab, "position:x", tab_x, SLIDE_SECONDS)
		if on:
			_tween.tween_method(_unroll_end, 0.0, ROLL_END_WIDTH, ROLL_END_SECONDS)
	else:
		_slide.position.x = target
		_tab.position.x = tab_x
		_unroll_end(ROLL_END_WIDTH if on else 0.0)


## Das Ende der oberen Rolle ist `width` Pixel weit nach links ausgerollt
func _unroll_end(width: float) -> void:
	_roll_end.visible = width >= 1.0
	_roll_end.size.x = roundf(width)
	_roll_end.position.x = -_roll_end.size.x


func is_empty() -> bool:
	return entries.is_empty()


## Plätze neu zeichnen: so viele wie Einträge, mindestens `MIN_SLOTS`, in vollen Reihen
func refresh() -> void:
	var wanted := maxi(MIN_SLOTS, entries.size() + 1)
	wanted = ceili(wanted / float(_grid.columns)) * _grid.columns
	if donkey != null:
		wanted = PackDonkey.SLOTS
		%Title.text = I18n.t("Esel %d/%d U.") % [donkey.load_ounces(), PackDonkey.MAX_LOAD]
	while _slots.size() < wanted:
		_slots.append(_new_slot())
	for i in _slots.size():
		var slot := _slots[i]
		slot.visible = i < wanted
		var entry: ItemStack = entries[i] if i < entries.size() else null
		(slot.get_node("Icon") as TextureRect).texture = entry.item.icon if entry != null else null
		(slot.get_node("Count") as Label).text = str(entry.count) if entry != null and entry.item.stackable \
			and entry.count > 1 else ""


func _new_slot() -> Panel:
	var slot := Panel.new()
	slot.custom_minimum_size = Vector2(24, 24)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	var count := Label.new()
	count.name = "Count"
	var settings := LabelSettings.new()
	if ResourceLoader.exists(STACK_FONT):
		settings.font = load(STACK_FONT)
		settings.font_size = 8
	settings.shadow_color = Color.BLACK
	settings.shadow_offset = Vector2(1, 1)
	count.label_settings = settings
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(count)
	count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	count.grow_vertical = Control.GROW_DIRECTION_BEGIN
	count.offset_right = -2
	count.offset_bottom = -2
	_grid.add_child(slot)
	return slot


## Liegt `point` auf dem ausgefahrenen Papier?
func contains(point: Vector2) -> bool:
	return visible and extended and _on_paper(point)


func _on_paper(point: Vector2) -> bool:
	return _paper.has_paper(point - _paper.global_position)


## Verdeckt das Fach an diesem Punkt, was dahinter liegt? Auch beim Aus- und Einfahren und immer auf dem Pfeil am Rand
func covers(point: Vector2) -> bool:
	return is_visible_in_tree() and get_global_rect().has_point(point) \
		and (_on_paper(point) or on_tab(point))


## Liegt `point` auf dem Pfeil zum Aus- und Einfahren?
func on_tab(point: Vector2) -> bool:
	return is_visible_in_tree() and _tab.get_global_rect().has_point(point)


## Der sichtbare Teil eines Platzes (die Liste ist zu rollen)
func _shown_rect(slot: Panel) -> Rect2:
	return slot.get_global_rect().intersection((_grid.get_parent() as Control).get_global_rect()) if slot.is_visible_in_tree() else Rect2()


## Eintrag unter `point`, -1 ohne (auch auf einem leeren Platz)
func entry_at(point: Vector2) -> int:
	if not contains(point):
		return -1
	for i in mini(entries.size(), _slots.size()):
		if _shown_rect(_slots[i]).has_point(point):
			return i
	return -1


## Bedienfelder für Umrandung und Gegenstandsleiste des Charakterbildschirms, auch die leeren Plätze; `rect` = der sichtbare Teil
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not visible or not extended:
		return result
	for i in _slots.size():
		var rect := _shown_rect(_slots[i])
		if rect.has_area():
			result.append({"control": _slots[i], "key": "loot:%d" % i, "rect": rect})
	return result


## Eintrag herausnehmen
func take(index: int) -> ItemStack:
	var entry: ItemStack = entries[index]
	entries.remove_at(index)
	refresh()
	return entry


## Gegenstand zurücklegen: stapelbar auf einen gleichen Eintrag, sonst als eigener Eintrag
func put(item: Item, count: int) -> void:
	if item.stackable:
		for entry in entries:
			if entry.item == item:
				entry.count += count
				refresh()
				return
	entries.append(ItemStack.of(item, count))
	refresh()


## Aufzählung der Beute: „2 x Pfeil, Schwert, Schwert“ wird zu „2 x Pfeil, 2 x Schwert“
static func describe(stacks: Array[ItemStack]) -> String:
	var counts := {}
	var order: Array[Item] = []
	for stack in stacks:
		if not counts.has(stack.item):
			order.append(stack.item)
			counts[stack.item] = 0
		counts[stack.item] += stack.count if stack.item.stackable else 1
	var parts: PackedStringArray = []
	for item in order:
		parts.append("%d x %s" % [counts[item], item.item_name] if counts[item] > 1 else item.item_name)
	return ", ".join(parts)


## Beute als Einträge: stapelbar zusammen, nicht stapelbar je Stück mit seinen Anwendungen
static func entries_of(stacks: Array[ItemStack]) -> Array[ItemStack]:
	var result: Array[ItemStack] = []
	for stack in stacks:
		if stack.item.stackable:
			result.append(ItemStack.of(stack.item, stack.count))
		else:
			for piece in stack.count:
				result.append(ItemStack.of(stack.item, GameState.rules.items.initial_count(stack.item)))
	return result


## Einträge wieder je Gegenstand zusammengefasst (nicht stapelbare als Stückzahl), etwa für die Gegenstände, die am
## Kampfort bleiben (`LeftItems`)
static func stacks_of(source: Array[ItemStack]) -> Array[ItemStack]:
	var result: Array[ItemStack] = []
	for entry in source:
		var pieces := entry.count if entry.item.stackable else 1
		var found := result.filter(func(stack: ItemStack) -> bool: return stack.item == entry.item)
		if found.is_empty():
			result.append(ItemStack.of(entry.item, pieces))
		else:
			(found[0] as ItemStack).count += pieces
	return result


## Einen Eintrag an `heroes` der Reihe nach geben, soweit Platz und Höchstlast reichen (stapelbar auch teilweise, die
## Anzahl des Eintrags sinkt dann); ein nicht stapelbarer behält seine Anwendungen. Liefert, ob er ganz vergeben ist.
static func give_entry(heroes: Array[Hero], entry: ItemStack) -> bool:
	if entry.item.stackable:
		entry.count -= GameState.rules.items.give_group(heroes, entry.item, entry.count)
		return entry.count <= 0
	for hero in heroes:
		if hero == null or hero.dead or not GameState.rules.carrying.can_take_more(hero):
			continue
		if hero.add_to_backpack(entry.item, entry.count):
			EventBus.item_received.emit(hero, entry.item.item_index)
			return true
	return false
