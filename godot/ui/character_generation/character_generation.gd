class_name CharacterGeneration
extends CanvasLayer
## Charaktererschaffung (G13.1, Nutzerwunsch 14.11.2026, Mockup `MOCKUP_dsa_char_gen_2`): Steinhintergrund und Papiere wie
## im Inventar. Oben links Portrait und Geschlecht, darunter das Ganzkörperbild der Klasse (DUALPICS); oben Name, Klasse,
## Stufe; links Sichern/Laden, Größe, Gewicht, Schutzgott, Würfeln; rechts die Eigenschaften. Unten die Heldenleiste mit
## sechs Plätzen und den Knöpfen Kampfwerte, Zauber, Talente, Eigenschaften, Charaktergen. verlassen. Die Unterseiten
## (`CreationListPage`), die Klassenwahl (`ClassPicker`), die Portraitwahl (`PortraitPicker`), die Wahl der Kampffigur (`FigurePicker`) und der Dateibrowser
## (`HeroFileBrowser`) sind eigene Szenen. Die Regeln stehen in `HeroCreation`/`CreationDSA2`.
##
## - **Würfeln:** freie Verteilung (A29 aus, Voreinstellung): alle Werte auf einmal, ein Klick auf eine Eigenschaft wählt
##   sie (rot), ein Klick auf eine zweite derselben Art tauscht die Werte. Wie im Original (A29 an): je Wurf ein Fenster
##   „Welche Eigenschaft …?“, gewählte Eigenschaften fallen aus der Liste. Plus/Minus neben den guten Eigenschaften ist
##   „Werte ändern“. Alles nur, solange keine Klasse gewählt ist.
##   Mit A29 läuft die Erschaffung **Schritt für Schritt** (Nutzerwunsch 26.12.2026): Vor dem Würfeln steht nur „Start“ da, danach
##   nennt ein Kasten statt der Seitenknöpfe den nächsten Schritt, „Weiter“ führt hin. Umschalten direkt hier oder in den Optionen.
## - **Rückgängig/Vorwärts:** Pfeile oben links, Strg+Z und Strg+Y; jeder Schritt bis zum Anfang (`CreationHistory`).
## - **Klasse:** Klick auf Bild oder Text; nur die Klassen, die die Werte erlauben. Größe, Gewicht, Schutzgott, LE/AE und
##   die Startwerte entstehen mit der Klasse.
## - **Heldenleiste:** gelbe Umrandung unter der Maus, rote um den aktuellen Helden. Ein Klick auf einen freien Platz
##   und „Würfeln“ legt den Helden auf den ersten freien Platz. Ziehen tauscht die Reihenfolge (nur zwischen belegten
##   Plätzen, ohne Lücken). „Entfernen“ über dem aktuellen Helden: mit Rückfrage, ob er als `.d2c` gesichert werden soll
##   (vorgefertigte ohne Rückfrage und ohne Speichern).
## - **Esc** auf der Hauptseite: Menü mit Voraussetzungen der Klassen, Optionen, zurück zum Startbildschirm bzw.
##   Hauptmenü, Spiel beenden; **Rechtsklick**: Kontextmenü mit Voraussetzungen, Optionen, Hauptmenü. Die
##   Voraussetzungen (`ClassRequirements`) auch über „Voraussetzungen“ in der Klassenwahl und in der Meldung „keine
##   Klasse wählbar“.
##   Helden, die schon in der Gruppe sind (Erschaffung im Tempel), stehen vorne und lassen sich nicht bearbeiten.
## - **Verlassen:** erst mit mindestens einem fertigen Helden; Hinweis bei freien Plätzen und eine genaue Liste dessen,
##   was bei unfertigen Helden noch fehlt.
##
## `finished` liefert die fertigen neuen Helden in der Reihenfolge der Leiste ([] bei Abbruch).

signal finished(heroes: Array)

## Beim Spielbeginn „Zurück zum Hauptmenü“ gewählt (`NewGameFlow` fragt danach und setzt zurück)
static var main_menu_requested := false

const SLOT_COUNT := 6
## Musik der Erschaffung (Stück 13, GENERATE)
const GENERATE_MUSIC := 13
const YELLOW := Color(0.949, 0.851, 0.149)
const RED := Color(0.85, 0.1, 0.05)
const DIM := Color(0.85, 0.75, 0.6)
const CHECKED := "res://assets/eigen/ui/character_generation/checked.png"
const UNCHECKED := "res://assets/eigen/ui/character_generation/unchecked.png"
const EMPTY := "res://assets/eigen/ui/character_generation/empty.png"
const PLUS := "res://assets/eigen/ui/character_screen/plus.png"
const MINUS := "res://assets/eigen/ui/character_screen/minus.png"
const CHARACTER_SCREEN := "res://ui/screens/CharacterScreen.tscn"
## Anzeigenamen der Magierschulen (eigene Texte; `school_name` der MagicSchoolData ohne Umlaute)
const SCHOOL_NAMES := {  # TR
	"Antimagie": "Antimagie", "Beherrschung": "Beherrschung", "Beschwoerung": "Beschwörung", "Bewegung": "Bewegung",
	"Heilung": "Heilung", "Hellsicht": "Hellsicht", "Kampf": "Kampf", "Verwandlung": "Verwandlung",
	"Veraenderung": "Veränderung"}

const TEXT_ROLL_FIRST := "Du musst zuerst würfeln, um eine Klasse zu wählen. Nutze dafür den Button „Würfeln“.\n\nOder du wählst die Klasse frei, ohne zu würfeln: Dann setzt der Computer die Eigenschaften passend zur Klasse. Wer selbst würfelt, bekommt meist die besseren Eigenschaftswerte."
const ROLL_FIRST_OPTIONS := ["Würfeln", "Klasse frei wählen", "Abbrechen"]  # TR
## Klick auf eine noch nicht erlaubte Klasse der Klassenwahl
const TEXT_CLASS_LOCKED := "Für %s passen die Werte noch nicht:"
const TEXT_NEEDS_MORE := "- %s: %d, nötig sind mindestens %d"
const TEXT_NEEDS_LESS := "- %s: %d, erlaubt sind höchstens %d"
const TEXT_REDISTRIBUTE := "Verteile die Werte erst noch um. Nutze dafür die Plus- und Minuszeichen bei den guten und schlechten Eigenschaften."
const TEXT_SWAP_ENOUGH := "Hier genügt schon Tauschen: Zieh einen Wert am Griff links auf eine andere Eigenschaft derselben Art."
const TEXT_CLASS_FIRST := "Nimm dafür zuerst die gewählte Klasse zurück (Pfeil „Rückgängig“ oben)."
const CLASS_LOCKED_OPTIONS := ["Werte ändern", "Andere Klasse wählen"]  # TR
const TEXT_OKAY := "Okay"
const TEXT_NO_CLASS := "Mit diesen Werten ist keine Klasse wählbar. Würfle erneut oder ändere die Werte."
const TEXT_REROLL := "Neu würfeln? Alle gewürfelten Werte, die Klasse, Talente und Zauber gehen verloren."
const TEXT_ROLLED := "Du hast eine %d gewürfelt. Welche Eigenschaft willst du dafür verwenden?"
const TEXT_ROLLED_BAD := "Du hast eine %d gewürfelt (schlechte Eigenschaft). Welche Eigenschaft willst du dafür verwenden?"
const TEXT_CLASS_RESET := "Die Werte lassen sich nur vor der Klassenwahl ändern. Klasse zurücknehmen? Talente und Zauber beginnen dann neu."
const TEXT_CLASS_CHANGE := "Klasse neu wählen? Talente, Zauber und Kampfwerte beginnen dann neu."
const TEXT_SCHOOL := "Welcher Magierschule gehört der Magier an?"
const TEXT_NEGATIVE_RAISE := "Welche schlechte Eigenschaft steigt dafür? (%d von 2)"
const TEXT_NEGATIVE_LOWER := "Welche schlechte Eigenschaft sinkt dafür? (%d von 2)"
const TEXT_NEED_CLASS := "Wählt zuerst eine Klasse."
const TEXT_FREE_POINTS := "Noch verfügbare Punkte: %d"
## Dazu ein halber Punkt (eine schlechte Eigenschaft gehoben, die zweite fehlt noch)
const TEXT_FREE_POINTS_HALF := "Noch verfügbare Punkte: %d + 1/2"
const TEXT_SPEND_FIRST := "Verteile zuerst alle Punkte auf die guten Eigenschaften (noch %d)."
const TEXT_NO_SPELLS := "Nur zauberkundige Helden haben Zauber."
const TEXT_NO_HERO := "Hier ist noch kein Held. Würfelt zuerst."
## Entfernen (Nutzerwunsch 19.12.2026): Rückfrage, ob gespeichert werden soll; vorgefertigte Helden ohne Rückfrage
const TEXT_REMOVE_NAMED := "Soll %s vor dem Entfernen gespeichert werden? Gespeicherte Helden lassen sich später über „Laden“ wieder in die Gruppe holen."
const TEXT_REMOVE_UNNAMED := "Soll der Charakter vor dem Entfernen gespeichert werden? Gespeicherte Helden lassen sich später über „Laden“ wieder in die Gruppe holen."
const REMOVE_OPTIONS := ["Speichern", "Nicht speichern", "Doch behalten"]  # TR
## Esc auf der Hauptseite (Nutzerwunsch 19.12.2026): Optionen und Spiel beenden auch hier
const TEXT_ESC_MENU := "Was möchtet ihr tun?"
const ESC_OPTIONS := ["Weiter erschaffen", "Voraussetzungen der Klassen", "Optionen", "Zurück zum Startbildschirm",  # TR
	"Zurück zum Hauptmenü", "Spiel beenden"]  # TR
## Kontextmenü (Rechtsklick auf eine freie Stelle, Nutzerwunsch 19.12.2026)
const CONTEXT_OPTIONS := ["Voraussetzungen der Klassen", "Optionen", "Zurück zum Hauptmenü"]  # TR
const TEXT_MAIN_MENU := "Zurück zum Hauptmenü? Helden, die nicht gesichert sind, gehen verloren."
const TEXT_QUIT := "Wirklich beenden? Was nicht gespeichert ist, geht verloren."
## Herkunft eines Helden auf der Leiste (Metadaten der `HeroCreation`): Pfad der geladenen bzw. gesicherten Datei
const SOURCE_META := &"source_path"
## Klasse (Bildgruppe) und Form, für die die Kampffigur zuletzt galt (Metadaten der `HeroCreation`)
const FIGURE_META := &"figure_for"
const SILHOUETTE := Color(0.22, 0.2, 0.18)
const TEXT_REMOVED := "%s wurde als „%s“ gesichert."
const TEXT_SAVED := "Gesichert als „%s“."
const TEXT_SAVE_FAILED := "Sichern fehlgeschlagen (%s)."
const TEXT_LOAD_FAILED := "Die Datei ließ sich nicht laden."
const TEXT_REPLACE := "Den Helden auf diesem Platz durch den geladenen ersetzen? Was nicht gesichert ist, geht verloren."
const TEXT_FULL := "Alle sechs Plätze sind belegt."
const TEXT_NOT_ALL_SIX := "Du hast noch nicht alle sechs Helden generiert. Du kannst zwar jederzeit neue Helden in einem Tempel generieren oder das Spiel mit weniger Charakteren spielen, aber es ist empfohlen, jetzt schon eine komplette Startgruppe zusammenzustellen."
const NOT_ALL_SIX_OPTIONS := ["Charaktergenerierung trotzdem beenden", "Zurück zur Charaktergenerierung"]  # TR
const TEXT_OPEN_WEAPON_POINTS := "Bei folgenden Helden sind noch AT/PA-Punkte nicht verteilt:\n%s\nSollen sie trotzdem so fertiggestellt werden? Die Punkte lassen sich später im Charakterbildschirm verteilen."
const OPEN_WEAPON_OPTIONS := ["So fertigstellen", "Zurück zur Charaktergenerierung"]  # TR
const TEXT_OPEN_WEAPON_LINE := "%s: %d Punkte"
const TEXT_INCOMPLETE := "Bei folgenden Helden fehlt noch etwas:\n%s\nUnfertige Helden kommen nicht ins Spiel."
const INCOMPLETE_OPTIONS := ["Zurück zur Charaktergenerierung", "Unfertige verwerfen und beenden"]  # TR
const TEXT_CANCEL := "Charaktererschaffung abbrechen? Helden, die nicht gesichert sind, gehen verloren."
const TEXT_MISSING_VALUES := "Werte fehlen noch"
## Schritt für Schritt (A29): je Schritt Text und Knopf
const TEXT_STEP := "Schritt %d von %d"
const TEXT_ROLL_BACK := "Rückgängig"
const GUIDE := {
	&"roll": ["Ordne die Würfe zu.", "Weiter würfeln"],  # TR
	&"class": ["Ändere Werte mit + und - oder wähle gleich die Klasse.", "Klasse wählen"],  # TR
	&"combat": ["Als Nächstes: Waffen steigern und AT/PA verteilen.", "Kampfwerte"],  # TR
	&"skills": ["Als Nächstes: Talente steigern.", "Talente"],  # TR
	&"spells": ["Als Nächstes: Zauber steigern.", "Zauber"],  # TR
	&"portrait": ["Wähle ein Bild für den Helden.", "Portrait wählen"],  # TR
	&"name": ["Wie heißt der Held?", "Namen eingeben"],  # TR
}
## … und auf einer Unterseite
const GUIDE_PAGE := {
	&"combat": "Klick steigert die Waffe, + legt Punkte auf AT/PA.",  # TR
	&"skills": "Ein Klick auf ein Talent ist ein Versuch.",  # TR
	&"spells": "Ein Klick auf einen Zauber ist ein Versuch.",  # TR
}
## Keine Klasse wählbar (Nutzerwunsch 26.12.2026): so viele Klassen nennt das Fenster, denen am wenigsten fehlt
const NEAREST_COUNT := 3
const SMALL_FONT := preload("res://assets/eigen/fonts/CelticTime_ger.ttf")
const CLASS_FONT := preload("res://assets/eigen/fonts/pixelrund/pixelrund_14.fnt")
const TEXT_NEAREST := "Am nächsten dran:"
const TEXT_BY_SWAPPING := "Allein durch Tauschen der Werte wählbar: %s."
const TEXT_NEAREST_LABEL := "Fast wählbar: %s"
const TEXT_GUIDE_NO_CLASS := "Keine Klasse passt: Werte ändern oder neu würfeln."
const TEXT_ATTEMPTS_LEFT := "Es sind noch %d Steigerungsversuche übrig. Soll der Computer sie verteilen?"
const ATTEMPTS_LEFT_OPTIONS := ["Ja, verteilen und weiter", "Nein, ich verteile selbst"]  # TR
const TEXT_POINTS_LEFT := "Es sind noch %d AT/PA-Punkte offen. Soll der Computer sie verteilen?"
const POINTS_LEFT_OPTIONS := ["Ja, verteilen und weiter", "Später verteilen", "Nein, ich verteile selbst"]  # TR
## Leuchten des Würfels, solange noch nicht gewürfelt ist (Sekunden je Welle)
const GLOW_TIME := 1.6
const TEXT_EXIT_DISABLED := "Erstelle mindestens einen Helden!"

## Aufruf beim neuen Spiel (Hinweis, wenn nicht alle sechs Plätze belegt sind); im Tempel nicht
var new_game := true
## Platz → HeroCreation oder null
var _slots: Array = []
## Plätze mit Helden, die schon in der Gruppe sind (nicht bearbeitbar)
var _locked: Array[bool] = []
var _current := 0
var _page := &"attributes"
var _selected_attribute := ""
## Ziehen zum Tauschen (Playtest 20.12.2026): die gezogene Eigenschaft und die, über der sie gerade steht
var _drag_attribute := ""
var _drag_over := ""
## Die Klassenauswahl ist „Typus frei wählen“ (Zufallsheld) statt der Wahl zu den gewürfelten Werten
var _free_class := false
var _busy := false
var _targets: Array[Dictionary] = []
var _hover_key := ""
var _drag_from := -1
var _tips: Node = null
var _slot_nodes: Array[Dictionary] = []
var _history := CreationHistory.new()
var _glow: TextureRect
## Die Würfe werden gerade zugeordnet (Schritt für Schritt)
var _assigning := false

@onready var _hover_frame: HoverFrame = %HoverFrame
@onready var _tooltip: HoverTooltip = %Tooltip


func _ready() -> void:
	_slots.resize(SLOT_COUNT)
	_locked.resize(SLOT_COUNT)
	_locked.fill(false)
	_build_slots()
	_build_attribute_rows()
	%NameEdit.text_changed.connect(_on_name_changed)
	# Return oder ein Klick daneben beendet die Eingabe (kein grauer Fokus-Hintergrund mehr)
	%NameEdit.text_submitted.connect(func(_text: String) -> void: %NameEdit.release_focus())
	%Voice.add_item(I18n.t("männlich"), Hero.Gender.MALE)
	%Voice.add_item(I18n.t("weiblich"), Hero.Gender.FEMALE)
	%Voice.item_selected.connect(func(index: int) -> void:
		if _editable():
			current().hero.voice_gender = %Voice.get_item_id(index) as Hero.Gender
			_refresh())
	%Dice.pressed.connect(_on_dice)
	%Start.pressed.connect(_on_dice)
	%StepMode.pressed.connect(_set_step_mode.bind(true))
	%FreeMode.pressed.connect(_set_step_mode.bind(false))
	%Next.pressed.connect(_on_next)
	%Undo.pressed.connect(_move_history.bind(-1))
	%Redo.pressed.connect(_move_history.bind(1))
	_build_glow()
	%SaveHero.pressed.connect(_save_hero)
	%LoadHero.pressed.connect(_load_hero)
	%CombatButton.pressed.connect(show_page.bind(&"combat"))
	%SkillsButton.pressed.connect(show_page.bind(&"skills"))
	%SpellsButton.pressed.connect(show_page.bind(&"spells"))
	%AttributesButton.pressed.connect(show_page.bind(&"attributes"))
	%ExitButton.pressed.connect(_on_exit)
	%SubPage.changed.connect(_refresh)
	%ClassPicker.chosen.connect(_on_class_chosen)
	%ClassPicker.locked_chosen.connect(_on_class_locked)
	%ClassPicker.free_requested.connect(_open_free_classes)
	%ClassPicker.requirements_requested.connect(_show_requirements)
	%ClassPicker.cancelled.connect(func() -> void:
		_free_class = false
		%ClassPicker.hide())
	%PortraitPicker.changed.connect(_refresh)
	%PortraitPicker.closed.connect(func() -> void:
		%PortraitPicker.hide()
		_refresh())
	%FigurePicker.changed.connect(_refresh)
	%FigurePicker.closed.connect(func() -> void:
		%FigurePicker.hide()
		_refresh())
	%PortraitBox.gui_input.connect(_on_click.bind(_open_portraits))
	%FigureBox.gui_input.connect(_on_click.bind(_open_figures))
	%ClassBox.gui_input.connect(_on_click.bind(_open_classes))
	%ClassLabel.gui_input.connect(_on_click.bind(_open_classes))
	for pair in [[%Male, Hero.Gender.MALE], [%Female, Hero.Gender.FEMALE], [%Diverse, Hero.Gender.DIVERSE]]:
		(pair[0] as Control).gui_input.connect(_on_click.bind(_set_gender.bind(pair[1])))
		var frame := _frame_for(pair[0])
		frame.name = "Selected"
	_frame_for(%PortraitBox).name = "Selected"
	_register_targets()
	_refresh()
	Music.push(MusicTrack.by_id(GENERATE_MUSIC))


## Erschaffung vorbereiten: `existing` = Helden, die schon in der Gruppe sind (Tempel), sie stehen vorne und bleiben
## unberührt
func setup(existing: Array[Hero], for_new_game := true) -> void:
	new_game = for_new_game
	if not is_node_ready():
		await ready
	for i in SLOT_COUNT:
		_slots[i] = null
		_locked[i] = false
	for i in mini(existing.size(), SLOT_COUNT):
		_slots[i] = HeroCreation.new(existing[i])
		_locked[i] = true
	_current = _first_free() if _first_free() >= 0 else 0
	_history.clear()
	_refresh()


func _exit_tree() -> void:
	Music.pop()
	if _tips != null:
		_tips.free()
		_tips = null


## --- Aufbau ---------------------------------------------------------------------------------------

func _build_slots() -> void:
	for i in SLOT_COUNT:
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 2)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := Control.new()
		top.custom_minimum_size = Vector2(64, 16)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top)
		var note := Label.new()
		note.text = I18n.t(TEXT_MISSING_VALUES)
		note.add_theme_color_override(&"font_color", YELLOW)
		note.add_theme_color_override(&"font_outline_color", Color.BLACK)
		note.add_theme_constant_override(&"outline_size", 3)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.set_anchors_preset(Control.PRESET_FULL_RECT)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(note)
		var remove := Button.new()
		remove.text = I18n.t("Entfernen")
		remove.focus_mode = Control.FOCUS_NONE
		remove.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		remove.set_anchors_preset(Control.PRESET_FULL_RECT)
		remove.pressed.connect(_on_remove)
		top.add_child(remove)
		var box := Panel.new()
		box.custom_minimum_size = Vector2(64, 64)
		var black := StyleBoxFlat.new()
		black.bg_color = Color.BLACK
		box.add_theme_stylebox_override(&"panel", black)
		box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		column.add_child(box)
		var image := TextureRect.new()
		image.set_anchors_preset(Control.PRESET_FULL_RECT)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(image)
		var text := Label.new()
		text.set_anchors_preset(Control.PRESET_FULL_RECT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(text)
		var frame := _frame_for(box)
		box.gui_input.connect(_on_slot_input.bind(i))
		%Slots.add_child(column)
		_slot_nodes.append({"box": box, "image": image, "text": text, "note": note, "remove": remove, "frame": frame})


## Rote Umrandung (ausgewählt) über `control`
func _frame_for(control: Control) -> ReferenceRect:
	var frame := ReferenceRect.new()
	frame.editor_only = false
	frame.border_width = 1
	frame.border_color = RED
	frame.visible = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.add_child(frame)
	return frame


## Je Eigenschaft Name, Wert und Plus/Minus (gute: „Werte ändern“ bzw. freie Verteilung; schlechte: mit freien Punkten
## senken, Nutzerwunsch 19.12.2026); darunter LE/AE bzw. Ausdauer/MR
func _build_attribute_rows() -> void:
	for abbr: String in Character.ATTRIBUTES:
		var name_label := _attribute_label(_attribute_names(Character.ATTRIBUTES)[abbr], abbr)
		%GoodGrid.add_child(name_label)
		%GoodGrid.add_child(_value_label("Value_" + abbr))
		for raise in [true, false]:
			%GoodGrid.add_child(_change_button(abbr, raise))
	for abbr: String in Hero.NEGATIVE_ATTRIBUTES:
		%BadGrid.add_child(_attribute_label(_attribute_names(Hero.NEGATIVE_ATTRIBUTES)[abbr], abbr))
		%BadGrid.add_child(_value_label("Value_" + abbr))
		for raise in [true, false]:
			%BadGrid.add_child(_change_button(abbr, raise))
	# Loslassen über der Zahl einer Zeile zählt wie über dem Namen
	for grid: Control in [%GoodGrid, %BadGrid]:
		grid.set_drag_forwarding(Callable(), _attribute_can_drop, _attribute_drop)
	for pair in [[I18n.t("Lebensenergie"), "LE"], [I18n.t("Astralenergie"), "AE"]]:
		%EnergyGrid.add_child(_attribute_label(pair[0], pair[1]))
		%EnergyGrid.add_child(_value_label("Value_" + pair[1]))
		_fill_change_columns(%EnergyGrid)
	for pair in [[I18n.t("Ausdauer"), "stamina"], [I18n.t("Magieresistenz"), "MR"]]:
		%ExtraGrid.add_child(_attribute_label(pair[0], pair[1]))
		%ExtraGrid.add_child(_value_label("Value_" + pair[1]))
		_fill_change_columns(%ExtraGrid)


## Leere Felder statt Plus und Minus, damit die Zahlen unter denen der Eigenschaften stehen
func _fill_change_columns(grid: GridContainer) -> void:
	for i in 2:
		var space := Control.new()
		space.custom_minimum_size = Vector2(9, 9)
		space.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(space)


func _change_button(abbr: String, raise: bool) -> TextureButton:
	var button := TextureButton.new()
	button.name = ("Raise_" if raise else "Lower_") + abbr
	button.texture_normal = load(PLUS if raise else MINUS)
	button.custom_minimum_size = Vector2(9, 9)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_change_attribute.bind(abbr, raise))
	return button


func _attribute_label(text: String, key: String) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # schon übersetzt bzw. Name aus den Originaltexten
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.set_meta(&"key", key)
	label.gui_input.connect(_on_attribute_input.bind(key))
	_frame_for(label).name = "Selected"
	if key in Character.ATTRIBUTES or key in Hero.NEGATIVE_ATTRIBUTES:
		# Griff links vor dem Namen: Werte gleicher Art lassen sich durch Ziehen tauschen (Playtest 20.12.2026)
		var grip := TextureRect.new()
		grip.name = "Grip"
		grip.texture = _grip_texture()
		grip.mouse_filter = Control.MOUSE_FILTER_PASS
		grip.position = Vector2(-GRIP_SIZE.x - 3, 0)
		grip.size = Vector2(GRIP_SIZE.x, 13)
		grip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		label.add_child(grip)
		label.set_drag_forwarding(_attribute_drag.bind(key), _attribute_can_drop, _attribute_drop)
	return label


## --- Werte durch Ziehen tauschen ---------------------------------------------------------------------

## Griff: zwei Spalten mit je drei Punkten
const GRIP_SIZE := Vector2i(5, 9)
static var _grip: Texture2D


static func _grip_texture() -> Texture2D:
	if _grip == null:
		var image := Image.create_empty(GRIP_SIZE.x, GRIP_SIZE.y, false, Image.FORMAT_RGBA8)
		for column in [0, 3]:
			for row in [0, 3, 6]:
				for dot in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					image.set_pixelv(Vector2i(column, row) + dot, DIM.darkened(0.25))
		_grip = ImageTexture.create_from_image(image)
	return _grip


## Lassen sich die Eigenschaften jetzt tauschen (gewürfelt, freie Verteilung, bearbeitbar)?
func _can_swap() -> bool:
	var creation := current()
	return creation != null and creation.rolled() and _editable() and not Settings.rules.creation_assign_rolls \
		and not _busy


func _attribute_drag(_at: Vector2, key: String) -> Variant:
	if not _can_swap():
		return null
	var source := _value_of(key)
	var holder := Control.new()
	var preview := Label.new()
	preview.text = source.text
	preview.add_theme_font_override(&"font", source.get_theme_font(&"font"))
	preview.add_theme_font_size_override(&"font_size", source.get_theme_font_size(&"font_size"))
	preview.add_theme_color_override(&"font_color", YELLOW)
	preview.position = Vector2(-6, -8)
	holder.add_child(preview)
	(source as Control).set_drag_preview(holder)
	_drag_attribute = key
	_drag_over = ""
	_selected_attribute = ""
	_refresh()
	_show_drag_values()
	return {"attribute": key}


func _attribute_can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has("attribute") and not _drag_over.is_empty()


func _attribute_drop(_at: Vector2, data: Variant) -> void:
	var target := _drag_over
	_end_attribute_drag()
	if data is Dictionary and not target.is_empty():
		await _swap_attributes(str(data.attribute), target)


## Während des Ziehens (aus `_input`): Zeile derselben Art unter der Maus; die Zahlen zeigen schon den Tausch, die
## gezogene Zahl hängt an der Maus
func _drag_moved(point: Vector2) -> void:
	var over := _row_at(point, _drag_attribute in Hero.NEGATIVE_ATTRIBUTES)
	if over == _drag_attribute:
		over = ""
	if over != _drag_over:
		_drag_over = over
		_show_drag_values()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and not _drag_attribute.is_empty():
		_end_attribute_drag()
		_refresh()


func _end_attribute_drag() -> void:
	_drag_attribute = ""
	_drag_over = ""


## Eigenschaft derselben Art, deren Zeile (Name bis Wert) unter `point` liegt; "" sonst
func _row_at(point: Vector2, negative: bool) -> String:
	for key: String in Hero.NEGATIVE_ATTRIBUTES if negative else Character.ATTRIBUTES:
		var grid: Control = %BadGrid if negative else %GoodGrid
		for child in grid.get_children():
			if child.has_meta(&"key") and child.get_meta(&"key") == key:
				var row := (child as Control).get_global_rect().merge(_value_of(key).get_global_rect())
				row = row.grow_individual(GRIP_SIZE.x + 4, 1, 0, 1)
				if row.has_point(point):
					return key
	return ""


func _value_of(key: String) -> Label:
	var grid: Node = %BadGrid if key in Hero.NEGATIVE_ATTRIBUTES else %GoodGrid
	return grid.get_node("Value_" + key) as Label


func _show_drag_values() -> void:
	var hero := current().hero
	var read := func(key: String) -> int:
		return hero.negative_attributes.get(key, 0) if key in Hero.NEGATIVE_ATTRIBUTES else hero.base_attribute(key)
	var source := _value_of(_drag_attribute)
	if _drag_over.is_empty():
		source.text = ""
	else:
		source.text = str(read.call(_drag_over))
	for key: String in Hero.NEGATIVE_ATTRIBUTES if _drag_attribute in Hero.NEGATIVE_ATTRIBUTES else Character.ATTRIBUTES:
		if key == _drag_attribute:
			continue
		var label := _value_of(key)
		label.text = str(read.call(_drag_attribute)) if key == _drag_over else str(read.call(key))
		if key == _drag_over:
			label.add_theme_color_override(&"font_color", YELLOW)
		else:
			label.remove_theme_color_override(&"font_color")


## Zwei Werte gleicher Art tauschen (Klick oder Ziehen); mit Klasse erst nachfragen, dann ist die Klasse wieder offen
func _swap_attributes(first: String, second: String) -> void:
	var creation := current()
	if creation == null or not _can_swap():
		return
	if creation.has_class():
		if not await _ask(I18n.t(TEXT_CLASS_RESET)):
			_refresh()
			return
		creation.clear_class()
	creation.swap(first, second)
	_selected_attribute = ""
	_refresh()


func _value_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.custom_minimum_size.x = 18
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _register_targets() -> void:
	_targets.clear()
	_targets.append({"control": %PortraitBox, "key": "portrait"})
	_targets.append({"control": %FigureBox, "key": "figure"})
	_targets.append({"control": %Male, "key": "gender:male"})
	_targets.append({"control": %Female, "key": "gender:female"})
	_targets.append({"control": %Diverse, "key": "gender:diverse"})
	_targets.append({"control": %ClassBox, "key": "class"})
	_targets.append({"control": %ClassLabel, "key": "class:label"})
	_targets.append({"control": %Undo, "key": "undo"})
	_targets.append({"control": %Redo, "key": "redo"})
	_targets.append({"control": %StepMode, "key": "step_mode"})
	_targets.append({"control": %FreeMode, "key": "free_mode"})
	_targets.append({"control": %Next, "key": "next"})
	_targets.append({"control": %SaveHero, "key": "save"})
	_targets.append({"control": %LoadHero, "key": "load"})
	_targets.append({"control": %Dice, "key": "dice"})
	_targets.append({"control": %Height, "key": "height"})
	_targets.append({"control": %Weight, "key": "weight"})
	_targets.append({"control": %Deity, "key": "deity"})
	_targets.append({"control": %VoiceRow, "key": "voice"})
	for grid: Node in [%GoodGrid, %BadGrid, %EnergyGrid, %ExtraGrid]:
		for child in grid.get_children():
			if child.has_meta(&"key"):
				_targets.append({"control": child, "key": "attr:" + str(child.get_meta(&"key"))})
			elif child is TextureButton:
				_targets.append({"control": child, "key": "change:" + child.name})
	for i in SLOT_COUNT:
		_targets.append({"control": _slot_nodes[i].box, "key": "slot:%d" % i})
		_targets.append({"control": _slot_nodes[i].remove, "key": "remove"})
	for button: Control in [%CombatButton, %SpellsButton, %SkillsButton, %AttributesButton, %ExitButton]:
		_targets.append({"control": button, "key": "button:" + button.name})


## --- Zustand ---------------------------------------------------------------------------------------

func current() -> HeroCreation:
	return _slots[_current] if _current >= 0 and _current < SLOT_COUNT else null


func _editable() -> bool:
	return current() != null and not _locked[_current]


func _first_free() -> int:
	for i in SLOT_COUNT:
		if _slots[i] == null:
			return i
	return -1


## Die neuen (nicht gesperrten) Helden in Leistenreihenfolge
func new_creations() -> Array[HeroCreation]:
	var result: Array[HeroCreation] = []
	for i in SLOT_COUNT:
		if _slots[i] != null and not _locked[i]:
			result.append(_slots[i])
	return result


func _complete(creation: HeroCreation) -> bool:
	return creation != null and creation.missing().is_empty()


## Verlassen geht, sobald irgendein Held fertig ist – auch einer, der schon in der Gruppe steht (Tempel)
func _any_complete() -> bool:
	return _slots.any(func(slot: Variant) -> bool: return slot != null and _complete(slot))


func _status_icon(done: bool, active: bool) -> Texture2D:
	return load(EMPTY if active else (CHECKED if done else UNCHECKED))


## --- Schritt für Schritt (A29) -----------------------------------------------------------------------

func _step_mode() -> bool:
	return Settings.rules.creation_assign_rolls and (current() == null or _editable())


## Schon Würfe zugeordnet, aber noch nicht alle?
func _partly_rolled(creation: HeroCreation) -> bool:
	return creation != null and not creation.rolled() and creation.hero.attributes.values().any(func(value: int) -> bool: return value > 0)


func _set_step_mode(on: bool) -> void:
	if _busy:
		return
	Settings.rules.creation_assign_rolls = on
	Settings.save_settings()
	_refresh()


## Alle Schritte des Helden in ihrer Reihenfolge
func _steps(creation: HeroCreation) -> Array[StringName]:
	var steps: Array[StringName] = [&"roll", &"class"]
	if creation == null or not creation.automatic():
		steps.append_array([&"combat", &"skills"])
		if creation != null and creation.hero.is_spellcaster():
			steps.append(&"spells")
	steps.append_array([&"portrait", &"name"])
	return steps


## Der erste offene Schritt; "" = der Held ist fertig
func _open_step(creation: HeroCreation) -> StringName:
	if creation == null or not creation.rolled():
		return &"roll"
	if not creation.has_class():
		return &"class"
	if not creation.weapons_done():
		return &"combat"
	if not creation.skills_done():
		return &"skills"
	if not creation.spells_done():
		return &"spells"
	if creation.hero.portrait_source.is_empty() and creation.hero.portrait == null:
		return &"portrait"
	return &"name" if creation.hero.character_name.strip_edges().is_empty() else &""


func _refresh_steps(creation: HeroCreation) -> void:
	var guided := _step_mode()
	var rolled := creation != null and creation.rolled()
	var start := guided and not rolled and not _partly_rolled(creation) and not _assigning
	# Am Anfang bleiben nur das Klassenbild, Sichern und Laden und „Start“
	for node: Control in [%PortraitRow, %NameBox, %LevelBox, %Height, %Weight, %Deity, %Columns]:
		node.visible = not start
	%StartPanel.visible = start
	%Dice.visible = not guided or not start and not _assigning and not creation.has_class()
	%Dice.text = I18n.t("Weiter würfeln") if _partly_rolled(creation) else I18n.t("Neu würfeln") if guided and rolled else I18n.t("Würfeln")
	%StepMode.visible = not guided and not rolled
	if start:
		%VoiceRow.visible = false
	var step := _open_step(creation)
	%Guide.visible = guided and not start and not step.is_empty()
	for button: Control in [%CombatButton, %SpellsButton, %SkillsButton, %AttributesButton]:
		button.visible = not guided or step.is_empty()
	%ExitButton.visible = not start or _any_complete()
	if %Guide.visible:
		var shown := _page if _page != &"attributes" else step
		var steps := _steps(creation)
		%GuideStep.text = I18n.t(TEXT_STEP) % [steps.find(shown) + 1, steps.size()]
		%GuideText.text = I18n.t(GUIDE_PAGE[_page]) if _page != &"attributes" else I18n.t(GUIDE[step][0])
		%Next.disabled = _assigning
		if step == &"class" and _page == &"attributes" and creation.allowed_classes().is_empty():
			%GuideText.text = I18n.t(TEXT_GUIDE_NO_CLASS)
		%Next.text = I18n.t("Weiter") if _page != &"attributes" else I18n.t(GUIDE[step][1])
	_glow.visible = creation == null or not rolled and _editable()


## „Weiter“: den angezeigten Schritt abschließen bzw. den nächsten öffnen
func _on_next() -> void:
	var creation := current()
	if _busy or creation == null or not _editable():
		return
	if _page != &"attributes":
		if not await _finish_page(creation):
			return
		var step := _open_step(creation)
		await show_page(step if step in [&"combat", &"skills", &"spells"] else &"attributes")
		return
	match _open_step(creation):
		&"roll":
			await _on_dice()
		&"class":
			await _open_classes()
		&"portrait":
			_open_portraits()
		&"name":
			%NameEdit.grab_focus()
		var step:
			await show_page(step)


## Reste einer Unterseite: der Computer verteilt sie, oder der Spieler bleibt; true = weiter
func _finish_page(creation: HeroCreation) -> bool:
	if _page == &"combat":
		var points := creation.hero.open_weapon_total()
		if points > 0:
			var choice := await _choose(I18n.t(TEXT_POINTS_LEFT) % points, POINTS_LEFT_OPTIONS)
			if choice == 0:
				creation.assign_open_weapon_points()
			elif choice != 1:
				return false
		creation.confirm_weapons()
		return true
	var is_skill := _page == &"skills"
	if creation.skills_done() if is_skill else creation.spells_done():
		return true
	var left := creation.hero.skill_increases if is_skill else creation.hero.spell_increases
	if await _choose(I18n.t(TEXT_ATTEMPTS_LEFT) % left, ATTEMPTS_LEFT_OPTIONS) != 0:
		return false
	creation.distribute_all(is_skill)
	if is_skill and creation.hero.open_weapon_total() > 0:
		creation.assign_open_weapon_points()   # die Liste steigert auch Waffen
	_refresh()
	return creation.skills_done() if is_skill else creation.spells_done()


func _choose(text: String, options: Array) -> int:
	_busy = true
	_clear_hover()
	var choice := await Ui.choose(text, options.map(I18n.t))
	_busy = false
	return choice


## Weicher Schein hinter dem Würfel, solange er gedrückt werden soll (Nutzerwunsch 26.12.2026)
func _build_glow() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.85, 0.3, 0.95))
	gradient.set_color(1, Color(1.0, 0.55, 0.1, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 48
	texture.height = 48
	_glow = TextureRect.new()
	_glow.texture = texture
	_glow.show_behind_parent = true
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.offset_left = -14
	_glow.offset_right = 14
	_glow.offset_top = -10
	_glow.offset_bottom = -6
	%Dice.add_child(_glow)
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_glow, ^"modulate:a", 1.0, GLOW_TIME / 2.0).from(0.25)
	tween.tween_property(_glow, ^"modulate:a", 0.25, GLOW_TIME / 2.0)


## --- Rückgängig und Vorwärts -------------------------------------------------------------------------

func _record_history() -> void:
	var editable: Array = []
	var sources: Array = []
	for i in SLOT_COUNT:
		var slot: HeroCreation = _slots[i] if not _locked[i] else null
		editable.append(slot)
		sources.append(str(slot.get_meta(SOURCE_META, "")) if slot != null else "")
	_history.record(editable, sources, _current)
	for pair: Array in [[%Undo, _history.can_undo()], [%Redo, _history.can_redo()]]:
		(pair[0] as TextureButton).disabled = not pair[1]
		(pair[0] as TextureButton).modulate.a = 1.0 if pair[1] else 0.35


func _move_history(direction: int) -> void:
	if _busy:
		return
	var step := _history.move(direction)
	if step.is_empty():
		return
	%NameEdit.release_focus()
	for i in SLOT_COUNT:
		if _locked[i]:
			continue
		var data: Dictionary = step.heroes[i]
		if data.is_empty():
			_slots[i] = null
			continue
		_slots[i] = HeroCreation.new(HeroFile.decode(data))
		if not str(step.sources[i]).is_empty():
			_slots[i].set_meta(SOURCE_META, step.sources[i])
	_current = int(step.changed)
	_selected_attribute = ""
	var creation := current()
	if _page != &"attributes":
		if creation == null or not creation.has_class() or _page == &"spells" and not creation.hero.is_spellcaster():
			_page = &"attributes"
		else:
			%SubPage.creation = creation
	_clear_hover()
	_refresh()


## --- Anzeige ---------------------------------------------------------------------------------------

func _refresh() -> void:
	var creation := current()
	var hero := creation.hero if creation != null else null
	var editable := _editable()
	# Portrait und Geschlecht
	%PortraitImage.texture = hero.portrait_texture() if hero != null else null
	%PortraitText.visible = %PortraitImage.texture == null
	for pair in [[%Male, Hero.Gender.MALE], [%Female, Hero.Gender.FEMALE], [%Diverse, Hero.Gender.DIVERSE]]:
		(pair[0] as Control).get_node("Selected").visible = hero != null and hero.gender == pair[1]
	_refresh_figure(hero)
	# Name, Klasse, Stufe
	%NameEdit.editable = editable or current() == null
	if hero == null:
		if not %NameEdit.has_focus():
			%NameEdit.text = ""
	elif %NameEdit.text != hero.character_name:
		%NameEdit.text = hero.character_name
	var rolled := creation != null and creation.rolled()
	var has_class := creation != null and creation.has_class()
	_class_label_font(false)
	%ClassPicture.texture = PortraitCatalog.class_picture(hero.hero_class if has_class else 0)
	if not rolled:
		%ClassCaption.text = I18n.t("Würfle zuerst")
		%ClassLabel.text = ""
	elif has_class:
		%ClassCaption.text = hero.class_title()
		%ClassLabel.text = hero.class_title()
	elif creation.free_points() > 0:
		%ClassCaption.text = I18n.t("Klasse wählen")
		%ClassLabel.text = I18n.t("Erst alle Punkte verteilen")
	elif creation.allowed_classes().is_empty():
		%ClassCaption.text = I18n.t("Klasse wählen")
		_show_nearest(creation)
	else:
		%ClassCaption.text = I18n.t("Klasse wählen")
		%ClassLabel.text = I18n.t("Klasse festlegen")
	# Größe, Gewicht, Schutzgott
	%Height.text = I18n.t("Größe: %s") % (I18n.t("%d cm") % hero.height_cm if has_class else "")
	%Weight.text = I18n.t("Gewicht: %s") % (I18n.t("%d Unzen") % hero.body_weight_ounces if has_class else "")
	%Deity.text = I18n.t("Schutzgott: %s") % (I18n.t(Hero.DEITY_NAMES[hero.deity]) if has_class and hero.deity != Hero.Deity.NONE else "")
	# Divers: Anrede und Stimme wählen (Texte, Sprachausgabe, Schreie; G13.1b)
	%VoiceRow.visible = hero != null and hero.gender == Hero.Gender.DIVERSE
	if %VoiceRow.visible:
		%Voice.select(%Voice.get_item_index(hero.voice_gender))
	%Dice.disabled = current() != null and _locked[_current]
	%SaveHero.disabled = hero == null
	%SaveHero.modulate.a = 0.4 if hero == null else 1.0
	# Eigenschaften
	for abbr: String in Character.ATTRIBUTES:
		(%GoodGrid.get_node("Value_" + abbr) as Label).text = str(hero.base_attribute(abbr)) if hero != null and hero.base_attribute(abbr) > 0 else ""
		for raise in [true, false]:
			var button := %GoodGrid.get_node(("Raise_" if raise else "Lower_") + abbr) as TextureButton
			var allowed: bool = editable and rolled and not has_class and (creation.can_free_change(abbr, raise)
				or raise and creation.free_points() == 0 and creation.can_change_attribute(abbr, raise)
				or Settings.rules.creation_exchange_only and creation.can_change_attribute(abbr, raise))
			_show_change_button(button, allowed, editable and rolled and not has_class, raise)
	%FreePoints.visible = editable and rolled and not has_class and (not Settings.rules.creation_exchange_only
		or creation.free_points() > 0 or creation.half_point())
	if %FreePoints.visible:
		%FreePoints.text = I18n.t(TEXT_FREE_POINTS_HALF if creation.half_point() else TEXT_FREE_POINTS) \
			% creation.free_points()
		%FreePoints.add_theme_color_override(&"font_color", YELLOW if creation.free_points() > 0 or creation.half_point() \
			else DIM)
	for abbr: String in Hero.NEGATIVE_ATTRIBUTES:
		(%BadGrid.get_node("Value_" + abbr) as Label).text = str(hero.negative_attributes.get(abbr, 0)) if hero != null and hero.negative_attributes.get(abbr, 0) > 0 else ""
		for raise in [true, false]:
			var button := %BadGrid.get_node(("Raise_" if raise else "Lower_") + abbr) as TextureButton
			var allowed: bool = editable and rolled and not has_class and creation.can_free_change(abbr, raise)
			_show_change_button(button, allowed, editable and rolled and not has_class and not Settings.rules.creation_exchange_only, raise)
	(%EnergyGrid.get_node("Value_LE") as Label).text = str(hero.max_life) if has_class else ""
	(%EnergyGrid.get_node("Value_AE") as Label).text = str(hero.max_astral) if has_class else ""
	(%ExtraGrid.get_node("Value_stamina") as Label).text = str(hero.max_life + hero.attribute("KK")) if has_class else ""
	(%ExtraGrid.get_node("Value_MR") as Label).text = str(hero.total_magic_resistance()) if has_class else ""
	var swappable := _can_swap()
	for grid: Node in [%GoodGrid, %BadGrid]:
		for child in grid.get_children():
			if child.has_meta(&"key"):
				child.get_node("Selected").visible = child.get_meta(&"key") == _selected_attribute
				child.get_node("Grip").visible = swappable
				_value_of(child.get_meta(&"key")).remove_theme_color_override(&"font_color")
	# Leiste
	for i in SLOT_COUNT:
		var nodes: Dictionary = _slot_nodes[i]
		var slot: HeroCreation = _slots[i]
		var slot_hero := slot.hero if slot != null else null
		(nodes.image as TextureRect).texture = slot_hero.portrait_texture() if slot_hero != null else null
		(nodes.text as Label).text = I18n.t("Platz noch frei") if slot == null else (I18n.t("Noch kein Portrait gewählt") \
			if (nodes.image as TextureRect).texture == null else "")
		(nodes.frame as ReferenceRect).visible = i == _current
		var show_remove := i == _current and slot != null and not _locked[i] and slot.rolled()
		(nodes.remove as Button).visible = show_remove
		(nodes.note as Label).visible = not show_remove and slot != null and not _locked[i] and slot.rolled() \
			and slot.values_missing()
	# Knöpfe
	var spellcaster := hero != null and hero.is_spellcaster()
	%CombatButton.icon = _status_icon(creation != null and creation.weapons_done(), _page == &"combat")
	%SkillsButton.icon = _status_icon(creation != null and creation.skills_done(), _page == &"skills")
	%SpellsButton.icon = _status_icon(creation != null and creation.spells_done(), _page == &"spells")
	%SpellsButton.disabled = has_class and not spellcaster
	%AttributesButton.icon = _status_icon(creation != null and creation.attributes_done(), _page == &"attributes")
	%ExitButton.disabled = not _any_complete()
	%AttributesView.visible = _page == &"attributes"
	%SubPage.visible = _page != &"attributes"
	if %SubPage.visible:
		%SubPage.refresh()
	_refresh_steps(creation)
	_record_history()


## Eine Seite zeigen: Eigenschaften oder eine Unterseite (Kampfwerte, Talente, Zauber; erst mit Klasse)
func show_page(page: StringName) -> void:
	if _busy:
		return
	var creation := current()
	if page != &"attributes":
		if creation == null or not creation.has_class():
			await _notice(I18n.t(TEXT_NEED_CLASS))
			return
		if page == &"spells" and not creation.hero.is_spellcaster():
			await _notice(I18n.t(TEXT_NO_SPELLS))
			return
	if _page == &"combat" and page != &"combat" and creation != null and creation.has_class() and _editable():
		creation.confirm_weapons()
	_page = page
	_selected_attribute = ""
	if page != &"attributes":
		var kind: CreationListPage.Kind = {&"combat": CreationListPage.Kind.COMBAT, &"skills": CreationListPage.Kind.SKILLS,
			&"spells": CreationListPage.Kind.SPELLS}[page]
		%SubPage.show_for(creation, kind)
	_refresh()


## --- Eingaben ---------------------------------------------------------------------------------------

func _on_click(event: InputEvent, action: Callable) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _busy:
		action.call()


func _on_name_changed(text: String) -> void:
	if current() == null:
		_new_hero_in(_current if _slots[_current] == null else _first_free())
	if _editable():
		current().hero.character_name = text
		_refresh()


func _set_gender(gender: Hero.Gender) -> void:
	if current() == null:
		_new_hero_in(_current if _current >= 0 and _slots[_current] == null else _first_free())
	if not _editable():
		return
	current().hero.gender = gender
	_refresh()


## Neuer leerer Held auf Platz `index` (der erste freie, wenn `index` belegt ist); wird der aktuelle
func _new_hero_in(index: int) -> HeroCreation:
	if index < 0 or _slots[index] != null:
		index = _first_free()
	if index < 0:
		return null
	# kein Loch: ein neuer Held kommt immer auf den ersten freien Platz
	index = mini(index, _first_free())
	var creation := HeroCreation.new_hero()
	_slots[index] = creation
	_current = index
	return creation


func _open_portraits() -> void:
	if current() == null:
		_new_hero_in(_current)
	if not _editable():
		return
	_clear_hover()
	%PortraitPicker.show_for(current().hero)
	%PortraitPicker.show()


func _open_figures() -> void:
	if current() == null:
		_new_hero_in(_current)
		_refresh()
	if not _editable():
		return
	_clear_hover()
	%FigurePicker.show_for(current().hero)
	%FigurePicker.show()


## Vorschau der Kampffigur; hat sich seit dem letzten Mal Klasse oder Geschlecht geändert, wechselt eine passende Figur mit.
## Ohne Klasse und ohne Wahl ein dunkler Umriss
func _refresh_figure(hero: Hero) -> void:
	if hero != null and _editable():
		var now := [PortraitCatalog.group(hero.hero_class), hero.uses_female_forms()]
		var before: Array = current().get_meta(FIGURE_META, now)
		if before != now:
			FigureCatalog.adapt(hero, before[0], before[1])
		current().set_meta(FIGURE_META, now)
	var figure := FigureCatalog.figure_of(hero) if hero != null else null
	%FigureImage.self_modulate = Color.WHITE if figure != null else SILHOUETTE
	if figure == null:
		figure = FigureCatalog.load_figure(FigureCatalog.name_for(Hero.HeroClass.WARRIOR, hero != null and hero.uses_female_forms()))
	%FigureImage.figure = figure


func _open_classes() -> void:
	var creation := current()
	if creation == null or not creation.rolled():
		if creation == null:
			creation = _new_hero_in(_current)
		if creation == null or not _editable():
			return
		_busy = true
		var answer := await Ui.choose(I18n.t(TEXT_ROLL_FIRST), ROLL_FIRST_OPTIONS.map(I18n.t))
		_busy = false
		if answer == 0:
			_on_dice()
		elif answer == 1:
			_open_free_classes()
		return
	if not _editable():
		return
	if creation.free_points() > 0:
		await _notice(I18n.t(TEXT_SPEND_FIRST) % creation.free_points(), I18n.t(TEXT_OKAY))
		return
	var classes := creation.allowed_classes()
	var locked: Dictionary[int, String] = {}
	for hero_class in creation.nearest_classes():
		if not hero_class in classes:
			locked[hero_class] = "\n".join(_gap_parts(creation, hero_class))
	_free_class = false
	_clear_hover()
	%ClassPicker.show_classes(classes, creation.hero.gender, int(creation.hero.hero_class), locked)
	%ClassPicker.show()


## „Typus frei wählen“: alle Klassen, die Eigenschaften setzt danach der Computer
func _open_free_classes() -> void:
	var classes: Array[Hero.HeroClass] = []
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		if hero_class != Hero.HeroClass.NONE and Database.hero_class(hero_class) != null:
			classes.append(hero_class)
	_free_class = true
	_clear_hover()
	%ClassPicker.show_classes(classes, current().hero.gender, 0)
	%ClassPicker.show()


func _on_class_chosen(hero_class: int) -> void:
	%ClassPicker.hide()
	var creation := current()
	if creation == null or _busy:
		return
	var free := _free_class
	_free_class = false
	if not free and creation.has_class() and not await _ask(I18n.t(TEXT_CLASS_CHANGE)):
		return
	var school := 0
	if hero_class == Hero.HeroClass.MAGE:
		var names: Array = []
		for i in 9:
			var data := Database.magic_school(i)
			names.append(I18n.t(SCHOOL_NAMES.get(data.school_name, data.school_name)) if data != null else str(i))
		_busy = true
		school = await Ui.choose(I18n.t(TEXT_SCHOOL), names)
		_busy = false
		if school < 0:
			return
	if free:
		creation.random_hero(hero_class as Hero.HeroClass, school)
		_selected_attribute = ""
	else:
		creation.set_class(hero_class as Hero.HeroClass, school)
	_refresh()


func _on_dice() -> void:
	if _busy:
		return
	var creation := current()
	if creation == null:
		creation = _new_hero_in(_current)
		if creation == null:
			await _notice(I18n.t(TEXT_FULL))
			return
	if not _editable():
		return
	if creation.rolled() and not await _ask(I18n.t(TEXT_REROLL)):
		return
	_selected_attribute = ""
	if _page != &"attributes":
		_page = &"attributes"
	if Settings.rules.creation_assign_rolls:
		await _assign_rolls()
		return
	creation.roll_all()
	if Settings.check_dice_sound:
		Audio.play_sound(DiceWindow.ROLL_SOUND)
	_refresh()


## {Kürzel: Name} der Eigenschaften aus GLOBLTXT (308 + Platz in ATTRIBUTES bzw. 315 + Platz in NEGATIVE_ATTRIBUTES)
func _change_allowed(creation: HeroCreation, abbr: String, raise: bool) -> bool:
	if creation.can_free_change(abbr, raise):
		return true
	return abbr in Character.ATTRIBUTES and (raise or Settings.rules.creation_exchange_only) and creation.free_points() == 0 \
		and creation.can_change_attribute(abbr, raise)


## Grund hinter einem grauen Plus bzw. Minus
func _why_no_change(creation: HeroCreation, abbr: String, raise: bool) -> String:
	if creation == null or not creation.rolled() or creation.has_class() or not _editable() or _change_allowed(creation, abbr, raise):
		return ""
	var names := _attribute_names(Character.ATTRIBUTES if abbr in Character.ATTRIBUTES else Hero.NEGATIVE_ATTRIBUTES)
	return creation.why_no_change(abbr, raise, names[abbr])


## Plus bzw. Minus: farbig = geht, grau = geht nicht (ein Klick sagt, warum), unsichtbar = hier gibt es nichts zu ändern
func _show_change_button(button: TextureButton, allowed: bool, possible: bool, raise: bool) -> void:
	var path := PLUS if raise else MINUS
	button.texture_normal = load(path) if allowed else CreationListPage.grey(path)
	button.disabled = not possible
	button.modulate.a = 1.0 if possible else 0.0


## „Krieger (Mut +1, Jähzorn -2)“
func _class_gap_text(creation: HeroCreation, hero_class: Hero.HeroClass, short := false) -> String:
	return "%s (%s)" % [Database.hero_class(hero_class).display_name(creation.hero.gender), ", ".join(_gap_parts(creation, hero_class, short))]


## Je fehlendem Wert „Mut +1“
func _gap_parts(creation: HeroCreation, hero_class: Hero.HeroClass, short := false) -> PackedStringArray:
	var names := _attribute_names(Character.ATTRIBUTES).merged(_attribute_names(Hero.NEGATIVE_ATTRIBUTES))
	var parts := PackedStringArray()
	var gap := creation.class_gap(hero_class)
	for abbr in gap:
		parts.append("%s %+d" % [abbr if short else names[abbr], gap[abbr]])
	return parts


## Klick auf eine noch nicht erlaubte Klasse: welche Werte wie weit fehlen und wie man sie ändert
func _on_class_locked(hero_class: int) -> void:
	var creation := current()
	if creation == null or _busy:
		return
	var names := _attribute_names(Character.ATTRIBUTES).merged(_attribute_names(Hero.NEGATIVE_ATTRIBUTES))
	var text := I18n.t(TEXT_CLASS_LOCKED) % Database.hero_class(hero_class).display_name(creation.hero.gender)
	var gap := creation.class_gap(hero_class as Hero.HeroClass)
	for abbr in gap:
		var good := gap[abbr] > 0
		var value: int = creation.hero.base_attribute(abbr) if good else creation.hero.negative_attributes.get(abbr, 0)
		text += "\n" + I18n.t(TEXT_NEEDS_MORE if good else TEXT_NEEDS_LESS) % [names[abbr], value, value + gap[abbr]]
	text += "\n\n" + I18n.t(TEXT_REDISTRIBUTE)
	if creation.has_class():
		text += " " + I18n.t(TEXT_CLASS_FIRST)
	elif _swapping_possible() and hero_class in creation.classes_by_swapping():
		text += "\n\n" + I18n.t(TEXT_SWAP_ENOUGH)
	_busy = true
	var answer := await Ui.choose(text, CLASS_LOCKED_OPTIONS.map(I18n.t))
	_busy = false
	if answer == 0:
		%ClassPicker.hide()


## Unter dem Namen, was am nächsten dran ist: in der schmalen Schrift der übrigen Texte (Nutzerwunsch 26.12.2026); passt es
## nicht in eine Zeile, mit Kürzeln, notfalls nur die Klasse (alles Weitere nennt der Klick)
func _show_nearest(creation: HeroCreation) -> void:
	_class_label_font(true)
	var label: Label = %ClassLabel
	var hero_class := creation.nearest_classes(1)[0]
	var font := label.get_theme_font(&"font")
	for text: String in [_class_gap_text(creation, hero_class), _class_gap_text(creation, hero_class, true),
			Database.hero_class(hero_class).display_name(creation.hero.gender)]:
		label.text = I18n.t(TEXT_NEAREST_LABEL) % text
		var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
		if width <= label.size.x:
			return


## Klassenzeile: große Zierschrift bzw. für lange Hinweise CelticTime in Originalgröße
func _class_label_font(small: bool) -> void:
	if small:
		%ClassLabel.add_theme_font_override(&"font", SMALL_FONT)
		%ClassLabel.add_theme_font_size_override(&"font_size", 16)
	else:
		%ClassLabel.add_theme_font_override(&"font", CLASS_FONT)
		%ClassLabel.add_theme_font_size_override(&"font_size", 14)


## Keine Klasse wählbar: was am nächsten dran ist und was fehlt; dazu, was allein durch Tauschen ginge
func _nearest_text(creation: HeroCreation) -> String:
	var text := I18n.t(TEXT_NEAREST)
	for hero_class in creation.nearest_classes(NEAREST_COUNT):
		text += "\n- " + _class_gap_text(creation, hero_class)
	var swapped := creation.classes_by_swapping() if _swapping_possible() else ([] as Array[Hero.HeroClass])
	if not swapped.is_empty():
		text += "\n\n" + I18n.t(TEXT_BY_SWAPPING) % ", ".join(PackedStringArray(swapped.map(func(hero_class: Hero.HeroClass) -> String:
			return Database.hero_class(hero_class).display_name(creation.hero.gender))))
	return text


func _swapping_possible() -> bool:
	return not Settings.rules.creation_assign_rolls


## Tooltip von Plus/Minus an einer schlechten Eigenschaft (freie Verteilung)
func _bad_change_tooltip(creation: HeroCreation, abbr: String, raise: bool) -> String:
	var attribute: String = _attribute_names(Hero.NEGATIVE_ATTRIBUTES)[abbr]
	if creation == null:
		return ""
	var session := creation.session
	if raise:
		if session.lowered_negatives.get(abbr, 0) > 0:
			return I18n.t("%s wieder um 1 heben (nimmt das Senken zurück).") % attribute
		return I18n.t("%s um 1 heben; je zwei so gehobene schlechte Punkte geben einen Punkt in den Vorrat für die guten Eigenschaften.") % attribute
	if session.raised_negatives.get(abbr, 0) > 0:
		return I18n.t("%s wieder um 1 senken (nimmt das Heben zurück).") % attribute
	if session.lowered_total() % 2 == 1:
		return I18n.t("%s um 1 senken; das ist die zweite Hälfte eines schon ausgegebenen Punkts.") % attribute
	return I18n.t("%s um 1 senken; ein Punkt aus dem Vorrat reicht für zwei schlechte Eigenschaften.") % attribute


static func _attribute_names(abbrs: Array) -> Dictionary:
	var first := 308 if abbrs == Character.ATTRIBUTES else 315
	var names := {}
	for i in abbrs.size():
		names[abbrs[i]] = NltTexts.text("GLOBLTXT", first + i)
	return names


## Wie im Original (A29): jeder Wurf einzeln auf eine noch freie Eigenschaft. Esc unterbricht („Weiter würfeln“ setzt fort),
## „Rückgängig“ nimmt die letzte Zuordnung zurück; derselbe Wurf kommt dann wieder
func _assign_rolls() -> void:
	if not _partly_rolled(current()):
		current().reset()
	_assigning = true
	_refresh()
	while not current().rolled():
		var creation := current()
		var free: Array = Character.ATTRIBUTES.filter(func(abbr: String) -> bool: return creation.hero.base_attribute(abbr) == 0)
		var good := not free.is_empty()
		if not good:
			free = Hero.NEGATIVE_ATTRIBUTES.filter(func(abbr: String) -> bool: return creation.hero.negative_attributes.get(abbr, 0) == 0)
		var names := _attribute_names(Character.ATTRIBUTES if good else Hero.NEGATIVE_ATTRIBUTES)
		var dice_state := GameState.rules.dice.to_save()
		var value := creation.rules().roll_attribute() if good else creation.rules().roll_negative()
		if Settings.check_dice_sound:
			Audio.play_sound(DiceWindow.ROLL_SOUND)
		var options: Array = free.map(func(abbr: String) -> String: return names[abbr])
		options.append(I18n.t(TEXT_ROLL_BACK))
		var disabled := [] if _partly_rolled(creation) else [free.size()]
		_busy = true
		_clear_hover()
		var index := await Ui.choose((I18n.t(TEXT_ROLLED) if good else I18n.t(TEXT_ROLLED_BAD)) % value, options, disabled, {},
			(%ClassBox as Control).global_position + Vector2(2, 2))   # über dem Klassenbild, damit die Werte zu sehen sind
		_busy = false
		if index < 0:
			GameState.rules.dice.from_save(dice_state)
			break
		if index == free.size():
			_move_history(-1)
			continue
		creation.assign_roll(free[index], value)
		_refresh()
	_assigning = false
	_refresh()


## Klick auf eine Eigenschaft: freie Verteilung = wählen und tauschen
func _on_attribute_input(event: InputEvent, key: String) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or _busy:
		return
	if not key in Character.ATTRIBUTES and not key in Hero.NEGATIVE_ATTRIBUTES:
		return
	var creation := current()
	if creation == null or not creation.rolled() or not _editable() or Settings.rules.creation_assign_rolls:
		return
	if _selected_attribute.is_empty() or (_selected_attribute in Hero.NEGATIVE_ATTRIBUTES) != (key in Hero.NEGATIVE_ATTRIBUTES):
		_selected_attribute = key
	elif _selected_attribute == key:
		_selected_attribute = ""
	else:
		await _swap_attributes(_selected_attribute, key)
		return
	_refresh()


## „Werte ändern“: gute Eigenschaft ±1, dafür zwei schlechte ±1 (der Spieler wählt sie). Freie Verteilung (A34 aus):
## Minus legt einen Punkt in den Vorrat, Plus nimmt zuerst aus dem Vorrat; bei einer schlechten Eigenschaft kostet
## Minus einen Punkt, Plus gibt ihn zurück
func _change_attribute(abbr: String, raise: bool) -> void:
	var creation := current()
	if _busy or creation == null:
		return
	if creation.can_free_change(abbr, raise):
		creation.free_change(abbr, raise)
		_refresh()
		return
	if abbr in Hero.NEGATIVE_ATTRIBUTES or not _change_allowed(creation, abbr, raise):
		var why := _why_no_change(creation, abbr, raise)
		if not why.is_empty():
			await _notice(why, I18n.t(TEXT_OKAY))
		return
	if creation.free_points() > 0 or not raise and not Settings.rules.creation_exchange_only \
			or not creation.can_change_attribute(abbr, raise):
		return
	var chosen := PackedStringArray()
	for step in 2:
		var candidates := creation.changeable_negatives(raise)
		var names: Array = Array(candidates).map(func(key: String) -> String:
			return "%s (%d)" % [_attribute_names(Hero.NEGATIVE_ATTRIBUTES)[key], creation.hero.negative_attributes.get(key, 0) + chosen.count(key) * (1 if raise else -1)])
		_busy = true
		var index := await Ui.choose(I18n.t(TEXT_NEGATIVE_RAISE if raise else TEXT_NEGATIVE_LOWER) % (step + 1), names)
		_busy = false
		if index < 0:
			return
		chosen.append(candidates[index])
	creation.change_attribute(abbr, raise, chosen)
	_refresh()


## Heldenleiste: Klick wählt, Ziehen auf einen anderen belegten Platz verschiebt
func _on_slot_input(event: InputEvent, index: int) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or _busy:
		return
	if event.pressed:
		_drag_from = index if _slots[index] != null and not _locked[index] else -1
		if _current != index:
			if _page == &"combat" and current() != null and current().has_class() and _editable():
				current().confirm_weapons()
			_current = index
			_selected_attribute = ""
			if _page != &"attributes" and (current() == null or not current().has_class()):
				_page = &"attributes"
			elif _page != &"attributes":
				show_page(_page)
		_refresh()
		return
	var target := _slot_at(get_viewport().get_mouse_position())
	if _drag_from >= 0 and target >= 0 and target != _drag_from:
		move_hero(_drag_from, target)
	_drag_from = -1


func _slot_at(point: Vector2) -> int:
	for i in SLOT_COUNT:
		if (_slot_nodes[i].box as Control).get_global_rect().has_point(point):
			return i
	return -1


## Held von Platz `from` nach `to` (nur zwischen belegten, nicht gesperrten Plätzen; ohne Lücken)
func move_hero(from: int, to: int) -> bool:
	if from == to or _slots[from] == null or _slots[to] == null or _locked[from] or _locked[to]:
		return false
	var moved: HeroCreation = _slots[from]
	_slots.remove_at(from)
	_slots.insert(to, moved)
	_current = to
	_refresh()
	return true


## Plätze ohne Lücke: alle Helden nach vorne
func _compact() -> void:
	var kept: Array = _slots.filter(func(slot: Variant) -> bool: return slot != null)
	var locked_count := _locked.count(true)
	for i in SLOT_COUNT:
		_slots[i] = kept[i] if i < kept.size() else null
		_locked[i] = i < locked_count
	_current = clampi(_current, 0, SLOT_COUNT - 1)


func _on_remove() -> void:
	var creation := current()
	if _busy or creation == null or not _editable():
		return
	var hero_name := creation.hero.character_name.strip_edges()
	var source := str(creation.get_meta(SOURCE_META, ""))
	# Vorgefertigte Helden werden nie neu gespeichert: ohne Rückfrage heraus (über „Laden“ jederzeit wieder da)
	if source.begins_with(HeroFile.PREMADE_DIR):
		_slots[_current] = null
	else:
		_busy = true
		_clear_hover()
		var question := I18n.t(TEXT_REMOVE_NAMED) % hero_name if not hero_name.is_empty() else I18n.t(TEXT_REMOVE_UNNAMED)
		var choice := await Ui.choose(question, REMOVE_OPTIONS.map(I18n.t))
		_busy = false
		match choice:
			0:
				# eine eigene Datei, aus der der Held kam, wird überschrieben; sonst ein freier Name
				var file_name := source.get_file() if not source.is_empty() \
					else _free_file_name(hero_name if not hero_name.is_empty() else "Held")  # NO_TRANSLATE (Dateiname)
				var error := HeroFile.save(creation.hero, file_name)
				if error != OK:
					await _notice(I18n.t(TEXT_SAVE_FAILED) % error_string(error))
					return
				_slots[_current] = null
				await _notice(I18n.t(TEXT_REMOVED) % [hero_name if not hero_name.is_empty() else I18n.t("Der Held"), file_name])
			1:
				_slots[_current] = null
			_:
				return
	_compact()
	_page = &"attributes"
	_refresh()


## Ein Dateiname, den es noch nicht gibt (und der keinem vorgefertigten Helden gehört)
static func _free_file_name(wanted: String) -> String:
	var base := HeroFile.file_name_for(wanted).get_basename()
	if base.is_empty():
		base = "Held"  # NO_TRANSLATE (Dateiname)
	var file_name := base + "." + HeroFile.EXTENSION
	var number := 2
	while FileAccess.file_exists(HeroFile.directory().path_join(file_name)) or HeroFile.is_premade_name(file_name):
		file_name = "%s_%d.%s" % [base, number, HeroFile.EXTENSION]
		number += 1
	return file_name


func _save_hero() -> void:
	var creation := current()
	if _busy or creation == null:
		if creation == null:
			await _notice(I18n.t(TEXT_NO_HERO))
		return
	var file_name: String = await _browse(true, creation.hero.character_name)
	if file_name.is_empty():
		return
	var error := HeroFile.save(creation.hero, file_name)
	if error == OK:
		creation.set_meta(SOURCE_META, HeroFile.directory().path_join(file_name))
	await _notice(I18n.t(TEXT_SAVED) % file_name if error == OK else I18n.t(TEXT_SAVE_FAILED) % error_string(error))


func _load_hero() -> void:
	if _busy:
		return
	var path: String = await _browse(false)
	if path.is_empty():
		return
	var hero := HeroFile.load_file(path)
	if hero == null:
		await _notice(I18n.t(TEXT_LOAD_FAILED))
		return
	var index := _current
	if _slots[index] != null:
		if _locked[index] or not await _ask(I18n.t(TEXT_REPLACE)):
			index = _first_free()
	else:
		index = _first_free()
	if index < 0:
		await _notice(I18n.t(TEXT_FULL))
		return
	_slots[index] = HeroCreation.new(hero)
	_slots[index].set_meta(SOURCE_META, path)
	_current = index
	_page = &"attributes"
	_refresh()


## Dateibrowser öffnen; liefert Dateiname (sichern) bzw. Pfad (laden), "" bei Abbruch
func _browse(saving: bool, file_name := "") -> String:
	_busy = true
	_clear_hover()
	%FileDim.show()
	%FileBrowser.open(saving, file_name)
	var result: String = await %FileBrowser.finished
	%FileDim.hide()
	_busy = false
	return result


## „Charaktergen. verlassen“: freie Plätze und Unfertiges melden, dann die fertigen Helden übergeben
func _on_exit() -> void:
	if _busy:
		return
	if not _any_complete():
		return
	if new_game and _first_free() >= 0:
		_busy = true
		var choice := await Ui.choose(I18n.t(TEXT_NOT_ALL_SIX), NOT_ALL_SIX_OPTIONS.map(I18n.t))
		_busy = false
		if choice != 0:
			return
	var lines := PackedStringArray()
	for i in SLOT_COUNT:
		var creation: HeroCreation = _slots[i]
		if creation == null or _locked[i] or _complete(creation):
			continue
		var hero_name := creation.hero.character_name.strip_edges()
		lines.append("%s: %s" % [hero_name if not hero_name.is_empty() else I18n.t("Held %d") % (i + 1),
			", ".join(creation.missing())])
	if not lines.is_empty():
		_busy = true
		var choice := await Ui.choose(I18n.t(TEXT_INCOMPLETE) % "\n".join(lines), INCOMPLETE_OPTIONS.map(I18n.t))
		_busy = false
		if choice != 1:
			return
	if not await _confirm_open_weapon_points():
		return
	finished.emit(finish())


## Rückfrage, wenn ein Held, der fertig wird, noch offene AT/PA-Punkte hat; true = trotzdem fertigstellen
func _confirm_open_weapon_points() -> bool:
	var lines := PackedStringArray()
	for creation in new_creations():
		if _complete(creation) and creation.hero.open_weapon_total() > 0:
			lines.append(I18n.t(TEXT_OPEN_WEAPON_LINE) % [creation.hero.character_name.strip_edges(),
				creation.hero.open_weapon_total()])
	if lines.is_empty():
		return true
	_busy = true
	var choice := await Ui.choose(I18n.t(TEXT_OPEN_WEAPON_POINTS) % "\n".join(lines), OPEN_WEAPON_OPTIONS.map(I18n.t))
	_busy = false
	return choice == 0


## Die fertigen neuen Helden abschließen und liefern
func finish() -> Array:
	if _page == &"combat" and current() != null and current().has_class() and _editable():
		current().confirm_weapons()
	var result: Array = []
	for creation in new_creations():
		if _complete(creation):
			creation.finish()
			result.append(creation.hero)
	return result


func _notice(text: String, button := "Verstanden") -> void:
	_busy = true
	_clear_hover()
	await Ui.choose(text, [button])
	_busy = false


func _ask(text: String) -> bool:
	_busy = true
	_clear_hover()
	var yes := await Ui.confirm(text)
	_busy = false
	return yes


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _busy and not %PortraitPicker.visible and not %FigurePicker.visible \
			and not %ClassPicker.visible and not %FileDim.visible:
		get_viewport().set_input_as_handled()
		if _page != &"attributes":
			show_page(&"attributes")
		else:
			await _esc_menu()


## Esc auf der Hauptseite: weiter, Voraussetzungen, Optionen, zurück zum Startbildschirm bzw. Hauptmenü, Spiel beenden
## (die letzten drei mit Rückfrage); „Hauptmenü“ nur beim Spielbeginn (nicht im Tempel)
func _esc_menu() -> void:
	_busy = true
	_clear_hover()
	var disabled := [] if new_game else [4]
	var choice := await Ui.choose(I18n.t(TEXT_ESC_MENU), ESC_OPTIONS.map(I18n.t), disabled)
	_busy = false
	match choice:
		1:
			await _show_requirements()
		2:
			await _show_options()
		3:
			if await _ask(I18n.t(TEXT_CANCEL)):
				finished.emit([])
		4:
			await _to_main_menu()
		5:
			if await _ask(I18n.t(TEXT_QUIT)):
				get_tree().quit()


## Rechtsklick auf eine freie Stelle: Kontextmenü an der Maus
func _context_menu(at: Vector2) -> void:
	_busy = true
	_clear_hover()
	var disabled := [] if new_game else [2]
	var choice := await Ui.choose("", CONTEXT_OPTIONS.map(I18n.t), disabled, {}, at)
	_busy = false
	match choice:
		0:
			await _show_requirements()
		1:
			await _show_options()
		2:
			await _to_main_menu()


func _show_requirements() -> void:
	_busy = true
	_clear_hover()
	var creation := current()
	await ClassRequirements.run(creation.hero if creation != null and creation.rolled() else null)
	_busy = false


func _show_options() -> void:
	_busy = true
	await OptionsOverlay.run()
	_busy = false


func _to_main_menu() -> void:
	if new_game and await _ask(I18n.t(TEXT_MAIN_MENU)):
		main_menu_requested = true
		finished.emit([])


## --- Umrandung und Tooltips -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _drag_attribute.is_empty():
		_drag_moved(event.position)
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	# Rechtsklick irgendwo auf der Erschaffung (vor den Steuerelementen, die ihn sonst schlucken): Kontextmenü
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT \
			and not _overlay_open() and visible and not InputManager.covered(event.position):
		get_viewport().set_input_as_handled()
		_context_menu(event.position)
	# Ein Klick neben das Namensfeld beendet die Eingabe
	elif event is InputEventKey and event.pressed and event.is_command_or_control_pressed() and event.keycode in [KEY_Z, KEY_Y] \
			and not _overlay_open() and visible:
		get_viewport().set_input_as_handled()
		_move_history(1 if event.keycode == KEY_Y or event.shift_pressed else -1)
	elif event is InputEventMouseButton and event.pressed and %NameEdit.has_focus() \
			and not %NameEdit.get_global_rect().has_point(event.position):
		%NameEdit.release_focus()


## Ist etwas über der Erschaffung offen? Läuft sie selbst als Fenster (`Ui.run_scene`, im Spiel immer), zählt sie in
## `Ui.open_windows` mit – nur Fenster darüber zählen (vorher blieben Rechtsklick und Umrandung im Spiel stumm)
func _overlay_open() -> bool:
	var own := 1 if get_parent() == Ui else 0
	return _busy or %PortraitPicker.visible or %FigurePicker.visible or %ClassPicker.visible or %FileDim.visible or Ui.open_windows > own


func _target_at(point: Vector2) -> Dictionary:
	var candidates: Array[Dictionary] = []
	if %SubPage.visible:
		candidates.append_array(%SubPage.targets())
	# Unter der Unterseite liegt nichts Bedienbares
	if not %SubPage.visible or not (%SubPage as Control).get_global_rect().has_point(point):
		candidates.append_array(_targets)
	for target in candidates:
		var control: Control = target.control
		if control.is_visible_in_tree() and control.modulate.a > 0.0 and control.get_global_rect().has_point(point):
			return target
	return {}


func _update_hover(point: Vector2) -> void:
	var target := _target_at(point) if not _overlay_open() and not InputManager.covered(point) else {}
	var key: String = target.get("key", "")
	if key != _hover_key:
		_hover_key = key
		if key.is_empty():
			_hover_frame.clear()
			_tooltip.hide_text()
		else:
			_hover_frame.frame((target.control as Control).get_global_rect())
	if not key.is_empty():
		var text := tooltip_for(key)
		if text.is_empty():
			_tooltip.hide_text()
		else:
			_tooltip.show_text(text)


func _clear_hover() -> void:
	_hover_key = ""
	if _hover_frame != null:
		_hover_frame.clear()
		_tooltip.hide_text()


## Tooltip eines Bedienfelds; Eigenschaften, Talente, Zauber, Schutzgott, Größe und Gewicht wie im Inventar
func tooltip_for(key: String) -> String:
	var creation := current()
	var hero := creation.hero if creation != null else null
	var kind := key.get_slice(":", 0)
	var arg := key.get_slice(":", 1)
	match kind:
		"attr", "skill", "spell":
			if hero == null or not creation.rolled() or kind != "attr" and not creation.has_class():
				return ""
			if arg in ["LE", "AE", "MR", "stamina"] and not creation.has_class():
				return ""
			if arg == "stamina":
				return I18n.t("Ausdauer: Lebensenergie plus Körperkraft (%d).") % (hero.max_life + hero.attribute("KK"))
			var text := _inventory_tooltip(hero, key)
			if kind != "attr" and _editable():
				var why := creation.why_no_increase(arg, kind == "skill", SkillListPage.display_name(arg, kind == "skill"))
				if not why.is_empty():
					text += "\n\n" + why
			if kind == "attr" and not creation.has_class() and not Settings.rules.creation_assign_rolls \
					and (arg in Character.ATTRIBUTES or arg in Hero.NEGATIVE_ATTRIBUTES):
				text += I18n.t("\nZiehen (am Griff links) tauscht den Wert mit einer anderen Eigenschaft derselben Art; ebenso ein Klick hier und dann ein Klick auf die andere.")
			return text
		"to_attack", "to_parry":
			var why := creation.why_no_shift(arg, kind == "to_attack", SkillListPage.display_name(arg, true)) if creation != null else ""
			if not why.is_empty():
				return why
			return I18n.t("Einen Punkt von der Parade auf die Attacke verschieben.") if kind == "to_attack" \
				else I18n.t("Einen Punkt von der Attacke auf die Parade verschieben.")
		"change":
			var raise := arg.begins_with("Raise_")
			var abbr := arg.get_slice("_", 1)
			var why := _why_no_change(creation, abbr, raise)
			if not why.is_empty():
				return why
			if abbr in Hero.NEGATIVE_ATTRIBUTES:
				return _bad_change_tooltip(creation, abbr, raise)
			var attribute: String = _attribute_names(Character.ATTRIBUTES)[abbr]
			if creation != null and not Settings.rules.creation_exchange_only:
				if not raise:
					return I18n.t("%s um 1 senken; der Punkt kommt in den Vorrat und lässt sich auf eine andere gute Eigenschaft verteilen.") % attribute
				if creation.free_points() > 0:
					return I18n.t("%s um 1 heben (ein Punkt aus dem Vorrat).") % attribute
			return (I18n.t("%s um 1 heben; dafür steigen zwei schlechte Eigenschaften um je 1 (Werte ändern, wie im Original).")
				if raise else I18n.t("%s um 1 senken; dafür sinken zwei schlechte Eigenschaften um je 1 (Werte ändern, wie im Original).")) \
				% attribute
		"deity", "height", "weight":
			return _inventory_tooltip(hero, key) if hero != null and creation.has_class() else ""
		"gender":
			return {"male": I18n.t("Männlich"), "female": I18n.t("Weiblich"),
				"diverse": I18n.t("Divers: zählt bei Bedingungen immer als Mann und als Frau; Anrede und Stimme wählst du links.")}[arg]
		"slot":
			var slot: HeroCreation = _slots[int(arg)]
			if slot == null:
				return I18n.t("Platz noch frei. Anklicken und würfeln: der neue Held kommt auf den ersten freien Platz.")
			if _locked[int(arg)]:
				return I18n.t("%s ist schon in der Gruppe.") % slot.hero.character_name
			var missing := slot.missing()
			return "%s\n%s" % [slot.hero.character_name if not slot.hero.character_name.is_empty() else I18n.t("(ohne Namen)"),
				I18n.t("Fertig. Ziehen verschiebt den Helden.") if missing.is_empty() else I18n.t("Es fehlt noch: ") + ", ".join(missing)]
		"button":
			if arg == "ExitButton" and %ExitButton.disabled:
				return I18n.t(TEXT_EXIT_DISABLED)
			return ""
	match key:
		"portrait":
			return I18n.t("Portrait wählen: Bilder der Klasse und des Geschlechts, alle Bilder oder eigene.")
		"figure":
			return I18n.t("Kampffigur wählen: Figuren der Klasse und des Geschlechts oder alle.")
		"undo":
			return I18n.t("Letzten Schritt zurücknehmen (Strg+Z), bis ganz zum Anfang. Derselbe Wurf bringt danach wieder dasselbe Ergebnis.") if _history.can_undo() else ""
		"redo":
			return I18n.t("Zurückgenommenen Schritt wiederherstellen (Strg+Y).") if _history.can_redo() else ""
		"step_mode":
			return I18n.t("Klassisch: Jeder Wurf kommt einzeln und gehört gleich zu einer Eigenschaft; danach führt „Weiter“ durch alle Schritte.")
		"free_mode":
			return I18n.t("Alle 14 Werte kommen auf einmal; danach lassen sie sich tauschen und umverteilen.")
		"next":
			return %GuideText.text
		"class", "class:label":
			if creation != null and creation.rolled() and not creation.has_class() and creation.free_points() == 0 and creation.allowed_classes().is_empty():
				return I18n.t(TEXT_NO_CLASS) + "\n\n" + _nearest_text(creation)
			return I18n.t("Klasse wählen (nur die, die die Werte erlauben).") if creation != null and creation.rolled() \
				else I18n.t("Würfle zuerst.")
		"save":
			return I18n.t("Helden als Datei sichern (auch unfertig).")
		"load":
			return I18n.t("Helden aus einer Datei laden (auch die vorgefertigten).")
		"dice":
			return I18n.t("Eigenschaften würfeln: gute 8–13, schlechte 2–7.")
		"remove":
			return I18n.t("Den Helden entfernen (gesichert) oder löschen.")
		"voice":
			return I18n.t("Anrede und Stimme: wie Texte den Helden nennen (er/sie, seine/ihre …) und welche Stimme und Schreie er hat. Bei Bedingungen zählt ein diverser Held immer als Mann und als Frau.")
	return ""


## Dieselben Texte wie im Inventar: ein (nicht angezeigter) `CharacterScreen` liefert sie
func _inventory_tooltip(hero: Hero, key: String) -> String:
	if _tips == null:
		var scene := load(CHARACTER_SCREEN) as PackedScene
		_tips = scene.instantiate() if scene != null else null
	if _tips == null:
		return ""
	_tips.set("_hero", hero)
	return str(_tips.call("_tooltip_for", key))
