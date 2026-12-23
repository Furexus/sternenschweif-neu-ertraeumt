class_name Diary
extends RefCounted
## Tagebuch (G6.7, `docs/regeln/TAGEBUCH.md`): Kopfzeilen, Orte, Suchbegriffe und die Texte der Auslöser, die nicht
## aus Ereignissen kommen. Die Einträge selbst stehen in `WorldState.diary` (Spielstand), geschrieben über
## `WorldState.add_diary`; die Auslöser hängen am `EventBus` (`DiarySystem`), die Anzeige ist `DiaryScreen`.
##
## Ein Eintrag ist ein Dictionary: `day`, `month`, `year`, `time` (`Clock.now`), `place` (Karte der Gruppe),
## `town` (Stadtkarte bzw. "" = unterwegs), `text`, `id` (Kennung zum Löschen, "" = keine), `own` (selbst
## geschrieben – nur diese lassen sich im Tagebuch löschen).

## DIARY.LTX
const TEXTS := "DIARY"
const TEXT_MENU_TITLE := 0
const TEXT_WRITE := 1
const TEXT_SEARCH := 2
const TEXT_NEXT_PAGE := 4
const TEXT_PREVIOUS_PAGE := 6
const TEXT_LEAVE := 7
const TEXT_DATE_LONG := 8
const TEXT_DATE := 9
const TEXT_PLACE := 10
const TEXT_TRAVELLING := 11
const TEXT_SEARCH_QUESTION := 15
const TEXT_ALL := 22
const TEXT_PAGE := 23
const TEXT_HIT := 24
const TEXT_NO_OWN := 43
const TEXT_OWN := 44
const TEXT_NEW_ENTRY := 45
const TEXT_NAMELESS := 46
const TEXT_NOT_FOUND := 47
const TEXT_ACCEPT := 48
## Eigene Texte (kein Original): die Rolle springt zum neuesten Eintrag, eigene Einträge lassen sich löschen
const TEXT_NEWEST := "Zum neuesten Eintrag"
const TEXT_ROLLS := "Würfelprotokoll"
const TEXT_BACK_TO_DIARY := "Zurück zu den Einträgen"
const TEXT_NO_ROLLS := "Noch ist nichts gewürfelt worden."
const TEXT_ENEMIES := "Gegner"
const TEXT_NO_ENEMIES := "Noch kein Gegner ist genauer betrachtet worden. Der Zauber „Eigenschaften seid gelesen“ verrät im Kampf, womit Ihr es zu tun habt."
const TEXT_DELETE_OWN := "Diesen eigenen Eintrag löschen?"

## Suchgruppen in der Reihenfolge von D_SEARCH.DAT (0xA4–0xA8) und ihre Namen (DIARY 16–21; 19 „Helden“ benutzt das
## Original nicht, die Helden stehen bei den Personen)
enum Group { PERSONS, TRAVEL, PLOT, GODS, MISC }
const GROUP_TEXTS: Array[int] = [16, 17, 18, 20, 21]
## Suchbegriffe (`tools/tagebuch_godot.py` aus D_SEARCH.DAT) und Gegenstände mit Eintrag beim ersten Erhalt (I_ENTRY.DAT)
const SEARCH_PATH := "res://assets/nlt/texts/diary_search.json"
const ITEMS_PATH := "res://assets/nlt/data/diary_items.json"

## Stadtkarten und ihr Name (GLOBLTXT 356–361, im Original Stadtnummer + 355)
const TOWN_TEXTS := {"KVIRASIM": 356, "GASHOK": 357, "FINSTER": 358, "LOWANGEN": 359, "TIEFHUS": 360, "TJOLMAR": 361}
## Monatsnamen (GLOBLTXT 5–16, wie `CalendarDSA2`)
const TEXT_MONTH := 4
## Modi, in denen die Gruppe unterwegs ist (Kopf „Unterwegs“)
const TRAVEL_MODES: Array[StringName] = [&"travel", &"camp"]

## Texte der Auslöser (`TAGEBUCH.md` 3): Ankunft in einer Stadt (GLOBLTXT 378 – im Original ohne Punkt),
## Gegenstand erstmals erhalten (`item_handover`, ITEM 24), Stufe (CMASK 81), Tod außerhalb des Kampfs
## (POISON 44), Gesprächsantwort notiert (XDIALOG 5 und 6)
const TEXT_ARRIVED := 378
const TEXT_ITEM := 24
const TEXT_LEVEL := 81
const TEXT_DIED := 44
const TEXT_PARTNER := 5
const TEXT_TOPIC := 6

static var _terms: Array = []
static var _terms_path := ""
static var _items: Array = []


## Stadt der Gruppe für den Kopf eines neuen Eintrags: die Stadtkarte, "" = unterwegs (Reise, Lager, Dungeon)
static func current_town() -> String:
	if SceneRouter.current_mode in TRAVEL_MODES:
		return ""
	var map := GameState.active().map
	return map if TOWN_TEXTS.has(map) else ""


static func town_name(town: String) -> String:
	return NltTexts.text("GLOBLTXT", TOWN_TEXTS[town]) if TOWN_TEXTS.has(town) else ""


## Kopfzeile eines Eintrags: „Kvirasim, 15. Rahja 17 n. H.“ bzw. „Unterwegs, …“; `long` mit der langen Jahresangabe
## (DIARY 8, der erste Eintrag des Tagebuchs), Namenlose Tage mit DIARY 46
static func header(entry: Dictionary, long := false) -> String:
	var town := town_name(str(entry.get("town", "")))
	var place := NltTexts.format(NltTexts.text(TEXTS, TEXT_PLACE), [town]) if not town.is_empty() \
		else NltTexts.text(TEXTS, TEXT_TRAVELLING) + ", "
	return (place + date_text(entry, long)).replace("^", " ")


static func date_text(entry: Dictionary, long := false) -> String:
	var day := int(entry.get("day", 1))
	var year := int(entry.get("year", 0))
	if day < 0:
		return NltTexts.format(NltTexts.text(TEXTS, TEXT_NAMELESS), [-day, year])
	var month := NltTexts.text("GLOBLTXT", TEXT_MONTH + int(entry.get("month", 1)))
	return NltTexts.format(NltTexts.text(TEXTS, TEXT_DATE_LONG if long else TEXT_DATE), [day, month, year])


## Braucht der Eintrag `index` eine eigene Kopfzeile? Beim ersten, bei jedem eigenen (Nutzerwunsch: eigene Einträge
## stehen für sich, auch am selben Tag) und wenn sich Tag oder Ort seit dem vorigen geändert haben
static func needs_header(diary: Array, index: int) -> bool:
	if index == 0:
		return true
	var entry: Dictionary = diary[index]
	var before: Dictionary = diary[index - 1]
	if entry.get("own", false) or before.get("own", false):
		return true
	for key in ["day", "month", "year"]:
		if int(entry.get(key, 0)) != int(before.get(key, 0)):
			return true
	return str(entry.get("town", "")) != str(before.get("town", ""))


## Suchbegriffe je Gruppe (`Group`), wie in D_SEARCH.DAT; die Personen ergänzt um die Namen aller Helden
static func terms(group: int) -> PackedStringArray:
	# in der Textsprache (beide Fassungen: texts/<sprache>/diary_search.json, LOKALISIERUNG.md 5j)
	var path := NltTexts.base_dir() + SEARCH_PATH.get_file()
	if _terms.is_empty() or _terms_path != path:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) 			else JSON.parse_string(FileAccess.get_file_as_string(SEARCH_PATH))
		_terms = parsed if parsed is Array else []
		_terms_path = path
	var result := PackedStringArray(_terms[group] if group < _terms.size() else [])
	if group == Group.PERSONS:
		for hero: Hero in GameState.all_heroes() + GameState.hero_pool:
			if hero != null and not hero.character_name.is_empty() and not hero.character_name in result:
				result.append(hero.character_name)
	return result


## Die bekannten Suchbegriffe einer Gruppe (-1 = alle Gruppen), alphabetisch: Im Original wird ein Begriff bekannt,
## sobald er in einem Eintrag steht; das ergibt sich hier aus den Einträgen selbst
static func known_terms(diary: Array, group := -1) -> PackedStringArray:
	var all_text := "\n".join(diary.map(func(entry: Dictionary) -> String: return str(entry.get("text", ""))))
	var result := PackedStringArray()
	for g in Group.size():
		if group >= 0 and g != group:
			continue
		for term in terms(g):
			if all_text.contains(term) and not term in result:
				result.append(term)
	result.sort()
	return result


## Fundstellen eines Begriffs: [Vector2i(Eintrag, Zeichen)] in der Reihenfolge des Tagebuchs (groß/klein wie im
## Original genau)
static func hits(diary: Array, term: String) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if term.is_empty():
		return result
	for i in diary.size():
		var text := str(diary[i].get("text", ""))
		var at := text.find(term)
		while at >= 0:
			result.append(Vector2i(i, at))
			at = text.find(term, at + term.length())
	return result


## Die eigenen Einträge als Fundstellen (Suche „Eigene Einträge“)
static func own_hits(diary: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for i in diary.size():
		if diary[i].get("own", false):
			result.append(Vector2i(i, -1))
	return result


## Gegenstände, deren erster Erhalt ins Tagebuch kommt (I_ENTRY.DAT)
static func diary_items() -> Array:
	if _items.is_empty() and FileAccess.file_exists(ITEMS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
		_items = (parsed as Array).map(func(index: float) -> int: return int(index)) if parsed is Array else []
	return _items


static func arrived_text(town: String) -> String:
	return NltTexts.format(NltTexts.text("GLOBLTXT", TEXT_ARRIVED), [town_name(town)])


static func item_text(hero: Hero, item: Item) -> String:
	return NltTexts.format(NltTexts.text("ITEM", TEXT_ITEM), [hero.character_name, NltTexts.noun(item.item_name)])


static func level_text(hero: Hero) -> String:
	return NltTexts.format(NltTexts.text("CMASK", TEXT_LEVEL), [hero.character_name, hero.adventure_points, hero.level])


static func died_text(hero: Hero) -> String:
	return NltTexts.format(NltTexts.text("POISON", TEXT_DIED), [hero.character_name])


## „Gesprächspartner: Händler / Thema: Elfen / „Antwort““ (ohne Thema bei Dialogbäumen)
static func dialog_text(partner: String, topic: String, answer: String) -> String:
	var text := NltTexts.format(NltTexts.text("XDIALOG", TEXT_PARTNER), [partner])
	if not topic.is_empty():
		text += NltTexts.format(NltTexts.text("XDIALOG", TEXT_TOPIC), [topic])
	return text + "„" + answer.strip_edges() + "“"
