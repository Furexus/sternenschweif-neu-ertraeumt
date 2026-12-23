@tool
class_name HeroClassData
extends Resource
## Eine Heldenklasse (Referenzdaten, `tools/daten/klassen.json`, `KLASSEN.md`).
## `Hero.hero_class` ist der Enum-Wert, hier stehen Name, Magie, Voraussetzungen der
## Charaktererschaffung und Steigerungsversuche. Erzeugt von `tools/referenz_godot.py` nach
## `rules/dsa2/hero_classes/`, abgefragt ueber `Database.hero_class()`.

## Klassennamen im Original: GLOBLTXT 51–62 männlich, 63–74 weiblich (Index = Klasse + 50 bzw. + 62)
const GLOBL_MALE := 50
const GLOBL_FEMALE := 62
## Name der „Klasse“ 0 (kein Originaltext)
const TEXT_NO_CLASS := "keine Klasse"

@export var hero_class := Hero.HeroClass.NONE
## Anzeigename je Geschlecht ("Zwerg"/"Zwergin"; "Hexe" gibt es im Original nur weiblich)
@export var male_name := ""
@export var female_name := ""
## Zauberkundig (im Original: Klasse >= 7)
@export var spellcaster := false
## Mindestwerte der positiven Eigenschaften bei der Erschaffung
@export var min_attributes: Dictionary[String, int] = {}
## Obergrenzen der negativen Eigenschaften: der Wert muss darunter liegen (gegen NEEDS.DAT
## verifiziert, `<` statt `<=`)
@export var max_negative_attributes: Dictionary[String, int] = {}
## Steigerungsversuche je Stufe fuer Talente bzw. Zauber
@export var skill_increases := 0
@export var spell_increases := 0
## Gegenstaende (ITEMS.DAT-Index), die die Klasse nicht verwenden darf
## (`tools/daten/klassen_verbote.json`)
@export var forbidden_items := PackedInt32Array()

@export_group("Erschaffung")
## Startwerte der Talente (SKBVALS.DAT) und Zauber (SPBVALS.DAT, nur Zauberkundige)
@export var start_skills: Dictionary[String, int] = {}
@export var start_spells: Dictionary[String, int] = {}
## LE und AE zu Beginn
@export var start_life := 0
@export var start_astral := 0
## Größe in cm, Gewicht = (Größe − `weight_offset`) · 40 Unzen
@export var height_range := Vector2i.ZERO
@export var weight_offset := 0
## Startgeld: je Zeile W20-Schwelle, von, bis in Silbertalern; die erste Zeile mit
## Schwelle ≥ Wurf gilt
@export var start_money: Array[Vector3i] = []
## Computerverteilung der Zauberversuche bei der Erschaffung (GBSPELL.DAT, Zaubernummern); der
## Magier baut seine Liste aus der Schule (`MagicSchoolData`)
@export var creation_spells := PackedInt32Array()

@export_group("Stufenaufstieg")
## Vorzugslisten der Computerverteilung beim Aufstieg: gute Eigenschaft +1, schlechte −1
@export var attribute_preference := PackedStringArray()
@export var negative_preference := PackedStringArray()
## Zuschlag auf die Magieresistenz
@export var mr_bonus := 0
## So viele Versuche darf ein Zauberkundiger im Profi-Modus zwischen Talenten und Zaubern
## verschieben
@export var transferable_increases := 0
## Computerverteilung der Talentversuche (BSKILLS.DAT) in Prioritätsfolge: Talent und Zielwert
## (gesteigert, solange der TaW darunter liegt; 99 = immer)
@export var auto_skills := PackedStringArray()
@export var auto_skill_targets := PackedInt32Array()
## Computerverteilung der Zauberversuche: feste Liste (Zaubernummern) nach den Sprüchen der eigenen
## Herkunft; der Magier nimmt stattdessen die Liste seiner Schule (`MagicSchoolData`)
@export var auto_spells := PackedInt32Array()


## Klassenname nach Geschlecht; divers mit beiden Formen („Krieger/Kriegerin“), wo sie sich unterscheiden
## Anzeigename: aus den Originaltexten (GLOBLTXT 50 + Klasse männlich, 62 + Klasse weiblich, Sprache der eingerichteten
## Daten); `male_name`/`female_name` sind die deutschen Namen für Editor und Prüfungen, „keine Klasse“ ein eigener Text
func display_name(gender: Hero.Gender) -> String:
	var male := _original_name(GLOBL_MALE, male_name)
	var female := _original_name(GLOBL_FEMALE, female_name)
	if gender == Hero.Gender.DIVERSE and female != male and not female.is_empty():
		return "%s/%s" % [male, female]
	return female if gender == Hero.Gender.FEMALE else male


func _original_name(first: int, fallback: String) -> String:
	if hero_class == Hero.HeroClass.NONE:
		return I18n.t(TEXT_NO_CLASS if fallback.is_empty() or fallback == TEXT_NO_CLASS else fallback)
	var text := NltTexts.text("GLOBLTXT", first + hero_class)
	return text if not text.is_empty() else fallback
