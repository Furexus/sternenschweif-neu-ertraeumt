class_name ShopList
extends VBoxContainer
## Moderne Liste des Ladenbildschirms (Nutzerwunsch 21.12.2026, `Settings.shop_style`) für alle Geschäfte: Kaufen,
## Verkaufen, Reparatur beim Schmied, Einlagern und Abholen im Lagerhaus. Statt des Rasters mit 15 Einträgen je Seite eine
## Liste zum Rollen, nach Gruppen (Waffen nach Kampftalent, Munition, Rüstungen und Schilde, Nahrung, Tränke und Kräuter,
## Ausrüstung). Je Eintrag: Bild, Name, Werte (TP und AT/PA bzw. RS und BE), Stückpreis (Kaufen, Verkaufen, Reparatur)
## bzw. Bestand (Lagerhaus), Anzahl mit - und +, Zeilenpreis. Oben der Held und Stückzahl (beim Kaufen das Gewicht) und die Kasse, unten rechts Gesamtpreis, Erlös bzw. Lagerkosten je
## Tag. Linksklick auf eine Zeile oder + legt eins dazu, Rechtsklick oder - nimmt eins zurück (mit Umschalt je 10), ein
## Klick auf die Anzahl fragt nach der Zahl. Korb, Prüfungen und Abschluss wie im Raster (`ShopScreen`, `ShopDeal`).

## Die Maus steht über einer Ware (null: über keiner)
signal hovered(item: Item)

const HEADER_COLOR := Color(0.949, 0.851, 0.149)
const GROUP_COLOR := Color(1, 0.8, 0.45)
const CHOSEN_COLOR := Color(1, 0.85, 0.2)
const TEXT_COLOR := Color(1, 1, 1)
const DIM_COLOR := Color(0.85, 0.75, 0.6)
## Stückpreis, wenn das Geld für ein weiteres Stück nicht mehr reicht
const TOO_EXPENSIVE := Color(0.8, 0.4, 0.3)
const ICON_SIZE := 16
const STEP_SHIFT := 10
const WIDTH_VALUES := 76
const WIDTH_PRICE := 40
const WIDTH_STEP := 9
const WIDTH_COUNT := 18
const WIDTH_SUM := 54
## Abstand der Liste vom linken Rand der Fläche (Säule und Schlange der Umrandung; Playtest 21.12.2026)
const LEFT_MARGIN := 20
## Einrückung der obersten Zeile wie Korb und Kasse im Raster (dort liegen die Schlangen der Umrandung)
const TOP_INSET_LEFT := 64 - LEFT_MARGIN
const TOP_INSET_RIGHT := 50
const GROUP_INDENT := 12

const TEXT_VALUES := "Werte"  # TR
const TEXT_PRICE := "Preis"  # TR
const TEXT_OFFER := "Ankauf"  # TR
const TEXT_STOCK := "Bestand"  # TR
const TEXT_PROCEEDS := "Erlös: %s"  # TR
const TEXT_FEE := "Lagerkosten je Tag: %s"  # TR
const TEXT_COUNT := "Anzahl"  # TR
const TEXT_SUM := "Summe"  # TR
const TEXT_HELP := "Linksklick +1, Rechtsklick -1, mit Umschalt je 10"  # TR
const TEXT_PURSE := "Kasse: %s"  # TR
const TEXT_TOTAL := "Gesamt: %s"  # TR
const TEXT_AMMO := "Munition"  # TR
const TEXT_ARMOUR := "Rüstungen und Schilde"  # TR
const TEXT_FOOD := "Nahrung"  # TR
const TEXT_POTIONS := "Tränke und Kräuter"  # TR
const TEXT_GEAR := "Ausrüstung"  # TR
const TEXT_COUNT_TIP := "Klick: Anzahl eingeben"  # TR
## GLOBLTXT: Namen der Kampftalente ab 75 (wie im Inventar)
const GLOBL_SKILL_NAMES := 75

## Der Ladenbildschirm, der den Korb führt und die Ware dazulegt (`change_amount`, `ask_amount`)
var screen: ShopScreen
var _deal: ShopDeal
## Inhalt von `deal.goods`, für den die Zeilen gebaut sind (ein anderer Held baut sie neu)
var _built_hash := 0
var _price_header: Label
## Ware (Index in `deal.goods`) → {"row", "name", "price", "count", "sum"}
var _rows := {}
var _hover := -1
var _summary: Label
var _total: Label
var _purse: Label
var _scroll: ScrollContainer
var _entries: VBoxContainer
var _header_pad: Control
var _row_style := StyleBoxEmpty.new()
var _hover_style := StyleBoxFlat.new()
var _chosen_style := StyleBoxFlat.new()


func _init() -> void:
	add_theme_constant_override(&"separation", 0)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_hover_style.bg_color = Color(1, 1, 1, 0.12)
	_chosen_style.bg_color = Color(1, 0.85, 0.2, 0.12)
	# Kopf wie im Raster: die oberen Ecken verdeckt die Umrandung (Schlangen), daher Korb und Kasse eingerückt und die
	# Spaltenköpfe nur über den Spalten rechts
	var top := HBoxContainer.new()
	add_child(top)
	top.add_child(_pad(TOP_INSET_LEFT))
	_summary = _label("", TEXT_COLOR, true)
	_summary.clip_text = true
	top.add_child(_summary)
	_purse = _label("", TEXT_COLOR)
	_purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_purse)
	top.add_child(_pad(TOP_INSET_RIGHT))
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 2)
	add_child(header)
	header.add_child(_label("", HEADER_COLOR, true))
	header.add_child(_column(I18n.t(TEXT_VALUES), WIDTH_VALUES, HEADER_COLOR))
	_price_header = _column(I18n.t(TEXT_PRICE), WIDTH_PRICE, HEADER_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
	header.add_child(_price_header)
	header.add_child(_column(I18n.t(TEXT_COUNT), WIDTH_STEP * 2 + WIDTH_COUNT + 4, HEADER_COLOR,
		HORIZONTAL_ALIGNMENT_CENTER))
	header.add_child(_pad(WIDTH_SUM))
	_header_pad = _pad(0)
	header.add_child(_header_pad)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_entries = VBoxContainer.new()
	_entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries.add_theme_constant_override(&"separation", 0)
	_scroll.add_child(_entries)
	var bottom := HBoxContainer.new()
	add_child(bottom)
	# Der Hilfetext weicht, die Summe rechts bleibt ganz sichtbar
	var help := _label(I18n.t(TEXT_HELP), DIM_COLOR, true)
	help.clip_text = true
	help.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom.add_child(help)
	_total = _label("", HEADER_COLOR)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(_total)


func _ready() -> void:
	_scroll.get_v_scroll_bar().visibility_changed.connect(_align_header)


## Die Waren von `deal` als Liste (nach Gruppen); der Korb gehört dem Bildschirm
func show_deal(deal: ShopDeal) -> void:
	_deal = deal
	_built_hash = deal.goods.hash()
	_price_header.text = I18n.t(TEXT_STOCK if _depot() else TEXT_OFFER if deal is ShopSellDeal else TEXT_PRICE)
	_rows.clear()
	_hover = -1
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	var order: Array = range(deal.goods.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var group_a := group_of(deal.item(a))
		var group_b := group_of(deal.item(b))
		if group_a[0] != group_b[0]:
			return group_a[0] < group_b[0]
		return deal.item(a).item_name.naturalnocasecmp_to(deal.item(b).item_name) < 0)
	var last_group := -1
	for index: int in order:
		var group := group_of(deal.item(index))
		if group[0] != last_group:
			last_group = group[0]
			# Gruppenüberschrift eingerückt (oben links liegt die Schlange der Umrandung), mit Abstand nach oben
			var title := _label(group[1], GROUP_COLOR)
			title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			title.custom_minimum_size.y = title.get_line_height() + (4 if _entries.get_child_count() > 0 else 6)
			var indent := MarginContainer.new()
			indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
			indent.add_theme_constant_override(&"margin_left", GROUP_INDENT)
			indent.add_child(title)
			_entries.add_child(indent)
		_entries.add_child(_make_row(index))
	_scroll.scroll_vertical = 0


## Zahlen und Farben nach dem Korb `cart` (Ware → Stück)
func refresh(cart: Dictionary) -> void:
	if _deal == null:
		return
	if _deal.goods.hash() != _built_hash:
		show_deal(_deal)
	var money := GameState.active().money_heller
	var spent := _deal.cart_total(cart)
	var trade := GameState.rules.trade
	var pays := _deal is ShopBuyDeal or _deal is RepairDeal
	for index: int in _rows:
		var row: Dictionary = _rows[index]
		var count: int = cart.get(_deal.key(index), 0)
		var price := _deal.price(index)
		var selectable := _deal.selectable(index)
		(row.count as Label).text = str(count) if count > 0 else "-"
		(row.count as Label).modulate = CHOSEN_COLOR if count > 0 else DIM_COLOR
		(row.sum as Label).text = trade.money_text(price * count) if count > 0 and price > 0 else ""
		(row.name as Label).modulate = CHOSEN_COLOR if count > 0 else TEXT_COLOR if selectable else DIM_COLOR
		(row.price as Label).modulate = TOO_EXPENSIVE if pays and spent + price > money else TEXT_COLOR
		(row.minus as Label).visible = selectable
		(row.plus as Label).visible = selectable
		(row.count as Label).visible = selectable
		_style_row(index, count)
	_purse.text = I18n.t(TEXT_PURSE) % trade.money_text(money)
	var parts := PackedStringArray()
	if not _deal.title().is_empty():
		parts.append(_deal.title())
	parts.append("%s %d" % [NltTexts.text(ShopDeal.SHOP, ShopDeal.TEXT_ITEMS), ShopDeal.pieces(cart)])
	if _deal.cart_weight(cart) >= 0:
		parts.append("%s %s" % [NltTexts.text(ShopDeal.SHOP, ShopDeal.TEXT_WEIGHT),
			NltTexts.text(ShopDeal.SHOP, ShopDeal.TEXT_OUNCES) % _deal.cart_weight(cart)])
	_summary.text = "  ".join(parts)
	if _deal is DepositDeal:
		_total.text = I18n.t(TEXT_FEE) % _deal.summary(cart)
	elif _deal is WithdrawDeal:
		_total.text = ""
	else:
		_total.text = I18n.t(TEXT_PROCEEDS if _deal is ShopSellDeal else TEXT_TOTAL) % trade.money_text(spent)


## Lagerhaus (Spalte Bestand statt Preis)?
func _depot() -> bool:
	return _deal is DepositDeal or _deal is WithdrawDeal


## Gruppe einer Ware: [Reihenfolge, Name]
static func group_of(entry: Item) -> Array:
	if entry is Weapon:
		var skill := (entry as Weapon).weapon_skill
		if skill == Weapon.WeaponSkill.NONE:
			return [20, I18n.t(TEXT_AMMO)]
		return [10 + skill, NltTexts.text("GLOBLTXT", GLOBL_SKILL_NAMES + skill)]
	if entry is Armour:
		return [30, I18n.t(TEXT_ARMOUR)]
	if entry is Food:
		return [40, I18n.t(TEXT_FOOD)]
	if entry is Consumable:
		return [50, I18n.t(TEXT_POTIONS)]
	return [60, I18n.t(TEXT_GEAR)]


## Werte-Spalte: „1W6+4 0/-3“ bei Waffen, „RS 3 BE 2“ bei Rüstungen, sonst leer
static func values_text(entry: Item) -> String:
	if entry is Weapon and (entry as Weapon).weapon_skill != Weapon.WeaponSkill.NONE:
		var weapon := entry as Weapon
		return "%s %d/%d" % [damage_text(weapon), weapon.attack_mod, weapon.parry_mod]
	if entry is Armour:
		var armour := entry as Armour
		return "RS %d BE %d" % [armour.protection, armour.encumbrance]
	return ""


static func damage_text(weapon: Weapon) -> String:
	if weapon.damage_bonus == 0:
		return "%dW6" % weapon.damage_dice_w6
	return "%dW6%+d" % [weapon.damage_dice_w6, weapon.damage_bonus]


## Zeile der Ware `index` (zum Prüfen)
func row_of(index: int) -> Control:
	return _rows[index].row if _rows.has(index) else null


func _make_row(index: int) -> Control:
	var entry := _deal.item(index)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override(&"panel", _row_style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)
	var icon := TextureRect.new()
	icon.texture = entry.icon
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var name_label := _label(entry.item_name, TEXT_COLOR, true)
	name_label.clip_text = true
	line.add_child(name_label)
	line.add_child(_column(values_text(entry), WIDTH_VALUES, TEXT_COLOR))
	var price := _column(str(_deal.stock(index)) if _depot() else _deal.label(index), WIDTH_PRICE, TEXT_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
	line.add_child(price)
	var minus := _column("-", WIDTH_STEP, HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	var count := _column("-", WIDTH_COUNT, DIM_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	var plus := _column("+", WIDTH_STEP, HEADER_COLOR, HORIZONTAL_ALIGNMENT_CENTER)
	for button: Label in [minus, count, plus]:
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		line.add_child(button)
	count.tooltip_text = I18n.t(TEXT_COUNT_TIP)
	minus.gui_input.connect(_on_step_input.bind(index, -1))
	plus.gui_input.connect(_on_step_input.bind(index, 1))
	count.gui_input.connect(_on_count_input.bind(index))
	var sum := _column("", WIDTH_SUM, CHOSEN_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)
	line.add_child(sum)
	panel.gui_input.connect(_on_row_input.bind(index))
	panel.mouse_entered.connect(_on_row_hover.bind(index, true))
	panel.mouse_exited.connect(_on_row_hover.bind(index, false))
	_rows[index] = {"row": panel, "name": name_label, "price": price, "count": count, "sum": sum, "minus": minus,
		"plus": plus}
	return panel


func _style_row(index: int, count: int) -> void:
	var style: StyleBox = _row_style
	if index == _hover:
		style = _hover_style
	elif count > 0:
		style = _chosen_style
	(_rows[index].row as PanelContainer).add_theme_stylebox_override(&"panel", style)


func _on_row_hover(index: int, inside: bool) -> void:
	if inside:
		_hover = index
		hovered.emit(_deal.item(index))
	elif _hover == index:
		_hover = -1
		hovered.emit(null)
	if screen != null:
		_style_row(index, int(screen.cart().get(_deal.key(index), 0)))


func _on_row_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	accept_event()
	var step := STEP_SHIFT if click.shift_pressed else 1
	_change(index, step if click.button_index == MOUSE_BUTTON_LEFT else -step)


func _on_step_input(event: InputEvent, index: int, direction: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	_change(index, direction * (STEP_SHIFT if click.shift_pressed else 1))


func _on_count_input(event: InputEvent, index: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if screen != null:
		screen.ask_amount(index)


func _change(index: int, delta: int) -> void:
	if screen != null:
		screen.change_amount(index, delta)


## Die Spaltenköpfe rücken um die Breite des Rollbalkens ein, solange er zu sehen ist
func _align_header() -> void:
	var bar := _scroll.get_v_scroll_bar()
	_header_pad.custom_minimum_size.x = bar.get_combined_minimum_size().x if bar.visible else 0.0


func _pad(width: int) -> Control:
	var pad := Control.new()
	pad.custom_minimum_size.x = width
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pad


func _label(text: String, color: Color, expand := false) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate = color
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _column(text: String, width: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := _label(text, color)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = align
	label.clip_text = true
	return label
