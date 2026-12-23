class_name DiaryScreen
extends Control
## Das Tagebuch (G6.7) als eigener Bildschirm im 16:9-Buch: immer zwei Seiten zugleich, Pixel 1:1. Aufbau in
## `DiaryScreen.tscn` (Container auf die beiden Textflächen des Buchs, x 86–302 und 339–555, y 36–295); das Skript
## füllt nur Seiten und Texte. Einträge aus `WorldState.diary` (`Diary`), umbrochen und auf Seiten verteilt wie im
## Original (Kopf mit Ort und Datum, sobald Tag oder Ort wechseln; DIARY 8 lang beim ersten Eintrag).
##
## Symbole unten rechts (DIARY.AIF): Federkiel = selbst schreiben (eigener Eintrag mit eigenem Datum, im Port löschbar
## über das rote Kreuz an seinem Kopf), Rolle = zum neuesten Eintrag (im Original Drucken), Fragezeichen = suchen
## (Gruppe → bekannter Begriff; Fundstellen rot, die aktuelle hinterlegt, Trefferleiste „Suche 2 / 5“ mit ◀ ▶ ✕),
## Buch zurück/vor = blättern, Tempel = zurück zum Spiel. Rechtsklick öffnet die Tagebuch-Optionen, Pfeiltasten und
## Bild↑/↓ blättern, Esc und F1 schließen.
##
## Würfel (nur mit A117 modern): das Würfelprotokoll (`WorldState.roll_log`, `RollLog`) in denselben Seiten; Suchen und
## Blättern gehen dort ebenso, Schreiben nicht. Totenkopf (A97 modern): die Gegner, deren Werte ein Zauber verraten hat
## (`EnemyNotes`), nach dem Alphabet.
##
##     await Ui.diary()

signal closed

## Farben des Texts (Einträge, Köpfe, Fundstellen, aktuelle Fundstelle hinterlegt)
@export var header_color := Color(0.62, 0.06, 0.04)
@export var hit_color := Color(0.85, 0.05, 0.05)
@export var current_hit_background := Color(0.95, 0.78, 0.35, 0.75)
## Höchstlänge eines eigenen Eintrags
@export var max_own_length := 2000

const DELETE_ICON := "res://assets/eigen/ui/diary/delete.png"
const DELETE_META := "delete:"
## Grau für Symbole, die gerade nichts tun (erste/letzte Seite)
const DISABLED := Color(0.55, 0.55, 0.55)

## Menüpunkte der Tagebuch-Optionen (Rechtsklick)
## Was das Buch zeigt: die Einträge, das Würfelprotokoll oder die Gegner
enum View { DIARY, ROLLS, ENEMIES }
enum Menu { WRITE, SEARCH, NEWEST, ROLLS, ENEMIES, NEXT, PREVIOUS, LEAVE }

## Alle Zeilen in Lesereihenfolge: {"kind": header/body/blank, "text", "entry", "start" (Zeichen im Eintragstext),
## "delete" (Kennung eines eigenen Eintrags am letzten Kopfzeilenstück)}
var _lines: Array[Dictionary] = []
## Seiten: je Seite die Indizes ihrer Zeilen in `_lines`
var _pages: Array[PackedInt32Array] = []
## Linke Seite der angezeigten Doppelseite (gerade Zahl, beim Schreiben jede)
var page := 0
## Suche: Begriff (leer bei „Eigene Einträge“), Fundstellen [Vector2i(Eintrag, Zeichen)], aktuelle
var term := ""
var hits: Array[Vector2i] = []
var hit := -1
var writing := false
var view := View.DIARY
var showing_rolls: bool:
	get:
		return view == View.ROLLS
var showing_enemies: bool:
	get:
		return view == View.ENEMIES
## Ein Menü bzw. eine Frage des Tagebuchs ist offen (Tasten und Klicks gehen dorthin)
var _busy := false

@onready var _left_text: RichTextLabel = %LeftText
@onready var _right_text: RichTextLabel = %RightText
@onready var _writer: TextEdit = %Writer


func _ready() -> void:
	%Write.toggled.connect(_on_write_toggled)
	%Newest.pressed.connect(show_newest)
	%Search.pressed.connect(search)
	%Rolls.visible = not Settings.rules.rolls_not_logged
	%Rolls.toggled.connect(show_rolls)
	%Rolls.tooltip_text = I18n.t(Diary.TEXT_ROLLS)
	%Enemies.visible = not Settings.rules.no_extra_probes
	%Enemies.toggled.connect(show_enemies)
	%Enemies.tooltip_text = I18n.t(Diary.TEXT_ENEMIES)
	%Previous.pressed.connect(turn.bind(-1))
	%Next.pressed.connect(turn.bind(1))
	%Leave.pressed.connect(close)
	%HitPrevious.pressed.connect(step_hit.bind(-1))
	%HitNext.pressed.connect(step_hit.bind(1))
	%HitClose.pressed.connect(end_search)
	_left_text.meta_clicked.connect(_on_meta_clicked)
	_right_text.meta_clicked.connect(_on_meta_clicked)
	_left_text.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_right_text.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_writer.text_changed.connect(_limit_writer)
	_writer.gui_input.connect(_on_writer_input)
	%Accept.pressed.connect(accept_writing)
	var tips := {%Write: Diary.TEXT_WRITE, %Search: Diary.TEXT_SEARCH, %Previous: Diary.TEXT_PREVIOUS_PAGE,
		%Next: Diary.TEXT_NEXT_PAGE, %Leave: Diary.TEXT_LEAVE}
	for button: Control in tips:
		button.tooltip_text = NltTexts.text(Diary.TEXTS, tips[button])
	%Newest.tooltip_text = I18n.t(Diary.TEXT_NEWEST)
	_writer.placeholder_text = NltTexts.text(Diary.TEXTS, Diary.TEXT_NEW_ENTRY)
	InputManager.action_pressed.connect(_on_action)
	GameState.world.diary_changed.connect(_on_diary_changed)


## Aufschlagen: die Doppelseite mit dem neuesten Eintrag (erst nach dem Anordnen, die Seitengröße steht dann)
## Geräusche (eigene Klänge, nicht im Original): Aufschlagen, Zuklappen, Umblättern vor und zurück
const SOUND_OPEN := "ui_journal_open"
const SOUND_CLOSE := "ui_journal_close"
const SOUND_FORWARD := "ui_page_forward"
const SOUND_BACK := "ui_page_back"


func open() -> void:
	Audio.play_sound(SOUND_OPEN)
	await get_tree().process_frame
	rebuild()
	show_newest()


func close() -> void:
	if writing:
		await _finish_writing()
	Audio.play_sound(SOUND_CLOSE)
	closed.emit()


## Zwischen den Einträgen und dem Würfelprotokoll bzw. den Gegnern umschalten; aufgeschlagen ist dann das Neueste
func show_rolls(on: bool) -> void:
	show_view(View.ROLLS if on else View.DIARY)


func show_enemies(on: bool) -> void:
	show_view(View.ENEMIES if on else View.DIARY)


func show_view(which: View) -> void:
	if writing or which == view:
		return
	RollLog.flush()
	view = which
	%Rolls.set_pressed_no_signal(showing_rolls)
	%Rolls.tooltip_text = I18n.t(Diary.TEXT_BACK_TO_DIARY if showing_rolls else Diary.TEXT_ROLLS)
	%Enemies.set_pressed_no_signal(showing_enemies)
	%Enemies.tooltip_text = I18n.t(Diary.TEXT_BACK_TO_DIARY if showing_enemies else Diary.TEXT_ENEMIES)
	Audio.play_sound(SOUND_FORWARD if which != View.DIARY else SOUND_BACK)
	term = ""
	hits.clear()
	hit = -1
	rebuild()
	show_newest()


## Die Einträge, die das Buch gerade zeigt
func _entries() -> Array[Dictionary]:
	if showing_enemies:
		return EnemyNotes.entries()
	return GameState.world.roll_log if showing_rolls else GameState.world.diary


## Zeilen und Seiten neu aufbauen (nach einem neuen oder gelöschten Eintrag)
func rebuild() -> void:
	_lines.clear()
	var diary := _entries()
	var width := _left_text.size.x
	for i in diary.size():
		var entry: Dictionary = diary[i]
		if showing_enemies or Diary.needs_header(diary, i):
			if not _lines.is_empty():
				_lines.append({"kind": "blank", "entry": i})
			var parts := _wrap(str(entry.title) if showing_enemies else Diary.header(entry, i == 0), width - (_delete_width() if entry.get("own", false) else 0.0))
			for p in parts.size():
				var line := {"kind": "header", "text": parts[p].text, "entry": i, "start": parts[p].start}
				if p == parts.size() - 1 and entry.get("own", false):
					line.delete = str(entry.get("id", ""))
				_lines.append(line)
		for part in _wrap(str(entry.get("text", "")), width):
			_lines.append({"kind": "body", "text": part.text, "entry": i, "start": part.start})
	if view != View.DIARY and diary.is_empty():
		for part in _wrap(I18n.t(Diary.TEXT_NO_ROLLS if showing_rolls else Diary.TEXT_NO_ENEMIES), width):
			_lines.append({"kind": "body", "text": part.text, "entry": 0, "start": part.start})
	_paginate()
	page = clampi(page, 0, maxi(_pages.size() - 1, 0))
	_show()


func page_count() -> int:
	return maxi(_pages.size(), 1)


## Die Seite, auf der der Text eines Eintrags an `at` steht (-1 = sein Kopf bzw. erste Zeile)
func page_of(entry: int, at := -1) -> int:
	var first := -1
	for p in _pages.size():
		for index in _pages[p]:
			var line := _lines[index]
			if line.entry != entry or line.kind == "blank":
				continue
			if first < 0:
				first = p
			if at >= 0 and line.kind == "body" and at >= int(line.start) and at < int(line.start) + str(line.text).length() + 1:
				return p
	return maxi(first, 0)


## Doppelseite mit der Seite `number` aufschlagen (links die gerade davor)
func show_page(number: int) -> void:
	number = clampi(number, 0, page_count() - 1)
	page = number if writing else number - number % 2
	_show()


func show_newest() -> void:
	if showing_enemies:
		show_page(page_of(EnemyNotes.newest_index()))
	else:
		show_page(page_count() - 1)


## Eine Doppelseite weiter (1) bzw. zurück (-1)
func turn(direction: int) -> void:
	if writing:
		return
	var target := page + 2 * direction
	if target < 0 or target >= page_count():
		return
	page = target
	Audio.play_sound(SOUND_FORWARD if direction > 0 else SOUND_BACK)
	_show()


## Suchen (DIARY 15): die Gruppen mit bekannten Begriffen, „Alles“ und „Eigene Einträge“; dann der Begriff
func search() -> void:
	if writing or _busy:
		return
	var diary := _entries()
	var groups: Array[int] = []
	for g in Diary.Group.size():
		if not Diary.known_terms(diary, g).is_empty():
			groups.append(g)
	var labels: Array = groups.map(func(g: int) -> String: return NltTexts.text(Diary.TEXTS, Diary.GROUP_TEXTS[g]))
	labels.append_array([NltTexts.text(Diary.TEXTS, Diary.TEXT_ALL), NltTexts.text(Diary.TEXTS, Diary.TEXT_OWN)])
	_busy = true
	var chosen := await Ui.choose(NltTexts.text(Diary.TEXTS, Diary.TEXT_SEARCH_QUESTION), labels)
	_busy = false
	if chosen < 0:
		return
	if chosen == labels.size() - 1:
		var own := Diary.own_hits(diary)
		if own.is_empty():
			await _notice(NltTexts.text(Diary.TEXTS, Diary.TEXT_NO_OWN))
			return
		start_search("", own)
		return
	var names := Diary.known_terms(diary, groups[chosen] if chosen < groups.size() else -1)
	if names.is_empty():
		await _notice(NltTexts.text(Diary.TEXTS, Diary.TEXT_NOT_FOUND))
		return
	_busy = true
	var picked := await Ui.choose(NltTexts.text(Diary.TEXTS, Diary.TEXT_SEARCH), Array(names))
	_busy = false
	if picked >= 0:
		find(names[picked])


## Nach einem Begriff suchen: erste Fundstelle aufschlagen, alle rot; false = kommt nicht vor (DIARY 47)
func find(word: String) -> bool:
	var found := Diary.hits(_entries(), word)
	if found.is_empty():
		await _notice(NltTexts.text(Diary.TEXTS, Diary.TEXT_NOT_FOUND))
		return false
	start_search(word, found)
	return true


func start_search(word: String, found: Array[Vector2i]) -> void:
	term = word
	hits = found
	hit = 0
	_show_hit()


## Zur nächsten (1) bzw. vorigen (-1) Fundstelle, ringsum
func step_hit(direction: int) -> void:
	if hits.is_empty():
		return
	hit = posmod(hit + direction, hits.size())
	_show_hit()


func end_search() -> void:
	term = ""
	hits.clear()
	hit = -1
	_show()


func _show_hit() -> void:
	var found := hits[hit]
	show_page(page_of(found.x, found.y))


## Selbst schreiben: rechts das Eingabefeld, links die letzte Seite; noch einmal der Federkiel bzw. Rechtsklick
## oder Esc fragt „Eintragung übernehmen?“ (DIARY 48)
func start_writing() -> void:
	if writing or _busy or view != View.DIARY:
		%Write.set_pressed_no_signal(writing)
		return
	end_search()
	writing = true
	%Write.set_pressed_no_signal(true)
	_writer.text = ""
	show_page(page_count() - 1)
	_writer.grab_focus()


func _finish_writing() -> void:
	var text := _writer.text.strip_edges()
	var keep := false
	if not text.is_empty():
		_busy = true
		keep = await Ui.confirm(NltTexts.text(Diary.TEXTS, Diary.TEXT_ACCEPT))
		_busy = false
	writing = false
	%Write.set_pressed_no_signal(false)
	_writer.release_focus()
	if keep:
		GameState.world.add_own_diary(text)
	show_newest()


## Knopf „Übernehmen“ bzw. Strg+Enter: den Eintrag ohne Rückfrage übernehmen (PT27); leer endet das Schreiben nur
func accept_writing() -> void:
	if not writing or _busy:
		return
	var text := _writer.text.strip_edges()
	writing = false
	%Write.set_pressed_no_signal(false)
	_writer.release_focus()
	if not text.is_empty():
		GameState.world.add_own_diary(text)
	show_newest()


func _on_writer_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.ctrl_pressed \
			and key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_writer.accept_event()
		accept_writing()


func _on_write_toggled(on: bool) -> void:
	if on:
		start_writing()
	elif writing:
		await _finish_writing()


## Eigene Einträge höchstens `max_own_length` Zeichen
func _limit_writer() -> void:
	if _writer.text.length() > max_own_length:
		var caret := mini(_writer.get_caret_column(), max_own_length)
		_writer.text = _writer.text.left(max_own_length)
		_writer.set_caret_line(_writer.get_line_count() - 1)
		_writer.set_caret_column(caret)


func _on_meta_clicked(meta: Variant) -> void:
	var text := str(meta)
	if not text.begins_with(DELETE_META) or writing or _busy:
		return
	_busy = true
	var sure := await Ui.confirm(I18n.t(Diary.TEXT_DELETE_OWN))
	_busy = false
	if sure:
		GameState.world.remove_diary(text.trim_prefix(DELETE_META))


func _on_diary_changed() -> void:
	if not is_node_ready():
		return
	var shown := page
	rebuild()
	if not hits.is_empty():
		hits = Diary.own_hits(_entries()) if term.is_empty() else Diary.hits(_entries(), term)
		if hits.is_empty():
			end_search()
		else:
			hit = mini(hit, hits.size() - 1)
	show_page(shown)


## Tagebuch-Optionen (Rechtsklick, DIARY 0): Schreiben, Suchen, zum neuesten Eintrag, Seiten, zurück zum Spiel
func open_menu() -> void:
	if _busy:
		return
	if writing:
		await _finish_writing()
		return
	var entries: Array[Menu] = [Menu.WRITE, Menu.SEARCH, Menu.NEWEST, Menu.NEXT, Menu.PREVIOUS, Menu.LEAVE]
	var disabled := [view != View.DIARY, false, false, page + 2 >= page_count(), page == 0, false]
	if not Settings.rules.rolls_not_logged:
		entries.insert(3, Menu.ROLLS)
		disabled.insert(3, false)
	if not Settings.rules.no_extra_probes:
		var at := entries.find(Menu.NEXT)
		entries.insert(at, Menu.ENEMIES)
		disabled.insert(at, false)
	var texts := {Menu.WRITE: NltTexts.text(Diary.TEXTS, Diary.TEXT_WRITE), Menu.SEARCH: NltTexts.text(Diary.TEXTS,
		Diary.TEXT_SEARCH), Menu.NEWEST: I18n.t(Diary.TEXT_NEWEST),
		Menu.ROLLS: I18n.t(Diary.TEXT_BACK_TO_DIARY if showing_rolls else Diary.TEXT_ROLLS),
		Menu.ENEMIES: I18n.t(Diary.TEXT_BACK_TO_DIARY if showing_enemies else Diary.TEXT_ENEMIES), Menu.NEXT: NltTexts.text(Diary.TEXTS, Diary.TEXT_NEXT_PAGE),
		Menu.PREVIOUS: NltTexts.text(Diary.TEXTS, Diary.TEXT_PREVIOUS_PAGE), Menu.LEAVE: NltTexts.text(Diary.TEXTS,
		Diary.TEXT_LEAVE)}
	_busy = true
	var chosen := await Ui.choose(NltTexts.text(Diary.TEXTS, Diary.TEXT_MENU_TITLE),
		entries.map(func(m: Menu) -> String: return texts[m]), disabled)
	_busy = false
	if chosen < 0:
		return
	match entries[chosen]:
		Menu.WRITE:
			start_writing()
		Menu.SEARCH:
			await search()
		Menu.NEWEST:
			show_newest()
		Menu.ROLLS:
			show_rolls(not showing_rolls)
		Menu.ENEMIES:
			show_enemies(not showing_enemies)
		Menu.NEXT:
			turn(1)
		Menu.PREVIOUS:
			turn(-1)
		Menu.LEAVE:
			close()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		open_menu()


func _unhandled_input(event: InputEvent) -> void:
	if writing or _busy or not event is InputEventKey or not event.pressed:
		return
	var key := event as InputEventKey
	var direction := 0
	if event.is_action_pressed(&"ui_left") or key.keycode == KEY_PAGEUP:
		direction = -1
	elif event.is_action_pressed(&"ui_right") or key.keycode == KEY_PAGEDOWN:
		direction = 1
	if direction != 0:
		get_viewport().set_input_as_handled()
		turn(direction)


## Esc (`game_menu`) und F1 (`diary`) schließen; beim Schreiben fragt Esc erst nach dem Übernehmen
func _on_action(action: StringName, _context: InputManager.Context) -> void:
	if _busy or not is_visible_in_tree() or not action in [&"game_menu", &"diary"]:
		return
	if writing and action == &"game_menu":
		await _finish_writing()
		return
	close()


## Die angezeigte Doppelseite schreiben
func _show() -> void:
	var total := page_count()
	_fill(_left_text, %LeftNumber, page, total)
	_right_text.visible = not writing
	_writer.visible = writing
	%Accept.visible = writing
	if writing:
		%RightNumber.text = NltTexts.text(Diary.TEXTS, Diary.TEXT_NEW_ENTRY)
	else:
		_fill(_right_text, %RightNumber, page + 1, total)
	# Die Trefferleiste behält ihren Platz (sonst passte die linke Seite nicht mehr); nur ihr Inhalt erscheint
	var searching := not hits.is_empty() and not writing
	for child in %HitBar.get_children():
		(child as CanvasItem).visible = searching
	if searching:
		%HitText.text = NltTexts.format(NltTexts.text(Diary.TEXTS, Diary.TEXT_HIT), [hit + 1, hits.size()])
	var first := page == 0
	var last := page + 2 >= total
	for pair in [[%Previous, first or writing], [%Next, last or writing], [%Search, writing], [%Newest, writing],
			[%Rolls, writing], [%Enemies, writing], [%Write, view != View.DIARY]]:
		(pair[0] as TextureButton).disabled = pair[1]
		(pair[0] as TextureButton).modulate = DISABLED if pair[1] else Color.WHITE


func _fill(label: RichTextLabel, number: Label, index: int, total: int) -> void:
	label.clear()
	if index >= total:
		number.text = ""
		return
	number.text = NltTexts.format(NltTexts.text(Diary.TEXTS, Diary.TEXT_PAGE), [index + 1, total])
	if index >= _pages.size():
		return
	var parts := PackedStringArray()
	for line_index in _pages[index]:
		parts.append(_bbcode(_lines[line_index]))
	label.parse_bbcode("\n".join(parts))


## Eine Zeile als BBCode: Kopf rot (mit Kreuz bei eigenen Einträgen), im Text die Fundstellen des Suchbegriffs
func _bbcode(line: Dictionary) -> String:
	var text := str(line.get("text", ""))
	match line.kind:
		"blank":
			return ""
		"header":
			var head := "[color=#%s]%s[/color]" % [header_color.to_html(false), _escape(text)]
			if line.has("delete"):
				head += " [url=%s%s][img]%s[/img][/url]" % [DELETE_META, line.delete, DELETE_ICON]
			if term.is_empty() and hit >= 0 and hits[hit].x == int(line.entry):
				head = "[bgcolor=#%s]%s[/bgcolor]" % [current_hit_background.to_html(), head]
			return head
	if term.is_empty() or hits.is_empty():
		return _escape(text)
	var current: Vector2i = hits[hit]
	var start := int(line.start)
	var result := ""
	var last := 0
	var at := text.find(term)
	while at >= 0:
		result += _escape(text.substr(last, at - last))
		var word := "[color=#%s]%s[/color]" % [hit_color.to_html(false), _escape(term)]
		if current.x == int(line.entry) and current.y == start + at:
			word = "[bgcolor=#%s]%s[/bgcolor]" % [current_hit_background.to_html(), word]
		result += word
		last = at + term.length()
		at = text.find(term, last)
	return result + _escape(text.substr(last))


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


## Zeilen auf Seiten verteilen; die linke und die rechte Seite fassen verschieden viele (rechts die Symbolleiste).
## Eine Leerzeile oben auf einer Seite fällt weg.
func _paginate() -> void:
	_pages.clear()
	var capacities := [_capacity(_left_text), _capacity(_right_text)]
	var current := PackedInt32Array()
	for i in _lines.size():
		var capacity: int = capacities[_pages.size() % 2]
		# Ein Kopf steht nie allein unten auf der Seite: er braucht Platz für sich und eine Zeile Text
		var needed := 1
		if _lines[i].kind == "header" and (i == 0 or _lines[i - 1].kind != "header"):
			var j := i
			while j < _lines.size() and _lines[j].kind == "header":
				j += 1
			needed = mini(j - i + 1, capacity)
		if current.size() + needed > capacity and not current.is_empty():
			_pages.append(current)
			current = PackedInt32Array()
		if current.is_empty() and _lines[i].kind == "blank":
			continue
		current.append(i)
	if not current.is_empty():
		_pages.append(current)


func _capacity(label: RichTextLabel) -> int:
	var font := label.get_theme_font("normal_font")
	var font_size := label.get_theme_font_size("normal_font_size")
	var line_height := font.get_height(font_size) + label.get_theme_constant("line_separation")
	return maxi(int(label.size.y / line_height), 1)


func _delete_width() -> float:
	var icon := load(DELETE_ICON) as Texture2D
	return (icon.get_width() if icon != null else 7) + _left_text.get_theme_font("normal_font").get_string_size(" ",
		HORIZONTAL_ALIGNMENT_LEFT, -1, _left_text.get_theme_font_size("normal_font_size")).x


## Text in Zeilen der Breite `width` umbrechen (an Leerzeichen, harte Umbrüche bleiben, zu lange Wörter werden
## geteilt): [{"text", "start"}], `start` = Zeichen im Text
func _wrap(text: String, width: float) -> Array[Dictionary]:
	var font := _left_text.get_theme_font("normal_font")
	var font_size := _left_text.get_theme_font_size("normal_font_size")
	var result: Array[Dictionary] = []
	var offset := 0
	for paragraph in text.split("\n"):
		var line := ""
		var line_start := offset
		var word_at := offset
		for word in paragraph.split(" "):
			var candidate := word if line.is_empty() else line + " " + word
			if line.is_empty() or font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
				line = candidate
			else:
				result.append({"text": line, "start": line_start})
				line = word
				line_start = word_at
			# zu langes Wort: hart teilen
			while font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and line.length() > 1:
				var cut := line.length() - 1
				while cut > 1 and font.get_string_size(line.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
					cut -= 1
				result.append({"text": line.left(cut), "start": line_start})
				line = line.substr(cut)
				line_start += cut
			word_at += word.length() + 1
		result.append({"text": line, "start": line_start})
		offset += paragraph.length() + 1
	return result


func _notice(text: String) -> void:
	_busy = true
	await Ui.message(text)
	_busy = false
