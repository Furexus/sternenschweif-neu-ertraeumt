class_name ClassRequirements
extends CanvasLayer
## Voraussetzungen aller Klassen (Nutzerwunsch 19.12.2026): je Klasse die Mindestwerte der guten und die Obergrenzen der
## schlechten Eigenschaften (`HeroClassData.min_attributes`, `max_negative_attributes`: die schlechte muss darunter
## bleiben). Mit einem gewürfelten Helden grün, was er erfüllt, rot, was fehlt; erreichbare Klassen grün. Erreichbar
## über das Kontextmenü (Rechtsklick), Esc, die Klassenwahl und die Meldung „keine Klasse wählbar“. Ein Klick, Rechtsklick
## oder Esc schließt.
##
##     await ClassRequirements.run(hero)   # hero darf null sein

signal finished

const SCENE := "res://ui/character_generation/ClassRequirements.tscn"
const GREEN := "#7fd36a"
const RED := "#ff6a4d"
const YELLOW := "#f2d926"
const TEXT_TITLE := "Voraussetzungen der Klassen"
const TEXT_CLASS := "Klasse"
const TEXT_GOOD := "Gute Eigenschaften (mindestens)"
const TEXT_BAD := "Schlechte Eigenschaften (höchstens)"
const TEXT_NO_HERO := "Noch nicht gewürfelt: Mit Werten zeigt die Liste grün, was ein Held erfüllt, und rot, was fehlt."
const TEXT_WITH_HERO := "Grün: erfüllt %s, rot: fehlt noch. Grüne Klassen sind jetzt wählbar."
const TEXT_CLOSE := "Klick, Rechtsklick oder Esc schließt."

var hero: Hero


static func run(for_hero: Hero = null) -> void:
	var screen: ClassRequirements = load(SCENE).instantiate()
	screen.hero = for_hero
	await Ui.run_scene(screen)


func _ready() -> void:
	%Title.text = tr(TEXT_TITLE)
	%Table.text = table_bbcode(hero)
	var hero_name := hero.character_name.strip_edges() if hero != null else ""
	%Note.text = (tr(TEXT_WITH_HERO) % (hero_name if not hero_name.is_empty() else tr("der Held")) if hero != null
		else tr(TEXT_NO_HERO)) + "  " + tr(TEXT_CLOSE)
	%Close.pressed.connect(finished.emit)


## Die Tabelle als BBCode; `for_hero` färbt (null = ohne Farben)
static func table_bbcode(for_hero: Hero) -> String:
	var lines := PackedStringArray()
	lines.append("[table=3][cell][color=%s]%s[/color][/cell][cell][color=%s]%s[/color][/cell][cell][color=%s]%s[/color][/cell]"
		% [YELLOW, TranslationServer.translate(TEXT_CLASS), YELLOW, TranslationServer.translate(TEXT_GOOD), YELLOW,
		TranslationServer.translate(TEXT_BAD)])
	for hero_class: Hero.HeroClass in Hero.HeroClass.values():
		var data := Database.hero_class(hero_class)
		if hero_class == Hero.HeroClass.NONE or data == null:
			continue
		var good := PackedStringArray()
		var all_met := true
		for abbr: String in Character.ATTRIBUTES:
			if not data.min_attributes.has(abbr):
				continue
			var met: bool = for_hero == null or for_hero.base_attribute(abbr) >= data.min_attributes[abbr]
			all_met = all_met and met
			good.append(_entry(abbr, data.min_attributes[abbr], met, for_hero != null))
		var bad := PackedStringArray()
		for abbr: String in Hero.NEGATIVE_ATTRIBUTES:
			if not data.max_negative_attributes.has(abbr):
				continue
			var met: bool = for_hero == null or for_hero.negative_attributes.get(abbr, 0) < data.max_negative_attributes[abbr]
			all_met = all_met and met
			bad.append(_entry(abbr, data.max_negative_attributes[abbr] - 1, met, for_hero != null))
		var gender := for_hero.gender if for_hero != null else Hero.Gender.MALE
		var class_name_text := data.display_name(gender)
		if for_hero != null and all_met:
			class_name_text = "[color=%s]%s[/color]" % [GREEN, class_name_text]
		lines.append("[cell]%s   [/cell][cell]%s   [/cell][cell]%s[/cell]" % [class_name_text, ", ".join(good), ", ".join(bad)])
	lines.append("[/table]")
	return "".join(lines)


static func _entry(abbr: String, value: int, met: bool, colored: bool) -> String:
	var text := "%s %d" % [abbr, value]
	return "[color=%s]%s[/color]" % [GREEN if met else RED, text] if colored else text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		get_viewport().set_input_as_handled()
		finished.emit()
