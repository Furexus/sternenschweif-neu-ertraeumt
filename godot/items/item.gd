@tool
extends Resource
class_name Item
## Basisklasse für alle Gegenstände (Waffen, Rüstungen, Nahrung, Tränke/
## Gifte und alles andere: Werkzeuge, Schmuck, Schlüssel, Dokumente, ...).
## Deckt die Felder ab, die `ITEMS.DAT` für **jeden** Eintrag führt - die
## vier Hauptkategorien mit eigenen, artabhängigen Feldern stehen in den
## Unterklassen `Armour`, `Weapon`, `Food` und `Consumable`.
##
## Erzeugt von `tools/items.py export` aus `ITEMS.DAT` + `ITEMS.LTX`
## (Namen) + `ITEMS.NVF` (Icons), siehe `docs/formate/STAR_DAT_TABELLEN.md`
## Abschnitt 3. Eine `.tres` je Gegenstand unter `godot/assets/nlt/items/`
## (nicht in Git - Originalspieldaten, siehe CLAUDE.md Arbeitsregel 2).
##
## `ITEMS.DAT`-Index 0 ("Bloße Hand") ist ein Platzhalter für einen leeren
## Inventarslot, Index 352 ("Dukaten") ein reiner 0xFF-Füllwert-Eintrag für
## die Spielwährung - beide landen trotzdem als `Item` in der Ressourcen-
## Sammlung, aber ohne aus den (bei Index 352 bedeutungslosen) Rohdaten
## abgeleitete Werte, siehe `note`.
##
## Eine Item-Resource, die per `load()` aus `godot/assets/nlt/items/`
## kommt, ist ein geteiltes Template (die Gegenstandsart, nicht ein
## konkretes Exemplar im Rucksack) - für ein Inventar `duplicate()`
## benutzen, sobald Exemplare eigene Zustände (z. B. Stapelanzahl,
## Abnutzung) brauchen sollen.

## Grammatisches Geschlecht des Gegenstandsnamens. Werte entsprechen
## direkt `ITEMS.DAT` Byte 13 (0x00 =
## Maskulinum, 0x01 = Femininum, 0x02 = Neutrum).
enum Gender { MASCULINE, FEMININE, NEUTER }
## Faelle fuer `with_article` in der Reihenfolge der Artikeltabellen des Originals
enum Case { NOMINATIVE, GENITIVE, ACCUSATIVE, DATIVE }
## Bestimmte und unbestimmte Artikel je Fall und Geschlecht; im Plural steht
## der unbestimmte Artikel nicht, der bestimmte ist „die/der/die/den“
const DEFINITE := [["der", "die", "das"], ["des", "der", "des"], ["den", "die", "das"],  # NO_TRANSLATE
	["dem", "der", "dem"]]  # NO_TRANSLATE
const DEFINITE_PLURAL := ["die", "der", "die", "den"]  # NO_TRANSLATE
const INDEFINITE := [["ein", "eine", "ein"], ["eines", "einer", "eines"], ["einen", "eine", "ein"],  # NO_TRANSLATE
	["einem", "einer", "einem"]]  # NO_TRANSLATE
## Englische Fassung („the“ „a“ „an“): bestimmt „the“, im Plural
## ohne unbestimmten Artikel, sonst „an“ vor A, E, I, O, U (Großbuchstabe des ersten Zeichens), sonst „a“; keine Fälle
const ENGLISH_DEFINITE := "the"
const ENGLISH_VOWELS := "AEIOU"
## Gegenstaende, deren Name ein Plural ist: „Die Stiefel können …“
const PLURAL_NAMES := [35, 50, 51, 52, 90, 189, 250, 288, 287, 192, 221, 312]

## Preiseinheit. Die Werte sind absichtlich nicht 0/1/2, sondern gleich
## der `ITEMS.DAT`-Rohbyte (Byte 10, "Preismodifikator") **und** dem
## Umrechnungsfaktor nach Heller in einem: `price * price_unit` ergibt
## direkt den Preis in Heller, siehe `price_in_heller()`.
enum PriceUnit { HELLER = 1, SILVER = 10, DUCAT = 100 }

const PRICE_UNIT_NAME := {
	PriceUnit.HELLER: "Heller",  # NO_TRANSLATE (nur Entwickleranzeige)
	PriceUnit.SILVER: "Silberstück",  # NO_TRANSLATE
	PriceUnit.DUCAT: "Dukat",  # NO_TRANSLATE
}

## Erweitertes Ausrüstungssystem (`ITEMS.DAT` Byte 3, Bitfeld) - zusätzliche
## Schmuck-/Kleidungsslots, die unabhängig von der Hauptkategorie
## existieren: sowohl Roben (`Armour`) als auch Ringe/Amulette (die als
## reines `Item` ohne Rüstungswert vorkommen) tragen hier einen Wert.
enum ExtendedSlot {
	BELT = 0x01,
	RING = 0x02,
	BRACELET = 0x04,
	AMULET = 0x08,
	ROBE = 0x10,
	CIRCLET = 0x20,
	GREAVES = 0x40,
}

@export_group("Identität")
## Index in ITEMS.DAT (0-352) - fürs Wiederfinden/Re-Exportieren, kein
## Spielwert.
@export var item_index: int = 0
## Name und die übrigen Texte aus den Originaldaten; zeigt das Spiel die Texte einer weiteren Fassung (Oberfläche in
## ihrer Sprache, `NltTexts.language()`), liefern die Getter die Übersetzung aus `texts_<sprache>.json` im
## Gegenstandsordner (`tools/items.py`, LOKALISIERUNG.md 5j) – auch für Kopien; die Ressource bleibt unverändert
@export var item_name: String = "":
	get:
		return _capitalized(_localized(&"name", item_name))
## Pluralform aus `ITEMS.LTX` („Streit.axt.äxte“ → „Streitäxte“), fuer „Dies sind …“
@export var item_name_plural: String = "":
	get:
		return _capitalized(_localized(&"plural", item_name_plural))
@export var icon: Texture2D
@export var gender: Gender = Gender.NEUTER

@export_group("Handel")
@export var weight_ounces: int = 0
@export var price: int = 0
@export var price_unit: PriceUnit = PriceUnit.HELLER
## Verfügbarkeit aus `ITEMS.DAT` (Byte +11, 0–20; 255 bei den Dukaten): ein Laden führt den
## Gegenstand, wenn sie mindestens seine Schwelle erreicht (`Ruleset.trade`, `docs/regeln/HANDEL.md`)
@export var shop_category: int = 0
@export var magic: bool = false
## Grundart für die Klassenverbote (−1 = der Gegenstand selbst): Eigene Gegenstände nach dem Vorbild eines
## Originalgegenstands (z. B. Magischer Rapier → Rapier 117) dürfen genau die Klassen führen, die die Grundart führen dürfen
@export var base_item: int = -1

@export_group("Verhalten")
## Bit "benutzbar" (`ITEMS.DAT` Bit 3) - hat eine eigene "Benutzen"-Aktion.
@export var usable: bool = false
## Bit "stapelbar" (Bit 5) - mehrere Exemplare belegen einen Rucksackplatz.
@export var stackable: bool = false
## Bit "persönlich" (Bit 7) - laut Original an einen Helden gebunden statt
## frei weitergebbar.
@export var personal: bool = false
## Bit "kein 'use Object'" (Bit 8) - Bedeutung im Detail ungeklärt, siehe
## `docs/formate/STAR_DAT_TABELLEN.md`.
@export var no_use_object: bool = false
## `ITEMS.DAT` Byte 5, nur belegt wenn `usable` gesetzt ist: Index eines
## hardkodierten "Gegenstand benutzen"-Effekts. Die zugehörige
## Effekttabelle ist noch nicht extrahiert.
@export var use_effect_index: int = 0
## Bitfeld aus `ExtendedSlot`, 0 = keiner der Zusatzslots.
@export var extended_slots: int = 0

@export_group("Benutzungstext")
## Index(e) in `USE.LTX` (siehe `docs/formate/USE_LTX.md`) - mehrere
## Einträge, wenn das Original je nach Situation verschiedene Texte zeigt
## (z. B. Erfolg/Misserfolg, oder mehrere Teiltexte hintereinander). Leer,
## wenn (noch) keine gesicherte Zuordnung existiert - siehe dort für den
## Rechercheweg und die Konfidenzangabe je Gegenstand
## (`tools/daten/use_ltx_zuordnung.json`).
@export var use_text_indices: PackedInt32Array = PackedInt32Array()
## Die zugehörigen Rohtexte aus `USE.LTX`, gleiche Reihenfolge wie
## `use_text_indices`. Enthalten noch `%s`/`%d`-Platzhalter für
## Heldenname/Zahlen (per GDScripts `%`-Stringformatierung einsetzbar, z. B.
## `use_texts[0] % ["Yazinda", 5]`).
@export var use_texts: PackedStringArray = PackedStringArray():
	get:
		return PackedStringArray(_localized(&"use_texts", use_texts))

@export_group("Dokument")
## Der Text, den Lesen (Benutzen) zeigt: je Eintrag ein Meldungsfenster, in dieser Reihenfolge. Leer: der
## Standardtext des Originals (USE 18). Die Zeilen
## stehen hier im Editor und lassen sich dort ändern; `{rot}`…`{/rot}` wie in den Spieltexten.
@export_multiline var document_pages: PackedStringArray = PackedStringArray():
	get:
		return PackedStringArray(_localized(&"document_pages", document_pages))
## Ein ganzes Bild statt Text (z. B. die Urkunde des Magistrats, Text im Bild): erscheint in Originalgröße im Popup-Fenster,
## ein Klick schließt es; hat Vorrang vor `document_pages`. (Gezeigt in Originalgröße im Popup-Fenster.)
@export var document_image: Texture2D

@export_group("Zustand")
## Was ein einzelnes Exemplar im Inventar trägt (Inventarplatz des Originals); wer es ändert, legt
## vorher ein eigenes Exemplar an (`duplicate()`), der Spielstand speichert nur die Abweichung.
## Restliche Brenndauer einer brennenden Fackel bzw. Laterne in Viertelstunden (Platz +8).
@export var burn_quarters: int = 0
## Angehängte Schlüssel des Schlüsselbunds bzw. abgeschriebene Rezepte des Rezeptbuchs
## (Gegenstandsnummern; im Original ein Bitfeld im Platz)
@export var attached: Array[int] = []
## Noch nicht entziffert (Platz +4 Bit 4; das Runendokument aus der Binge trägt es beim Fund)
@export var undeciphered: bool = false
## Als magisch erkannt (Odem Arcanum; Platz +4 Bit 7): Anschauen nennt „(magisch)“
@export var magic_known: bool = false
## Wirkung erkannt (gelungener Analüs bzw. Untersuchen lassen): Mit A87 modern steht sie beim Ansehen
@export var effect_known: bool = false
## Wie oft dieses Exemplar schon aktiviert wurde (Kraftgürtel mit A86 modern, Forum E-01)
@export var activations_used: int = 0
## A97 (T-10): Wert dieses Exemplars geschätzt – 0 noch nicht geprüft, 1 gelungen (der Laden zahlt 20 % mehr),
## −1 misslungen (keine zweite Probe für dieses Stück)
@export var appraisal: int = 0

@export_group("Sonderfälle")
## Freitext für Einträge, deren Rohdaten keine sinnvolle Interpretation
## zulassen (siehe Klassenkommentar) - normalerweise leer.
@export_multiline var note: String = ""


## Preis in Heller, der kleinsten Währungseinheit (10 Heller = 1
## Silberstück, 100 Heller = 1 Dukat) - `price_unit` ist genau dieser
## Umrechnungsfaktor.
## Vorlage aus ITEMS.DAT für den Spielstand (`SaveCodec`): Ein eigenes Exemplar (`duplicate()`,
## z. B. zerbrochen oder vergiftet) speichert nur, worin es von ihr abweicht
func save_base() -> Resource:
	return Database.item(item_index)


func price_in_heller() -> int:
	return price * price_unit


func price_display() -> String:
	return "%d %s" % [price, PRICE_UNIT_NAME[price_unit]]


## Name mit Artikel wie im Original: unbestimmt („ein Schwert“, „einen Dolch“) oder
## bestimmt („der Salamanderstein“); im Plural („Pfeile“, „die Stiefel“) die Pluralform
func with_article(grammar_case := Case.NOMINATIVE, definite := false, plural := false) -> String:
	plural = plural or is_plural_name()
	_names_as_in_text = true   # im Satz die Form der Originaltexte („a dagger“), nicht die großgeschriebene Bezeichnung
	var noun := item_name_plural if plural and not item_name_plural.is_empty() else item_name
	_names_as_in_text = false
	var article: String
	if NltTexts.language() == "en":
		if definite:
			article = ENGLISH_DEFINITE
		elif not plural and not noun.is_empty():
			article = "an" if noun[0].to_upper() in ENGLISH_VOWELS else "a"  # NO_TRANSLATE
	elif plural:
		article = DEFINITE_PLURAL[grammar_case] if definite else ""
	else:
		article = (DEFINITE if definite else INDEFINITE)[grammar_case][gender]
	return noun if article.is_empty() else article + " " + noun


## Der Name selbst ist ein Plural (Stiefel, Dietriche, Edelsteine …)
func is_plural_name() -> bool:
	return item_index in PLURAL_NAMES


func has_extended_slot(slot: ExtendedSlot) -> bool:
	return (extended_slots & slot) != 0


## Passt der Gegenstand auf den Platz `slot_name` (wie im Original,
## `tools/daten/slot_regeln.json`)? Rucksackplaetze nehmen alles. In die Haende passt
## jeder Gegenstand, Waffen und zerbrochene Gegenstaende passen nur dorthin. Sonst entscheiden
## Ruestungsart und Zusatzplaetze.
func fits_body_slot(slot_name: String) -> bool:
	var engine_slot := Hero.ENGINE_BODY_SLOTS.find(slot_name)
	if engine_slot < 0:
		return true
	if engine_slot in [3, 12]:
		return true
	if self is Weapon or (self is Armour and (self as Armour).broken):
		return false
	var allowed: Array[int] = []
	if self is Armour:
		var armour_slots := {Armour.ArmourType.HELMET: 0, Armour.ArmourType.BODY_ARMOUR: 10,
			Armour.ArmourType.LEGGINGS: 5, Armour.ArmourType.FOOTWEAR: 14}
		if armour_slots.has((self as Armour).armour_type):
			allowed.append(armour_slots[(self as Armour).armour_type])
	var extended := {ExtendedSlot.CIRCLET: [0], ExtendedSlot.BELT: [7], ExtendedSlot.AMULET: [8],
		ExtendedSlot.ROBE: [9], ExtendedSlot.BRACELET: [2, 11], ExtendedSlot.RING: [4, 13],
		ExtendedSlot.GREAVES: [1, 6]}
	for flag: int in extended:
		if has_extended_slot(flag):
			allowed.append_array(extended[flag])
	return engine_slot in allowed


## `ITEMS.DAT` Byte 5 roh, wie das Original es liest (z. B. der Vinsalter: 3 = Schriftstück): Waffen- bzw.
## Rüstungstabelle oder Benutzungswirkung
func table_index() -> int:
	if self is Weapon:
		return (self as Weapon).weapon_table_index
	if self is Armour:
		return (self as Armour).armour_table_index
	return use_effect_index


## Texte der Gegenstände je Sprache (`texts_<sprache>.json`), einmal gelesen
static var _language_texts := {}
## Erste Nummer der eigenen Gegenstände (nicht aus den Originaldaten, `GameContent.own_items_dir`)
const OWN_FIRST := 400


## Wert von `field` in der Textsprache des Spiels; `own` (aus den Hauptdaten), wenn sie die der Daten ist oder die
## Tabelle den Gegenstand nicht kennt
## Anzeigename mit großem Anfangsbuchstaben: die englischen Originalnamen sind klein („dagger“), als Bezeichnung (Inventar,
## Listen, Tooltips) groß wie die deutschen; mitten im Satz nimmt `with_article` die kleine Form
static var _names_as_in_text := false


static func _capitalized(name: Variant) -> Variant:
	if name is String and not name.is_empty() and not _names_as_in_text:
		return name[0].to_upper() + name.substr(1)
	return name


func _localized(field: StringName, own: Variant) -> Variant:
	# Eigene Gegenstände: deutsche Texte, übersetzt über die Sprachdateien (`OwnItemTexts`)
	if item_index >= OWN_FIRST:
		if own is String:
			return I18n.t(own)
		if own is PackedStringArray:
			var pages := PackedStringArray()
			for page in own:
				pages.append(I18n.t(page))
			return pages
		return own
	var lang := NltTexts.language()
	if lang == NltTexts.original_language():
		return own
	if not _language_texts.has(lang):
		var path := GameContent.active().items_dir.path_join("texts_%s.json" % lang)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_language_texts[lang] = data if data is Dictionary else {}
	var entry: Variant = _language_texts[lang].get(str(item_index))
	if not entry is Dictionary or not entry.has(field):
		return own
	var value: Variant = entry[field]
	if value is Array and value.is_empty() and own is PackedStringArray and not own.is_empty():
		return own
	return value
