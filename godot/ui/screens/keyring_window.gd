class_name KeyringWindow
extends PanelContainer
## Kleines Fenster mit den Schlüsseln am Schlüsselbund (Nutzerwunsch 21.12.2026): je Schlüssel ein Platz im Stil der
## Rucksackplätze, möglichst quadratisch angeordnet (drei Schlüssel: 2 × 2, unten rechts leer). Öffnet im Inventar per
## Doppelklick auf den Schlüsselbund oder Rechtsklick „Schlüssel entnehmen“; das Nehmen, Ablegen und Schließen steuert
## `CharacterScreen`. Die Schlüssel stehen in `Item.attached` des Schlüsselbunds (`ItemCollectionsDSA2`).

## Abstand zum Platz des Schlüsselbunds und zum Bildrand
const GAP := 6.0
const BACKGROUND := Color(0.10, 0.07, 0.04, 0.97)
const BORDER := Color(0.55, 0.42, 0.20)

## Wessen Schlüsselbund auf welchem Platz
var hero: Hero
var ring_slot := ""
var _grid := GridContainer.new()
var _slots: Array[Panel] = []
var _slot_style: StyleBox
var _slot_size := Vector2.ZERO
## Rechteck des Schlüsselbund-Platzes (Bildschirm), neben dem das Fenster steht
var _anchor := Rect2()


func _init() -> void:
	top_level = true
	visible = false
	# Knöpfe und Tooltips darunter reagieren nicht (die Klicks wertet `CharacterScreen` vorher aus)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.border_color = BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grid)


## Öffnen für den Schlüsselbund `slot_name` von `owner_hero`; Aussehen und Abstand der Plätze wie im Rucksack
func open(owner_hero: Hero, slot_name: String, anchor: Rect2, slot_style: StyleBox, slot_size: Vector2,
		separation: int) -> void:
	hero = owner_hero
	ring_slot = slot_name
	_anchor = anchor
	_slot_style = slot_style
	_slot_size = slot_size
	_grid.add_theme_constant_override("h_separation", separation)
	_grid.add_theme_constant_override("v_separation", separation)
	visible = true
	refresh()


func close() -> void:
	visible = false
	hero = null
	ring_slot = ""


func is_open() -> bool:
	return visible and hero != null


## Die Gegenstände am Bund, in der Reihenfolge des Anhängens (Nummern)
func keys() -> Array[int]:
	var ring := hero.item_at(ring_slot) if hero != null else null
	var result: Array[int] = []
	if ring != null:
		result.assign(ring.attached)
	return result


## Plätze neu bauen (nach jedem Nehmen und Anhängen); Größe und Lage neben dem Schlüsselbund, im Bild gehalten
func refresh() -> void:
	if not is_open():
		return
	var list := keys()
	for slot in _slots:
		_grid.remove_child(slot)
		slot.queue_free()
	_slots.clear()
	_grid.columns = maxi(1, ceili(sqrt(float(list.size()))))
	for key_index in list:
		var slot := Panel.new()
		slot.custom_minimum_size = _slot_size
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _slot_style != null:
			slot.add_theme_stylebox_override("panel", _slot_style)
		var icon := TextureRect.new()
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = Database.item(key_index).icon
		slot.add_child(icon)
		_grid.add_child(slot)
		_slots.append(slot)
	reset_size()
	var screen := get_viewport_rect().size
	var at := Vector2(_anchor.end.x + GAP, _anchor.position.y)
	if at.x + size.x > screen.x - GAP:
		at.x = _anchor.position.x - GAP - size.x
	at.y = clampf(at.y, GAP, maxf(GAP, screen.y - size.y - GAP))
	global_position = at


## Liegt `point` im Fenster?
func contains(point: Vector2) -> bool:
	return is_open() and get_global_rect().has_point(point)


## Nummer des Platzes unter `point`, −1 ohne
func index_at(point: Vector2) -> int:
	if not is_open():
		return -1
	for i in _slots.size():
		if _slots[i].get_global_rect().has_point(point):
			return i
	return -1


## Bedienfelder für Umrandung und Tooltip im Inventar (`CharacterScreen._target_at`): Schlüssel `keyring:<Platz>`
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_open():
		return result
	for i in _slots.size():
		result.append({"control": _slots[i], "key": "keyring:%d" % i})
	return result
