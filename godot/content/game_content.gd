class_name GameContent
extends Resource
## Inhalt eines Spiels (G18.9, CODE_DURCHSICHT S2/S3): die eine Stelle, an der ein anderes Spiel „anderes
## Spiel“ sagt. Spielweite Listen und Ordner, die vorher als Konstanten in `GameState`, `Database` und `EventCatalog`
## standen; Werte je Karte stehen in den Ortsszenen (`MapLoader`). Das Spiel benutzt `GameContent.active()`, für
## Sternenschweif `content/dsa/game_content.tres`.

const DEFAULT := "res://content/dsa/game_content.tres"

## Regelwerk des Spiels (`Ruleset.id`); ein Spielstand mit anderer Kennung lässt sich nicht laden
@export var ruleset_id: StringName = &"dsa2"

@export_group("Helden")
## Vorgefertigte Startgruppe (`GameState.fill_demo_group`): Ordner und Dateinamen ohne Endung. Liegt im Ordner
## `start_heroes_file` (JSON-Liste, von der Pipeline aus den Originaldaten, `tools/chr.py`), gilt diese Liste: die
## Startgruppe heißt je Fassung anders (deutsch Yazinda …, englisch Gorm …); sonst `start_heroes`
@export_dir var start_heroes_dir := ""
@export var start_heroes_file := ""
@export var start_heroes: PackedStringArray = PackedStringArray()

## Gast-NPCs nach `Hero.npc_id` (Eintrag 0 leer) und der Tagebuchtext ihres Beitritts (GLOBLTXT-Nummer)
@export_dir var npc_dir := ""
@export var npc_files: PackedStringArray = PackedStringArray()
@export var npc_diary: PackedInt32Array = PackedInt32Array()
## Göttername n (1–14): Text `god_names_first + n` in GLOBLTXT
@export var god_names_first := 4

@export_group("Ordner")
@export_dir var items_dir := ""
@export_dir var talents_dir := ""
@export_dir var hero_classes_dir := ""
@export_dir var magic_schools_dir := ""
@export_dir var buildings_dir := ""
@export_dir var hero_spells_dir := ""
@export_dir var monster_spells_dir := ""
@export_dir var enemies_dir := ""
## Eigene Gegnerarten (nicht aus MONSTER.DAT, z. B. der Vampir Praiodan), gleiche Namensregel `NNN_<name>.tres`
@export_dir var own_enemies_dir := ""
## Eigene Gegenstände (nicht aus ITEMS.DAT, Nummern ab `Item.OWN_FIRST`), gleiche Namensregel `NNN - Name.tres`
@export_dir var own_items_dir := ""
@export_dir var fights_dir := ""
## Ereignisse und Gespräche (Editor-Dateien)
@export_dir var events_dir := ""
@export var dialog_dirs: PackedStringArray = PackedStringArray()

@export_group("Ereigniskatalog")
## Orte (wie in den Ortsbedingungen) und ihre Anzeigenamen, in der Reihenfolge der Ereignisliste
@export var place_names: Dictionary[String, String] = {}
## Städte (gemeinsame Stadtereignisse gelten in allen)
@export var cities: PackedStringArray = PackedStringArray()
## Ort je Ereignisdatei (ohne Endung), wenn das Ereignis keine Ortsbedingung trägt
@export var file_places: Dictionary[String, PackedStringArray] = {}
## Gemeinsame Ereignisse, die nur an einigen Orten gelten (nach ihrem Auslöser)
@export var event_places: Dictionary[String, PackedStringArray] = {}
## Sonderkämpfe mit eigenem Ablauf: Nummer → Name
@export var special_fights: Dictionary[int, String] = {}

@export_group("Gesprächsthemen")
## Themen zu Gesprächsbeginn (`DialogTopicList`, Nutzerwunsch 20.11.2026): Vorgabe für Dungeons, Reise und jede Karte
## ohne eigene Liste (`MapLoader.topics`); je Dorf (Name wie `TravelPlace.display_name`) eine eigene; zuletzt überall
@export var default_topics: DialogTopicList
@export var village_topics: Dictionary[String, Resource] = {}
@export var common_topics: DialogTopicList

static var _active: GameContent


## Der Inhalt des laufenden Spiels (einmal geladen, unveränderlich)
static func active() -> GameContent:
	if _active == null:
		_active = load(DEFAULT) as GameContent
	return _active


## Dateinamen der Startgruppe (siehe oben)
func start_hero_files() -> PackedStringArray:
	if not start_heroes_file.is_empty():
		var path := start_heroes_dir.path_join(start_heroes_file)
		if FileAccess.file_exists(path):
			var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if list is Array and not list.is_empty():
				return PackedStringArray(list)
	return start_heroes
