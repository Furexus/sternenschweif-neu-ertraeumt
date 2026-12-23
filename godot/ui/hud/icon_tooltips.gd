class_name IconTooltips
extends RefCounted
## Kurze Tooltips der Aktionssymbole in der 3D-Ansicht und in Gebäuden (PT59, nicht im Original): je Nummer in ICONS.NVF
## eine Aktion. Wer genauere Texte hat (Lager, Stadt-/Dungeon-Optionen), gibt sie `Hud.set_icons` selbst mit. Abschaltbar
## in den Optionen (`Settings.icon_tooltips`).

const TEXTS := {
	0: "Held aufnehmen",  # TR
	1: "Held entlassen",  # TR
	2: "Held löschen",  # TR
	6: "Beten",  # TR
	7: "Spenden",  # TR
	8: "Verlassen",  # TR
	9: "Wachen einteilen",  # TR
	11: "Magie anwenden",  # TR
	12: "Gruppe aufteilen",  # TR
	13: "Essen und trinken",  # TR
	15: "Gruppen vereinen",  # TR
	16: "Vorräte auffüllen",  # TR
	17: "Schlafen",  # TR
	18: "Reparieren",  # TR
	19: "Zimmer nehmen",  # TR
	20: "Kräuter suchen",  # TR
	21: "Reden",  # TR
	22: "Kaufen",  # TR
	23: "Handel abschließen",  # TR
	24: "Verkaufen",  # TR
	25: "Talent anwenden",  # TR
	26: "Nächste Seite",  # TR
	27: "Vorige Seite",  # TR
	28: "Anderer Held",  # TR
	29: "Nächste Gruppe",  # TR
	30: "Wunden heilen",  # TR
	31: "Krankheit heilen",  # TR
	32: "Gift heilen",  # TR
	39: "Automap",  # TR
	40: "Disk-Optionen",  # TR
	45: "Gruppen vereinen (nur mit einer Gruppe auf demselben Feld)",  # TR
	47: "Lager aufschlagen (hier nicht möglich)",  # TR
	48: "Einlagern",  # TR
	49: "Abholen",  # TR
	57: "Platz nehmen",  # TR
	58: "Eine Runde ausgeben",  # TR
	59: "Versteinerung heilen",  # TR
	60: "Vergnügen",  # TR
	64: "Held erschaffen",  # TR
	65: "Lager aufschlagen",  # TR
	900: "Streit suchen",  # TR
	901: "Packesel kaufen",  # TR
	68: "Nächste Gruppe (es gibt keine andere)",  # TR
}


## Tooltip zum Symbol `icon` ("" ohne Eintrag)
static func text(icon: int) -> String:
	return I18n.t(TEXTS[icon]) if TEXTS.has(icon) else ""
