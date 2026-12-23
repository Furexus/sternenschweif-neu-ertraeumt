class_name ClassEquipment
extends Control
## Hilfe „Waffen und Rüstungen“ (Playtest PT46, aus dem Menü): je Heldenklasse eine Seite mit den Grundarten der Waffen und
## Rüstungen (keine magischen oder besonderen Stücke),
## die sie führen darf (blau) bzw. nicht darf (rot), je mit Symbol und Namen. Farben wie die Markierung beim Einkaufen
## (PT19). Grundlage ist `Hero.can_use_item` mit einem Helden der Klasse, also gelten auch Regelvarianten (A100).

signal closed

const TEXT_WEAPONS := "Waffen"
const TEXT_ARMOUR := "Rüstungen"
const TEXT_ALLOWED := "erlaubt (%d)"
const TEXT_FORBIDDEN := "verboten (%d)"
const TEXT_NONE := "keine"
## Breite eines Eintrags (Symbol und Name): vier Spalten nebeneinander
const ENTRY_WIDTH := 118.0
const HEADING_COLOR := Color(1, 0.8, 0.45, 1)
## Trotzdem aufgezählt (Nutzer 20.12.2026): Zauberstab, Ringelpanzer, Ork-Tuchrüstung, Ork-Lederrüstung
const ALWAYS_LISTED: Array[int] = [133, 278, 283, 285]

var _class_ids: Array[Hero.HeroClass] = []
var _tabs: Array[Button] = []
var _weapons: Array[Item] = []
var _armour: Array[Item] = []
var _current := 0


func _ready() -> void:
	%Back.pressed.connect(back)
	var group := ButtonGroup.new()
	for id: Hero.HeroClass in Hero.HeroClass.values():
		var data := Database.hero_class(id)
		if id == Hero.HeroClass.NONE or data == null:
			continue
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0, 16)
		button.text = data.display_name(Hero.Gender.MALE)
		button.pressed.connect(show_class.bind(_class_ids.size()))
		%Tabs.add_child(button)
		_class_ids.append(id)
		_tabs.append(button)


func open() -> void:
	_collect_items()
	show_class(_current)


func back() -> void:
	closed.emit()


## Seite der Klasse Nummer `index` (Reihenfolge der Knöpfe links)
func show_class(index: int) -> void:
	_current = clampi(index, 0, _class_ids.size() - 1)
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == _current)
	var content: VBoxContainer = %Content
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var hero := Hero.new()
	hero.hero_class = _class_ids[_current]
	var data := Database.hero_class(hero.hero_class)
	%ClassTitle.text = data.display_name(Hero.Gender.DIVERSE)
	for part in [[TEXT_WEAPONS, _weapons], [TEXT_ARMOUR, _armour]]:
		var items: Array[Item] = part[1]
		var allowed := items.filter(func(item: Item) -> bool: return hero.can_use_item(item))
		var forbidden := items.filter(func(item: Item) -> bool: return not hero.can_use_item(item))
		content.add_child(_heading(I18n.t(part[0]), HEADING_COLOR))
		content.add_child(_heading(I18n.t(TEXT_ALLOWED) % allowed.size(), CharacterScreen.ALLOWED_COLOR))
		content.add_child(_flow(allowed, CharacterScreen.ALLOWED_COLOR))
		content.add_child(_heading(I18n.t(TEXT_FORBIDDEN) % forbidden.size(), CharacterScreen.FORBIDDEN_COLOR))
		content.add_child(_flow(forbidden, CharacterScreen.FORBIDDEN_COLOR))
	(%Scroll as ScrollContainer).scroll_vertical = 0


## Angezeigte Klasse (Prüfung)
func current_class() -> Hero.HeroClass:
	return _class_ids[_current]


## Die Grundarten der Waffen und Rüstungen (Nutzerentscheidung 20.12.2026): was im Laden verkauft wird (Ladenschwelle > 0)
## und nicht magisch ist – keine magischen oder besonderen Stücke wie Asthenil-Dolch oder Orkwaffen, keine eigenen
## Gegenstände (außer `ALWAYS_LISTED`); mit Namen und Symbol, je Name einmal, alphabetisch
func _collect_items() -> void:
	_weapons.clear()
	_armour.clear()
	var seen := {}
	for index in range(1, Database.item_count()):
		var item := Database.item(index)
		if item == null or item.icon == null or item.item_name.is_empty() or seen.has(item.item_name):
			continue
		if (item.magic or item.shop_category <= 0 or item.item_index >= Item.OWN_FIRST) and item.item_index not in ALWAYS_LISTED:
			continue
		if item is Weapon:
			_weapons.append(item)
		elif item is Armour:
			_armour.append(item)
		else:
			continue
		seen[item.item_name] = true
	var by_name := func(a: Item, b: Item) -> bool: return a.item_name.naturalnocasecmp_to(b.item_name) < 0
	_weapons.sort_custom(by_name)
	_armour.sort_custom(by_name)


func _heading(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	return label


func _flow(items: Array, color: Color) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 4)
	flow.add_theme_constant_override(&"v_separation", 2)
	if items.is_empty():
		var none := Label.new()
		none.text = I18n.t(TEXT_NONE)
		flow.add_child(none)
		return flow
	for item: Item in items:
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = ENTRY_WIDTH
		row.add_theme_constant_override(&"separation", 3)
		row.tooltip_text = item.item_name
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var icon := TextureRect.new()
		icon.texture = item.icon
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.custom_minimum_size = Vector2(16, 16)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_label := Label.new()
		name_label.text = item.item_name
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.add_theme_color_override(&"font_color", color.lerp(Color.WHITE, 0.35))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		row.add_child(name_label)
		flow.add_child(row)
	return flow
