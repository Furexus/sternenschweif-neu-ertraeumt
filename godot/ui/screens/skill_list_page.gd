class_name SkillListPage
extends Control
## Talent- bzw. Zauberseite des Inventars (11.11.2026): ersetzt alles rechts vom Schwert außer Kopfpapier und Knöpfen.
## Die Einträge stehen nach Gruppen (Überschriften gelb) in Spalten; passt nicht alles auf eine Seite, verteilt die Seite
## sie auf so wenige Reiter wie nötig. Neben jedem Eintrag erscheint beim Stufenaufstieg das Plus-Zeichen, solange
## Steigerungsversuche übrig sind und der Eintrag noch steigen kann. Steigern, Tooltips und Umrandung macht der
## `CharacterScreen` (er fragt `targets()` und `tooltip_for()`).
##
## Die Kampftalente stehen auf einem eigenen ersten Reiter (17.12.2026) mit AT, PA und „Übrig“ (`WeaponPoints`): offene
## Punkte aus dem Stufenaufstieg legt das Plus neben AT bzw. PA dorthin, das Minus nimmt sie zurück, solange der Aufstieg läuft.

enum Kind { SKILLS, SPELLS }

const ROW_HEIGHT := 12
const PLUS := "res://assets/eigen/ui/character_screen/plus.png"
const MINUS := "res://assets/eigen/ui/character_screen/minus.png"
const YELLOW := Color(0.949, 0.851, 0.149)
## Interne Namen der Talentgruppen (Schlüssel, z. B. für `CharacterScreen.skill_category_descriptions`); angezeigt wird
## `category_title` aus den Originaltexten
const CATEGORY_NAMES := {Talent.Category.COMBAT: "Kampf", Talent.Category.BODY: "Körper",  # NO_TRANSLATE
	Talent.Category.SOCIAL: "Gesellschaft", Talent.Category.NATURE: "Natur", Talent.Category.KNOWLEDGE: "Wissen",
	Talent.Category.CRAFT: "Handwerk", Talent.Category.INTUITION: "Intuition"}
## Überschriften der Talentgruppen im Original (GLOBLTXT 127–133: Kampf, Körper, Gesellschaft, Wissen, Handwerk, Natur,
## Intuition)
const CATEGORY_TEXTS := {Talent.Category.COMBAT: 127, Talent.Category.BODY: 128, Talent.Category.SOCIAL: 129,
	Talent.Category.KNOWLEDGE: 130, Talent.Category.CRAFT: 131, Talent.Category.NATURE: 132, Talent.Category.INTUITION: 133}

@export var kind := Kind.SKILLS
## Breite einer Spalte und Abstand zwischen den Spalten
@export var column_width := 120
@export var column_gap := 5
## Aussehen der Reiter (wie die Knöpfe des Inventars)
@export var tab_style: StyleBox
@export var tab_style_disabled: StyleBox
## Namen mit Umlauten aus dem Original (GLOBLTXT 75 + Talentnummer bzw. 133 + Zaubernummer)
static func display_name(entry: String, is_skill: bool) -> String:
	if is_skill:
		var talent := Database.talent(entry)
		return NltTexts.text("GLOBLTXT", 75 + talent.engine_index) if talent != null else entry
	var spell := Database.spell(entry)
	if spell != null and spell.number == Hailstorm.NUMBER and Hailstorm.active():
		return I18n.t(Hailstorm.TEXT_NAME)
	return NltTexts.text("GLOBLTXT", 133 + spell.number) if spell != null else entry


## Text unten, solange Versuche übrig sind (kurz, damit er neben den Reitern Platz hat); {count}
@export var attempts_text := "Versuche: {count}"  # TR
## Tooltip dazu; {count}
@export var attempts_tip := "Steigerungsversuche: noch {count}"  # TR

@onready var _columns: HBoxContainer = %Columns
@onready var _tabs: HBoxContainer = %Tabs
@onready var _attempts: Label = %Attempts
@onready var _transfer: Button = %Transfer

## Knopf „Umwandeln“ gedrückt (der `CharacterScreen` fragt nach der Zahl)
signal transfer_requested
## Ein offener AT/PA-Punkt wurde verteilt
signal weapon_point_assigned

## Breite der Kampfspalte (ein eigener Reiter)
const COMBAT_COLUMN_WIDTH := 300

var _hero: Hero
var _page := 0
## Alle Zeilen: {"header": String} oder {"name": String}
var _lines: Array[Dictionary] = []
## Seiten aus Spalten aus Zeilen
var _pages: Array = []
## Bedienfelder der gezeigten Seite: {"control", "key"}
var _targets: Array[Dictionary] = []
## Eintragsname → Plus-Zeichen der gezeigten Seite
var _marks: Dictionary[String, Control] = {}


func _ready() -> void:
	_build_lines()
	_style_button(_transfer)
	_transfer.pressed.connect(transfer_requested.emit)
	visibility_changed.connect(_update_transfer)


func _style_button(button: Button) -> void:
	for style_name in [&"normal", &"hover", &"pressed", &"focus"]:
		if tab_style != null:
			button.add_theme_stylebox_override(style_name, tab_style)
	if tab_style_disabled != null:
		button.add_theme_stylebox_override(&"disabled", tab_style_disabled)


func _build_lines() -> void:
	_lines.clear()
	if kind == Kind.SKILLS:
		for category: Talent.Category in CATEGORY_NAMES:
			_lines.append({"header": category_title(category)})
			for talent in Database.talents(category):
				_lines.append({"name": talent.talent_name})
		return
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
		_lines.append({"header": school_title(school)})
		for spell_name: String in by_school[school]:
			_lines.append({"name": spell_name})


## Zeilen je Spalte aus der Höhe der Spaltenfläche
func _rows_per_column() -> int:
	return maxi(4, floori(_columns.size.y / ROW_HEIGHT)) if _columns.size.y > 0 else 20


## Spalten füllen; eine Überschrift steht nie allein unten in einer Spalte. Reicht eine Seite nicht, gibt es Reiter.
func _paginate() -> void:
	var rows := _rows_per_column()
	var per_page := maxi(1, floori((_columns.size.x + column_gap) / float(column_width + column_gap)))
	var columns: Array = []
	var column: Array[Dictionary] = []
	_pages.clear()
	var lines := _lines
	if kind == Kind.SKILLS:
		# Kampf als eigener Reiter (eine breite Spalte), die übrigen Gruppen danach
		var combat: Array[Dictionary] = []
		var rest: Array[Dictionary] = []
		var in_combat := false
		for line in _lines:
			if line.has("header"):
				in_combat = line.header == category_title(Talent.Category.COMBAT)
			(combat if in_combat else rest).append(line)
		_pages.append([combat])
		lines = rest
	for i in lines.size():
		var line := lines[i]
		var full := column.size() >= rows or (line.has("header") and column.size() >= rows - 1)
		if full:
			columns.append(column)
			column = []
		column.append(line)
	if not column.is_empty():
		columns.append(column)
	for start in range(0, columns.size(), per_page):
		_pages.append(columns.slice(start, start + per_page))
	_page = clampi(_page, 0, maxi(_pages.size() - 1, 0))


func show_hero(hero: Hero) -> void:
	_hero = hero
	if not is_node_ready():
		await ready
	await get_tree().process_frame
	_paginate()
	_rebuild()


func show_page(index: int) -> void:
	_page = index
	_rebuild()


func page_count() -> int:
	return _pages.size()


func _rebuild() -> void:
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_targets.clear()
	_marks.clear()
	if _hero == null or _pages.is_empty():
		return
	var combat_page := is_combat_page()
	for column: Array in _pages[_page]:
		var box := VBoxContainer.new()
		box.custom_minimum_size.x = COMBAT_COLUMN_WIDTH if combat_page else column_width
		box.add_theme_constant_override(&"separation", -2)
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
				box.add_child(_combat_row(line.name) if combat_page else _row(line.name))
	if _pages.size() > 1:
		for i in _pages.size():
			var tab := Button.new()
			tab.text = _tab_title(i)
			tab.focus_mode = Control.FOCUS_NONE
			tab.disabled = i == _page
			tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tab.custom_minimum_size.y = 16
			for style_name in [&"normal", &"hover", &"pressed", &"focus"]:
				if tab_style != null:
					tab.add_theme_stylebox_override(style_name, tab_style)
			if tab_style_disabled != null:
				tab.add_theme_stylebox_override(&"disabled", tab_style_disabled)
			tab.add_theme_color_override(&"font_disabled_color", YELLOW)
			tab.pressed.connect(show_page.bind(i))
			_tabs.add_child(tab)
			_targets.append({"control": tab, "key": "page:%d" % i})
	refresh()


## Reiter heißt nach der ersten und letzten Gruppe der Seite
func _tab_title(index: int) -> String:
	var headers: Array[String] = []
	for column: Array in _pages[index]:
		for line: Dictionary in column:
			if line.has("header"):
				headers.append(line.header)
	if headers.is_empty():
		return I18n.t("Seite %d") % (index + 1)
	return headers[0] if headers.size() == 1 else "%s – %s" % [headers[0], headers[-1]]


func _row(entry: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var name_label := Label.new()
	name_label.text = display_name(entry, kind == Kind.SKILLS)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var value := Label.new()
	value.name = "Value"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.custom_minimum_size.x = 16
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value)
	var gap := Control.new()
	gap.custom_minimum_size.x = 4
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var mark := TextureRect.new()
	mark.texture = load(PLUS)
	mark.custom_minimum_size = Vector2(7, 7)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	_targets.append({"control": row, "key": ("skill:" if kind == Kind.SKILLS else "spell:") + entry})
	_marks[entry] = mark
	row.set_meta(&"entry", entry)
	return row


## Zeigt die Seite die Kampftalente (eigener Reiter)?
func is_combat_page() -> bool:
	return kind == Kind.SKILLS and _page == 0 and not _pages.is_empty()


## Kampftalent: Name, TaW, Plus; bei Nahkampfwaffen AT und PA (je mit Plus für einen offenen Punkt) und „Übrig“
func _combat_row(entry: String) -> HBoxContainer:
	var row := _row(entry)
	# Schuss- und Wurfwaffen: dieselben Spalten leer, damit TaW und Plus untereinander stehen
	var melee := entry in Hero.WEAPON_TYPE_NAMES
	row.add_child(_spacer(12))
	row.add_child(_caption("AT", melee))
	row.add_child(_spacer(3))
	row.add_child(_point_button(entry, true, melee, true))
	row.add_child(_number("Attack"))
	row.add_child(_point_button(entry, true, melee))
	row.add_child(_spacer(4))
	row.add_child(_caption("PA", melee))
	row.add_child(_spacer(3))
	row.add_child(_point_button(entry, false, melee, true))
	row.add_child(_number("Parry"))
	row.add_child(_point_button(entry, false, melee))
	row.add_child(_spacer(10))
	row.add_child(_caption(I18n.t(WeaponPoints.TEXT_OPEN), melee))
	row.add_child(_number("Open"))
	return row


func _spacer(width: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _caption(text: String, shown := true) -> Label:
	var label := Label.new()
	label.text = text
	label.modulate.a = 1.0 if shown else 0.0
	label.add_theme_color_override(&"font_color", Color(0.85, 0.75, 0.6))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _number(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.custom_minimum_size.x = 18
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Plus neben AT bzw. PA: legt einen offenen Punkt dorthin (nur sichtbar, solange Punkte offen sind). `take`: Minus, nimmt einen Punkt des
## laufenden Aufstiegs wieder weg (nur sichtbar, wenn einer dort liegt)
func _point_button(entry: String, to_attack: bool, melee: bool, take := false) -> TextureButton:
	var button := TextureButton.new()
	button.name = ("From" if take else "To") + ("Attack" if to_attack else "Parry")
	button.texture_normal = load(MINUS if take else PLUS)
	button.custom_minimum_size = Vector2(9, 9)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void:
		var rules := GameState.rules.advancement
		var weapon_type := Hero.WEAPON_TYPE_NAMES.find(entry) as Hero.WeaponType
		if _hero != null and (rules.take_weapon_point(_hero, weapon_type, to_attack) if take
				else rules.place_weapon_point(_hero, weapon_type, to_attack)):
			refresh()
			weapon_point_assigned.emit())
	button.set_meta(&"melee", melee)
	if melee:
		_targets.append({"control": button, "key": ("from_" if take else "to_") + ("attack:" if to_attack else "parry:") + entry})
	return button


## Werte und Plus-Zeichen neu (nach einer Steigerung oder einem Heldenwechsel)
func refresh() -> void:
	if _hero == null:
		return
	for target in _targets:
		var control: Control = target.control
		if not control.has_meta(&"entry"):
			continue
		var entry: String = control.get_meta(&"entry")
		var value: int = _hero.skills.get(entry, 0) if kind == Kind.SKILLS else _hero.spell_value(entry)
		(control.get_node("Value") as Label).text = str(value)
		_marks[entry].modulate.a = 1.0 if can_increase(entry) else 0.0
		if control.has_node("Open"):
			var melee := entry in Hero.WEAPON_TYPE_NAMES
			(control.get_node("Attack") as Label).text = str(_hero.attack_values.get(entry, 0)) if melee else ""
			(control.get_node("Parry") as Label).text = str(_hero.parry_values.get(entry, 0)) if melee else ""
			WeaponPoints.show_open(control.get_node("Open") as Label, _hero, entry)
			var open: bool = _hero.open_weapon_points.get(entry, 0) > 0
			var rules := GameState.rules.advancement
			var weapon_type := Hero.WEAPON_TYPE_NAMES.find(entry) as Hero.WeaponType
			_show_button(control.get_node("ToAttack"), open)
			_show_button(control.get_node("ToParry"), open)
			_show_button(control.get_node("FromAttack"), melee and rules.can_take_weapon_point(_hero, weapon_type, true))
			_show_button(control.get_node("FromParry"), melee and rules.can_take_weapon_point(_hero, weapon_type, false))
	var count := attempts()
	_attempts.text = I18n.t(attempts_text).format({"count": count})
	_attempts.tooltip_text = I18n.t(attempts_tip).format({"count": count})
	_attempts.visible = count > 0 and GameState.game_mode == GameState.GameMode.ADVANCED
	_update_transfer()


func _show_button(button: TextureButton, on: bool) -> void:
	button.modulate.a = 1.0 if on else 0.0
	button.disabled = not on
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW


## „Umwandeln“ nur, solange diese Seite gezeigt wird und umgewandelt werden kann (der Knopf kann in einer fremden
## Knopfspalte stehen, `move_transfer_to`)
func _update_transfer() -> void:
	_transfer.visible = visible and can_transfer()


## Knopf „Umwandeln“ (steht nach `move_transfer_to` nicht mehr in dieser Seite)
func transfer_button() -> Button:
	return _transfer


## Knopf „Umwandeln“ in eine andere Knopfspalte setzen (Charakterbildschirm: rechte Spalte unter „Computer verteilt“,
## Playtest 20.12.2026 – unten neben den Reitern war kein Platz)
func move_transfer_to(container: Container, index: int) -> void:
	_transfer.reparent(container, false)
	container.move_child(_transfer, mini(index, container.get_child_count() - 1))


## Umwandeln möglich: Profi-Modus, Zauberkundiger mit offenem Kontingent aus dem Aufstieg und Versuchen auf dieser Seite
func can_transfer() -> bool:
	return _hero != null and GameState.game_mode == GameState.GameMode.ADVANCED and _hero.is_spellcaster() \
			and _hero.open_transfer > 0 and attempts() > 0


func attempts() -> int:
	if _hero == null:
		return 0
	return _hero.skill_increases if kind == Kind.SKILLS else _hero.spell_increases


## Kann der Eintrag gerade einen Versuch bekommen? (Profi-Modus, Versuche übrig, nicht gesperrt, unter 18)
func can_increase(entry: String) -> bool:
	if _hero == null or GameState.game_mode != GameState.GameMode.ADVANCED or attempts() <= 0:
		return false
	if kind == Kind.SPELLS and not _hero.is_spellcaster():
		return false
	return GameState.rules.advancement.can_attempt(_hero, entry, kind == Kind.SKILLS)


func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = [{"control": _transfer, "key": "transfer"}]
	result.append_array(_targets)
	return result


## Überschrift einer Talentgruppe in der Sprache der eingerichteten Daten
static func category_title(category: Talent.Category) -> String:
	return NltTexts.text("GLOBLTXT", CATEGORY_TEXTS[category])


## Zauberschulen (`Spell.school`, deutsch aus den Referenzdaten) in der Reihenfolge von GLOBLTXT 219–230
const SCHOOLS := ["Antimagie", "Beherrschung", "Dämonologie", "Elemente", "Bewegung", "Heilung", "Hellsicht",  # NO_TRANSLATE
	"Illusion", "Kampf", "Verständigung", "Verwandlung", "Veränderung"]  # NO_TRANSLATE
const GLOBL_SCHOOLS := 219


## Anzeigename einer Zauberschule in der Sprache der Originaltexte (`Spell.school` bleibt der deutsche Schlüssel)
static func school_title(school: String) -> String:
	if school == Hailstorm.SCHOOL:
		return I18n.t(Hailstorm.TEXT_SCHOOL)
	var index := SCHOOLS.find(school)
	return NltTexts.text("GLOBLTXT", GLOBL_SCHOOLS + index) if index >= 0 else school
