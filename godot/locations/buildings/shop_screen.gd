class_name ShopScreen
extends Control
## Der Ladenbildschirm (Fahrplan G7.2, `docs/regeln/HANDEL.md`): liegt im 3D-Fenster über der
## Animation des Hauses, das Menü in den HUD-Sockeln. Was er zeigt und wie abgeschlossen wird, sagt
## das Geschäft (`ShopDeal`): Kaufen und Verkaufen im Laden, die Reparatur beim Schmied, Einlagern und
## Abholen im Lagerhaus (G7.5) – im Original derselbe Bildschirm.
##
## Aufbau nach dem Ladenbildschirm des Originals: je Seite 15 Einträge mit
## Bild und Beschriftung, Linksklick legt in den Korb (Stapel fragen nach der Zahl), Rechtsklick legt
## zurück (SHOP 13). Icons: abschließen (23, „Feilschen“), Seiten (26, 27, ab 16 Einträgen), anderer
## Held (28, wenn das Geschäft einen kennt), Fertig (8, ohne Abschluss zurück).
##
## Modern (`Settings.shop_style`, Nutzerwunsch 21.12.2026): statt Raster und Seiten die Liste `ShopList` an derselben
## Stelle, mit demselben Korb und Abschluss, für alle Geschäfte; ohne Seiten-Icons.

## Fertig: abgeschlossen bzw. abgebrochen; `thrown_out`: auch das Haus verlassen
signal finished(thrown_out: bool)

const SELECTED := Color(1, 0.85, 0.2)
const UNSELECTABLE := Color(0.55, 0.55, 0.55)

var deal: ShopDeal = null
var hud: Hud
## Korb: `ShopDeal.key` → Stück
var _cart: Dictionary = {}
var _page := 0
var _busy := false
## Moderne Kaufliste (erst bei Bedarf gebaut)
var _list: ShopList = null


func _ready() -> void:
	visible = false
	var slots := %Grid.get_children()
	for i in slots.size():
		var slot: Control = slots[i]
		slot.gui_input.connect(_on_slot_input.bind(i))
		slot.mouse_entered.connect(_show_info.bind(i))
		slot.mouse_exited.connect(_mark_heroes.bind(null))


## Das Geschäft `shop_deal` zeigen; endet mit `finished`. Liefert false, wenn es gar nicht erst
## aufgeht (dann kam `finished` schon).
func open(shop_deal: ShopDeal) -> bool:
	deal = shop_deal
	_cart.clear()
	_page = 0
	if not await deal.start():
		finished.emit(false)
		return false
	visible = true
	_use_list(modern())
	if hud != null:
		hud.icon_pressed.connect(_on_icon)
		hud.portrait_clicked.connect(_switch_to)
	_refresh()
	return true


## Wartet der Bildschirm nicht auf den Spieler (Abschluss, Feilschen)?
func busy() -> bool:
	return _busy


## Zeigt der Bildschirm die moderne Liste?
func modern() -> bool:
	return deal != null and Settings.shop_style == Settings.ShopStyle.MODERN


## Der Korb (Schlüssel → Stück)
func cart() -> Dictionary:
	return _cart


## Die moderne Kaufliste (null, solange sie nie gebraucht wurde)
func list() -> ShopList:
	return _list


## Liste statt Raster (bzw. zurück); die Liste nimmt die Fläche von Kopfzeile, Raster und Infozeile ein
func _use_list(on: bool) -> void:
	if on and _list == null:
		_list = ShopList.new()
		_list.name = "List"
		_list.screen = self
		_list.position = Vector2(%Grid.position.x + ShopList.LEFT_MARGIN, %Title.position.y)
		_list.size = Vector2(%Grid.size.x - ShopList.LEFT_MARGIN, %Info.position.y + %Info.size.y - %Title.position.y)
		_list.hovered.connect(_mark_heroes)
		add_child(_list)
	for node: Control in [%Title, %Money, %Cart, %Grid, %Info]:
		node.visible = not on
	if _list != null:
		_list.visible = on
	if on:
		_list.show_deal(deal)


## Moderne Liste: `delta` Stück des Eintrags `index` dazu (negativ: zurück); höchstens so viele, wie da sind (außer beim
## Kaufen), dazu dieselben Prüfungen wie im Raster (`ShopDeal.add_block`) mit der Meldung des Originals; bei
## `ShopDeal.single` (Reparatur) ersetzt ein neuer Eintrag den Korb
func change_amount(index: int, delta: int) -> void:
	if _busy or not visible or delta == 0 or not deal.selectable(index):
		return
	_busy = true
	var key: Variant = deal.key(index)
	var have: int = _cart.get(key, 0)
	if delta > 0 and not deal is ShopBuyDeal:
		delta = mini(delta, deal.stock(index) - have)
	if delta > 0:
		if deal.single() and not _cart.has(key):
			_cart.clear()
		var block := deal.add_block(index, _cart, delta)
		if not block.is_empty():
			await Ui.message(block)
		else:
			_cart[key] = have + delta
	elif have > 0:
		if have + delta <= 0:
			_cart.erase(key)
		else:
			_cart[key] = have + delta
	_busy = false
	_refresh()


## Moderne Liste: die Anzahl der Ware `index` eingeben (0 legt sie zurück)
func ask_amount(index: int) -> void:
	if _busy or not visible or not deal.selectable(index):
		return
	if deal.stock(index) <= 1 and not deal is ShopBuyDeal:
		await change_amount(index, -1 if _cart.has(deal.key(index)) else 1)
		return
	_busy = true
	var key: Variant = deal.key(index)
	var have: int = _cart.get(key, 0)
	var value: int = await Ui.number(deal.how_many_text(index), 0,
		ShopDeal.MAX_COUNT if deal is ShopBuyDeal else deal.stock(index))
	if value != Ui.CANCELLED and value != have:
		var block := deal.add_block(index, _cart, value - have) if value > have else ""
		if not block.is_empty():
			await Ui.message(block)
		elif value <= 0:
			_cart.erase(key)
		else:
			_cart[key] = value
	_busy = false
	_refresh()


func close() -> void:
	visible = false
	_mark_heroes(null)
	if hud != null and hud.icon_pressed.is_connected(_on_icon):
		hud.icon_pressed.disconnect(_on_icon)
	if hud != null and hud.portrait_clicked.is_connected(_switch_to):
		hud.portrait_clicked.disconnect(_switch_to)


func _icons() -> Array[int]:
	var result: Array[int] = [ShopDeal.ICON_CONCLUDE]
	if deal.goods.size() > ShopDeal.PAGE and not modern():
		result.append_array([ShopDeal.ICON_NEXT, ShopDeal.ICON_PREVIOUS])
	if deal.has_other_hero():
		result.append(ShopDeal.ICON_OTHER_HERO)
	result.append(ShopDeal.ICON_DONE)
	return result


func _refresh() -> void:
	if hud != null:
		hud.set_icons(_icons())
	if modern():
		_list.refresh(_cart)
		return
	%Title.text = deal.title()
	%Money.text = GameState.rules.trade.money_text(GameState.active().money_heller)
	%Cart.text = deal.summary(_cart)
	var slots := %Grid.get_children()
	for i in slots.size():
		var index := _page * ShopDeal.PAGE + i
		var slot: Control = slots[i]
		var item := deal.item(index)
		slot.visible = item != null
		if item == null:
			continue
		(slot.get_node("Icon") as TextureRect).texture = item.icon
		var label: Label = slot.get_node("Price")
		label.text = deal.label(index)
		label.modulate = Color.WHITE if deal.selectable(index) else UNSELECTABLE
		var count: int = _cart.get(deal.key(index), 0)
		(slot.get_node("Count") as Label).text = "×%d" % count if count > 0 else ""
		slot.self_modulate = SELECTED if count > 0 else Color.WHITE


func _on_slot_input(event: InputEvent, slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed) or _busy or InputManager.pointer_blocked():
		return
	var index := _page * ShopDeal.PAGE + slot
	if deal.item(index) == null:
		return
	_busy = true
	if event.button_index == MOUSE_BUTTON_LEFT:
		await _add(index)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		await _remove(index)
	_busy = false
	_refresh()
	_show_info(slot)


## In den Korb, so viel das Geschäft zulässt; bei `ShopDeal.single` ersetzt es den Korb
func _add(index: int) -> void:
	if not deal.selectable(index):
		return
	if deal.single() and not _cart.has(deal.key(index)):
		_cart.clear()
	var amount := await deal.amount_to_add(index, _cart)
	if amount > 0:
		_cart[deal.key(index)] = int(_cart.get(deal.key(index), 0)) + amount


## Zurücklegen; Stapel fragen, wie viele (SHOP 13)
func _remove(index: int) -> void:
	var have: int = _cart.get(deal.key(index), 0)
	if have <= 0:
		return
	var amount := 1
	if have > 1:
		amount = await ShopDeal.ask(NltTexts.text(ShopDeal.SHOP, ShopDeal.TEXT_HOW_MANY_BACK)
			% deal.item(index).with_article(Item.Case.ACCUSATIVE, false, true), have)
	if amount <= 0:
		return
	if have - amount <= 0:
		_cart.erase(deal.key(index))
	else:
		_cart[deal.key(index)] = have - amount


func _on_icon(icon: int) -> void:
	if _busy:
		return
	_busy = true
	match icon:
		ShopDeal.ICON_NEXT:
			if (_page + 1) * ShopDeal.PAGE < deal.goods.size():
				_page += 1
		ShopDeal.ICON_PREVIOUS:
			_page = maxi(0, _page - 1)
		ShopDeal.ICON_OTHER_HERO:
			if deal.has_other_hero() and await deal.other_hero():
				_page = 0
		ShopDeal.ICON_CONCLUDE:
			await _conclude()
			_busy = false
			return
		ShopDeal.ICON_DONE:
			_busy = false
			close()
			finished.emit(false)
			return
	_busy = false
	_refresh()


## Zum Helden `hero` wechseln (Verkaufen: Klick aufs Portrait, PT20); der Korb bleibt
func _switch_to(hero: Hero) -> void:
	if _busy or not visible or not deal.switch_hero(hero):
		return
	_page = 0
	_refresh()


## Pfeil links/rechts: der vorige bzw. nächste Held, der handeln kann (PT20)
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or _busy or deal == null or deal.current_hero() == null or not event.pressed or event.is_echo():
		return
	var step := 0
	if event.is_action("ui_left"):
		step = -1
	elif event.is_action("ui_right"):
		step = 1
	if step == 0:
		return
	var able: Array = ShopDeal.group().filter(func(hero: Hero) -> bool: return hero.can_act())
	var at := able.find(deal.current_hero())
	if able.size() > 1 and at >= 0:
		get_viewport().set_input_as_handled()
		_switch_to(able[(at + step + able.size()) % able.size()])


## Abschließen; bleibt das Geschäft offen, zeigt der Bildschirm den neuen Stand
func _conclude() -> void:
	var result := await deal.conclude(_cart)
	if result == ShopDeal.Result.OPEN:
		_refresh()
		return
	close()
	finished.emit(result == ShopDeal.Result.THROWN_OUT)


func _show_info(slot: int) -> void:
	var index := _page * ShopDeal.PAGE + slot
	%Info.text = deal.info(index, _cart.get(deal.key(index), 0)) if deal.item(index) != null else ""
	_mark_heroes(deal.item(index))


## Waffen und Rüstungen: die Portraits der Helden blau (darf den Gegenstand benutzen) bzw. rot (darf nicht) umranden;
## andere Gegenstände und ohne Gegenstand keine Rahmen (PT19)
func _mark_heroes(item: Item) -> void:
	if hud == null:
		return
	var colors := {}
	if item != null and not CharacterScreen.equip_slots(item).is_empty():
		var heroes: Array = GameState.active().members.duplicate()
		if GameState.guest != null:
			heroes.append(GameState.guest)
		for hero: Hero in heroes:
			colors[hero] = CharacterScreen.ALLOWED_COLOR if hero.can_use_item(item) else CharacterScreen.FORBIDDEN_COLOR
	hud.mark_portraits(colors)
