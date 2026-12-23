class_name WeaponPoints
extends RefCounted
## Anzeige der offenen AT/PA-Punkte („Übrig“, Nutzerwunsch 17.12.2026) für Charaktererschaffung und Charakterbildschirm:
## rot (wie das Plus), solange Punkte offen sind, grün (wie der Haken der Erschaffung) bei 0. Leer bei Schuss- und
## Wurfwaffen.

const TEXT_OPEN := "Übrig"
## Farben aus `character_screen/plus.png` bzw. `character_generation/checked.png`
const RED := Color8(195, 28, 16)
const GREEN := Color8(60, 162, 0)


static func show_open(label: Label, hero: Hero, entry: String) -> void:
	if entry not in Hero.WEAPON_TYPE_NAMES:
		label.text = ""
		return
	var open: int = hero.open_weapon_points.get(entry, 0)
	label.text = str(open)
	label.add_theme_color_override(&"font_color", RED if open > 0 else GREEN)
