class_name CreationListPage
extends PanelContainer
## Unterseite der Charaktererschaffung (G13.1, Mockup `MOCKUP_dsa_char_gen_seite2_var2`): Kampfwerte, Talente oder Zauber
## auf dem großen Pergament. Die Einträge stehen nach Gruppen in Spalten; was nicht auf eine Seite passt, kommt auf die
## nächste (Pfeile links und rechts unten). Steigern wie im Original (Talent bzw. Zauber): ein Klick auf
## einen Eintrag ist ein Versuch; das Ergebnis steht unten. Neben steigerbaren Einträgen steht das Plus; geht es nicht, ist es
## grau, und Klick und Tooltip nennen den Grund (`HeroCreation.why_no_increase`, Nutzerwunsch 26.12.2026).
##
## - **Kampfwerte:** die Kampftalente mit TaW, AT, PA und „Übrig“; bei den Nahkampfwaffen legt das Plus einen offenen
##   Punkt auf AT bzw. PA, sonst verschiebt es einen Punkt herüber (nur bei positivem TaW und nicht unter den Grundwert).
##   „Übrig“ ist rot, solange Punkte offen sind, sonst grün (`WeaponPointColumn`). Schuss- und Wurfwaffen ohne.
## - **Talente:** alle übrigen Gruppen.
## - **Zauber:** nach Herkunft; „Umwandeln“ (Versuche zwischen Talenten und Zaubern, Fortgeschrittene) und beim Magier
##   „AE tauschen“ (10 Zauberversuche gegen W(3..8) AE, Text 62).
##
## „Computer verteilt“ übernimmt die Versuche dieser Art nach der Liste der Klasse.
## Hover und Tooltips macht `CharacterGeneration` über `targets()`.

signal changed

enum Kind { COMBAT, SKILLS, SPELLS }

## Zeilenhöhe der Listen; die Pixelschrift bleibt in ihrer Originalgröße (16), lieber mehr Seiten (Nutzerwunsch
## 14.11.2026: Talente zwei, Zauber drei Seiten)
const ROW_HEIGHT := 13
## Höhe einer Textzeile der Schrift (CelticTime 16)
const LABEL_HEIGHT := 16
const YELLOW := Color(0.949, 0.851, 0.149)
const DIM := Color(0.85, 0.75, 0.6)
const PLUS := "res://assets/eigen/ui/character_screen/plus.png"
const MINUS := "res://assets/eigen/ui/character_screen/minus.png"
const TITLES := ["Kampfwerte", "Talente", "Zauber"]
const TEXT_DONE := "Gelungen! %s steigt auf %d."
const TEXT_FAILED := "Mißlungen. %s bleibt bei %d."
const TEXT_OKAY := "Okay"
const TEXT_TRANSFER_TO_SPELLS := "Wie viele Talentversuche sollen zu Zauberversuchen werden? (höchstens %d)"
const TEXT_TRANSFER_TO_SKILLS := "Wie viele Zauberversuche sollen zu Talentversuchen werden? (höchstens %d)"
const TEXT_ASTRAL := "Sollen 10 Zaubersteigerungsversuche in Astralenergie umgewandelt werden? Die AE steigt um 3 bis 8 Punkte."
const TEXT_ASTRAL_DONE := "Die Astralenergie steigt um %d Punkte."
const TEXT_AUTO_SKILLS := "Soll der Computer die übrigen Talentversuche verteilen?"
const TEXT_AUTO_SPELLS := "Soll der Computer die übrigen Zauberversuche verteilen?"
const TEXT_AUTO_COMBAT := "Soll der Computer die übrigen Talentversuche und die übrigen AT/PA-Punkte verteilen?"

@export var kind := Kind.SKILLS
@export var column_width := 148
@export var column_gap := 8

var creation: HeroCreation
var _page := 0
var _lines: Array[Dictionary] = []
var _pages: Array = []
var _targets: Array[Dictionary] = []
var _busy := false
static var _grey := {}

@onready var _columns: HBoxContainer = %Columns
@onready var _status: Label = %Status


func _ready() -> void:
	%Left.pressed.connect(func() -> void: show_page(_page - 1))
	%Right.pressed.connect(func() -> void: show_page(_page + 1))
	%Auto.pressed.connect(_auto)
	%Transfer.pressed.connect(_transfer)
	%Astral.pressed.connect(_astral)
	resized.connect(func() -> void:
		if creation != null:
			_paginate()
			_rebuild())


func show_for(hero_creation: HeroCreation, page_kind: Kind) -> void:
	creation = hero_creation
	kind = page_kind
	_page = 0
	_pages.clear()
	if is_node_ready():
		_rebuild()   # alte Zeilen weg, bevor die neue Art sie liest
	_status.text = ""
	%Title.text = TITLES[kind]
	_build_lines()
	if not is_node_ready():
		await ready
	await get_tree().process_frame
	_paginate()
	_rebuild()


func is_skill_page() -> bool:
	return kind != Kind.SPELLS


func _build_lines() -> void:
	_lines.clear()
	if kind == Kind.SPELLS:
		var schools: Array[String] = []
		var by_school := {}
		for spell in Database.spells():
			if spell.monster:
				continue
			if not by_school.has(spell.school):
				schools.append(spell.school)
				by_school[spell.school] = []
			by_school[spell.school].append(spell.spell_name)
		for school in schools:
			_lines.append({"header": SkillListPage.school_title(school)})
			for spell_name: String in by_school[school]:
				_lines.append({"name": spell_name})
		return
	for category: Talent.Category in SkillListPage.CATEGORY_NAMES:
		if (category == Talent.Category.COMBAT) != (kind == Kind.COMBAT):
			continue
		_lines.append({"header": SkillListPage.category_title(category)})
		for talent in Database.talents(category):
			_lines.append({"name": talent.talent_name})


func _rows_per_column() -> int:
	return maxi(4, floori(_columns.size.y / ROW_HEIGHT)) if _columns.size.y > 0 else 12


func _column_width() -> int:
	return 300 if kind == Kind.COMBAT else column_width


## Spalten füllen (eine Überschrift steht nie allein unten), dann Seiten aus so vielen Spalten, wie nebeneinander passen
func _paginate() -> void:
	var rows := _rows_per_column()
	var per_page := maxi(1, floori((_columns.size.x + column_gap) / float(_column_width() + column_gap)))
	var columns: Array = []
	var column: Array[Dictionary] = []
	for line in _lines:
		if column.size() >= rows or (line.has("header") and column.size() >= rows - 1):
			columns.append(column)
			column = []
		column.append(line)
	if not column.is_empty():
		columns.append(column)
	_pages.clear()
	for start in range(0, columns.size(), per_page):
		_pages.append(columns.slice(start, start + per_page))
	_page = clampi(_page, 0, maxi(_pages.size() - 1, 0))


func show_page(index: int) -> void:
	if index < 0 or index >= _pages.size():
		return
	_page = index
	_rebuild()


func page_count() -> int:
	return _pages.size()


func current_page() -> int:
	return _page


func _rebuild() -> void:
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	_targets.clear()
	if creation == null or _pages.is_empty():
		return
	for column: Array in _pages[_page]:
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = _column_width()
		box.add_theme_constant_override(&"separation", ROW_HEIGHT - LABEL_HEIGHT)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_columns.add_child(box)
		for line: Dictionary in column:
			if line.has("header"):
				var header := Label.new()
				header.text = line.header
				header.add_theme_color_override(&"font_color", YELLOW)
				header.mouse_filter = Control.MOUSE_FILTER_IGNORE
				box.add_child(header)
			else:
				box.add_child(_row(line.name))
	refresh()


func _row(entry: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.set_meta(&"entry", entry)
	row.gui_input.connect(_on_row_input.bind(entry))
	var name_label := Label.new()
	name_label.text = SkillListPage.display_name(entry, is_skill_page())
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	row.add_child(_value_label("Value", 18))
	var mark := TextureRect.new()
	mark.name = "Mark"
	mark.texture = load(PLUS)
	mark.custom_minimum_size = Vector2(7, 7)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	_targets.append({"control": row, "key": ("spell:" if kind == Kind.SPELLS else "skill:") + entry})
	if kind == Kind.COMBAT:
		var melee := entry in Hero.WEAPON_TYPE_NAMES
		var gap := Control.new()
		gap.custom_minimum_size.x = 10
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
		row.add_child(_caption("AT", melee))
		row.add_child(_value_label("Attack", 18))
		row.add_child(_shift_button(entry, true, melee))
		row.add_child(_caption("PA", melee))
		row.add_child(_value_label("Parry", 18))
		row.add_child(_shift_button(entry, false, melee))
		var gap_open := Control.new()
		gap_open.custom_minimum_size.x = 6
		gap_open.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap_open)
		row.add_child(_caption(I18n.t(WeaponPoints.TEXT_OPEN), melee))
		row.add_child(_value_label("Open", 18))
	return row


func _caption(text: String, shown := true) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate.a = 1.0 if shown else 0.0
	label.add_theme_color_override(&"font_color", DIM)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _value_label(node_name: String, width: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = width
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Plus neben AT bzw. PA: ein Punkt vom anderen Wert hierher (nur Nahkampf)
func _shift_button(entry: String, to_attack: bool, shown: bool) -> TextureButton:
	var button := TextureButton.new()
	button.name = "ToAttack" if to_attack else "ToParry"
	button.texture_normal = load(PLUS)
	button.custom_minimum_size = Vector2(9, 9)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.modulate.a = 1.0 if shown else 0.0
	button.disabled = not shown
	button.pressed.connect(func() -> void:
		if _busy:
			return
		var why := creation.why_no_shift(entry, to_attack, SkillListPage.display_name(entry, true))
		if not why.is_empty():
			_explain(why)
		elif creation.shift_weapon_point(entry, to_attack):
			refresh()
			changed.emit())
	if shown:
		_targets.append({"control": button, "key": ("to_attack:" if to_attack else "to_parry:") + entry})
	return button


## Werte, Plus-Zeichen, Knöpfe und Zähler neu
func refresh() -> void:
	if creation == null:
		return
	var hero := creation.hero
	for target in _targets:
		var control: Control = target.control
		if not control.has_meta(&"entry"):
			continue
		var entry: String = control.get_meta(&"entry")
		var value: int = hero.skills.get(entry, 0) if is_skill_page() else hero.spell_value(entry)
		(control.get_node("Value") as Label).text = str(value)
		var mark := control.get_node("Mark") as TextureRect
		mark.texture = load(PLUS) if creation.can_increase(entry, is_skill_page()) else grey(PLUS)
		mark.modulate.a = 0.0 if creation.automatic() or creation.is_finished() else 1.0
		if kind == Kind.COMBAT and control.has_node("Attack"):
			var melee := entry in Hero.WEAPON_TYPE_NAMES
			(control.get_node("Attack") as Label).text = str(hero.attack_values.get(entry, 0)) if melee else ""
			(control.get_node("Parry") as Label).text = str(hero.parry_values.get(entry, 0)) if melee else ""
			for to_attack: bool in [true, false] if melee else []:
				(control.get_node("ToAttack" if to_attack else "ToParry") as TextureButton).texture_normal = \
					load(PLUS) if creation.why_no_shift(entry, to_attack, "").is_empty() else grey(PLUS)
			WeaponPoints.show_open(control.get_node("Open") as Label, hero, entry)
	var left := hero.skill_increases if is_skill_page() else hero.spell_increases
	%Attempts.text = I18n.t("Steigerungsversuche: %d") % left
	%Attempts.visible = not creation.automatic()
	%Auto.visible = not creation.automatic() and (left > 0 or kind == Kind.COMBAT and hero.open_weapon_total() > 0)
	%Transfer.visible = not creation.automatic() and creation.transfer_left() > 0 and hero.is_spellcaster() \
		and kind != Kind.COMBAT
	%Astral.visible = kind == Kind.SPELLS and creation.astral_offer()
	%Left.disabled = _page <= 0
	%Right.disabled = _page >= _pages.size() - 1
	%Left.visible = _pages.size() > 1
	%Right.visible = _pages.size() > 1
	%PageLabel.text = I18n.t("Seite %d/%d") % [_page + 1, maxi(_pages.size(), 1)] if _pages.size() > 1 else ""


func _on_row_input(event: InputEvent, entry: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		attempt(entry)


## Ein Steigerungsversuch für `entry` (Klick auf die Zeile)
func attempt(entry: String) -> void:
	if _busy or creation == null or creation.automatic():
		return
	var is_skill := is_skill_page()
	var hero := creation.hero
	var title := SkillListPage.display_name(entry, is_skill)
	var why := creation.why_no_increase(entry, is_skill, title)
	if not why.is_empty():
		_explain(why)
		return
	var result := creation.increase(entry, is_skill)
	var value: int = hero.skills.get(entry, 0) if is_skill else hero.spell_value(entry)
	match result:
		AdvancementRules.Result.INCREASED:
			_status.text = I18n.t(TEXT_DONE) % [title, value]
			Audio.play_fx(Fx.MONEY)
		AdvancementRules.Result.FAILED:
			_status.text = NltTexts.text("CMASK", 60) if creation.failures(entry, is_skill) >= GameState.rules.advancement.max_failures() \
				else I18n.t(TEXT_FAILED) % [title, value]
	refresh()
	changed.emit()


## Fenster mit dem Grund, warum es nicht geht
func _explain(text: String) -> void:
	_status.text = ""
	_busy = true
	await Ui.choose(text, [I18n.t(TEXT_OKAY)])
	_busy = false


## Graue Fassung eines Plus- bzw. Minuszeichens
static func grey(path: String) -> Texture2D:
	if not _grey.has(path):
		var image := (load(path) as Texture2D).get_image()
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				var light := 0.3 + 0.35 * color.get_luminance()
				image.set_pixel(x, y, Color(light, light, light, color.a * 0.75))
		_grey[path] = ImageTexture.create_from_image(image)
	return _grey[path]


func _auto() -> void:
	if _busy:
		return
	_busy = true
	var text := TEXT_AUTO_COMBAT if kind == Kind.COMBAT else (TEXT_AUTO_SKILLS if is_skill_page() else TEXT_AUTO_SPELLS)
	var yes := await Ui.confirm(I18n.t(text))
	_busy = false
	if yes:
		creation.distribute(is_skill_page())
		if kind == Kind.COMBAT:
			creation.assign_open_weapon_points()
		_status.text = ""
		refresh()
		changed.emit()


func _transfer() -> void:
	if _busy:
		return
	var hero := creation.hero
	var from_skills := is_skill_page()
	var most := mini(creation.transfer_left(), hero.skill_increases if from_skills else hero.spell_increases)
	if most <= 0:
		return
	_busy = true
	var amount := await Ui.number((I18n.t(TEXT_TRANSFER_TO_SPELLS) if from_skills else I18n.t(TEXT_TRANSFER_TO_SKILLS)) % most, 0, most)
	_busy = false
	if amount > 0:
		creation.transfer(amount if from_skills else -amount)
		refresh()
		changed.emit()


func _astral() -> void:
	if _busy or not creation.astral_offer():
		return
	_busy = true
	var yes := await Ui.confirm(I18n.t(TEXT_ASTRAL))
	_busy = false
	if yes:
		_status.text = I18n.t(TEXT_ASTRAL_DONE) % creation.trade_for_astral()
		refresh()
		changed.emit()


## Bedienfelder für Umrandung und Tooltip: {control, key}
func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for button: Control in [%Left, %Right]:
		if button.visible and not (button as Button).disabled:
			result.append({"control": button, "key": "page_left" if button == %Left else "page_right"})
	for button: Control in [%Auto, %Transfer, %Astral]:
		if button.visible:
			result.append({"control": button, "key": "button:" + button.name})
	result.append_array(_targets)
	return result
