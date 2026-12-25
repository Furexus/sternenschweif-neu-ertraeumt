class_name FigureCatalog
extends RefCounted
## Kampffiguren der Helden: je Klasse und Geschlecht die Figur des Originals (`assets/nlt/fight/iso_chars/m_mage`) und zwei
## eigene (`assets/eigen/fight/iso_chars/m_mage_2` und `_3`, `tools/helden_grafik.py`) mit denselben Animationen. Gewählt wird in der
## Charaktererschaffung (`FigurePicker`); der Held trägt die Figur in `Hero.figure`, ohne Wahl gilt `Hero.class_figure`.
## Bildgruppen wie bei den Portraits (`PortraitCatalog.group`): Klasse, die drei Elfen teilen sich eine.

const OWN_PATH := "res://assets/eigen/fight/iso_chars/%s/%s.tres"
## Endungen der Figuren je Klasse und Geschlecht
const VARIANTS: PackedStringArray = ["", "_2", "_3"]


## Eigene Figur statt der des Originals?
static func is_own(figure_name: String) -> bool:
	return figure_name.ends_with(VARIANTS[1]) or figure_name.ends_with(VARIANTS[2])


## Name der Originalfigur, zu der eine eigene gehört („m_mage_3“ → „m_mage“)
static func original_of(figure_name: String) -> String:
	return figure_name.left(-2) if is_own(figure_name) else figure_name


static func path_of(figure_name: String) -> String:
	var pattern := OWN_PATH if is_own(figure_name) else Hero.FIGURE_PATH
	return pattern % [figure_name, figure_name]


static func load_figure(figure_name: String) -> IsoFigure:
	var path := path_of(figure_name)
	return load(path) as IsoFigure if ResourceLoader.exists(path) else null


## Name der Figur einer Klasse (Bildgruppe) und Form, z. B. „w_mage_2“; "" ohne Klasse
static func name_for(group: int, female: bool, variant := 0) -> String:
	if group <= 0 or group > PortraitCatalog.ELF_GROUP:
		return ""
	return ("w_" if female else "m_") + Hero.FIGURES[group] + VARIANTS[variant]


## Name aus der Datei einer Figur; "" ohne Figur
static func name_of(figure: IsoFigure) -> String:
	return figure.resource_path.get_file().get_basename() if figure != null else ""


## Die vorhandenen Figuren einer Bildgruppe (0: alle) und eines Geschlechts (divers: beide)
static func names(group: int, gender: Hero.Gender) -> PackedStringArray:
	var result := PackedStringArray()
	for g in range(1, PortraitCatalog.ELF_GROUP + 1):
		if group != 0 and g != group:
			continue
		for female in [false, true]:
			if gender == Hero.Gender.MALE and female or gender == Hero.Gender.FEMALE and not female:
				continue
			for variant in VARIANTS.size():
				var figure_name := name_for(g, female, variant)
				if ResourceLoader.exists(path_of(figure_name)):
					result.append(figure_name)
	return result


## Die Figur, mit der `hero` kämpft: die gewählte, sonst die seiner Klasse
static func figure_of(hero: Hero) -> IsoFigure:
	return hero.figure if hero.figure != null else hero.class_figure()


## Nach einer Änderung von Klasse oder Geschlecht: Passte die Figur vorher (`group`, `female`), wechselt sie mit (ohne Klasse
## zurück auf die Voreinstellung); eine Figur einer anderen Klasse war Absicht und bleibt
static func adapt(hero: Hero, group: int, female: bool) -> void:
	var current := name_of(hero.figure)
	for variant in VARIANTS.size():
		if not current.is_empty() and current == name_for(group, female, variant):
			var wanted := name_for(PortraitCatalog.group(hero.hero_class), hero.uses_female_forms(), variant)
			hero.figure = load_figure(wanted) if not wanted.is_empty() else null
			return
